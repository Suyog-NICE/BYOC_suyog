#!/usr/bin/env node

const https = require('https');
const { URL } = require('url');

// Parse command line arguments
function parseArgs() {
    const args = {
        message: null,
        title: null,
        mentions: null,
        color: '0078D7',
        webhookUrl: process.env.TEAMS_WEBHOOK_URL || null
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
            case '-c':
            case '--color':
                args.color = nextArg;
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

    if (!args.webhookUrl) {
        console.error('Error: Webhook URL is required (use -w or set TEAMS_WEBHOOK_URL environment variable)');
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
    -c, --color COLOR          Theme color in hex format (default: 0078D7)
    -w, --webhook URL          Override webhook URL (default: from TEAMS_WEBHOOK_URL env var)
    -h, --help                 Show this help message`);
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

// Parse markdown and extract code blocks
function parseMessage(message) {
    const lines = message.split('\n');
    const elements = [];
    let currentText = [];
    let inCodeBlock = false;
    let codeLines = [];
    let codeLanguage = null;

    for (const line of lines) {
        const codeBlockMatch = line.match(/^```([a-zA-Z0-9]*)/);

        if (codeBlockMatch) {
            if (inCodeBlock) {
                // Closing code block
                if (codeLines.length > 0) {
                    const codeContent = codeLines.join('\n');
                    const codeBlock = {
                        type: 'CodeBlock',
                        codeSnippet: codeContent
                    };

                    // Add language if supported
                    if (codeLanguage && SUPPORTED_LANGUAGES.has(codeLanguage.toLowerCase())) {
                        codeBlock.language = codeLanguage.toLowerCase();
                    }

                    elements.push(codeBlock);
                }
                inCodeBlock = false;
                codeLines = [];
                codeLanguage = null;
            } else {
                // Opening code block - flush current text first
                if (currentText.length > 0) {
                    const text = currentText.join('\n').trim();
                    if (text) {
                        elements.push({
                            type: 'TextBlock',
                            text: text,
                            wrap: true
                        });
                    }
                    currentText = [];
                }
                inCodeBlock = true;
                codeLanguage = codeBlockMatch[1] || null;
            }
        } else {
            if (inCodeBlock) {
                codeLines.push(line);
            } else {
                currentText.push(line);
            }
        }
    }

    // Flush remaining content
    if (currentText.length > 0) {
        const text = currentText.join('\n').trim();
        if (text) {
            elements.push({
                type: 'TextBlock',
                text: text,
                wrap: true
            });
        }
    }

    // Handle unclosed code block
    if (inCodeBlock && codeLines.length > 0) {
        elements.push({
            type: 'CodeBlock',
            codeSnippet: codeLines.join('\n')
        });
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
                version: '1.4',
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
