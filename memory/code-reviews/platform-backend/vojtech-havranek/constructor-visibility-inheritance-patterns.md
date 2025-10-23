# Constructor Visibility and Inheritance Patterns

## Context
**Reviewer**: Vojtech Havranek (vojtahavranek)
**Source**: PR #19829 - Making IncontactApiException constructor protected
**Date**: 2025-09-17
**Domain**: PHP, Object-Oriented Design, Exception Handling, Inheritance

## Problem Pattern
Decision-making around constructor visibility in exception classes, specifically balancing protected constructors for factory method enforcement versus accessibility for inheritance.

## Expert Reasoning
> "Is it parent for any other exception? Wouldn't go for protected is not"

**Key Insight**: Vojtech's approach to constructor visibility is pragmatic and inheritance-aware:
- **Protected constructors** are justified when the class serves as a parent for other exceptions
- **If no inheritance is planned**, protected visibility may be unnecessary overhead
- **Design should follow actual usage patterns** rather than theoretical best practices

## Before (Problematic Approach)
```php
class IncontactApiException extends Exception
{
    // Public constructor - allows direct instantiation
    public function __construct(string $message, int $code = 0, ?Throwable $previous = null)
    {
        parent::__construct($message, $code, $previous);
    }

    public static function byAnotherException(Exception $exception): self
    {
        return new self($exception->getMessage(), $exception->getCode(), $exception);
    }
}

// Usage - both patterns possible, inconsistent
$ex1 = new IncontactApiException('Direct creation');  // Direct usage
$ex2 = IncontactApiException::byAnotherException($e); // Factory usage
```

## After (Vojtech's Consideration)
```php
class IncontactApiException extends Exception
{
    // Protected constructor - forces factory method usage, but only if inheritance is needed
    protected function __construct(string $message, int $code = 0, ?Throwable $previous = null)
    {
        parent::__construct($message, $code, $previous);
    }

    public static function byAnotherException(Exception $exception): self
    {
        return new self($exception->getMessage(), $exception->getCode(), $exception);
    }
}

// Child classes can still extend properly
class SpecificApiException extends IncontactApiException
{
    public static function becauseTimeout(): self
    {
        return new self('API timeout occurred', 408);
    }
}
```

## When to Apply Vojtech's Logic

### Use Protected Constructor When:
- Class is designed to be extended by child exception classes
- Consistency across exception hierarchy is important
- Factory methods provide meaningful business context
- Multiple creation patterns exist that should be standardized

### Keep Public Constructor When:
- Class is final or not intended for inheritance
- Simple, direct instantiation is the primary use case
- No factory methods are needed
- Over-engineering concerns outweigh design benefits

## Developer Response Pattern
In this case, the developer confirmed inheritance was needed:
> "Sadly it is :)" (regarding whether it's a parent for other exceptions)

This validated Vojtech's reasoning - protected constructor was appropriate because inheritance was actually planned.

## Keywords
`constructor visibility`, `protected constructor`, `inheritance patterns`, `exception design`, `factory methods`, `object-oriented design`, `PHP exceptions`, `IncontactApiException`, `inheritance planning`, `design decisions`
