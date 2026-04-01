#!/usr/bin/env bash
# Upload incident reports to cxone-kb knowledge base
# Run this script in a shell where JWT_TOKEN is set:
#   export JWT_TOKEN=<your-token>
#   bash scripts/upload-incidents-to-kb.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Script lives at .claude/skills/emergency-mi-kb-sync/scripts/ — incidents/ is at dx-claude root (4 levels up)
DX_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
INCIDENTS_DIR="$DX_ROOT/incidents"
COLLECTION="work_history"
WORKSTREAM="DX"
TEAM="dx_platform"
DOMAIN="dx-platform"
CATEGORY="infrastructure"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Counters
TOTAL=0
SUCCESS=0
FAILED=0
SKIPPED=0

# Optional: dry-run mode
DRY_RUN="${DRY_RUN:-false}"

echo -e "${BLUE}=== Incident Knowledge Base Upload ===${NC}"
echo "Collection:   $COLLECTION"
echo "Directory:    $INCIDENTS_DIR"
echo "Dry run:      $DRY_RUN"
echo ""

# Verify cxone-kb is available
if ! command -v cxone-kb &>/dev/null; then
  echo -e "${RED}ERROR: cxone-kb not found in PATH${NC}"
  exit 1
fi

# Test connection by listing entries
echo -e "${BLUE}Testing connection...${NC}"
if ! cxone-kb list -c work_history -l 1 &>/dev/null; then
  echo -e "${RED}ERROR: Cannot connect to cxone-kb. Make sure gh auth is set up.${NC}"
  exit 1
fi
echo -e "${GREEN}Connection OK${NC}"
echo ""

# Parse incident metadata from a markdown file
# Arguments: $1 = file path
# Outputs: ID, DATE, PRIORITY, TITLE, SUMMARY, CONFLUENCE_URL
parse_incident() {
  local file="$1"
  local filename
  filename="$(basename "$file" .md)"

  # Extract incident ID (filename without -v2 suffix)
  local incident_id="${filename%-v2}"

  # Extract title from first H1 line: "# 12345 — Title"
  local title
  title=$(grep -m1 '^# ' "$file" | sed 's/^# [0-9]* — //' | sed 's/^# //' || echo "Incident $incident_id")

  # Extract date
  local date
  date=$(grep -m1 '\*\*Date:\*\*' "$file" | sed 's/.*\*\*Date:\*\* *//' | tr -d '\r' || echo "")

  # Extract priority
  local priority
  priority=$(grep -m1 '\*\*Priority:\*\*' "$file" | sed 's/.*\*\*Priority:\*\* *//' | tr -d '\r' | tr '[:upper:]' '[:lower:]' || echo "p2")

  # Extract Confluence URL
  local confluence_url
  confluence_url=$(grep -m1 '\*\*Confluence:\*\*' "$file" | grep -oP 'https://[^)]+' || echo "")

  # Extract summary (text after "## Summary" until next ##)
  local summary
  summary=$(awk '/^## Summary/{found=1; next} found && /^## /{exit} found && NF{print}' "$file" | head -5 | tr '\n' ' ' | sed 's/  */ /g' | sed 's/^ //;s/ $//' || echo "")

  echo "$incident_id|$date|$priority|$title|$summary|$confluence_url"
}

# Process all incident files
while read -r file; do
  TOTAL=$((TOTAL + 1))

  # Parse metadata
  IFS='|' read -r incident_id date priority title summary confluence_url <<< "$(parse_incident "$file")"

  # Build entry ID (deterministic: incident-XXXXXXXX)
  local_entry_id="incident-${incident_id}"

  # Build description
  local_desc="Incident ${incident_id} (${priority^^}) — ${title}"
  if [ -n "$date" ]; then
    local_desc="[${date}] ${local_desc}"
  fi

  # Read full file content
  local_content=$(cat "$file")

  # Extract month tag for domain
  month_tag=$(echo "$file" | grep -oP '2026/\d\d' | head -1 | tr '/' '-' || echo "")

  echo -e "${BLUE}[${TOTAL}]${NC} Uploading: ${incident_id} — ${title:0:60}"

  if [ "$DRY_RUN" = "true" ]; then
    echo -e "  ${YELLOW}[DRY RUN]${NC} Would upload: $local_entry_id"
    SKIPPED=$((SKIPPED + 1))
    continue
  fi

  # Build cxone-kb put command
  cmd_args=(
    put
    -i "$local_entry_id"
    -c "$COLLECTION"
    -desc "$local_desc"
    -cont "$local_content"
    -t "$TEAM"
    -d "$DOMAIN"
    -cat "$CATEGORY"
    -w "$WORKSTREAM"
  )

  # Add source URL if available
  if [ -n "$confluence_url" ]; then
    cmd_args+=(-st "confluence" -su "$confluence_url")
  fi

  # Run cxone-kb put
  if output=$(cxone-kb "${cmd_args[@]}" 2>&1); then
    echo -e "  ${GREEN}✓ OK${NC}"
    SUCCESS=$((SUCCESS + 1))
  else
    echo -e "  ${RED}✗ FAILED${NC}: $output"
    FAILED=$((FAILED + 1))
  fi

done < <(find "$INCIDENTS_DIR" -name "*.md" ! -name "INDEX.md" | sort)

echo ""
echo -e "${BLUE}=== Upload Complete ===${NC}"
echo -e "Total:   $TOTAL"
echo -e "${GREEN}Success: $SUCCESS${NC}"
echo -e "${RED}Failed:  $FAILED${NC}"
if [ "$DRY_RUN" = "true" ]; then
  echo -e "${YELLOW}Skipped: $SKIPPED (dry run)${NC}"
fi
