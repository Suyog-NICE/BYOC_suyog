# Questioning and Reasoning Style

## Context
**Reviewer**: Vojtech Havranek (vojtahavranek)
**Source**: Multiple PRs (#19829, #19857, #19858)
**Date**: September 2025
**Domain**: Code Review Philosophy, Technical Decision Making, Question Framing

## Problem Pattern
Technical decisions made without sufficient consideration of context, alternatives, or underlying reasoning, leading to potentially suboptimal or over-engineered solutions.

## Vojtech's Questioning Philosophy

### Contextual Decision Making
Vojtech consistently questions the **context** behind technical decisions rather than accepting them at face value.

**Examples**:
- **"Is it parent for any other exception? Wouldn't go for protected is not"** (PR #19829)
- **"So it does belong only to create endpoint?"** (PR #19858)
- **"Why is this needed? 😁"** (PR #19857)

### Key Characteristics

#### 1. **Context-First Reasoning**
```php
// Instead of just accepting protected constructor
class IncontactApiException extends Exception
{
    protected function __construct(...) { } // ← Questions WHY protected
}

// Vojtech asks: "Is it parent for any other exception?"
// Reasoning: Protected only makes sense if inheritance is planned
```

#### 2. **Scope Validation**
```php
// Middleware in specific namespace
namespace BE\Dfo\Api\V3\Channels\Messages\Create;

// Vojtech asks: "So it does belong only to create endpoint?"
// Reasoning: Namespace should match actual usage scope
```

#### 3. **Friendly Curiosity**
Uses **emoji and casual tone** (😁) to make questions feel collaborative rather than critical.

## Review Pattern Analysis

### Question Framing
- **"Why is this needed?"** - Challenges necessity
- **"Wouldn't go for [X] if not [condition]"** - Conditional recommendations
- **"So it does belong only to [scope]?"** - Scope verification
- **"Is it parent for any other [concept]?"** - Context gathering

### Response Style
- **Non-prescriptive**: Asks questions rather than demanding changes
- **Condition-based**: Provides logic for when decisions make sense
- **Context-dependent**: Decisions should match actual usage patterns

## When Vojtech-Style Questions Are Valuable

### Challenge Technical Decisions When:
- Implementation seems over-engineered for current needs
- Design patterns are applied without clear justification
- Scope or naming doesn't match actual usage
- Changes seem unnecessary without context

### Ask Context Questions Like:
- **"Is this actually used/needed?"** (for unused methods/features)
- **"Does this belong in this scope?"** (for architectural decisions)
- **"What's the reasoning behind [pattern]?"** (for design choices)
- **"Wouldn't [simpler approach] work if [condition]?"** (for alternatives)

## Expert Reasoning Patterns

### Conditional Logic
> "Wouldn't go for protected if not [inherited]"

**Pattern**: Recommendations based on **actual conditions** rather than theoretical best practices.

### Scope Awareness
> "So it does belong only to create endpoint?"

**Pattern**: **Verify that structure matches actual usage** rather than assuming broad applicability.

### Necessity Questioning
> "Why is this needed? 😁"

**Pattern**: **Friendly challenge of necessity** to ensure changes add real value.

## Developer Response Pattern
When developers explain context, Vojtech accepts the reasoning:
> Developer: "Sadly it is :)" (confirming inheritance is needed)
> Result: Vojtech's concern is resolved by context clarification

## Application Guidelines

### Use Vojtech's Approach When:
- Reviewing architectural decisions
- Evaluating design pattern applications
- Questioning scope and naming decisions
- Assessing necessity of changes

### Frame Questions As:
- **Context gathering** rather than criticism
- **Conditional recommendations** based on actual needs
- **Scope verification** to ensure alignment
- **Friendly curiosity** about reasoning

## Keywords
`questioning style`, `contextual reasoning`, `scope validation`, `conditional recommendations`, `friendly curiosity`, `technical decision making`, `code review philosophy`, `inheritance patterns`, `necessity questioning`, `context-first reasoning`
