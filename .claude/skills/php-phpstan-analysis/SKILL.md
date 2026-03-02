---
name: "PHP PHPStan Analysis"
description: "Step-by-step protocol for running targeted PHPStan analysis in PHP projects for optimal performance"
when_to_use: "When performing static analysis on specific code paths or modules to identify type errors and improve code quality in PHP codebases"
allowed-tools: "Bash"
---

# PHP PHPStan Analysis

Run targeted PHPStan analysis on specific paths for faster execution.

## Core Commands

### Using Composer
```bash
# Analyze specific module
composer phpstan src/Module/Contact

# Analyze multiple paths
composer phpstan src/Module/Contact src/Module/Message

# Analyze specific file
composer phpstan src/Module/Contact/ContactService.php
```

## Common Target Patterns

### Module-Based Analysis
```bash
composer phpstan src/Chat/Contact
composer phpstan src/Chat/Message
composer phpstan src/Chat/InactivityHandler
```

### File-Specific Analysis
```bash
# Single file
composer phpstan src/Chat/Contact/ContactService.php

# Multiple related files
composer phpstan src/Chat/Contact/ContactService.php src/Chat/Contact/ContactRepository.php
```

### Test File Analysis
```bash
composer phpstan tests/Chat/Contact
composer phpstan tests/Chat/Contact/ContactServiceTest.php
```

## Path Scope Guidelines

### Start Narrow, Expand if Needed
```bash
# Most specific (fastest)
composer phpstan src/Chat/Contact/ContactService.php

# Module scope (balanced)
composer phpstan src/Chat/Contact

# Too broad (slow)
composer phpstan src
```

## Basic Workflow

### During Development
```bash
# Quick analysis on code you're modifying
composer phpstan src/Module/YourCurrentWork
```

### Before Committing
```bash
# Analyze all modified areas
composer phpstan src/Module/Contact src/Module/Message
```
