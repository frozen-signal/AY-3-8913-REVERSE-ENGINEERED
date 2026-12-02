"""Query accepted AY-3-8913 connectivity in original Metal-photo pixels."""

import argparse
from collections import defaultdict
import json
import math
from pathlib import Path
import re

from net_catalogue import logical_devices


CATALOGUE_DIR = Path(__file__).resolve().parents[1] / "catalogues"
DEVICES = "devices.json"
NETS = "nets.json"
CIRCUITS = "circuits.json"
PAD_MAP = "AY-3-8913-die-map.json"


def read_record(directory, filename):
    return json.loads((directory / filename).read_text(encoding="utf-8-sig"))


def device_key(name):
    key = name.strip().casefold()
    match = re.fullmatch(r"q([0-9]+)(\.[a-z]+)?", key)
    if match:
        return f"q{int(match[1])}{match[2] or ''}"
    return key


def find_id(index, key, name, kind):
    matches = index.get(key, set())
    if not matches:
        raise ValueError(f"Unknown {kind} {name!r}")
    if len(matches) != 1:
        raise ValueError(f"Ambiguous {kind} {name!r}. Use one of: {', '.join(sorted(matches))}")
    return next(iter(matches))


def bounds_distance(x, y, bounds):
    left, top, right, bottom = bounds
    return math.hypot(max(left - x, x - right, 0), max(top - y, y - bottom, 0))


class DieNetlist:
    def __init__(self, directory=CATALOGUE_DIR):
        devices = read_record(directory, DEVICES)
        nets = read_record(directory, NETS)
        circuits = read_record(directory, CIRCUITS)
        die = read_record(directory, PAD_MAP)

        # The CLI reports positions in the original Metal photograph coordinate system.
        coordinates = die["coordinate_system"]
        self.coordinate_system = {
            key: coordinates[key] for key in ("reference", "origin", "physical_scale")
        }
        self.coordinate_system["photos"] = [
            {"file": photo["original_path"], "dimensions_px": photo["original_dimensions"]}
            for photo in die["photos"]
        ]

        self.nets = {}
        self._net_names = defaultdict(set)
        self.pads = {}
        for pad in die["pads"]:
            left, top, width, height = pad["bbox"]
            self.pads[pad["id"]] = {
                "id": pad["id"],
                "bounds_ltrb": [left, top, left + width, top + height],
                "connections": [],
            }
        for entry in nets["nets"]:
            net_id = entry["id"]
            net = {
                "id": net_id, "label": entry["label"], "description": entry.get("description"),
                "aliases": entry["aliases"], "terminals": [], "pads": [], "det_bindings": [],
            }
            self.nets[net_id] = net
            for name in (net_id, net["label"], *net["aliases"]):
                self._net_names[name.casefold()].add(net_id)
            for lead in entry.get("pad_connections", []):
                if lead.get("status", "accepted") == "accepted":
                    binding = {
                        "pad_id": lead["pad_id"], "net": net_id, "net_label": net["label"],
                        "symbolic_endpoint": lead["endpoint"],
                        "last_visible_physical_point": lead.get("last_visible_physical_point"),
                        "route_object": lead["managed_object"],
                    }
                    self.pads[lead["pad_id"]]["connections"].append(binding)
                    net["pads"].append(binding)

        memberships = {
            member: instance["id"]
            for instance in circuits["instances"]
            for member in instance["members"]
        }
        self.sites = {}
        self.devices = {}
        self._device_names = defaultdict(set)
        for site in devices["sites"]:
            record = self._describe_device(site, site, memberships.get(site["id"]))
            self.sites[site["id"]] = record
            self._index_device(record)
        for net in self.nets.values():
            if net["description"] is None:
                pins = [f"{t['device_label']}.{t['pin']}" for t in net["terminals"]]
                if pins:
                    net["description"] = "Traced terminals: " + ", ".join(pins) + "."
        self._index_ports(circuits["instances"])

    def _describe_device(self, device, site, membership):
        terminals = {}
        for pin, terminal in device["terminals"].items():
            net_id = terminal["net"]
            locations = terminal["locations"]
            if device["kind"] == "MOS capacitor":
                locations = [dict(location, net=net_id) for location in locations]
            terminals[pin] = {
                "net": net_id,
                "net_label": self.nets[net_id]["label"] if net_id else None,
                "locations": locations,
            }
        record = {
            "id": device["id"], "label": device["label"], "kind": device["kind"],
            "site_id": site["id"], "bounds_ltrb": site["bounds_ltrb"], "det_instance": membership,
            "extraction_status": device["extraction_status"], "extraction_note": device["extraction_note"],
            "catalogue": DEVICES, "svg_object": site["svg_object"], "terminals": terminals,
        }
        if device.get("logical_members"):
            record["logical_members"] = [
                self._describe_device(member, site, membership) for member in device["logical_members"]
            ]
        return record

    def _index_device(self, record):
        device_id = record["id"]
        self.devices[device_id] = record
        for name in (device_id, record["label"]):
            self._device_names[device_key(name)].add(device_id)

        for pin, terminal in record["terminals"].items():
            net_id = terminal["net"]
            if net_id:
                self.nets[net_id]["terminals"].append({
                    "device_id": device_id,
                    "device_label": record["label"],
                    "site_id": record["site_id"],
                    "site_bounds_ltrb": record["bounds_ltrb"],
                    "pin": pin,
                    "locations": terminal["locations"],
                })
        for member in record.get("logical_members", []):
            self._index_device(member)

    def _index_ports(self, instances):
        # Keep the external route and the locally traced device contacts distinct.
        for instance in instances:
            for port in instance.get("ports", []):
                for binding in port.get("external_bindings", []):
                    if binding["status"] != "accepted-external-route":
                        continue
                    self.nets[binding["net"]]["det_bindings"].append({
                        "endpoint_id": port["endpoint_id"],
                        "access_id": binding.get("access_id"),
                        "status": binding["status"],
                        "internal_mapping_status": binding["internal_mapping_status"],
                        "native_point": binding.get("native_conductor_point") or binding.get("native_route_endpoint"),
                        "route_object": binding["route_object"],
                    })

        for instance in instances:
            for connection in instance.get("internal_connections", []):
                left, right = connection["endpoint_ids"]
                for endpoint, peer in ((left, right), (right, left)):
                    self.nets[connection["net"]]["det_bindings"].append({
                        "endpoint_id": endpoint,
                        "peer_endpoint_id": peer,
                        "status": "accepted-internal-connection",
                        "route_object": connection["route_object"],
                    })
            for port in instance.get("ports", []):
                node = port.get("accepted_node")
                if not node or port.get("mapping_status") != "accepted-local":
                    continue
                pins = []
                for ref in port.get("accepted_pin_bindings", []):
                    device = self.devices[ref.get("device") or ref["physical_site"]]
                    pins.append(dict(ref, net=device["terminals"][ref["pin"]]["net"]))
                self.nets[node]["det_bindings"].append({
                    "endpoint_id": port["endpoint_id"],
                    "status": "accepted-local",
                    "pin_bindings": pins,
                    "catalogue": CIRCUITS,
                })

    def net(self, name):
        net_id = find_id(self._net_names, name.strip().casefold(), name, "net")
        return self.nets[net_id]

    def device(self, name):
        device_id = find_id(self._device_names, device_key(name), name, "device")
        return self.devices[device_id]

    def near(self, x, y, radius):
        if not all(map(math.isfinite, (x, y, radius))) or radius < 0:
            raise ValueError("Coordinates must be finite and the radius must be finite and nonnegative")

        devices = []
        for site in self.sites.values():
            distance = bounds_distance(x, y, site["bounds_ltrb"])
            if distance:
                # A reviewed terminal can fall outside its physical envelope.
                for device in logical_devices([site]):
                    for terminal in device["terminals"].values():
                        for location in terminal["locations"]:
                            pin_x, pin_y = location["point"]
                            distance = min(distance, math.hypot(pin_x - x, pin_y - y))
            if distance <= radius:
                devices.append({
                    "id": site["id"],
                    "label": site["label"],
                    "bounds_ltrb": site["bounds_ltrb"],
                    "extraction_status": site["extraction_status"],
                    "det_instance": site["det_instance"],
                    "distance_px": distance,
                })

        pads = []
        for pad in self.pads.values():
            distance = bounds_distance(x, y, pad["bounds_ltrb"])
            if distance <= radius:
                pads.append({**pad, "distance_px": distance})
        return {
            "point": [x, y],
            "radius_px": radius,
            "devices": sorted(devices, key=lambda item: (item["distance_px"], item["id"])),
            "pads": sorted(pads, key=lambda item: (item["distance_px"], item["id"])),
        }

    def export(self):
        return {
            "coordinate_system": self.coordinate_system,
            "devices": list(self.sites.values()),
            "nets": list(self.nets.values()),
            "pads": list(self.pads.values()),
        }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("net", help="List the accepted terminals and bindings on a net").add_argument("name")
    commands.add_parser("device", help="Show a site or logical member and its terminals").add_argument("name")
    near = commands.add_parser("near", help="Locate devices and pads near a Metal-photo pixel")
    near.add_argument("x", type=float)
    near.add_argument("y", type=float)
    near.add_argument("--radius", type=float, default=100, help="Search radius in pixels (default: 100)")
    commands.add_parser("export", help="Write the full netlist as JSON to standard output")
    args = parser.parse_args()

    try:
        netlist = DieNetlist()
        if args.command == "near":
            result = netlist.near(args.x, args.y, args.radius)
        elif args.command == "export":
            result = netlist.export()
        elif args.command == "net":
            result = netlist.net(args.name)
        else:
            result = netlist.device(args.name)
    except (KeyError, OSError, ValueError) as error:
        parser.exit(2, f"{parser.prog}: {error}\n")
    print(json.dumps(result, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()
