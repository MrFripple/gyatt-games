# Code Quality & Duplication Bug Triage -- 2026-02-13

## Summary

20 tickets analyzed. **2 false positives**, **5 already covered** by existing plans, **4 non-issues/documentation-only**, and **9 requiring new fix plans** (now written).

| Category | Count |
|----------|-------|
| Already covered by existing plans | 5 |
| New plans written | 4 plan files covering 9 tickets |
| False positives (no action needed) | 2 |
| Non-issues / intentional design | 4 |

---

## Disposition of All 20 Tickets

### Already Covered by Existing Plans

These tickets have complete fix plans in `ops/plans/` -- no new plan needed.

| # | Ticket | Existing Plan | Status |
|---|--------|--------------|--------|
| 1 | `high-engine-functions-reimplemented-in-worker.md` | `fix-engine-function-duplication.md` | Import `calculatePullCost`, add cross-ref comments. Existing plan is complete and correct. |
| 5 | `medium-rarity-colors-duplicated-in-4-pages.md` | `fix-web-frontend-bugs.md` Step 2 + Step 7 | Extract to `apps/web/src/constants.ts`. Plan covers this fully. |
| 6 | `medium-web-pages-silent-error-swallowing.md` | `fix-web-frontend-bugs.md` Step 7 | Add error states to all 4 pages. Plan covers this fully. |
| 13 | `low-web-api-unused-exports.md` | `fix-web-frontend-bugs.md` (Bug 8) | Explicitly marked as "do NOT remove" -- valid API methods for future UI. Plan adds types instead. |
| 14 | `low-web-tsconfig-no-base-extend.md` | `fix-web-frontend-bugs.md` Step 1 | Extend `../../tsconfig.base.json`. Plan covers this fully. |

---

### New Plans Written

| Plan File | Tickets Covered | Summary |
|-----------|----------------|---------|
| `fix-code-quality-batch-backend.md` | #7 (CharacterRow duplication), #9 (unused engine constants), #17 (stale CLAUDE.md) | Interface extension for row types, JSDoc annotations for consumer context, fix stale documentation |
| `fix-code-quality-batch-mobile.md` | #2 (formatCountdown), #3 (GachaStackParamList), #4 (highest rarity), #10 (ErrorBoundary), #11 (inventory pagination), #12 (unused id prop), #15 (sound no-ops) | 7 mobile tickets routed to appropriate Mobile Agents |
| `fix-tooling-infra-batch.md` | #16 (missing deps), #18 (wrangler placeholder), #19 (FALSE POSITIVE), #20 (FALSE POSITIVE) | Add sharp/@huggingface deps, user instructions for wrangler |
| `fix-pagination-constant-duplication.md` | #8 (pagination constant) | Non-issue -- already intentionally separated with documentation |

---

### False Positives -- No Action Needed

| # | Ticket | Finding |
|---|--------|---------|
| 19 | `low-types-ws-in-wrong-deps.md` | `@types/ws` is already in `devDependencies` in `tools/package.json`. Ticket is factually incorrect. |
| 20 | `low-zod-version-conflict-tools-vs-worker.md` | Both `tools/package.json` and `worker/package.json` already use `"zod": "^4.3.6"`. No version conflict exists. |

**Action:** Move both to `ops/bugs/resolved/` with false positive notes.

---

### Non-Issues / Intentional Design

| # | Ticket | Finding |
|---|--------|---------|
| 8 | `low-pagination-constant-duplicated.md` | Intentional separation. Engine uses snake_case for mobile/API convention. Worker uses camelCase with additional server-side bounds. Both files already have cross-reference comments documenting this. |
| 9 | `low-engine-constants-unused-by-worker.md` | Not a bug. Engine is a shared package for both worker AND mobile. "Unused by worker" constants are used by the mobile app. Plan adds JSDoc annotations for clarity. |
| 15 | `low-all-sound-functions-are-noops.md` | Intentional stubs. Sound functions are placeholders awaiting audio assets and `expo-av` integration. No code fix until assets are available. |
| 17 | `low-worker-claude-md-stale-file-map.md` | Valid documentation staleness, not a code bug. Plan includes the fix. |

---

## Correlation Groups

### Group 1: Web Frontend Duplication (tickets #5, #6, #13, #14)
All 4 are in `apps/web/src/`. All 4 are already covered by the comprehensive `fix-web-frontend-bugs.md` plan, which addresses 9 web tickets total including security fixes. **No additional work needed.**

### Group 2: Mobile Gacha Screen Duplication (tickets #2, #3, #4)
All 3 are copy-paste duplication patterns in `apps/mobile/src/screens/gacha/` and `apps/mobile/src/screens/shop/`. Root cause: Multiple agents built screens in parallel without a shared constants/types module. Fix: consolidate to shared utilities. Covered in `fix-code-quality-batch-mobile.md`.

### Group 3: Worker Type Duplication (tickets #1, #7)
Both involve duplicated type/logic between engine and worker. Ticket #1 is a design decision already resolved. Ticket #7 is a straightforward interface extension. Covered in `fix-engine-function-duplication.md` and `fix-code-quality-batch-backend.md`.

### Group 4: Engine "Unused" Constants (tickets #8, #9)
Both are false alarms from QA scanning worker imports. Engine is a shared package -- not all exports are for the worker. Covered in `fix-code-quality-batch-backend.md` and `fix-pagination-constant-duplication.md`.

### Group 5: Tooling Package Issues (tickets #16, #19, #20)
Tools package dependency issues. Only #16 is real (missing sharp/transformers). #19 and #20 are false positives.

---

## Priority Order

| Priority | Ticket(s) | Severity | Plan | Reasoning |
|----------|-----------|----------|------|-----------|
| 1 | #5, #6, #13, #14 | Medium/Low | `fix-web-frontend-bugs.md` (EXISTING) | Silent error swallowing is user-facing. Execute existing plan. |
| 2 | #1 | High | `fix-engine-function-duplication.md` (EXISTING) | Divergence risk in core pull logic. Execute existing plan. |
| 3 | #7 | Low | `fix-code-quality-batch-backend.md` (NEW) | Small, safe refactor in Bug Fixer workspace. |
| 4 | #17 | Low | `fix-code-quality-batch-backend.md` (NEW) | Stale docs mislead agents -- important for multi-agent workflow. |
| 5 | #2, #3, #4 | Medium | `fix-code-quality-batch-mobile.md` (NEW) | Duplication risk but requires Mobile Agent execution. |
| 6 | #16 | Low | `fix-tooling-infra-batch.md` (NEW) | Blocks process-art.ts from running. |
| 7 | #11 | Low | `fix-code-quality-batch-mobile.md` (NEW) | Functional bug but low-traffic screen. |
| 8 | #10, #12 | Low | `fix-code-quality-batch-mobile.md` (NEW) | Quality improvements, no user-facing symptoms. |
| 9 | #9, #8 | Low | Documentation-only | Add JSDoc annotations. Already documented in code. |
| 10 | #15 | Low | Deferred | Intentional stubs. Needs audio assets first. |
| 11 | #18 | Low | User action | Infra setup -- not a code fix. |
| -- | #19, #20 | -- | FALSE POSITIVE | No action. Move to resolved. |

---

## Immediate Actions

1. **Execute `fix-web-frontend-bugs.md`** -- This is the highest-impact plan covering 9 web tickets including security fixes (JSON parse crash, token refresh race condition).

2. **Execute `fix-engine-function-duplication.md`** -- Small plan, already written, addresses the only High-severity ticket.

3. **Execute `fix-code-quality-batch-backend.md` Steps 1-4** -- All within Bug Fixer workspace boundaries. Safe, isolated changes.

4. **Route mobile tickets to appropriate agents** -- All 7 mobile tickets in `fix-code-quality-batch-mobile.md` require Mobile Agent execution.

5. **Move false positive tickets to resolved** -- `low-types-ws-in-wrong-deps.md` and `low-zod-version-conflict-tools-vs-worker.md`.
