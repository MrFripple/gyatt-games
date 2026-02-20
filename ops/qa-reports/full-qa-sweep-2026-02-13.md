# QA Report: Full Codebase Sweep

> Date: 2026-02-13
> Plan tested: Full codebase — all backend routes, engine package, security posture
> Status: FAIL

## Summary

The engine package is well-implemented with solid pure functions, comprehensive tests (82 passing), and correct security patterns. Worker routes are generally well-structured with proper auth guards, Zod validation, and D1 batch atomicity. However, 3 critical and 2 high severity bugs remain unfixed from previous audits, and 5 new medium/low bugs were found.

## Tests Run
- [x] Typecheck (`pnpm typecheck`) — **FAIL** (engine and worker pass; mobile has 50+ errors from `@da-goat/engine` alias)
- [x] Unit tests (`pnpm test`) — **PASS** (82 engine + 141 mobile = 223 tests, all green)
- [x] Security checklist audit — **PARTIAL**
- [x] Code review (patterns, conventions) — **DONE**
- [x] Edge case analysis — **DONE**

## Findings

### New Bugs Filed
| Ticket | Severity | Title |
|--------|----------|-------|
| `medium-max-multi-pulls-never-enforced.md` | Medium | max_multi_pulls column defined but never checked |
| `medium-idempotency-key-insert-missing-expires-at.md` | Medium | Idempotency key INSERT omits expires_at |
| `medium-daily-login-pull-ticket-wrong-currency-column.md` | Medium | pull_ticket reward falls through to free_currency |
| `low-rates-endpoint-ignores-per-banner-pity-config.md` | Low | Rates endpoint hardcodes DEFAULT_PITY_CONFIG |
| `low-user-stats-collection-not-scoped-by-theme.md` | Low | Collection completion mixes all themes |

### Existing Bugs Confirmed (still present)
| Existing Ticket | Severity | Status |
|----------------|----------|--------|
| `critical-pull-route-ignores-banner-rates.md` | Critical | Confirmed |
| `critical-shop-schema-type-field-mismatch.md` | Critical | Confirmed |
| `critical-banner-date-string-format-mismatch.md` | Critical | Confirmed |
| `high-register-non-atomic-user-and-token.md` | High | Confirmed |
| `high-daily-login-pull-ticket-crashes.md` | High | Confirmed |
| `bare-json-parse-engine-banner.md` | Medium | Confirmed |
| `inventory-patch-missing-zod-validation.md` | Medium | Confirmed |
| `medium-cors-returns-valid-origin-for-unknown.md` | Medium | Confirmed |

### Passes
- Engine purity: all functions are pure (no I/O, no DB, no HTTP)
- rng parameter has NO default — TypeScript catches missing callers
- secureRandom used in worker — no Math.random() in routes
- D1 parameterized queries — all use .bind(), no string concatenation
- Atomic batches for pull mutations (currency + pity + inventory)
- Idempotency key claimed inside batch (first statement)
- Auth guard on all protected routes
- Error responses don't leak SQL details
- Password hashing: PBKDF2 with 100k iterations, constant-time comparison
- JWT: HS256 via Web Crypto, proper expiry

### Warnings
1. **Zero worker route integration tests** — biggest quality risk
2. **Shop purchase endpoint is a stub** — returns hardcoded data
3. **mock-data.ts is dead code** — 193 lines unused
4. **r2.ts helpers unused** — scaffolding for future use
5. **Mobile typecheck broken** — 50+ errors from `@da-goat/engine` alias mismatch

## Security Checklist Results
| Check | Result |
|-------|--------|
| Zod validation on all mutations | PARTIAL (inventory PATCH uses raw json) |
| D1 queries use .bind() | PASS |
| JSON from D1 parsed with safeParseJson() | PARTIAL (engine banner.ts uses bare JSON.parse) |
| Multi-step mutations use db.batch() | PARTIAL (register uses sequential execute) |
| Idempotency keys inside batch | PASS |
| RNG uses secureRandom() | PASS |
| Error responses don't leak SQL | PASS |
| Routes have authGuard | PASS |
| Queries scope to userId from JWT | PASS |
| CORS environment-configured | PARTIAL (falls back to allowed[0]) |

## Recommendations
1. **Priority 1** — Fix the 3 Critical bugs (banner dates, banner rates, shop schema)
2. **Priority 2** — Fix High bugs atomically (register, daily login pull_ticket)
3. **Priority 3** — Add worker route integration tests
4. **Priority 4** — Clean up dead code (mock-data.ts, r2.ts)
5. **Coordinate** daily login fixes — pull_ticket has two overlapping bugs
