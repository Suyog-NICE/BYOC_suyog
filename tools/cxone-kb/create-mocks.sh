#!/usr/bin/env bash

##
# Script to create mock knowledge base entries using cxone-kb CLI
# Usage: KB_COLLECTION=learnings [INSECURE=1] ./create-mocks.sh
##

set -e

COLLECTION="${KB_COLLECTION:-learnings}"
CLI_PATH="$(dirname "$0")/dist/index.js"
INSECURE="${INSECURE:-0}"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

if [ ! -f "$CLI_PATH" ]; then
  echo -e "${RED}Error: CLI not found at $CLI_PATH${NC}"
  echo "Please run 'npm run build' first"
  exit 1
fi

if [ -z "$JWT_TOKEN" ] && [ -z "$GITHUB_TOKEN" ]; then
  echo -e "${RED}Error: Either JWT_TOKEN or GITHUB_TOKEN environment variable is required${NC}"
  exit 1
fi

if [ -z "$JWT_TOKEN" ] && [ -z "$JWT_SECRET" ]; then
  echo -e "${RED}Error: JWT_SECRET environment variable is required when JWT_TOKEN is not provided${NC}"
  exit 1
fi

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Creating mock entries in collection: $COLLECTION${NC}"
echo -e "${BLUE}========================================${NC}"

SUCCESS_COUNT=0
FAIL_COUNT=0

create_entry() {
  local description="$1"
  local content="$2"
  local team="$3"
  local workstream="$4"
  local domain="$5"
  local category="$6"
  local source_type="$7"
  local repository="$8"
  local source_url="$9"

  echo -e "\n→ Creating: $description"

  CMD=("$CLI_PATH" "put" \
    "--collection" "$COLLECTION" \
    "--description" "$description" \
    "--content" "$content" \
    "--team" "$team" \
    "--workstream" "$workstream" \
    "--domain" "$domain" \
    "--category" "$category")

  # Add --insecure flag if INSECURE=1
  if [ "$INSECURE" = "1" ]; then
    CMD=("${CMD[@]:0:1}" "--insecure" "${CMD[@]:1}")
  fi

  # Add optional parameters only if provided
  if [ -n "$source_type" ]; then
    CMD+=("--source-type" "$source_type")
  fi

  if [ -n "$source_url" ]; then
    CMD+=("--source-url" "$source_url")
  fi

  if [ -n "$repository" ]; then
    CMD+=("--repository" "$repository")
  fi

  if "${CMD[@]}"; then
    echo -e "  ${GREEN}✓ Success${NC}"
    SUCCESS_COUNT=$((SUCCESS_COUNT + 1))
    return 0
  else
    echo -e "  ${RED}✗ Failed${NC}"
    FAIL_COUNT=$((FAIL_COUNT + 1))
    return 1
  fi
}

# Entry 1
create_entry \
  "PHP 8.2 strict types best practice" \
  "Always enable strict types in PHP files using \`declare(strict_types=1);\` at the top of each file. This prevents implicit type coercion and catches type errors early.

## Benefits
- Type safety
- Early error detection
- Better IDE support" \
  "dx_platform" \
  "DX" \
  "dx-platform" \
  "code_quality" \
  "github" \
  "BrandEmbassy/platform-backend" \
  "https://github.com/BrandEmbassy/platform-backend/pull/12345"

# Entry 2
create_entry \
  "Chat message routing architecture" \
  "The chat routing system uses a queue-based architecture with Redis for temporary storage and MySQL for persistence.

## Key Components
- Redis queue for real-time routing
- MySQL for message history
- WebSocket for client communication" \
  "dx_chat" \
  "DX" \
  "dx-chat" \
  "architecture" \
  "confluence" \
  "BrandEmbassy/chat-service" \
  "https://brandembassy.atlassian.net/wiki/spaces/DEV/pages/123456"

# Entry 3
create_entry \
  "Infrastructure scaling guidelines" \
  "Guidelines for scaling our infrastructure to handle increased load.

## Scaling Strategy
1. Monitor key metrics (CPU, memory, response time)
2. Use auto-scaling groups
3. Implement caching where appropriate
4. Database read replicas for heavy read operations" \
  "dx_devops" \
  "DX" \
  "dx-platform" \
  "infrastructure" \
  "confluence" \
  "" \
  "https://brandembassy.atlassian.net/wiki/spaces/INFRA/pages/789012"

# Entry 4
create_entry \
  "Mobile SDK authentication flow" \
  "The Mobile SDK implements OAuth 2.0 for authentication.

## Flow
1. User initiates login
2. SDK redirects to auth server
3. User authenticates
4. Server issues JWT token
5. SDK stores token securely in keychain/keystore" \
  "dx_mobile_sdk" \
  "DX" \
  "dx-platform" \
  "architecture" \
  "github" \
  "BrandEmbassy/mobile-sdk" \
  "https://github.com/BrandEmbassy/mobile-sdk/wiki/Authentication"

# Entry 5
create_entry \
  "Channel integration best practices" \
  "When integrating new communication channels (WhatsApp, Facebook, etc.), follow these best practices.

## Guidelines
- Use webhook-based approach
- Implement retry logic for failed messages
- Store raw payloads for debugging
- Use circuit breakers for external API calls" \
  "dx_channels" \
  "DX" \
  "dx-routing-integration" \
  "architecture" \
  "teams" \
  "BrandEmbassy/channel-integrations" \
  ""

# Entry 6
create_entry \
  "Email delivery optimization" \
  "Optimizing email delivery rates and reducing bounces.

## Strategies
- Use SPF, DKIM, and DMARC
- Monitor sender reputation
- Implement feedback loops
- Segment email lists
- A/B test subject lines" \
  "dx_platform" \
  "DX" \
  "dx-email" \
  "code_quality" \
  "confluence" \
  "BrandEmbassy/email-service" \
  "https://brandembassy.atlassian.net/wiki/spaces/EMAIL/pages/456789"

# Entry 7
create_entry \
  "Q1 2025 release planning process" \
  "Process for planning and coordinating releases in Q1 2025.

## Timeline
- Week 1-2: Feature freeze
- Week 3: QA testing
- Week 4: Deployment preparation
- Week 5: Production deployment

## Release Criteria
- All critical bugs resolved
- Performance benchmarks met
- Security review completed" \
  "dx_devops" \
  "DX" \
  "dx-platform" \
  "release_planning" \
  "jenkins_dashboard" \
  "" \
  "https://jenkins.brandembassy.com/job/release-q1-2025/"

# Entry 8
create_entry \
  "IFM integration patterns" \
  "Integration patterns for IFM (Intelligent Force Management) system.

## Patterns
- Event-driven architecture
- API gateway for routing
- Message queues for async operations
- Caching layer for performance" \
  "dx_platform" \
  "ESC" \
  "IFM" \
  "architecture" \
  "confluence" \
  "BrandEmbassy/ifm-integration" \
  ""

# Entry 9
create_entry \
  "CMA data synchronization" \
  "How to synchronize data between CMA (Contact Management Application) and other systems.

## Sync Strategy
- Real-time sync for critical data
- Batch sync for historical data
- Conflict resolution using timestamps
- Audit trail for all changes" \
  "dx_platform" \
  "AOR" \
  "CMA" \
  "architecture" \
  "github" \
  "BrandEmbassy/cma-sync" \
  "https://github.com/BrandEmbassy/cma-sync/blob/main/docs/sync.md"

# Entry 10
create_entry \
  "Code review checklist" \
  "Essential checklist for code reviews.

## Checklist
- [ ] Code follows style guide
- [ ] Tests are included and passing
- [ ] No hardcoded secrets or credentials
- [ ] Performance implications considered
- [ ] Security vulnerabilities addressed
- [ ] Documentation updated
- [ ] Breaking changes noted" \
  "dx_platform" \
  "DX" \
  "dx-platform" \
  "code_quality" \
  "local_chat" \
  "" \
  ""

echo -e "\n${BLUE}========================================${NC}"
echo -e "${BLUE}Summary${NC}"
echo -e "${BLUE}========================================${NC}"
echo -e "Success: ${GREEN}$SUCCESS_COUNT${NC}"
echo -e "Failed:  ${RED}$FAIL_COUNT${NC}"
echo -e "Total:   $((SUCCESS_COUNT + FAIL_COUNT))"
echo ""
