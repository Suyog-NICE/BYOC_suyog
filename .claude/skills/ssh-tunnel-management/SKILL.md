---
name: "SSH Tunnel Management"
description: "Establish, verify, and manage SSH tunnels to Digital environments for accessing internal services (sql-select, etc.)"
when_to_use: "When needing to connect to internal Digital environment services that require an SSH tunnel, including checking tunnel status, establishing new tunnels, or troubleshooting connectivity"
allowed-tools: "Bash"
---

# SSH Tunnel Management

## TL;DR

Digital environment internal services are accessible only through SSH tunnels. Each environment has a bastion host and a local port mapping. This skill covers establishing, verifying, and managing those tunnels.

## Environment Connection Map

### How environment keys work

- Region prefix in internal hostnames: `do`=DEV, `to`=TEST, `so`=STAGING, `ao`=NA1 PROD, `aa`=AU1 PROD, `al`=UK1 PROD, `am`=CA1 PROD, `aj`=JP1 PROD
- Internal hostname pattern: `<region_id>-de-<service>.digeng.<env>.internal`
- Port pattern for tunnel: use the port from `environments.yml` `sshTunnel` field

### Verified environment connection details

| Environment | Internal service hostname | Bastion IP | Tunnel port |
|---|---|---|---|
| DEV (NA1) | `do-de-sql-select.digeng.dev.internal` | `34.212.153.83` | `10001` |
| TEST (NA1) | `to-de-sql-select.digeng.test.internal` | `34.214.167.40` | `20001` |
| STAGING (NA1) | `so-de-sql-select.digeng.staging.internal` | `34.223.231.181` | `30001` |
| PROD NA1 | `ao-de-sql-select.digeng.prod.internal` | `34.223.136.16` | `43005` |
| PROD AU1 | `aa-de-sql-select.digeng.prod.internal` | `13.236.192.208` | `43001` |
| PROD UK1 | `al-de-sql-select.digeng.prod.internal` | `18.132.188.122` | `43006` |
| PROD CA1 | `am-de-sql-select.digeng.prod.internal` | `15.222.166.11` | `43002` |
| PROD JP1 | `aj-de-sql-select.digeng.prod.internal` | `54.248.0.166` | `43004` |
| **PROD EU1** | SSH remote exec only — see [EU1 section](#prod-eu1--legacy-be-stack) | `54.75.213.230` | N/A |

> **Source of truth**: `BrandEmbassy/developers-manifest/devops/environments.yml` (fetch with `gh api repos/BrandEmbassy/developers-manifest/contents/devops/environments.yml --jq '.content' | base64 -d`). Always check this file for AE1, JO1, KR1, ZA1, SOV AU2/EU2/UK2 and other environments not listed above.

---

## Checking Tunnel Status

```bash
# Check if a tunnel port is open locally
lsof -i :<PORT>

# Example — check NA1 PROD tunnel (port 43005)
lsof -i :43005
```

If the command returns output, the tunnel is active. If it returns nothing, the tunnel is not running.

---

## Establishing an SSH Tunnel

### Standard IC environment tunnel (background, persistent)

```bash
ssh -o ServerAliveInterval=30 \
    -o StrictHostKeyChecking=no \
    -o BatchMode=yes \
    -A -L <PORT>:<INTERNAL_HOST>:443 \
    -N -f \
    <username>@<BASTION_IP>
```

**Flags explained:**
- `-o ServerAliveInterval=30` — sends keepalive every 30s to prevent silent drops
- `-o StrictHostKeyChecking=no` — skips host key verification (needed for new/unfamiliar bastions)
- `-o BatchMode=yes` — disables interactive prompts; fails immediately if auth fails instead of hanging
- `-A` — forwards SSH agent (needed if internal hops require your key)
- `-L <PORT>:<INTERNAL_HOST>:443` — local port forward: `localhost:<PORT>` → `<INTERNAL_HOST>:443`
- `-N` — don't execute remote command (tunnel only)
- `-f` — fork to background after authentication

### Example — NA1 PROD sql-select tunnel

```bash
ssh -o ServerAliveInterval=30 -o StrictHostKeyChecking=no -o BatchMode=yes \
    -A -L 43005:ao-de-sql-select.digeng.prod.internal:443 \
    -N -f your-username@34.223.136.16
```

After running, verify with `lsof -i :43005`.

### Example — DEV sql-select tunnel

```bash
ssh -o ServerAliveInterval=30 -o StrictHostKeyChecking=no -o BatchMode=yes \
    -A -L 10001:do-de-sql-select.digeng.dev.internal:443 \
    -N -f your-username@34.212.153.83
```

---

## Port Already in Use

If a previous tunnel is still running on the port:

```bash
# Find the PID using the port
lsof -i :<PORT> -t

# Kill the process
kill $(lsof -i :<PORT> -t)

# Wait a moment, then re-establish
sleep 1
ssh ... -N -f ...
```

---

## PROD EU1 — Legacy BE Stack

PROD EU1 uses a legacy BE architecture. The internal `sql-select` service is **not reachable via local SSH port-forwarding** — the ELB at EU1's bastion redirects all HTTPS/HTTP traffic to the main application regardless of the `Host` header.

**Solution: SSH remote command execution directly on the bastion.**

```bash
# Run curl on the EU1 bastion — it reaches sql-select via internal DNS
ssh -o StrictHostKeyChecking=no -o BatchMode=yes <username>@54.75.213.230 \
  'curl -s -H "Content-Type: application/json" \
   -d "{\"query\": \"SELECT ...\", \"database\": \"be_com\", \"host\": \"platform\"}" \
   http://sql-select.prod.eu-west-1.aws.be.loc/'
```

**Key differences vs IC environments:**

| | IC environments | BE EU1 |
|---|---|---|
| Protocol | HTTPS | HTTP |
| Access method | Local SSH tunnel | SSH remote exec on bastion |
| URL | `https://<prefix>-de-sql-select.digeng.prod.internal:<port>/` | `http://sql-select.prod.eu-west-1.aws.be.loc/` |
| Bastion | varies per region | `54.75.213.230` |

> Note: On EU1 bastion, curl calls the `sql-select` service via the internal BE network. You do NOT need `-k` (HTTP, not HTTPS). Use standard JSON escaping for the `-d` payload since it runs in a remote shell.

---

## Connecting to Services Through Established Tunnel

Once the tunnel is running, services on the remote host are accessible at `localhost:<PORT>` with the internal hostname resolved via `--resolve`:

```bash
# sql-select API through tunnel (HTTPS with --resolve)
curl -sk \
  --resolve "ao-de-sql-select.digeng.prod.internal:43005:127.0.0.1" \
  -X POST "https://ao-de-sql-select.digeng.prod.internal:43005/" \
  -H "Content-Type: application/json" \
  -d '{"query": "SELECT 1", "database": "be_com", "host": "platform"}'
```

The `--resolve` flag tells curl to use `127.0.0.1` for the internal hostname, so TLS SNI matches and the tunnel forwards the request correctly.

---

## Troubleshooting

### `Connection refused` / `Connection timed out`

1. Check if tunnel is active: `lsof -i :<PORT>`
2. If not active, establish it using the commands above
3. If active but still failing:
   - Verify the tunnel port matches what the service expects
   - Check that you're using `-k` (skip TLS) or `--resolve` correctly
   - Try re-establishing the tunnel — it may have silently dropped

### `Host key verification failed`

```
Host key verification failed.
```

Add `-o StrictHostKeyChecking=no` to the ssh command. This is safe for internal bastions.

### `Permission denied (publickey)`

- Your SSH key is not authorized on the bastion
- Check that your `~/.ssh/id_rsa` or `~/.ssh/id_ed25519` is added to `ssh-agent`: `ssh-add -l`
- Verify your key is added to the bastion's `authorized_keys` (contact DevOps)

### `bind: Address already in use`

The port is occupied by a previous tunnel or another process. Kill it:
```bash
kill $(lsof -i :<PORT> -t) && sleep 1
```
Then re-establish the tunnel.

### EU1: `302 Found` or HTML response instead of JSON

You're hitting the ELB instead of sql-select. Use SSH remote exec pattern (see EU1 section above). Do **not** try to establish a local tunnel for EU1.

---

## Asking the User to Establish a Tunnel

When you need a tunnel established (e.g., before running SQL queries), present this to the user:

```
To access <ENVIRONMENT_NAME>, I need an SSH tunnel.
Please run the following command (replacing <username> with your username):

ssh -o ServerAliveInterval=30 -o StrictHostKeyChecking=no -o BatchMode=yes \
    -A -L <PORT>:<INTERNAL_HOST>:443 \
    -N -f <username>@<BASTION_IP>

Once done, let me know and I'll proceed.
```

**Always ask the user to establish tunnels** — do not attempt to establish tunnels yourself without user confirmation, as it requires their SSH credentials.
