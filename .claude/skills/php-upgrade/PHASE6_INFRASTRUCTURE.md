# Phase 6: Infrastructure Preparation

## Goal

Ensure the infrastructure is ready to run platform-backend on the target PHP version: Docker images exist and are compatible, CI pipelines can build with the new version, and deployment configurations across all environments (dev through production) are prepared.

**This phase can begin as soon as Phase 2 completes** - it does not depend on code changes from Phases 3-5.

## Inputs

- Source and target PHP versions
- JIRA ticket ID

## Step 1: Docker Image Analysis

### Check if target PHP image exists

Inspect the `docker` repository (in `repos/docker` or clone via gh):

```bash
# Check locally first
ls repos/docker 2>/dev/null

# If not present
cd repos && gh repo clone BrandEmbassy/docker && cd ..
```

Find the PHP-related Dockerfiles:

```bash
# Search for PHP Dockerfiles
find repos/docker -name 'Dockerfile*' | xargs grep -l 'php' 2>/dev/null

# Or via GitHub API if not cloned
gh api repos/BrandEmbassy/docker/git/trees/master?recursive=1 \
  --jq '.tree[].path | select(test("php|PHP"))'
```

### Compare Dockerfiles

If a Dockerfile for the target PHP version exists, compare it against the source version's Dockerfile:

```bash
diff repos/docker/path/to/php<source>/Dockerfile repos/docker/path/to/php<target>/Dockerfile
```

Check for:
- **Missing PHP extensions** that platform-backend requires (apcu, bcmath, curl, gd, gmp, intl, mbstring, openssl, pcntl, pdo_mysql, relay, tokenizer, xml, zip, imagick)
- **Missing system packages** (libraries, tools)
- **Different base image** (Alpine vs Debian, version differences)
- **Missing configuration** (php.ini settings, memory limits, etc.)
- **Relay extension** - this is critical and may not be available for the target PHP version yet

### If target PHP image does NOT exist

Document what needs to be created:
1. Base PHP image with all required extensions
2. Development image (with xdebug, etc.)
3. CI image (with testing tools)
4. Production image (optimized)

Create a report but do NOT create the Dockerfiles - flag for manual handling.

## Step 2: Cross-Organization Infrastructure Search

Search across BrandEmbassy GitHub org for all infrastructure references to the PHP version:

```bash
# Search infra-ci for PHP version references
gh search code "php <source-version>" --repo BrandEmbassy/infra-ci --json path,textMatches
gh search code "php<source-short>" --repo BrandEmbassy/infra-ci --json path,textMatches

# Search infra-ansible
gh search code "php <source-version>" --repo BrandEmbassy/infra-ansible --json path,textMatches
gh search code "php_version" --repo BrandEmbassy/infra-ansible --json path,textMatches

# Search docker repo
gh search code "php:<source-version>" --repo BrandEmbassy/docker --json path,textMatches

# Broad search across the org
gh search code "php <source-version>" --owner BrandEmbassy --json repository,path --limit 50
gh search code "PHP_VERSION" --owner BrandEmbassy --json repository,path --limit 50
```

**Important:** GitHub code search has rate limits. Batch queries and use specific search terms.

## Step 3: Analyze infra-ci

Clone or fetch infra-ci:
```bash
ls repos/infra-ci 2>/dev/null || (cd repos && gh repo clone BrandEmbassy/infra-ci)
```

Look for:
- **Jenkins pipeline definitions** referencing PHP version
- **Docker image tags** used in CI jobs for platform-backend
- **Build scripts** that specify PHP version
- **Test configurations** that reference PHP version

```bash
grep -rn 'php.*<source-version>\|PHP.*<source-version>\|php<source-short>' \
  repos/infra-ci/ --include='*.yml' --include='*.yaml' --include='*.groovy' \
  --include='*.sh' --include='*.json' --include='*.tf'
```

Document all locations that need updating for the target version. For each:
- File path
- Current value
- Required change
- Whether it should reference both versions (parallel support) or just the target

## Step 4: Analyze infra-ansible

```bash
ls repos/infra-ansible 2>/dev/null || (cd repos && gh repo clone BrandEmbassy/infra-ansible 2>/dev/null)

# If accessible, search for PHP version references
grep -rn 'php.*<source-version>\|PHP.*<source-version>\|php_version' \
  repos/infra-ansible/ --include='*.yml' --include='*.yaml' --include='*.j2' \
  --include='*.cfg' --include='*.conf'
```

Look for:
- **Ansible roles** for PHP installation/configuration
- **Environment-specific variables** (`group_vars/`, `host_vars/`)
- **Deployment playbooks** referencing PHP version
- **Configuration templates** (`.j2` files) with PHP version

## Step 5: Environment Rollout Plan

Document the deployment strategy across environments:

```markdown
### Environment Rollout Order
1. DEV (NA1) - First deployment, validate basic functionality
2. TEST (NA1) - Run integration/E2E test suites
3. STAGING (NA1) - Full pre-production validation
4. PERF (NA1) - Performance benchmarking against source version
5. PREPRO (VF) - VF-specific validation
6. PROD (NA1) - First production region
7. Remaining PROD regions - Rolling deployment
```

For each environment tier, document:
- What infrastructure changes are needed
- Whether both PHP versions will run simultaneously
- Rollback procedure (switch back to source version image)

## Step 6: Produce Output

Create `tasks/<jira-id>/php-upgrade/infrastructure-status.md`:

```markdown
# Infrastructure Preparation Status

## Docker Images
| Image | Status | Notes |
|-------|--------|-------|
| php-<target>-base | Exists / Missing | Missing extensions: ... |
| php-<target>-dev | Exists / Missing | ... |
| php-<target>-ci | Exists / Missing | ... |

## Docker Image Compatibility
| Component | Source Image | Target Image | Diff |
|-----------|-------------|-------------|------|
| PHP extensions | [list] | [list] | Missing: relay |
| System packages | [list] | [list] | Missing: libfoo |
| php.ini settings | [diff] | [diff] | ... |

## infra-ci Changes Needed
| File | Line | Current | Required | PR |
|------|------|---------|----------|-----|
| path/to/file | 42 | php:8.2 | php:8.4 | - |

## infra-ansible Changes Needed
| File | Line | Current | Required | PR |
|------|------|---------|----------|-----|
| roles/php/vars | 5 | 8.2 | 8.4 | - |

## Cross-Org References Found
| Repository | File | Context |
|-----------|------|---------|
| BrandEmbassy/foo | ci.yml | PHP version in CI matrix |

## PRs Created
| Repository | PR | Description |
|-----------|-----|-------------|
| docker | #X | Add PHP <target> image / update image |
| infra-ci | #Y | Update CI pipeline for PHP <target> |

## Manual Steps Required
- [ ] Verify Relay extension availability for PHP <target>
- [ ] Performance baseline comparison
- [ ] Production deployment plan approval
```

## Important Notes

- **Do NOT modify production deployment configurations** without explicit user approval
- Infrastructure PRs should support BOTH PHP versions during the transition period
- Document rollback procedures for each environment
- The Relay extension is critical and may be a blocker - verify availability early
- If infra-ansible is not accessible (private/restricted), document what needs to be checked and flag for manual handling
