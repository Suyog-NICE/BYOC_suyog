# Performance Awareness - Dominik Vasicek Review Pattern

## Pattern Description
Dominik actively identifies performance bottlenecks and inefficiencies in code, particularly focusing on operations that occur within loops or repeated contexts.

## Key Principles
- **Avoid expensive operations in loops** like reading feature toggles repeatedly
- **Identify performance bottlenecks** in critical code paths
- **Optimize resource usage** by moving expensive operations outside loops
- **Consider computational overhead** especially in high-frequency operations

## Example Comments
- "We are reading FT in a loop here...." (referring to Feature Toggle reads)

## Code Examples

### ❌ Problematic Pattern
```php
// Reading feature toggle inside loop - expensive operation repeated
foreach ($videos as $video) {
    if ($this->shouldSyncVideosWithin30Days($channel, $video, $isSyncAllVideoJob)) {
        // This method reads feature toggle on every iteration
        $this->processVideo($video);
    }
}

private function shouldSyncVideosWithin30Days($channel, $video, $flag): bool
{
    if ($flag && $this->brandFeatureReader->isFeatureEnabled($channel->getBrand(), $feature)) {
        // Feature toggle read happens for each video
        return $this->checkTimestamp($video);
    }
    return true;
}
```

### ✅ Preferred Pattern
```php
// Read feature toggle once before loop
$shouldApply30DayFilter = $isSyncAllVideoJob &&
    $this->brandFeatureReader->isFeatureEnabled($channel->getBrand(), $feature);

foreach ($videos as $video) {
    if ($this->shouldSyncVideo($video, $shouldApply30DayFilter)) {
        $this->processVideo($video);
    }
}

private function shouldSyncVideo($video, bool $shouldApply30DayFilter): bool
{
    if ($shouldApply30DayFilter) {
        return $this->checkTimestamp($video);
    }
    return true;
}
```

## Context
- Appears in PR #5087 when reviewing YouTube video synchronization code
- Focuses on feature toggle optimization in loops
- Critical for high-volume processing scenarios
- Helps maintain system performance under load

## Related Patterns
- Code Organization Preferences
- Resource Optimization
- Scalability Considerations

## Keywords
performance optimization, feature toggles, loop optimization, computational overhead, resource usage, scalability, expensive operations, bottlenecks
