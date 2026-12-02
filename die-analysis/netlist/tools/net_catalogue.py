"""Accepted connectivity for ordinary sites and physical member containers.

A physical rectangle is counted once by tracking. Its logical members own the
electrical pins; the container is never an additional transistor or pin owner.
"""
from collections import defaultdict

PINS = ('gate', 't0', 't1')
CAPACITOR_ELECTRODES = ('upper', 'lower')
CONDUCTOR_CROSSING = 'conductor crossing'
NON_DEVICE_KINDS = frozenset((CONDUCTOR_CROSSING, 'non-transistor outline'))


def capacitor_nodes(device):
    """Return named electrode nodes for an accepted two-electrode MOS capacitor."""
    if device.get('kind') != 'MOS capacitor':
        return {}
    electrodes = device.get('terminals', device.get('electrodes', {}))
    return {name: electrodes.get(name, {}).get('net') for name in CAPACITOR_ELECTRODES}


def terminal_nodes(device):
    if 'terminals' in device:
        return {name: terminal['net'] for name, terminal in device['terminals'].items()}
    return capacitor_nodes(device) or {pin: device.get(pin) for pin in PINS}


def logical_devices(sites):
    for site in sites:
        if site.get('kind') in NON_DEVICE_KINDS:
            continue
        if site.get('logical_members'):
            yield from logical_devices(site['logical_members'])
        else:
            yield site


def has_extracted_pins(site):
    return any(any(terminal_nodes(device).values()) for device in logical_devices([site]))


def extraction_state(site, open_ids=()):
    if site.get('kind') in NON_DEVICE_KINDS:
        return 'complete'
    blocked = (site['id'] in open_ids or site.get('component_classification_pending')
               or site.get('device_count_unassigned') or site.get('logical_net_reconciliation_pending')
               or site.get('kind') == 'MOS capacitor candidate')
    if electrodes := capacitor_nodes(site):
        if all(electrodes.values()) and not blocked:
            return 'complete'
        some = any(electrodes.values())
    elif site.get('logical_members'):
        states = [extraction_state(member, open_ids) for member in site['logical_members']]
        if all(state == 'complete' for state in states) and not blocked:
            return 'complete'
        some = any(state != 'located' for state in states)
    else:
        pins = terminal_nodes(site).values()
        if all(pins) and not blocked:
            return 'complete'
        some = any(pins)
    some = some or site.get('extraction_status') == 'partial' or site.get('accepted_plate_observation')
    return 'partial' if some else 'located'


def connection_terminals(sites):
    terminals = defaultdict(list)
    for device in logical_devices(sites):
        for terminal, node in terminal_nodes(device).items():
            if node:
                terminals[node].append(device['id']+'.'+terminal)
    return dict(terminals)


def member_summary(site):
    members = []
    for member in site.get('logical_members', []):
        pins = terminal_nodes(member)
        locations = member.get('pin_locations', {})
        if 'terminals' in member:
            locations = {pin: t['locations'] for pin, t in member['terminals'].items() if t['locations']}
        members.append({
            'id': member['id'], 'label': member['label'], 'physical_site_id': site['id'],
            'member': member['member'], 'color': member['color'], 'pins': pins,
            'status': extraction_state(member), 'missing_pins': [pin for pin in PINS if not pins.get(pin)],
            'pin_locations': locations,
        })
    return members


def validate_members(sites):
    physical_ids = {d['id'] for d in sites}
    all_ids = set(physical_ids)
    for site in sites:
        if site.get('kind') in NON_DEVICE_KINDS:
            assert not site.get('logical_members') and not site.get('pin_locations')
            assert not any(terminal_nodes(site).values())
        if capacitor_nodes(site):
            assert not site.get('logical_members') and all(terminal_nodes(site).get(pin) is None for pin in PINS)
        if not site.get('logical_members'):
            continue
        assert not any(terminal_nodes(site).values()), ('Container owns electrical pins', site['id'])
        members = set()
        for d in site['logical_members']:
            assert d.get('physical_site_id', site['id']) == site['id']
            assert d['id'] == site['id']+'.'+d['member']
            assert d['id'] not in all_ids and d['member'] not in members, ('Duplicate member', d['id'])
            members.add(d['member']); all_ids.add(d['id'])
            assert d['color'] == {'A':'#ff0000', 'B':'#ff00ff'}[d['member']]

