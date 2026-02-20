# Gyatt Games - Project Instructions

## Ignore List

- **`zombie/tools/`** — Dev-only utilities (art generation, asset processing, seeding). Not part of the game engine, API, or mobile app. Owned by Person 4. Do not read, modify, or scan unless explicitly asked.

---

## Directory Layout

```
gyatt-games/
├── CLAUDE.md                          ← you are here
├── .claude/agents/                    ← ALL agent prompts (single source of truth)
├── .claude/agent-memory/              ← per-agent persistent memory
│
├── ops/                               ← all agent output (plans, bugs, reports, reviews)
│   ├── plans/                         ← implementation plans
│   ├── bugs/                          ← active bug tickets
│   │   └── resolved/                  ← fixed bug tickets
│   ├── qa-reports/                    ← test & sweep reports
│   ├── arch-reviews/                  ← architecture reviews
│   ├── flows/                         ← flow documentation + index
│   ├── pipeline-runs/                 ← orchestrator run reports
│   └── research/                      ← market research findings
│
└── zombie/                            ← the game (all source code + code docs)
    ├── CLAUDE.md                      ← code conventions & tech stack
    ├── PLAN.md                        ← full project spec
    ├── SECURITY.md                    ← security rules
    ├── docs/                          ← code-level documentation
    │   ├── implementation/            ← feature impl guides
    │   └── visual/                    ← visual & content pipeline
    ├── worker/                        ← Cloudflare Workers API
    ├── packages/engine/               ← shared types + pure game logic
    ├── apps/mobile/                   ← React Native app
    └── themes/                        ← theme content (JSON + art)
```

---

## Agent Pipeline

The full development pipeline has 9 agents that chain together, orchestrated by a meta-agent. Each agent reads the output of the previous one and feeds the next.

```
                          ┌────────────────────────────────────────────────┐
                          │           0. Orchestrator (meta-agent)         │
                          │  Chains all stages, handles gates, reports     │
                          └──────────────────────┬───────────────────────  ┘
                                                 │
┌──────────────┐    ┌──────────────┐   GATE   ┌──────────────────┐    ┌──────────┐
│  1. Research  │─▶──│  2. Planner  │───[1]───▶│  3. Implementer  │───▶│4.FlowDoc │
└──────────────┘    └──────────────┘          └──────────────────┘    └──────────┘
                                                                          │
┌──────────────┐    ┌──────────────────────┐    ┌──────────────┐  GATE   │
│ 8. Architect │◀───│ 7. Clean Code Sweep  │◀───│ 6. Bug Fixer │◀──[2]──┤
└──────────────┘    └──────────────────────┘    └──────────────┘         │
       │                                                           ┌──────────┐
       ▼                                                           │  5. QA   │
┌──────────────────┐                                               └──────────┘
│ 9. Playwright E2E│
└──────────────────┘

Gate [1]: Plan approval (mandatory) — Approve / Modify / Reject
Gate [2]: QA results (conditional) — only pauses if Critical/High bugs found
```

**All agent prompt files live in `.claude/agents/`.**

---

## 0. Orchestrator Agent (meta-agent)

**File:** `.claude/agents/orchestrator.md`
**What it does:** Runs the full 9-agent pipeline end-to-end. Give it a research topic and it chains all agents automatically, pausing only for plan approval (Gate 1) and critical bugs (Gate 2).

### How to invoke
```
Task(
  subagent_type="general-purpose",
  prompt="<contents of orchestrator.md>\n\nMode: <mode>"
)
```

### Modes
- `full <topic>` — Full pipeline: Research through Architect + final report
- `from-plan <plan-file>` — Skip research + planning, start from Implementer with an existing approved plan
- `from-qa <plan-file>` — Skip to QA and downstream (re-run after manual fixes)
- `resume <run-report>` — Resume a stopped/failed pipeline from where it left off

### Gates
- **Gate 1 (after Planner):** Always pauses. Shows plan summary, asks user to Approve / Modify / Reject
- **Gate 2 (after QA):** Pauses only if Critical or High severity bugs found. Auto-proceeds for Small/Medium

### Output
`ops/pipeline-runs/YYYY-MM-DD-<topic-slug>.md` — pipeline run report with stage results, gate decisions, and links to all outputs.

---

## 1. Research Agent

**File:** `.claude/agents/research.md`
**What it does:** Researches gacha game monetization — pricing, revenue patterns, engagement tools.

### How to invoke
```
Task(
  subagent_type="research",
  prompt="Mode: <mode>"
)
```

### Modes
- `full` — Broad sweep across all research categories
- `topic <subject>` — Deep-dive into a specific topic (e.g., `topic banner pricing`)

### Output
`ops/research/*.md` — one markdown file per topic area.

---

## 2. Planner Agent

**File:** `.claude/agents/planner.md`
**What it does:** Reads research findings + codebase state, produces detailed implementation plans. Read-only for source code.

### How to invoke
```
Task(
  subagent_type="planner",
  prompt="Mode: <mode>"
)
```

### Modes
- `plan <topic>` — Create a plan for a specific feature
- `plan-from-research` — Read all research, create plans for top 3 unbuilt features
- `plan-from-bugs` — Read all bug tickets, create grouped fix plans
- `review <plan-file>` — Critique an existing plan
- `update <plan-file>` — Update an existing plan

### Output
`ops/plans/*.md` — one plan file per feature/initiative.

---

## 3. Implementer Agent

**File:** `.claude/agents/implementer.md`
**What it does:** Reads approved plans and executes them — writes production code following all conventions and security rules.

### How to invoke
```
Task(
  subagent_type="implementer",
  prompt="Mode: <mode>"
)
```

### Modes
- `implement <plan-file>` — Execute a specific plan
- `implement-step <plan-file> <step-number>` — Execute one step from a plan
- `fix <bug-ticket>` — Implement a Small-size bug fix
- `continue <plan-file>` — Resume a partially-done plan

### Output
Source code changes in `zombie/worker/`, `zombie/packages/engine/`.

---

## 4. QA Agent

**File:** `.claude/agents/qa.md`
**What it does:** Tests implemented features, runs security checklist, files bug tickets. Read-only for source code.

### How to invoke
```
Task(
  subagent_type="qa",
  prompt="Mode: <mode>"
)
```

### Modes
- `audit <area>` — Deep audit of a specific area (e.g., `audit pull`, `audit auth`)
- `audit-plan <plan-file>` — Verify implementation matches plan
- `full` — Full QA sweep of entire codebase
- `security` — Security-focused audit only
- `quick <file-list>` — Quick review of specific files

### Output
- Bug tickets: `ops/bugs/*.md`
- QA reports: `ops/qa-reports/*.md`

---

## 5. Bug Fixer Agent

**File:** `.claude/agents/bug-fixer.md`
**What it does:** Reads bug tickets, fixes small/clear bugs, escalates complex ones.

### How to invoke
```
Task(
  subagent_type="bug-fixer",
  prompt="Mode: <mode>"
)
```

### Modes
- `fix` — Pick highest-severity unresolved bug, fix or escalate
- `fix <ticket-name>` — Fix a specific bug ticket
- `investigate` — Categorize all bugs by fixability
- `investigate <ticket-name>` — Deep-dive into one bug
- `batch` — Fix ALL small bugs, severity order

### Output
- Code fixes in `zombie/worker/`, `zombie/packages/engine/`
- Updated/moved tickets in `ops/bugs/`

---

## 6. Clean Code Sweeper Agent

**File:** `.claude/agents/clean-code-sweeper.md`
**What it does:** Scans for dead code, duplicate code, convention violations. Fixes trivial issues, files tickets for larger ones.

### How to invoke
```
Task(
  subagent_type="clean-code-sweeper",
  prompt="Mode: <mode>"
)
```

### Modes
- `sweep` — Full codebase sweep
- `sweep <directory>` — Sweep a specific directory
- `dead-code` — Find dead/unused code only
- `duplicates` — Find duplicate code only
- `conventions` — Find convention violations only
- `quick <file-list>` — Quick sweep of specific files

### Output
- Trivial fixes applied directly to source code
- Quality tickets: `ops/bugs/*.md`
- Sweep reports: `ops/qa-reports/*.md`

---

## 7. Architect Agent

**File:** `.claude/agents/architect.md`
**What it does:** Reviews overall architecture, scalability, tech debt, security posture. Read-only — writes review reports only.

### How to invoke
```
Task(
  subagent_type="architect",
  prompt="Mode: <mode>"
)
```

### Modes
- `review` — Full architecture review (all 8 dimensions)
- `review <area>` — Focused review of specific area
- `scalability` — Scalability deep-dive
- `security` — Security architecture deep-dive
- `tech-debt` — Tech debt inventory
- `api-audit` — API endpoint consistency audit
- `compare-to-plan` — Compare codebase vs PLAN.md
- `test-gaps` — Identify flows/areas lacking Playwright E2E coverage

### Output
- Architecture reviews: `ops/arch-reviews/*.md`
- Bug tickets (for issues found during review): `ops/bugs/*.md`

---

## 8. Flow Documentor Agent (cross-cutting)

**File:** `.claude/agents/flow-documentor.md`
**What it does:** Discovers every flow in the codebase, annotates source files with `@flow` tags, creates per-flow documentation, and maintains the master flow index.

### How to invoke
```
Task(
  subagent_type="flow-documentor",
  prompt="Mode: <mode>"
)
```

### Modes
- `scan` — Full codebase scan: annotate every file, build flow index
- `scan <category>` — Focused scan of one flow category (e.g., `scan auth`, `scan pull`)
- `doc <flow-id>` — Create detailed documentation for one flow
- `doc-all` — Create documentation for ALL discovered flows
- `annotate` — Annotation-only pass (add `@flow` tags, no docs)
- `annotate <file-list>` — Annotate specific files
- `audit` — Verify all annotations are accurate and complete
- `sync-index` — Rebuild FLOW_INDEX.md from source annotations
- `coverage` — Report annotation coverage stats

### Output
- `@flow` annotations added to source files (in file-level docblocks)
- Flow index: `ops/flows/FLOW_INDEX.md`
- Flow docs: `ops/flows/<flow-id>.md`

### When to Run
- **After Implementer Agent** adds new handlers/routes/screens — run `scan <category>`
- **After Bug Fixer** changes existing code — run `audit`
- **Periodically** — run `scan` for a full codebase sweep

---

## 9. Playwright E2E Test Agent

**File:** `.claude/agents/playwright-test.md` *(if created — may not exist yet)*
**What it does:** Reads flow documentation, identifies flows lacking E2E test coverage, and writes Playwright tests.

### How to invoke
```
Task(
  subagent_type="general-purpose",
  prompt="<contents of playwright-test agent prompt>\n\nMode: <mode>"
)
```

### Modes
- `coverage` — Scan flows + existing tests, report coverage
- `setup` — Create Playwright scaffolding
- `full` — Write Playwright tests for ALL testable flows lacking coverage
- `flow <flow-id>` — Write tests for a single flow
- `category <category>` — Write tests for all flows in a category
- `journey <name>` — Write a cross-flow integration test

### Output
- Playwright tests: `zombie/e2e/api/*.spec.ts`, `zombie/e2e/web/*.spec.ts`
- Helpers: `zombie/e2e/helpers/*.ts`
- Config: `zombie/playwright.config.ts`

---

## Pipeline Execution Patterns

### Full Pipeline Run (new feature)
Use the **Orchestrator Agent** (`mode: full <topic>`) to run this automatically with gates:
```
0. Orchestrator      (mode: full <topic>)        → chains all stages below
1. Research Agent    (mode: topic <subject>)     → ops/research/*.md
2. Planner Agent     (mode: plan <topic>)        → ops/plans/*.md
   GATE 1: Plan Approval                        → user approves/modifies/rejects
3. Implementer       (mode: implement <plan>)    → source code
4. Flow Documentor   (mode: scan <category>)     → @flow annotations + docs
5. QA Agent          (mode: audit-plan <plan>)   → ops/bugs/*.md
   GATE 2: QA Results (if Critical/High bugs)   → user decides
6. Bug Fixer         (mode: batch)               → fixes + escalations
7. Clean Code        (mode: sweep)               → trivial fixes + tickets
8. Architect         (mode: review)              → ops/arch-reviews/*.md
9. Final Report                                  → ops/pipeline-runs/*.md
```

### Quick Fix Cycle (bug reported)
```
4. QA Agent        (mode: quick <files>)       → ops/bugs/*.md
5. Bug Fixer       (mode: fix <ticket>)        → code fix
```

### Post-Implementation QA
```
4. QA Agent        (mode: audit <area>)        → ops/bugs/*.md
5. Bug Fixer       (mode: batch)               → fixes
6. Clean Code      (mode: quick <files>)       → cleanup
```

### E2E Test Coverage
```
9. Playwright Test (mode: coverage)            → coverage report
9. Playwright Test (mode: full)                → e2e/api/*.spec.ts
9. Playwright Test (mode: flow <flow-id>)      → single flow test
```

### Strategic Review
```
7. Architect       (mode: compare-to-plan)     → ops/arch-reviews/*.md
7. Architect       (mode: test-gaps)           → test gap analysis
2. Planner Agent   (mode: plan-from-bugs)      → ops/plans/*.md
```

---

## `@flow` Annotation Convention (ALL agents MUST follow)

Every source file in the monorepo MUST have `@flow` annotations in its file-level JSDoc comment. This tells agents what flows a file participates in BEFORE they edit it.

### Format
```ts
/**
 * Pull routes — the core gacha mechanic.
 *
 * @flow pull-execute
 * @flow pull-history
 * @flow currency-deduct
 */
```

### Rules for ALL agents
1. **Before modifying a file, read its `@flow` tags** — understand the blast radius
2. **If you add a new file, add `@flow` tags** — don't leave files unannotated
3. **If your changes add a file to a new flow, add the `@flow` tag**
4. **Never remove `@flow` tags** unless you're removing the flow itself
5. **Flow IDs use kebab-case**: `category-action` (e.g., `auth-register`, `pull-execute`)
6. **Consult `ops/flows/FLOW_INDEX.md`** for the full list of flow IDs

---

## Output Directories

| Directory | Owner | Purpose |
|-----------|-------|---------|
| `ops/research/` | Research Agent | Market research findings |
| `ops/plans/` | Planner Agent | Implementation plans |
| `ops/bugs/` | QA Agent, Sweeper, Architect | Bug tickets |
| `ops/bugs/resolved/` | Bug Fixer | Fixed bug tickets |
| `ops/qa-reports/` | QA Agent, Sweeper | Test & sweep reports |
| `ops/arch-reviews/` | Architect Agent | Architecture reviews |
| `ops/flows/` | Flow Documentor | Flow documentation + index |
| `ops/pipeline-runs/` | Orchestrator Agent | Pipeline run reports |

---

## Mobile App Agents (separate workstream)

8 specialized agents for the React Native mobile app — documented in `zombie/CLAUDE.md` under "Mobile App Agents". These are independent of the pipeline above and focus only on `apps/mobile/`.

---

## Android QA Agents (Phase 4)

4 agents for autonomous Android device testing. All use `android-ctl.sh` for device control — never call `adb` directly.

### Architecture

```
Agent 9 (Emulator Manager) ── MUST succeed first
    │
    ├──▶ Agent 10 (Visual QA)  ─┐
    │    screenshots + evaluate  │── Agent 12 (Log Monitor) watches
    │                            │   logs during both
    └──▶ Agent 11 (Playtest)  ──┘
         play game + rate it

All agents call android-ctl.sh (never raw adb)
All bugs go to ops/bugs/android-*.md
```

### Agent Directory

| # | Agent | File | Purpose |
|---|-------|------|---------|
| 9 | Emulator Manager | `.claude/agents/android-emulator.md` | Boot, build, install, launch, health-check |
| 10 | Visual QA | `.claude/agents/android-visual-qa.md` | Screenshot + visually evaluate every screen |
| 11 | Playtest | `.claude/agents/android-playtest.md` | Play game flows, rate experience |
| 12 | Log Monitor | `.claude/agents/android-log-monitor.md` | Watch logcat for crashes/errors/perf |
| 13 | Tutorial QA | `.claude/agents/android-tutorial-qa.md` | Walk through all 15 FTUE steps, screenshot + evaluate tutorial visuals |

### How to Invoke

```
# Agent 9 — Full setup (boot + build + install + launch + verify)
Task(subagent_type="general-purpose", prompt="<android-emulator.md contents>\n\nMode: full")

# Agent 10 — Full visual QA
Task(subagent_type="general-purpose", prompt="<android-visual-qa.md contents>\n\nMode: full")

# Agent 11 — Full playtest
Task(subagent_type="general-purpose", prompt="<android-playtest.md contents>\n\nMode: full")

# Agent 12 — Watch logs during a session
Task(subagent_type="general-purpose", prompt="<android-log-monitor.md contents>\n\nMode: watch")

# Agent 13 — Full tutorial visual QA
Task(subagent_type="general-purpose", prompt="<android-tutorial-qa.md contents>\n\nMode: full")
```

### Device Tooling

| File | Purpose |
|------|---------|
| `zombie/apps/mobile/android-ctl.sh` | Master ADB wrapper (25+ subcommands) |
| `zombie/apps/mobile/android-screen-map.json` | Fallback coordinates for Medium_Phone_API_35 |

---

## Safety Rules (ALL agents)

- **NEVER run destructive git commands** (`git checkout -- .`, `git reset --hard`, etc.)
- **NEVER deploy infrastructure** — tell the user what commands to run
- **NEVER hardcode secrets or infrastructure IDs**
- **NEVER add local asset fallbacks** — All asset serving routes in Art Station (`/characters/*`, `/sprites/*`, `/ui-assets/*`) stream from R2 exclusively. Do NOT add `existsSync()` checks, "local first, R2 fallback" patterns, or any code that reads finished assets from the local filesystem before trying R2. R2 is the single source of truth. Local files are only for staging (temp working files during generation). See `zombie/tools/CLAUDE.md` → "Asset Serving & R2 Integration" for details.
- **Respect workspace boundaries** — each agent has defined read/write permissions
- **Always verify** — `pnpm typecheck` and `pnpm test` after code changes
