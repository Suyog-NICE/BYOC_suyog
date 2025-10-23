# Semantic Naming Conventions - Dominik Vasicek Review Pattern

## Pattern Description
Dominik strongly advocates for semantic method names that describe behavior and intent rather than implementation details. He prefers meaningful naming over getter chains and syntax-based naming.

## Key Principles
- **Use semantic method names** instead of getter chains
- **Name based on behavior/intent** not implementation details
- **Avoid syntax-based naming** that references specific job names or technical details
- **Choose names that accurately reflect functionality**

## Example Comments
- "Use semantic method name instead of getter chain" (repeated 4 times in PR #5240)
- "This ideally shouldn't reference existing job and their names. Use references semantics, not syntax when naming stuff"
- "This not only evaluates the FT, but also checks the timestamps... I would not name that **shouldSyncVideosWithin30Days**"
- "Shouldn't this be `getDefaultThreadDataFromMessage`?"

## Code Examples

### ❌ Problematic Patterns
```php
// Getter chain instead of semantic method
$user->getBrand()->getSettings()->isFeatureEnabled()

// Syntax-based naming referencing job names
bool $isSyncAllVideoJob = false

// Inaccurate method name for complex behavior
private function shouldSyncVideosWithin30Days() // but also checks feature toggles
```

### ✅ Preferred Patterns
```php
// Semantic method name
$user->hasFeatureEnabled()

// Behavior-based naming
bool $shouldSyncVideosOlderThan30Days

// Accurate method name reflecting all functionality
private function shouldSyncVideo() // when it checks both time and feature toggles
```

## Context
- Most frequent pattern in Dominik's reviews
- Appears in PRs #5240, #5228, #5087
- Critical for code readability and maintainability
- Helps create self-documenting code

## Related Patterns
- Code Organization Preferences
- Method Naming Accuracy
- Clean Code Principles

## Keywords
semantic naming, method names, getter chains, behavior-based naming, readable code, self-documenting code, variable naming, parameter naming
