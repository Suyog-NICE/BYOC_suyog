# Naming Clarity and Middleware Design Patterns

## Context
**Reviewer**: Vojtech Havranek (vojtahavranek)
**Source**: PR #19858 - Feature toggle middleware and naming
**Date**: 2025-09-22
**Domain**: PHP, Middleware, Feature Toggles, API Design, Naming Conventions

## Problem Pattern
Middleware and feature naming that could be misleading or overly broad, potentially causing confusion about functionality scope and purpose.

## Expert Reasoning

### On Middleware Naming
> "Maybe I would pick better naming. This sounds like all custom fields are ignored"

**Key Insight**: Vojtech focuses on preventing misleading names that could imply broader functionality than actually implemented.

### On Namespace Organization
> "So it does belong only to create endpoint?"

**Analysis**: Questions whether the namespace structure accurately reflects the middleware's scope and usage.

## Before (Problematic Naming)
```php
// Misleading - sounds like ALL custom fields are ignored
class NonexistentCustomFieldsRemoverFromRequestMiddleware implements Middleware
{
    // Implementation only handles NONEXISTENT fields, not all fields
    public function __invoke(RequestInterface $request, ResponseInterface $response, callable $next): ResponseInterface
    {
        // Logic only removes nonexistent custom fields, not all custom fields
    }
}

// Namespace suggests broader scope than actual usage
namespace BE\Dfo\Api\V3\Channels\Messages\Create;
```

## After (Vojtech's Implicit Suggestion)
```php
// Clearer naming that specifies what is actually removed
class MissingCustomFieldsRemoverMiddleware implements Middleware
// OR
class NonexistentFieldsFilterMiddleware implements Middleware
// OR
class InvalidCustomFieldsRemoverMiddleware implements Middleware

{
    public function __invoke(RequestInterface $request, ResponseInterface $response, callable $next): ResponseInterface
    {
        // Clear that only invalid/missing/nonexistent fields are processed
    }
}
```

## Vojtech's Naming Philosophy

### Precision Over Brevity
- Names should accurately describe the **actual scope** of functionality
- Avoid names that could be misinterpreted as having broader impact
- Question namespace organization when functionality is limited to specific endpoints

### Context-Specific Naming
- **"NonexistentCustomFieldsRemover"** sounds like it removes all custom fields
- Better: **"InvalidCustomFieldsFilter"** or **"MissingFieldsRemover"**
- Name should reflect the **condition being handled**, not just the **action being taken**

### Scope Validation
- If middleware belongs to a specific endpoint namespace, verify it's actually endpoint-specific
- Challenge namespace decisions that don't match actual usage patterns
- Ensure naming aligns with architectural boundaries

## When to Apply

### Question Names When:
- Class name could imply broader functionality than implemented
- Namespace structure doesn't match actual usage scope
- Multiple interpretations of the name are possible
- Name focuses on action but not on condition/criteria

### Improve Names By:
- Adding specificity about **what triggers** the action
- Clarifying the **scope** of the functionality
- Using terms that prevent misinterpretation
- Aligning namespace with actual usage patterns

## Keywords
`middleware naming`, `naming clarity`, `NonexistentCustomFieldsRemover`, `custom fields`, `API middleware`, `namespace organization`, `scope validation`, `naming precision`, `middleware design`, `feature toggle middleware`
