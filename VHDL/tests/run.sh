#!/usr/bin/env bash
set -euo pipefail

tests=$(cd "$(dirname "$0")" && pwd)
group=${1:-all}
requested_hz=${2:-}
usage() {
    echo "Usage: bash tests/run.sh [all|unit|use-cases|integration|tone-period-write-readback|case-number] [HZ]" >&2
    echo "       bash tests/run.sh clock HZ" >&2
    exit 2
}
case "$group" in
    all|unit|use-cases|integration|tone-period-write-readback|clock|[0-9]|[0-9][0-9]) ;;
    *) usage ;;
esac
if (( $# > 2 )) || [[ $group == clock && $# != 2 ]]; then usage; fi
rates=(100000000 150000000)
if (( $# == 2 )); then
    if [[ ! $requested_hz =~ ^[1-9][0-9]{0,9}$ ]] || (( requested_hz > 2147483647 )); then usage; fi
    rates=("$requested_hz")
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/ay8913-tests.XXXXXX")
cd "$work"
echo "Simulation logs: $work"
echo "SYS_CLK: ${requested_hz:-bench defaults and recorded rates}${requested_hz:+ Hz}"
ghdl -i --std=08 "$tests"/../*.vhdl "$tests"/*.vhdl
failures=()
check_number=0
last_ok=true
known_log="$work/known-ay.txt"
: > "$known_log"

# Save each independent check and continue after a failing bench.
record() {
    local description=$1
    shift
    check_number=$((check_number + 1))
    local output="$work/check-$check_number.log"
    echo "Running $description"
    if "$@" > "$output" 2>&1; then
        last_ok=true
    else
        last_ok=false
        failures+=("$description ($output)")
    fi
    grep '^KNOWN AY ' "$output" >> "$known_log" || true
    cat "$output"
}

run_tb() {
    local bench=$1 limit=$2
    shift 2
    local args=("$@")
    if [[ -n $requested_hz ]]; then
        case "$bench" in
            CHANNEL_MIXER_TB|CHANNEL_LEVEL_TB|REGISTER_READBACK_TB) ;; # combinational
            AY_BEHAVIOR_TB|MATCHED_PERIOD_WRITES_TB) args+=("-gCORE_CLK_HZ=$requested_hz") ;;
            AY_ABSENT_PORT_AFTER_WRITE_TB|PERIOD_WRITE_REPLAY_TB) ;; # caller passes the selected rate
            *) args+=("-gSYS_CLK_HZ=$requested_hz") ;;
        esac
    fi
    last_sim="$work/sim-$((check_number + 1)).log"
    record "$bench ${args[*]}" simulate "$bench" "$limit" "${args[@]}"
}

simulate() {
    local bench=$1 limit=$2
    shift 2
    ghdl -m --std=08 "$bench" || return 1
    local status=0
    ghdl -r --std=08 "$bench" "$@" "--stop-time=$limit" --stop-delta=500 --assert-level=error > "$last_sim" 2>&1 || status=$?
    # A bench can report a known result and later hit a new failure.
    sed -n -e 's/^.*(report note): \(KNOWN AY .*\)/\1/p' -e 's/^.*(report note): \(MATCHES .*\)/\1/p' \
           -e 's/^.*(report warning): \(NEW FAILURE .*\)/\1/p' "$last_sim"
    if (( status != 0 )); then tail -6 "$last_sim" >&2; return 1; fi
    grep -E "report note\): (PASS |.*${bench} passed)" "$last_sim" || {
        echo "$bench stopped before its completion check" >&2; tail -5 "$last_sim" >&2; return 1;
    }
}

unit() {
    local src bench limit_ms=30
    # The full noise sequence and 16-bit counter need over 131,000 fabric edges.
    if [[ -n $requested_hz ]]; then
        limit_ms=$((30 + (150000000 + requested_hz - 1) / requested_hz))
    fi
    for src in "$tests"/*_TB.vhdl; do
        bench=$(basename "$src" .vhdl)
        if [[ $bench != CHANNEL_A_INTEGRATION_TB ]]; then run_tb "$bench" "${limit_ms}ms"; fi
    done
}

# Only unpack the pin stimulus and select runs here. The measurement tables,
# tolerances, readbacks and exception decisions belong to the VHDL benches.
prepare_pins() {
    local measurements=$1 compressed=$2 path=$3
    local expected
    expected=$(awk '{sub(/\r$/, "")} $2 == "stimulus_sha256" {print $3}' "$measurements") || return 1
    count=$(awk '{sub(/\r$/, "")} $2 == "trials" {print $3}' "$measurements") || return 1
    if [[ ! $expected =~ ^[0-9a-f]{64}$ || ! $count =~ ^[1-9][0-9]*$ ]]; then
        echo "Invalid pin digest or trial count in $measurements" >&2; return 1
    fi
    if ! $check_reads; then
        if ! read -r fitted100 fitted150 < <(awk '{sub(/\r$/, "")} $2 == "first_rise_fs" {print $3, $4}' "$measurements"); then
            echo "Missing fitted clock phase in $measurements" >&2; return 1
        fi
        if [[ ! $fitted100 =~ ^[0-9]+$ || ! $fitted150 =~ ^[0-9]+$ ]]; then
            echo "Missing fitted clock phase in $measurements" >&2; return 1
        fi
    fi
    gzip -dc "$compressed" > "$path" || return 1
    if command -v sha256sum > /dev/null; then
        printf '%s  %s\n' "$expected" "$path" | sha256sum -c -
    else
        printf '%s  %s\n' "$expected" "$path" | shasum -a 256 -c -
    fi
}

replay() {
    local name=$1 strict=${2:-false} rate phase part limit=350ms check_reads=false
    local capture="$tests/vectors/$name"
    local pin_file="$work/${name//\//-}-input-pins.txt"
    local measurements="$capture-expected-intervals.txt"
    local phases count fitted100 fitted150
    if [[ $name == tone-period-write-readback/* ]]; then
        measurements="$capture-expected-intervals-and-reads.txt"
        check_reads=true
        limit=20ms
    fi
    record "Verify $name captured pins" prepare_pins "$measurements" "$capture-input-pins.txt.gz" "$pin_file"
    if ! $last_ok; then return; fi
    for rate in "${rates[@]}"; do
        phases=()
        if ! $strict && [[ $rate == 100000000 || $rate == 150000000 ]]; then
            if $check_reads; then
                if [[ $rate == 100000000 ]]; then phases=(500000 1500000 5000000 8500000)
                else phases=(500000 1500000 3500000 5500000); fi
            else
                if [[ $rate == 100000000 ]]; then phases=("$fitted100"); else phases=("$fitted150"); fi
            fi
        else
            for part in 1 3 5 7; do phases+=("$(( (part * 1000000000000000 + 4 * rate) / (8 * rate) ))"); done
        fi
        for phase in "${phases[@]}"; do
            run_tb PERIOD_WRITE_REPLAY_TB "$limit" -gSYS_CLK_HZ="$rate" -gFIRST_RISE_US="$((phase / 1000000000))" \
                -gFIRST_RISE_FS="$((phase % 1000000000))" -gSTIMULUS="$pin_file" -gREPORT_READS="$check_reads" \
                -gMEASUREMENTS="$measurements" -gCAPTURE_NAME="$name" -gTRIAL_COUNT="$count" -gSTRICT="$strict"
        done
    done
}

use_case() {
    local mode=$1 rate delay name
    case "$mode" in
        15) run_tb NOISE_SEQUENCE_REPEAT_TB 37000ms \
                -gNOISE_BITS_FILE="$tests/vectors/channel-a-noise-bits-through-first-repeat.txt" ;;
        19) run_tb ZERO_PERIOD_ENVELOPE_TB 42000ms ;;
        3|4|9|10|12|13|14|16|17|18|20|21|22|23|24|25|26|27|28|29|30|31|32|40|41|44)
            local limit=250ms
            if [[ $mode == 13 ]]; then limit=1530ms; fi
            run_tb AY_BEHAVIOR_TB "$limit" -gMODE="$mode"
            case "$mode" in
                28) replay envelope-period-writes/first-step-after-wrap-offset-sweep ;;
                40) run_tb AY_BEHAVIOR_TB 199ms -gMODE=40 -gNOISE_RELEASE_OFFSET_PS=6400 ;;
                41) run_tb AY_BEHAVIOR_TB 54ms -gMODE=41 -gNOISE_RELEASE_OFFSET_PS=-84000
                    run_tb AY_BEHAVIOR_TB 54ms -gMODE=41 -gNOISE_RELEASE_OFFSET_PS=6400 ;;
            esac ;;
        11) run_tb AY_BUS_SURVEY_TB 5ms -gMODE=11 ;;
        33|34|35|36|37|38) run_tb AY_HELD_RESET_READ_TB 20ms -gMODE="$mode" ;;
        39) run_tb AY_HELD_WRITE_TB 22ms -gWRITE_RULE=replica ;;
        42|43) run_tb AY_ABSENT_PORT_READ_TB 4ms -gMODE="$mode" -gABSENT_RULE=replica ;;
        45|47) run_tb AY_WRITE_WIDTH_TB 24ms -gMODE="$mode" ;;
        46) run_tb AY_READ_RELEASE_TB 1ms ;;
        48)
            for rate in "${rates[@]}"; do
                for delay in 0 2; do
                    run_tb AY_ABSENT_PORT_AFTER_WRITE_TB 500us -gSYS_CLK_HZ="$rate" -gEXTRA_IDLE_TICKS="$delay"
                done
            done ;;
        49) run_tb AY_NOISE_AND_WRAP_TB 215ms -gPROGRAM_ID=49 \
                -gNOISE_RISE_TIMES_FILE="$tests/vectors/channel-a-noise-startup-recharge-samples.txt" ;;
        50|51)
            for delay in false true; do
                run_tb AY_NOISE_AND_WRAP_TB 160ms -gPROGRAM_ID="$mode" -gDELAY_CLOCK="$delay"
            done ;;
        52)
            run_tb MATCHED_PERIOD_WRITES_TB 185ms -gPROGRAM_NUMBER=52 \
                -gMEASUREMENTS="$tests/vectors/tone-and-envelope-period-writes-nominal-intervals.txt"
            replay tone-period-writes/32-to-96-at-counter-match
            replay envelope-period-writes/32-to-96-matched-tone-schedule ;;
        53)
            replay tone-period-writes/one-and-two-ticks-early-controls
            replay envelope-period-writes/write-boundary-minimum-input-delay
            replay envelope-period-writes/write-boundary-maximum-input-delay ;;
        54) replay tone-period-writes/write-lead-sweep-at-periods-32-and-112 ;;
        55) replay tone-period-writes/different-new-periods-at-count-32 ;;
        56) replay tone-period-writes/reversed-write-leads-at-count-32 ;;
        57) replay tone-period-writes/write-lead-boundary-at-110-to-124ns ;;
        tone-period-write-readback)
            for name in coarse-timing-control wide-offset-sweep early-offset-sweep near-zero-offset-sweep \
                        near-zero-offset-sweep-reversed early-offset-sweep-reversed wide-offset-sweep-reversed \
                        early-offset-sweep-repeat-{01..06}; do
                replay "$mode/$name"
            done ;;
        *) echo "No standalone public case for case $mode" >&2; return 2 ;;
    esac
}

if [[ $group == clock ]]; then
    run_tb CHANNEL_A_INTEGRATION_TB 30ms
    grep -F 'Worst simulated DA read access' "$last_sim" || true
    ghdl -i --std=08 "$tests"/support/*.vhdl "$tests/use_cases/PERIOD_WRITE_REPLAY_TB.vhdl"
    tone_capture=tone-period-write-readback/early-offset-sweep
    envelope_capture=envelope-period-writes/write-boundary-minimum-input-delay
    replay "$tone_capture" true
    replay "$envelope_capture" true
    awk -v rate="$requested_hz" -v tone="$tone_capture" -v envelope="$envelope_capture" '/^MATCHES / {matched[$2]+=$3; total[$2]+=$4; runs[$2]++}
        END {
            if (runs[tone] == 4 && runs[envelope] == 4)
                printf "Original-chip matches at %s Hz: tone writes with readback %d/%d, envelope writes at minimum input delay %d/%d trial/phase combinations\n",
                    rate, matched[tone], total[tone], matched[envelope], total[envelope]
            else
                print "Incomplete clock comparison; see the simulation logs."
        }' check-*.log
    exit "$(( ${#failures[@]} != 0 ))"
fi

if [[ $group == unit || $group == all ]]; then unit; fi
if [[ $group == integration || $group == all || $group == use-cases ]]; then
    run_tb CHANNEL_A_INTEGRATION_TB 30ms
fi
if [[ $group != unit && $group != integration ]]; then
    ghdl -i --std=08 "$tests"/support/*.vhdl "$tests"/use_cases/*.vhdl
    if [[ $group == all || $group == use-cases ]]; then
        for mode in 3 4 {9..57} tone-period-write-readback; do use_case "$mode"; done
    else
        use_case "$group"
    fi
fi
echo "Known differences from original AY: $(wc -l < "$known_log") observations"
cat "$known_log"
echo "New failures: ${#failures[@]} failed checks"
if (( ${#failures[@]} )); then printf '  %s\n' "${failures[@]}"; exit 1; fi
echo "PASS suite completed"
