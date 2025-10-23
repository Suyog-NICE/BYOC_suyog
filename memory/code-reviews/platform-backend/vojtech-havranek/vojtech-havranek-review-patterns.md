# Vojtech Havranek Code Review Patterns

## Context
**Reviewer**: Vojtech Havranek (vojtahavranek)
**Analysis Period**: September 2025
**Repository**: BrandEmbassy/platform-backend
**Domain**: PHP, Architecture, Design Patterns, Documentation

## Overall Review Philosophy

Vojtech demonstrates consistent focus on:
1. **Contextual Decision Making** over rigid rule following
2. **Scope Accuracy** in naming and architecture
3. **Documentation Consistency** across project artifacts
4. **Questioning Necessity** of complex solutions

## Characteristic Review Patterns

### 1. Context-First Reasoning
**Pattern**: Always asks for the **context** behind technical decisions before accepting or rejecting them.

**Example Question Format**: "Is it parent for any other exception? Wouldn't go for [solution] if not [condition]"

### 2. Scope and Naming Precision
**Pattern**: Challenges names and architectural decisions that don't accurately reflect actual usage scope.

**Common Observations**:
- Middleware names that could be misinterpreted
- Namespace organization that doesn't match functionality scope
- Generic naming that obscures specific purpose

### 3. Documentation and Traceability Focus
**Pattern**: Ensures consistency between JIRA tickets, PR titles, feature toggles, and implementation details.

**Key Requirements**:
- Use specific story tickets, not parent epics
- Match JIRA references across PR and implementation
- Include specific API endpoints in descriptions

### 4. Friendly Questioning Style
**Pattern**: Frames challenges as curious questions rather than demands, often using emojis and casual tone.

**Example Phrases**:
- "Why is this needed? 😁"
- "So it does belong only to [scope]?"
- "Maybe I would pick better naming..."

### 5. Conditional Recommendations
**Pattern**: Provides recommendations based on **actual conditions** rather than absolute rules.

**Logic Pattern**: "Wouldn't use [approach] if [condition not met]"

## Review Areas of Expertise

Strong patterns emerge in:
- Object-oriented design decisions (constructor visibility, inheritance)
- Middleware architecture and naming
- Feature toggle implementation and documentation
- JIRA ticket hierarchy and consistency
- Scope validation for architectural decisions

## Value to Development Team

### Architectural Guidance
- Prevents over-engineering by questioning necessity
- Ensures design patterns match actual usage
- Validates scope boundaries in architectural decisions

### Documentation Quality
- Maintains consistency across project artifacts
- Improves traceability between tickets and implementation
- Enhances feature descriptions with specific context

### Decision Quality
- Encourages context-based rather than rule-based decisions
- Challenges assumptions through friendly questioning
- Validates that complexity is justified by actual needs

## Comparison with Other Reviewers

### vs Petr Zdenek
- **Vojtech**: Focuses on **architectural context and scope**
- **Petr**: Focuses on **code efficiency and simplicity**
- **Vojtech**: Questions **why** decisions are made
- **Petr**: Suggests **how** to improve implementations

### Complementary Strengths
- Vojtech ensures **design decisions are contextually appropriate**
- Petr ensures **implementations are technically optimal**
- Together they cover **both architectural and implementation quality**

## Keywords for Memory Search
`code review patterns`, `Vojtech Havranek`, `vojtahavranek`, `contextual reasoning`, `scope validation`, `naming precision`, `JIRA consistency`, `architectural decisions`, `questioning style`, `constructor visibility`, `middleware design`, `feature toggles`, `documentation consistency`, `friendly questioning`
