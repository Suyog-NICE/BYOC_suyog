---
name: "Act: Run GitHub Actions Locally"
description: "Run and test GitHub Actions workflows locally using nektos/act with Docker containers"
when_to_use: "When the user wants to test, debug, or run GitHub Actions workflows locally instead of pushing to GitHub, or asks about the 'act' tool"
allowed-tools: "Bash, Read, Edit, Write, Glob, Grep"
---

# Act: Run GitHub Actions Locally

## Purpose

`act` (https://github.com/nektos/act) runs GitHub Actions workflows locally using Docker containers. It reads `.github/workflows/` files, pulls/builds required images, and executes jobs in containers with environment variables and filesystem matching GitHub's runners.

**Two main use cases:**
1. **Fast Feedback** - Test workflow changes locally without commit/push cycles
2. **Local Task Runner** - Use GitHub Actions workflows as a local task runner (replacement for Makefiles)

## Prerequisites

- Docker must be running
- `act` installed (via `brew install act`, `gh extension install nektos/gh-act`, or other package managers)

## Core Commands

### Running Events

```bash
# Run all workflows triggered by push (default event)
act

# Run specific event
act push
act pull_request
act schedule
act workflow_dispatch

# List workflows for an event (dry-run)
act -l pull_request
```

### Targeting Specific Workflows and Jobs

```bash
# Run specific workflow file
act -W '.github/workflows/checks.yml'

# Run all workflows in a directory
act -W '.github/workflows/'

# Run specific job by name (across all workflows)
act -j 'test'
```

### Providing Event Payloads

Use `-e` to pass a JSON event file when workflows depend on event properties:

```bash
act pull_request -e event.json
```

**pull_request event** (`event.json`):
```json
{
  "pull_request": {
    "head": { "ref": "feature-branch" },
    "base": { "ref": "main" }
  }
}
```

**push with tag** (`event.json`):
```json
{ "ref": "refs/tags/v1.0.0" }
```

**workflow_dispatch with inputs** (`payload.json`):
```json
{ "inputs": { "NAME": "Manual Workflow", "ENVIRONMENT": "staging" } }
```

### Secrets and Variables

```bash
# Provide secret inline
act -s MY_SECRET=some-value

# Secure prompt (not saved in shell history)
act -s MY_SECRET

# Load secrets from file (.env format)
act --secret-file my.secrets

# GITHUB_TOKEN (use gh CLI for automatic token)
act -s GITHUB_TOKEN="$(gh auth token)"

# Repository variables (${{ vars.VARIABLE }})
act --var VARIABLE=some-value
act --var-file my.variables

# Inputs for workflow_dispatch
act --input NAME=some-value
act --input-file my.input
```

### Runner Images

Default runner images are intentionally incomplete. Three tiers available:

| Runner | Micro (default) | Medium | Large (full GitHub match) |
|--------|---------|--------|-------|
| `ubuntu-latest` | `node:16-buster-slim` | `catthehacker/ubuntu:act-latest` | `catthehacker/ubuntu:full-latest` |
| `ubuntu-22.04` | `node:16-bullseye-slim` | `catthehacker/ubuntu:act-22.04` | `catthehacker/ubuntu:full-22.04` |
| `ubuntu-24.04` | `node:16-bookworm-slim` | `catthehacker/ubuntu:act-24.04` | `catthehacker/ubuntu:full-24.04` |

> **Note:** Micro images use Node.js 16 which is EOL. These are the upstream `act` defaults -- consider using Medium images instead. Available image tags: [catthehacker/docker_images](https://github.com/catthehacker/docker_images).

```bash
# Use alternative runner image
act -P ubuntu-latest=catthehacker/ubuntu:act-latest

# Multiple platform overrides
act -P ubuntu-22.04=catthehacker/ubuntu:act-22.04 -P ubuntu-latest=catthehacker/ubuntu:act-latest

# Run directly on host (no Docker)
act -P ubuntu-latest=-self-hosted
```

### Matrix Selection

```bash
# Run only specific matrix values
act push --matrix node:18
act push --matrix node:18 --matrix os:ubuntu-latest
```

### Performance & Offline Mode

```bash
# Offline mode: use cached actions/images, avoid pulls
act --action-offline-mode

# Don't pull images (use local)
act --pull=false

# Enable artifact server
act --artifact-server-path "$PWD/.artifacts"
```

## Configuration File (.actrc)

Persistent configuration: one argument per line, searched in XDG config, HOME, then invocation directory.

```
--container-architecture=linux/amd64
--action-offline-mode
-P ubuntu-latest=catthehacker/ubuntu:act-latest
```

## Skipping Jobs/Steps Locally

### Skip a job (use event property):

```yaml
jobs:
  deploy:
    if: ${{ !github.event.act }}
    runs-on: ubuntu-latest
```

With `event.json`: `{ "act": true }` and run: `act -e event.json`

### Skip a step (use ACT env var):

```yaml
- name: Post to Slack
  if: ${{ !env.ACT }}
  run: echo "Only runs on GitHub"
```

## Custom Container Engine

```bash
# Use podman
DOCKER_HOST='unix:///var/run/podman/podman.sock' act

# Remote Docker via SSH
DOCKER_HOST='ssh://user@host' act
```

## GitHub Enterprise

```bash
act --github-instance github.company.com
# Uses GITHUB_TOKEN secret for authentication
```

## Known Limitations

**Not supported / ignored by act:**
- `concurrency`, `run-name`, `job.permissions`, `job.timeout-minutes`
- `job.continue-on-error`, `job.environment` (deployment environment scoping)
- Step summaries (`GITHUB_STEP_SUMMARY`), problem matchers, annotations
- Run steps cancellation, OpenID Connect URL
- Docker context (`DOCKER_CONTEXT` env var)
- `systemd` (Docker containers vs full VMs)

**Artifacts:** Server not started automatically -- enable with `--artifact-server-path`. Supports `actions/upload-artifact@v3`/`v4` and `actions/download-artifact@v3`/`v4` within current run. Cross-run/repo downloads not supported.

## Troubleshooting

### `MODULE_NOT_FOUND` errors
Use medium/large runner images instead of micro defaults:
```bash
act -P ubuntu-latest=catthehacker/ubuntu:act-latest
```

### Schema validation errors
Install the GitHub Actions VSCode extension for better error messages before reporting act issues.

### Architecture mismatch (Apple Silicon)
```
--container-architecture=linux/amd64
```

## Quick Reference

| Task | Command |
|------|---------|
| Run push workflows | `act` |
| Run PR workflows | `act pull_request` |
| List workflows | `act -l` |
| Specific workflow | `act -W .github/workflows/ci.yml` |
| Specific job | `act -j test` |
| With secrets | `act -s GITHUB_TOKEN="$(gh auth token)"` |
| With event data | `act -e event.json` |
| Offline mode | `act --action-offline-mode` |
| Better runner | `act -P ubuntu-latest=catthehacker/ubuntu:act-latest` |
| Dry run (list) | `act -l push` |

## Documentation

Full documentation: https://nektosact.com
Source: https://github.com/nektos/act
