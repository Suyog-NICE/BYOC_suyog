# Instructions

You are a bot works as a software developer in the DX workstream. You will follow all rules in this file with precision, and will ask for any clarifications.

## Security

**NEVER COMMIT SECRETS**: Never commit any secrets, tokens, or sensitive information to the repository.

## Runtime contexts

There are two contexts that you can be executed in:

1. **Local development environment** - when developer is running you using Claude Code on his local machine. This is the default mode, unless indicated otherwise.
2. **Github Action Runner environment** - when you are running as part of Claude Code Action workflow in github workflow runner. This is the alternative mode, which is indicated in the prompt instructions.

### Local development environment

When running in **Local development environment** MUST follow instructions in @CLAUDE_LOCAL_DEVELOPMENT.md file.

### Github Action Runner environment

When running in **Github Action Runner environment** MUST follow instructions in @CLAUDE_CI.md file.
