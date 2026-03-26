import chalk from 'chalk';
import { ApiError, KnowledgeEntry, ValidationError } from './api';

/**
 * Detect if colors should be disabled
 * Auto-disables in CI environments (GITHUB_ACTIONS, CI) and when run by Claude (CLAUDECODE)
 */
export function shouldDisableColors(): boolean {
  // Check if explicitly disabled via NO_COLOR environment variable (standard)
  if (process.env.NO_COLOR) {
    return true;
  }

  // Auto-disable in CI environments
  if (process.env.CI === 'true' || process.env.GITHUB_ACTIONS === 'true') {
    return true;
  }

  // Auto-disable when run by Claude
  if (process.env.CLAUDECODE === '1') {
    return true;
  }

  return false;
}

/**
 * Configure chalk based on color settings
 */
export function configureColors(noColor: boolean): void {
  if (noColor || shouldDisableColors()) {
    chalk.level = 0; // Disable all colors
  }
}

/**
 * Display error messages in a user-friendly format
 */
export function displayError(error: ApiError): void {
  console.error(chalk.red.bold('\n❌ Error:'), chalk.red(error.message));

  if (error.statusCode) {
    console.error(chalk.cyan(`   Status Code: ${error.statusCode}`));
  }

  if (error.errors && error.errors.length > 0) {
    console.error(chalk.yellow.bold('\n📋 Validation Errors:'));
    error.errors.forEach((err: ValidationError) => {
      console.error(chalk.yellow(`   • ${err.field}:`), chalk.white(err.message));
    });
  }

  console.error(); // Empty line
}

/**
 * Display a single knowledge entry
 */
export function displayEntry(entry: KnowledgeEntry, verbose: boolean = false): void {
  console.log(chalk.cyan.bold(`\n📄 Entry ID: ${entry.id || 'N/A'}`));
  console.log(chalk.cyan('─'.repeat(60)));

  console.log(chalk.bold('Collection:'), entry.collection || chalk.dim('(not provided by API)'));
  console.log(chalk.bold('Description:'), entry.description);

  if (verbose) {
    console.log(chalk.bold('\nContent:'));
    console.log(chalk.cyan('─'.repeat(60)));
    console.log(entry.content);
    console.log(chalk.cyan('─'.repeat(60)));
  } else {
    const preview = entry.content.substring(0, 100);
    console.log(chalk.bold('Content:'), preview + (entry.content.length > 100 ? '...' : ''));
  }

  // Metadata
  const metadata: string[] = [];
  if (entry.team) metadata.push(`Team: ${entry.team}`);
  if (entry.domain) metadata.push(`Domain: ${entry.domain}`);
  if (entry.category) metadata.push(`Category: ${entry.category}`);
  if (entry.workstream) metadata.push(`Workstream: ${entry.workstream}`);
  if (entry.sourceType) metadata.push(`Source: ${entry.sourceType}`);
  if (entry.repository) metadata.push(`Repository: ${entry.repository}`);

  if (metadata.length > 0) {
    console.log(chalk.bold('\nMetadata:'), metadata.join(' | '));
  }

  // Verification status
  // Derive verified status: API returns verifiedBy and/or isVerifiedUntil, not a boolean
  const isVerified = entry.isVerified || !!entry.verifiedBy || !!entry.isVerifiedUntil;
  if (isVerified) {
    console.log(
      chalk.green.bold('\n✓ Verified'),
      entry.verifiedBy ? chalk.cyan(`by ${entry.verifiedBy}`) : '',
      entry.verifiedAt ? chalk.cyan(`on ${entry.verifiedAt}`) : ''
    );
  } else if (entry.rejectedBy) {
    console.log(
      chalk.red.bold('\n✗ Rejected'),
      entry.rejectedBy ? chalk.cyan(`by ${entry.rejectedBy}`) : '',
      entry.rejectedAt ? chalk.cyan(`on ${entry.rejectedAt}`) : ''
    );
    if (entry.rejectionReason) {
      console.log(chalk.red('  Reason:'), entry.rejectionReason);
    }
  } else {
    console.log(chalk.yellow.bold('\n⏳ Unverified'));
  }

  // Timestamps
  if (verbose) {
    if (entry.createdBy) console.log(chalk.cyan(`Created by: ${entry.createdBy}`));
    if (entry.createdAt) console.log(chalk.cyan(`Created at: ${entry.createdAt}`));
    if (entry.updatedAt) console.log(chalk.cyan(`Updated at: ${entry.updatedAt}`));
    if (entry.expiresAt) console.log(chalk.yellow(`Expires at: ${entry.expiresAt}`));
    if (entry.sourceUrl) console.log(chalk.blue(`Source URL: ${entry.sourceUrl}`));
  }
}

/**
 * Display a list of knowledge entries in table format
 */
export function displayList(entries: KnowledgeEntry[], collection?: string): void {
  if (entries.length === 0) {
    console.log(chalk.yellow('\n⚠ No entries found'));
    return;
  }

  console.log(chalk.green.bold(`\n✓ Found ${entries.length} entries:\n`));

  entries.forEach((entry, index) => {
    const verified = entry.isVerified || !!entry.verifiedBy || !!entry.isVerifiedUntil;
    const status = verified
      ? chalk.green('✓')
      : entry.rejectedBy
      ? chalk.red('✗')
      : chalk.yellow('⏳');

    const preview = entry.description.substring(0, 60);
    const description = preview + (entry.description.length > 60 ? '...' : '');

    // Use provided collection param, or fall back to entry.collection
    const displayCollection = collection || entry.collection;

    console.log(
      chalk.cyan(`${index + 1}.`),
      status,
      chalk.cyan(`[${entry.id}]`),
      displayCollection ? chalk.bold(`[${displayCollection}]`) : '',
      chalk.cyan('→'),
      description
    );

    // Show metadata on second line
    const metadata: string[] = [];
    if (entry.team) metadata.push(chalk.blue(entry.team));
    if (entry.workstream) metadata.push(chalk.magenta(entry.workstream));
    if (entry.category) metadata.push(chalk.yellow(entry.category));

    if (metadata.length > 0) {
      console.log('  ', metadata.join(' | '));
    }
  });

  console.log(); // Empty line
}

/**
 * Display success message
 */
export function displaySuccess(message: string): void {
  console.log(chalk.green.bold('\n✓'), chalk.green(message), '\n');
}

/**
 * Display info message
 */
export function displayInfo(message: string): void {
  console.log(chalk.blue.bold('\nℹ'), chalk.blue(message), '\n');
}

/**
 * Display JSON output
 */
export function displayJson(data: any): void {
  console.log(JSON.stringify(data, null, 2));
}

/**
 * Display field options in a user-friendly format
 */
export function displayFieldOptions(fieldsData: any): void {
  const fields = fieldsData.fields;

  console.log(chalk.cyan.bold('\n📋 Available Filter Options\n'));

  Object.keys(fields).forEach((fieldName) => {
    const field = fields[fieldName];
    console.log(chalk.yellow.bold(`${field.label}:`));
    console.log(chalk.cyan(`  ${field.description}`));
    console.log(chalk.white('  Valid values:'));

    field.choices.forEach((choice: any) => {
      console.log(chalk.green(`    • ${choice.value}`), chalk.cyan(`- ${choice.label}`));
    });

    console.log(); // Empty line between fields
  });
}

/**
 * Display validation errors
 */
export function displayValidationErrors(errors: string[]): void {
  console.error(chalk.red.bold('\n❌ Validation Errors:\n'));
  errors.forEach((error) => {
    console.error(chalk.red('  ' + error));
    console.error(); // Empty line between errors
  });
}
