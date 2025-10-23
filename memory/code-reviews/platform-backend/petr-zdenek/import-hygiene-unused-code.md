# Import Hygiene and Unused Code Detection

## Context
**Reviewer**: Petr Zdenek (ptrzdnk)
**Source**: PR #19829 - Exception class refactoring
**Date**: 2025-09-17
**Domain**: PHP, Code Quality, Import Management, Unused Code

## Problem Pattern
Inconsistent import usage, unused methods, and mixed import styles that reduce code maintainability and clarity.

## Issues Identified

### 1. Unused Static Methods
```php
class IncontactApiException extends Exception
{
    // ... other methods ...

    public static function becauseTooManyRequests(): self  // ← Petr caught this
    {
        return new self('Too many requests', 429);
    }
}
```

**Petr's Comment**: "not used anywhere"

### 2. Inconsistent Import Style
```php
// Inconsistent: Using fully qualified name when import exists
protected function __construct(string $message, int $code = 0, ?\Throwable $previous = null)
//                                                            ^^^^^^^^^^
// But imports include:
use Throwable;
```

**Petr's Suggestion**:
```php
// Consistent: Use imported type
protected function __construct(string $message, int $code = 0, ?Throwable $previous = null)
//                                                            ^^^^^^^^^^
```

## Expert Reasoning

### Unused Code Detection
> "not used anywhere"

Petr consistently catches:
- Unused static factory methods
- Dead code that will never be called
- Methods added "for future use" but not immediately needed

### Import Consistency
Prefers clean, consistent import usage:
- Use imported types instead of fully qualified names
- Remove unused imports
- Maintain consistent import style throughout files

## When to Apply

### Remove Unused Code When:
- Methods/classes have no references in codebase
- "Future-proofing" code that isn't actually needed yet
- Dead code from refactoring that wasn't cleaned up

### Fix Import Style When:
- Mixing `\FullyQualified` and imported types
- Unused imports exist in use statements
- Inconsistent import patterns across similar files

## Best Practices

### Clean Imports
```php
<?php

namespace BE\InContact\IncontactApi;

use Exception;
use Throwable;  // Import what you use

class IncontactApiException extends Exception
{
    protected function __construct(string $message, int $code = 0, ?Throwable $previous = null)
    //                                                            ^^^^^^^^^^ Use imported type
    {
        parent::__construct($message, $code, $previous);
    }

    // Only include methods that are actually used
}
```

### Developer Response Pattern
When Petr catches unused code, developers often respond:
> "This method will be used in a follow-up PR. Since it's already here, I'd prefer to keep it rather than remove and re-add later."

**Recommendation**: Add TODO comments for future-intended code, or better yet, add it when actually needed.

## Keywords
`import hygiene`, `unused code`, `dead code detection`, `import consistency`, `Throwable`, `fully qualified names`, `use statements`, `code cleanup`, `static methods`, `exception constructors`
