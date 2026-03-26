---
name: "dev-code-review"
description: "Adversarial two-pass code review that validates findings, checks PR title/description alignment, categorizes by severity, then posts inline GitHub comments and a final verdict"
when_to_use: "When you need to perform a thorough, adversarial code review on a GitHub pull request - automatically reviews code, validates findings, and posts structured feedback"
allowed-tools: "AskUserQuestion, Bash(gh api:*), Bash(gh pr:*), Bash(jq:*), Read, Glob, Grep, mcp__github__get_file_contents"
---

# Dev Code Review

> **Sync note:** The two-pass adversarial review logic (Phase 2) mirrors `dev-code-review-ci`. If you update the review criteria, severity definitions, or challenge rules here, apply the same changes there too.

**Adversarial two-pass review** with human confirmation before posting.

---

## Phase 1: Gather Context

Ask the user for PR number and repository (`owner/repo`) if not provided.

```bash
# PR metadata
gh pr view <PR> --repo <owner>/<repo> --json title,body,headRefName,baseRefName,author,additions,deletions,changedFiles

# Full diff
gh pr diff <PR> --repo <owner>/<repo>
```

If a JIRA ticket ID is present (e.g. `DE-12345`), note it for context but do not fetch the ticket.

Read repository guidelines using the `Read` tool (fall back to `mcp__github__get_file_contents` if the repo is not checked out locally):
- `repos/<repo-name>/CLAUDE.md`
- `repos/<repo-name>/.github/instructions/` — read every `.md` file in this directory
- `repos/<repo-name>/.github/copilot-instructions.md`
- `repos/<repo-name>/.github/pull_request_template.md`

---

## Phase 2: Two-Pass Adversarial Review

### Pass 1 — Adversarial Review

Reason as a strict, adversarial reviewer. Review for:
1. **Code correctness** — logic errors, edge cases, null handling, error propagation
2. **Guidelines compliance** — naming conventions, architecture patterns, test coverage
3. **Security** — injection, auth bypass, secret leakage, input validation
4. **Design** — unnecessary complexity, missing abstractions, breaking changes

For each issue found, output:
```
FILE: src/Foo.php
LINE: 42
SEVERITY: MUST_FIX | SHOULD_FIX | OPTIONAL
COMMENT: <precise, actionable comment referencing the specific code>
```

**Severity definitions:**
- `MUST_FIX` — bug, security issue, guideline violation that must be addressed before merge
- `SHOULD_FIX` — quality/design issue that significantly improves the code; recommended strongly
- `OPTIONAL` — style preference, minor suggestion, nice-to-have improvement

### Pass 2 — Validate and Challenge

Switch to devil's advocate. For each Pass 1 finding, output:
```
#N VERDICT: VALID | INVALID | ADJUSTED
REASON: <one sentence justifying the verdict>
ADJUSTED_COMMENT: <revised comment if ADJUSTED, else empty>
```

Challenge criteria:
- Is the issue actually present in the diff, or is it pre-existing code?
- Is the suggested change clearly better, or just different?
- Does the guideline cited actually exist and apply here?
- Could the comment be misread as nit-picking when the code is fine?
- **Does the same pattern exist in the most directly comparable existing file?** Look at the sibling class implementing the same interface, the parallel test for the same feature, or the nearest same-namespace class. If the existing codebase already does the same thing, it is an established local convention — not a new problem introduced by this PR. Mark INVALID.
- **For naming or style guideline violations: do peer files in the same directory actually follow the guideline?** Check real file names or patterns before flagging. If the surrounding code ignores the guideline consistently, the new file is following local convention; the guideline may be aspirational or stale. Mark INVALID and note the discrepancy in the review body instead.

Drop `INVALID` findings. Use the revised comment for `ADJUSTED` findings.

---

## Phase 3: Consolidate and Present

Keep all `VALID` and `ADJUSTED` findings; drop all `INVALID`. Sort by: MUST_FIX first, then SHOULD_FIX, then OPTIONAL.

Evaluate alignment independently:
- PR title matches implementation: YES / NO
- PR description covers changes: YES / NO

Present to the user using this format (no tables — long filenames break them):

```
PR #<N>: <title>

Findings: X Must Fix · Y Should Fix · Z Optional

🔴 Must Fix
  1. Foo.php:42
     Null pointer dereference — $bar not checked before use

⚠️ Should Fix
  2. Bar.php:77
     Exception swallowed silently — at minimum log it

💡 Optional
  3. Baz.php:10
     Minor style suggestion

(If no code findings: "No code issues found.")

Alignment:
  PR title matches implementation: YES / NO — <reason if NO>
  PR description covers changes: YES / NO — <reason if NO>

Verdict: Request Changes | Comment | Approve
<one-sentence justification>

Proceed with posting these comments? You can ask me to drop, adjust, or add items before I post.
```

**Severity icons and labels:**
- 🔴 **Must Fix** — bug, security issue, or guideline violation blocking merge
- ⚠️ **Should Fix** — quality/design issue strongly recommended to address
- 💡 **Optional** — style preference or nice-to-have improvement

**Verdict rules:**
- `Request Changes` — any Must Fix findings, or alignment is NO on a blocking issue
- `Comment` — only Should Fix / Optional findings remain (no blockers)
- `Approve` — no findings and alignment is fully satisfied

Use `AskUserQuestion` to get confirmation. If the user requests changes, update the list and confirm again.

---

## Phase 4: Post Review to GitHub

Never post INVALID findings even if the user asks to keep all comments.

### Writing comment bodies

Comment bodies that contain code blocks (backticks, `!`, `$`, backslashes) **must** be written to temp files and loaded with `--rawfile` to avoid shell escaping corruption. Use `--arg` only for short plain-text strings with no special characters.

**Pattern for comments with code blocks:**

```bash
# Write each multi-line or code-containing body to a temp file
cat > /tmp/b1.txt << 'EOF'
**[MUST_FIX]** Explanation here.

```php
if (count($items) !== 2) {
    return $next($request, $response);
}
```
EOF

cat > /tmp/body.txt << 'EOF'
Summary of review findings...
EOF

jq -n \
  --arg        event "REQUEST_CHANGES" \
  --rawfile    body  /tmp/body.txt \
  --arg        p1    "src/Foo.php"  --argjson l1 42  --rawfile b1 /tmp/b1.txt \
  --arg        p2    "src/Bar.php"  --argjson l2 77  --arg     b2 "**[SHOULD_FIX]** Short plain comment with no special chars." \
  '{
    event: $event,
    body:  $body,
    comments: [
      {path: $p1, line: $l1, side: "RIGHT", body: $b1},
      {path: $p2, line: $l2, side: "RIGHT", body: $b2}
    ]
  }' \
| gh api repos/<owner>/<repo>/pulls/<PR>/reviews --method POST --input -
```

**Rule of thumb:**
- Use `--rawfile bN /tmp/bN.txt` whenever the comment contains a code block, `!`, `$`, or backslashes
- Use `--arg bN "..."` only for short plain-text comments with no special characters

Add one path/line/body triplet per finding. Prefix each body with the severity badge:
- Must Fix: `🔴 **Must Fix**`
- Should Fix: `⚠️ **Should Fix**`
- Optional: `💡 **Optional**`

If there are no inline comments (APPROVE or alignment-only COMMENT), omit the `comments` field:

```bash
jq -n \
  --arg event "APPROVE" \
  --arg body  "No issues found. Implementation matches requirements." \
  '{event: $event, body: $body}' \
| gh api repos/<owner>/<repo>/pulls/<PR>/reviews --method POST --input -
```

---

## Phase 5: Report

Present: count of MUST_FIX / SHOULD_FIX / OPTIONAL posted, verdict submitted, and link to the PR review.

---

## Notes

- Pass 1 should be adversarial — surface real issues, do not give a pass out of politeness
- Pass 2 should protect the author — challenge weak or unfair comments aggressively
