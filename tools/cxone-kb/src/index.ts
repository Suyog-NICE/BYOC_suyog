#!/usr/bin/env node

import dotenv from 'dotenv';
import path from 'path';
import { existsSync } from 'fs';

// Try to load .env from project root (../../../.env relative to dist/index.js)
// This is primarily for local development
const envPath = path.resolve(__dirname, '../../../.env');
if (existsSync(envPath)) {
  const result = dotenv.config({ path: envPath, quiet: true });
  if (result.error) {
    console.error('❌ Failed to load .env file:', result.error);
  } else if (process.env.DEBUG_DOTENV) {
    console.log('✅ Loaded .env from:', envPath);
  }
} else if (process.env.DEBUG_DOTENV) {
  console.log('⚠️  No .env file found at:', envPath);
}

import { Command } from 'commander';
import { KnowledgeBaseApi, ListOptions, KnowledgeEntry } from './api';
import {
  displayError,
  displayEntry,
  displayList,
  displaySuccess,
  displayInfo,
  displayJson,
  displayFieldOptions,
  displayValidationErrors,
  configureColors,
} from './utils';
import { FieldValidator } from './validation';

const program = new Command();

program
  .name('cxone-kb')
  .description(
    'AI-friendly CLI for dx-knowledge-base - store and retrieve institutional knowledge.\n\n' +
    'Why this tool exists:\n' +
    '  • Automatic validation prevents errors before they hit the API\n' +
    '  • Clean text output (no JSON dumps) for AI agents and humans\n' +
    '  • Field validation with helpful suggestions for valid values\n' +
    '  • Semantic search for finding relevant knowledge by meaning\n' +
    '  • Environment-aware output (auto-disables colors in CI/Claude)\n\n' +
    'Use "cxone-kb fields" to see all valid field options.'
  )
  .version('1.0.0')
  .option('--debug', 'Enable debug mode (shows HTTP requests and responses)', false)
  .option('-k, --insecure', 'Disable SSL certificate verification (use with caution)', false)
  .option('--no-color', 'Disable colored output (auto-enabled in CI and when run by Claude)', false)
  .hook('preAction', (thisCommand) => {
    // Configure colors before any command runs
    const opts = thisCommand.optsWithGlobals();
    configureColors(opts.color === false); // --no-color sets color to false
  });

/**
 * List command - List knowledge entries with optional filters
 */
program
  .command('list')
  .description('List knowledge entries with optional filters')
  .option('-c, --collection <name>', 'Filter by collection (learnings, work_history, temporary_information, dx_alerts, dx_major_incidents, dx_known_errors, dx_swarms, dx_helpsite)', 'learnings')
  .option('-s, --search <query>', 'Semantic search query')
  .option('-l, --limit <number>', 'Maximum number of results', '50')
  .option('-o, --offset <number>', 'Offset for pagination', '0')
  .option('-t, --team <name>', 'Filter by team')
  .option('-d, --domain <name>', 'Filter by domain')
  .option('-cat, --category <name>', 'Filter by category')
  .option('-w, --workstream <name>', 'Filter by workstream')
  .option('-st, --source-type <type>', 'Filter by source type')
  .option('-v, --only-verified', 'Only show verified entries', false)
  .option('-j, --json', 'Output as JSON', false)
  .option('--verbose', 'Show full content', false)
  .action(async (options) => {
    try {
      const parentOpts = program.opts();
      const api = new KnowledgeBaseApi(parentOpts.debug, parentOpts.insecure);

      const listOptions: ListOptions = {
        collection: options.collection,
        search: options.search,
        limit: parseInt(options.limit, 10),
        offset: parseInt(options.offset, 10),
        team: options.team,
        domain: options.domain,
        category: options.category,
        workstream: options.workstream,
        sourceType: options.sourceType,
        onlyVerified: options.onlyVerified,
      };

      const entries = await api.list(listOptions);

      if (options.json) {
        displayJson(entries);
      } else {
        displayList(entries, options.collection);
        if (options.verbose && entries.length > 0) {
          entries.forEach((entry) => displayEntry(entry, true));
        }
      }
    } catch (error: any) {
      displayError(error);
      process.exit(1);
    }
  });

/**
 * Get command - Get a single knowledge entry by ID
 */
program
  .command('get')
  .description('Get a single knowledge entry by ID')
  .argument('<id>', 'Knowledge entry ID')
  .option('-c, --collection <name>', 'Collection name (learnings, work_history, temporary_information, dx_alerts, dx_major_incidents, dx_known_errors, dx_swarms, dx_helpsite)', 'learnings')
  .option('-j, --json', 'Output as JSON', false)
  .action(async (id, options) => {
    try {
      const parentOpts = program.opts();
      const api = new KnowledgeBaseApi(parentOpts.debug, parentOpts.insecure);
      const entry = await api.get(id, options.collection);

      if (options.json) {
        displayJson(entry);
      } else {
        displayEntry(entry, true);
      }
    } catch (error: any) {
      displayError(error);
      process.exit(1);
    }
  });

/**
 * Put command - Create or update a knowledge entry
 */
program
  .command('put')
  .description('Create or update a knowledge entry')
  .requiredOption('-c, --collection <name>', 'Collection name (learnings, work_history, temporary_information, dx_alerts, dx_major_incidents, dx_known_errors, dx_swarms, dx_helpsite)')
  .requiredOption('-desc, --description <text>', 'Short description of the entry')
  .requiredOption('-cont, --content <text>', 'Full content of the entry')
  .option('-i, --id <id>', 'Entry ID (for updates)')
  .option('-t, --team <name>', 'Team name')
  .option('-d, --domain <name>', 'Domain name')
  .option('-cat, --category <name>', 'Category name')
  .option('-w, --workstream <name>', 'Workstream name')
  .option('-st, --source-type <type>', 'Source type')
  .option('-su, --source-url <url>', 'Source URL')
  .option('-r, --repository <name>', 'Repository name (e.g., BrandEmbassy/platform-backend)')
  .option('-e, --expires-at <date>', 'Expiration date (ISO 8601 format)')
  .option('-j, --json', 'Output as JSON', false)
  .action(async (options) => {
    try {
      const parentOpts = program.opts();
      const api = new KnowledgeBaseApi(parentOpts.debug, parentOpts.insecure);

      // Always validate fields before submitting
      const validator = new FieldValidator(api);
      const validationResult = await validator.validateFields({
        collection: options.collection,
        team: options.team,
        domain: options.domain,
        category: options.category,
        sourceType: options.sourceType,
        workstream: options.workstream,
      });

      if (!validationResult.valid) {
        displayValidationErrors(validationResult.errors);
        console.log(
          '\nTip: Run',
          'cxone-kb fields',
          'to see all valid values.\n'
        );
        process.exit(1);
      }

      const entry: KnowledgeEntry = {
        collection: options.collection,
        description: options.description,
        content: options.content,
        team: options.team,
        domain: options.domain,
        category: options.category,
        workstream: options.workstream,
        sourceType: options.sourceType,
        sourceUrl: options.sourceUrl,
        repository: options.repository,
        expiresAt: options.expiresAt,
      };

      if (options.id) {
        entry.id = options.id;
      }

      const result = await api.put(entry);

      // The API doesn't return the collection field, so we need to add it for display
      result.collection = options.collection;

      if (options.json) {
        displayJson(result);
      } else {
        displaySuccess(
          options.id
            ? `Entry ${result.id} updated successfully`
            : `Entry ${result.id} created successfully`
        );
        displayEntry(result, false);
      }
    } catch (error: any) {
      displayError(error);
      process.exit(1);
    }
  });

/**
 * Delete command - Delete a knowledge entry by ID
 */
program
  .command('delete')
  .description('Delete a knowledge entry by ID')
  .argument('<id>', 'Knowledge entry ID')
  .option('-c, --collection <name>', 'Collection name (learnings, work_history, temporary_information, dx_alerts, dx_major_incidents, dx_known_errors, dx_swarms, dx_helpsite)', 'learnings')
  .action(async (id, options) => {
    try {
      const parentOpts = program.opts();
      const api = new KnowledgeBaseApi(parentOpts.debug, parentOpts.insecure);
      await api.delete(id, options.collection);
      displaySuccess(`Entry ${id} deleted successfully from collection '${options.collection}'`);
    } catch (error: any) {
      displayError(error);
      process.exit(1);
    }
  });

/**
 * Verify command - Verify a knowledge entry
 */
program
  .command('verify')
  .description('Verify a knowledge entry')
  .argument('<id>', 'Knowledge entry ID')
  .option('-c, --collection <name>', 'Collection name', 'learnings')
  .option('-u, --verified-until <date>', 'Verification expiry date (ISO 8601, defaults to 1 year from now)')
  .option('-j, --json', 'Output as JSON', false)
  .action(async (id, options) => {
    try {
      const parentOpts = program.opts();
      const api = new KnowledgeBaseApi(parentOpts.debug, parentOpts.insecure);
      const result = await api.verify(id, options.collection, options.verifiedUntil);

      if (options.json) {
        displayJson(result);
      } else {
        displaySuccess(`Entry ${id} verified successfully`);
        // Note: collection field is not returned by API for verify endpoint
        displayEntry(result, false);
      }
    } catch (error: any) {
      displayError(error);
      process.exit(1);
    }
  });

/**
 * Reject command - Reject a knowledge entry
 */
program
  .command('reject')
  .description('Reject a knowledge entry')
  .argument('<id>', 'Knowledge entry ID')
  .option('-c, --collection <name>', 'Collection name', 'learnings')
  .requiredOption('-r, --reason <text>', 'Rejection reason')
  .option('-j, --json', 'Output as JSON', false)
  .action(async (id, options) => {
    try {
      const parentOpts = program.opts();
      const api = new KnowledgeBaseApi(parentOpts.debug, parentOpts.insecure);
      const result = await api.reject(id, options.reason, options.collection);

      if (options.json) {
        displayJson(result);
      } else {
        displaySuccess(`Entry ${id} rejected successfully`);
        // Note: collection field is not returned by API for reject endpoint
        displayEntry(result, false);
      }
    } catch (error: any) {
      displayError(error);
      process.exit(1);
    }
  });

/**
 * Fields command - Get available field choices
 */
program
  .command('fields')
  .description('Get available field choices for forms')
  .option('-j, --json', 'Output as JSON', false)
  .action(async (options) => {
    try {
      const parentOpts = program.opts();
      const api = new KnowledgeBaseApi(parentOpts.debug, parentOpts.insecure);
      const fields = await api.getFields();

      if (options.json) {
        displayJson(fields);
      } else {
        displayFieldOptions(fields);
      }
    } catch (error: any) {
      displayError(error);
      process.exit(1);
    }
  });

/**
 * List Filter Options command - Display available filter values in human-readable format
 */
program
  .command('list-filter-options')
  .alias('options')
  .description('List all available filter options in user-friendly format')
  .option('-j, --json', 'Output as JSON', false)
  .action(async (options) => {
    try {
      const parentOpts = program.opts();
      const api = new KnowledgeBaseApi(parentOpts.debug, parentOpts.insecure);
      const fields = await api.getFields();

      if (options.json) {
        displayJson(fields);
      } else {
        displayFieldOptions(fields);
      }
    } catch (error: any) {
      displayError(error);
      process.exit(1);
    }
  });

/**
 * Collections command - List available collections
 */
program
  .command('collections')
  .description('List available collections')
  .option('-j, --json', 'Output as JSON', false)
  .action(async (options) => {
    try {
      const parentOpts = program.opts();
      const api = new KnowledgeBaseApi(parentOpts.debug, parentOpts.insecure);
      const collections = await api.listCollections();

      if (options.json) {
        displayJson(collections);
      } else {
        displayInfo(`Available collections (${collections.length}):`);
        collections.forEach((collection) => {
          console.log(`  • ${collection}`);
        });
        console.log();
      }
    } catch (error: any) {
      displayError(error);
      process.exit(1);
    }
  });

// Parse command line arguments
program.parse(process.argv);

// Show help if no command provided
if (!process.argv.slice(2).length) {
  program.outputHelp();
}
