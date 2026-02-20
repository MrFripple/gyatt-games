# Fix Plan: Tooling and Infrastructure Batch (4 tickets, 2 false positives)

**Status: completed**

## Source Bug Tickets
1. `ops/bugs/low-tools-missing-dependencies-sharp-transformers.md` -- **Valid**
2. `ops/bugs/low-wrangler-database-id-placeholder.md` -- **Valid (infra task, not code bug)**
3. `ops/bugs/low-types-ws-in-wrong-deps.md` -- **FALSE POSITIVE**
4. `ops/bugs/low-zod-version-conflict-tools-vs-worker.md` -- **FALSE POSITIVE**

## Severity: Low (all four are Low)

---

## False Positive Analysis

### Ticket #3: @types/ws in wrong deps -- FALSE POSITIVE

**Claimed:** `@types/ws` is in `dependencies` instead of `devDependencies` in `tools/package.json`.

**Actual (verified by reading `zombie/tools/package.json`):**

```json
{
  "dependencies": {
    "playwright": "^1.58.2",
    "ws": "^8.19.0",
    "zod": "^4.3.6"
  },
  "devDependencies": {
    "@types/ws": "^8.18.1",
    "tsx": "^4.19.0",
    "typescript": "^5.7.0"
  }
}
```

`@types/ws` is already correctly placed in `devDependencies` (line 19-20). The ticket is factually incorrect. **No action needed.**

**Recommendation:** Move this ticket to `ops/bugs/resolved/` with a note that it was a false positive.

---

### Ticket #4: Zod version conflict -- FALSE POSITIVE

**Claimed:** `tools/package.json` uses Zod v3 (`^3.23.0`) while `worker/package.json` uses Zod v4 (`^4.3.6`).

**Actual (verified by reading both files):**
- `zombie/tools/package.json` line 16: `"zod": "^4.3.6"`
- `zombie/worker/package.json` line 21: `"zod": "^4.3.6"`

Both already use the same Zod v4 version. This was either already fixed or the ticket was filed against stale data. **No action needed.**

**Recommendation:** Move this ticket to `ops/bugs/resolved/` with a note that versions already match.

---

## Valid Tickets

### Bug 1: Missing dependencies in tools/package.json

**File:** `zombie/tools/package.json`

**Verified:** Yes.
- `zombie/tools/process-art.ts:29` has `import sharp from 'sharp'` (static import)
- `zombie/tools/process-art.ts:102` has `const { RawImage } = await import('@huggingface/transformers')` (dynamic import)
- `zombie/tools/process-art.ts:212` has `const { pipeline: createPipeline } = await import('@huggingface/transformers')` (dynamic import)

Neither `sharp` nor `@huggingface/transformers` appears in `tools/package.json`. Running `tsx process-art.ts` will fail with `ERR_MODULE_NOT_FOUND` unless these were manually installed globally.

### Bug 2: Wrangler database_id placeholder

**File:** `zombie/worker/wrangler.toml:16`

**Verified:** Yes. Line 16: `database_id = "TODO_REPLACE_AFTER_CREATION"`. This blocks remote deployment but does NOT block local development (`wrangler dev` uses local SQLite).

**Important:** Per project security rules and the global memory note, agents must NEVER write actual infrastructure IDs into git-committed files. This is an infra setup task that the USER (human) must perform after creating the D1 database.

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `zombie/tools/package.json` | None (offline tool) | Add dependencies | **Low** |
| `zombie/worker/wrangler.toml` | None (infra config) | User action required | **Low** |

---

## Solution Design

Both valid fixes are trivial, isolated, and have zero blast radius on the runtime application.

---

## Implementation Steps

### Step 1: Add missing dependencies to tools/package.json

**File:** `zombie/tools/package.json`
**Change:** Add `sharp` and `@huggingface/transformers` to `dependencies`.

**Before:**
```json
{
  "dependencies": {
    "playwright": "^1.58.2",
    "ws": "^8.19.0",
    "zod": "^4.3.6"
  },
```

**After:**
```json
{
  "dependencies": {
    "@huggingface/transformers": "^3.0.0",
    "playwright": "^1.58.2",
    "sharp": "^0.33.0",
    "ws": "^8.19.0",
    "zod": "^4.3.6"
  },
```

**Why:** `sharp` is used for image processing and `@huggingface/transformers` for AI-based art processing. Both are runtime dependencies of `process-art.ts`, not dev-only tools.

**Note:** After this change, run `pnpm install` from the repo root to update the lockfile and install the new dependencies.

**Test:** Run `cd zombie/tools && tsx process-art.ts --help` (or equivalent) to verify imports resolve. The script may still fail if it requires actual image files, but the import resolution should succeed.

---

### Step 2: Document wrangler.toml database_id setup (USER ACTION)

**File:** `zombie/worker/wrangler.toml`

**This step is NOT a code change -- it is instructions for the user (human).**

The user must:
1. Create the D1 database: `wrangler d1 create zombie-gacha-db`
2. Copy the `database_id` from the command output
3. Replace `TODO_REPLACE_AFTER_CREATION` in `wrangler.toml` line 16 with the actual ID
4. Verify: `wrangler d1 info zombie-gacha-db` should show the database details

**Important security note:** The `database_id` value should NOT be committed to git if the repository is public. Consider:
- Using a `.env` file referenced by wrangler (Cloudflare supports `[env.production]` overrides)
- Or adding the actual `wrangler.toml` to `.gitignore` and keeping a `wrangler.toml.example` with the placeholder

**Do not apply this step programmatically.** Present the instructions to the user.

---

### Step 3: Resolve false positive tickets

Move the following tickets to `ops/bugs/resolved/`:
- `low-types-ws-in-wrong-deps.md` -- with note: "FALSE POSITIVE. @types/ws is already in devDependencies as of the current package.json."
- `low-zod-version-conflict-tools-vs-worker.md` -- with note: "FALSE POSITIVE. Both tools and worker already use zod ^4.3.6."

---

## Verification Checklist

- [ ] `pnpm install` succeeds after adding sharp and @huggingface/transformers
- [ ] `zombie/tools/process-art.ts` imports resolve without ERR_MODULE_NOT_FOUND
- [ ] User has been informed of wrangler.toml setup steps
- [ ] False positive tickets moved to resolved

## Rollback Plan

Step 1: Remove the two added dependencies from `tools/package.json` and run `pnpm install`.
Step 2: No code was changed.
Step 3: Move tickets back to `ops/bugs/`.
