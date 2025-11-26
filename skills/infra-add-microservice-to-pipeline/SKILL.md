---
name: "Add Microservice to Deployment Pipeline"
description: "Create comprehensive deployment pipeline configuration across 4 infrastructure repositories (docker, infra-ci, infra-ansible, infra-terraform) with proper security, health checks, and environment-specific configuration"
when_to_use: "When creating a new microservice and need to add it to the Digital Engagement deployment pipeline across all infrastructure repositories"
allowed-tools: "Read, Edit, Write, Bash, Grep, Glob, AskUserQuestion"
---

# Add Microservice to Deployment Pipeline

**When to use**: When you need to add a new microservice to the Digital Engagement deployment pipeline across all infrastructure repositories.

**⚠️ CRITICAL WARNING**: This is a **HIGHLY COMPLEX** process involving changes across 4 major repositories with security, infrastructure, and deployment implications. **ALL resulting PRs MUST receive detailed human review from the DevOps team before merging.**

**Prerequisites**:
- Microservice repository exists (e.g., BrandEmbassy/dx-knowledge-base)
- Service name decided (e.g., "dx-knowledge-base")
- Service naming conventions:
  - Repository name: kebab-case (e.g., `dx-knowledge-base`)
  - Service type in configs: kebab-case (e.g., `dx-knowledge-base`)
  - Internal names: snake_case for ansible variables (e.g., `dxknowledgebase`)

## ⚠️ IMPORTANT: Ask User First!

**BEFORE starting any implementation, you MUST ask the user:**

1. **Which environments should this component be deployed to?**
   - Options: dev, test, staging, perf, qa, prod
   - Options: specific regions only (e.g., "QA only", "prod in all regions", etc.)
   - This determines which infra-ci deployment files to update
   - This determines which infra-terraform and infra-ansible environment configs to create

2. **Does this service require external service integrations?** (e.g., ChromaDB, Elasticsearch, external APIs)
   - If yes, document the connection details and required environment variables
   - Ensure SSL/TLS configuration is considered

3. **What secrets does this service need?**
   - All secrets MUST go into AWS Secrets Manager
   - Document which secrets need manual configuration vs auto-generation

**Example environment filtering in infra-ci:**
```groovy
// For QA-only deployment
[type: 'dx-knowledge-base', environments: ['qa']]

// For all environments (default)
[type: 'digital-oauth']  // no environments specified = all environments
```

## Overview

Adding a microservice requires changes in 4 repositories:
1. **docker** - Local development environment configuration
2. **infra-ci** - Jenkins build and deployment pipelines (with environment filtering)
3. **infra-ansible** - Service configuration and deployment
4. **infra-terraform** - AWS infrastructure (RDS, ALB, ECR, Secrets)

## 🔒 Security Best Practices

### Secrets Management

**CRITICAL**: All secrets MUST be stored in AWS Secrets Manager, NEVER in plain text in configuration files.

**Common mistake to avoid:**
```yaml
# ❌ WRONG - Never do this!
microservices_dxknowledgebase_chromadb_auth_token: 'chroma:y6nghrg8.'

# ✅ CORRECT - Always reference from Secrets Manager
microservices_dxknowledgebase_chromadb_auth_token: "{{ microservices_dxknowledgebase_secrets.CHROMADB_AUTH_TOKEN | default('') }}"
```

**If you accidentally commit a secret:**
1. Immediately stop and notify the user
2. Use interactive rebase to remove the secret from git history:
   ```bash
   git rebase -i <commit-before-secret>
   # Mark the commit for 'edit'
   # Remove the secret from files
   git add -A && git commit --amend --no-edit
   git rebase --continue
   git push --force-with-lease
   ```
3. Verify the secret is removed: `git log --all -p | grep "secret-value"`
4. Rotate/invalidate the exposed secret immediately

### External Service SSL/TLS Configuration

When integrating with external services (ChromaDB, Elasticsearch, etc.):

1. **Always configure SSL support** in the application
2. **Add SSL environment variables** to both:
   - Application code (e.g., `CHROMADB_SSL=true`)
   - Ansible configuration (e.g., `microservices_{service}_chromadb_ssl: true`)
3. **Set secure defaults**: Default to SSL=true in Ansible role defaults
4. **Document in .env.example**: Include all SSL-related variables

**Example for external service configuration:**
```yaml
# In Ansible role defaults
microservices_dxknowledgebase_container_environment_config:
  CHROMADB_HOST: "{{ microservices_dxknowledgebase_chromadb_host | default('') }}"
  CHROMADB_PORT: "{{ microservices_dxknowledgebase_chromadb_port | default('443') }}"
  CHROMADB_SSL: "{{ microservices_dxknowledgebase_chromadb_ssl | default(true) }}"  # Default to secure
  CHROMADB_AUTH_TOKEN: "{{ microservices_dxknowledgebase_chromadb_auth_token | default('') }}"
```

## Repository: docker

### Files to Modify/Create:

1. **Create nginx configuration**: `dockerfiles/nginx/platform-dev/src/conf.d/XXX-{service-name}.template`
   - Use numbering like 620, 630, etc. to control load order
   - Configure FastCGI pass to the service container
   - Set up SSL and routing

2. **Update environment files**:
   - `.env.channel-integrations.example` - Add `DEV_NGINX_{SERVICE}_HOST={service-name}`
   - `dockmate/env/templates/default/infra.template` - Same as above

3. **Update docker-compose files** (all variants):
   - `docker-compose.infra.yml`
   - `docker-compose.infra-redis-cluster-3.yml`
   - `docker-compose.infra-redis-cluster-6.yml`

   Add to nginx service:
   ```yaml
   environment:
     NGINX_{SERVICE}_HOST: ${DEV_NGINX_{SERVICE}_HOST}
   ```

   Add to networks section:
   ```yaml
   networks:
     default:
       aliases:
         - {service-name}.brandembassy.test
   ```

4. **Update hosts files** (multiple locations):
   - `reproducible-development-environment/etc/hosts`
   - `reproducible-development-environment/general/bootstrap.sh`
   - `reproducible-development-environment/general/utils/manage-etc-hosts.sh`
   - `reproducible-development-environment/platform-backend/vagrant/README.md`
   - `reproducible-development-environment/platform-backend/vagrant/Vagrantfile`
   - `doc/install-docker-with-wsl2.md`

   Add: `127.0.0.1 {service-name}.brandembassy.test`

### Example nginx template structure:
```nginx
server {
  resolver 127.0.0.11 valid=30s;
  listen 443 ssl;
  ssl_certificate /etc/nginx/ssl/brandembassy.test.crt;
  ssl_certificate_key /etc/nginx/ssl/brandembassy.test.key;
  server_name {service-name}.brandembassy.test;

  location / {
    try_files /{service-name}/public$uri /index.php$is_args$args;
  }

  location ~ ^/index\.php(/|$) {
    set $upstream ${NGINX_{SERVICE}_HOST}:9000;
    set $public_dir /public;
    fastcgi_pass $upstream;
    # ... (standard PHP-FPM config)
  }
}
```

## Repository: infra-ci

### Files to Modify:

1. **Build configuration**: `src/jobDsl/jobs/build/Microservices.groovy`

   Add to projects array:
   ```groovy
   [
     type: '{service-name}',
     repository: 'BrandEmbassy/{service-name}',
     runTests: false,          // or true if service has tests
     buildAssets: false,       // or true if service builds assets
     dockerImage: '563770389081.dkr.ecr.eu-west-1.amazonaws.com/php:8.2-debian-bullseye-ci-tests'
   ]
   ```

2. **Deployment configurations** - **IMPORTANT: Environment Filtering**

   **For environment-specific deployment**, update `src/jobdsl/jobs/deploy/AMicroservices.groovy`:

   a. Add to the appropriate microservices list with environment filtering:
   ```groovy
   List<Map<String, String>> getCoreMicroservices() {
     return [
       [type: 'migration-tool'],
       [type: 'digital-oauth'],
       [type: 'dx-knowledge-base', environments: ['qa']],  // QA ONLY deployment
       [type: 'digital-forms'],
     ]
   }
   ```

   b. Ensure the deployment job definition respects the filter:
   ```groovy
   def defineJobs() {
     getMicroservices().each { project ->
       def projectName = 'dfo-' + project['type']
       def allowedEnvs = project['environments'] ?: getEnvironments()

       getEnvironments().each { env ->
         // Skip environment if not in allowed list
         if (!allowedEnvs.contains(env)) {
           return
         }
         // ... create deployment job for this environment
       }
     }
   }
   ```

   **For deployment to ALL environments** (standard case):
   - `src/jobDsl/jobs/deployBE/eu1/Microservices.groovy`
   - `src/jobDsl/jobs/deployBE/vfes/Microservices.groovy`
   - All `deployIC`, `deployFedRAMP`, and `deploySOV` files

   Add: `[type: '{service-name}']`

## Repository: infra-ansible

### Files to Create/Modify:

1. **Create role defaults**: `roles/de_microservices/defaults/main/dfo_{service_underscore}.yml`

   Template structure:
   ```yaml
   ---
   ## {service} configuration is located in inventory-specific groups vars

   microservices_{service_underscore}_api_state: 'present'
   microservices_{service_underscore}_api_desired_count: -1  # -1 = auto-scaling

   microservices_{service_underscore}_has_api: true
   microservices_{service_underscore}_has_db: true
   microservices_{service_underscore}_has_migration: true
   microservices_{service_underscore}_has_newrelic: false
   microservices_{service_underscore}_has_s3_bucket: false

   microservices_{service_underscore}_health_check_command:
     - 'CMD-SHELL'
     - 'php bin/console app:health-check'

   microservices_{service_underscore}_healthcheck_uri: "http://{{ microservices_{service_underscore}_domains | first }}/api/v1/health-check"

   microservices_{service_underscore}_nginx_environment_config:
     NGINX_FASTCGI_INDEX_PATH: "/public"
     NGINX_SERVER_NAMES_HASH_BUCKET_SIZE: 128

   microservices_{service_underscore}_container_environment_config:
     APP_ENV: "{{ microservices_{service_underscore}_app_env }}"
     APP_SECRET: "{{ microservices_{service_underscore}_app_secret }}"
     DATABASE_URL: "mysql://{{ microservices_config_database_user }}:{{ microservices_config_database_password }}@{{ microservices_config_database_master }}:3306/{{ microservices_config_database_schema }}?serverVersion={{ microservices_{service_underscore}_database_url_server_version }}&charset=utf8mb4"
     DATABASE_CA_PATH: "{{ microservices_config_database_ca_path }}"
     GUZZLE_VERIFY_SSL: true
     REDIS_URL: "{{ microservices_{service_underscore}_redis_connection_string }}"
     REDIS_CLUSTER: true
     REDIS_SSL_VERIFY_PEER: "{{ microservices_{service_underscore}_redis_ssl_verify_peer | default(false) }}"
     REDIS_SSL_VERIFY_PEER_NAME: "{{ microservices_{service_underscore}_redis_ssl_verify_peer_name | default(false) }}"
     REDIS_SSL_CA_CERTIFICATE_PATH: "{{ microservices_{service_underscore}_redis_ssl_ca_certificate_path | default('') }}"

   microservices_{service_underscore}_config: {}
   microservices_{service_underscore}_config_default: {}

   microservices_{service_underscore}_domains:
     - "{service-name}-{{ all_env_public_domain }}"

   microservices_{service_underscore}_redis_connection_string: "redis://{{ all_environment_prefix }}-elasticache-platform.{{ all_domain }}:6379"

   microservices_{service_underscore}_migration_state: 'present-onetime'

   microservices_{service_underscore}_secrets: "{{ lookup('dfo.aws.aws_secret', '_digital-engagement-microservices-{service_underscore}-secrets-' ~ all_region_id, region=aws_sts_region, aws_access_key=aws_sts_access_key, aws_secret_key=aws_sts_secret_key, aws_security_token=aws_sts_security_token) }}"
   microservices_{service_underscore}_app_env: 'prod'
   microservices_{service_underscore}_app_secret: "{{ microservices_{service_underscore}_secrets.APP_SECRET }}"

   microservices_{service_underscore}_database_url_server_version: '8'

   microservices_{service_underscore}_load_balancer_port: 80
   microservices_{service_underscore}_xmatters_team: 'Team Escalation Only - DFO Platform'
   ```

   **If service has external dependencies** (like ChromaDB), add extraction from secrets:
   ```yaml
   # Extract external service credentials from secrets
   microservices_{service_underscore}_chromadb_auth_token: "{{ microservices_{service_underscore}_secrets.CHROMADB_AUTH_TOKEN | default('') }}"
   ```

2. **Update environment-specific configurations**:

   **ONLY for environments where service should be deployed** (based on user's answer to environment question):

   Update: `inv/{region}/{environment}/group_vars/tag_env_{environment}/site.microservices.yml`

   Add:
   ```yaml
   microservices_{service_underscore}_domains:
     - "{service-name}-{area_id}-{env}.{{ all_env_public_domain }}"

   microservices_{service_underscore}_redis_connection_string: "valkeys://clustercfg.{env}-platform-valkey.xxxxx.euw1.cache.amazonaws.com:6379"
   microservices_{service_underscore}_redis_ssl_verify_peer: true
   microservices_{service_underscore}_redis_ssl_ca_certificate_path: "{{ all_aws_ca_file }}"

   microservices_{service_underscore}_secrets: "{{ lookup('dfo.aws.aws_secret', '_digital-engagement-microservices-{service_underscore}-secrets-' ~ all_environment, region=aws_sts_region, aws_access_key=aws_sts_access_key, aws_secret_key=aws_sts_secret_key, aws_security_token=aws_sts_security_token) }}"

   microservices_{service_underscore}_database_url_server_version: '8.0.39'
   ```

   **If service has external dependencies** (like ChromaDB):
   ```yaml
   # External service configuration
   microservices_{service_underscore}_chromadb_host: 'chromadb-be-eu1.dfo.tools'
   microservices_{service_underscore}_chromadb_port: '443'
   microservices_{service_underscore}_chromadb_ssl: true
   microservices_{service_underscore}_chromadb_auth_token: "{{ microservices_{service_underscore}_secrets.CHROMADB_AUTH_TOKEN | default('') }}"
   ```

   Key inventory paths:
   - `inv/ic/na1/dev/group_vars/tag_env_dev/site.microservices.yml`
   - `inv/ic/na1/test/group_vars/tag_env_test/site.microservices.yml`
   - `inv/ic/na1/staging/group_vars/tag_env_staging/site.microservices.yml`
   - `inv/ic/na1/perf/group_vars/tag_env_perf/site.microservices.yml`
   - `inv/be/eu1/group_vars/tag_env_qa/site.microservices.yml`
   - `inv/sov/au2/prod/group_vars/tag_env_prod/site.microservices.yml`
   - `inv/sov/eu2/prod/group_vars/tag_env_prod/site.microservices.yml`

   **⚠️ IMPORTANT**: If deploying to SOME but not ALL environments, you may need to remove configurations from environments where it should NOT be deployed.

## Repository: infra-terraform

### Files to Create/Modify:

**⚠️ IMPORTANT**: Only create infrastructure for environments where the service will be deployed!

1. **ECR Repository**: `env/_shared/aws_ecr_repositories.hcl`

   Add to the list:
   ```hcl
   "dfo-digital-oauth"     = {}
   "dfo-dx-knowledge-base" = {}
   "dfo-digital-forms"     = {}
   ```

2. **RDS Configuration**: `env/_shared/aws_rds/microservices.hcl`

   Add to db_users array:
   ```hcl
   {
     name     = "microservices_{service_underscore}"
     host     = "%"
     password = null
     privileges = {
       microservices_{service_underscore} = ["ALL"]
     }
     schema     = "microservices_{service_underscore}"
     tls_option = "SSL"
   }
   ```

3. **Secrets Manager**: `env/_shared/aws_secretsmanager/microservices.hcl`

   Add to microservices array:
   ```hcl
   "{service-name}",
   ```

   Add to secrets_definitions:
   ```hcl
   {
     description = "Stores additional secrets for {Service Name} Microservice."
     multi_secret = [
       {
         generated_length  = 24
         generated_special = false
         name              = "APP_SECRET"
       },
       # Add manually-configured secrets as EMPTY (they need manual population)
       {
         name = "CHROMADB_AUTH_TOKEN"
         # No generated_length = this secret must be manually populated
       },
     ],
     name = "{service_underscore}-secrets"
     type = "multi"
   },
   ```

   **CRITICAL**: Document any manually-configured secrets in PR description so DevOps knows to populate them!

4. **ALB Configuration** (**per environment where deployed**): `env/{region}/{env}/aws_alb/alb_microservices/terragrunt.hcl`

   Add listener rule:
   ```hcl
   {
     action = {
       forward = {
         target_group_name = "{env}-{service-name}"
       }
     }
     conditions = [
       {
         type   = "host-header"
         values = ["{service-name}-{area-prefix}-{env}.${local.route53_zone_name_public}"]
       },
     ]
   },
   ```

   Add target group:
   ```hcl
   {
     health_check_path = "/_phpfpm/ping-health"
     name              = "{env}-{service-name}"
     port              = 80
   },
   ```

5. **Global Accelerator** (**per environment where deployed**): `env/{region}/{env}/aws_global_accelerator/microservices/terragrunt.hcl`

   Add DNS record:
   ```hcl
   "{service-name}-{area-prefix}-{env}.${local.route53_zone_name_public}",
   ```

## Application Code Requirements

### Health Check Implementation

The application MUST implement health checks for Docker container monitoring:

1. **Console Command**: A CLI command that can be invoked for Docker health checks
   - Command should verify connectivity to database, external services, etc.
   - Must exit with success (0) when healthy, failure (non-zero) when unhealthy
   - Configured in Ansible via `microservices_{service}_health_check_command`

2. **HTTP Endpoint**: An HTTP endpoint (e.g., `/api/v1/health-check`) that returns 200 OK when healthy
   - Used by ALB target group health checks
   - Configured in Terraform via `health_check_path` in target group

### Health Check Endpoint Path

**IMPORTANT**: The health check endpoint should use `/api/v1/health-check` as this is what's configured in the Ansible `healthcheck_uri`. Other API endpoints are up to your application design - the infrastructure doesn't mandate a specific prefix for them.

### Security Configuration

Ensure your application's security/authorization configuration:
- Protects API endpoints with appropriate authentication (e.g., JWT, API keys)
- Allows public access to health check endpoint

### Test Configuration

Ensure tests have proper environment configuration:

**For external service dependencies** (like ChromaDB example):
- Configure test environment variables appropriately for your test infrastructure
- Use test credentials (not production credentials)

## Naming Conventions

| Context | Format | Example |
|---------|--------|---------|
| Repository | kebab-case | `dx-knowledge-base` |
| Service type (Jenkins/configs) | kebab-case | `dx-knowledge-base` |
| Ansible variables | snake_case (no hyphens) | `dxknowledgebase` |
| Docker service name | kebab-case | `dx-knowledge-base` |
| Domain/hostname | kebab-case | `dx-knowledge-base.brandembassy.test` |
| Database schema | snake_case with prefix | `microservices_dxknowledgebase` |
| ECR repo name | kebab-case with prefix | `dfo-dx-knowledge-base` |

## Important Notes

1. **Service underscore naming**: When the service name has hyphens, they are removed in Ansible variables (e.g., `dx-knowledge-base` becomes `dxknowledgebase`)

2. **Environment-specific domains**:
   - QA: `{service-name}-{area_id}-qa.{domain}` (e.g., `digital-oauth-eu1-qa.brandembassy.com`)
   - Prod: `{service-name}-{area_id}.{domain}` (e.g., `digital-oauth-eu1.brandembassy.com`)

3. **Area prefixes**:
   - IC environments use area identifiers (e.g., `eu1`, `na1`)
   - BE environments may use different formats
   - Check existing services for the specific environment

4. **Secret generation**:
   - Secrets with `generated_length` are auto-generated by Terraform
   - Secrets without `generated_length` MUST be manually populated
   - Document manual secrets in PR description

5. **Database**: Each microservice gets its own database schema and user with full privileges on that schema

6. **Health checks**: Standard health check endpoints:
   - PHP-FPM: `/_phpfpm/ping-health`
   - Application: `/api/v1/health-check`

## Deployment Order

1. **docker** - Deploy first for local development
2. **infra-terraform** - Create infrastructure (RDS, ECR, secrets) - **WAIT FOR TERRAFORM APPLY**
3. **infra-ansible** - Deploy service configuration (after secrets populated)
4. **infra-ci** - Set up CI/CD pipelines

## PR Creation and Review Process

### PR Descriptions Must Include

1. **Overview**: What microservice is being added and why
2. **Deployment scope**: Which environments (e.g., "QA only", "all environments")
3. **Manual secrets**: List of secrets that need manual population with instructions on how to obtain them
4. **External dependencies**: Any external services (ChromaDB, APIs, etc.)
5. **Testing performed**: What was tested locally
6. **Blocking issues**: Any known issues or limitations

### Example PR Description Template

```markdown
Description: Add {service-name} microservice to deployment pipeline
Possible impact: New infrastructure, new deployment jobs, new secrets

---
## Summary
- Add {service-name} microservice across 4 repositories
- **Deployment scope**: QA environment only (not prod)
- Creates ECR repo, RDS schema, ALB routing, and deployment jobs

## Manual Actions Required
⚠️ **DevOps must populate these secrets before deployment**:
- `CHROMADB_AUTH_TOKEN` in AWS Secrets Manager path: `_digital-engagement-microservices-{service_underscore}-secrets-qa`
- Contact: jiri.bok@nice.com for secret value

## External Dependencies
- ChromaDB instance at `chromadb-be-eu1.dfo.tools:443` (SSL)

## Changes Made
### docker (#1022)
- Nginx configuration for local development
- Docker Compose networking setup
- Hosts file entries

### infra-ci (#2624)
- Build job configuration
- Deployment jobs with QA-only environment filtering

### infra-ansible (#9455)
- Service role defaults with ChromaDB configuration
- QA environment overrides with SSL enabled
- Secrets integration via AWS Secrets Manager

### infra-terraform (#1977)
- ECR repository
- RDS database schema and user
- Secrets Manager configuration
- ALB routing for QA only
- Global Accelerator DNS for QA only

## Testing
- ✅ All unit tests passing (22/22)
- ✅ Local health check command works
- ✅ API endpoints standardized to /api/v1/
- ✅ Security access control configured
- ⏳ Pending: Deployment to QA environment

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```

### Request Review from DevOps

Use Teams notification:
```bash
# After creating all PRs, notify DevOps team
./scripts/send-teams-message.sh \
  -t "🚀 {JIRA-ID}: New Microservice Deployment - Review Requested (@ops)" \
  -m "Hi @ops team! 👋

  [Your detailed message about the microservice, PRs, deployment scope, and manual actions needed]

  🤖 Generated with [Claude Code](https://claude.com/claude-code)" \
  -c "0078D7"
```

## Validation Checklist

After applying all changes:

**Local Development:**
- [ ] Local docker environment starts successfully
- [ ] Service accessible at `https://{service-name}.brandembassy.test`

**CI/CD:**
- [ ] Jenkins build job created and runs successfully
- [ ] Jenkins deployment jobs created for target environments only
- [ ] No deployment jobs created for excluded environments

**Infrastructure:**
- [ ] ECR repository created in all regions
- [ ] RDS database schema created
- [ ] Secrets created in AWS Secrets Manager
- [ ] Manual secrets populated by DevOps
- [ ] ALB listeners configured for target environments
- [ ] Global Accelerator DNS records created for target environments

**Application:**
- [ ] Service deploys successfully to target environment
- [ ] Health checks pass (console command and HTTP endpoint)
- [ ] Service logs appear in CloudWatch
- [ ] API endpoints use `/api/v1/` prefix
- [ ] Security access control works correctly
- [ ] All tests pass

**Security:**
- [ ] No secrets in plain text in any configuration file
- [ ] All secrets referenced from AWS Secrets Manager
- [ ] Git history clean (no committed secrets)
- [ ] SSL/TLS configured for external service connections

## Troubleshooting

**Build fails**: Check Docker image version matches application runtime requirements
**Deployment fails**: Verify secrets exist in Secrets Manager for target environment
**Health check fails**: Verify database connection and migrations ran successfully
**Domain not resolving**: Check Global Accelerator and ALB listener configuration
**External service connection fails**: Verify SSL configuration and auth token in Secrets Manager
**Tests failing**: Verify test environment configuration and external service connectivity
**Accidentally committed secret**: Follow the rebase procedure in "Security Best Practices" section

## 🚨 Final Reminder

**This is a COMPLEX, MULTI-REPOSITORY infrastructure change with significant security and operational implications.**

**EVERY PR MUST:**
1. Be reviewed by DevOps team before merging
2. Include complete documentation of manual steps required
3. List all secrets that need population
4. Specify exact deployment scope (which environments)
5. Be tested in lower environments before production

**DO NOT:**
- Merge any PR without DevOps approval
- Commit secrets in plain text
- Deploy to production without thorough testing
- Assume anything works - verify everything
