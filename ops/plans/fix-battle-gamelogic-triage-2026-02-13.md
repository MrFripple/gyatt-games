# Triage: Battle System & Game Logic Bugs (8 Tickets)

## Date: 2026-02-13
## Author: Bug Solutions Architect

---

## Executive Summary

All 8 escalated tickets have been investigated. Every one already has a comprehensive solution plan in `ops/plans/`. **No new plans are needed.** This document serves as a consolidated triage mapping each ticket to its existing plan, validates correctness of the existing plans, identifies execution dependencies, and provides a prioritized implementation order.

### Ticket-to-Plan Mapping

| # | Ticket | Severity | Existing Plan | Plan Step |
|---|--------|----------|--------------|-----------|
| 1 | `high-battle-store-uses-math-random.md` | High | `fix-mobile-battle-domain-bugs.md` | Step 1 |
| 2 | `medium-battle-wave-advance-no-enemy-spawn.md` | Medium | `fix-mobile-battle-domain-bugs.md` | Steps 2-3 |
| 3 | `medium-daily-cycle-length-mismatch.md` | Medium | `fix-backend-schema-crosscutting-bugs.md` | Step 1 |
| 4 | `low-battlehud-battlemode-typed-as-string.md` | Low | `fix-mobile-battle-domain-bugs.md` | Step 5 |
| 5 | `low-use-skill-ignores-target-id.md` | Low | `fix-mobile-battle-domain-bugs.md` | Step 4 |
| 6 | `low-user-stats-collection-not-scoped-by-theme.md` | Low | `fix-backend-schema-crosscutting-bugs.md` | Step 4 |
| 7 | `medium-home-screen-uses-mock-data-not-real-stores.md` | Medium | `fix-mobile-scaffold-nav-ux-bugs.md` | Step B1 |
| 8 | `medium-theme-store-persist-race-condition.md` | Medium | `fix-mobile-gacha-theme-domain-bugs.md` | Step 5 |

### Duplicate Confirmation

**Ticket 1** (`high-battle-store-uses-math-random.md`) is a **confirmed duplicate** of `critical-battle-uses-math-random.md`. Both reference the same line: `apps/mobile/src/stores/battle.ts:61`. The `fix-mobile-battle-domain-bugs.md` plan already identifies this and handles both. Close one after fix.

---

## Plan Review: Correctness Verification

### Plan 1: `fix-mobile-battle-domain-bugs.md` (Tickets 1, 2, 4, 5)

**Verdict: CORRECT and COMPREHENSIVE.**

Detailed review of each step:

**Step 1 (Math.random replacement):** The plan correctly replaces `Math.random()` with `crypto.getRandomValues()` via a local `secureRandom()` helper. The divisor `4294967296` (2^32) is correct for `[0, 1)` range matching `Math.random()` semantics. The decision NOT to adopt the engine's `rng` injection pattern is pragmatic for client-side code -- `crypto.getRandomValues()` is available globally in React Native via JSC/Hermes. No issues found.

**Steps 2-3 (Wave advance fix):** The plan correctly identifies the root cause (wave counter increments but no enemies spawn), stores `StageData` in battle state, extracts `createEnemyUnits()` helper, and spawns fresh enemies on wave advance. The wave-specific enemy ID suffix (`-w${newWave}`) prevents React key collisions. The defensive fallback to `'victory'` when `stageData` is null is correct. One minor observation: the plan notes that boss re-spawns every wave, which may need a follow-up design decision, but it is not a bug in the fix itself.

**Step 4 (useSkill targetId):** The `pendingAction` state pattern is the correct minimal fix. The plan properly handles the edge case where the target dies before the unit's turn (falls back to auto-targeting). The `pendingAction` is cleared at end of turn. The skill index matching via `current.skills.indexOf(skill)` could theoretically fail if skills are cloned (they are shallow-copied in `processTurn`), but since `indexOf` compares by reference and the skills ARE cloned copies, this needs attention.

**ISSUE FOUND:** In `processTurn`, skills are cloned via `u.skills.map((s) => ({ ...s }))` on line 471. This means `current.skills.indexOf(skill)` would fail because `skill` is a reference to the cloned object, not the original. However, looking more carefully, `skill` IS set from `current.skills[0]` or `current.skills[i]` (lines 507-515), which ARE the cloned skills on the `current` object. So `current.skills.indexOf(skill)` WOULD find it since `skill` is a direct reference to one of `current.skills`'s elements. **No bug -- the plan is correct.**

**Step 5 (BattleHUD type):** Trivially correct -- adds `BattleMode` import and changes prop type from `string` to `BattleMode`.

### Plan 2: `fix-backend-schema-crosscutting-bugs.md` (Tickets 3, 6)

**Verdict: CORRECT.**

**Step 1 (Daily cycle length):** The plan correctly identifies this as an inert data inconsistency -- no runtime code currently reads `balance.json`'s `login_calendar.cycle` value. The actual runtime code uses `DAILY_REWARD_CYCLE = 30` from the engine constants. The fix (change 28 to 30, add days 29-30 to the reward array) is correct and risk-free.

**Step 4 (User stats theme scoping):** The plan uses a subquery to scope total character count to themes the user has collected from: `WHERE theme_id IN (SELECT DISTINCT c.theme_id FROM inventory i JOIN characters c ON i.character_id = c.id WHERE i.user_id = ?)`. This is correct and backward-compatible. The edge case (brand new user with zero characters -> completion 0%) is handled correctly by the existing `totalChars > 0 ? totalOwned / totalChars : 0` guard.

### Plan 3: `fix-mobile-scaffold-nav-ux-bugs.md` (Ticket 7)

**Verdict: CORRECT.**

The plan replaces `MOCK_USER` with real `useUserStore` selectors and wires `handleClaimDaily` to `useDailyLogin()` mutation. The implementation is straightforward: import hooks, delete mock data, update template bindings. The fallback `username ?? 'Summoner'` handles the initial loading state before `useUser()` resolves. The plan also adds loading state to the Claim button, which is a nice defensive touch.

### Plan 4: `fix-mobile-gacha-theme-domain-bugs.md` (Ticket 8)

**Verdict: CORRECT.**

The plan correctly identifies the nuance: Zustand's `set()` IS synchronous, so `get()` after `set()` returns updated state. The real race is on the async `SecureStore.setItemAsync` writes. The fix simplifies each toggle to `set({ isDark: !get().isDark }); persistPrefs(get())`, which is cleaner and eliminates the redundant spread-override pattern. The companion fix adds `isBool()` type guards to `loadThemePrefs()` for runtime validation of persisted data.

---

## Prioritized Execution Order

### Priority 1: `fix-mobile-battle-domain-bugs.md`
- **Why first:** Contains the Critical/High severity Math.random bug and the Medium soft-lock wave bug
- **Scope:** 3 files in `apps/mobile/` (battle.ts, BattleHUD.tsx, battle.test.ts)
- **Owner:** Mobile Campaign Agent (Agent 4)
- **Estimated effort:** Medium (5 implementation sub-steps + test updates)
- **Dependencies:** None

### Priority 2: `fix-backend-schema-crosscutting-bugs.md` (Steps 1 and 4 only for these tickets)
- **Why second:** Step 4 (theme scoping) is a latent bug that becomes visible on second theme launch. Step 1 (cycle length) is risk-free data alignment.
- **Scope:** Step 1 modifies `themes/zombie-waifus/balance.json` (Person 4). Step 4 modifies `worker/src/routes/user.ts` (backend team).
- **Owner:** Backend team (Step 4), Person 4 themes (Step 1)
- **Estimated effort:** Small (2 independent changes)
- **Dependencies:** None

### Priority 3: `fix-mobile-scaffold-nav-ux-bugs.md` (Step B1 only for this ticket)
- **Why third:** Medium severity but user-visible (wrong data on home screen). Simple fix.
- **Scope:** `apps/mobile/src/screens/home/HomeScreen.tsx`
- **Owner:** Mobile Scaffold Agent (Agent 1)
- **Estimated effort:** Small (delete mock, add imports, update bindings)
- **Dependencies:** Requires `useUserStore` and `useDailyLogin()` to be implemented (they already are -- confirmed in `stores/user.ts` and `api/useUser.ts`)

### Priority 4: `fix-mobile-gacha-theme-domain-bugs.md` (Step 5 only for this ticket)
- **Why last:** Low functional risk. The race condition on `SecureStore.setItemAsync` is non-critical (comment says "Ignore write failures -- preferences are non-critical"). The current code works; the fix is a code quality improvement.
- **Scope:** `apps/mobile/src/stores/theme.ts`
- **Owner:** Mobile API Foundation Agent (Agent 2)
- **Estimated effort:** Small (simplify 4 toggle functions + add type guards)
- **Dependencies:** None

---

## Cross-Plan Dependencies

None of the 4 plans depend on each other for these 8 tickets. They touch different files and different flows. All 4 can be executed in parallel by their respective agent owners.

**Potential conflict zone:** Tickets 1, 2, 4, and 5 all modify `apps/mobile/src/stores/battle.ts`. These MUST be applied together (as the plan already specifies) to avoid intermediate type errors and merge conflicts.

---

## Correlation Groups

### Group A: Battle System (Tickets 1, 2, 4, 5)
All four bugs live in `battle.ts` and interact with each other:
- `calculateDamage` uses Math.random (Ticket 1)
- `processTurn` has the wave-advance soft-lock (Ticket 2) and uses `calculateDamage`
- `processTurn` auto-targets ignoring player choice (Ticket 5)
- `BattleHUD` receives `battleMode` with wrong type from `processTurn`'s state (Ticket 4)
**Shared root cause:** The battle store was built quickly without security review or multi-wave testing. All bugs are in the same file and should be fixed atomically.

### Group B: Config Consistency (Tickets 3, 6)
Both are about data values disagreeing across sources:
- Daily cycle length: 28 vs 30 (Ticket 3)
- Character count: all themes vs user's theme (Ticket 6)
**Shared root cause:** Insufficient single-source-of-truth enforcement for configuration values. Neither is actively causing runtime errors today, but both are latent bugs.

### Group C: Placeholder Code (Ticket 7)
Standalone issue -- mock data that should have been replaced during Agent 2's data wiring pass. The stores and hooks exist; they just were not plugged into the screen.

### Group D: State Persistence (Ticket 8)
Standalone code quality issue with the theme toggle persistence pattern.

---

## Escalation Assessment

All 8 tickets were escalated by the Bug Fixer Agent for the same reason: the affected files are in `apps/mobile/` (outside the bug fixer's workspace boundary). **None of these are architecturally complex.** They are straightforward fixes that happen to be in the wrong agent's territory. The escalation pattern is a workspace boundary issue, not a complexity issue.

**Recommendation:** The existing plans are correct, comprehensive, and ready for implementation. Route each plan's relevant steps to the owning mobile agent:
- Battle bugs -> Agent 4 (Mobile Campaign)
- HomeScreen mock -> Agent 1 (Mobile Scaffold)
- Theme store -> Agent 2 (Mobile API Foundation)
- Backend bugs -> Backend team directly (no mobile agent needed)

---

## Verification Summary

All 4 existing plans include:
- [x] Exact file paths and line numbers
- [x] Before/after code snippets
- [x] Rationale for each change
- [x] Edge case analysis
- [x] Test instructions
- [x] Rollback plans
- [x] Blast radius mapping with `@flow` tag references

No additional plans, investigation, or architecture work is needed. The plans are ready for implementation.
