# Helpcenter KB Schema

Schema for uploading NICE CXone Help Center articles to the `helpcenter_docs` KB collection.

## cxone-kb Command

> **Note**: There is no dedicated `helpcenter_docs` collection. Entries go into `work_history` with `[helpcenter]` prefix in description. Source type `helpcenter` is not supported — use `local_chat` + source URL.

```bash
cxone-kb put \
  -i "helpcenter-<slug>" \
  -c work_history \
  -desc "[helpcenter] <Page Title>" \
  -cont "<full page content as markdown>" \
  -t <team> \
  -d <domain> \
  -cat infrastructure \
  -w DX \
  -st local_chat \
  -su <full_url>
```

## Entry ID Convention

Use a stable slug derived from the URL path:
- `helpcenter-dx-overview`
- `helpcenter-manage-routing`
- `helpcenter-web-chat-sdk`
- `helpcenter-mobile-sdk`

This allows idempotent re-uploads (same `-i` overwrites existing entry).

## Valid Field Values

### Domains (`-d`) — valid values only

| Value | Pages |
|---|---|
| `dx-platform` | DX overview, routing, users/roles, entry points, Guide |
| `dx-chat` | Web Chat SDK, JS customization, BYOC, Mobile SDK, all social channels |

### Categories (`-cat`) — valid values only

| Value | Use for |
|---|---|
| `infrastructure` | All helpcenter docs (setup, config, SDK, channels) |

### Teams (`-t`) — valid values only

| Value | Pages |
|---|---|
| `dx_platform` | Core DX, routing, Guide, users |
| `dx_chat` | Chat SDK, JS customization, BYOC, Mobile SDK, social channels |

## How MI Matcher Uses This Collection

Search helpcenter entries in `work_history` using the `[helpcenter]` prefix during step 4:

```bash
cxone-kb list -c work_history -s "[helpcenter] <symptom or service>" -l 5 -j
```

Helpcenter results help identify:
- Configuration prerequisites that may not be met
- Known limitations that could cause the observed behavior
- Channel-specific setup requirements

## Refresh Process

To update a page (manual):
1. Fetch the updated URL
2. Re-run `cxone-kb put` with the same `-i` ID — it overwrites the existing entry
3. No need to delete first
