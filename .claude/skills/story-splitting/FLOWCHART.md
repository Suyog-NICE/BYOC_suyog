# HOW TO SPLIT A USER STORY
## Story Splitting Decision Framework (Humanizing Work)

Follow these three steps in order. Do not skip steps.

---

## Step 1: PREPARE — Is it ready to split?

### Decision A: Is it actually a story?

A valid story must satisfy ALL of the following:
- Describes a **change in system behavior** (not infrastructure, not refactoring)
- Written from the **perspective of a user** (not a developer or component)
- Is a **vertical slice** through the architecture (touches multiple layers to deliver visible value)

| If the item is... | Action |
|---|---|
| A task, component, or infrastructure item with no user-visible outcome | Combine with other work until you have a vertical slice |
| A pure refactoring ("extract method", "rename class") | Bundle it with the first story that uses the change |
| A story (all criteria above met) | Proceed to Decision B |

### Decision B: Is it small enough?

A story is small enough if you could fit **6–10 stories like it in a single sprint**.

Rule of thumb: anything **above 3 SP** likely needs splitting.

| Result | Action |
|---|---|
| Small enough | STOP. No split needed. |
| Too large | Proceed to Step 2. |

---

## Step 2: APPLY — Try the splitting patterns

Try **multiple patterns** before picking one. The best split is not always the first one you find.

### Pattern Selection Guide

| # | Pattern | Use when the story contains... | Key signal |
|---|---------|-------------------------------|------------|
| 1 | **Workflow Steps** | Multiple steps a user must complete in sequence | "first... then... finally..." |
| 2 | **Operations (CRUD)** | Multiple operations on the same entity | Word "manage", "maintain", "handle" |
| 3 | **Business Rule Variations** | Multiple distinct rules governing the same action | "flexible", "based on type", "depending on" |
| 4 | **Variations in Data** | Multiple data formats, types, or locales | Multiple input formats, localization |
| 5 | **Data Entry Methods** | Complex UI for what is functionally simple | Sophisticated form / rich editor |
| 6 | **Simple/Complex** | Edge cases and special cases inflating scope | "what about X? And Y?" |
| 7 | **Defer Performance** | A non-functional requirement bundled into delivery | "fast", "scalable", "secure", "available" |
| 8 | **Major Effort** | One variation requires building infra; others are trivial once it exists | Infrastructure + multiple consumers |
| 9 | **Break Out a Spike** | Implementation approach is genuinely unknown | "we don't know how to..." |

> **Order matters**: Patterns 1–8 should be tried before Pattern 9. A spike is the last resort.

### Pattern Details

#### 1. Workflow Steps
Split by steps in a business workflow. The biggest value often comes from the beginning and end — build the simple end-to-end case first, then add middle steps, special cases, and alternative paths.

**Do NOT** split one step at a time from beginning to end — that is usually wrong.

#### 2. Operations (CRUD)
"Manage" in a story title is a giveaway that multiple operations are hiding inside. Split into distinct operations: create, read, update, delete, or domain-specific equivalents.

#### 3. Business Rule Variations
When the same action behaves differently under different rules, each rule is its own story. Example: "flexible dates" may mean "n days between x and y", "a weekend in December", or "+/- n days" — these are three stories.

#### 4. Variations in Data
Complexity caused by handling multiple data formats, types, or locales. Start with the simplest data case and add variations just-in-time. Classic example: localization (English first, then Japanese, Arabic, etc.)

#### 5. Data Entry Methods
When complexity is in the UI rather than the underlying functionality. Build with the simplest possible UI first, then build the fancier or more usable version.

#### 6. Simple/Complex
Ask: "What is the simplest version of this that still delivers value?" Keep that as story 1. Move every variation, edge case, and special condition into separate stories. This protects the core of the story.

#### 7. Defer Performance
Split into "make it work" and "make it fast" (or secure, scalable, etc.). The slow/basic implementation has real value and teaches you about the domain. Applies to any non-functional requirement. Caution: do not accumulate performance debt indefinitely.

#### 8. Major Effort
When one variation requires building infrastructure and all subsequent variations are trivial once that infra exists. Split into "first one (any)" and "the rest (given first is done)". The dependency between them is clearer this way. Do not estimate each variation as if it were independent.

#### 9. Break Out a Spike (LAST RESORT)
A time-boxed investigation to resolve uncertainty. Acceptance criteria = the specific questions you need answered. Do just enough research to answer those questions, then stop. Try all other patterns before using this one — you probably know enough to build something.

### Meta-Pattern: FIND THE COMPLEXITY, REDUCE THE VARIATIONS

Apply this to any pattern:
1. **Find the core complexity** — what is most likely to surprise you during implementation?
2. **Identify the variations** — business rules, user types, data formats, edge cases
3. **Reduce all variations to ONE** — find a single complete slice through the complex part

---

## Step 3: EVALUATE — Pick the best split

You may have multiple candidate splits from Step 2. Use these rules to choose.

### Rule 1: Maximize deprioritizability

Choose the split that lets you **deprioritize or throw away** a story.

80/20 principle: most value comes from a small share of the functionality. The split that reveals low-value work allows the team to skip it entirely.

### Rule 2: Maximize equal sizing

Choose the split that produces **more equally-sized** small stories.

Four 2-point stories are better than one 5-pointer and one 3-pointer — equal sizes give the Product Owner more freedom to prioritize parts independently.

### Recurse if needed

| Are the resulting stories still too large? | Action |
|---|---|
| Yes | Return to Step 2 and split the sub-stories further |
| No | Done — prioritize and build |

---

## Quick Reference: Signal → Pattern Mapping

| Signal in your story | Try this pattern first |
|---|---|
| Multiple sequential steps to complete | Workflow Steps |
| "Manage", "maintain", CRUD verbs | Operations |
| "Flexible", multiple conditions or rules | Business Rule Variations |
| Multiple formats, types, or locales | Variations in Data |
| Complex UI for simple underlying function | Data Entry Methods |
| "What about X? And Y? And Z?" | Simple/Complex |
| Performance, security, or scale requirement | Defer Performance |
| One big setup, then trivial extras | Major Effort |
| "We don't know how to implement this" | Break Out a Spike |
