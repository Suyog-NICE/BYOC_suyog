#!/usr/bin/env python3
"""
Determine which Composer packages can safely bump their PHP version constraint
based on whether their entire transitive dependent chain leads only to a single
root app (e.g. platform-backend).

Reads the tier JSON output from composer-upgrade-order.py.

Usage:
    python3 composer-safe-to-bump.py [--input FILE] [--root PACKAGE] [--json]

    --input   Path to tier JSON (default: composer-upgrade-order-output.json)
    --root    The root app package to check against (default: brandembassy/platform-backend)
    --json    Output machine-readable JSON instead of text

Examples:
    # Which packages only lead to platform-backend?
    python3 composer-safe-to-bump.py

    # Which packages only lead to channel-integrations?
    python3 composer-safe-to-bump.py --root brandembassy/channel-integrations

    # JSON output for further processing
    python3 composer-safe-to-bump.py --json
"""

import argparse
import json
import sys


def load_tiers(path):
    with open(path) as f:
        return json.load(f)


def find_root_dependents(pkg, pkg_dependents, tier1_names, cache, visiting=None):
    if pkg in cache:
        return cache[pkg]
    if pkg in tier1_names:
        cache[pkg] = {pkg}
        return {pkg}
    if visiting is None:
        visiting = set()
    if pkg in visiting:
        return set()
    visiting.add(pkg)
    roots = set()
    for dep in pkg_dependents.get(pkg, set()):
        roots |= find_root_dependents(dep, pkg_dependents, tier1_names, cache, visiting)
    cache[pkg] = roots
    return roots


def classify_packages(tiers, root_package):
    tier1_names = {p["package"] for p in tiers["tier_1"]}

    pkg_dependents = {}
    for pkgs in tiers.values():
        for p in pkgs:
            pkg_dependents[p["package"]] = set(p["direct_dependents"])

    cache = {}
    safe = []
    mixed = []

    for tier_key in sorted(tiers.keys(), key=lambda k: int(k.split("_")[1])):
        if tier_key == "tier_1":
            continue
        for p in tiers[tier_key]:
            name = p["package"]
            roots = find_root_dependents(name, pkg_dependents, tier1_names, cache)
            if roots == {root_package}:
                safe.append({
                    "package": name,
                    "repo": p["repo"],
                    "php_constraint": p["php_constraint"],
                    "direct_dependents": p["direct_dependents"],
                })
            elif root_package in roots:
                mixed.append({
                    "package": name,
                    "repo": p["repo"],
                    "php_constraint": p["php_constraint"],
                    "also_used_by": sorted(roots - {root_package}),
                })

    return safe, mixed


def main():
    parser = argparse.ArgumentParser(description="Find packages safe to bump PHP constraint")
    parser.add_argument("--input", default="composer-upgrade-order-output.json",
                        help="Path to tier JSON from composer-upgrade-order.py")
    parser.add_argument("--root", default="brandembassy/platform-backend",
                        help="Root app package to check against")
    parser.add_argument("--json", action="store_true", help="Output JSON")
    args = parser.parse_args()

    tiers = load_tiers(args.input)
    safe, mixed = classify_packages(tiers, args.root)

    if args.json:
        print(json.dumps({"safe_to_bump": safe, "mixed": mixed}, indent=2))
    else:
        print(f"\n=== SAFE TO BUMP (only reach {args.root}): {len(safe)} packages ===\n")
        for p in safe:
            print(f"  {p['package']}  (php: {p['php_constraint']})")
            print(f"    repo: {p['repo']}")
            print(f"    dependents: {', '.join(p['direct_dependents'])}")
            print()

        print(f"=== MIXED ({args.root} + other tier-1 apps): {len(mixed)} packages ===\n")
        for p in mixed:
            print(f"  {p['package']}  (php: {p['php_constraint']})")
            print(f"    repo: {p['repo']}")
            print(f"    also used by: {', '.join(p['also_used_by'])}")
            print()


if __name__ == "__main__":
    main()
