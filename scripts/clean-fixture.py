#!/usr/bin/env python3
"""Cleans the output of `system_profiler -json` for use as test data.

    system_profiler -json SPHardwareDataType SPPowerDataType ... | scripts/clean-fixture.py > fixture.json

Only the keys listed here are kept. Everything else, serial numbers, UUIDs, addresses, names of
people, networks and profiles among it, never reaches the file, also when a later macOS adds more.
"""
import json
import sys

KEEP = {
    "activation_lock_status", "machine_model", "machine_name", "model_number", "chip_type", "cpu_type",
    "ibridge_secure_boot", "ibridge_sb_sip", "ibridge_sb_ssv",
    "dimm_type", "dimm_manufacturer",
    "sppci_model", "sppci_cores",
    "smart_status", "detachable_drive", "size_in_bytes",
    "sppower_battery_health_info", "sppower_battery_cycle_count", "sppower_battery_health",
    "sppower_battery_health_maximum_capacity",
    "controller_properties", "controller_state",
    "spconfigprofile_install_source", "_items",
}


def clean(value):
    if isinstance(value, dict):
        return {key: clean(item) for key, item in value.items() if key in KEEP}
    if isinstance(value, list):
        return [clean(item) for item in value]
    return value


root = json.load(sys.stdin)
json.dump({kind: clean(items) for kind, items in root.items()}, sys.stdout, indent=1, sort_keys=True)
print()
