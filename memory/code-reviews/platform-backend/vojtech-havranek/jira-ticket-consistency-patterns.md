# JIRA Ticket Consistency and Documentation Patterns

## Context
**Reviewer**: Vojtech Havranek (vojtahavranek)
**Source**: PR #19858 - Feature toggle with JIRA ticket references
**Date**: 2025-09-22
**Domain**: Feature Toggles, JIRA Integration, Documentation, Project Management

## Problem Pattern
Inconsistent JIRA ticket references between PR titles, feature toggle implementations, and documentation, leading to tracking and maintenance confusion.

## Expert Reasoning
> "I believe that we should use appropriate story if the change is in the general bucket epics (https://nice-ce-cxone-prod.atlassian.net/browse/DE-120954)"

**Key Insight**: Vojtech emphasizes proper JIRA ticket hierarchy and ensuring feature implementations reference the correct story rather than parent epics.

## Before (Problematic Approach)
```php
class FeatureIgnoreNonexistentCustomFieldsOnMessageCreate implements Feature
{
    final public const ID = 'ignore-nonexistent-custom-fields-on-message-create';

    public function getJiraTicket(): string
    {
        return 'DE-120954'; // ← References parent epic, not specific story
    }
}

// PR title: "DE-92512 [2/?] - Add feature toggle check..."
// But feature references DE-120954
// Inconsistent tracking across PR and implementation
```

## After (Vojtech's Guidance)
```php
class FeatureIgnoreNonexistentCustomFieldsOnMessageCreate implements Feature
{
    final public const ID = 'ignore-nonexistent-custom-fields-on-message-create';

    public function getJiraTicket(): string
    {
        return 'DE-92512'; // ← Matches PR title and actual story
    }

    public function getDescription(): string
    {
        return 'When creating a message (using \'/dfo/3.0/channels/:channelId/messages\'), ignore any custom fields that do not exist instead of throwing an error.';
        // ↑ Specific endpoint mentioned for clarity
    }
}
```

## Vojtech's Documentation Philosophy

### JIRA Reference Hierarchy
- **Use specific story tickets**, not parent epics
- **Ensure consistency** between PR titles and feature toggle JIRA references
- **Reference the correct work unit** that actually implements the feature

### Context-Rich Documentation
- Feature descriptions should include **specific API endpoints** affected
- Avoid generic descriptions that don't help developers understand impact
- Link documentation to actual implementation scope

### Traceability Requirements
- **PR title JIRA ticket** should match **feature toggle JIRA reference**
- Both should point to the **actual story being implemented**
- Parent epics are for organization, not direct feature attribution

## When to Apply

### Verify JIRA Consistency When:
- Creating feature toggles with JIRA references
- PR titles reference different tickets than feature implementations
- Working within epic/story hierarchies
- Multiple developers might need to trace feature origins

### Improve Documentation By:
- Specifying exact API endpoints in feature descriptions
- Using story-level tickets instead of epic-level tickets
- Ensuring PR titles match feature toggle JIRA references
- Providing context about what the feature actually does

## Common Issues Caught by Vojtech

### Epic vs Story Confusion
```php
// Wrong: References parent epic
getJiraTicket(): string { return 'DE-120954'; } // Parent epic

// Right: References specific story
getJiraTicket(): string { return 'DE-92512'; }  // Actual implementation story
```

### Generic vs Specific Descriptions
```php
// Generic: Doesn't specify where or how
return 'Ignore nonexistent custom fields on message create';

// Specific: Includes endpoint and context
return 'When creating a message (using \'/dfo/3.0/channels/:channelId/messages\'), ignore any custom fields that do not exist instead of throwing an error.';
```

## Keywords
`JIRA tickets`, `feature toggles`, `epic vs story`, `ticket consistency`, `documentation`, `traceability`, `feature descriptions`, `API endpoints`, `project management`, `DE-120954`, `DE-92512`
