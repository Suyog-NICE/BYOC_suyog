# Petr Zdenek Code Review Patterns

## Context
**Reviewer**: Petr Zdenek (ptrzdnk)
**Analysis Period**: September-October 2025
**Repository**: BrandEmbassy/platform-backend
**Domain**: PHP, Code Quality, Performance, Maintainability

## Overall Review Philosophy

Petr demonstrates consistent focus on:
1. **Code Maintainability** over clever solutions
2. **Performance optimization** through simpler approaches
3. **Test quality** and elimination of duplication
4. **Code hygiene** and cleanup

## Characteristic Review Patterns

### 1. Simplicity Over Complexity
**Pattern**: Consistently suggests simpler alternatives to complex functional programming chains or overly abstracted solutions.

**Example Question Format**: "what about to substitute this [complex approach] with simple [straightforward solution]?"

### 2. Test Code Quality Focus
**Pattern**: Pays equal attention to test code quality as production code, especially targeting duplication.

**Common Suggestions**:
- Use PHPUnit data providers for similar test cases
- Mock objects efficiently (type-only when message doesn't matter)
- Eliminate test code duplication

### 3. Resource Efficiency Awareness
**Pattern**: Notices unnecessary object creation and suggests optimizations.

**Examples**:
- Mock exceptions instead of creating real instances
- Avoid temporary variables in functional chains
- Question the need for unused methods/code

### 4. Detailed Code Hygiene
**Pattern**: Catches small but important details others might miss.

**Common Catches**:
- Unused imports and inconsistent import styles
- Dead code and unused methods
- Inconsistent type usage (imported vs fully qualified)

### 5. Constructive Question Style
**Pattern**: Often frames suggestions as questions, encouraging discussion rather than mandating changes.

**Example Phrases**:
- "what about to..."
- "why not to use..."
- "not used anywhere"

## Review Timing and Context

### Small PR Focus
Petr's most valuable insights appear in small, focused PRs where he can:
- Deep-dive into specific technical patterns
- Provide detailed, actionable feedback
- Catch subtle issues that might be missed in large changes

### Code Areas of Expertise
Strong patterns emerge in:
- Array processing and data transformation
- Exception handling and error management
- Test architecture and quality
- Logging and observability patterns
- Performance optimization

## Value to Development Team

### Educational Impact
- Teaches simpler approaches to complex problems
- Demonstrates performance thinking in everyday code
- Shows attention to detail in code quality

### Long-term Maintainability
- Prevents accumulation of technical debt
- Encourages cleaner, more readable code
- Establishes consistent coding patterns

## Keywords for Memory Search
`code review patterns`, `Petr Zdenek`, `ptrzdnk`, `code maintainability`, `performance optimization`, `test quality`, `simplicity`, `functional programming`, `array processing`, `exception handling`, `logging patterns`, `import hygiene`, `code cleanup`, `PHP best practices`, `review philosophy`
