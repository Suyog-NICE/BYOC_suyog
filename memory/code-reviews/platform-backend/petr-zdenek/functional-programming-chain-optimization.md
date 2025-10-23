# Functional Programming Chain Optimization

## Context
**Reviewer**: Petr Zdenek (ptrzdnk)
**Source**: PR #19916 - Array processing for skill IDs
**Date**: 2025-09-29
**Domain**: PHP, Array Processing, Code Readability

## Problem Pattern
Replace complex functional programming chains (`array_map` → `array_filter` → `array_values`) with simple foreach loops when readability and maintainability suffer.

## Before (Problematic Code)
```php
// Complex chain that's hard to follow
$skillIds = array_map(
    static fn(RoutingQueue $routingQueue): ?int => $routingQueue->getSkillId(),
    $routingQueues
);
$filteredSkillIds = array_filter(
    $skillIds,
    static fn(?int $skillId): bool => $skillId !== null
);
return array_values($filteredSkillIds);
```

## After (Petr's Suggestion)
```php
// Simple, readable foreach approach
foreach ($routingQueues as $routingQueue) {
    $skillId = $routingQueue->getSkillId();
    if ($skillId !== null) {
        $skillIds[] = $skillId;
    }
}
return $skillIds;
```

## Expert Reasoning
> "what about to substitute this 'array_map > array_filter > array_values' cascade with simple foreach?"

**Benefits**:
- More readable and self-documenting
- Fewer temporary variables
- Clearer intent and logic flow
- Easier to debug and modify
- Better performance (single loop vs multiple array operations)

## When to Apply
- Array processing chains with 3+ operations
- Complex lambda functions that hurt readability
- Cases where intermediate arrays serve no purpose
- When debugging complex functional chains becomes difficult

## Keywords
`array_map`, `array_filter`, `array_values`, `foreach`, `functional programming`, `readability`, `PHP arrays`, `code simplification`, `performance optimization`, `skill processing`, `routing queues`
