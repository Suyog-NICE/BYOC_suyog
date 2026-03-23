---
name: "trc-analysis"
description: "Parse and analyze CXone Studio TRC (contact trace) files to reconstruct what happened during a Studio script execution"
when_to_use: "When investigating a support swarm or customer issue and a .TRC file is available as an artifact — to understand script flow, timeouts, variable state, and root cause"
allowed-tools: "Bash, Read, Grep"
---

# CXone Studio TRC File Analysis

## What is a TRC file?

A `.TRC` file is a **binary-serialized .NET object** (`VCAPI.TraceEventMessage[]`) exported from CXone Studio. It captures the full execution trace of a Studio script for a specific contact — every action taken, every variable value, and the final state snapshot.

**It is not human-readable directly.** Use the `strings` command to extract text content. Do not attempt to open it with Read or cat — large TRC files (300KB+) will hit token limits or produce garbage output.

## Step 1: Check file size and dump to readable text

Always start here — TRC files can be large:

```bash
wc -c "/path/to/file.TRC"
```

Then dump all readable strings, stripping commented-out script lines and blank lines (Studio embeds the full script source including commented-out variants — filtering them reduces noise significantly):

```bash
strings "/path/to/file.TRC" | grep -v "^//" | grep -v "^$" > /tmp/trc-readable.txt
wc -l /tmp/trc-readable.txt
```

Verify it's a valid TRC by checking the first few lines — you should see `VCAPI` and `TraceEventMessage`:

```bash
head -5 /tmp/trc-readable.txt
```

All subsequent steps operate on `/tmp/trc-readable.txt` for efficiency.

## Step 2: Identify key script actions and flow

```bash
grep -E "(ASKCALLER_DIGITAL|CallerResponded|Timeout|NoResponse|BEGIN|END|TRANSFER|REQSKILL|SNIPPET|SIGNAL)" /tmp/trc-readable.txt | head -40
```

Look for:
- `ASKCALLER_DIGITAL` — rich message / prompt sent to customer; parameters follow on the next lines (see Step 3)
- `CallerResponded` — customer responded within the timeout window ✅
- `BEGIN` / `END` — script start/end
- `TRANSFER` / `REQSKILL` — contact routed to agent

**On branch detection**: `Open`, `Default`, `Continue` appear constantly in SWITCH/IF source code and produce too much noise to grep for directly. Instead, look for the **absence** of `CallerResponded` after an `ASKCALLER_DIGITAL` — if it's not there, the script timed out and took the default branch.

## Step 3: Find ASKCALLER_DIGITAL timeout

```bash
grep -A5 "ASKCALLER_DIGITAL" /tmp/trc-readable.txt
```

The `ASKCALLER_DIGITAL` parameters appear in order:
1. Message/payload to send (e.g. `{richMediajson}`)
2. Result variable type (e.g. `RES`)
3. **Timeout in seconds** ← most important
4. Result variable name (e.g. `resultTesting`, but varies per customer script)

A timeout of `20` means the script only waits 20 seconds before moving on — far too short for a customer to read and click a rich message card. Recommended minimum is 120 seconds.

## Step 4: Discover variable names and read the final snapshot

Variable names are **customer-specific** — do not assume `rtn`, `resultTesting`, or `richmediajson` will exist. First discover what variables the script uses:

```bash
# Find all dynamic/variable declarations in the script source section
grep -E "^DYNAMIC |^[a-z][a-zA-Z]+ =" /tmp/trc-readable.txt | head -30
```

Then read the final variable snapshot (always at the end of the file):

```bash
tail -80 /tmp/trc-readable.txt
```

In the snapshot, look for:
- The result variable of `ASKCALLER_DIGITAL` (4th parameter from Step 3) — was it set?
- Any variable holding the customer's response or postback value
- Contact metadata: `contactid`, `channelid`, `customerid`, `email`, etc. — for Kibana cross-reference

## Step 5: Extract the rich message payload

Find the variable that holds the serialized JSON payload (often named something like `richmediajson`, `messageJson`, `pluginJson` — check Step 4 first):

```bash
grep -A2 "<payload-variable-name>" /tmp/trc-readable.txt  # Replace <payload-variable-name> with the variable name discovered in Step 4
```

This gives you the exact JSON sent to the customer. Verify it is structurally correct DFO PLUGIN format — common malformation: `"postback":"click-on-button-2"` as a nested string instead of a plain string value.

## Step 6: Extract timestamps for Kibana cross-reference

Timestamps are embedded as binary but some appear in ISO format in the contact/channel metadata section:

```bash
grep -E "[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}" /tmp/trc-readable.txt | head -20
```

Also extract contact and channel IDs for Kibana queries:

```bash
grep -E "(contactid|channelid|customerid|contactnumber|email|firstName|lastName|browser|ip)" /tmp/trc-readable.txt | head -20
```

Use `contactid` and the timestamps to find the exact window in Kibana for the full backend picture.

## Common Root Causes (examples from the wild)

This table reflects issues seen in real investigations — it will grow over time:

| Symptom | What to look for | Root cause |
|---|---|---|
| Button click "does nothing" | `ASKCALLER_DIGITAL` timeout = 20 | Timeout too short; script moved on before user clicked |
| Script took wrong path | No `CallerResponded` after `ASKCALLER_DIGITAL` | Customer didn't respond in timeout window; default branch taken |
| Malformed payload | Payload variable value in snapshot | Nested `"postback":"value"` string instead of plain string value |
| Contact closed too fast | Short gap between `ASKCALLER_DIGITAL` and `END` | Script flow after timeout leads immediately to contact closure |
| POSTBACK event ignored | Backend logs: "Ignoring event because: Event type is not supported" | Click arrived after contact closed; platform rejected the event type |

## Notes

- TRC files embed the **full script source** including all commented-out lines — always filter with `grep -v "^//"` before analyzing
- Variable names, action captions, and result variable names are **customer-specific** — discover them from the file rather than assuming names
- The final variable snapshot reflects state at the **last checkpoint**, not necessarily script end — a late-arriving response may appear in the snapshot even if the script had already moved on
- Cross-reference `contactid` and timestamps from the TRC with Kibana logs for the complete backend picture
