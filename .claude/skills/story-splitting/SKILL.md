---
name: "Story Splitting"
description: "Split large JIRA tickets into small, vertical-slice stories using the Humanizing Work flowchart methodology"
when_to_use: "When analyzing JIRA tickets for refinement, when a story is too large (>3 SP), when asked to split or break down stories, or when validating existing splits"
allowed-tools:
  - AskUserQuestion
  - mcp__atlassian__jira_get_issue
  - mcp__atlassian__jira_add_comment
---

# Story Splitting

Split large stories into small vertical slices using the Humanizing Work flowchart.

> **Reference**: `skills/story-splitting/FLOWCHART.md` — full flowchart with all 9 patterns and evaluation rules.

## Workflow

Follow the 3-step flowchart for every story. Do not skip steps.

### Step 1: PREPARE — Is it ready to split?

**Check A — Is it a story?**
A story describes a change in system behavior from a user's perspective. It must be a vertical slice through the architecture (touches multiple layers to deliver value).

If it's a task, component, or infrastructure change with no user-visible value: combine it with other work until you have a vertical slice. A "refactoring" or "extract method" item is NOT a story — it must be bundled with the first story that uses it.

**Check B — Is it small enough?**
Can you fit 6-10 stories like this in a sprint? If yes, stop — no split needed. If no, proceed to Step 2.

Rule of thumb: anything above 3 SP likely needs splitting.

### Step 2: APPLY — Try the splitting patterns

Try multiple patterns before picking one. The patterns, in order:

**1. Workflow Steps** — Multiple steps to complete the feature. Build the simple end-to-end case first, then add middle steps and special cases. Do NOT split one step at a time beginning-to-end.

**2. Operations (CRUD)** — The word "manage" hides multiple operations. Split into create, read, update, delete.

**3. Business Rule Variations** — Same action, different rules. Each rule is its own story.

**4. Variations in Data** — Multiple formats, types, or locales. Start with the simplest, add variations just-in-time.

**5. Data Entry Methods** — Complex UI for simple functionality. Build simplest UI first, then the fancy version.

**6. Simple/Complex** — Ask "what's the simplest version?" Keep that as story 1. Move every variation and edge case into separate stories.

**7. Defer Performance** — "Make it work" then "make it fast". The slow version has value and teaches you. Works for any non-functional requirement.

**8. Major Effort** — One variation requires building infrastructure, subsequent ones are trivial. Split into "first one (builds infra + first use case)" and "the rest (trivial repeat)". Do not estimate each variation separately.

**9. Break Out a Spike** — LAST RESORT. Time-boxed investigation when implementation is unknown. Acceptance criteria = questions to answer. Try all other patterns first.

**Meta-Pattern**: Find the core complexity. Identify the variations. Reduce all variations to ONE — a single complete slice through the complex part.

### Step 3: EVALUATE — Pick the best split

**Rule 1**: Choose the split that lets you **deprioritize or throw away** a story. 80/20: most value comes from a small share of functionality. The split that reveals low-value work lets you skip it.

**Rule 2**: Choose the split that produces **more equally-sized** small stories. 4x 2-pointers is better than 1x 5-pointer + 1x 3-pointer. Equal sizes give the PO more freedom to prioritize.

**Recurse**: If resulting stories are still too big, go back to Step 2 and split further.

## Validation Checklist

After splitting, verify each resulting story:

- [ ] **Vertical slice** — delivers user-visible value on its own
- [ ] **INVEST** — Independent, Negotiable, Valuable, Estimable, Small, Testable
- [ ] **Tests included** — tests are part of each story, not separate stories
- [ ] **No pure refactoring stories** — refactoring is bundled with the first story that uses it
- [ ] **Major Effort acknowledged** — if one story builds infra, label subsequent stories as "trivial repeat"
- [ ] **Deprioritizable stories identified** — mark which stories could be deferred or dropped

## Output Format

When presenting a split, use this structure:

```
## [TICKET-ID]: [Title]
**Total estimate:** X SP | **Split into:** N stories

### Current State
- Problem 1
- Problem 2

### Final State
- Outcome 1
- Outcome 2

### Stories

| Story | SP | Pattern | Deprioritizable? |
|-------|----|---------|-----------------|
| A. [First story - major effort] | X | Major Effort | No |
| B. [Edge case addition] | X | Simple/Complex | Yes |
| C. [Trivial repeat for other path] | X | Major Effort (repeat) | Yes |

### Story A: [Title] (X SP)
[Description including what is built, what is tested, what value is delivered]

Files: [list of files modified/created]
Value: [what can be deployed after this story alone]
```

## Common Anti-Patterns

**Splitting tests into separate stories** — Tests are part of the implementation, not standalone deliverables. Every story includes its own tests.

**Pure refactoring stories** — "Extract shared method" is not a story. Bundle it with the first story that uses the extracted method.

**Conflating story boundary with PR boundary** — "The story-splitting methodology doesn't say anything about PR splitting" is not a reason to keep a large story in one PR. Story scope and PR scope are independent decisions.

**Dead code PR** — Merging infrastructure to master before any code uses it. A PR with no production consumer for its new code should not be merged to trunk. Infrastructure must travel with its first use case.

**Horizontal slices** — "Build the database layer" then "build the API" then "build the UI" violates vertical slicing. Each story should touch all necessary layers.

**Splitting by developer** — "Backend work" and "frontend work" as separate stories creates dependencies and delays value delivery.

**Over-splitting** — A 2 SP story does not need splitting. Don't create 3 stories of 1 SP each — the overhead of managing them outweighs the benefit.

## Stories vs PRs

**Story splitting and PR splitting are orthogonal.** A story is a unit of user-visible value. A PR is a unit of code review. These are separate concerns.

**A story can and often should span multiple PRs.** When a story is large enough that a single PR would be hard to review, split it into multiple PRs. This is a review manageability decision, not a value-delivery decision.

**Every PR merged to master must be a safe forward increment.** This means every line of code introduced in a PR must be used within that same PR. A PR that adds infrastructure (new types, factories, abstractions) with no production consumer is dead code — it should not be merged. The reviewer must be able to see why every piece exists.

**Infrastructure travels with its first consumer, not ahead of it.** The correct PR split within a Major Effort story is:
- PR 1: Infrastructure + first use case + tests (all wired together, no dead code)
- PR 2: Second use case + tests (reuses already-live infrastructure, adds only used code)

This is different from "infrastructure-only PR then usage PR" — that pattern produces dead code in master after PR 1 merges.

**When proposing a story split, also propose a PR split for each resulting story** if it warrants one. Do not wait to be asked — proactively suggest it.

**Each PR must make a single verifiable claim. The unchanged side is the proof.**

- *Refactoring logic*: do not touch tests. The passing tests prove nothing broke.
- *Refactoring tests* (restructuring, renaming, extracting helpers): do not change logic. The unchanged logic proves the tests still cover the same behavior.
- *Adding new behavior*: new tests travel with new logic in the same PR. Both move together.

Mixing a logic change with a test change in a refactoring PR destroys provability — a reviewer cannot tell whether a test change is covering new ground or compensating for a regression. Keep the axes of change separate.

## Separate Concern Pattern

When a feature touches multiple independent surfaces or subsystems, each surface is a separate story even when the underlying mechanism is shared.

**Example**: Adding millisecond-precision sorting to:
- Case search (primary sort) — Story A
- Thread pagination (`ContactInThreadFinder`) — Story B

Both use the same feature toggle and the same token types, but they are different surfaces with independent business value and independent deprioritizability. Story B can be dropped without affecting Story A.

**Signal**: Ask "if we only shipped Story A, would users of surface B be broken or just unimproved?" If unimproved (not broken), it is a separate story.
