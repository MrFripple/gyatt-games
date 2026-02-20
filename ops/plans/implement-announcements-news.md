# Plan: Announcements / News System

> Created: 2026-02-14
> Status: draft
> Priority: P1 (high)
> Estimated Size: M

## Summary

Build an in-game announcement/news system — a zero-cost marketing channel for broadcasting updates, events, maintenance notices, sales, and community news to all players. High-priority announcements trigger a dismissible popup on login. Distinct from mail: announcements are public broadcasts (same for all users, no claimable rewards), while mail is per-user with reward attachments. They complement each other.

## Research References

- `ops/research/engagement-retention-mechanics.md` — news/announcement feeds drive daily engagement
- `ops/research/effective-revenue-patterns.md` — in-app marketing via announcements

## Prerequisites

- Auth system (done)
- No dependency on the mail system (independent feature)

## Scope

### In Scope
- `announcements` table with title, body (markdown), image_url, category, scheduling, priority
- `announcement_reads` table for per-user read/dismiss tracking
- 3 API endpoints: list, detail, dismiss
- Login popup flow support (unread_popup_count in responses)
- Pinned announcements
- Category filtering (maintenance, update, event, banner, sale, community)
- Engine types + API types
- Zod validation
- Integration tests
- Dev seed data for testing

### Out of Scope
- Admin CMS for creating announcements (seed via SQL)
- Push notifications
- Rich media beyond image_url (no video, audio)
- Announcement creation API

## Implementation Steps

### Step 1: Database Migration

**Files to create:**
- `zombie/worker/src/db/migration-announcements.sql`

```sql
-- Announcements System — Tables + Indexes
-- Apply with: wrangler d1 execute zombie-gacha-db --file=worker/src/db/migration-announcements.sql

CREATE TABLE IF NOT EXISTS announcements (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  body TEXT NOT NULL,  -- Markdown supported
  image_url TEXT,      -- Optional banner image
  category TEXT NOT NULL DEFAULT 'update'
    CHECK (category IN ('maintenance', 'update', 'event', 'banner', 'sale', 'community')),
  priority INTEGER NOT NULL DEFAULT 0,  -- 0 = normal, 1+ = popup on login
  is_pinned INTEGER NOT NULL DEFAULT 0,
  starts_at TEXT NOT NULL,   -- When announcement becomes visible
  ends_at TEXT,              -- NULL = never expires
  created_at TEXT DEFAULT (datetime('now')),
  updated_at TEXT DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS announcement_reads (
  user_id TEXT NOT NULL REFERENCES users(id),
  announcement_id TEXT NOT NULL REFERENCES announcements(id),
  read_at TEXT DEFAULT (datetime('now')),
  PRIMARY KEY (user_id, announcement_id)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_announcements_active
  ON announcements(starts_at, ends_at, priority);
CREATE INDEX IF NOT EXISTS idx_announcement_reads_user
  ON announcement_reads(user_id);
```

### Step 2: Engine Types

**Files to modify:**
- `zombie/packages/engine/src/types.ts`
- `zombie/packages/engine/src/api-types.ts`

**New types in `types.ts`:**

```ts
export type AnnouncementCategory = 'maintenance' | 'update' | 'event' | 'banner' | 'sale' | 'community'

export interface Announcement {
  id: string
  title: string
  body: string
  image_url: string | null
  category: AnnouncementCategory
  priority: number
  is_pinned: number
  starts_at: string
  ends_at: string | null
  created_at: string
  updated_at: string
}

export interface AnnouncementRead {
  user_id: string
  announcement_id: string
  read_at: string
}
```

**New types in `api-types.ts`:**

```ts
export interface AnnouncementItem {
  id: string
  title: string
  body: string
  image_url: string | null
  category: AnnouncementCategory
  priority: number
  is_pinned: boolean
  starts_at: string
  ends_at: string | null
  created_at: string
  is_read: boolean
}

export interface GetAnnouncementsParams {
  category?: AnnouncementCategory
  unread_only?: boolean
  page?: number
  limit?: number
}

export interface GetAnnouncementsResponse {
  announcements: AnnouncementItem[]
  unread_popup_count: number
  total: number
  page: number
  limit: number
}

export interface GetAnnouncementDetailResponse {
  announcement: AnnouncementItem
}

export interface DismissAnnouncementRequest {
  announcement_id: string
}

export interface DismissAnnouncementResponse {
  announcement_id: string
  unread_popup_count: number
}
```

### Step 3: Zod Validation

**Files to modify:**
- `zombie/worker/src/lib/validation.ts`

```ts
export const AnnouncementCategorySchema = z.enum([
  'maintenance', 'update', 'event', 'banner', 'sale', 'community',
])

export const DismissAnnouncementSchema = z.object({
  announcement_id: z.string().min(1, 'announcement_id is required'),
})
```

### Step 4: Announcement Route Handler

**Files to create:**
- `zombie/worker/src/routes/announcements.ts`

**3 endpoints:**

| Method | Path | Description |
|--------|------|-------------|
| GET | `/` | List active announcements (paginated, filterable) |
| GET | `/:id` | Single announcement detail |
| POST | `/dismiss` | Mark announcement as read/dismissed |

**Key patterns:**

- **Active check**: All queries filter `starts_at <= datetime('now') AND (ends_at IS NULL OR ends_at > datetime('now'))`
- **Read tracking**: LEFT JOIN with `announcement_reads` for `is_read` status
- **Ordering**: `is_pinned DESC, priority DESC, created_at DESC` (pinned first, then by priority, then newest)
- **Unread popup count**: Separate count query for `priority >= 1 AND not read` — drives the login popup flow
- **Dismiss**: `INSERT OR IGNORE` into `announcement_reads` (idempotent, no batch needed)
- **Category filter**: Optional `?category=event` query param validated with Zod enum
- **Unread filter**: Optional `?unread_only=true` adds `AND ar.user_id IS NULL` to WHERE

**Login popup flow (mobile client):**
1. On app launch after auth, call `GET /api/announcements?unread_only=true&limit=5`
2. If `unread_popup_count > 0`, show first unread high-priority announcement as modal
3. When user dismisses, call `POST /api/announcements/dismiss`
4. Response includes updated `unread_popup_count` — repeat until 0

### Step 5: Mount Routes

**Files to modify:**
- `zombie/worker/src/index.ts`

```ts
import { announcementRoutes } from './routes/announcements'
app.route('/api/announcements', announcementRoutes)
```

### Step 6: Test Helpers

**Files to modify:**
- `zombie/worker/src/__tests__/helpers.ts`

- Import migration SQL
- Add `announcement_reads`, `announcements` to `resetDatabase` (FK order)
- Add `seedAnnouncement()` helper function

### Step 7: Integration Tests

**Files to create:**
- `zombie/worker/src/__tests__/announcements.test.ts`

**22 test cases:**
- Empty list, ordering (pinned > priority > recency), category filter
- Excludes future and expired announcements
- is_read false/true tracking, unread_popup_count accuracy
- unread_only filter, pagination
- Detail: happy path, 404 for nonexistent/expired/future
- Dismiss: happy path, idempotency, 404 for invalid, Zod validation
- Auth required on all endpoints

### Step 8: Dev Seed Data (for local testing)

**Files to create:**
- `zombie/worker/src/db/seed-announcements.sql`

**IMPORTANT**: This seed data lets devs SEE the announcements system working immediately.

```sql
-- Dev seed data: sample announcements for testing
-- Apply after migration-announcements.sql

-- High-priority popup announcement (will trigger login popup)
INSERT INTO announcements (id, title, body, image_url, category, priority, is_pinned, starts_at, ends_at)
VALUES (
  'ann-popup-001',
  'Version 1.2 Update Notes',
  '## What is New\n\n- **In-App Mail**: Check your inbox for rewards!\n- **Announcements**: You are reading this right now!\n- **Daily Quests**: Complete quests for daily rewards\n\n## Bug Fixes\n- Fixed pull animation glitch\n- Improved load times\n\nThank you for playing!',
  NULL,
  'update', 2, 0,
  '2020-01-01T00:00:00.000Z', NULL
);

-- Pinned announcement (always at top of news feed)
INSERT INTO announcements (id, title, body, image_url, category, priority, is_pinned, starts_at, ends_at)
VALUES (
  'ann-pinned-001',
  'Community Guidelines',
  'Welcome to Zombie Waifus! Please be respectful to other players. Report any issues to our support team.\n\n**Rules:**\n1. No exploiting bugs\n2. No account sharing\n3. Be kind in chat',
  NULL,
  'community', 0, 1,
  '2020-01-01T00:00:00.000Z', NULL
);

-- Event announcement with image
INSERT INTO announcements (id, title, body, image_url, category, priority, is_pinned, starts_at, ends_at)
VALUES (
  'ann-event-001',
  'Valentine Event: Love in the Apocalypse',
  'A special Valentine event is now live!\n\n- Exclusive event character: **Heartbreak Helena**\n- Limited banner with boosted rates\n- Event currency shop with pull tickets\n- Free login rewards all week\n\nEvent ends Feb 28!',
  NULL,
  'event', 1, 0,
  '2020-01-01T00:00:00.000Z', '2026-03-01T00:00:00.000Z'
);

-- Banner announcement
INSERT INTO announcements (id, title, body, image_url, category, priority, is_pinned, starts_at, ends_at)
VALUES (
  'ann-banner-001',
  'New Limited Banner: Frost Queen',
  'The legendary **Frost Queen** arrives on a limited banner!\n\n- Rate-up: 0.7% (from base 0.5%)\n- Guaranteed at 90 pity\n- Banner runs Feb 14 - Feb 28\n\nDo not miss your chance!',
  NULL,
  'banner', 1, 0,
  '2020-01-01T00:00:00.000Z', '2026-02-28T00:00:00.000Z'
);

-- Sale announcement
INSERT INTO announcements (id, title, body, image_url, category, priority, is_pinned, starts_at, ends_at)
VALUES (
  'ann-sale-001',
  'Weekend Sale: Double Gem Bonus',
  'This weekend only: all gem pack purchases include **double** bonus gems!\n\n| Pack | Normal | This Weekend |\n|------|--------|-------------|\n| Pouch | 330 gems | 660 gems |\n| Chest | 1000 gems | 2000 gems |\n| Vault | 3500 gems | 7000 gems |\n\nSale ends Sunday midnight!',
  NULL,
  'sale', 0, 0,
  '2020-01-01T00:00:00.000Z', '2026-03-01T00:00:00.000Z'
);

-- Maintenance announcement (low priority, informational)
INSERT INTO announcements (id, title, body, image_url, category, priority, is_pinned, starts_at, ends_at)
VALUES (
  'ann-maint-001',
  'Scheduled Maintenance: Feb 20, 2:00-4:00 AM UTC',
  'We will be performing scheduled server maintenance.\n\n**Duration**: 2 hours (2:00 AM - 4:00 AM UTC)\n**Impact**: All game services will be unavailable\n**Compensation**: 100 gems sent to your inbox after maintenance\n\nWe apologize for the inconvenience.',
  NULL,
  'maintenance', 0, 0,
  '2020-01-01T00:00:00.000Z', '2026-02-21T00:00:00.000Z'
);

-- Future announcement (should NOT appear — starts_at in the future)
INSERT INTO announcements (id, title, body, image_url, category, priority, is_pinned, starts_at, ends_at)
VALUES (
  'ann-future-001',
  'Coming Soon: Guild System',
  'Guilds are coming in the next update! Stay tuned.',
  NULL,
  'update', 0, 0,
  '2099-01-01T00:00:00.000Z', NULL
);

-- Expired announcement (should NOT appear — ends_at in the past)
INSERT INTO announcements (id, title, body, image_url, category, priority, is_pinned, starts_at, ends_at)
VALUES (
  'ann-expired-001',
  'Expired Test Announcement',
  'This announcement has expired.',
  NULL,
  'update', 0, 0,
  '2020-01-01T00:00:00.000Z', '2025-01-01T00:00:00.000Z'
);
```

**After seeding**: Log in, hit `GET /api/announcements` — you should see 6 announcements (future + expired filtered out). The pinned community guidelines should be first. `unread_popup_count` should be 3 (the three with `priority >= 1`). Call `POST /api/announcements/dismiss` for each popup and watch the count decrease.

### Step 9: Update Documentation

**Files to modify:**
- `zombie/worker/CLAUDE.md` — add announcements route to route table

## Database Changes

| Table | Purpose |
|-------|---------|
| `announcements` | Broadcast announcement content with scheduling |
| `announcement_reads` | Per-user read/dismiss tracking |

## API Changes

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/api/announcements` | Yes | List active announcements (paginated, filterable) |
| GET | `/api/announcements/:id` | Yes | Single announcement detail |
| POST | `/api/announcements/dismiss` | Yes | Mark as read/dismissed |

## Engine Package Changes

- `types.ts`: Add `AnnouncementCategory`, `Announcement`, `AnnouncementRead`
- `api-types.ts`: Add `AnnouncementItem`, `GetAnnouncementsResponse`, `DismissAnnouncementRequest`, `DismissAnnouncementResponse`
- No pure functions needed (announcements are simple CRUD reads)

## Security Considerations

- Zod validation on dismiss endpoint
- All queries use `.bind()` parameterization
- Dismiss uses `INSERT OR IGNORE` (inherently atomic, no batch needed)
- All routes behind `authGuard`
- No currency or reward operations — low risk
- Global rate limit (100/min) sufficient for read-heavy operations

## Testing Strategy

22 test cases covering listing, ordering, filtering, date boundaries, read tracking, dismiss idempotency, 404 cases, auth requirements.

## Integration Points

- **Mobile**: News feed screen, login popup flow, notification badge
- **Content**: Seeded via SQL, future admin CMS
- **No impact on existing endpoints** — purely additive

## Risks & Open Questions

1. **Stale announcement_reads cleanup**: Rows accumulate for expired announcements. Periodic cleanup needed post-v1.
2. **No admin endpoint**: Announcements created via SQL seed. Admin CMS is separate feature.
3. **Body size**: No limit enforced. Trust operator for now, add Zod validation when admin CMS is built.

## File Manifest

| # | File | Action |
|---|------|--------|
| 1 | `zombie/worker/src/db/migration-announcements.sql` | CREATE |
| 2 | `zombie/packages/engine/src/types.ts` | MODIFY |
| 3 | `zombie/packages/engine/src/api-types.ts` | MODIFY |
| 4 | `zombie/worker/src/lib/validation.ts` | MODIFY |
| 5 | `zombie/worker/src/routes/announcements.ts` | CREATE |
| 6 | `zombie/worker/src/index.ts` | MODIFY |
| 7 | `zombie/worker/src/__tests__/helpers.ts` | MODIFY |
| 8 | `zombie/worker/src/__tests__/announcements.test.ts` | CREATE |
| 9 | `zombie/worker/src/db/seed-announcements.sql` | CREATE |
| 10 | `zombie/worker/CLAUDE.md` | MODIFY |
