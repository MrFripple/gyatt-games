# Infrastructure Migration Council Report

**Date:** 2026-02-14
**Participants:** CTO, Backend Architect, Platform Engineer, Database Specialist, Game Systems Engineer, Cost Analyst

---

## Executive Summary

After a thorough analysis of the Zombie Gacha codebase -- reading every route file, the full database schema, the engine package, the security model, the mobile app, and researching how similar games handle infrastructure -- this council has reached a clear and somewhat contrarian conclusion: **do not migrate.**

The current Cloudflare Workers + D1 + R2 stack is not a toy prototype that needs to be "upgraded" to a "real" backend. It is a well-architected, production-grade system with atomic transactions, cryptographic RNG, proper idempotency, HMAC asset protection, rate limiting, and Zod validation on every endpoint. The pull system's `env.DB.batch()` pattern gives stronger atomicity guarantees than most PostgreSQL setups that rely on application-level transaction management. The pure-function engine architecture (`packages/engine/`) means the compute layer is already database-agnostic.

**The recommendation is: stay on Cloudflare, optimize what you have, and plan a migration trigger based on specific, measurable thresholds rather than anxiety about scale you do not yet have.** If and when you hit D1's 10GB ceiling or need features D1 cannot provide (real-time WebSockets for PvP, complex analytical queries for admin dashboards), the migration path is surgical and well-defined, not a full rewrite.

Kubernetes is firmly rejected. PostgreSQL is acknowledged as the superior database for the features in PLAN.md that are not yet built (guilds, PvP leaderboards, event analytics), but the cost of migrating now -- in dev-weeks, operational complexity, and opportunity cost -- far exceeds the benefit for a game with zero users.

---

## Phase 1: Current State Assessment

### Database Schema Analysis

**File:** `zombie/worker/src/db/schema.sql` (175 lines)

The schema contains 11 tables with well-designed relationships:

| Table | Purpose | Access Pattern |
|-------|---------|---------------|
| `users` | Player accounts + currency balances | Read-heavy (every authed request), write on pull/login |
| `characters` | Character definitions (seeded from theme) | Read-only after seed, high-frequency reads |
| `banners` | Time-gated pull pools | Read-mostly, admin-write |
| `pulls` | Append-only audit trail | Write on pull, paginated read for history |
| `inventory` | User's character collection | Write on pull (UPSERT), read for collection screen |
| `pity_counters` | Per-user per-banner pity tracking | Read-modify-write on every pull (critical path) |
| `transactions` | Currency audit trail | Append-only, occasional read for stats |
| `daily_rewards` | Static reward schedule | Read-only |
| `idempotency_keys` | Duplicate pull prevention | Write-per-pull, TTL cleanup |
| `refresh_tokens` | JWT rotation | Write on login/refresh, read on auth |
| `rate_limits` | Sliding window counters | High-frequency read-write |
| `purchase_receipts` | IAP deduplication | Write on purchase, read for dupe-check |

**Additional audio tables** (`character_audio`, `character_audio_versions`) extend the schema for voice/SFX metadata.

**Key schema characteristics:**
- UUIDs for all IDs (no auto-increment) -- good for distributed scenarios
- TEXT dates in ISO 8601 -- SQLite limitation, but consistent
- JSON stored as TEXT with `safeParseJson()` -- defensive parsing throughout
- CHECK constraints on currency columns (`free_currency >= 0`) serve as concurrency guards
- 9 indexes covering the main access patterns

**Data growth model at scale:**
- 100k DAU, average 5 pulls/day = 500k pull rows/day, 15M/month
- Inventory grows slower (UPSERT deduplicates)
- Transactions match pulls 1:1 plus daily logins
- At 100k DAU: ~200M pull rows/year, ~200M transaction rows/year
- Estimated storage: ~50GB/year at 100k DAU (exceeds D1's 10GB per-database limit)

### Route Architecture Analysis

**9 route files** in `zombie/worker/src/routes/`:

1. **`pull.ts` (513 lines)** -- The critical path. Executes the full pull resolution:
   - 6 pre-batch SELECT queries (banner, idempotency cache, user balance, pity, character pool, owned inventory)
   - 1 atomic D1 batch with 5+ statements (idempotency claim, currency deduct, transaction log, N pull records, N inventory upserts, pity update)
   - CHECK constraint catches concurrent double-spends
   - UNIQUE constraint catches concurrent duplicate idempotency keys
   - Opportunistic idempotency key cleanup on every pull

2. **`auth.ts` (178 lines)** -- Register/login/refresh with PBKDF2 hashing, atomic token rotation via `db.batch()`.

3. **`banner.ts` (155 lines)** -- Read-heavy, batch-fetches featured characters and pity counters.

4. **`inventory.ts` (245 lines)** -- Paginated collection with JOINs, rarity filtering, multi-column sorting.

5. **`character.ts` (168 lines)** -- Gallery/codex with LEFT JOIN for ownership status, multi-filter search.

6. **`shop.ts` (388 lines)** -- RevenueCat IAP validation, atomic receipt-claim + currency-credit batch.

7. **`user.ts` (264 lines)** -- Profile, daily login (atomic streak + credit batch), stats with 5 parallel aggregation queries.

8. **`rates.ts` (71 lines)** -- Public rate disclosure (no auth, legal requirement).

9. **`audio.ts` (228 lines)** -- Character audio manifests and clip metadata.

### Engine Architecture

**`packages/engine/src/`** contains pure functions with zero I/O:
- `pull.ts` -- `resolvePull()` is the core algorithm (pity, 50/50, character selection)
- `pity.ts` -- `getAdjustedRates()` for soft/hard pity escalation
- `rarity.ts` -- `rollRarity()` and `selectCharacter()` with required `rng` parameter
- `currency.ts` -- `calculatePullCost()` and `canAfford()`
- `daily-login.ts` -- `isAlreadyClaimed()`, `calculateStreak()`, `getRewardDay()`

**This is the single most migration-friendly aspect of the architecture.** The engine package has zero coupling to D1, Cloudflare, or any specific database. It takes data in, computes results, and returns them. Any database migration only touches `worker/src/routes/` and `worker/src/lib/db.ts`.

### Security Model

**`zombie/SECURITY.md`** documents 8 found-and-fixed vulnerabilities:
1. Insecure randomness (Math.random replaced with crypto.getRandomValues)
2. Idempotency key race condition (key claim moved inside atomic batch)
3. Unsafe JSON.parse (replaced with safeParseJson throughout)
4. Non-atomic token rotation (batched)
5. CORS wildcard (environment-configured)
6. Missing input validation (Zod on every endpoint)
7. Error information leakage (generic responses in production)
8. Open R2 asset serving (HMAC tokens added)

**Security invariants that must survive any migration:**
- `crypto.getRandomValues()` -- available on all modern platforms
- Atomic transactions for currency operations -- requires DB-level support
- CHECK constraints as concurrency guards -- Postgres has these, DynamoDB does not
- Idempotency keys claimed inside transactions -- Postgres supports this, DynamoDB requires careful design
- HMAC asset tokens -- platform-agnostic, just needs HMAC-SHA256

### Infrastructure Configuration

**`zombie/worker/wrangler.toml`** defines:
- Dev and production environments with separate D1 databases and R2 buckets
- Secrets managed via `wrangler secret put`
- Module rules for .sql file imports
- Compatibility date: 2025-01-01

### Strengths of Current Architecture

1. **True atomicity** via `env.DB.batch()` -- single SQLite transaction, serialized execution
2. **Zero egress costs** on R2 -- critical for an image-heavy game
3. **Edge deployment** -- sub-50ms cold starts, global distribution
4. **Simple operational model** -- `wrangler deploy` is the entire deployment pipeline
5. **Pure engine separation** -- game logic is database-agnostic
6. **Comprehensive security** -- 8 vulnerability classes already addressed
7. **Cost** -- estimated ~$40/month at launch

### Weaknesses and Limitations

1. **D1 is 10GB per database** -- the pulls and transactions tables will outgrow this at scale
2. **No native WebSocket support** -- Workers do support WebSockets via Durable Objects, but it adds complexity
3. **No complex SQL** -- no CTEs, window functions, or stored procedures in D1 (SQLite subset)
4. **Single-region writes** -- D1 is not multi-master; writes go to a single location
5. **Limited observability** -- Workers analytics are basic; no APM, no distributed tracing
6. **No relational joins across databases** -- if you shard D1, you lose JOINs
7. **Vendor lock-in** -- D1 API, R2 bindings, Workers runtime are Cloudflare-specific

---

## Phase 2: Market Research

### What Databases Do Successful Gacha Games Use?

Based on research into the technical infrastructure of major gacha games:

- **Genshin Impact (miHoYo/HoYoverse):** Uses MongoDB for account/player data based on private server analysis. Separate services for different subsystems. Massive engineering team (tens of backend engineers).
- **Most Chinese/Korean gacha studios:** Tend toward MySQL/MariaDB or custom solutions at scale, with Redis for caching and session management.
- **Industry pattern:** Polyglot persistence -- different databases for different workloads (relational for economy/transactions, document stores for player profiles, Redis for caching/leaderboards, time-series for analytics).

**Key insight:** These games have 50-500 backend engineers. A 4-person team cannot and should not replicate their infrastructure. The question is not "what does Genshin use?" but "what can a 4-person team operate reliably?"

### SQLite at the Edge: Is D1 Actually Fine?

The SQLite-at-the-edge movement has gained significant traction:
- **Turso (libSQL):** Fork of SQLite with client/server protocol, replication, and extensions. Production-ready, fully backwards compatible with SQLite.
- **Cloudflare D1:** 10GB per database, 50,000 databases per account, reads at the edge.
- **LiteFS (Fly.io):** SQLite replication for containers.

D1's pricing is aggressive: $0.001/million rows read, $1.00/million rows written, $0.75/GB/month storage. The $5/month Workers plan includes 25 billion row reads.

**D1's actual limits (paid plan):**
- 10GB per database (up from 2GB in 2023)
- 50,000 databases per account
- Unlimited rows per table (constrained by storage)
- Batch size: 100 statements per batch (current codebase's largest batch is ~25 statements for a 10-pull)

### Kubernetes vs. Alternatives for a 4-Person Team

| Platform | Ops Burden | Cost at Launch | Cost at 100k DAU | K8s Knowledge Required |
|----------|-----------|---------------|-------------------|----------------------|
| **K8s (self-managed)** | Very High | $70-150/mo (control plane + nodes) | $500-2000/mo | Deep |
| **K8s (managed: EKS/GKE)** | High | $73/mo (just control plane) | $500-2000/mo | Moderate |
| **Cloud Run (GCP)** | Low | $0-5/mo (scale to zero) | $50-200/mo | None |
| **ECS Fargate (AWS)** | Medium | $10-30/mo | $100-500/mo | None |
| **Fly.io** | Low-Medium | $5-15/mo | $50-200/mo | None |
| **Cloudflare Workers** | Very Low | $5/mo | $15-50/mo | None |

**The verdict on Kubernetes is clear: it is a complexity bomb for a 4-person team with no dedicated DevOps.** EKS alone costs $73/month for the control plane before a single container runs. The operational overhead -- pod scheduling, node scaling, ingress controllers, cert management, monitoring, log aggregation -- would consume 20-40 hours/month of engineer time.

### Infrastructure as Code Options

| Tool | Best For | Language | Multi-Cloud | Serverless DX |
|------|---------|---------|-------------|--------------|
| **Terraform** | Multi-cloud, mature ecosystem | HCL | Yes | Moderate |
| **Pulumi** | Developers who want real code | TS/Python/Go | Yes | Good |
| **AWS CDK** | AWS-only shops | TS/Python | No (AWS only) | Good |
| **SST (v3)** | Full-stack serverless on AWS | TypeScript | No (AWS only) | Excellent |
| **Wrangler** | Cloudflare Workers | TOML + CLI | No (CF only) | Built-in |

For the current Cloudflare stack, `wrangler.toml` IS the IaC. It is declarative, version-controlled, and handles D1/R2/secrets bindings. Adding Terraform or Pulumi on top of this would be over-engineering.

If migrating to AWS, SST v3 (which now uses Pulumi under the hood) would be the best fit for this team -- TypeScript-native, excellent local development experience, opinionated about serverless.

---

## Phase 3: Stakeholder Analyses

---

### CTO Analysis

**Perspective:** Business-technical alignment, team capacity, time-to-market, strategic risk

#### Risk Assessment: Current Stack

| Risk | Severity | Timeline | Mitigation |
|------|---------|----------|-----------|
| D1 hits 10GB limit | Medium | 6-18 months after 10k+ DAU | Shard by table, archive old data, or migrate DB only |
| No WebSocket support needed | Low (now), Medium (later) | When PvP/guilds ship | Durable Objects or separate real-time service |
| Cloudflare vendor lock-in | Low-Medium | Ongoing | Engine is pure; only routes + db.ts are CF-specific |
| D1 reliability concerns | Low | Ongoing | D1 is GA with SLA; Cloudflare's infrastructure is battle-tested |
| Missing observability | Medium | At launch | PostHog for business metrics; Workers analytics for errors |

#### Risk Assessment: Migration to K8s + Postgres

| Risk | Severity | Impact |
|------|---------|--------|
| Migration consumes 4-8 dev-weeks | High | Delays launch by 1-2 months |
| Operational overhead for 4-person team | High | 20-40 hrs/mo on infra instead of features |
| Introduces new failure modes (connection pooling, container OOM, pod scheduling) | High | More ways to break in production |
| Higher baseline cost ($150-500/mo vs $40/mo) | Medium | Burns runway faster pre-revenue |
| Learning curve for K8s/Terraform | High | Team knows Cloudflare, not AWS/GCP |

#### Recommendation on Timing

**Do not migrate now.** The current stack handles the launch phase (0-10k DAU) comfortably. The game has zero users. Spending 4-8 dev-weeks on infrastructure migration is pure opportunity cost -- those weeks should go toward shipping the features in PLAN.md that drive revenue (monthly pass, limited banners, events).

**Migrate when one of these triggers fires:**
1. D1 database approaches 8GB (measurable, not speculative)
2. PvP/guild features require real-time state that Durable Objects cannot handle
3. Revenue exceeds $5k/month and you need analytics that D1's SQL subset cannot support
4. Team grows to 8+ people and you can afford a dedicated DevOps role

#### Team Capacity Analysis

The 4-person team is split:
- Person 1+2: Backend (worker + engine)
- Person 3: Mobile UI
- Person 4: Content pipeline + art

A migration would require Person 1+2 to stop all feature work for 4+ weeks. Person 3 would be partially blocked (API contract changes). Person 4 is unaffected. **Net effect: 50-75% of the team is blocked on infrastructure instead of product.**

#### Vendor Lock-in Assessment

The codebase has a clean separation between CF-specific and portable code:

| Component | CF-Specific | Portable |
|-----------|------------|----------|
| Engine package | No | 100% portable (pure functions) |
| API types | No | 100% portable (TypeScript interfaces) |
| Route handlers | Partially (Hono + D1 API) | Hono runs anywhere; SQL queries are standard |
| Database queries | Yes (D1 batch API) | Standard SQL; `db.batch()` maps to transactions |
| R2 asset serving | Yes (R2 binding) | S3-compatible API; minor code change |
| Auth (JWT/PBKDF2) | No (Web Crypto API) | Standard Web Crypto, works on Node.js/Deno/Bun |
| Mobile app | No | Zero backend coupling; talks to HTTP API |

**Blast radius of a full migration:** Change `worker/src/lib/db.ts` (database helpers), update `worker/src/routes/*.ts` (replace `env.DB.batch()` with PostgreSQL transactions), swap R2 bindings for S3 SDK, redeploy. Engine package and mobile app are untouched.

---

### Backend Architect Analysis

**Perspective:** System design, API patterns, service boundaries, data flow

#### Data Access Pattern Analysis

| Operation | Pattern | Frequency | Consistency Need |
|-----------|---------|-----------|-----------------|
| Execute pull | Write-heavy (6 reads + N writes in batch) | Bursty (10-pull = 25+ statements) | CRITICAL -- atomic or data corruption |
| View inventory | Read (JOIN + paginate) | High | Eventual OK |
| View banners | Read (multi-table JOIN) | High | Eventual OK |
| Daily login | Read-modify-write (streak + credit) | 1x/day/user | Strong (idempotent via date check) |
| Purchase | Write (receipt claim + credit) | Rare | CRITICAL -- atomic or double-credit |
| Pull history | Read (JOIN + paginate) | Medium | Eventual OK |
| Character gallery | Read (LEFT JOIN for ownership) | Medium | Eventual OK |
| User profile/stats | Read (5 parallel aggregations) | Medium | Eventual OK |

**Key insight:** Only 2 operations require strong consistency and atomicity (pulls and purchases). Everything else can tolerate eventual consistency. This is a favorable pattern for the current stack and for any future stack.

#### Architecture Comparison

**Option A: Current (Cloudflare Workers + D1 + R2)**

```
Mobile App
    |
    v
[Cloudflare Edge Network] ---- global, auto-scaled
    |
    v
[Worker (Hono)] --- single service, all routes
    |          \
    v           v
  [D1]       [R2]
 (SQLite)   (Assets)
```

Strengths: Simple, cheap, globally distributed reads, zero ops.
Weaknesses: 10GB DB limit, single-region writes, limited SQL.

**Option B: AWS -- Serverless (Lambda + RDS/Aurora Serverless + S3)**

```
Mobile App
    |
    v
[API Gateway / CloudFront]
    |
    v
[Lambda Functions (Hono)] --- same code, different runtime
    |          \
    v           v
[Aurora Serverless v2]  [S3 + CloudFront]
   (PostgreSQL)          (Assets + CDN)
```

Strengths: Full PostgreSQL, auto-scaling, rich ecosystem.
Weaknesses: Cold starts (Lambda), connection pooling headaches (Lambda + RDS), higher cost, more moving parts, egress costs.

**Option C: AWS -- Containers (ECS Fargate + RDS + S3)**

```
Mobile App
    |
    v
[ALB + CloudFront]
    |
    v
[ECS Fargate] --- containerized Hono app
    |          \
    v           v
[RDS PostgreSQL]  [S3 + CloudFront]
   (managed)       (Assets + CDN)
```

Strengths: No cold starts, persistent connections, full PostgreSQL.
Weaknesses: Higher baseline cost ($50+/mo minimum), ALB cost, container management, more complex deployment.

**Option D: Kubernetes (EKS + RDS + S3)**

```
Mobile App
    |
    v
[ALB + CloudFront]
    |
    v
[EKS Cluster]
  [Pod: API]  [Pod: API]  [Pod: API]
    |          \
    v           v
[RDS PostgreSQL]  [S3 + CloudFront]
```

Strengths: Full orchestration, scaling policies, service mesh capability.
Weaknesses: $73/mo control plane alone, massive ops burden, overkill for this workload.

#### Multi-Theme Vision

The PLAN.md describes a multi-theme model where the engine is reused with different themes (zombie, dating sim, etc.). How does each option handle this?

| Strategy | D1 (Current) | PostgreSQL | DynamoDB |
|----------|-------------|-----------|----------|
| Separate DB per theme | Yes (50k DBs/account) | Yes (separate RDS instances) | Yes (separate tables) |
| Same DB, theme_id column | Yes (current approach) | Yes (with proper indexing) | Yes (partition key design) |
| Shared engine, separate workers | Yes (Workers per theme) | Yes (Lambda/container per theme) | Yes |

**The current approach already handles this.** `characters.theme_id` and `banners.theme_id` partition content within a single database. At scale, you can split into separate D1 databases per theme without changing the engine.

#### Migration Path Assessment

The engine's pure-function architecture makes migration surgical:

1. **Only `worker/src/lib/db.ts` needs rewriting** -- swap D1 API for `pg` (node-postgres) or Drizzle/Prisma
2. **Route files need batch() replaced with transactions** -- `env.DB.batch([...])` becomes `db.transaction(async (tx) => { ... })`
3. **SQL is 95% portable** -- D1 uses SQLite syntax, but the queries in this codebase use standard SQL (parameterized queries, JOINs, aggregations). The main differences: `datetime('now')` becomes `NOW()`, `INTEGER for booleans` becomes `BOOLEAN`.
4. **R2 to S3** -- API is S3-compatible; change the SDK import and bucket configuration
5. **Hono runs everywhere** -- Hono has adapters for Node.js, Deno, Bun, Lambda, and more

**Estimated migration effort:** 2-3 dev-weeks for database + deployment pipeline. Zero changes to engine or mobile app.

---

### Platform Engineer Analysis

**Perspective:** Deployment, observability, IaC, CI/CD, operational overhead

#### IaC Tool Comparison

| Dimension | Wrangler (Current) | Terraform | Pulumi | SST v3 |
|-----------|-------------------|-----------|--------|--------|
| Language | TOML + CLI | HCL | TypeScript | TypeScript |
| Learning curve | Very Low | Medium | Medium | Low |
| Cloudflare support | Native | Via provider | Via provider | No |
| AWS support | No | Native | Native | Native |
| Local dev experience | `wrangler dev` (excellent) | None | None | `sst dev` (excellent) |
| State management | Cloudflare manages | Remote state (S3/Cloud) | Remote state (Pulumi Cloud) | Remote state (Pulumi Cloud) |
| Cost | Free | Free (OSS) | Free tier | Free (OSS) |

**Current state: Wrangler IS the IaC.** `wrangler.toml` declares databases, buckets, secrets, environments. `wrangler deploy` is the entire CI/CD pipeline. This is not a gap -- it is working as designed.

**If migrating to AWS:** SST v3 is the clear winner for this team. It is TypeScript-native (matching the codebase), has excellent local development (`sst dev` provides live Lambda debugging), and is specifically designed for serverless applications. It uses Pulumi under the hood, giving escape hatches for complex infrastructure.

#### Operational Complexity Score

| Stack | Complexity (1-10) | Why |
|-------|--------------------|-----|
| CF Workers + D1 + R2 (current) | **2** | wrangler deploy, wrangler secret, done |
| Lambda + Aurora Serverless + S3 | **5** | VPC setup, security groups, connection pooling, IAM roles, CloudFront config |
| ECS Fargate + RDS + S3 | **6** | Container registry, task definitions, ALB config, auto-scaling, health checks |
| EKS + RDS + S3 | **9** | Everything above plus K8s manifests, helm charts, ingress controllers, pod policies, node groups |

#### CI/CD Pipeline Design

**Current (Cloudflare):**
```
git push → GitHub Actions → pnpm test → pnpm typecheck → wrangler deploy --env production
```
Total setup: ~20 lines of GitHub Actions YAML. Already sufficient.

**If migrating to AWS (SST):**
```
git push → GitHub Actions → pnpm test → pnpm typecheck → sst deploy --stage production
```
Similar simplicity, but requires initial AWS account setup, IAM configuration, and SST bootstrap.

#### Environments

| Concern | Current (CF) | AWS (SST) |
|---------|-------------|-----------|
| Dev | `wrangler dev --remote` (remote D1/R2) | `sst dev` (live Lambda) |
| Staging | `wrangler deploy --env dev` (shared dev) | `sst deploy --stage staging` |
| Production | `wrangler deploy --env production` | `sst deploy --stage production` |
| Secrets | `wrangler secret put` | SST Secrets / AWS SSM |
| Preview envs | Not built-in | `sst deploy --stage pr-123` (ephemeral) |

#### Observability Gap (Current Stack)

This is a real weakness. Current observability:
- Workers Analytics: basic request counts, error rates, CPU time
- `console.error()` in route catch blocks: logs to Workers dashboard
- No distributed tracing
- No APM (Application Performance Monitoring)
- No alerting

**Recommendation (without migrating):**
1. Add PostHog for business metrics (pull counts, conversion, retention) -- already planned
2. Add Sentry for error tracking (has a Cloudflare Workers SDK)
3. Use Workers Analytics Engine for custom metrics
4. Add Cloudflare Logpush to external log service (Datadog, Better Stack) if needed

This closes the observability gap for <$50/month without changing infrastructure.

---

### Database Specialist Analysis

**Perspective:** Query patterns, consistency, scaling strategies, data modeling

#### Top 5 Critical Operations: Database Comparison

**Operation 1: Execute Pull (the most critical operation)**

Current D1 implementation (from `worker/src/routes/pull.ts`):
```sql
-- Pre-batch reads (6 queries)
SELECT * FROM banners WHERE id = ? AND is_active = 1;
SELECT response_json FROM idempotency_keys WHERE key = ? AND user_id = ?;
SELECT free_currency, premium_currency FROM users WHERE id = ?;
SELECT * FROM pity_counters WHERE user_id = ? AND banner_id = ?;
SELECT * FROM characters WHERE theme_id = ?;
SELECT character_id FROM inventory WHERE user_id = ?;

-- Atomic batch (env.DB.batch())
INSERT INTO idempotency_keys ...;
UPDATE users SET free_currency = free_currency - ? WHERE id = ?;
INSERT INTO transactions ...;
INSERT INTO pulls ...;  -- per pull
INSERT INTO inventory ... ON CONFLICT(user_id, character_id) DO UPDATE SET quantity = quantity + 1;  -- per pull
INSERT OR REPLACE INTO pity_counters ...;
```

**PostgreSQL equivalent:**
```sql
BEGIN;
  INSERT INTO idempotency_keys ... ON CONFLICT DO NOTHING;
  -- Check if insert succeeded (row count)
  UPDATE users SET free_currency = free_currency - $1 WHERE id = $2 AND free_currency >= $1;
  -- Check if update affected 1 row (balance check)
  INSERT INTO transactions ...;
  INSERT INTO pulls ...;
  INSERT INTO inventory ... ON CONFLICT(user_id, character_id) DO UPDATE SET quantity = quantity + 1;
  INSERT INTO pity_counters ... ON CONFLICT(user_id, banner_id) DO UPDATE SET pull_count = $3, guaranteed = $4;
COMMIT;
```

**Analysis:** PostgreSQL handles this perfectly. The CHECK constraint pattern maps directly. `ON CONFLICT` works identically. The key difference is that PostgreSQL transactions are more powerful (SAVEPOINTS, row-level locking, advisory locks) but for this use case, D1's batch is sufficient.

**DynamoDB equivalent:**
```
TransactWriteItems:
  - Put: idempotency_keys (condition: attribute_not_exists)
  - Update: users (condition: free_currency >= cost)
  - Put: transactions
  - Put: pulls (x10)
  - Update: inventory (x10)
  - Put/Update: pity_counters
```

**Analysis:** DynamoDB transactions are limited to 100 items. A 10-pull generates ~25 operations -- within limits but half the budget for a single API call. The bigger problem: DynamoDB has no JOINs. Every "read inventory with character details" query becomes multiple round-trips or requires denormalization. The current codebase's extensive use of JOINs (inventory + characters, pulls + characters + banners, characters + inventory for ownership) makes DynamoDB a poor fit.

**Operation 2: View Inventory (paginated with JOINs)**

Current D1:
```sql
SELECT i.*, c.* FROM inventory i
JOIN characters c ON i.character_id = c.id
WHERE i.user_id = ? AND c.rarity = ?
ORDER BY (CASE c.rarity WHEN 'mythic' THEN 5 ... END) DESC
LIMIT ? OFFSET ?
```

PostgreSQL: Identical SQL, faster with proper indexing and query planner.
DynamoDB: Requires fetching inventory items, then batch-getting characters, then client-side filtering and sorting. 2-3 round-trips minimum.

**Operation 3: User Stats (5 parallel aggregations)**

Current D1:
```sql
-- All run in parallel via Promise.all()
SELECT COUNT(*), SUM(CASE WHEN rarity = 'legendary' THEN 1 ELSE 0 END) FROM pulls WHERE user_id = ?;
SELECT c.rarity, COUNT(DISTINCT i.character_id) FROM inventory i JOIN characters c ...;
SELECT rarity, COUNT(*) FROM characters WHERE theme_id IN (...);
SELECT pc.*, b.name FROM pity_counters pc JOIN banners b ...;
SELECT created_at FROM users WHERE id = ?;
```

PostgreSQL: These aggregation queries benefit from PostgreSQL's advanced query planner and parallel query execution. Performance would be better at scale.
DynamoDB: These aggregation queries are essentially impossible without maintaining pre-computed counters or using DynamoDB Streams + Lambda to maintain materialized views. This is a dealbreaker for the stats endpoint.

**Operation 4: Banner List (with featured characters and pity)**

Current D1: Multi-step query with IN clauses for batch character fetching and pity counter loading.
PostgreSQL: Same pattern, potentially faster with CTEs.
DynamoDB: Again, no JOINs. Multiple round-trips required.

**Operation 5: Daily Login (atomic streak + credit)**

Current D1:
```sql
-- Atomic batch
UPDATE users SET daily_login_streak = ?, free_currency = free_currency + ?, last_login_date = datetime('now') WHERE id = ?;
INSERT INTO transactions ...;
```

PostgreSQL: Direct equivalent with BEGIN/COMMIT.
DynamoDB: Single UpdateItem with ConditionExpression. Actually simpler than the relational approach for this specific operation.

#### Consistency Model Comparison

| Aspect | D1 (SQLite) | PostgreSQL | DynamoDB |
|--------|------------|-----------|----------|
| Transaction isolation | Serializable (SQLite default) | Read Committed (default), configurable | Serializable (TransactWriteItems) |
| Batch atomicity | `env.DB.batch()` = single transaction | `BEGIN/COMMIT` = single transaction | TransactWriteItems (25 item limit) |
| CHECK constraints | Yes (used for currency guards) | Yes (full support) | No (application-level only) |
| Foreign keys | Yes (PRAGMA foreign_keys=ON) | Yes (enforced by default) | No |
| Read consistency | Strong (single node) | Strong (same connection) | Eventually consistent (default), strongly consistent (2x cost) |

**Verdict:** PostgreSQL and D1 are roughly equivalent for this workload's consistency needs. DynamoDB falls short due to lack of JOINs, CHECK constraints, and the 25-item transaction limit (a 10-pull needs ~25 operations).

#### Schema Migration Plan: D1 to PostgreSQL

If migration becomes necessary, here is the translated schema:

```sql
-- PostgreSQL version (key differences noted)
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  username TEXT UNIQUE NOT NULL,
  email TEXT UNIQUE NOT NULL,
  password_hash TEXT NOT NULL,
  free_currency INTEGER DEFAULT 0 CHECK (free_currency >= 0),
  premium_currency INTEGER DEFAULT 0 CHECK (premium_currency >= 0),
  daily_login_streak INTEGER DEFAULT 0,
  last_login_date TIMESTAMPTZ,          -- native timestamp instead of TEXT
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Characters: TEXT dates → TIMESTAMPTZ, add JSONB for stats
CREATE TABLE characters (
  id UUID PRIMARY KEY,
  theme_id TEXT NOT NULL,
  name TEXT NOT NULL,
  rarity TEXT NOT NULL CHECK (rarity IN ('common','rare','epic','legendary','mythic')),
  description TEXT,
  art_url TEXT NOT NULL,
  art_alt_url TEXT,
  stats_json JSONB,                     -- JSONB instead of TEXT (enables indexing)
  element TEXT,
  class TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Banners: JSON TEXT → JSONB
CREATE TABLE banners (
  id UUID PRIMARY KEY,
  theme_id TEXT NOT NULL,
  name TEXT NOT NULL,
  type TEXT NOT NULL CHECK (type IN ('standard','featured','premium','beginner','limited','rerun')),
  description TEXT,
  featured_character_ids JSONB,         -- JSONB array
  starts_at TIMESTAMPTZ NOT NULL,
  ends_at TIMESTAMPTZ,
  cost_type TEXT NOT NULL CHECK (cost_type IN ('free','premium')),
  cost_per_pull INTEGER NOT NULL,
  cost_per_multi INTEGER NOT NULL,
  is_active BOOLEAN DEFAULT TRUE,       -- native boolean
  is_permanent BOOLEAN DEFAULT FALSE,
  rates_json JSONB,
  pity_json JSONB,
  max_multi_pulls INTEGER,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Pulls, inventory, pity_counters, transactions, etc.: same pattern
-- Replace INTEGER booleans with BOOLEAN
-- Replace TEXT dates with TIMESTAMPTZ
-- Replace TEXT JSON with JSONB
```

**Migration changes in code:**
- `worker/src/lib/db.ts`: Replace D1 API with `pg` (node-postgres) or Drizzle ORM
- `datetime('now')` → `NOW()`
- `INTEGER` booleans → `BOOLEAN` (or keep as INTEGER for minimal changes)
- `safeParseJson()` calls on JSONB columns can be simplified (PG returns parsed JSON)
- `INSERT OR REPLACE` → `INSERT ... ON CONFLICT ... DO UPDATE`
- `env.DB.batch()` → `db.transaction()`

**Estimated effort:** 40-60 hours of focused work to translate all routes.

#### Performance at Scale

| DAU | Pull Rows/Month | DB Size/Year | D1 Feasibility | PG Feasibility |
|-----|----------------|-------------|----------------|----------------|
| 1k | 150k | ~2GB | Comfortable | Overkill |
| 10k | 1.5M | ~5GB | Comfortable | Fine |
| 100k | 15M | ~50GB | **Exceeds 10GB limit** | Fine |
| 1M | 150M | ~500GB | Not feasible | Fine (with archival) |

**D1 hits its ceiling between 10k-100k DAU** depending on how aggressively users pull. This is the clearest migration trigger.

#### DynamoDB: Why It's Wrong for This Project

The owner mentioned DynamoDB as an option. After analyzing the codebase, it is a poor fit:

1. **JOIN-heavy queries:** 6 of 9 route files use SQL JOINs extensively. DynamoDB has no JOINs -- every join becomes multiple API calls or requires denormalizing data.
2. **Aggregation queries:** The stats endpoint runs 5 aggregation queries (COUNT, SUM, GROUP BY). DynamoDB cannot aggregate -- you must maintain counters separately or scan entire tables.
3. **CHECK constraints:** The currency system relies on `CHECK (free_currency >= 0)` as a concurrency guard inside atomic batches. DynamoDB has no CHECK constraints -- you'd need ConditionExpressions, which are less ergonomic and harder to reason about.
4. **Transaction limit:** DynamoDB TransactWriteItems supports 25 items maximum. A 10-pull generates ~25 operations. This leaves zero headroom for future features.
5. **Cost at scale:** DynamoDB on-demand pricing for write-heavy workloads (pulls) gets expensive fast. At 100k DAU with 5 pulls/day, write costs alone would be $150-300/month.

**DynamoDB is designed for key-value lookups and simple queries on single-table designs.** This codebase is a relational system with complex queries, joins, and aggregations. Forcing it into DynamoDB would require a complete data model redesign and significant code rewrite.

---

### Game Systems Engineer Analysis

**Perspective:** Game-specific requirements, real-time needs, player experience

#### Latency Budget: Pull Flow (End-to-End)

The pull must feel instant. Here is the latency breakdown:

```
Client tap "Pull" button
  |  [0ms] Start animation immediately (optimistic UX)
  |
  v
HTTP POST /api/pull
  |  [10-50ms] Network (edge-proxied, varies by region)
  |
  v
Worker cold start (if needed)
  |  [<5ms] Hono on Workers is <50KB, near-instant cold start
  |
  v
Pre-batch reads (6 queries)
  |  [5-20ms] D1 reads are edge-cached for the same region
  |
  v
Engine: resolvePull() x 10
  |  [<1ms] Pure computation, no I/O
  |
  v
D1 batch write (~25 statements)
  |  [10-30ms] Single SQLite transaction, serialized
  |
  v
HTTP response
  |  [10-50ms] Network return
  |
  v
Client receives results → play reveal animation
  |  [~2000ms] Animation plays while results are ready

TOTAL SERVER TIME: ~20-55ms
TOTAL E2E (including network): ~40-150ms
```

**This is well within the <200ms requirement.** The pull animation takes 2+ seconds, which masks any network latency. Even at 200ms E2E, the result arrives before the animation needs it.

**PostgreSQL comparison:**
- Aurora Serverless cold start: 25-100ms (database wake-up)
- Transaction with 25 statements: 5-15ms
- Network (not edge, single region): 30-100ms from distant users
- TOTAL: 60-215ms -- still acceptable, but higher variance

**DynamoDB comparison:**
- No cold start
- TransactWriteItems: 10-30ms
- Multiple reads (no JOINs): 30-60ms
- TOTAL: 50-140ms -- acceptable but more round-trips

#### Concurrency: 10,000 Simultaneous Pull Requests

Scenario: New limited banner drops, 10,000 players pull at the same time.

**D1 (current):**
- Workers auto-scale to handle 10k concurrent requests
- D1 writes are serialized within a single database instance
- Each pull batch takes ~20ms of DB time
- 10k sequential batches = 200 seconds if fully serialized
- In practice, D1 has internal connection pooling and batching
- Expected: some requests queue, latency spikes to 200-500ms during the burst, then normalizes
- **Risk:** D1 is not designed for this level of write concurrency. Real bottleneck is SQLite's single-writer model.

**PostgreSQL (RDS):**
- Connection pooling via PgBouncer handles thousands of concurrent connections
- Row-level locking (not table-level like SQLite)
- Multiple transactions can execute truly in parallel
- Expected: 10k pulls complete in seconds with proper indexing
- **Clear winner for write concurrency.**

**This is the strongest argument for eventual PostgreSQL migration** -- not for the current game, but for the game described in PLAN.md with guild battles, PvP arenas, and events.

#### Real-Time Feature Assessment

Features in PLAN.md that need real-time capabilities:

| Feature | Real-Time Need | Protocol | Current Support |
|---------|---------------|----------|----------------|
| Pull results | No (request-response) | HTTP | Supported |
| Banner countdown timer | No (client-side timer) | N/A | Supported |
| PvP Arena | Yes (turn updates) | WebSocket or SSE | **Not supported without Durable Objects** |
| Guild chat/events | Yes (message stream) | WebSocket | **Not supported without Durable Objects** |
| Live event notifications | Maybe (push) | Push notification | Use FCM/APNs instead |
| Leaderboards | No (polling, 30s refresh) | HTTP | Supported |

**Key insight:** The features that require real-time are not yet built. When they are, Cloudflare Durable Objects provide a WebSocket-capable solution within the same platform. Alternatively, a small standalone WebSocket service (on Fly.io or as a separate Worker) can be added without migrating the entire backend.

#### RNG Across Platforms

`crypto.getRandomValues()` is available on:
- Cloudflare Workers (current)
- Node.js (for Lambda/containers)
- Deno and Bun
- All modern browsers

The engine's required `rng: () => number` parameter with no default ensures this is always explicitly provided. **No migration risk here.**

#### CDN and Asset Delivery

| Aspect | R2 (Current) | S3 + CloudFront | S3 + Cloudflare CDN |
|--------|-------------|----------------|---------------------|
| Egress cost | **$0** | $0.085/GB | $0 (if using CF CDN) |
| Global PoPs | 300+ | 400+ | 300+ |
| HMAC token validation | At Worker (edge) | At Lambda@Edge or CloudFront Function | At Worker (edge) |
| Art delivery latency | <10ms (edge cached) | <10ms (edge cached) | <10ms (edge cached) |

**R2's zero egress is a significant advantage.** At 100k DAU with character art downloads, egress could be 1-5TB/month. On CloudFront, that is $85-425/month. On R2, it is $0.

**Recommendation: Even if you migrate compute and database away from Cloudflare, keep R2 for asset storage.** The S3-compatible API means you can access R2 from any platform.

---

### Cost Analyst Analysis

**Perspective:** Total cost of ownership, scaling economics, budget planning

#### Cost Comparison Table

All costs are monthly. Engineer time valued at $80/hour.

| Component | Launch (0 DAU) | 1k DAU | 10k DAU | 100k DAU | 1M DAU |
|-----------|---------------|--------|---------|----------|--------|
| **Option A: Cloudflare (current)** |
| Workers ($5 plan) | $5 | $5 | $5 | $10-15 | $50-100 |
| D1 (storage + reads/writes) | $0 (free tier) | $2 | $10 | $50-100 | **LIMIT HIT** |
| R2 (storage + zero egress) | $0 | $1 | $5 | $15-30 | $50-100 |
| Ops engineer-hours | 2 hrs ($160) | 2 hrs ($160) | 4 hrs ($320) | 8 hrs ($640) | N/A |
| **TOTAL** | **$165** | **$168** | **$340** | **$715-785** | **N/A (must migrate)** |
| | | | | | |
| **Option B: AWS Lambda + Aurora Serverless + S3** |
| Lambda | $0 | $5 | $20 | $100 | $500 |
| Aurora Serverless v2 (0.5-8 ACU) | $43 (min 0.5 ACU) | $43 | $80 | $200 | $800 |
| S3 storage | $1 | $2 | $5 | $15 | $50 |
| CloudFront egress | $0 | $10 | $50 | $250 | $1500 |
| NAT Gateway (if in VPC) | $32 | $32 | $32 | $32 | $32 |
| Ops engineer-hours | 8 hrs ($640) | 8 hrs ($640) | 10 hrs ($800) | 15 hrs ($1200) | 20 hrs ($1600) |
| **TOTAL** | **$716** | **$732** | **$987** | **$1797** | **$4482** |
| | | | | | |
| **Option C: ECS Fargate + RDS + S3** |
| Fargate (2 tasks, 0.5 vCPU) | $30 | $30 | $60 | $200 | $500 |
| RDS PostgreSQL (db.t3.small) | $25 | $25 | $25 | $100 (db.r5.large) | $400 |
| S3 + CloudFront | $1 | $12 | $55 | $265 | $1550 |
| ALB | $16 | $18 | $25 | $50 | $100 |
| Ops engineer-hours | 10 hrs ($800) | 10 hrs ($800) | 12 hrs ($960) | 16 hrs ($1280) | 20 hrs ($1600) |
| **TOTAL** | **$872** | **$885** | **$1125** | **$1895** | **$4150** |
| | | | | | |
| **Option D: EKS + RDS + S3** |
| EKS control plane | $73 | $73 | $73 | $73 | $73 |
| EC2 nodes (2x t3.medium) | $60 | $60 | $120 | $400 | $1200 |
| RDS PostgreSQL | $25 | $25 | $25 | $100 | $400 |
| S3 + CloudFront | $1 | $12 | $55 | $265 | $1550 |
| ALB | $16 | $18 | $25 | $50 | $100 |
| Ops engineer-hours | 20 hrs ($1600) | 20 hrs ($1600) | 25 hrs ($2000) | 30 hrs ($2400) | 35 hrs ($2800) |
| **TOTAL** | **$1775** | **$1788** | **$2298** | **$3288** | **$6123** |

#### Key Observations

1. **Cloudflare is 4-10x cheaper than AWS at every scale point below the D1 limit.** At 10k DAU, Cloudflare costs ~$340/month (including engineer time) vs $987+ for any AWS option.

2. **The hidden cost is engineer time.** K8s costs $1600/month in engineer time alone (20 hrs at $80/hr) before a single user connects. For a 4-person team, that is 12.5% of one person's full-time capacity spent on infrastructure.

3. **CloudFront egress is the AWS wildcard.** An image-heavy gacha game serving character art at scale can easily generate 1-5TB/month of egress. At $0.085/GB, that is $85-425/month. R2's zero egress eliminates this entirely.

4. **Aurora Serverless v2 has a $43/month floor.** Even at zero load, 0.5 ACU minimum costs ~$43/month. This is more than the entire Cloudflare stack.

5. **Kubernetes is never the right answer for this team.** Even at 1M DAU, EKS costs $6123/month vs $4150 for ECS or $4482 for Lambda. The $1000-2000 premium buys orchestration features this game does not need.

#### Break-Even Analysis

At what scale does each AWS option become cheaper than Cloudflare?

**Answer: Never.** Cloudflare is cheaper at every scale point where D1 is feasible (up to ~50k DAU). The question is not "when does AWS become cheaper" but "when does D1 stop working" -- and the answer is when the database exceeds 10GB.

**When D1 stops working:**
- Conservative estimate (active game, moderate engagement): ~50k DAU
- Aggressive estimate (whale-heavy, high pull frequency): ~20k DAU
- With data archival (move old pulls/transactions to cold storage): ~100k+ DAU

#### Revenue-to-Infra Ratio

Industry standard for mobile games: infrastructure should be 5-15% of revenue.

| DAU | Estimated Monthly Revenue | Cloudflare Cost | % of Revenue | AWS Lambda+Aurora Cost | % of Revenue |
|-----|--------------------------|----------------|-------------|----------------------|-------------|
| 1k | $500-2000 | $168 | 8-34% | $732 | 37-146% |
| 10k | $5k-20k | $340 | 2-7% | $987 | 5-20% |
| 100k | $50k-200k | N/A (limit) | N/A | $1797 | 1-4% |

**At the revenue levels where AWS becomes affordable (10k+ DAU, $5k+/month revenue), Cloudflare is still cheaper.** The migration makes financial sense only when D1 cannot handle the data volume, not when AWS becomes cost-competitive.

#### Scaling Cliffs

| Platform | Cliff | Cost Jump |
|----------|-------|-----------|
| D1 | 10GB per database | Must migrate or shard |
| Aurora Serverless | ACU scaling (0.5 to 1.0 ACU) | $43 to $86/month |
| RDS | Instance upgrade (t3.small to r5.large) | $25 to $100/month |
| Lambda | Provisioned concurrency needed | $0 to $50+/month |
| CloudFront | Egress beyond free tier | $0 to $85+/GB |
| EKS | Node group scaling | $60 to $120+ (adding nodes) |

---

## Phase 4: Council Deliberation

### Points of Agreement

All 6 stakeholders agree on:

1. **Kubernetes is rejected.** It adds massive operational complexity with no benefit for a 4-person team running a monolithic API. The cost premium ($1500-2000/month in engineer time alone) is unjustifiable at any scale this game will see in the next 2 years.

2. **DynamoDB is rejected.** The codebase's extensive use of SQL JOINs, aggregation queries, CHECK constraints, and the 25-item transaction limit make it a fundamentally poor fit. Migrating to DynamoDB would require a complete data model redesign.

3. **The current stack is good for launch and the first 6-12 months.** At 0-10k DAU, Cloudflare is cheaper, simpler, and more reliable than any alternative.

4. **The engine's pure-function architecture is excellent.** It makes future migration surgical. Protect this separation.

5. **R2 should be kept regardless of any other migration.** Zero egress is too valuable for an image-heavy game.

6. **PostgreSQL is the right long-term database.** When D1 hits its limits, PostgreSQL is the natural successor -- not DynamoDB, not MySQL, not MongoDB.

### Points of Contention

**Contention 1: When to plan the migration**

- **CTO:** "Don't plan it until a trigger fires. Premature optimization of infrastructure is a startup killer."
- **Backend Architect:** "Have the migration plan documented and the database adapter layer clearly abstracted. Planning is free; executing is expensive."
- **Database Specialist:** "Start a data archival strategy now. If you periodically archive old pulls/transactions to a cold storage D1 database, you can stretch D1 to 100k+ DAU."

**Resolution:** The Backend Architect wins. Document the plan (this report IS the plan), ensure `db.ts` stays as the single database abstraction, but do not execute until a trigger fires. The Database Specialist's archival suggestion is adopted as an optimization to extend D1's runway.

**Contention 2: Which AWS compute platform if migration happens**

- **Platform Engineer:** "Lambda is the closest to Workers -- serverless, auto-scaling, pay-per-use. The cold start problem is real but manageable with provisioned concurrency."
- **Game Engineer:** "ECS Fargate gives persistent connections and no cold starts. For a game where latency matters, this is worth the higher baseline cost."
- **Cost Analyst:** "Lambda is $250/month cheaper than Fargate at 100k DAU. That matters for a small company."

**Resolution:** Lambda wins for the initial migration, with Fargate as the fallback if cold starts prove problematic for the pull endpoint. The pull animation's 2-second duration masks most cold start latency.

**Contention 3: Observability gap**

- **Platform Engineer:** "The lack of APM and distributed tracing is a real problem for debugging production issues."
- **CTO:** "We have zero users. Adding Datadog now costs $23/host/month for a game that makes no money."

**Resolution:** Add Sentry (free tier: 5k errors/month) and PostHog (free tier: 1M events/month) now. Defer Datadog/New Relic until revenue supports it.

### Dealbreakers

| Option | Dealbreaker | Why |
|--------|------------|-----|
| Kubernetes (any) | 4-person team cannot operate it | 20-40 hrs/month ops overhead, no dedicated DevOps |
| DynamoDB | No JOINs, no CHECK constraints | Would require complete data model redesign |
| Self-hosted PostgreSQL | Ops burden too high | Backups, patching, scaling, monitoring -- all manual |
| Stay on Cloudflare forever | D1 10GB limit | Will hit at 20k-50k DAU depending on engagement |

### The Elephant in the Room

**Is migration even necessary right now?**

No. The game has zero users. The codebase is well-architected for its current platform. Every hour spent on infrastructure migration is an hour not spent on:
- The PvP arena system (described in PLAN.md, not yet built)
- Guild features (described in PLAN.md, not yet built)
- The second theme reskin (the core business model)
- The monthly pass feature (recurring revenue)
- Marketing and user acquisition

The biggest risk to this project is not infrastructure -- it is running out of money before finding product-market fit. The $40/month Cloudflare stack supports that search. A $700+/month AWS stack reduces runway.

---

## Phase 5: Final Recommendation

### Recommended Stack

**Now (launch through ~20k DAU):**

| Layer | Technology | Why |
|-------|-----------|-----|
| Compute | Cloudflare Workers (Hono) | Already built, $5/month, global edge, near-zero ops |
| Database | Cloudflare D1 (SQLite) | Already built, atomic transactions working, adequate for launch scale |
| Assets/CDN | Cloudflare R2 | Zero egress, already built, keep permanently |
| Auth | Custom JWT (HS256, PBKDF2) | Already built, secure, platform-portable |
| Payments | RevenueCat | Already integrated, free until revenue |
| Error tracking | Add Sentry (Workers SDK) | Free tier, catches production errors |
| Analytics | Add PostHog | Free tier, tracks business metrics |
| IaC | Wrangler (wrangler.toml) | Already working, sufficient |
| CI/CD | GitHub Actions + wrangler deploy | ~20 lines of YAML |

**When triggers fire (estimated 20k-50k DAU):**

| Layer | Technology | Why |
|-------|-----------|-----|
| Compute | AWS Lambda (Hono on Node.js adapter) | Minimal code change, auto-scaling, pay-per-use |
| Database | AWS Aurora Serverless v2 (PostgreSQL) | Full SQL, auto-scaling, ACID transactions, JSONB |
| Assets/CDN | **Keep Cloudflare R2** (access via S3-compatible API) | Zero egress -- even from Lambda via public URL |
| Auth | Same JWT code (Web Crypto API works in Node.js) | Zero code change |
| Payments | RevenueCat | Same integration |
| IaC | SST v3 (TypeScript, uses Pulumi) | Best DX for serverless TypeScript |
| CI/CD | GitHub Actions + sst deploy | Similar simplicity |

### Why

The current Cloudflare stack is not a prototype -- it is a production system with robust security, atomic transactions, and comprehensive input validation. Migrating now would consume 4-8 dev-weeks, increase monthly costs by 4-10x, and add operational complexity that a 4-person team cannot absorb. The pure-function engine architecture means the migration, when it comes, will be surgical (change the database adapter and deployment pipeline) rather than a rewrite. PostgreSQL is the correct long-term database because the codebase is fundamentally relational (9 tables with foreign keys, extensive JOINs, aggregation queries, CHECK constraints). DynamoDB and Kubernetes are rejected because they solve problems this game does not have and introduce complexity this team cannot manage.

### What Changes (Immediate Actions)

These changes improve the current stack without any migration:

1. **Add Sentry for error tracking** -- `worker/src/index.ts` global error handler should report to Sentry. Free tier.
2. **Add PostHog for analytics** -- Track pull events, banner views, daily login claims, purchases. Free tier.
3. **Implement data archival** -- Add a cron Worker that moves pulls and transactions older than 90 days to an archive D1 database. This extends D1's 10GB runway significantly.
4. **Add database size monitoring** -- Track D1 storage usage monthly. Set a trigger at 6GB to begin migration planning.
5. **Abstract the database layer further** -- Move all SQL from route files into `worker/src/lib/db.ts` (or a new `worker/src/repositories/` directory) to reduce migration surface area.

### What Stays

| Component | Status | Rationale |
|-----------|--------|-----------|
| Engine package (`packages/engine/`) | Keep forever | Pure functions, database-agnostic, perfect separation |
| API types (`api-types.ts`) | Keep forever | Integration contract, already portable |
| Hono framework | Keep through migration | Runs on Workers, Node.js, Deno, Bun, Lambda |
| Response envelope (`{ ok, data }`) | Keep forever | Clean, consistent, client-friendly |
| Zod validation schemas | Keep forever | Framework-agnostic |
| HMAC asset tokens | Keep forever | Platform-agnostic crypto |
| Security patterns (SECURITY.md) | Keep forever | All patterns are portable |

### Migration Plan (When Triggers Fire)

**Trigger conditions (any one):**
- D1 database exceeds 6GB (begin planning)
- D1 database exceeds 8GB (begin execution)
- Revenue exceeds $10k/month AND PvP/guild features need real-time
- Team grows to 8+ with dedicated DevOps capacity

**Phase M1: Database Migration (2 dev-weeks)**

1. Provision Aurora Serverless v2 (PostgreSQL 15) via SST
2. Translate schema from SQLite to PostgreSQL (schema provided above)
3. Create a new `worker/src/lib/pg-db.ts` implementing the same interface as `db.ts`
4. Update route files: `env.DB.batch([...])` becomes `db.transaction(async tx => { ... })`
5. Replace `datetime('now')` with `NOW()`, adjust BOOLEAN handling
6. Write data migration script (dump D1, transform, load into PG)
7. Run E2E tests against PostgreSQL
8. Deploy shadow-mode: dual-write to both D1 and PG for 1 week

**Phase M2: Compute Migration (1 dev-week)**

1. Create SST project with Lambda function running Hono (Node.js adapter)
2. Configure API Gateway or Function URL
3. Update R2 access to use S3-compatible API (or keep Cloudflare R2 via public URL)
4. Configure secrets via SST/SSM
5. Deploy to staging, run E2E tests
6. Cutover: update mobile app API base URL, DNS switch

**Phase M3: Cleanup (0.5 dev-weeks)**

1. Remove D1-specific code
2. Archive wrangler.toml (keep for reference)
3. Update CLAUDE.md and docs
4. Set up CloudWatch alarms and Sentry alerting

**Go/No-Go Criteria for Cutover:**
- All E2E tests pass on new stack
- Latency p95 < 200ms on pull endpoint
- Shadow-mode shows zero data discrepancies for 1 week
- Rollback plan tested (DNS switch back to Cloudflare Workers)

### Alternative Path: "Stay and Optimize"

If the game's growth is slower than expected (common for indie mobile games), the current stack may be sufficient for years. Here is the optimization path:

1. **Data archival:** Move pulls/transactions older than 90 days to an archive D1 database. Access via separate Worker endpoint for historical data.
2. **Table sharding:** Split pulls and transactions into separate D1 databases (still accessed from the same Worker). D1 supports multiple database bindings per Worker.
3. **Read replicas:** D1 provides read replicas (Sessions API) for read-heavy queries. Route inventory/banner/character reads to replicas.
4. **Durable Objects for real-time:** When PvP/guilds are needed, use Cloudflare Durable Objects for WebSocket connections and real-time state. Keep the REST API on Workers.
5. **Query optimization:** Add covering indexes, reduce JOIN complexity, implement cursor-based pagination for pull history.

This path can potentially carry the game to 100k+ DAU without leaving Cloudflare.

---

## Appendix A: Decision Matrix

Scoring: 1 (worst) to 5 (best). Weight reflects importance to this specific project.

| Dimension | Weight | CF Workers + D1 | Lambda + Aurora | ECS + RDS | EKS + RDS | CF + Durable Objects |
|-----------|--------|-----------------|----------------|-----------|-----------|---------------------|
| Launch cost | 15% | 5 | 2 | 2 | 1 | 5 |
| Scale cost (100k DAU) | 10% | 1 (limit) | 3 | 3 | 2 | 2 |
| Operational simplicity | 20% | 5 | 3 | 2 | 1 | 4 |
| Team capability fit | 15% | 5 | 3 | 2 | 1 | 4 |
| Database capability | 10% | 3 | 5 | 5 | 5 | 3 |
| Latency (pull endpoint) | 10% | 5 | 3 | 4 | 4 | 5 |
| Migration effort from current | 10% | 5 (no change) | 3 | 2 | 1 | 4 |
| Real-time capability | 5% | 2 | 3 | 4 | 4 | 4 |
| Observability | 5% | 2 | 4 | 4 | 5 | 2 |
| **WEIGHTED SCORE** | | **4.20** | **3.05** | **2.70** | **1.80** | **3.85** |

**Winner: Stay on Cloudflare Workers + D1 now. Migrate to Lambda + Aurora when triggers fire.**

---

## Appendix B: Migration Checklist (When Triggers Fire)

### Pre-Migration

- [ ] D1 database has reached 6GB (planning trigger) or 8GB (execution trigger)
- [ ] Team has at least 2 dev-weeks of bandwidth for migration
- [ ] AWS account provisioned with SST bootstrapped
- [ ] Migration is approved by team lead (not started speculatively)

### Database Migration

- [ ] Aurora Serverless v2 provisioned via SST (PostgreSQL 15, min 0.5 ACU)
- [ ] PostgreSQL schema created (translated from SQLite -- see Database Specialist section)
- [ ] `pg-db.ts` created implementing same interface as `db.ts`
- [ ] All route files updated: `env.DB.batch()` -> `db.transaction()`
- [ ] All `datetime('now')` replaced with `NOW()`
- [ ] All `INTEGER` booleans optionally converted to `BOOLEAN`
- [ ] `safeParseJson()` calls on JSONB columns simplified where appropriate
- [ ] Data migration script written and tested
- [ ] D1 data exported and loaded into PostgreSQL
- [ ] All E2E tests pass against PostgreSQL

### Compute Migration

- [ ] SST project created with Lambda + Hono (Node.js adapter)
- [ ] API Gateway or Lambda Function URL configured
- [ ] R2 access configured (S3-compatible API or public URL)
- [ ] Secrets configured via SST Secrets / AWS SSM
- [ ] CORS configured for production origins
- [ ] Rate limiting re-implemented (D1 rate_limits table -> Redis/DynamoDB or API Gateway throttling)

### Deployment

- [ ] Staging deployed, all E2E tests pass
- [ ] Shadow-mode (dual-write) running for 1+ week with zero discrepancies
- [ ] Mobile app updated to point to new API base URL
- [ ] DNS cutover executed
- [ ] Old Cloudflare Workers paused (not deleted -- rollback option)
- [ ] Monitoring configured (CloudWatch, Sentry, PostHog)

### Post-Migration

- [ ] Old D1 data retained for 30 days as backup
- [ ] Wrangler.toml archived in repo
- [ ] CLAUDE.md updated with new stack details
- [ ] DEV_SETUP.md updated with new dev workflow

---

## Appendix C: "Stay and Optimize" Checklist

These improvements should be made regardless of migration plans:

### Immediate (This Sprint)

- [ ] Add Sentry error tracking to `worker/src/index.ts` (Cloudflare Workers SDK)
- [ ] Add PostHog analytics events for pull, purchase, daily-login, banner-view
- [ ] Set up D1 storage monitoring (check `PRAGMA page_count * page_size` monthly)
- [ ] Document the 6GB/8GB migration triggers in team wiki

### Short-Term (Next 2-4 Weeks)

- [ ] Implement data archival: cron Worker that moves pulls/transactions > 90 days old to archive D1
- [ ] Add covering indexes for the stats endpoint's aggregation queries
- [ ] Implement cursor-based pagination for pull history (replace OFFSET with keyset pagination)
- [ ] Add cache headers to banner and character list responses (they change infrequently)

### Medium-Term (When Needed)

- [ ] Evaluate Cloudflare Durable Objects for real-time features (PvP, guild chat)
- [ ] Consider splitting pulls/transactions into a separate D1 database
- [ ] Add read replica usage (D1 Sessions API) for read-heavy endpoints
- [ ] Abstract SQL out of route files into a repository pattern for cleaner migration path

### Pre-Migration Preparation

- [ ] Create `worker/src/repositories/` with typed repository functions per entity
- [ ] Move all raw SQL from route files into repositories
- [ ] Define a `DatabaseAdapter` interface that both D1 and PostgreSQL can implement
- [ ] Write integration tests that run against both D1 and PostgreSQL
