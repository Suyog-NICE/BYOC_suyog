# Incident Schema for KB Storage

After an emergency is resolved, store it in KB with structured metadata for better future matching.

## Template

```bash
cxone-kb put \
  -c work_history \
  -desc "[YYYY-MM-DD] - CASE_NUMBER - Short title" \
  -cont "<full incident content>" \
  -t <team> \
  -d <domain> \
  -cat <category> \
  -w DX \
  -st confluence \      # optional: omit if no Confluence page exists
  -su <confluence_url>  # optional: only include when -st is provided
```

## Valid Field Values

### Categories (`-cat`)

| Value | When to use |
|---|---|
| `deployment_failure` | Bad deployment, config change, failed rollout |
| `infrastructure_failure` | AWS, RDS, Valkey, OpenSearch, S3, SQS outage |
| `capacity_exhaustion` | CPU, memory, connections, queue depth limits |
| `dependency_failure` | Third-party or upstream service failure |
| `data_corruption` | Bad data, migration issue, inconsistent state |
| `configuration_error` | Wrong config, feature toggle, environment mismatch |
| `security_incident` | Unauthorized access, credential compromise |
| `network_failure` | DNS, load balancer, VPN, connectivity |
| `application_bug` | Code defect causing production impact |
| `customer_side` | Customer configuration or integration issue |

### Domains (`-d`)

| Value | Services |
|---|---|
| `dx-platform` | platform-backend, core APIs |
| `dx-chat` | channel-integration-chat, lambda-chat-gateway, chat-window |
| `dx-email` | channel-integration-email |
| `dx-routing-integration` | routing-integration |
| `dx-entity-management-integration` | entity-management-integration |
| `VC` | Voice, ACD, MAX, telephony |
| `IFM` | WFM, workforce management |

### Teams (`-t`)

| Value | Responsibility |
|---|---|
| `dx_devops` | Infrastructure, deployments, database, AWS |
| `dx_platform` | platform-backend, core API issues |
| `dx_chat` | Chat channel services |
| `dx_channels` | Non-chat channel integrations |
| `dx_mobile_sdk` | Mobile SDK issues |
