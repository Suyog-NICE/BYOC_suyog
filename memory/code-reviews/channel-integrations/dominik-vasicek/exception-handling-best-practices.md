# Exception Handling Best Practices - Dominik Vasicek Review Pattern

## Pattern Description
Dominik consistently emphasizes proper exception handling, specifically the importance of rethrowing exceptions to preserve complete stack traces for debugging.

## Key Principles
- **Always rethrow exceptions** instead of creating new ones without cause
- **Preserve stack trace information** for better debugging
- **Maintain error context** throughout the application layers

## Example Comments
- "We should rethrow the exception here, so we have the exact point where the exception was caught in the stack trace"
- "We should rethrow the exception here"

## Code Examples

### ❌ Problematic Pattern
```php
try {
    $decodedResponse = Json::decode($responseBody, Json::FORCE_ARRAY);
} catch (JsonException $exception) {
    new InvalidResponseException(
        'Failed to decode response',
        $exception->getCode()
    );
}
```

### ✅ Preferred Pattern
```php
try {
    $decodedResponse = Json::decode($responseBody, Json::FORCE_ARRAY);
} catch (JsonException $exception) {
    throw new InvalidResponseException(
        'Failed to decode response',
        $exception->getCode(),
        $exception  // Preserve the original exception as cause
    );
}
```

## Context
- Appears in multiple PRs (#5240, #5228)
- Critical for debugging and error tracking in production
- Helps maintain clear error propagation chains

## Related Patterns
- Code Quality Standards
- Debugging Best Practices
- Error Handling Architecture

## Keywords
exception handling, stack trace, debugging, error propagation, rethrow exceptions, JsonException, InvalidResponseException
