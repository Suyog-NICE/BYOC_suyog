---
name: "dev-code-review-ci"
description: "Autonomous CI code review: adversarial two-pass review + Copilot comment assessment with thread replies, designed for GitHub Actions with no human interaction"
when_to_use: "When running an autonomous code review in CI (GitHub Actions) — triggered by GLOBAL_CLAUDE_CI_CODE_REVIEW.md after Copilot finishes reviewing a PR"
allowed-tools: "Bash(cat:*),Bash(echo:*),Bash(find:*),Bash(grep:*),Bash(git diff:*),Bash(git log:*),Bash(git show:*),Bash(git fetch:*),Bash(git status:*),Bash(gh api:*),Bash(gh pr:*),Bash(jq:*),Bash(sleep:*),Read,Glob,Grep,mcp__github__get_file_contents,Skill(jq-claude-bash-limitations),Skill(ci-sleep-command),Skill(github-pr-comments-reading)"
---

# Dev Code Review — CI (Autonomous)

Autonomous adversarial code review for GitHub Actions. Combines two-pass adversarial review with Copilot comment assessment. Posts everything at the end — no announcements, no confirmations.

**This skill runs fully autonomously. NEVER use `AskUserQuestion`.**

---

## Inputs

These are provided via template variables in the calling prompt:
- `PR_NUMBER` — pull request number
- `REPOSITORY` — `owner/repo` format
- `MAX_TURNS` — turn budget

---

## Phase 1: Gather Context

```bash
# PR metadata
gh pr view <PR_NUMBER> --repo <REPOSITORY> --json title,body,headRefName,baseRefName,author,additions,deletions,changedFiles

# Full diff
gh pr diff <PR_NUMBER> --repo <REPOSITORY>
```

If a JIRA ticket ID is present (e.g. `DE-12345`), note it for context but do not fetch it.

Read repository guidelines (use `mcp__github__get_file_contents` if repo not checked out locally):
- `CLAUDE.md`
- `.github/instructions/` — read every `.md` file
- `.github/copilot-instructions.md`
- `.github/pull_request_template.md`

---

## Phase 2: Two-Pass Adversarial Review

### Pass 1 — Adversarial Review

Review as a strict, adversarial reviewer:
1. **Code correctness** — logic errors, edge cases, null handling, error propagation
2. **Guidelines compliance** — naming conventions, architecture patterns, test coverage
3. **Security** — injection, auth bypass, secret leakage, input validation
4. **Design** — unnecessary complexity, missing abstractions, breaking changes

For each issue:
```
FILE: src/Foo.php
LINE: 42
SEVERITY: MUST_FIX | SHOULD_FIX | OPTIONAL
COMMENT: <precise, actionable comment>
```

**Severity definitions:**
- `MUST_FIX` — bug, security issue, guideline violation blocking merge
- `SHOULD_FIX` — quality/design issue strongly recommended to address
- `OPTIONAL` — style preference, nice-to-have improvement

### Pass 2 — Validate and Challenge

Switch to devil's advocate. For each Pass 1 finding:
```
#N VERDICT: VALID | INVALID | ADJUSTED
REASON: <one sentence>
ADJUSTED_COMMENT: <revised comment if ADJUSTED>
```

Challenge criteria:
- Is the issue in the diff, or pre-existing code?
- Is the suggested change clearly better, or just different?
- Does the cited guideline actually exist and apply?
- Could this be misread as nitpicking?
- **Does the same pattern exist in comparable existing files?** If the codebase already does this, it's local convention — mark INVALID.
- **For naming/style violations: do peer files follow the guideline?** If surrounding code ignores it consistently, mark INVALID.

Drop `INVALID` findings. Use revised comment for `ADJUSTED`.

### Consolidate

Keep `VALID` and `ADJUSTED` findings. Sort: MUST_FIX → SHOULD_FIX → OPTIONAL.

Evaluate alignment:
- PR title matches implementation: YES / NO
- PR description covers changes: YES / NO

Determine verdict:
- `REQUEST_CHANGES` — any MUST_FIX findings
- `COMMENT` — only SHOULD_FIX / OPTIONAL
- `APPROVE` — no findings and alignment satisfied

---

## Phase 3: Fetch & Assess Copilot Comments

```bash
# Get Copilot's inline review comments
gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/comments --paginate | \
  jq '[.[] | select(.user.login == "Copilot")]'
```

If empty, also check review-level comments:
```bash
gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/reviews --paginate | \
  jq '[.[] | select(.user.login == "Copilot")]'
```

For each Copilot comment, read the referenced code and assess:
- **Relevant** — valid issue, bug, security concern, or meaningful improvement
- **Not relevant** — false positive, incorrect analysis, nitpick on established convention
- **Partially relevant** — has merit but overstated or imprecise

Record for each comment:
- `id` (for `in_reply_to` when posting thread reply)
- `path` and `line` (for deduplication with own findings)
- Assessment category + reasoning
- Reply body text

If no Copilot comments found, skip to Phase 4.

### Deduplicate with Own Findings

**CRITICAL**: After assessing Copilot comments, check if any of your own Phase 2 findings target the same `path:line` as a Copilot comment. If so:
1. **Merge** your finding into the Copilot thread reply — include your severity badge, your comment, AND the Copilot assessment in one reply
2. **Remove** that finding from the standalone inline comments list (Phase 4b)

This prevents posting two separate comments on the same line — one as a Copilot thread reply and another as a standalone inline comment.

Example merged reply:
```
**Assessment: :white_check_mark: Relevant**

Copilot correctly identified the type coercion issue here.

---

:yellow_circle: **Should Fix** — `(string)` cast silently coerces non-string inputs

The cast was added to satisfy PHPStan, but a better fix would be to validate `is_string($searchInput)` first.

_— DX Claude Code Review_
```

---

## Phase 4: Post Everything

Post in this exact order:

### 4a. Copilot Thread Replies

For each assessed Copilot comment, post a thread reply:

```bash
cat > /tmp/copilot-reply-N.txt << 'REPLY_EOF'
**Assessment: :white_check_mark: Relevant** (or :x: Not relevant / :warning: Partially relevant)

<reasoning — 1-3 sentences explaining why>

_— DX Claude Code Review_
REPLY_EOF

jq -n \
  --rawfile body /tmp/copilot-reply-N.txt \
  --argjson in_reply_to <COPILOT_COMMENT_ID> \
  '{body: $body, in_reply_to: $in_reply_to}' \
| gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/comments --method POST --input -
```

### 4b. Own Review (Inline Comments + Verdict)

Post **one single review** via the PR reviews API. The review body serves as the summary — do NOT post a separate summary comment.

**IMPORTANT**: Only include inline comments for findings that were NOT already merged into Copilot thread replies (Phase 3 deduplication).

Comment bodies with code blocks MUST use `--rawfile` to avoid shell escaping issues.

```bash
# Write bodies to temp files for safe escaping
cat > /tmp/b1.txt << 'EOF'
:red_circle: **Must Fix** — Explanation with code context
EOF

cat > /tmp/review-body.txt << 'EOF'
## DX Claude Code Review

**Verdict: REQUEST_CHANGES**

Findings: X Must Fix · Y Should Fix · Z Optional
Copilot Assessment: A of B comments relevant, C not relevant, D partially relevant

Alignment:
- PR title matches implementation: YES
- PR description covers changes: YES

<one-sentence overall assessment>

_Autonomous adversarial review by DX Claude._
EOF

jq -n \
  --arg        event "REQUEST_CHANGES" \
  --rawfile    body  /tmp/review-body.txt \
  --arg        p1    "src/Foo.php"  --argjson l1 42  --rawfile b1 /tmp/b1.txt \
  '{
    event: $event,
    body:  $body,
    comments: [
      {path: $p1, line: $l1, side: "RIGHT", body: $b1}
    ]
  }' \
| gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/reviews --method POST --input -
```

If no inline comments (APPROVE), omit the `comments` field:

```bash
jq -n \
  --arg event "APPROVE" \
  --rawfile body /tmp/review-body.txt \
  '{event: $event, body: $body}' \
| gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/reviews --method POST --input -
```

**Do NOT post a separate summary comment.** The review body IS the summary. Everything — verdict, finding counts, Copilot assessment stats, alignment check — goes in the review body.

---

## Turn Budget

With {{MAX_TURNS}} turns available:
- Phase 1: ~5 turns (context gathering)
- Phase 2: ~25 turns (adversarial review — large PRs need many reads)
- Phase 3: ~5 turns (Copilot assessment)
- Phase 4: ~10 turns (posting)
- Buffer: ~5 turns

**If running low on turns** (past 80% of budget): post what you have immediately. Partial review > no review.

---

## Error Handling

If any phase fails:
1. Post a PR comment explaining what failed and what was completed
2. Never silently fail — users cannot see Action logs

```bash
gh pr comment <PR_NUMBER> --repo <REPOSITORY> --body "### :warning: DX Claude Code Review — Partial

Review encountered an error during <phase>. Completed steps:
- [x] Context gathering
- [x] Adversarial review
- [ ] Copilot assessment (failed: <reason>)

_Please check the GitHub Actions logs for details._"
```

---

## Notes

- Pass 1 should be adversarial — surface real issues, no politeness passes
- Pass 2 should protect the author — challenge weak or unfair comments aggressively
- Never post INVALID findings
- All `--rawfile` for comment bodies containing code blocks, `!`, `$`, or backslashes
