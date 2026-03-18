#!/usr/bin/env node

const https = require('https');
const { URL } = require('url');
const fs = require('fs');
const path = require('path');

// Load environment variables from .env file
function loadEnvFile() {
    const envPath = path.resolve(__dirname, '../../.env');
    const envVars = {};

    try {
        if (fs.existsSync(envPath)) {
            const envContent = fs.readFileSync(envPath, 'utf8');
            const lines = envContent.split('\n');

            for (const line of lines) {
                // Skip empty lines and comments
                const trimmed = line.trim();
                if (!trimmed || trimmed.startsWith('#')) {
                    continue;
                }

                // Parse KEY=VALUE
                const match = trimmed.match(/^([^=]+)=(.*)$/);
                if (match) {
                    const key = match[1].trim();
                    let value = match[2].trim();

                    // Remove quotes if present
                    if ((value.startsWith('"') && value.endsWith('"')) ||
                        (value.startsWith("'") && value.endsWith("'"))) {
                        value = value.slice(1, -1);
                    }

                    envVars[key] = value;
                }
            }
        }
    } catch (error) {
        // Silently ignore .env file read errors
    }

    return envVars;
}

// Get webhook URL with precedence: ENV var > .env file
function getWebhookUrl(channel = 'dx-claude') {
    const channelMap = {
        'dx-claude': 'DX_CLAUDE_TEAMS_WEBHOOK_URL',
        'devops': 'DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL',
        'development': 'DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL',
        'scrum': 'DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL'
    };

    const envVarName = channelMap[channel];
    if (!envVarName) {
        throw new Error(`Invalid channel: ${channel}. Valid channels: dx-claude, devops, development, scrum`);
    }

    // ENV var takes precedence
    if (process.env[envVarName]) {
        return process.env[envVarName];
    }

    // Try .env file
    const envVars = loadEnvFile();
    if (envVars[envVarName]) {
        return envVars[envVarName];
    }

    return null;
}

// Parse command line arguments
function parseArgs() {
    const args = {
        message: null,
        title: null,
        mentions: null,
        color: '0078D7',
        channel: 'dx-claude',
        webhookUrl: null
    };

    for (let i = 2; i < process.argv.length; i++) {
        const arg = process.argv[i];
        const nextArg = process.argv[i + 1];

        switch (arg) {
            case '-m':
            case '--message':
                args.message = nextArg;
                i++;
                break;
            case '-t':
            case '--title':
                args.title = nextArg;
                i++;
                break;
            case '-u':
            case '--mentions':
                args.mentions = nextArg;
                i++;
                break;
            case '--color':
                args.color = nextArg;
                i++;
                break;
            case '-c':
            case '--channel':
                args.channel = nextArg;
                i++;
                break;
            case '-w':
            case '--webhook':
                args.webhookUrl = nextArg;
                i++;
                break;
            case '-h':
            case '--help':
                showHelp();
                process.exit(0);
        }
    }

    if (!args.message) {
        console.error('Error: Message is required (-m or --message)');
        process.exit(1);
    }

    // If webhook URL not explicitly provided, get it from channel
    if (!args.webhookUrl) {
        try {
            args.webhookUrl = getWebhookUrl(args.channel);
        } catch (error) {
            console.error(`Error: ${error.message}`);
            process.exit(1);
        }
    }

    if (!args.webhookUrl) {
        const channelMap = {
            'dx-claude': 'DX_CLAUDE_TEAMS_WEBHOOK_URL',
            'devops': 'DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL',
            'development': 'DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL',
            'scrum': 'DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL'
        };
        const envVarName = channelMap[args.channel] || 'DX_CLAUDE_TEAMS_WEBHOOK_URL';
        console.error(`Error: Webhook URL is required for channel '${args.channel}' (use -w, set ${envVarName} environment variable, or add it to .env file)`);
        process.exit(1);
    }

    return args;
}

function showHelp() {
    console.log(`Usage: send-teams-message.js [OPTIONS]

Send a message to Microsoft Teams channel with support for @mentions and markdown.

OPTIONS:
    -m, --message TEXT          Message text (required)
    -t, --title TEXT           Message title/subject
    -u, --mentions USER_EMAILS  Comma-separated email addresses to mention
    -c, --channel CHANNEL      Teams channel to send to: dx-claude (default), devops, development, scrum
    --color COLOR              Theme color in hex format (default: 0078D7)
    -w, --webhook URL          Override webhook URL (takes precedence over channel selection)
    -h, --help                 Show this help message

CHANNELS:
    dx-claude    - Default channel for general DX Claude notifications (DX_CLAUDE_TEAMS_WEBHOOK_URL)
    devops       - DevOps channel for infrastructure and deployment notifications (DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL)
    development  - Development channel for wide public announcements (DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL)
    scrum        - Daily scrum standup channel (DX_CLAUDE_TEAMS_SCRUM_WEBHOOK_URL)

CONFIGURATION:
    The webhook URL can be set in three ways (in order of precedence):
    1. Command line argument: -w or --webhook (overrides channel selection)
    2. Environment variable: DX_CLAUDE_TEAMS_*_WEBHOOK_URL (based on channel)
    3. .env file in project root: DX_CLAUDE_TEAMS_*_WEBHOOK_URL=<your-url>

    Required environment variables (add to .env file):
    - DX_CLAUDE_TEAMS_WEBHOOK_URL (for dx-claude channel)
    - DX_CLAUDE_TEAMS_DEVOPS_WEBHOOK_URL (for devops channel)
    - DX_CLAUDE_TEAMS_DEVELOPMENT_WEBHOOK_URL (for development channel)`);
}

// Supported languages for syntax highlighting
const SUPPORTED_LANGUAGES = new Set([
    'bash', 'shell', 'sh',
    'c', 'cpp', 'csharp', 'cs',
    'css',
    'go',
    'html',
    'java',
    'javascript', 'js',
    'json',
    'php',
    'python', 'py',
    'ruby', 'rb',
    'rust',
    'sql',
    'typescript', 'ts',
    'xml',
    'yaml', 'yml'
]);


// Check if a line contains a markdown link [text](url)
function hasLink(line) {
    return /\[([^\]]+)\]\(([^)]+)\)/.test(line);
}

// Check if a line is a markdown table row (starts and ends with |)
function isTableRow(line) {
    const trimmed = line.trim();
    return trimmed.startsWith('|') && trimmed.endsWith('|') && trimmed.length > 2;
}

// Check if a line is a markdown table separator (e.g. |---|---|)
function isTableSeparator(line) {
    return /^\|[\s\-|:]+\|$/.test(line.trim());
}

// Split a markdown table row into cell texts
function parseTableRowCells(line) {
    return line.trim()
        .slice(1, -1)
        .split('|')
        .map(cell => cell.trim());
}

// Convert cell text containing [text](url) patterns into RichTextBlock inlines
function cellTextToInlines(text) {
    const inlines = [];
    const regex = /\[([^\]]+)\]\(([^)]+)\)/g;
    let lastIndex = 0;
    let match;

    while ((match = regex.exec(text)) !== null) {
        if (match.index > lastIndex) {
            inlines.push({ type: 'TextRun', text: text.slice(lastIndex, match.index) });
        }
        inlines.push({
            type: 'TextRun',
            text: match[1],
            color: 'Accent',
            weight: 'Bolder',
            selectAction: { type: 'Action.OpenUrl', url: match[2] }
        });
        lastIndex = match.index + match[0].length;
    }

    if (lastIndex < text.length) {
        inlines.push({ type: 'TextRun', text: text.slice(lastIndex) });
    }

    return inlines;
}

// Build an Adaptive Card Table element from collected rows (requires Adaptive Cards v1.5+)
// Cell text may contain <br> to create multiple stacked items within a single cell.
function buildTableElement(tableRows) {
    if (tableRows.length === 0) return null;

    const numCols = Math.max(...tableRows.map(r => r.length));

    const acRows = tableRows.map((row, rowIndex) => ({
        type: 'TableRow',
        cells: row.map(cellText => {
            const parts = cellText.split('<br>').map(p => p.trim()).filter(Boolean);
            const items = parts.map(part => {
                if (hasLink(part)) {
                    return { type: 'RichTextBlock', inlines: cellTextToInlines(part) };
                }
                const block = { type: 'TextBlock', text: part, wrap: true };
                if (rowIndex === 0) block.weight = 'Bolder';
                return block;
            });
            return { type: 'TableCell', items: items.length > 0 ? items : [{ type: 'TextBlock', text: cellText, wrap: true }] };
        })
    }));

    return {
        type: 'Table',
        columns: Array(numCols).fill({ width: 1 }),
        rows: acRows,
        showGridLines: true,
        firstRowAsHeader: true
    };
}

// Convert a line containing [text](url) patterns into a RichTextBlock with clickable TextRuns.
// The link text is rendered bold + accent colour so it stands out as a hyperlink.
function lineToRichTextBlock(line, spacing) {
    const inlines = [];
    const regex = /\[([^\]]+)\]\(([^)]+)\)/g;
    let lastIndex = 0;
    let match;

    while ((match = regex.exec(line)) !== null) {
        if (match.index > lastIndex) {
            inlines.push({ type: 'TextRun', text: line.slice(lastIndex, match.index) });
        }
        inlines.push({
            type: 'TextRun',
            text: match[1],
            color: 'Accent',
            weight: 'Bolder',
            selectAction: { type: 'Action.OpenUrl', url: match[2] }
        });
        lastIndex = match.index + match[0].length;
    }

    if (lastIndex < line.length) {
        inlines.push({ type: 'TextRun', text: line.slice(lastIndex) });
    }

    const block = { type: 'RichTextBlock', inlines };
    if (spacing) block.spacing = spacing;
    return block;
}

// Parse markdown and extract code blocks.
// Lines containing [text](url) links are converted to RichTextBlock elements so that
// the links are rendered as clickable hyperlinks in Teams Adaptive Cards.
// Consecutive link lines are kept tight (spacing: None) while non-link text is grouped
// into regular TextBlocks where standard markdown (bold, bullets, etc.) works normally.
function parseMessage(message) {
    const lines = message.split('\n');
    const elements = [];
    let pendingTextLines = [];
    let inCodeBlock = false;
    let codeLines = [];
    let codeLanguage = null;
    let prevWasRichText = false;
    let inTable = false;
    let tableRows = [];

    function flushPendingText() {
        if (pendingTextLines.length === 0) return;
        const text = pendingTextLines.join('\n').trim();
        if (text) {
            elements.push({ type: 'TextBlock', text, wrap: true });
            prevWasRichText = false;
        }
        pendingTextLines = [];
    }

    function flushTable() {
        if (tableRows.length === 0) return;
        const tableEl = buildTableElement(tableRows);
        if (tableEl) elements.push(tableEl);
        tableRows = [];
        inTable = false;
        prevWasRichText = false;
    }

    for (const line of lines) {
        const codeBlockMatch = line.match(/^```([a-zA-Z0-9]*)/);

        if (codeBlockMatch) {
            if (inTable) flushTable();
            if (inCodeBlock) {
                // Closing code block
                flushPendingText();
                if (codeLines.length > 0) {
                    const codeContent = codeLines.join('\n');
                    const codeBlock = { type: 'CodeBlock', codeSnippet: codeContent };
                    if (codeLanguage && SUPPORTED_LANGUAGES.has(codeLanguage.toLowerCase())) {
                        codeBlock.language = codeLanguage.toLowerCase();
                    }
                    elements.push(codeBlock);
                    prevWasRichText = false;
                }
                inCodeBlock = false;
                codeLines = [];
                codeLanguage = null;
            } else {
                // Opening code block — flush accumulated text first
                flushPendingText();
                inCodeBlock = true;
                codeLanguage = codeBlockMatch[1] || null;
            }
        } else if (inCodeBlock) {
            codeLines.push(line);
        } else if (isTableRow(line)) {
            // Start or continue a markdown table; skip separator rows
            if (!inTable) {
                flushPendingText();
                inTable = true;
            }
            if (!isTableSeparator(line)) {
                tableRows.push(parseTableRowCells(line));
            }
        } else {
            if (inTable) flushTable();
            if (hasLink(line)) {
                // Flush any accumulated plain text before this link line
                flushPendingText();
                // Keep consecutive link lines tight; otherwise use default spacing
                const spacing = prevWasRichText ? 'None' : undefined;
                elements.push(lineToRichTextBlock(line, spacing));
                prevWasRichText = true;
            } else {
                pendingTextLines.push(line);
                prevWasRichText = false;
            }
        }
    }

    // Flush any remaining table or plain text
    if (inTable) flushTable();
    flushPendingText();

    // Handle unclosed code block
    if (inCodeBlock && codeLines.length > 0) {
        elements.push({ type: 'CodeBlock', codeSnippet: codeLines.join('\n') });
    }

    return elements;
}

// Process mentions
function processMentions(message, mentions) {
    if (!mentions) {
        return { modifiedMessage: message, entities: [] };
    }

    const emails = mentions.split(',').map(e => e.trim());
    const entities = [];
    let modifiedMessage = message;

    for (const email of emails) {
        const name = email.split('@')[0]
            .split('.')
            .map(part => part.charAt(0).toUpperCase() + part.slice(1))
            .join(' ');

        const mentionTag = `<at>${name}</at>`;

        entities.push({
            type: 'mention',
            text: mentionTag,
            mentioned: {
                id: email,
                name: name
            }
        });

        // Add mention to message if not already there
        if (!modifiedMessage.includes(mentionTag)) {
            modifiedMessage = `${mentionTag} ${modifiedMessage}`;
        }
    }

    return { modifiedMessage, entities };
}

// Build Adaptive Card payload
function buildPayload(args) {
    const { message, title, mentions, color } = args;

    // Process mentions
    const { modifiedMessage, entities } = processMentions(message, mentions);

    // Parse message into elements
    const messageElements = parseMessage(modifiedMessage);

    // Build card body
    const body = [];

    // Add title if provided
    if (title) {
        body.push({
            type: 'TextBlock',
            size: 'Large',
            weight: 'Bolder',
            text: title
        });
    }

    // Add message elements
    body.push(...messageElements);

    // Build complete payload
    return {
        type: 'message',
        attachments: [{
            contentType: 'application/vnd.microsoft.card.adaptive',
            contentUrl: null,
            content: {
                '$schema': 'http://adaptivecards.io/schemas/adaptive-card.json',
                type: 'AdaptiveCard',
                version: '1.5',
                body: body,
                msteams: {
                    width: 'Full',
                    entities: entities
                }
            }
        }]
    };
}

// Send message to Teams
function sendToTeams(webhookUrl, payload) {
    return new Promise((resolve, reject) => {
        const url = new URL(webhookUrl);
        const data = JSON.stringify(payload);
        const dataBuffer = Buffer.from(data, 'utf8');

        const options = {
            hostname: url.hostname,
            port: url.port || 443,
            path: url.pathname + url.search,
            method: 'POST',
            headers: {
                'Content-Type': 'application/json; charset=utf-8',
                'Content-Length': dataBuffer.length
            }
        };

        const req = https.request(options, (res) => {
            let responseData = '';

            res.on('data', (chunk) => {
                responseData += chunk;
            });

            res.on('end', () => {
                if (res.statusCode === 200 && responseData.trim() === '1') {
                    resolve();
                } else {
                    reject(new Error(`HTTP ${res.statusCode}: ${responseData}`));
                }
            });
        });

        req.on('error', (error) => {
            reject(error);
        });

        req.write(dataBuffer);
        req.end();
    });
}

// Main function
async function main() {
    try {
        const args = parseArgs();

        console.log('\x1b[1;33mSending message to Teams...\x1b[0m');

        const payload = buildPayload(args);
        await sendToTeams(args.webhookUrl, payload);

        console.log('\x1b[0;32m✅ Message sent successfully to Teams\x1b[0m');
        process.exit(0);
    } catch (error) {
        console.error('\x1b[0;31m❌ Failed to send message to Teams\x1b[0m');
        console.error(`Error: ${error.message}`);
        process.exit(1);
    }
}

main();
