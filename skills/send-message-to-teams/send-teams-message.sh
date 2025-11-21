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

# Interpret \n as newlines in the message
MESSAGE=$(echo -e "$MESSAGE")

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

# Parse message and convert markdown code blocks to CodeBlock elements
# Split on ``` delimiters and alternate between text and code blocks
parse_and_add_content() {
    local content="$1"
    local in_code_block=false
    local current_text=""
    local code_language=""
    local code_content=""

    # List of known languages that Teams CodeBlock supports
    # If language isn't in this list, we'll omit it to avoid errors
    local -A supported_languages=(
        [bash]=1 [shell]=1 [sh]=1
        [c]=1 [cpp]=1 [csharp]=1 [cs]=1
        [css]=1
        [go]=1
        [html]=1
        [java]=1
        [javascript]=1 [js]=1
        [json]=1
        [php]=1
        [python]=1 [py]=1
        [ruby]=1 [rb]=1
        [rust]=1
        [sql]=1
        [typescript]=1 [ts]=1
        [xml]=1
        [yaml]=1 [yml]=1
    )

    # Process line by line
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" =~ ^\`\`\`([a-zA-Z0-9]*) ]]; then
            # Code block delimiter
            if $in_code_block; then
                # Closing delimiter - add the code block (skip if empty)
                if [[ -n "$code_content" ]]; then
                    # Strip leading/trailing blank lines from code
                    code_content=$(echo "$code_content" | sed '/./,$!d' | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')

                    local code_block
                    # Only include language if it's in supported list
                    if [[ -n "$code_language" ]] && [[ -n "${supported_languages[$code_language]}" ]]; then
                        code_block=$(jq -n \
                            --arg code "$code_content" \
                            --arg lang "$code_language" \
                            '{
                                "type": "CodeBlock",
                                "codeSnippet": $code,
                                "language": $lang
                            }')
                    else
                        # Unsupported or no language - use CodeBlock without language
                        code_block=$(jq -n \
                            --arg code "$code_content" \
                            '{
                                "type": "CodeBlock",
                                "codeSnippet": $code
                            }')
                    fi
                    CARD_BODY=$(echo "$CARD_BODY" | jq --argjson block "$code_block" '. += [$block]')
                fi
                in_code_block=false
                code_content=""
                code_language=""
            else
                # Opening delimiter - flush any pending text first (skip if empty/whitespace-only)
                if [[ -n "$current_text" ]] && [[ "$current_text" =~ [^[:space:]] ]]; then
                    local text_block=$(jq -n \
                        --arg text "$current_text" \
                        '{
                            "type": "TextBlock",
                            "text": $text,
                            "wrap": true
                        }')
                    CARD_BODY=$(echo "$CARD_BODY" | jq --argjson block "$text_block" '. += [$block]')
                    current_text=""
                fi
                in_code_block=true
                code_language="${BASH_REMATCH[1]}"
            fi
        else
            # Regular line
            if $in_code_block; then
                # Add to code content
                if [[ -n "$code_content" ]]; then
                    code_content="$code_content"$'\n'"$line"
                else
                    code_content="$line"
                fi
            else
                # Add to text content
                if [[ -n "$current_text" ]]; then
                    current_text="$current_text"$'\n'"$line"
                else
                    current_text="$line"
                fi
            fi
        fi
    done <<< "$content"

    # Flush any remaining content (skip if empty/whitespace-only)
    if [[ -n "$current_text" ]] && [[ "$current_text" =~ [^[:space:]] ]]; then
        local text_block=$(jq -n \
            --arg text "$current_text" \
            '{
                "type": "TextBlock",
                "text": $text,
                "wrap": true
            }')
        CARD_BODY=$(echo "$CARD_BODY" | jq --argjson block "$text_block" '. += [$block]')
    fi

    if $in_code_block && [[ -n "$code_content" ]]; then
        # Unclosed code block - add it anyway (skip if empty)
        code_content=$(echo "$code_content" | sed '/./,$!d' | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')
        if [[ -n "$code_content" ]]; then
            local code_block=$(jq -n \
                --arg code "$code_content" \
                '{
                    "type": "CodeBlock",
                    "codeSnippet": $code
                }')
            CARD_BODY=$(echo "$CARD_BODY" | jq --argjson block "$code_block" '. += [$block]')
        fi
    fi
}

# Parse and add the message content
parse_and_add_content "$MODIFIED_MESSAGE"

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
