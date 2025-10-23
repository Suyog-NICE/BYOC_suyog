# Code Organization Preferences - Dominik Vasicek Review Pattern

## Pattern Description
Dominik has specific preferences for how code changes should be organized to improve readability and reviewability. He focuses on logical structure and review-friendly organization.

## Key Principles
- **Organize changes for easy review** by placing new code at the end
- **Maintain logical code structure** that makes sense contextually
- **Avoid confusing organizational patterns** that make code hard to understand
- **Consider reviewer perspective** when structuring changes

## Example Comments
- "Move the new stuff at the end. That would be easier to review"
- "I don't like this way of organizing things"
- "Just for readability" (when suggesting code reorganization)

## Code Examples

### ❌ Problematic Organization
```php
class SomeService
{
    // New method inserted in middle of existing methods
    public function existingMethodA() { }

    public function newMethodThatWasAdded() { }  // Added in PR, breaks flow

    public function existingMethodB() { }

    public function existingMethodC() { }
}
```

### ✅ Preferred Organization
```php
class SomeService
{
    // Keep existing methods together
    public function existingMethodA() { }

    public function existingMethodB() { }

    public function existingMethodC() { }

    // New methods added at the end for easier review
    public function newMethodThatWasAdded() { }
}
```

## Context
- Appears in PR #5232 with organizational feedback
- Focuses on maintainability and review efficiency
- Helps reduce cognitive load during code review
- Improves long-term code maintainability

## Related Patterns
- Semantic Naming Conventions
- Code Quality Standards
- Review Best Practices

## Keywords
code organization, review-friendly changes, readability, code structure, maintainability, logical grouping, reviewer experience
