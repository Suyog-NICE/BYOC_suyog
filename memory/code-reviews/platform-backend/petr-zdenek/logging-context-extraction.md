# Logging Context Extraction

## Context
**Reviewer**: Petr Zdenek (ptrzdnk)
**Source**: PR #19844 - Feature toggle activation/deactivation
**Date**: 2025-09-19
**Domain**: PHP, Logging, Code Duplication, Feature Toggles

## Problem Pattern
Repeated logging statements with identical context arrays but different messages - opportunity to extract context preparation into helper methods.

## Before (Problematic Code)
```php
public function activate(int $brandId, string $featureId): void
{
    if ($this->featureStateResolver->isEnabledByFeatureId($brandId, $featureId)) {
        $this->logger->info(
            'Feature toggle activation skipped - already active',
            ['brandId' => $brandId, 'featureId' => $featureId]
        );
        return;
    }

    // ... activation logic ...

    $this->logger->info(
        'Feature toggle activated successfully',
        ['brandId' => $brandId, 'featureId' => $featureId]
    );
}

public function deactivate(int $brandId, string $featureId): void
{
    if (!$this->featureStateResolver->isEnabledByFeatureId($brandId, $featureId)) {
        $this->logger->info(
            'Feature toggle deactivation skipped - already inactive',
            ['brandId' => $brandId, 'featureId' => $featureId]  // Repeated context
        );
        return;
    }

    // ... deactivation logic ...

    $this->logger->info(
        'Feature toggle deactivated successfully',
        ['brandId' => $brandId, 'featureId' => $featureId]  // Repeated context
    );
}
```

## After (Petr's Suggestion)
```php
public function activate(int $brandId, string $featureId): void
{
    if ($this->featureStateResolver->isEnabledByFeatureId($brandId, $featureId)) {
        $this->logger->info(
            'Feature toggle activation skipped - already active',
            $this->prepareLogContext($brandId, $featureId)
        );
        return;
    }

    // ... activation logic ...

    $this->logger->info(
        'Feature toggle activated successfully',
        $this->prepareLogContext($brandId, $featureId)
    );
}

public function deactivate(int $brandId, string $featureId): void
{
    if (!$this->featureStateResolver->isEnabledByFeatureId($brandId, $featureId)) {
        $this->logger->info(
            'Feature toggle deactivation skipped - already inactive',
            $this->prepareLogContext($brandId, $featureId)
        );
        return;
    }

    // ... deactivation logic ...

    $this->logger->info(
        'Feature toggle deactivated successfully',
        $this->prepareLogContext($brandId, $featureId)
    );
}

private function prepareLogContext(int $brandId, string $featureId): array
{
    return [
        'brandId' => $brandId,
        'featureId' => $featureId,
    ];
}

// Alternative: More comprehensive logging helper
private function logFeatureToggleAction(string $message, int $brandId, string $featureId): void
{
    $this->logger->info($message, [
        'brandId' => $brandId,
        'featureId' => $featureId,
    ]);
}
```

## Expert Reasoning
> "info logs are all the same except of the message, so what about to extract perhaps at least `private function prepareLogContext(int $brandId, string $featureId): array` (if not all the `private function log(...)`)"

**Benefits**:
- Eliminates context array duplication
- Centralized logging context preparation
- Easier to modify context structure
- Consistent logging format across methods
- Single place to add additional context fields

## When to Apply
- Multiple logging calls with identical context arrays
- Logging patterns that repeat across methods
- Complex context preparation that could be standardized
- When logging context structure might evolve

## Keywords
`logging`, `context extraction`, `feature toggles`, `code duplication`, `log context`, `PSR-3`, `logging patterns`, `brand ID`, `feature ID`, `activation`, `deactivation`, `helper methods`
