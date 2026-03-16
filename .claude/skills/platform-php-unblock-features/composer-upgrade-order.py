#!/usr/bin/env python3
"""
Compute the bottom-up PHP version bump order for all Composer packages
in the BrandEmbassy GitHub organization.

Tier 1 = packages with no intra-org dependents (can bump first)
Tier 2 = packages whose dependents are all in tier 1
...and so on until all packages are assigned a tier.

Usage:
    python3 composer-upgrade-order.py [--org ORG] [--json]

Requires: gh CLI authenticated with access to the org.
"""

import json, subprocess, sys, base64
from collections import defaultdict, deque

ORG = sys.argv[sys.argv.index("--org") + 1] if "--org" in sys.argv else "BrandEmbassy"
OUTPUT_JSON = "--json" in sys.argv


def gh(args, timeout=30):
    r = subprocess.run(["gh"] + args, capture_output=True, text=True, timeout=timeout)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip())
    return r.stdout.strip()


# 1. List all repos
print("Listing repos...", file=sys.stderr)
repo_names = gh(["api", f"orgs/{ORG}/repos", "--paginate", "-q", ".[].full_name"], timeout=120).splitlines()
print(f"Found {len(repo_names)} repos. Fetching composer.json...", file=sys.stderr)

# 2. Fetch composer.json from each
package_to_repo = {}
php_constraints = {}
raw_requires = {}

for i, repo in enumerate(repo_names):
    if (i + 1) % 25 == 0:
        print(f"  {i+1}/{len(repo_names)}...", file=sys.stderr)
    try:
        content_b64 = gh(["api", f"repos/{repo}/contents/composer.json", "-q", ".content"])
        composer = json.loads(base64.b64decode(content_b64))
    except Exception:
        continue

    name = composer.get("name")
    if not name:
        continue

    package_to_repo[name] = repo
    reqs = list(composer.get("require", {}).keys()) + list(composer.get("require-dev", {}).keys())
    raw_requires[name] = reqs
    php_constraints[name] = composer.get("require", {}).get("php", "not specified")

print(f"Found {len(package_to_repo)} Composer packages.", file=sys.stderr)

# 3. Build intra-org dependency graph
org_pkgs = set(package_to_repo.keys())
depends_on = {}
for pkg, reqs in raw_requires.items():
    depends_on[pkg] = {r for r in reqs if r in org_pkgs and r != pkg}

# 4. Build reverse graph (direct dependents)
depended_by = defaultdict(set)
for pkg, deps in depends_on.items():
    for d in deps:
        depended_by[d].add(pkg)

# 5. Compute tiers via modified Kahn's algorithm
# Tier 1: packages with no intra-org dependents
# Tier N: packages whose dependents are all in tiers < N
tier_of = {}
remaining = set(org_pkgs)
current_tier = 1

while remaining:
    # Find packages whose all dependents are already assigned a tier
    ready = set()
    for pkg in remaining:
        dependents = depended_by.get(pkg, set())
        if all(d in tier_of for d in dependents):
            ready.add(pkg)

    if not ready:
        # Cycle detection - remaining packages form a cycle
        print(f"WARNING: Dependency cycle detected among: {sorted(remaining)}", file=sys.stderr)
        for pkg in remaining:
            tier_of[pkg] = current_tier
        break

    for pkg in ready:
        tier_of[pkg] = current_tier
    remaining -= ready
    current_tier += 1

# 6. Build output grouped by tier
tiers = defaultdict(list)
for pkg, tier in sorted(tier_of.items(), key=lambda x: (x[1], x[0])):
    blockers = sorted(depended_by.get(pkg, set()) & org_pkgs)
    tiers[tier].append({
        "package": pkg,
        "repo": package_to_repo[pkg],
        "php_constraint": php_constraints.get(pkg, "not specified"),
        "direct_dependents": blockers,
        "dependent_count": len(blockers),
    })

if OUTPUT_JSON:
    output = {}
    for tier_num in sorted(tiers.keys()):
        output[f"tier_{tier_num}"] = tiers[tier_num]
    print(json.dumps(output, indent=2))
else:
    total_tiers = max(tiers.keys())
    print(f"\n{'='*70}")
    print(f"PHP VERSION BUMP ORDER -- {len(org_pkgs)} packages in {total_tiers} tiers")
    print(f"{'='*70}")
    print(f"Bump tier 1 first, then tier 2, etc.\n")

    for tier_num in sorted(tiers.keys()):
        pkgs = tiers[tier_num]
        print(f"--- TIER {tier_num} ({len(pkgs)} packages) ---")
        if tier_num == 1:
            print("  No intra-org dependents -- can bump immediately.\n")
        else:
            print(f"  Requires all tier 1..{tier_num-1} packages to be bumped first.\n")

        for p in pkgs:
            deps_str = ""
            if p["direct_dependents"]:
                deps_str = f"  blocked by: {', '.join(p['direct_dependents'])}"
            print(f"  {p['package']}")
            print(f"    repo: {p['repo']}")
            print(f"    php:  {p['php_constraint']}")
            if deps_str:
                print(f"   {deps_str}")
            print()
