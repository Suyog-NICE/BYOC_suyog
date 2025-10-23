# Method and Parameter Accuracy - Dominik Vasicek Review Pattern

## Pattern Description
Dominik places high importance on accurate method and parameter names that precisely reflect their actual functionality and behavior, not just their surface-level purpose.

## Key Principles
- **Method names must reflect all functionality** they perform, not just primary purpose
- **Parameter names should be descriptive** and behavior-focused
- **Remove unnecessary default values** that can cause confusion
- **Names should accurately represent the full scope** of what the code does

## Example Comments
- "This not only evaluates the FT, but also checks the timestamps... I would not name that **shouldSyncVideosWithin30Days**"
- "This ideally shouldn't reference existing job and their names. Use references semantics, not syntax when naming stuff"
- Suggesting `bool $shouldSyncVideosOlderThan30Days` instead of `bool $isSyncAllVideoJob = false`
- "I would personally just clarified variable name" with suggestion for `$shouldSyncVideosOnlyWithin30Days`

## Code Examples

### ❌ Problematic Patterns
```php
// Method name doesn't reflect full functionality
private function shouldSyncVideosWithin30Days($channel, $video, $flag): bool
{
    // This method actually:
    // 1. Checks feature toggle
    // 2. Evaluates timestamps
    // 3. Has complex conditional logic
    // But name only suggests timestamp checking
}

// Parameter name references implementation details
public function sync(bool $isSyncAllVideoJob = false)
{
    // Parameter name references specific job instead of behavior
}
```

### ✅ Preferred Patterns
```php
// Method name reflects complete functionality
private function shouldSyncVideo($channel, $video, bool $shouldApply30DayFilter): bool
{
    // Name reflects that it decides whether to sync, considering all factors
}

// Parameter names describe behavior and intent
public function sync(bool $shouldSyncVideosOlderThan30Days)
{
    // Parameter name describes what behavior it controls
}

// Alternative with even more clarity
public function sync(bool $shouldSyncVideosOnlyWithin30Days)
{
    // Makes the constraint very explicit
}
```

## Context
- Appears prominently in PR #5087 with multiple naming suggestions
- Also relevant in PR #5228 for method naming accuracy
- Critical for self-documenting code
- Helps future developers understand code intent

## Related Patterns
- Semantic Naming Conventions
- Code Quality Standards
- Self-Documenting Code

## Keywords
method accuracy, parameter naming, descriptive names, behavior-focused naming, self-documenting code, precise naming, functionality reflection
