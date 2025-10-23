# Test Duplication via Data Providers

## Context
**Reviewer**: Petr Zdenek (ptrzdnk)
**Source**: PR #19825 - Exception handling tests
**Date**: 2025-09-18
**Domain**: PHPUnit, Testing, Code Duplication, Exception Testing

## Problem Pattern
Multiple test methods with identical logic testing different exception types - a clear case for PHPUnit data providers to eliminate duplication.

## Before (Problematic Code)
```php
public function testUnlockContactWhenPostSavingVersionConflictExceptionIsThrown(): void
{
    $usersRoutingQueuesCollection = new UsersRoutingQueuesWithProficiencyCollection(self::USER_ID);
    $contact = ContactEntityCreatorTestTool::create(self::BRAND_ID, 'cd-1', '1001');
    // ... identical test setup ...
    $caseToUserPreAssigner = $this->createCaseToUserPreAssignerMockThrowingError(
        $contact,
        $usersRoutingQueuesCollection,
        CanNotPreAssignCaseToUserException::byCaseIdAndException(
            $contact->getContactNumber(),
            UnableToProcessOperationException::byOther(
                PostSavingVersionConflictException::create(self::BRAND_ID, 'cd-1'),
            ),
        ),
    );
    // ... identical assertions ...
}

public function testUnlockContactWhenUnresolvableVersionConflictExceptionIsThrown(): void
{
    // EXACT SAME LOGIC except different exception type:
    // UnresolvableVersionConflictException instead of PostSavingVersionConflictException
}
```

## After (Petr's Suggestion)
```php
/**
 * @dataProvider versionConflictExceptionProvider
 */
public function testUnlockContactWhenVersionConflictExceptionIsThrown(Exception $exception): void
{
    $usersRoutingQueuesCollection = new UsersRoutingQueuesWithProficiencyCollection(self::USER_ID);
    $contact = ContactEntityCreatorTestTool::create(self::BRAND_ID, 'cd-1', '1001');
    // ... shared test setup ...
    $caseToUserPreAssigner = $this->createCaseToUserPreAssignerMockThrowingError(
        $contact,
        $usersRoutingQueuesCollection,
        CanNotPreAssignCaseToUserException::byCaseIdAndException(
            $contact->getContactNumber(),
            UnableToProcessOperationException::byOther($exception),
        ),
    );
    // ... shared assertions ...
}

public function versionConflictExceptionProvider(): array
{
    return [
        'PostSavingVersionConflictException' => [
            PostSavingVersionConflictException::create(self::BRAND_ID, 'cd-1')
        ],
        'UnresolvableVersionConflictException' => [
            UnresolvableVersionConflictException::create(self::BRAND_ID, 'cd-1')
        ],
    ];
}
```

## Expert Reasoning
> "both tests look the same - why not to use data provider providing PostSavingVersionConflictException and UnresolvableVersionConflictException exceptions to throw?"

**Benefits**:
- Eliminates code duplication
- Single place to maintain test logic
- Easy to add new exception types
- Clearer test intent through naming
- Reduced maintenance burden

## When to Apply
- Multiple test methods with identical logic
- Testing different input values/exception types
- Similar test scenarios with small variations
- Exception handling tests with different exception classes

## Keywords
`PHPUnit`, `data providers`, `test duplication`, `exception testing`, `version conflict`, `contact pre-assignment`, `test maintenance`, `DRY principle`, `parameterized tests`, `testing patterns`
