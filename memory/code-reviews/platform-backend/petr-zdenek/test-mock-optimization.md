# Test Mock Optimization

## Context
**Reviewer**: Petr Zdenek (ptrzdnk)
**Source**: PR #19829 - Exception mocking in tests
**Date**: 2025-09-17
**Domain**: PHPUnit, Mockery, Testing, Performance, Test Optimization

## Problem Pattern
Creating real exception instances with unnecessary data/messages when only the exception type is needed for test assertions.

## Before (Problematic Code)
```php
private function createIncontactApiScriptExecutorWithErrorMock(): CxoneApiDigitalScriptExecutor
{
    $mockScriptExecutor = Mockery::mock(CxoneApiDigitalScriptExecutor::class);
    $mockScriptExecutor->expects('startScript')
        ->andThrow(IncontactApiException::byAnotherException(
            new Exception('Unexpected error on startScript')  // Unnecessary real exception
        ));

    return $mockScriptExecutor;
}

// Test only cares about exception type, not the message or details
public function testSomeExceptionHandling(): void
{
    $processor = new SomeProcessor($this->createIncontactApiScriptExecutorWithErrorMock());

    $this->expectException(IncontactApiException::class);  // Only type matters
    $processor->process();
}
```

## After (Petr's Suggestion)
```php
private function createIncontactApiScriptExecutorWithErrorMock(): CxoneApiDigitalScriptExecutor
{
    $mockScriptExecutor = Mockery::mock(CxoneApiDigitalScriptExecutor::class);
    $mockScriptExecutor->expects('startScript')
        ->andThrow(Mockery::mock(IncontactApiException::class));  // Mock exception, not real instance

    return $mockScriptExecutor;
}

// Test behavior remains the same but more efficient
public function testSomeExceptionHandling(): void
{
    $processor = new SomeProcessor($this->createIncontactApiScriptExecutorWithErrorMock());

    $this->expectException(IncontactApiException::class);  // Only type matters
    $processor->process();
}
```

## Expert Reasoning
> "you don't need the message at all so you are happy with the type only so the mock should be ok - just to avoid creating new Exception when not necessary"

**Benefits**:
- Avoids unnecessary object instantiation
- Faster test execution
- Clearer test intent (only type checking matters)
- Reduced memory allocation
- Less complex setup code

## When to Apply
- Tests that only check exception type, not content
- Exception mocking where message/data is irrelevant
- Performance-sensitive test suites
- Cases where exception details aren't part of the test assertion

## Anti-Pattern
Don't use mock exceptions when:
- Testing exception messages or codes
- Exception data is part of the business logic being tested
- Custom exception properties need validation

## Keywords
`Mockery`, `exception mocking`, `test performance`, `test optimization`, `IncontactApiException`, `mock objects`, `test efficiency`, `exception handling`, `type checking`, `resource optimization`
