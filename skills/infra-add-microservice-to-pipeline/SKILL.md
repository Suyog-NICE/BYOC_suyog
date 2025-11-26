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
2. Use interactive rebase (`git rebase -i`) to remove the secret from git history
3. Force push with `--force-with-lease`
4. Verify the secret is removed and rotate/invalidate the exposed secret immediately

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

4. **Update hosts file**:
   - `doc/install-docker-with-wsl2.md`

   Add: `127.0.0.1 {service-name}.brandembassy.test`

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

   Key variables to configure:
   - Service state, scaling, and feature flags (has_api, has_db, has_migration)
   - Health check command and URI: `/api/v1/health-check`
   - Container environment variables (database, redis, application secrets)
   - Domains, secrets lookup, xMatters team

   Reference existing microservice defaults (e.g., `dfo_digital_oauth.yml`) for complete template structure.

2. **Update environment-specific configurations**:

   **ONLY for environments where service should be deployed** (based on user's answer to environment question):

   Update: `inv/{region}/{environment}/group_vars/tag_env_{environment}/site.microservices.yml`

   Configure:
   - Environment-specific domains (with area_id and env suffix)
   - Redis connection string with SSL settings
   - Secrets lookup for the specific environment
   - Database version
   - External service configuration if needed (host, port, SSL, auth token from secrets)

   Reference existing services in the same file for configuration patterns.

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

1. **Deployment scope**: Which environments (e.g., "QA only", "all environments")
2. **Manual secrets**: List of secrets that need manual population
3. **External dependencies**: Any external services (ChromaDB, APIs, etc.)
4. **Changes summary**: Brief summary of what was changed in each repository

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
- [ ] Health check endpoint uses `/api/v1/health-check`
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
