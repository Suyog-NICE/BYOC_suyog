#!/usr/bin/env bash
# Upload NICE CXone Help Center DX pages to cxone-kb helpcenter_docs collection.
#
# This script is Claude-assisted: it cannot fetch JS-rendered pages itself.
# Instead, it reads pre-fetched content from helpcenter/fetched/*.md files
# and uploads them to KB.
#
# Workflow:
#   1. Claude fetches pages using WebFetch and saves them to helpcenter/fetched/<slug>.md
#   2. Run this script to upload all fetched files to KB
#
# Usage:
#   export JWT_TOKEN=<your-token>
#   bash scripts/upload-helpcenter-to-kb.sh [--dry-run]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
FETCHED_DIR="$ROOT_DIR/helpcenter/fetched"
COLLECTION="work_history"
WORKSTREAM="DX"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

TOTAL=0
SUCCESS=0
FAILED=0
SKIPPED=0

DRY_RUN="${DRY_RUN:-false}"
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN="true"
fi

echo -e "${BLUE}=== Helpcenter Knowledge Base Upload ===${NC}"
echo "Collection:   $COLLECTION"
echo "Directory:    $FETCHED_DIR"
echo "Dry run:      $DRY_RUN"
echo ""

if ! command -v cxone-kb &>/dev/null; then
  echo -e "${RED}ERROR: cxone-kb not found in PATH${NC}"
  exit 1
fi

echo -e "${BLUE}Testing connection...${NC}"
if ! cxone-kb list -c "$COLLECTION" -l 1 &>/dev/null; then
  echo -e "${RED}ERROR: Cannot connect to cxone-kb. Make sure gh auth is set up.${NC}"
  exit 1
fi
echo -e "${GREEN}Connection OK${NC}"
echo ""

if [[ ! -d "$FETCHED_DIR" ]]; then
  echo -e "${RED}ERROR: $FETCHED_DIR does not exist.${NC}"
  echo "Run the Claude-assisted fetch first to populate helpcenter/fetched/"
  exit 1
fi

# Parse metadata from frontmatter of a fetched markdown file
# Expected frontmatter fields: id, title, url, domain, team, category
parse_page() {
  local file="$1"

  local id title url domain team category

  id=$(grep -m1 '^id:' "$file" | sed 's/^id: *//' | tr -d '\r' || echo "")
  title=$(grep -m1 '^title:' "$file" | sed 's/^title: *//' | tr -d '\r' || echo "")
  url=$(grep -m1 '^url:' "$file" | sed 's/^url: *//' | tr -d '\r' || echo "")
  domain=$(grep -m1 '^domain:' "$file" | sed 's/^domain: *//' | tr -d '\r' || echo "dx-platform")
  team=$(grep -m1 '^team:' "$file" | sed 's/^team: *//' | tr -d '\r' || echo "dx_platform")
  category=$(grep -m1 '^category:' "$file" | sed 's/^category: *//' | tr -d '\r' || echo "configuration_error")

  echo "$id|$title|$url|$domain|$team|$category"
}

while read -r file; do
  TOTAL=$((TOTAL + 1))

  IFS='|' read -r id title url domain team category <<< "$(parse_page "$file")"

  if [[ -z "$id" || -z "$title" || -z "$url" ]]; then
    echo -e "${YELLOW}[SKIP]${NC} $file — missing frontmatter (id/title/url)"
    SKIPPED=$((SKIPPED + 1))
    continue
  fi

  local_entry_id="helpcenter-${id}"
  local_desc="[helpcenter] ${title}"
  local_content=$(awk '/^---/{n++; if(n==2){found=1; next}} found{print}' "$file")

  echo -e "${BLUE}[${TOTAL}]${NC} Uploading: ${id} — ${title:0:60}"

  if [[ "$DRY_RUN" == "true" ]]; then
    echo -e "  ${YELLOW}[DRY RUN]${NC} Would upload: $local_entry_id"
    SKIPPED=$((SKIPPED + 1))
    continue
  fi

  cmd_args=(
    put
    -i "$local_entry_id"
    -c "$COLLECTION"
    -desc "$local_desc"
    -cont "$local_content"
    -t "$team"
    -d "$domain"
    -cat "infrastructure"
    -w "$WORKSTREAM"
    -st "local_chat"
    -su "$url"
  )

  if output=$(cxone-kb "${cmd_args[@]}" 2>&1); then
    echo -e "  ${GREEN}✓ OK${NC}"
    SUCCESS=$((SUCCESS + 1))
  else
    echo -e "  ${RED}✗ FAILED${NC}: $output"
    FAILED=$((FAILED + 1))
  fi

  sleep 0.3
done < <(find "$FETCHED_DIR" -name "*.md" | sort)

echo ""
echo -e "${BLUE}=== Upload Complete ===${NC}"
echo -e "Total:   $TOTAL"
echo -e "${GREEN}Success: $SUCCESS${NC}"
echo -e "${RED}Failed:  $FAILED${NC}"
if [[ "$DRY_RUN" == "true" ]]; then
  echo -e "${YELLOW}Skipped: $SKIPPED (dry run)${NC}"
fi
