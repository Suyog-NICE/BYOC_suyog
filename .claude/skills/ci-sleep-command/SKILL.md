---
name: "CI Sleep Command Usage"
description: "Proper usage of sleep command in GitHub Actions runner environment with timeout considerations"
when_to_use: "When you are running in github actions runner and need to sleep/wait for some user action or external process"
allowed-tools: "Bash(sleep:*)"
---

# CI Sleep Command Usage

## Purpose
Provides guidance for safely using the `sleep` command in GitHub Actions runner environments, with critical timeout limitations and best practices for waiting in CI contexts.

## When to Use This Skill

### ✅ Appropriate Sleep Usage
- **Waiting for user responses** in interactive CI patterns
- **Polling external services** with reasonable intervals
- **Rate limiting** API calls or operations
- **Coordinating timing** between parallel processes
- **Allowing services to stabilize** after startup

### ⚠️ Consider Alternatives For
- **Long-running processes** (>5 minutes) - consider splitting tasks
- **Database migrations** - use proper wait-for-ready patterns
- **File system operations** - use active polling with timeouts
- **Network operations** - implement proper retry with exponential backoff

## Critical Timeout Limitations

### 🚨 120-Second Hard Limit
**The Bash tool in GitHub Actions has a 120-second timeout**:
- Any `sleep` command lasting 120+ seconds will cause the Bash tool to timeout
- This results in tool failure and potential workflow interruption
- **Recommended maximum: ~100 seconds** to maintain safety buffer

### Safe Sleep Patterns

#### Single Sleep (Recommended Pattern)
```bash
# ✅ SAFE: Under 100 seconds with buffer
sleep 90

# ✅ SAFE: Multiple shorter sleeps
sleep 60
sleep 30

# ❌ UNSAFE: Will timeout
sleep 120
sleep 150
```

#### Multiple Sleep Cycles (For Longer Waits)
```bash
# ✅ SAFE: Break long waits into chunks
for i in {1..3}; do
  echo "Wait cycle $i/3..."
  sleep 90
  # Check condition here
done

# ✅ SAFE: Progressive waiting with checks
sleep 30
echo "First check..."
sleep 60
echo "Second check..."
sleep 90
echo "Final check..."
```

## Best Practices

### 1. Always Include Progress Indicators
```bash
echo "Waiting 90 seconds for user response..."
sleep 90
echo "Wait completed, checking for updates..."
```

### 2. Use Meaningful Sleep Durations
```bash
# ✅ GOOD: Purpose-driven timing
sleep 100  # Standard user response window in CI interactive pattern
sleep 30   # API rate limit cooldown
sleep 10   # Service stabilization delay

# ❌ AVOID: Arbitrary long sleeps
sleep 200  # Will timeout
sleep 75   # No clear purpose
```

### 3. Combine with Active Checking
```bash
# ✅ OPTIMAL: Sleep with active monitoring
echo "Waiting for external process (max 90s)..."
for i in {1..9}; do
  sleep 10
  if check_condition; then
    echo "Condition met, proceeding..."
    break
  fi
  echo "Still waiting... (${i}0s elapsed)"
done
```

### 4. Handle Timeout Scenarios
```bash
# ✅ GOOD: Explicit timeout handling
echo "Starting 90-second wait..."
sleep 90
if ! verify_expected_state; then
  echo "⚠️ Timeout reached without expected result"
  echo "This is normal for CI environments - proceeding with fallback"
fi
```

## Common CI Sleep Scenarios

### Interactive User Response Pattern
```bash
# Standard pattern from ci-claude-interactive-pattern skill
echo "Posted question to user, starting monitoring cycle..."

# 3-check pattern with safe intervals
sleep 100  # Wait 1 cycle
echo "First check for user response..."
# [check logic here]

sleep 100  # Wait 2 cycles
echo "Second check for user response..."
# [check logic here]

sleep 100  # Wait 3 cycles
echo "Final check for user response..."
# [check logic here]
```

### API Rate Limiting
```bash
# Respect API rate limits
echo "Making API call batch 1..."
# [API calls]
echo "Rate limit cooldown (30s)..."
sleep 30

echo "Making API call batch 2..."
# [API calls]
```

### Service Coordination
```bash
# Allow services to start up
echo "Services starting, allowing stabilization time..."
sleep 20
echo "Proceeding with dependent operations..."
```

## Error Prevention

### ❌ Common Mistakes
```bash
# Will cause Bash tool timeout
sleep 120
sleep 300

# Unclear purpose - hard to debug
sleep 45

# No feedback - appears stuck
sleep 90  # Silent wait
```

### ✅ Corrected Approaches
```bash
# Safe duration with clear purpose
echo "Waiting for user response (100s timeout)..."
sleep 100
echo "Wait completed"

# Clear feedback during wait
echo "Processing in background, checking every 30s..."
for i in {1..3}; do
  sleep 30
  echo "Check $i/3 complete"
done
```

## Integration with Other Skills

### With `ci-claude-interactive-pattern`
This skill provides the sleep implementation for the interactive pattern:
```bash
# From ci-claude-interactive-pattern workflow
echo "Executing 3-check monitoring cycle..."
sleep 100  # Using ci-sleep-command guidelines
# [check for user response]
sleep 100  # Safe duration maintained
# [check for user response]
sleep 100  # Final check
# [final response handling]
```

### With External Service Skills
```bash
# When used with kibana or other external service skills
echo "Allowing external service query to complete..."
sleep 15  # Brief stabilization period
# [proceed with service interaction]
```

## Troubleshooting

### Bash Tool Timeout Symptoms
```
Error: Tool execution timed out after 120000ms
```

**Solution**: Reduce sleep duration to <100 seconds and use multiple cycles if needed.

### Silent Execution Concerns
If your workflow appears stuck, ensure you're providing feedback:
```bash
echo "Starting wait period..."
sleep 90
echo "Wait completed, continuing..."
```

### Workflow Time Limits
Remember that GitHub Actions has overall workflow time limits:
- Consider total accumulated sleep time across entire workflow
- Use sleep strategically for maximum effectiveness within time constraints

## Summary

- **Maximum safe sleep**: ~100 seconds
- **Hard limit**: 120 seconds (will timeout)
- **Always provide feedback** before and after sleep
- **Use multiple cycles** for longer waits
- **Combine with active checking** when possible
- **Document the purpose** of each sleep duration