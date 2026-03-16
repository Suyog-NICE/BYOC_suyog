---
name: "dev-fix-pr-comments"
description: "Read unresolved PR review comments, fix code issues inline, present diff to user for review, then reply to all comments"
when_to_use: "When you need to address reviewer feedback on a GitHub pull request - automatically fixes code issues and replies to comments"
allowed-tools: "AskUserQuestion, Bash(gh api:*), Bash(gh pr:*), Bash(jq:*), Bash(git:*), Read, Write, Edit, Glob, Grep"
---

# Dev Fix PR Comments

**Single entry point for addressing PR review feedback** with human review before committing.

---

## Workflow

```
START → Read Comments → Fetch Code Context → Classify → Present Plan to User → Fix Code → Show Diff to User → Commit → Reply to Comments → DONE
```

---

## Phase 1: Read & Classify Comments

### Step 1: Gather PR info

Ask user for PR number and repository if not provided. Fetch all review threads and their resolution status:

```bash
# Get thread resolution status (authoritative source — do not infer from reply authorship)
gh api graphql -f query='
{
  repository(owner: "<owner>", name: "<repo>") {
    pullRequest(number: <PR>) {
      reviewThreads(first: 100) {
        nodes {
          id
          isResolved
          comments(first: 20) {
            nodes { databaseId body author { login } }
          }
        }
      }
    }
  }
}'

# Get PR description and branch info
gh pr view <PR> --repo <owner>/<repo> --json title,headRefName,baseRefName,body,author
```

### Step 2: Identify unresolved comment threads

A thread is **unresolved** if `isResolved == false` in the GraphQL response. Use this field directly.

### Step 3: Fetch code context for each unresolved comment

Before classifying, read the code at each commented location so classification is grounded in actual code:

```bash
# Fetch file content at the PR head ref and extract relevant lines
gh api repos/<owner>/<repo>/contents/<path>?ref=<headRefName> \
  | jq -r '.content' | base64 -d | sed -n '<start_line>,<end_line>p'
```

Alternatively, use the `Read` tool on the local checkout if the repo is available.

### Step 4: Classify each unresolved comment

For each unresolved thread, classify as:

| Type | Criteria | Action |
|------|----------|--------|
| **NEEDS_CODE_FIX** | Requests a code change, points to a bug, suggests refactoring | Fix code (see Phase 2) |
| **NEEDS_REPLY** | Question, clarification, or opinion that doesn't require code change | Reply directly |
| **ALREADY_ADDRESSED** | Change was already made but not replied to | Just reply to confirm |
| **INVALID** | Outdated, irrelevant, or based on misunderstanding | Reply explaining why no change is needed |

If any comment is ambiguous, use `AskUserQuestion` to clarify before proceeding.

---

## Phase 2: Present Plan to User for Approval

### Step 5: Show proposed actions table

Before making any code changes or posting any GitHub replies, present a summary table to the user and ask for confirmation:

```
Here is the proposed plan for all unresolved PR comments:

| # | Author | File / Location | Comment (summary) | Type | Proposed Action |
|---|--------|-----------------|-------------------|------|-----------------|
| 1 | alice  | src/Foo.php:42  | "Extract this method" | NEEDS_CODE_FIX | Extract the repeated block into a private helper method |
| 2 | bob    | src/Bar.php:17  | "Why is this nullable?" | NEEDS_REPLY | Reply explaining the field can be null on initial creation |
| 3 | alice  | src/Baz.php:99  | "Typo in variable name" | NEEDS_CODE_FIX | Rename `$paramterName` → `$parameterName` |

Proceed with this plan? You can also ask me to adjust any specific row before I start.
```

Use `AskUserQuestion` to get user confirmation. Only proceed to Phase 3 after the user approves.

If the user requests changes to the plan (e.g. "skip #2", "for #1, just add a comment instead"), update the classification/action accordingly and confirm again before proceeding.

---

## Phase 3: Fix Code Issues (skip entirely if no NEEDS_CODE_FIX)

### Step 6: Apply all fixes inline

Apply every `NEEDS_CODE_FIX` change directly using `Edit` or Serena's `replace_content`. Work through them one by one.

Requirements:
- Read the surrounding code context before changing anything
- Follow patterns already established in the file/class
- Write minimal, targeted fixes — do not refactor unrelated code

### Step 7: Present diff to user for review

After all fixes are applied, show the user what changed and ask for confirmation before committing:

```bash
git -C <repo-path> diff
```

**If the diff is short (under ~50 lines):** show it verbatim.

**If the diff is large:** do not dump the raw diff. Instead, present a per-file summary:

```
Here are all the changes I made:

**src/Foo.php** — extracted repeated block into `buildQueryParams()` helper (lines 42–58)
**src/Bar.php** — renamed `$paramterName` → `$parameterName` (line 17)
**tests/FooTest.php** — updated test fixture to match new method name

Does this look correct? Let me know if you'd like any adjustments before I commit and reply to the comments.
```

Use `AskUserQuestion` to get confirmation. If the user requests changes, apply them and show the updated diff again.

---

## Phase 4: Commit & Push (skip entirely if no NEEDS_CODE_FIX)

### Step 8: Commit and push

```bash
git -C <repo-path> add <file1> <file2> ...   # stage only the changed files
git -C <repo-path> commit -m "Address PR review comments"
git -C <repo-path> push
gh pr checks <PR> --repo <owner>/<repo> --watch
```

---

## Phase 5: Reply to All Comments

### Step 9: Reply to every unresolved comment thread

For each thread:

```bash
# Reply to a review comment
gh api repos/<owner>/<repo>/pulls/<PR>/comments \
  --method POST \
  --field body="<reply text>" \
  --field in_reply_to=<root_comment_id>
```

Reply guidelines:
- **NEEDS_CODE_FIX**: "Fixed in `<commit-sha>` — <brief description of change>"
- **NEEDS_REPLY**: Answer the question or provide the requested clarification
- **ALREADY_ADDRESSED**: "This was addressed in commit `<sha>` — <brief description>"
- **INVALID**: Politely explain why the comment doesn't require a change

---

## Phase 6: Summary

### Step 10: Report to user

Present a final summary:
- List of comments fixed (with file paths)
- List of comments replied to without code change
- CI check status (if code was pushed)
- Link to the PR
