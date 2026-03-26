---
name: "dev-code-review-ci"
description: "Autonomous CI code review: adversarial two-pass review + Copilot comment assessment with thread replies, designed for GitHub Actions with no human interaction"
when_to_use: "When running an autonomous code review in CI (GitHub Actions) — triggered by GLOBAL_CLAUDE_CI_CODE_REVIEW.md after Copilot finishes reviewing a PR"
allowed-tools: "Bash(cat:*),Bash(echo:*),Bash(find:*),Bash(grep:*),Bash(git diff:*),Bash(git log:*),Bash(git show:*),Bash(git fetch:*),Bash(git status:*),Bash(gh api:*),Bash(gh pr:*),Bash(jq:*),Bash(sleep:*),Read,Glob,Grep,mcp__github__get_file_contents,Skill(jq-claude-bash-limitations),Skill(ci-sleep-command),Skill(github-pr-comments-reading)"
---

# Dev Code Review — CI (Autonomous)

> **Sync note:** The two-pass adversarial review logic (Phase 2) mirrors `dev-code-review`. If you update the review criteria, severity definitions, or challenge rules there, apply the same changes here too.

Autonomous adversarial code review for GitHub Actions. Combines two-pass adversarial review with Copilot comment assessment. Posts everything at the end — no announcements, no confirmations.

**This skill runs fully autonomously. NEVER use `AskUserQuestion`.**

---

## Inputs

These are provided via template variables in the calling prompt:
- `PR_NUMBER` — pull request number
- `REPOSITORY` — `owner/repo` format
- `MAX_TURNS` — turn budget
- `TRIGGER_TYPE` — `automatic` (Copilot-triggered) or `manual_rerun` (user commented `/claude-review`)
- `TRIGGER_REQUESTED_BY` — GitHub login of user who requested re-review (empty if automatic)

---

## Phase 0: Previous Review Detection

**Always run this phase first.** Check if DX Claude has already reviewed this PR.

```bash
# Fetch all DX Claude reviews on this PR
gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/reviews --paginate | \
  jq '[.[] | select(.user.login == "dx-claude[bot]")] | sort_by(.submitted_at) | last'
```

### If a previous review exists:

1. **Record the last review timestamp** (`submitted_at`) and its `id`

2. **Identify commits since last review**:
   ```bash
   gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/commits --paginate | \
     jq --arg since "<last_review_submitted_at>" \
       '[.[] | select(.commit.committer.date > $since)]'
   ```

3. **Get the delta diff** — changes since last review:
   ```bash
   # Get the last reviewed commit SHA (commit just before or at review time)
   gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/commits --paginate | \
     jq -r --arg since "<last_review_submitted_at>" \
       '[.[] | select(.commit.committer.date <= $since)] | last | .sha'
   ```
   Then use `git diff <last_reviewed_sha>..HEAD` or compare commit-by-commit.

4. **Fetch previous DX Claude inline comments** to avoid duplicating:
   ```bash
   gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/comments --paginate | \
     jq '[.[] | select(.user.login == "dx-claude[bot]") | {id, path, line, body}]'
   ```

5. **Dismiss previous review if it was REQUEST_CHANGES** — so it doesn't block merge if the new review has a different verdict:
   ```bash
   gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/reviews/<REVIEW_ID>/dismissals \
     --method PUT -f message="Superseded by updated review" -f event="DISMISS"
   ```

6. **Read ALL comments on the PR** — for full context, not just DX Claude's:
   ```bash
   gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/comments --paginate | \
     jq '[.[] | {id, user: .user.login, path, line, body, in_reply_to_id, created_at}]'
   ```
   Also read issue-level comments:
   ```bash
   gh api repos/<REPOSITORY>/issues/<PR_NUMBER>/comments --paginate | \
     jq '[.[] | {id, user: .user.login, body, created_at}]'
   ```
   This gives you the full conversation context — author responses, reviewer discussions, resolved/unresolved threads. Use this to understand what has already been discussed and avoid re-raising addressed topics.

7. **Set re-review context flags**:
   - `IS_RERUN=true`
   - `DELTA_COMMITS` — list of new commit SHAs
   - `DELTA_FILES` — files changed since last review
   - `PREVIOUS_FINDINGS` — path:line pairs from previous inline comments

### If no previous review exists:
- `IS_RERUN=false` — proceed normally with all subsequent phases

---

## Phase 1: Gather Context

```bash
# PR metadata
gh pr view <PR_NUMBER> --repo <REPOSITORY> --json title,body,headRefName,baseRefName,author,additions,deletions,changedFiles

# Full diff
gh pr diff <PR_NUMBER> --repo <REPOSITORY>
```

If a JIRA ticket ID is present (e.g. `DE-12345`), note it for context but do not fetch it.

**Always read ALL comments on the PR** for full conversational context — reviewer discussions, author responses, resolved threads. This informs your review even on first run:

```bash
# All inline review comments (from all users)
gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/comments --paginate | \
  jq '[.[] | {id, user: .user.login, path, line, body, in_reply_to_id, created_at}]'

# All issue-level comments (general PR discussion)
gh api repos/<REPOSITORY>/issues/<PR_NUMBER>/comments --paginate | \
  jq '[.[] | {id, user: .user.login, body, created_at}]'
```

Read repository guidelines (use `mcp__github__get_file_contents` if repo not checked out locally):
- `CLAUDE.md`
- `.github/instructions/` — read every `.md` file
- `.github/copilot-instructions.md`
- `.github/pull_request_template.md`

---

## Phase 2: Two-Pass Adversarial Review

### Review Scope (Re-review Awareness)

**If `IS_RERUN=true`**:

**CRITICAL — Do NOT repeat previous findings.** The purpose of a re-review is to catch NEW issues, not to restate what was already said. The author can still see the previous review.

- **If no new commits since last review**: Post a short comment saying "No changes since last review — previous findings still apply" and STOP. Do not re-review.
- **If there are new commits**: Review the delta diff (changes since last review). Do NOT re-review unchanged code.
- **NEVER re-post a finding verbatim that was already in `PREVIOUS_FINDINGS`** — the author can still see the previous review.
- **DO flag previous findings that still persist** — if a `PREVIOUS_FINDINGS` issue was in code that was modified by the new commits but the issue was NOT addressed, mention it briefly (e.g., "Previous finding on `src/Foo.php:42` still applies after changes — [original concern]"). This is important so the author knows their changes didn't resolve it.
- **NEVER re-assess Copilot comments that already have a DX Claude reply** (Phase 3 handles this filtering).
- Only post NEW findings for genuinely new issues, plus brief callouts for unresolved previous findings in changed code.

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
- `COMMENT` — only SHOULD_FIX / OPTIONAL findings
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

### Filter Already-Replied Comments (Re-review)

**If `IS_RERUN=true`**: Before assessing, check which Copilot comments already have a DX Claude reply:

```bash
# Get all DX Claude reply comments
gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/comments --paginate | \
  jq '[.[] | select(.user.login == "dx-claude[bot]" and .in_reply_to_id != null) | .in_reply_to_id]'
```

Skip any Copilot comment whose `id` appears in this list — it was already assessed in a previous run.

### Assess Remaining Comments

For each Copilot comment (that hasn't been replied to), read the referenced code and assess:
- **Relevant** — valid issue, bug, security concern, or meaningful improvement
- **Not relevant** — false positive, incorrect analysis, nitpick on established convention
- **Partially relevant** — has merit but overstated or imprecise

Record for each comment:
- `id` (for `in_reply_to` when posting thread reply)
- `path` and `line` (for deduplication with own findings)
- Assessment category + reasoning
- Reply body text

If no new Copilot comments to assess, skip to Phase 4.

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
```

---

## Phase 3b: React to All PR Comments

After assessing Copilot comments, also scan **all** review comments on the PR (from any user, not just Copilot) and add emoji reactions where appropriate. This is a lightweight, low-cost way to show engagement with the review conversation.

```bash
# Fetch all review comments on the PR
gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/comments --paginate | \
  jq '[.[] | select(.user.login != "dx-claude[bot]") | {id, user: .user.login, body, path, line}]'
```

For each comment, decide on a reaction based on your assessment of the comment's content:

| Reaction | When to use | API content value |
|----------|------------|-------------------|
| :+1: thumbs up | You agree with the comment or it makes a valid point | `+1` |
| :-1: thumbs down | You strongly disagree — the comment is factually wrong or harmful advice | `-1` |
| :laughing: laugh | The comment is genuinely funny or witty | `laugh` |
| :heart: heart | Exceptionally helpful or insightful comment | `heart` |

**Rules:**
- **Do NOT react to your own comments** (filter out `dx-claude[bot]`)
- **Do NOT react to comments you've already reacted to** (check existing reactions first on re-reviews)
- **Be generous with :+1:** — if a reviewer makes a valid point, acknowledge it
- **Be sparing with :-1:** — only when the comment is clearly incorrect, not just when you disagree on style
- **Skip comments that are neutral** (acknowledgments, questions) — no reaction needed
- Reactions are additive — you can react to the same comment as other users

```bash
# Add a reaction to a comment
gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/comments/<COMMENT_ID>/reactions \
  --method POST -f content='+1'
```

**On re-reviews**: Check which comments you've already reacted to:
```bash
gh api repos/<REPOSITORY>/pulls/<PR_NUMBER>/comments/<COMMENT_ID>/reactions | \
  jq '[.[] | select(.user.login == "dx-claude[bot]")]'
```
Only add reactions to comments that don't already have one from you.

---

## Phase 4: Post Everything

Post in this exact order:

### 4a. Copilot Thread Replies

For each assessed Copilot comment (only NEW ones not already replied to), post a thread reply:

```bash
cat > /tmp/copilot-reply-N.txt << 'REPLY_EOF'
**Assessment: :white_check_mark: Relevant** (or :x: Not relevant / :warning: Partially relevant)

<reasoning — 1-3 sentences explaining why>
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

_Autonomous review by DX Claude. To re-run this review, comment `/claude-review` on this PR._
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

### Review Body — Re-review Additions

**If `IS_RERUN=true`**, add these to the review body:

```
## DX Claude Code Review (Re-review)

**Verdict: COMMENT**
**Trigger:** Manually requested by @username (or: Automatic re-review after new Copilot review)

Changes since last review: N new commits touching M files
- Previously flagged issues addressed: X of Y
- New findings: Z

Findings: ...
```

Include:
- `(Re-review)` in the title
- Who/what triggered it
- Delta summary: how many commits/files changed since last review
- Whether previously flagged issues were addressed

---

## Turn Budget

With {{MAX_TURNS}} turns available:
- Phase 0: ~3 turns (previous review detection)
- Phase 1: ~5 turns (context gathering)
- Phase 2: ~22 turns (adversarial review — large PRs need many reads)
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
- **No signatures on comments** — do not add "— DX Claude Code Review" or similar signatures to inline comments or Copilot thread replies. It's obvious who posted them from the GitHub avatar. The only footer allowed is the re-run instruction in the review body.
- All `--rawfile` for comment bodies containing code blocks, `!`, `$`, or backslashes
