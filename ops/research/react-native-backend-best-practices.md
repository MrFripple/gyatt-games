# React Native & Backend Best Practices for Gacha Games

> Last updated: February 14, 2026

## Key Findings

- **Navigation**: Expo Router recommended for universal apps with web support; React Navigation 7 for complex mobile-only patterns (<5% performance difference)
- **State Management**: Hybrid approach dominates — React Query for server state, Zustand for client state (lighter than Redux for mobile)
- **Animation**: Reanimated 3 is the gold standard for 60 FPS gacha pull animations via UI thread worklets
- **Backend**: Polyglot persistence (PostgreSQL + DynamoDB + Redis) outperforms single-database architectures for gacha systems
- **Monorepo**: Turborepo + pnpm workspaces enables type-safe shared code between Expo mobile and backend APIs
- **Security**: Server-side validation is essential; kernel-level anti-cheat is standard for monetized gacha games in 2026
- **Testing**: Maestro (YAML-based, no-code) gaining ground vs Detox (Jest-based, React Native-specific)
- **IAP**: RevenueCat abstracts StoreKit/Google Play Billing complexity for consumables (gacha currency)

---

## 1. React Native Best Practices

### Project Structure

**Recommended approaches for 2026:**

**Feature-based structure** (preferred for gacha games):
```
src/
├── features/
│   ├── auth/
│   │   ├── components/
│   │   ├── hooks/
│   │   ├── screens/
│   │   └── api/
│   ├── pull/              # Gacha pull system
│   ├── inventory/
│   ├── shop/
│   └── profile/
├── shared/
│   ├── components/
│   ├── hooks/
│   ├── utils/
│   └── types/
└── navigation/
```

**Benefits:**
- Feature isolation makes iteration faster
- Co-locates related code (reduces cognitive load)
- Better for teams with multiple developers per feature

**Type-based structure** (better for cross-platform reuse):
```
src/
├── components/
├── screens/
├── hooks/
├── services/
├── redux/
├── utils/
└── types/
```

**Best for:** Sharing utils/constants/API clients across React Native and web codebases.

### Navigation: Expo Router vs React Navigation

**Performance comparison (2025 benchmarks):**

| Metric | React Navigation 7 | Expo Router | Expo Router (SSG) |
|--------|-------------------|-------------|-------------------|
| Initial load | 1.2s | 1.4s | **0.8s** |
| Screen transition | 16ms (60 FPS) | 18ms (55+ FPS) | 18ms |
| Memory footprint | 45MB | 52MB | 52MB |

**Less than 5% performance difference in 2026** — both use the same low-level navigation primitives.

**Choose React Navigation 7 if:**
- Building mobile-only experiences
- Need full control over navigation patterns
- Complex nested navigators (e.g., tab + stack + drawer)

**Choose Expo Router if:**
- Need web support with SEO optimization
- Want file-based routing (convention over configuration)
- Building universal apps (mobile + web)
- Want Static Site Generation (SSG) for marketing pages

**Expo Router v3 advantages (2024+):**
- Static Site Generation (SSG)
- API Routes (backend-on-the-edge)
- SEO Optimization
- Bundle Splitting

**Recommendation for gacha games:** **Expo Router** — web companion sites are common for events/news, and SSG helps with marketing.

### State Management

**2026 state management landscape:**

**Hybrid approach (80%+ of new projects):**
- **React Query (TanStack Query)** — Server state (API data, caching, synchronization)
- **Zustand** — Client state (UI state, user preferences, form data)
- **Redux Toolkit** — Reserved for large, multi-team projects

**Growth statistics:**
- Zustand: 30%+ YoY growth, appears in ~40% of React projects
- React Query: Handles ~80% of server-state patterns
- Redux: Declining in new projects, but stable in large enterprises

**Mobile-specific considerations:**

**React Query drawback:** Increased bundle size (not ideal for mobile where size matters)

**For gacha games, recommended stack:**

```typescript
// Server state — pull history, inventory, shop data
import { useQuery, useMutation } from '@tanstack/react-query';

const { data: inventory } = useQuery({
  queryKey: ['inventory'],
  queryFn: fetchInventory,
  staleTime: 5 * 60 * 1000, // 5 min cache
});

// Client state — UI state, animations, selected items
import { create } from 'zustand';

const useGameStore = create((set) => ({
  isPulling: false,
  selectedBanner: null,
  setPulling: (isPulling) => set({ isPulling }),
  selectBanner: (banner) => set({ selectedBanner: banner }),
}));
```

**Why this stack works for gacha:**
- React Query handles optimistic updates for pulls
- Zustand is lightweight (~1KB minzipped) — critical for mobile
- Separation of concerns: server data vs local UI state

### Performance Optimization

**Key strategies for 2026:**

1. **Prefer lightweight libraries** — bundle size critical on mobile
2. **Use Hermes JS engine** — enabled by default in Expo SDK 50+
3. **Optimize images** — use FastImage for caching/performance
4. **Avoid over-rendering** — memo/useMemo/useCallback for expensive components
5. **Lazy load screens** — React.lazy() for navigation screens
6. **Profile with Flipper** — catch bottlenecks early

### Animations (Reanimated 3)

**Why Reanimated 3 is essential for gacha pull animations:**

**Architecture advantages:**
- Runs on **UI thread** via JavaScript worklets (no bridge overhead)
- Eliminates main performance bottleneck in React Native
- Achieves 60 FPS even on mid-range devices

**Performance best practices:**

**DO animate (performant):**
- `transform` (scale, rotate, translateX/Y)
- `opacity`
- `backgroundColor`

**AVOID animating (requires layout recalculation):**
- `width` / `height`
- `top` / `left` / `margin` / `padding`

**Example: Gacha pull animation**

```typescript
import Animated, {
  useSharedValue,
  useAnimatedStyle,
  withSpring,
  withSequence,
  withDelay,
} from 'react-native-reanimated';

const PullAnimation = () => {
  const scale = useSharedValue(0);
  const opacity = useSharedValue(0);

  const animatedStyle = useAnimatedStyle(() => ({
    transform: [{ scale: scale.value }],
    opacity: opacity.value,
  }));

  const startPull = () => {
    scale.value = withSequence(
      withSpring(1.2, { damping: 2 }),
      withSpring(1, { damping: 10 })
    );
    opacity.value = withDelay(200, withSpring(1));
  };

  return <Animated.View style={animatedStyle}>{/* reward card */}</Animated.View>;
};
```

**Key functions for gacha mechanics:**
- `interpolate()` — map animation progress to values (e.g., rotation)
- `withSequence()` — chain animations (pull → reveal → celebrate)
- `withDelay()` — stagger multi-pull animations
- `withRepeat()` — looping particle effects

**Gesture integration:**
Deep integration with **React Native Gesture Handler** enables direct manipulation (swipe to pull, pinch to zoom rewards).

### Image Handling

**FastImage — the standard for 2026:**

**What it solves:**
- Flickering on React Native's built-in `<Image>`
- Cache misses and low performance
- No aggressive caching strategy

**FastImage wraps:**
- **iOS:** SDWebImage
- **Android:** Glide

**Key features for gacha games:**
- Aggressive caching (essential for 100+ character portraits)
- Priority loading (banner hero images load first)
- Preloading (preload next banner before user navigates)
- GIF support (animated character portraits)
- Border radius optimization

**Caching modes:**

```typescript
import FastImage from 'react-native-fast-image';

<FastImage
  style={{ width: 200, height: 200 }}
  source={{
    uri: 'https://cdn.game.com/characters/hero-001.png',
    priority: FastImage.priority.high,
    cache: FastImage.cacheControl.immutable, // Default — only updates if URL changes
  }}
  resizeMode={FastImage.resizeMode.contain}
/>
```

**Cache control modes:**
- `immutable` (default) — Only updates if URL changes (best for character art)
- `web` — Use HTTP headers for cache control
- `cacheOnly` — Only show from cache, never network (offline mode)

**2025 enhancements:**
- TurboModules and Fabric Renderer support
- AVIF format support (smaller file sizes)

**Preloading strategy for gacha games:**

```typescript
// Preload next banner's featured characters
FastImage.preload([
  { uri: 'https://cdn.game.com/characters/banner-2-featured.png' },
  { uri: 'https://cdn.game.com/characters/banner-2-hero.png' },
]);
```

### Offline Support

**Architecture blueprint for 2026:**

**Hybrid storage strategy:**
- **AsyncStorage / MMKV** — Local key-value persistence
- **React Query** — Automatic cache management for API data
- **Background sync** — Queue offline actions, sync when online

**Storage solutions:**

| Solution | Use Case | Performance |
|----------|----------|-------------|
| **AsyncStorage** | Simple key-value (settings, preferences) | Adequate |
| **MMKV** | High-performance alternative to AsyncStorage | 10-30x faster |
| **WatermelonDB** | SQLite-based reactive database | Best for relational data |
| **React Query cache** | Server data with automatic revalidation | Built-in |

**MMKV (recommended for 2026):**
- Developed by WeChat
- React Native binding: `react-native-mmkv`
- 10-30x faster than AsyncStorage
- Synchronous API (no async/await needed)

**Offline-first pattern for gacha games:**

```typescript
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';

const useOfflinePull = () => {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (pullData) => {
      // Optimistic update — show pull results immediately
      return executePull(pullData);
    },
    onMutate: async (pullData) => {
      // Cancel outgoing refetches
      await queryClient.cancelQueries({ queryKey: ['inventory'] });

      // Snapshot previous value
      const previousInventory = queryClient.getQueryData(['inventory']);

      // Optimistically update inventory
      queryClient.setQueryData(['inventory'], (old) => [...old, ...pullData.rewards]);

      return { previousInventory };
    },
    onError: (err, pullData, context) => {
      // Rollback on error
      queryClient.setQueryData(['inventory'], context.previousInventory);
    },
    onSettled: () => {
      // Refetch to sync with server
      queryClient.invalidateQueries({ queryKey: ['inventory'] });
    },
  });
};
```

**Background sync libraries:**
- `react-native-background-fetch` — Periodic background sync
- `react-native-background-task` — Task scheduling

**Offline queue pattern:**

```typescript
// Store failed requests in queue
const offlineQueue = [];

// When online, flush queue
NetInfo.addEventListener((state) => {
  if (state.isConnected) {
    offlineQueue.forEach((request) => syncRequest(request));
    offlineQueue.length = 0;
  }
});
```

---

## 2. Backend Best Practices

### API Design: REST vs GraphQL

**2026 production trends:**
- **GraphQL adoption:** 50%+ of enterprises (up from 10% in 2021)
- **gRPC:** De facto for internal microservices (Netflix, Uber, Google)
- **REST:** Still dominant for mobile games (simpler, better caching)

**Decision framework for gacha games:**

**Use REST if:**
- Building primarily mobile experiences
- Simple data models (user, inventory, pulls)
- Need HTTP caching (Cloudflare, Fastly)
- Team has limited GraphQL experience

**Use GraphQL if:**
- Multiple client types (web, mobile, desktop)
- Frontend teams need autonomy (query flexibility)
- Complex, nested data relationships
- 3+ clients consuming the API

**GraphQL trade-offs for gacha:**
- **Pros:** Flexible queries (fetch exact data needed), single endpoint, strong typing
- **Cons:** Subscriptions add complexity, harder to cache than REST, overkill for simple CRUD

**Recommendation for gacha games:** **REST** with strongly-typed OpenAPI schema + code generation (best of both worlds).

### Real-Time Features

**Options for 2026:**

| Technology | Use Case | Pros | Cons |
|------------|----------|------|------|
| **WebSockets** | Bidirectional real-time (chat, live events) | Full-duplex, low latency | More complex, requires connection management |
| **Server-Sent Events (SSE)** | Server-to-client updates (live leaderboards) | Simpler than WebSockets, auto-reconnect | One-way only |
| **GraphQL Subscriptions** | GraphQL-native real-time | Integrated with GraphQL | Adds significant complexity |
| **Polling** | Simple updates (banner refresh) | Dead simple, no special server | Higher latency, more bandwidth |

**For gacha games, recommended pattern:**

- **WebSockets** for multiplayer raids, guild chat
- **SSE** for live leaderboards, event countdowns
- **REST polling** for banner rotations (low frequency)

**GraphQL subscriptions verdict (2026):** "Sound appealing on paper, but add significant complexity to both server and client — for most real-time needs, SSE or WebSockets with a REST API are simpler and more reliable."

### Authentication Patterns

**JWT + Refresh Tokens (industry standard for mobile games in 2026)**

**Recommended token lifetimes:**

| Token Type | Lifetime | Storage |
|------------|----------|---------|
| **Access Token (JWT)** | 5-15 minutes | Memory (never persisted) |
| **Refresh Token** | 180 days absolute | Secure keychain (iOS Keychain, Android Keystore) |

**For long-lived mobile apps:** 1 hour access token, 180 day absolute lifetime, no inactivity timeout.

**Security best practices:**

1. **Secure storage:**
   - iOS: Keychain
   - Android: EncryptedSharedPreferences / Keystore
   - React Native: `expo-secure-store`

2. **Refresh token rotation:**
   - Issue new refresh token on each use
   - Invalidate old refresh token immediately
   - Detects replay attacks (compromised token used twice)

3. **Race condition handling:**
   - If app opens with expired token, refresh immediately
   - Use mutex/lock to prevent multiple refresh requests
   - Queue pending API calls until token refreshed

**Example: Secure token storage**

```typescript
import * as SecureStore from 'expo-secure-store';

// Store tokens securely
await SecureStore.setItemAsync('refreshToken', token);

// Retrieve tokens
const refreshToken = await SecureStore.getItemAsync('refreshToken');

// Delete on logout
await SecureStore.deleteItemAsync('refreshToken');
```

**Session management pattern:**

```typescript
// Interceptor pattern with axios
axios.interceptors.response.use(
  (response) => response,
  async (error) => {
    const originalRequest = error.config;

    if (error.response?.status === 401 && !originalRequest._retry) {
      originalRequest._retry = true;

      // Get new access token using refresh token
      const newAccessToken = await refreshAccessToken();

      // Retry original request with new token
      originalRequest.headers.Authorization = `Bearer ${newAccessToken}`;
      return axios(originalRequest);
    }

    return Promise.reject(error);
  }
);
```

### Rate Limiting & DDoS Protection

**Why critical for gacha games:**
- Protect pull endpoints from abuse (e.g., exploit attempts)
- Prevent credential stuffing on login
- Mitigate DDoS attacks during popular banner launches

**Algorithms:**

1. **Token Bucket** — Allows bursts, refills at constant rate
2. **Sliding Window** — Fixed rate over rolling time window
3. **Leaky Bucket** — Smooths traffic, queues excess requests

**Implementation strategies:**

| Endpoint Type | Rate Limit | Notes |
|--------------|------------|-------|
| Login / Register | 5 requests / 15 min per IP | Prevent credential stuffing |
| Pull / Summon | 10 requests / min per user | Prevent abuse |
| General API | 100 requests / min per user | Standard |
| Payment / IAP | 3 requests / min per user | Strict (high-value) |

**Response when rate limited:**

```http
HTTP/1.1 429 Too Many Requests
Retry-After: 60

{
  "error": "rate_limit_exceeded",
  "retryAfter": 60
}
```

**DDoS protection stack for 2026:**

1. **Cloudflare / AWS WAF** — Layer 7 DDoS protection
2. **API Gateway rate limiting** — Per-API-key limits
3. **Application-level rate limiting** — Per-user limits (Redis-backed)
4. **Bot management** — Detect and block automated traffic

**Current threat landscape:** "By 2025, over 90% of web-enabled applications will be vulnerable to API-based threats, including DDoS attacks, credential stuffing, and scraping."

### Caching Strategies

**Layers of caching:**

1. **CDN** (Cloudflare, Fastly) — Static assets (character art, banners)
2. **API Gateway cache** — GET endpoints with Cache-Control headers
3. **Redis** — Session data, leaderboards, active player data
4. **Application cache** — In-memory caching (e.g., Node.js `node-cache`)
5. **Client cache** — React Query, FastImage, AsyncStorage

**Redis use cases for gacha:**

- **Session tokens** — Fast lookup, automatic expiration
- **Active player data** — Minimize DB reads
- **Leaderboard rankings** — Sorted Sets (O(log N) insertion/retrieval)
- **Matchmaking pools** — Pub/sub messaging
- **Rate limiting** — Track request counts with TTL
- **Caching frequent queries** — DB query results with TTL

**Example: Leaderboard with Redis Sorted Sets**

```typescript
// Add player score
await redis.zadd('leaderboard:event-123', playerScore, playerId);

// Get top 100
const top100 = await redis.zrevrange('leaderboard:event-123', 0, 99, 'WITHSCORES');

// Get player rank
const rank = await redis.zrevrank('leaderboard:event-123', playerId);
```

### Database Choices for Gacha Games

**2026 consensus: Polyglot persistence (hybrid approach)**

**Modern game database architecture:**

- **PostgreSQL** — Player accounts, economy, transactions (ACID guarantees)
- **MongoDB / DynamoDB** — Progression, achievements, analytics (flexible schema)
- **Redis** — Sessions, leaderboards, rate limiting, caching
- **S3** — Player-generated content (screenshots, replays)

**Why hybrid works:**

- **SQL databases** excel at structured data, complex queries, ACID transactions
- **NoSQL databases** shine with flexible schemas, horizontal scaling, high write throughput
- **In-memory stores** provide sub-millisecond latency for hot data

**PostgreSQL vs DynamoDB for gacha:**

| Feature | PostgreSQL | DynamoDB |
|---------|-----------|----------|
| **Schema** | Rigid (great for economy) | Flexible (great for progression) |
| **Queries** | Complex JOINs, indexes | Key-value, limited queries |
| **Transactions** | Full ACID | Single-item or transactional writes |
| **Scaling** | Vertical (read replicas) | Horizontal (automatic) |
| **Cost** | Predictable (instance-based) | Pay-per-request (can spike) |
| **Best for** | Accounts, inventory, economy | Player progression, analytics |

**Example gacha game architecture:**

```
PostgreSQL:
├── users (id, email, created_at)
├── inventory (user_id, item_id, quantity, acquired_at)
├── transactions (id, user_id, type, amount, currency_type)
└── pull_history (id, user_id, banner_id, items_pulled, timestamp)

DynamoDB:
├── player_progression (user_id, quest_id, progress, metadata)
├── achievements (user_id, achievement_id, unlocked_at, tiers)
└── analytics_events (user_id, event_type, timestamp, payload)

Redis:
├── sessions:${userId} (session data, TTL: 24h)
├── leaderboard:${eventId} (Sorted Set)
└── rate_limit:${userId}:${endpoint} (request count, TTL: 1m)
```

**Performance optimization checklist:**

1. **Indexes:**
   - Create composite indexes for common query patterns (e.g., `user_id + item_type`)
   - Use covering indexes (serve queries entirely from index data)
   - Implement partial indexes for filtered data subsets
   - **Avoid over-indexing** (slows writes)

2. **Bulk operations:**
   - Use bulk inserts/updates instead of individual operations
   - Batch DynamoDB writes (up to 25 items per BatchWriteItem)

3. **Connection pooling:**
   - PostgreSQL: PgBouncer or built-in connection pooling
   - Redis: Connection pool in application layer

4. **Monitoring:**
   - Track query latencies, connection pool utilization, cache hit rates
   - Set up alerts for slow queries (>100ms)

5. **Maintenance:**
   - Regularly vacuum databases (PostgreSQL)
   - Rebuild fragmented indexes
   - Update statistics for query planner

---

## 3. Mobile-Backend Integration

### Typed API Clients

**Benefits of type safety:**
- Catch errors at compile time (not runtime)
- Auto-complete for API calls
- Refactoring safety (rename fields, IDE updates all usages)
- Documentation via TypeScript types

**Code generation approaches:**

**Option 1: OpenAPI (REST)**

```bash
# Generate TypeScript client from OpenAPI spec
npx openapi-typescript-codegen --input api-spec.yaml --output ./src/api
```

**Option 2: tRPC (TypeScript end-to-end)**

```typescript
// Backend (Node.js)
import { initTRPC } from '@trpc/server';

const t = initTRPC.create();

export const appRouter = t.router({
  executePull: t.procedure
    .input(z.object({ bannerId: z.string(), quantity: z.number() }))
    .mutation(async ({ input }) => {
      // Server-side pull logic
      return { items: [...], currency_remaining: 1000 };
    }),
});

export type AppRouter = typeof appRouter;

// Mobile (React Native)
import { createTRPCReact } from '@trpc/react-query';
import type { AppRouter } from './server';

const trpc = createTRPCReact<AppRouter>();

const { mutate: executePull } = trpc.executePull.useMutation();
executePull({ bannerId: 'banner-001', quantity: 10 });
```

**Option 3: Shared Zod schemas (monorepo)**

```typescript
// packages/shared/src/schemas/pull.ts
import { z } from 'zod';

export const pullRequestSchema = z.object({
  bannerId: z.string(),
  quantity: z.number().min(1).max(10),
});

export type PullRequest = z.infer<typeof pullRequestSchema>;

// Mobile app
import { pullRequestSchema, type PullRequest } from '@acme/shared';
const request: PullRequest = { bannerId: 'banner-001', quantity: 10 };
pullRequestSchema.parse(request); // Validates at runtime

// Backend API
import { pullRequestSchema } from '@acme/shared';
app.post('/pull', async (req, res) => {
  const data = pullRequestSchema.parse(req.body); // Validates
  // ...
});
```

### Error Handling Patterns

**Structured error responses:**

```typescript
interface APIError {
  code: string; // Machine-readable error code
  message: string; // Human-readable message
  details?: Record<string, any>; // Additional context
  retryable: boolean; // Can client retry?
}
```

**Error categories:**

| Error Type | HTTP Status | Retryable | Example |
|------------|-------------|-----------|---------|
| **Validation** | 400 Bad Request | No | Invalid pull quantity |
| **Authentication** | 401 Unauthorized | No | Expired token |
| **Authorization** | 403 Forbidden | No | Insufficient currency |
| **Not Found** | 404 Not Found | No | Banner doesn't exist |
| **Rate Limit** | 429 Too Many Requests | Yes (with backoff) | Too many pulls |
| **Server Error** | 500 Internal Server Error | Yes | Database connection failed |
| **Service Unavailable** | 503 Service Unavailable | Yes | Maintenance mode |

**Error handling in React Native:**

```typescript
import { useMutation } from '@tanstack/react-query';
import { Alert } from 'react-native';

const usePull = () => {
  return useMutation({
    mutationFn: executePull,
    onError: (error) => {
      if (error.code === 'INSUFFICIENT_CURRENCY') {
        Alert.alert('Not Enough Gems', 'Visit the shop to purchase more gems.');
      } else if (error.retryable) {
        // Automatic retry with exponential backoff
        setTimeout(() => retry(), 1000);
      } else {
        Alert.alert('Error', error.message);
      }
    },
  });
};
```

**Network error handling:**

```typescript
import NetInfo from '@react-native-community/netinfo';

// Check connectivity before API call
const state = await NetInfo.fetch();
if (!state.isConnected) {
  Alert.alert('No Internet', 'Please check your connection and try again.');
  return;
}

// Retry with exponential backoff
const fetchWithRetry = async (url, options, retries = 3) => {
  for (let i = 0; i < retries; i++) {
    try {
      return await fetch(url, options);
    } catch (error) {
      if (i === retries - 1) throw error;
      await new Promise((resolve) => setTimeout(resolve, 1000 * Math.pow(2, i)));
    }
  }
};
```

### Retry Logic & Exponential Backoff

**React Query built-in retry:**

```typescript
const { data } = useQuery({
  queryKey: ['inventory'],
  queryFn: fetchInventory,
  retry: 3, // Retry up to 3 times
  retryDelay: (attemptIndex) => Math.min(1000 * 2 ** attemptIndex, 30000), // Exponential backoff, max 30s
});
```

**Custom retry logic:**

```typescript
const retryWithBackoff = async (fn, maxRetries = 3) => {
  for (let i = 0; i < maxRetries; i++) {
    try {
      return await fn();
    } catch (error) {
      const isLastAttempt = i === maxRetries - 1;
      const isRetryable = error.retryable || error.status >= 500;

      if (isLastAttempt || !isRetryable) {
        throw error;
      }

      const delay = Math.min(1000 * 2 ** i, 30000); // Cap at 30s
      await new Promise((resolve) => setTimeout(resolve, delay));
    }
  }
};
```

### Optimistic Updates

**Critical for gacha games** — users expect instant feedback.

**Pattern: Optimistic pull execution**

```typescript
const usePullMutation = () => {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: executePull,

    // Before API call — update UI immediately
    onMutate: async (pullData) => {
      await queryClient.cancelQueries({ queryKey: ['currency'] });

      const previousCurrency = queryClient.getQueryData(['currency']);

      // Optimistically deduct currency
      queryClient.setQueryData(['currency'], (old) => ({
        gems: old.gems - pullData.cost,
      }));

      return { previousCurrency };
    },

    // On success — merge server response
    onSuccess: (data) => {
      queryClient.setQueryData(['inventory'], (old) => [...old, ...data.items]);
    },

    // On error — rollback
    onError: (err, pullData, context) => {
      queryClient.setQueryData(['currency'], context.previousCurrency);
      Alert.alert('Pull Failed', err.message);
    },
  });
};
```

### Push Notifications

**Expo Notifications API (2026):**

**Key capabilities:**
- Obtain push tokens for FCM (Android) and APNs (iOS)
- Listen to incoming notifications (foreground + background)
- Schedule local notifications

**Breaking change (2025):** Expo SDK 53 removed push notification support from Expo Go on Android (iOS still works). Development builds now required for Android testing.

**Setup:**

```typescript
import * as Notifications from 'expo-notifications';
import * as Device from 'expo-device';

// Request permissions
const { status } = await Notifications.requestPermissionsAsync();
if (status !== 'granted') {
  Alert.alert('Permission denied', 'Push notifications will not work.');
  return;
}

// Get Expo push token
const token = (await Notifications.getExpoPushTokenAsync()).data;

// Send to backend to store
await api.registerPushToken(token);

// Listen to notifications
Notifications.addNotificationReceivedListener((notification) => {
  console.log('Notification received:', notification);
});

Notifications.addNotificationResponseReceivedListener((response) => {
  console.log('Notification tapped:', response);
  // Navigate to relevant screen (e.g., new banner)
});
```

**Background notification handling:**

```typescript
import * as TaskManager from 'expo-task-manager';

const BACKGROUND_NOTIFICATION_TASK = 'BACKGROUND-NOTIFICATION-TASK';

TaskManager.defineTask(BACKGROUND_NOTIFICATION_TASK, ({ data, error }) => {
  if (error) {
    console.error(error);
    return;
  }
  console.log('Received notification in background:', data);
  // Process notification (update badge count, etc.)
});

Notifications.registerTaskAsync(BACKGROUND_NOTIFICATION_TASK);
```

**Known issue (2026):** Background task execution is unreliable when app is terminated on both iOS and Android. Workaround: Handle notifications in foreground, use local notifications for offline scenarios.

**Push notification use cases for gacha:**
- Daily login rewards reminder
- New banner launch alerts
- Energy/stamina refill notifications
- Event start/end reminders
- Guild activity notifications

### Background Sync

**Libraries:**
- `react-native-background-fetch` — Periodic background sync (iOS: 15 min minimum)
- `react-native-background-task` — Task scheduling

**Example: Sync offline pull queue**

```typescript
import BackgroundFetch from 'react-native-background-fetch';

BackgroundFetch.configure(
  {
    minimumFetchInterval: 15, // Minutes
  },
  async (taskId) => {
    console.log('[BackgroundFetch] Task started:', taskId);

    // Sync offline queue
    const queue = await getOfflineQueue();
    for (const action of queue) {
      await syncAction(action);
    }

    BackgroundFetch.finish(taskId);
  },
  (taskId) => {
    console.log('[BackgroundFetch] Task timeout:', taskId);
    BackgroundFetch.finish(taskId);
  }
);
```

---

## 4. Gacha-Specific Mobile Patterns

### Pull Animation Systems

**Key requirements:**
- **60 FPS** — Reanimated 3 on UI thread
- **Sequencing** — Card flip → reveal → rarity celebration
- **Staggering** — Multi-pull (10x) reveals cards one-by-one
- **Interruptible** — Allow skip animation

**Example: Multi-pull staggered animation**

```typescript
import Animated, {
  useSharedValue,
  useAnimatedStyle,
  withDelay,
  withSequence,
  withSpring,
} from 'react-native-reanimated';

const MultiPullAnimation = ({ items }) => {
  return (
    <>
      {items.map((item, index) => (
        <CardReveal key={item.id} item={item} delay={index * 200} />
      ))}
    </>
  );
};

const CardReveal = ({ item, delay }) => {
  const scale = useSharedValue(0);
  const rotateY = useSharedValue(180); // Start flipped

  const animatedStyle = useAnimatedStyle(() => ({
    transform: [
      { scale: scale.value },
      { rotateY: `${rotateY.value}deg` },
    ],
  }));

  React.useEffect(() => {
    // Stagger entrance
    scale.value = withDelay(delay, withSpring(1));
    // Flip card to reveal
    rotateY.value = withDelay(delay + 300, withSpring(0));
  }, []);

  return (
    <Animated.View style={animatedStyle}>
      <CharacterCard item={item} />
    </Animated.View>
  );
};
```

**Skip animation pattern:**

```typescript
const [skipRequested, setSkipRequested] = React.useState(false);

React.useEffect(() => {
  if (skipRequested) {
    // Cancel all animations
    scale.value = 1;
    rotateY.value = 0;
  }
}, [skipRequested]);

return (
  <TouchableOpacity onPress={() => setSkipRequested(true)}>
    <Text>Tap to Skip</Text>
  </TouchableOpacity>
);
```

### Inventory Management UI

**Performance considerations:**

- **Virtualized lists** — FlatList with `windowSize` optimization
- **Image caching** — FastImage for character portraits
- **Filtering/sorting** — Client-side (avoid re-fetching)
- **Lazy loading** — Load details on demand (not all items upfront)

**Example: Optimized inventory list**

```typescript
import { FlashList } from '@shopify/flash-list';

const InventoryScreen = () => {
  const { data: inventory } = useQuery(['inventory'], fetchInventory);

  const renderItem = ({ item }) => (
    <FastImage
      source={{ uri: item.imageUrl }}
      style={{ width: 100, height: 100 }}
    />
  );

  return (
    <FlashList
      data={inventory}
      renderItem={renderItem}
      estimatedItemSize={100}
      // Optimize rendering
      removeClippedSubviews
      maxToRenderPerBatch={10}
      updateCellsBatchingPeriod={50}
    />
  );
};
```

**FlashList vs FlatList:**
- **FlashList** (by Shopify) — Up to 10x faster for large lists
- Uses recycling pattern (like RecyclerView on Android)
- Recommended for inventory (100+ items)

### Currency Display

**Best practices:**

- **Localized formatting** — Thousand separators, decimal handling
- **Large number abbreviation** — 1,000,000 → 1M
- **Color coding** — Red for deduction, green for addition
- **Animation** — Count-up effect on currency changes

**Example: Animated currency counter**

```typescript
import Animated, { useAnimatedProps } from 'react-native-reanimated';
import { TextInput } from 'react-native';

const AnimatedTextInput = Animated.createAnimatedComponent(TextInput);

const CurrencyDisplay = ({ value }) => {
  const animatedValue = useSharedValue(0);

  const animatedProps = useAnimatedProps(() => ({
    text: Math.round(animatedValue.value).toLocaleString(),
  }));

  React.useEffect(() => {
    animatedValue.value = withTiming(value, { duration: 500 });
  }, [value]);

  return (
    <AnimatedTextInput
      animatedProps={animatedProps}
      editable={false}
      style={{ fontSize: 24, fontWeight: 'bold' }}
    />
  );
};
```

### Shop / IAP Integration (RevenueCat)

**Why RevenueCat for gacha games:**

- Abstracts StoreKit (iOS) and Google Play Billing (Android)
- Handles receipt validation server-side
- **Entitlements** — Control access to premium features
- **Offerings** — Group products for display
- **Analytics** — Revenue tracking, cohort analysis
- **Consumables** — Perfect for gacha currency (gems, crystals)

**Setup:**

```typescript
import Purchases from 'react-native-purchases';

// Initialize RevenueCat
await Purchases.configure({ apiKey: 'YOUR_API_KEY' });

// Identify user
await Purchases.logIn(userId);

// Fetch available products
const offerings = await Purchases.getOfferings();
const gemPacks = offerings.current?.availablePackages;

// Purchase consumable (gems)
const { customerInfo } = await Purchases.purchasePackage(gemPacks[0]);

// Server-side webhook validates receipt, credits gems
```

**Consumables for gacha:**

- **Starter Pack** — $0.99 (100 gems + bonus)
- **Small Pack** — $4.99 (500 gems)
- **Medium Pack** — $9.99 (1,100 gems + 10% bonus)
- **Large Pack** — $19.99 (2,500 gems + 20% bonus)
- **Mega Pack** — $49.99 (6,500 gems + 30% bonus)

**First-purchase bonus pattern:**

```typescript
const customerInfo = await Purchases.getCustomerInfo();
const isFirstPurchase = !customerInfo.entitlements.active['has_purchased'];

if (isFirstPurchase) {
  // Grant 2x gems on first purchase
  await api.grantBonus({ userId, bonusMultiplier: 2 });
}
```

**Monthly pass / battle pass:**

```typescript
// Non-consumable subscription
const monthlyPass = offerings.current?.monthly;
await Purchases.purchasePackage(monthlyPass);

// Check active subscription
const hasMonthlyPass = customerInfo.entitlements.active['monthly_pass'];
```

### Banner Carousel Patterns

**UI libraries:**
- `react-native-snap-carousel` (deprecated, use alternatives)
- `react-native-reanimated-carousel` (recommended for 2026)

**Example: Banner carousel with auto-scroll**

```typescript
import Carousel from 'react-native-reanimated-carousel';

const BannerCarousel = ({ banners }) => {
  const carouselRef = React.useRef(null);

  return (
    <Carousel
      ref={carouselRef}
      data={banners}
      renderItem={({ item }) => <BannerCard banner={item} />}
      width={screenWidth}
      height={300}
      autoPlay
      autoPlayInterval={5000}
      loop
    />
  );
};
```

**Preload next banner images:**

```typescript
React.useEffect(() => {
  const nextBanner = banners[(currentIndex + 1) % banners.length];
  FastImage.preload([
    { uri: nextBanner.heroImageUrl },
    { uri: nextBanner.featuredCharacterUrl },
  ]);
}, [currentIndex]);
```

---

## 5. Developer Experience

### Monorepo Setup (Expo + Backend)

**Recommended stack for 2026:**

- **pnpm workspaces** — Package management (faster than npm/yarn)
- **Turborepo** — Build orchestration, caching
- **Shared packages** — Types, schemas, utilities

**Directory structure:**

```
gyatt-games/
├── apps/
│   ├── mobile/          # Expo React Native app
│   ├── web/             # Next.js (optional)
│   └── api/             # Node.js backend (Fastify / Express)
├── packages/
│   ├── shared/          # Shared types, Zod schemas
│   ├── ui/              # Shared React components
│   ├── config/          # ESLint, TypeScript configs
│   └── trpc-router/     # tRPC router (if using tRPC)
├── pnpm-workspace.yaml
├── turbo.json
└── package.json
```

**pnpm-workspace.yaml:**

```yaml
packages:
  - 'apps/*'
  - 'packages/*'
```

**turbo.json:**

```json
{
  "$schema": "https://turbo.build/schema.json",
  "pipeline": {
    "build": {
      "dependsOn": ["^build"],
      "outputs": ["dist/**", ".expo/**", ".next/**"]
    },
    "dev": {
      "cache": false,
      "persistent": true
    },
    "lint": {
      "outputs": []
    },
    "test": {
      "outputs": []
    }
  }
}
```

**Benefits:**

- **Shared types** — Single source of truth (changes trigger TS errors across all apps)
- **Faster installs** — pnpm global store cache
- **Build caching** — Turborepo caches results, skips unchanged packages
- **Type safety** — Mobile app and backend share API types

### Shared Types Between Mobile and Backend

**Pattern 1: Shared Zod schemas (recommended)**

```typescript
// packages/shared/src/schemas/pull.ts
import { z } from 'zod';

export const pullRequestSchema = z.object({
  bannerId: z.string(),
  quantity: z.number().int().min(1).max(10),
});

export const pullResponseSchema = z.object({
  items: z.array(
    z.object({
      id: z.string(),
      rarity: z.enum(['common', 'rare', 'epic', 'legendary']),
      name: z.string(),
    })
  ),
  currencyRemaining: z.number(),
});

export type PullRequest = z.infer<typeof pullRequestSchema>;
export type PullResponse = z.infer<typeof pullResponseSchema>;
```

**Usage in mobile app:**

```typescript
import { pullRequestSchema, type PullRequest } from '@acme/shared';

const request: PullRequest = { bannerId: 'banner-001', quantity: 10 };
const validated = pullRequestSchema.parse(request); // Runtime validation
```

**Usage in backend:**

```typescript
import { pullRequestSchema, pullResponseSchema } from '@acme/shared';

app.post('/pull', async (req, res) => {
  const request = pullRequestSchema.parse(req.body); // Validates + types
  const result = await executePull(request);
  const response = pullResponseSchema.parse(result); // Validates response
  res.json(response);
});
```

**Pattern 2: tRPC (end-to-end type safety)**

```typescript
// apps/api/src/router.ts
import { initTRPC } from '@trpc/server';

const t = initTRPC.create();

export const appRouter = t.router({
  pull: t.procedure
    .input(pullRequestSchema)
    .mutation(async ({ input }) => {
      return executePull(input);
    }),
});

export type AppRouter = typeof appRouter;

// apps/mobile/src/api/trpc.ts
import { createTRPCReact } from '@trpc/react-query';
import type { AppRouter } from '@acme/api';

const trpc = createTRPCReact<AppRouter>();

// Fully typed client — no code generation needed!
const { mutate } = trpc.pull.useMutation();
mutate({ bannerId: 'banner-001', quantity: 10 });
```

### CI/CD for Mobile (EAS Build)

**EAS Build (Expo Application Services):**

- Hosted build service for Expo and React Native
- Handles iOS and Android builds in the cloud
- Manages app signing credentials automatically
- Integrates with GitHub Actions, GitLab CI, etc.

**Infrastructure:**
- **Android builds:** Linux runners (Google Cloud Platform)
- **iOS builds:** macOS runners (Expo macOS cloud)

**Setup:**

```bash
# Install EAS CLI
npm install -g eas-cli

# Configure project
eas build:configure

# Create iOS build
eas build --platform ios

# Create Android build
eas build --platform android

# Submit to App Store / Play Store
eas submit --platform ios
eas submit --platform android
```

**GitHub Actions integration:**

```yaml
name: EAS Build

on:
  push:
    branches: [main]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - uses: actions/setup-node@v3
      - run: npm install -g eas-cli
      - run: eas build --platform all --non-interactive
        env:
          EXPO_TOKEN: ${{ secrets.EXPO_TOKEN }}
```

**EAS Update (OTA updates):**

```bash
# Push JavaScript bundle update (no app store review needed)
eas update --branch production --message "Fix pull animation bug"
```

**When to use EAS Update:**
- Bug fixes (JavaScript-only)
- Content updates (new banners, events)
- A/B testing variants

**When to submit new build:**
- Native code changes (new libraries with native modules)
- Major version updates
- New features requiring review

### Testing Strategies

**Testing pyramid for gacha games:**

```
       /\
      /E2E\         (Maestro / Detox — critical flows)
     /------\
    /  Inte- \      (React Native Testing Library — components)
   / gration  \
  /------------\
 /    Unit      \   (Vitest / Jest — business logic)
/________________\
```

**Unit tests (Vitest / Jest):**

- Test business logic (gacha pull algorithm, currency calculations)
- Test utilities (formatting, validation)
- Fast, deterministic

**Example: Test pull algorithm**

```typescript
import { describe, it, expect } from 'vitest';
import { executePull } from './pull';

describe('executePull', () => {
  it('respects pity system (guaranteed 5-star at 90 pulls)', () => {
    const results = [];
    for (let i = 0; i < 90; i++) {
      results.push(executePull({ bannerId: 'test', quantity: 1 }));
    }
    const fiveStars = results.filter((r) => r.items[0].rarity === 'legendary');
    expect(fiveStars.length).toBeGreaterThanOrEqual(1);
  });
});
```

**Integration tests (React Native Testing Library):**

- Test component interactions
- Test React Query hooks
- Test navigation flows

**Example: Test pull button**

```typescript
import { render, fireEvent, waitFor } from '@testing-library/react-native';
import { PullScreen } from './PullScreen';

it('disables pull button when insufficient currency', async () => {
  const { getByText } = render(<PullScreen />);

  const pullButton = getByText('Pull x10');
  expect(pullButton).toBeDisabled();
});
```

**E2E tests (Maestro vs Detox):**

**Maestro (recommended for 2026):**

- **YAML-based** — No code, readable by QA engineers
- **Tolerance mechanisms** — Automatic retries, smart waiting
- **Minimal setup** — No native code modifications
- **Works with native and React Native apps**

**Example: Maestro flow**

```yaml
appId: com.gyattgames.app
---
- launchApp
- tapOn: "Login"
- inputText: "test@example.com"
- tapOn: "Password"
- inputText: "password123"
- tapOn: "Submit"
- assertVisible: "Welcome back!"
- tapOn: "Banners"
- tapOn: "Featured Banner"
- tapOn: "Pull x1"
- assertVisible: "Congratulations!"
```

**Detox (alternative):**

- **Jest-based** — Write tests in TypeScript/JavaScript
- **React Native-specific** — Deep integration, faster execution
- **Auto-synchronization** — Waits for animations, network requests
- **Requires setup** — Native configuration needed

**Example: Detox test**

```typescript
describe('Pull flow', () => {
  beforeAll(async () => {
    await device.launchApp();
  });

  it('should execute pull and show results', async () => {
    await element(by.text('Banners')).tap();
    await element(by.text('Featured Banner')).tap();
    await element(by.text('Pull x1')).tap();
    await expect(element(by.text('Congratulations!'))).toBeVisible();
  });
});
```

**Recommendation:** Start with **Maestro** (faster to write, QA-friendly), add **Detox** for complex React Native-specific scenarios.

---

## 6. Security

### Secure Token Storage

**expo-secure-store:**

- Wraps iOS Keychain and Android Keystore
- Encrypted at rest
- Protected by device biometrics (optional)

**Example:**

```typescript
import * as SecureStore from 'expo-secure-store';

// Store refresh token
await SecureStore.setItemAsync('refreshToken', token, {
  keychainAccessible: SecureStore.WHEN_UNLOCKED_THIS_DEVICE_ONLY,
});

// Retrieve token
const refreshToken = await SecureStore.getItemAsync('refreshToken');

// Delete on logout
await SecureStore.deleteItemAsync('refreshToken');
```

**NEVER store tokens in:**
- AsyncStorage (not encrypted)
- React state (lost on app close)
- Plain files

### Certificate Pinning

**What it prevents:**
- Man-in-the-middle attacks
- Rogue CA certificates
- Traffic interception (e.g., corporate proxies)

**Implementation:**

**Option 1: `@bam.tech/react-native-app-security`**

```typescript
import { enablePinning } from '@bam.tech/react-native-app-security';

enablePinning({
  'api.gyattgames.com': [
    'sha256/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=', // Backup pin
    'sha256/BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=', // Current pin
  ],
});
```

**Option 2: `react-native-ssl-public-key-pinning`**

```typescript
import { pin } from 'react-native-ssl-public-key-pinning';

await pin({
  url: 'https://api.gyattgames.com',
  pins: ['sha256/AAAA...', 'sha256/BBBB...'],
});
```

**How to get certificate pins:**

```bash
# Extract public key hash from certificate
openssl s_client -connect api.gyattgames.com:443 -servername api.gyattgames.com \
  | openssl x509 -pubkey -noout \
  | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary \
  | openssl enc -base64
```

**Best practices:**

- Pin **at least 2 certificates** (current + backup)
- Update pins before certificate expiration
- Test pin rotation in staging environment

**Limitation with Expo:** Certificate pinning requires native code modifications. Not supported in Expo Go — requires **development build** or **bare workflow**.

### Anti-Cheat for Gacha

**Threat model:**

- **Client-side tampering** — Modifying pull rates, currency values
- **Replay attacks** — Re-using old requests to duplicate rewards
- **Account manipulation** — Macros, auto-farming
- **Bypassing IAP** — Fake purchase receipts

**Defense strategies:**

**1. Server-side validation (essential):**

```typescript
// NEVER trust client for critical operations
app.post('/pull', async (req, res) => {
  const { userId, bannerId, quantity } = req.body;

  // Validate user has sufficient currency (SERVER-SIDE)
  const user = await db.users.findOne(userId);
  const cost = quantity * PULL_COST;
  if (user.gems < cost) {
    return res.status(403).json({ error: 'INSUFFICIENT_CURRENCY' });
  }

  // Execute pull SERVER-SIDE (never send RNG seed to client)
  const results = await executePullServerSide(bannerId, quantity);

  // Deduct currency atomically
  await db.users.update(userId, { gems: user.gems - cost });

  // Return results
  res.json(results);
});
```

**2. Request signing:**

```typescript
// Client signs request with HMAC
const signature = HMAC_SHA256(requestBody, clientSecret);

// Server verifies signature
const expectedSignature = HMAC_SHA256(requestBody, clientSecret);
if (signature !== expectedSignature) {
  return res.status(401).json({ error: 'INVALID_SIGNATURE' });
}
```

**3. Nonce / replay protection:**

```typescript
// Client includes nonce (random ID) with each request
const nonce = generateUUID();

// Server checks nonce hasn't been used
if (await redis.exists(`nonce:${nonce}`)) {
  return res.status(400).json({ error: 'REPLAY_ATTACK' });
}

// Store nonce with TTL (e.g., 5 minutes)
await redis.setex(`nonce:${nonce}`, 300, '1');
```

**4. Receipt validation (IAP):**

```typescript
// RevenueCat validates receipts server-side automatically
const { customerInfo } = await Purchases.purchasePackage(pack);

// Backend webhook receives validated purchase
app.post('/webhooks/revenuecat', async (req, res) => {
  const event = req.body;

  if (event.type === 'INITIAL_PURCHASE') {
    // Credit gems to user
    await db.users.update(event.app_user_id, {
      gems: { $inc: event.product.gems },
    });
  }

  res.sendStatus(200);
});
```

**5. Kernel-level anti-cheat (optional, controversial):**

**2026 landscape:** "Kernel-level anti-cheat systems are normal in live service F2P gacha games where monetization is important, though no kernel anti-cheat system is well-regarded by gaming communities."

**Examples:**
- **Genshin Impact** — Uses `mhyprot2.sys` kernel driver (protects RNG, monetization)
- **Wuthering Waves** — Kernel anti-cheat despite being single-player

**Trade-offs:**
- **Pros:** Strong protection against memory editing, process injection
- **Cons:** Privacy concerns, performance overhead, community backlash

**Recommendation for indie gacha:** **Server-side validation is sufficient.** Kernel anti-cheat only justifiable for high-revenue games (>$10M/year).

### Server-Side Validation of Pulls

**Critical: All gacha logic MUST run on server.**

**What to validate:**

1. **User has sufficient currency:**

```typescript
if (user.gems < pullCost) {
  throw new Error('INSUFFICIENT_CURRENCY');
}
```

2. **Pull quantity within limits:**

```typescript
if (quantity < 1 || quantity > 10) {
  throw new Error('INVALID_QUANTITY');
}
```

3. **Banner is active:**

```typescript
const banner = await db.banners.findOne(bannerId);
if (!banner.active || Date.now() > banner.endDate) {
  throw new Error('BANNER_INACTIVE');
}
```

4. **Pity system state:**

```typescript
// Track pity count server-side
const pityCount = await getPityCount(userId, bannerId);
if (pityCount >= 90) {
  // Guarantee 5-star
  results.push(selectRandom(fiveStarPool));
  await resetPityCount(userId, bannerId);
} else {
  // Normal RNG
  results.push(executePull(banner.rateTable));
  await incrementPityCount(userId, bannerId);
}
```

5. **Atomicity (prevent race conditions):**

```typescript
// Use database transactions
await db.transaction(async (tx) => {
  // Deduct currency
  await tx.users.update(userId, { gems: { $inc: -pullCost } });

  // Add items to inventory
  await tx.inventory.insertMany(results.map((item) => ({ userId, ...item })));

  // Update pity count
  await tx.pity.update({ userId, bannerId }, { count: newPityCount });
});
```

**NEVER send to client:**
- RNG seeds
- Drop rate tables (obfuscate in code)
- Pity count (infer from history)
- Server-side secrets

---

## Notable Games & Examples

**Games referenced in research:**

- **Genshin Impact** — Kernel-level anti-cheat, 180-day pity system
- **Honkai: Star Rail** — Similar pity mechanics, strong server-side validation
- **Fate/Grand Order** — Long-lived gacha, JWT authentication patterns
- **Monster Strike** — Uses DynamoDB for player progression
- **Uma Musume** — Real-time leaderboards with Redis Sorted Sets

**UI/UX reference:**
- **Game UI Database** — 1,300+ games, 55,000+ screenshots, filterable by genre/category

---

## Trends & Predictions

**2026 trends:**

1. **Expo Router adoption growing** — Universal apps (mobile + web) becoming standard
2. **Zustand overtaking Redux** — Lighter, simpler for mobile
3. **Maestro E2E testing gaining traction** — YAML-based, no-code, QA-friendly
4. **Monorepo as default** — Turborepo + pnpm for type-safe shared code
5. **Server-side validation maturing** — Kernel anti-cheat reserved for mega-games
6. **RevenueCat dominance** — IAP abstraction layer standard for gacha
7. **Polyglot persistence normalizing** — PostgreSQL + DynamoDB + Redis hybrid stacks
8. **EAS Build/Update maturing** — Simplified mobile CI/CD, OTA updates
9. **React Query handling 80% of server state** — Caching, optimistic updates built-in
10. **MMKV replacing AsyncStorage** — 10-30x faster, synchronous API

**Emerging technologies to watch:**

- **Expo SDK 53+** — New architecture (Fabric, TurboModules) stable
- **React Native 0.79+** — Improved performance, smaller bundles
- **Bun** — Faster package manager than pnpm (experimental)
- **AVIF image format** — Smaller than JPEG/PNG, FastImage support added
- **tRPC** — End-to-end type safety without code generation

---

## Sources

- [React Native folder structure | Medium](https://medium.com/@nitishprasad/react-native-folder-structure-e9ceab3150f3)
- [Mobile App Development With React Native (2026 Expert Guide) | JetLearn](https://www.jetlearn.com/blog/mobile-app-development-with-react-native-2026-expert-guide)
- [React Native project structure: a best practices guide | Tricentis](https://www.tricentis.com/learn/react-native-project-structure)
- [React Navigation Best Practices: Complete Guide for 2025 | Viewlytics](https://viewlytics.ai/blog/react-navigation-best-practices-guide)
- [Expo Router vs React Navigation: A Comprehensive Comparison | Attract Group](https://attractgroup.com/blog/expo-router-vs-react-navigation-a-comprehensive-comparison/)
- [React Navigation 7 vs Expo Router: Complete Comparison Guide for 2025 | Viewlytics](https://viewlytics.ai/blog/react-navigation-7-vs-expo-router)
- [Mastering React Native Animations with Reanimated 3: A Complete Guide | Medium](https://medium.com/@Samira8872/mastering-react-native-animations-with-reanimated-3-a-complete-guide-adfbd8fd330f)
- [Performance | React Native Reanimated](https://docs.swmansion.com/react-native-reanimated/docs/guides/performance/)
- [Advanced React Native Animation Techniques Guide for 2025 | Viewlytics](https://viewlytics.ai/blog/react-native-advanced-animations-guide)
- [GraphQL vs REST in 2026: Our Honest Take After Building Both for Years | Fordel Studios](https://www.fordelstudios.com/research/graphql-vs-rest-2026-honest-take/)
- [REST vs gRPC vs GraphQL: Backend API Comparison 2026 | Index.dev](https://www.index.dev/skill-vs-skill/backend-graphql-vs-rest-vs-grpc)
- [What Backend Architecture Supports Scalable Multiplayer Games | Galaxy4Games](https://galaxy4games.com/en/knowledgebase/blog/what-backend-architecture-supports-scalable-multiplayer-games)
- [Game Database Architecture: Complete Backend Guide 2025 | Generalist Programmer](https://generalistprogrammer.com/tutorials/game-database-architecture-complete-backend-guide-2025)
- [DynamoDB, Postgres, Neptune? How to Pick the Right Tools for Your Cloud Architecture | Mutually Human](https://www.mutuallyhuman.com/dynamodb-postgres-neptune-how-to-pick-the-right-tools-for-your-cloud-architecture/)
- [Postgres vs. DynamoDB: Which Database to Choose | TestDriven.io](https://testdriven.io/blog/postgres-vs-dynamodb/)
- [How can Redis be used for a game server? | DragonflyDB](https://www.dragonflydb.io/faq/using-redis-for-game-server)
- [React Native API Integration Tutorial: Complete Guide 2025 | RN Example](https://reactnativeexample.com/react-native-api-integration-tutorial-complete-guide-2025/)
- [React Native REST API Integration | Instamobile](https://instamobile.io/blog/react-native-rest-api-integration/)
- [Best Practices for Error Handling in React Applications | UXCam](https://uxcam.com/blog/react-error-handling-best-practices/)
- [Wake Up Your App! Everything About Mobile Push Notifications in Expo React Native | Medium](https://medium.com/@rohandhalpe05/wake-up-your-app-everything-about-mobile-push-notifications-in-expo-react-native-100144faf7b6)
- [React Native Push Notifications: FCM, Expo & Production Guide | Courier](https://www.courier.com/blog/react-native-push-notifications-fcm-expo-guide)
- [Notifications - Expo Documentation](https://docs.expo.dev/versions/latest/sdk/notifications/)
- [Mobile Game Revenue 2026 – 2029 Report | Udonis](https://www.blog.udonis.co/mobile-marketing/mobile-games/mobile-game-revenue)
- [What Is Gacha? Understanding a Core Monetization Mechanism in Mobile Games | InsightTrackr](https://blog.insightrackr.com/en/docs/Gacha)
- [Game UI Database](https://www.gameuidatabase.com/)
- [expo-monorepo-example | GitHub](https://github.com/byCedric/expo-monorepo-example)
- [How I Finally Got a React Native Monorepo Working with Turbo, PNPM, and an Expo Shell | Medium](https://medium.com/code-sense/how-i-finally-got-a-react-native-monorepo-working-with-turbo-pnpm-and-an-expo-shell-after-c8afd85522ea)
- [Work with monorepos - Expo Documentation](https://docs.expo.dev/guides/monorepos/)
- [2025 Monorepo That Actually Scales: Turborepo + PNPM | Medium](https://medium.com/@TheblogStacker/2025-monorepo-that-actually-scales-turborepo-pnpm-for-next-js-ab4492fbde2a)
- [Securing Your React Native & Node.js App With SSL Pinning | Medium](https://medium.com/@ravibelwal/securing-your-react-native-node-js-app-with-ssl-pinning-f3a6c612c00b)
- [Ensuring Mobile Application Security with Expo | HackerOne](https://www.hackerone.com/blog/ensuring-mobile-application-security-expo)
- [react-native-app-security | GitHub](https://github.com/bamlab/react-native-app-security)
- [Building Secure Mobile Applications with React Native and Expo 2026 | Johal.in](https://johal.in/building-secure-mobile-applications-with-react-native-and-expo-for-cross-platform-development-2026/)
- [How to Implement SSL Pinning in React Native | OneUptime](https://oneuptime.com/blog/post/2026-01-15-react-native-ssl-pinning/view)
- [React Native | In-App Subscriptions Made Easy – RevenueCat](https://www.revenuecat.com/docs/getting-started/installation/reactnative)
- [Integrating RevenueCat into a React Native App for In-App Purchases | Addjam](https://addjam.com/blog/2024-07-01/integrating-revenuecat-into-react-native-for-iap/)
- [React Native In-App Purchases and Subscriptions with RevenueCat & Expo | Galaxies.dev](https://galaxies.dev/in-app-purchases-react-native-revenuecat)
- [Detox vs Maestro: Comparing Modern Mobile Testing Frameworks | Panto](https://www.getpanto.ai/blog/detox-vs-maestro)
- [How to Set Up End-to-End Testing for React Native with Maestro | OneUptime](https://oneuptime.com/blog/post/2026-01-15-react-native-maestro-testing/view)
- [Testing · React Native](https://reactnative.dev/docs/testing-overview)
- [From Unit to E2E: A Guide to Testing React Native TV in 2026 | Callstack](https://www.callstack.com/blog/testing-react-native-tv-apps)
- [EAS Build - Expo Documentation](https://docs.expo.dev/build/introduction/)
- [From Build to App Store: Deploying React Native Apps with EAS in 2026 | React Native Relay](https://reactnativerelay.com/article/from-build-to-app-store-complete-guide-deploying-react-native-apps-eas-2026)
- [Mobile DevOps with Expo EAS | Bitcot](https://www.bitcot.com/mobile-devops-with-expo-eas-a-streamlined-deployment-journey/)
- [Trigger builds from CI - Expo Documentation](https://docs.expo.dev/build/building-on-ci/)
- [State Management in 2026: Redux, Context API, and Modern Patterns | Nucamp](https://www.nucamp.co/blog/state-management-in-2026-redux-context-api-and-modern-patterns)
- [Zustand + React Query: A New Approach to State Management | Medium](https://medium.com/@freeyeon96/zustand-react-query-new-state-management-7aad6090af56)
- [Top 5 React State Management Tools Developers Actually Use in 2026 and Why | Syncfusion](https://www.syncfusion.com/blogs/post/react-state-management-libraries)
- [React Query as a State Manager in Next.js | GeekyAnts](https://geekyants.com/blog/react-query-as-a-state-manager-in-nextjs-do-you-still-need-redux-or-zustand)
- [Anti-Cheat in Gaming: The Definitive 2026 Player Guide | Eat Healthy 365](https://eathealthy365.com/anti-cheat-in-gaming-the-definitive-2026-player-guide/)
- [Analyzing Genshin Impact's Anticheat Module | Meeko Lab](https://research.meekolab.com/analyzing-genshin-impacts-anticheat-module)
- [React Native Offline First App Development Guide 2024 | Relevant Software](https://relevant.software/blog/react-native-offline-first/)
- [Building Offline-First React Native Apps with React Query and TypeScript | Whitespectre](https://www.whitespectre.com/ideas/how-to-build-offline-first-react-native-apps-with-react-query-and-typescript/)
- [How to Persist State with AsyncStorage and MMKV in React Native | OneUptime](https://oneuptime.com/blog/post/2026-01-15-react-native-asyncstorage-mmkv/view)
- [Better Session Management with Refresh Tokens | Passage](https://passage.1password.com/post/better-session-management-with-refresh-tokens)
- [JWT Token Lifecycle Management | Skycloak](https://skycloak.io/blog/jwt-token-lifecycle-management-expiration-refresh-revocation-strategies/)
- [How to Build a Secure Authentication System with JWT and Refresh Tokens | FreeCodeCamp](https://www.freecodecamp.org/news/how-to-build-a-secure-authentication-system-with-jwt-and-refresh-tokens/)
- [JWT Best Practices for Web & Mobile Apps | Duende](https://duendesoftware.com/learn/best-practices-using-jwts-with-web-and-mobile-apps)
- [JWT Tokens for Mobile Apps | Will Townsend](https://will.townsend.io/2024/jwt-tokens-mobile-apps)
- [react-native-fast-image | GitHub](https://github.com/DylanVann/react-native-fast-image)
- [How to Cache Images and Assets for Offline Use in React Native | OneUptime](https://oneuptime.com/blog/post/2026-01-15-react-native-image-caching/view)
- [Supercharge Your App's Image Performance with react-native-fast-image | Medium](https://medium.com/@harshitkishor2/supercharge-your-apps-image-performance-with-react-native-fast-image-3e9e1a74c141)
- [Supercharge Your React Native App Images: The Ultimate Fast Image Mastery Guide 2025 | Viewlytics](https://viewlytics.ai/blog/react-native-fast-image-best-practices)
- [API Rate Limiting Strategies: Preventing DDoS and Resource Exhaustion | APIsec](https://www.apisec.ai/blog/api-rate-limiting-strategies-preventing)
- [Rate limiting best practices | Cloudflare](https://developers.cloudflare.com/waf/rate-limiting-rules/best-practices/)
- [5 Key Tips for Enhancing API Security Against DDoS Attacks | API7](https://api7.ai/blog/5-tips-for-enhancing-api-security)
- [Rate Limiting and Throttling: Protecting Your API | API7](https://api7.ai/learning-center/api-101/rate-limiting-and-throttling)
- [What is rate limiting? | Cloudflare](https://www.cloudflare.com/learning/bots/what-is-rate-limiting/)
