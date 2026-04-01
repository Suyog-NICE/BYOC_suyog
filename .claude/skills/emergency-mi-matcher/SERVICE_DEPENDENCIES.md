# Service Dependency Map

Look up the affected service to find upstream (potential root cause) and downstream (cascade impact) dependencies.

## Application Services

```
platform-backend
  upstream:  RDS (MySQL), OpenSearch, Valkey (Redis), S3
  downstream: channel-integration-chat, channel-integration-email,
              routing-integration, entity-management-integration, mobile-sdk-api
  notes: Core service — outage here affects nearly everything

channel-integration-chat
  upstream:  platform-backend, lambda-chat-gateway, Valkey
  downstream: chat-window, webchat, livechat
  notes: All chat channel processing

lambda-chat-gateway
  upstream:  API Gateway, platform-backend
  downstream: channel-integration-chat
  notes: Entry point for all chat traffic

channel-integration-email
  upstream:  platform-backend, SES/email providers
  downstream: email delivery
  notes: Email channel processing

routing-integration
  upstream:  platform-backend, ACD/routing engine
  downstream: contact routing, agent assignment
  notes: Routes contacts to skilled agents

entity-management-integration
  upstream:  platform-backend
  downstream: customer data, CRM integrations

mobile-sdk-api
  upstream:  platform-backend, channel-integration-chat
  downstream: mobile SDK clients

chat-window
  upstream:  lambda-chat-gateway, CDN (CloudFront)
  downstream: end-user chat UI
  notes: Frontend — issues usually CDN or JS errors

voice/ACD
  upstream:  carrier networks, SBC, telephony infra
  downstream: agent desktop (MAX), WFM, recording
  notes: Separate infra from DFO — engage Voice Operations

WFM (Workforce Management)
  upstream:  ACD data feeds, platform APIs
  downstream: scheduling, forecasting, adherence
  notes: Check ingestion pipelines
```

## Shared Infrastructure

These affect multiple services simultaneously:

| Component | Used by |
|---|---|
| RDS (MySQL) | platform-backend, most microservices |
| OpenSearch | search, analytics, logging |
| Valkey (Redis) | caching, sessions, pub/sub |
| S3 | file storage, attachments, recordings |
| SQS | async message processing |
| CloudFront | static assets, chat-window |
