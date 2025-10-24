---
name: "jq: Claude Bash Runner Limitations"
description: "Understanding and working around Claude Bash runner's auto-escaping issues with jq expressions"
when_to_use: "When using jq expressions in Claude Bash that contain special characters like !, or when jq syntax errors occur unexpectedly"
allowed-tools: "Bash(jq:*), Write"
---

# jq Usage in Claude Bash Runner

## The Problem: Auto-Escaping Issue

**Claude's Bash runner automatically escapes `!` to `\!` before the shell processes commands.** This breaks standard jq syntax:

```bash
# ❌ What you write:
jq '.[] | select(.user.login != "dx-claude[bot]")'

# ❌ What Claude Bash runner actually executes:
jq '.[] | select(.user.login \!= "dx-claude[bot]")'
#                            ^^ Invalid jq syntax
```

**Error Result:**
```
jq: error: syntax error, unexpected INVALID_CHARACTER, expecting ';' or ')'
.[] | select(.user.login \!= "dx-claude[bot]")
                         ^  unexpected token "\\"
```

## Workarounds

### Logic Inversion (Recommended)
✅ **Most reliable approach - avoids `!` entirely:**
```bash
# Instead of: select(.field != "value")
# Use: select(.field == "value" | not)
jq '.[] | select(.user.login == "dx-claude[bot]" | not)'
```

## Real Examples

### GitHub Issue Comments (Working)
```bash
# ✅ Logic inversion approach
gh api repos/owner/repo/issues/123/comments | jq '.[] | select(.user.login == "dx-claude[bot]" | not) | {author: .user.login, body: .body}'
```

### Array Filtering (Working)
```bash
# ✅ Logic inversion
echo '[1,2,3,4,5]' | jq '.[] | select(. == 3 | not)'
```

## Official jq Documentation

**Standard jq syntax reference:** https://jqlang.org/manual/

The `!=` operator is documented as the standard "not equal" operator in jq. The workarounds above are specific to Claude Bash runner limitations, not jq limitations.

## Why This Matters for Skills

When creating skills that use jq expressions:

1. **Always use logic inversion** (`== value | not`) instead of `!= value`
2. **Explain the limitation** so users understand why standard jq syntax appears "wrong"
3. **Test all examples** in Claude Bash runner, not just local terminal
4. **Provide alternatives** for users who want to understand standard jq syntax

## Testing Your jq Expressions

```bash
# ❌ This will fail in Claude Bash runner:
echo '{"name":"test"}' | jq 'select(.name != "test")'

# ✅ This will work:
echo '{"name":"test"}' | jq 'select(.name == "test" | not)'
```

Remember: **The issue is Claude Bash runner auto-escaping, not jq itself!**