# Plan: In-App Mail / Inbox System

> Created: 2026-02-14
> Status: draft
> Priority: P0 (critical)
> Estimated Size: L

## Summary

Build an in-app mail/inbox system for delivering messages, rewards, compensation, announcements, and targeted gifts to players. This is the primary channel for: maintenance compensation, event announcements, milestone rewards, promotional gems, apology currency, welcome gifts, and achievement rewards. System mail (broadcast to all) and targeted mail (specific user) with claimable reward attachments.

## Research References

- `ops/research/engagement-retention-mechanics.md` — mail/inbox is standard gacha engagement tool
- `ops/research/effective-revenue-patterns.md` — compensation and gift delivery drives goodwill + spending

## Prerequisites

- Auth system (done)
- Currency system (done — `free_currency`, `premium_currency` on `users` table)
- Transaction audit trail (done — `transactions` table)

## Scope

### In Scope
- `mail` table for messages (system + targeted)
- `mail_attachments` table for reward items per mail
- `mail_read_status` table for per-user read/claimed tracking
- 5 API endpoints: list, unread count, detail, claim, claim-all
- Engine types + API types
- Zod validation
- Rate limiting
- Integration tests
- Dev seed data for testing

### Out of Scope
- Admin CMS for creating/managing mail (seed via SQL for now)
- Push notifications when new mail arrives
- Mail deletion by users
- Rich media in mail body (plain text + markdown only)

## Implementation Steps

### Step 1: Database Migration

**Files to create:**
- `zombie/worker/src/db/migration-mail.sql`

**Details:**

```sql
-- In-App Mail System — Tables + Indexes
-- Apply with: wrangler d1 execute zombie-gacha-db --file=worker/src/db/migration-mail.sql

-- Mail messages (system broadcasts + targeted user mail)
CREATE TABLE IF NOT EXISTS mail (
  id TEXT PRIMARY KEY,
  recipient_id TEXT,  -- NULL = system mail (visible to all), non-NULL = targeted
  sender_name TEXT NOT NULL DEFAULT 'System',
  subject TEXT NOT NULL,
  body TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'system'
    CHECK (category IN ('system', 'compensation', 'event', 'promotion', 'achievement', 'welcome')),
  has_attachments INTEGER NOT NULL DEFAULT 0,
  expires_at TEXT,  -- NULL = never expires
  created_at TEXT DEFAULT (datetime('now')),
  FOREIGN KEY (recipient_id) REFERENCES users(id)
);

-- Reward attachments per mail
CREATE TABLE IF NOT EXISTS mail_attachments (
  id TEXT PRIMARY KEY,
  mail_id TEXT NOT NULL REFERENCES mail(id),
  reward_type TEXT NOT NULL
    CHECK (reward_type IN ('free_currency', 'premium_currency', 'pull_ticket', 'gold')),
  reward_amount INTEGER NOT NULL CHECK (reward_amount > 0)
);

-- Per-user read/claimed state
CREATE TABLE IF NOT EXISTS mail_read_status (
  user_id TEXT NOT NULL REFERENCES users(id),
  mail_id TEXT NOT NULL REFERENCES mail(id),
  is_read INTEGER NOT NULL DEFAULT 0,
  is_claimed INTEGER NOT NULL DEFAULT 0,
  read_at TEXT,
  claimed_at TEXT,
  PRIMARY KEY (user_id, mail_id)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_mail_recipient ON mail(recipient_id, created_at);
CREATE INDEX IF NOT EXISTS idx_mail_category ON mail(category);
CREATE INDEX IF NOT EXISTS idx_mail_expires ON mail(expires_at);
CREATE INDEX IF NOT EXISTS idx_mail_attachments_mail ON mail_attachments(mail_id);
CREATE INDEX IF NOT EXISTS idx_mail_read_status_user ON mail_read_status(user_id, is_read);

-- Extend transactions type CHECK for mail_claim
-- D1/SQLite cannot ALTER CHECK constraints, so we recreate the table
-- For dev: just drop and recreate. For prod: migrate data.
-- NOTE: If this causes issues with existing data, the implementer should
-- use the 'daily_login' transaction type with reference_id prefix 'mail:' instead.
```

### Step 2: Engine Types

**Files to modify:**
- `zombie/packages/engine/src/types.ts` — add Mail, MailAttachment, MailReadStatus
- `zombie/packages/engine/src/api-types.ts` — add all mail request/response types

**New types in `types.ts`:**

```ts
export type MailCategory = 'system' | 'compensation' | 'event' | 'promotion' | 'achievement' | 'welcome'
export type MailRewardType = 'free_currency' | 'premium_currency' | 'pull_ticket' | 'gold'

export interface Mail {
  id: string
  recipient_id: string | null
  sender_name: string
  subject: string
  body: string
  category: MailCategory
  has_attachments: number
  expires_at: string | null
  created_at: string
}

export interface MailAttachment {
  id: string
  mail_id: string
  reward_type: MailRewardType
  reward_amount: number
}

export interface MailReadStatus {
  user_id: string
  mail_id: string
  is_read: number
  is_claimed: number
  read_at: string | null
  claimed_at: string | null
}
```

**New types in `api-types.ts`:**

```ts
// Mail item with attachments and user state
export interface MailItem {
  id: string
  sender_name: string
  subject: string
  body: string
  category: MailCategory
  has_attachments: boolean
  expires_at: string | null
  created_at: string
  is_read: boolean
  is_claimed: boolean
  attachments: { reward_type: MailRewardType; reward_amount: number }[]
}

export interface GetMailListParams {
  page?: number
  limit?: number
  filter?: 'all' | 'unread' | 'unclaimed'
}

export interface GetMailListResponse {
  mail: MailItem[]
  unread_count: number
  total: number
  page: number
  limit: number
}

export interface GetMailDetailResponse {
  mail: MailItem
}

export interface GetMailUnreadCountResponse {
  unread_count: number
  unclaimed_count: number
}

export interface ClaimMailRequest {
  mail_id: string
}

export interface ClaimMailResponse {
  rewards: { reward_type: MailRewardType; reward_amount: number }[]
  currency_balance: { free: number; premium: number }
}

export interface ClaimAllMailResponse {
  claimed_count: number
  total_rewards: { reward_type: MailRewardType; reward_amount: number }[]
  currency_balance: { free: number; premium: number }
  has_more: boolean
}
```

Add `'MAIL_EXPIRED'` to the `ErrorCode` union.

### Step 3: Zod Validation

**Files to modify:**
- `zombie/worker/src/lib/validation.ts`

**Add:**

```ts
export const ClaimMailSchema = z.object({
  mail_id: z.string().min(1, 'mail_id is required'),
})

export const MailListFilterSchema = z.enum(['all', 'unread', 'unclaimed']).optional()
```

### Step 4: Mail Route Handler

**Files to create:**
- `zombie/worker/src/routes/mail.ts`

**5 endpoints:**

| Method | Path | Description |
|--------|------|-------------|
| GET | `/` | Paginated mail list with filter |
| GET | `/unread` | Unread + unclaimed counts (badge) |
| GET | `/:id` | Mail detail (marks as read on access) |
| POST | `/claim` | Claim single mail rewards |
| POST | `/claim-all` | Claim all unclaimed (cap 50) |

**Key implementation patterns:**

- **Mail visibility**: System mail (`recipient_id IS NULL`) visible to all, targeted mail only to recipient. Query: `WHERE (m.recipient_id = ? OR m.recipient_id IS NULL)`
- **Read on access**: `GET /:id` UPSERTs `mail_read_status` with `is_read = 1`
- **Claim pattern**: Pre-check `is_claimed`, then atomic batch: UPSERT read status + credit currency + transaction log. Follows the same pre-check + batch pattern as `shop.ts` and `user.ts` daily login.
- **Claim-all cap**: Max 50 mails per claim-all. Response includes `has_more: boolean` so client can repeat.
- **Expired mail**: All queries filter `(m.expires_at IS NULL OR m.expires_at > datetime('now'))`. Expired mail cannot be viewed or claimed.

### Step 5: Mount Routes

**Files to modify:**
- `zombie/worker/src/index.ts`

```ts
import { mailRoutes } from './routes/mail'
app.route('/api/mail', mailRoutes)
```

### Step 6: Rate Limiting

**Files to modify:**
- `zombie/worker/src/middleware/rate-limit.ts`

```ts
export const mailClaimRateLimit = rateLimit({
  limit: 20,
  keyFn: (c) => `user:${c.userId}:mail-claim`,
})

export const mailClaimAllRateLimit = rateLimit({
  limit: 5,
  keyFn: (c) => `user:${c.userId}:mail-claim-all`,
})
```

### Step 7: Test Helpers

**Files to modify:**
- `zombie/worker/src/__tests__/helpers.ts`

- Import migration SQL
- Add `mail_read_status`, `mail_attachments`, `mail` to `resetDatabase` (FK order)
- Add `seedMail()` and `seedMailAttachment()` helper functions

### Step 8: Integration Tests

**Files to create:**
- `zombie/worker/src/__tests__/mail.test.ts`

**Test cases:**
- Empty list for new user
- System mail visible to all, targeted mail only to recipient
- Expired mail filtered out
- Filter by unread/unclaimed
- Pagination
- Read-on-access behavior
- Single claim: reward crediting, transaction logging, balance update
- Already-claimed idempotency
- Claim-all: aggregation, cap at 50, has_more flag
- Auth required on all endpoints
- Cross-user isolation

### Step 9: Dev Seed Data (for local testing)

**Files to create:**
- `zombie/worker/src/db/seed-mail.sql`

**IMPORTANT**: This seed data lets devs SEE the mail system working locally immediately after migration.

```sql
-- Dev seed data: sample mail messages for testing
-- Apply after migration-mail.sql

-- System mail (visible to ALL users) — welcome gift with rewards
INSERT INTO mail (id, recipient_id, sender_name, subject, body, category, has_attachments, expires_at)
VALUES (
  'mail-welcome-001', NULL, 'Zombie Waifus Team',
  'Welcome to Zombie Waifus!',
  'Thanks for joining the fight! Here is a welcome gift to get you started. Collect your first characters and begin your journey!',
  'welcome', 1, NULL
);
INSERT INTO mail_attachments (id, mail_id, reward_type, reward_amount)
VALUES ('ma-welcome-001-a', 'mail-welcome-001', 'premium_currency', 500);
INSERT INTO mail_attachments (id, mail_id, reward_type, reward_amount)
VALUES ('ma-welcome-001-b', 'mail-welcome-001', 'free_currency', 1000);

-- System mail — maintenance compensation
INSERT INTO mail (id, recipient_id, sender_name, subject, body, category, has_attachments, expires_at)
VALUES (
  'mail-comp-001', NULL, 'System',
  'Maintenance Compensation',
  'We apologize for the extended maintenance on Feb 14. Please accept these gems as compensation.',
  'compensation', 1, '2026-03-14T00:00:00.000Z'
);
INSERT INTO mail_attachments (id, mail_id, reward_type, reward_amount)
VALUES ('ma-comp-001-a', 'mail-comp-001', 'premium_currency', 300);

-- System mail — event announcement (no rewards, informational)
INSERT INTO mail (id, recipient_id, sender_name, subject, body, category, has_attachments)
VALUES (
  'mail-event-001', NULL, 'Events Team',
  'New Banner: Frost Queen Arrives!',
  'A new limited banner featuring the legendary Frost Queen is now live! Pull now for a boosted rate-up. Banner ends Feb 28.',
  'event', 0
);

-- System mail — promotional offer
INSERT INTO mail (id, recipient_id, sender_name, subject, body, category, has_attachments, expires_at)
VALUES (
  'mail-promo-001', NULL, 'Shop',
  'Valentine Special: Double Gems!',
  'For a limited time, all gem purchases include a 100% bonus. Check the shop now!',
  'promotion', 1, '2026-02-28T00:00:00.000Z'
);
INSERT INTO mail_attachments (id, mail_id, reward_type, reward_amount)
VALUES ('ma-promo-001-a', 'mail-promo-001', 'free_currency', 200);

-- System mail — already expired (should NOT appear in queries)
INSERT INTO mail (id, recipient_id, sender_name, subject, body, category, has_attachments, expires_at)
VALUES (
  'mail-expired-001', NULL, 'System',
  'Expired Test Mail',
  'This mail has already expired and should not be visible.',
  'system', 1, '2026-01-01T00:00:00.000Z'
);
INSERT INTO mail_attachments (id, mail_id, reward_type, reward_amount)
VALUES ('ma-expired-001-a', 'mail-expired-001', 'free_currency', 999);

-- System mail — pull ticket reward
INSERT INTO mail (id, recipient_id, sender_name, subject, body, category, has_attachments)
VALUES (
  'mail-ticket-001', NULL, 'Achievements',
  'First Pull Complete!',
  'Congratulations on your first character pull! Here is a bonus pull ticket.',
  'achievement', 1
);
INSERT INTO mail_attachments (id, mail_id, reward_type, reward_amount)
VALUES ('ma-ticket-001-a', 'mail-ticket-001', 'pull_ticket', 1);
```

**After seeding**: Log in as any user, hit `GET /api/mail` — you should see 5 mails (the expired one filtered out). Hit `GET /api/mail/unread` — should show `unread_count: 5, unclaimed_count: 4` (one mail has no attachments). Claim the welcome gift and see currency balance update.

### Step 10: Update Documentation

**Files to modify:**
- `zombie/worker/CLAUDE.md` — add mail route to route table, add `MAIL_EXPIRED` error code

## Database Changes

| Table | Purpose |
|-------|---------|
| `mail` | Messages (system broadcast + targeted) |
| `mail_attachments` | Reward items per mail |
| `mail_read_status` | Per-user read/claimed tracking |

## API Changes

| Method | Path | Auth | Rate Limit | Description |
|--------|------|------|-----------|-------------|
| GET | `/api/mail` | Yes | 100/min | Paginated mail list |
| GET | `/api/mail/unread` | Yes | 100/min | Unread + unclaimed counts |
| GET | `/api/mail/:id` | Yes | 100/min | Mail detail (marks read) |
| POST | `/api/mail/claim` | Yes | 20/min | Claim single mail rewards |
| POST | `/api/mail/claim-all` | Yes | 5/min | Claim all unclaimed (cap 50) |

## Engine Package Changes

- `types.ts`: Add `MailCategory`, `MailRewardType`, `Mail`, `MailAttachment`, `MailReadStatus`
- `api-types.ts`: Add `MailItem`, `GetMailListResponse`, `GetMailUnreadCountResponse`, `ClaimMailRequest`, `ClaimMailResponse`, `ClaimAllMailResponse`; add `MAIL_EXPIRED` to `ErrorCode`
- No new pure functions (mail is CRUD + reward crediting, handled in worker)

## Security Considerations

- Zod validation on claim endpoint
- All queries use `.bind()` parameterization
- Multi-step claims use `db.batch()` for atomicity
- All routes behind `authGuard`
- All queries scope to `userId` from JWT
- Double-claim: pre-check + UPSERT in batch (same pattern as daily login)
- Claim-all capped at 50 to prevent oversized batches
- Rate limiting on claim endpoints

## Testing Strategy

22 test cases covering: mail visibility, pagination, filtering, read-on-access, single claim, claim-all, idempotency, auth, cross-user isolation.

## Integration Points

- **Mobile**: New Mail/Inbox screen, badge on mail icon (polls unread count), claim UI
- **Content**: Welcome gift + launch celebration seeded via SQL
- **Monetization**: Primary channel for compensation, promotions, event rewards

## Risks & Open Questions

1. **Transaction CHECK constraint**: May need to reuse `'daily_login'` type with `reference_id` prefix `mail:` to avoid table recreation
2. **System mail scalability**: N users x M system mails = N*M read_status rows. Mitigate with expiration dates + periodic cleanup
3. **No admin API yet**: Mail created via SQL seed for now. Admin CMS is a separate feature.

## File Manifest

| # | File | Action |
|---|------|--------|
| 1 | `zombie/worker/src/db/migration-mail.sql` | CREATE |
| 2 | `zombie/packages/engine/src/types.ts` | MODIFY |
| 3 | `zombie/packages/engine/src/api-types.ts` | MODIFY |
| 4 | `zombie/worker/src/lib/validation.ts` | MODIFY |
| 5 | `zombie/worker/src/routes/mail.ts` | CREATE |
| 6 | `zombie/worker/src/index.ts` | MODIFY |
| 7 | `zombie/worker/src/middleware/rate-limit.ts` | MODIFY |
| 8 | `zombie/worker/src/__tests__/helpers.ts` | MODIFY |
| 9 | `zombie/worker/src/__tests__/mail.test.ts` | CREATE |
| 10 | `zombie/worker/src/db/seed-mail.sql` | CREATE |
| 11 | `zombie/worker/CLAUDE.md` | MODIFY |
