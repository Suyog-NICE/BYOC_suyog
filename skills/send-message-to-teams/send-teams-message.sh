#!/bin/bash
# Send message to Microsoft Teams channel via Incoming Webhook
# Supports @mentions and markdown formatting

set -e

# Configuration
WEBHOOK_URL="${TEAMS_WEBHOOK_URL:-https://niceonline.webhook.office.com/webhookb2/cf968e4b-bb70-4c43-aee0-a2f77456b074@7123dabd-0e87-4da9-9cb9-b7ec82011aad/IncomingWebhook/efc4f16c3a4647eb8e6b03c5d575896c/9040ee51-c29b-49d5-910d-5f06d6f59c92/V2ZeW5ls94Qjnx6Wj5D23Dp6a75oGe8qKnNd6NgG9mkXU1}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Usage function
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Send a message to Microsoft Teams channel with support for @mentions and markdown.

OPTIONS:
    -m, --message TEXT          Message text (required)
    -t, --title TEXT           Message title/subject
    -u, --mentions USER_EMAILS  Comma-separated email addresses to mention (e.g., "user1@example.com,user2@example.com")
    -c, --color COLOR          Theme color in hex format (default: 0078D7)
    -w, --webhook URL          Override webhook URL (default: from TEAMS_WEBHOOK_URL env var)
    -h, --help                 Show this help message

EXAMPLES:
    # Simple message
    $0 -m "Build completed successfully"

    # Message with title and mentions
    $0 -t "PR Review Needed" -m "Please review PR #123" -u "john@example.com,jane@example.com"

    # Message with markdown formatting
    $0 -m "**Important**: Check [this PR](https://github.com/org/repo/pull/123)"

    # Using environment variable for webhook
    export TEAMS_WEBHOOK_URL="https://your-webhook-url"
    $0 -m "Hello Teams"

MENTIONS:
    Use email addresses in the -u flag. They will be converted to @mentions in the message.
    The script will automatically add <at>Name</at> tags around mentioned users in the message.

MARKDOWN SUPPORT:
    - **bold** or __bold__
    - *italic* or _italic_
    - [link text](URL)
    - Lists with - or *
    - Code with \`code\`

EOF
    exit 1
}

# Parse command line arguments
MESSAGE=""
TITLE=""
MENTIONS=""
COLOR="0078D7"

while [[ $# -gt 0 ]]; do
    case $1 in
        -m|--message)
            MESSAGE="$2"
            shift 2
            ;;
        -t|--title)
            TITLE="$2"
            shift 2
            ;;
        -u|--mentions)
            MENTIONS="$2"
            shift 2
            ;;
        -c|--color)
            COLOR="$2"
            shift 2
            ;;
        -w|--webhook)
            WEBHOOK_URL="$2"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo -e "${RED}Error: Unknown option: $1${NC}" >&2
            usage
            ;;
    esac
done

# Validate required arguments
if [[ -z "$MESSAGE" ]]; then
    echo -e "${RED}Error: Message is required (-m or --message)${NC}" >&2
    usage
fi

if [[ -z "$WEBHOOK_URL" ]]; then
    echo -e "${RED}Error: Webhook URL is required (use -w or set TEAMS_WEBHOOK_URL environment variable)${NC}" >&2
    exit 1
fi

# Function to escape JSON strings
escape_json() {
    echo "$1" | jq -Rs .
}

# Function to extract name from email
get_name_from_email() {
    local email="$1"
    # Extract name part before @ and convert dots/underscores to spaces
    local name="${email%%@*}"
    name="${name//./ }"
    name="${name//_/ }"
    # Capitalize first letter of each word
    echo "$name" | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) tolower(substr($i,2))}1'
}

# Build mentions entities and modify message
ENTITIES_JSON="[]"
MODIFIED_MESSAGE="$MESSAGE"

if [[ -n "$MENTIONS" ]]; then
    IFS=',' read -ra MENTION_ARRAY <<< "$MENTIONS"
    for email in "${MENTION_ARRAY[@]}"; do
        email=$(echo "$email" | xargs) # Trim whitespace
        if [[ -n "$email" ]]; then
            name=$(get_name_from_email "$email")
            mention_tag="<at>$name</at>"

            # Add mention entity
            ENTITIES_JSON=$(echo "$ENTITIES_JSON" | jq \
                --arg text "$mention_tag" \
                --arg id "$email" \
                --arg name "$name" \
                '. += [{
                    "type": "mention",
                    "text": $text,
                    "mentioned": {
                        "id": $id,
                        "name": $name
                    }
                }]')

            # Add mention to message if not already present
            if [[ "$MODIFIED_MESSAGE" != *"$mention_tag"* ]]; then
                MODIFIED_MESSAGE="$mention_tag $MODIFIED_MESSAGE"
            fi
        fi
    done
fi

# Build the Adaptive Card JSON
CARD_BODY="[]"

# Add title if provided
if [[ -n "$TITLE" ]]; then
    TITLE_JSON=$(jq -n \
        --arg title "$TITLE" \
        '{
            "type": "TextBlock",
            "size": "Large",
            "weight": "Bolder",
            "text": $title
        }')
    CARD_BODY=$(echo "$CARD_BODY" | jq --argjson title "$TITLE_JSON" '. += [$title]')
fi

# Add message text
MESSAGE_JSON=$(jq -n \
    --arg text "$MODIFIED_MESSAGE" \
    '{
        "type": "TextBlock",
        "text": $text,
        "wrap": true
    }')
CARD_BODY=$(echo "$CARD_BODY" | jq --argjson msg "$MESSAGE_JSON" '. += [$msg]')

# Build the complete payload
PAYLOAD=$(jq -n \
    --arg color "$COLOR" \
    --argjson body "$CARD_BODY" \
    --argjson entities "$ENTITIES_JSON" \
    '{
        "type": "message",
        "attachments": [
            {
                "contentType": "application/vnd.microsoft.card.adaptive",
                "contentUrl": null,
                "content": {
                    "$schema": "http://adaptivecards.io/schemas/adaptive-card.json",
                    "type": "AdaptiveCard",
                    "version": "1.4",
                    "body": $body,
                    "msteams": {
                        "width": "Full",
                        "entities": $entities
                    }
                }
            }
        ]
    }')

# Send the message
echo -e "${YELLOW}Sending message to Teams...${NC}"

HTTP_CODE=$(curl -s -o /tmp/teams-response.txt -w "%{http_code}" \
    -H "Content-Type: application/json" \
    -d "$PAYLOAD" \
    "$WEBHOOK_URL")

# Check response
if [[ "$HTTP_CODE" -eq 200 ]]; then
    echo -e "${GREEN}✅ Message sent successfully to Teams${NC}"
    exit 0
else
    echo -e "${RED}❌ Failed to send message to Teams${NC}" >&2
    echo -e "${RED}HTTP Status Code: $HTTP_CODE${NC}" >&2
    if [[ -f /tmp/teams-response.txt ]]; then
        echo -e "${RED}Response: $(cat /tmp/teams-response.txt)${NC}" >&2
        rm -f /tmp/teams-response.txt
    fi
    exit 1
fi
