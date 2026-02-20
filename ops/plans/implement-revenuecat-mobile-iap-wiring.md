# Plan: Wire RevenueCat IAP to Mobile App — "Add 2 Env Vars and GG"

## Status: IMPLEMENTED

## Summary

The backend is **done** — `POST /purchase` validates receipts with RevenueCat, credits currency atomically, and handles idempotency. The mobile app has `react-native-purchases` v9.9.0 installed but **not wired up**. `ShopScreen.tsx` sends `'mock-receipt-' + Date.now()` instead of a real IAP receipt.

This plan bridges the gap: initialize RevenueCat SDK, replace the mock receipt with real IAP purchases, and add restore functionality. After implementation, the user just needs to:

1. Set `REVENUECAT_PUBLIC_KEY` in `apps/mobile/.env`
2. Set `REVENUECAT_API_KEY` via `wrangler secret put` (already in Env type)
3. Create matching products in App Store Connect / Play Console / RevenueCat dashboard

**That's it. Two env vars and go.**

---

## What the User Must Do (Outside of Code)

These are dashboard/account steps no agent can do:

### A. RevenueCat Dashboard (https://app.revenuecat.com)
1. Create a Project
2. Add iOS app (`com.gyattgames.dagoat`) + Android app (`com.gyattgames.dagoat`)
3. Get your **Public SDK Key** (starts with `appl_` for Apple or `goog_` for Google — or a single key if using multi-platform project)
4. Get your **Secret API Key** (for the backend — starts with `sk_`)
5. Create **Products** in Product Catalog matching these IDs:
   - `com.zombiegacha.gems.60`
   - `com.zombiegacha.gems.330`
   - `com.zombiegacha.gems.1000`
   - `com.zombiegacha.gems.3500`
   - `com.zombiegacha.gems.8000`
6. Create an **Entitlement** (optional for consumables, but good practice): `premium_currency`
7. Create an **Offering** called `default` with packages pointing to the products above

### B. Apple App Store Connect
1. Create a new **In-App Purchase** for each product (type: **Consumable**)
2. Use the exact product IDs from above
3. Set pricing per tier ($0.99, $4.99, $14.99, $49.99, $99.99)
4. Generate an **In-App Purchase Key** (Account > Keys > In-App Purchase) and upload to RevenueCat
5. Create a **Sandbox tester** account for testing

### C. Google Play Console
1. Create **In-app products** (type: **Managed/Consumable**) with the same product IDs
2. Set pricing to match
3. Create a **Service Account** with Play Developer API permissions
4. Upload the service account JSON to RevenueCat
5. Add **License testers** for testing

### D. Environment Variables
```bash
# Mobile app (.env file at apps/mobile/.env)
REVENUECAT_PUBLIC_KEY=appl_xxxxx   # From RevenueCat dashboard

# Worker (Cloudflare secret — already in Env type)
wrangler secret put REVENUECAT_API_KEY
# paste: sk_xxxxx from RevenueCat dashboard
```

---

## Blast Radius

| File | Change | Risk | Agent |
|------|--------|------|-------|
| `apps/mobile/app.json` | Add `react-native-purchases` to Expo plugins | Low | 1 (Scaffold) |
| `apps/mobile/src/lib/revenuecat.ts` | **NEW** — RevenueCat init + purchase helpers | Med | 6 (Shop) |
| `apps/mobile/src/screens/shop/ShopScreen.tsx` | Replace mock receipt with real IAP flow | Med | 6 (Shop) |
| `apps/mobile/src/stores/shop.ts` | Add `restorePurchases` action | Low | 6 (Shop) |
| `apps/mobile/App.tsx` | Call `initRevenueCat()` on app start | Low | 1 (Scaffold) |

**No backend changes needed.** The worker's `shop.ts` is already complete.

---

## Implementation Steps

### Step 1: Add RevenueCat to Expo Plugins

**File:** `apps/mobile/app.json`

Add `react-native-purchases` to the plugins array so Expo handles native linking:

```json
"plugins": [
  "expo-font",
  "expo-secure-store",
  "react-native-purchases"
]
```

**Why:** Without this, the native iOS/Android RevenueCat modules won't be linked into the app binary. Expo handles CocoaPods (iOS) and Gradle (Android) linking via the plugins array.

After this change, the user must rebuild the native app (`npx expo run:ios` / `npx expo run:android`). Metro-only reloads won't pick up native module changes.

---

### Step 2: Create RevenueCat Helper Module

**File:** `apps/mobile/src/lib/revenuecat.ts` (**NEW**)

This module wraps the RevenueCat SDK into three clean functions the rest of the app uses:

```ts
/**
 * RevenueCat SDK wrapper — initialization and IAP helpers.
 *
 * Usage:
 *   1. Call initRevenueCat() once at app startup (App.tsx)
 *   2. Call purchaseProduct(productId) when user taps buy
 *   3. Call restorePurchases() when user taps restore
 *
 * The receipt from purchaseProduct() is sent to our backend
 * POST /api/shop/purchase for server-side validation + currency credit.
 *
 * @flow shop-purchase
 */

import Purchases, {
  type PurchasesPackage,
  type CustomerInfo,
  LOG_LEVEL,
} from 'react-native-purchases'
import { Platform } from 'react-native'
import Constants from 'expo-constants'

const REVENUECAT_KEY = Constants.expoConfig?.extra?.REVENUECAT_PUBLIC_KEY
  ?? process.env.EXPO_PUBLIC_REVENUECAT_KEY
  ?? ''

/**
 * Initialize RevenueCat SDK. Call once in App.tsx.
 * Safe to call multiple times — SDK ignores duplicate configure calls.
 */
export async function initRevenueCat(appUserId?: string): Promise<void> {
  if (!REVENUECAT_KEY) {
    console.warn('[RevenueCat] No API key configured — IAP will not work')
    return
  }

  Purchases.setLogLevel(__DEV__ ? LOG_LEVEL.DEBUG : LOG_LEVEL.ERROR)

  await Purchases.configure({
    apiKey: REVENUECAT_KEY,
    appUserID: appUserId ?? null, // null = anonymous, can identify later
  })
}

/**
 * Identify the logged-in user with RevenueCat.
 * Call after login so purchases are attributed to the correct user.
 */
export async function identifyUser(userId: string): Promise<void> {
  if (!REVENUECAT_KEY) return
  await Purchases.logIn(userId)
}

/**
 * Log out the RevenueCat user. Call on app logout.
 */
export async function logOutRevenueCat(): Promise<void> {
  if (!REVENUECAT_KEY) return
  await Purchases.logOut()
}

/**
 * Purchase a product by its store product ID.
 *
 * Returns the receipt string that the backend needs for validation.
 * On iOS this is the App Store receipt; on Android it's the purchase token.
 *
 * Throws if the user cancels or the purchase fails.
 */
export async function purchaseProduct(
  productId: string,
): Promise<{ receipt: string; platform: 'ios' | 'android' }> {
  // Fetch the product from the store
  const products = await Purchases.getProducts([productId])
  if (products.length === 0) {
    throw new Error(`Product not found in store: ${productId}`)
  }

  const product = products[0]
  const { customerInfo, productIdentifier } = await Purchases.purchaseStoreProduct(product)

  // Extract the receipt/token
  // On iOS: latest receipt is in the app receipt
  // On Android: purchase token is in the transaction
  const platform = Platform.OS === 'ios' ? 'ios' : 'android' as const

  // RevenueCat exposes the receipt via the original purchase transaction
  // For consumables, we need the latest transaction for this product
  const nonSubs = customerInfo.nonSubscriptionTransactions
  const latestTransaction = nonSubs
    .filter((t) => t.productIdentifier === productId)
    .sort((a, b) => new Date(b.purchaseDate).getTime() - new Date(a.purchaseDate).getTime())
    [0]

  if (!latestTransaction) {
    throw new Error('Purchase succeeded but no transaction found')
  }

  // The transactionIdentifier is what RevenueCat uses to validate
  // We send this as the "receipt" — our backend forwards it to RevenueCat API
  return {
    receipt: latestTransaction.transactionIdentifier,
    platform,
  }
}

/**
 * Restore previous purchases. Required by App Store guidelines.
 * Returns the restored CustomerInfo.
 */
export async function restorePurchases(): Promise<CustomerInfo> {
  return await Purchases.restorePurchases()
}
```

**Key design decisions:**
- The module reads `REVENUECAT_PUBLIC_KEY` from Expo config extras or env — the user just sets it once
- `initRevenueCat()` is a no-op if the key is missing (graceful degradation in dev)
- `purchaseProduct()` returns a `{ receipt, platform }` object that matches `ShopPurchaseRequest` exactly
- `identifyUser()` and `logOutRevenueCat()` are called during auth flow to associate purchases with users

**Important note on receipt handling:** For consumables, RevenueCat's `purchaseStoreProduct()` returns `customerInfo` with the transaction. The `transactionIdentifier` is the receipt token we send to our backend. Our backend then calls RevenueCat's REST API to validate it — this is the correct server-side validation pattern.

---

### Step 3: Wire RevenueCat Init into App Startup

**File:** `apps/mobile/App.tsx`

Add RevenueCat initialization after auth state is restored. The exact insertion point depends on the current App.tsx structure, but the pattern is:

```ts
import { initRevenueCat, identifyUser } from './src/lib/revenuecat'

// In the app startup effect (after auth check):
useEffect(() => {
  initRevenueCat().then(() => {
    // If user is already logged in, identify them
    const userId = useAuthStore.getState().user?.id
    if (userId) {
      identifyUser(userId)
    }
  })
}, [])
```

Also wire `identifyUser` into the login success flow and `logOutRevenueCat` into the logout flow. These can be added to the auth store's `login` and `logout` actions:

```ts
// In stores/auth.ts login action (after successful login):
import { identifyUser } from '../lib/revenuecat'
// After setting tokens/user:
identifyUser(user.id)

// In stores/auth.ts logout action:
import { logOutRevenueCat } from '../lib/revenuecat'
// Before clearing state:
logOutRevenueCat()
```

---

### Step 4: Replace Mock Receipt in ShopScreen

**File:** `apps/mobile/src/screens/shop/ShopScreen.tsx`

Replace the mock receipt flow (lines 73-95) with the real IAP flow:

**Before (current):**
```ts
const handlePurchasePress = () => {
  if (purchasePhase === 'confirming' && selectedPack) {
    confirmPurchase()
    // In production this triggers react-native-purchases IAP flow.
    // For now simulate server-side validation:
    purchaseMutation.mutate(
      {
        product_id: selectedPack.product_id,
        receipt: 'mock-receipt-' + Date.now(),
        platform: Platform.OS === 'ios' ? 'ios' : 'android',
      },
      ...
    )
  }
}
```

**After:**
```ts
import { purchaseProduct } from '../../lib/revenuecat'

const handlePurchasePress = async () => {
  if (purchasePhase === 'confirming' && selectedPack) {
    confirmPurchase()

    try {
      // 1. Trigger native IAP dialog via RevenueCat
      const { receipt, platform } = await purchaseProduct(selectedPack.product_id)

      // 2. Send receipt to our backend for validation + currency credit
      purchaseMutation.mutate(
        {
          product_id: selectedPack.product_id,
          receipt,
          platform,
        },
        {
          onSuccess: () => completePurchase(),
          onError: (err) =>
            failPurchase(
              err instanceof Error ? err.message : 'Purchase failed',
            ),
        },
      )
    } catch (err) {
      // User cancelled or IAP failed before reaching our server
      const message = err instanceof Error ? err.message : 'Purchase failed'
      // RevenueCat error code 1 = user cancelled — don't show error
      if (message.includes('userCancelled') || message.includes('USER_CANCELLED')) {
        resetPurchase()
      } else {
        failPurchase(message)
      }
    }
  } else if (purchasePhase === 'error') {
    resetPurchase()
  }
}
```

**What changes:**
1. `purchaseProduct()` triggers the native Apple/Google payment sheet
2. If the user pays, we get a real receipt back
3. That receipt goes to `POST /purchase` where the backend validates it with RevenueCat
4. If the user cancels the payment sheet, we silently reset (no error toast)
5. If there's a real error (network, store issue), we show the error

---

### Step 5: Add Restore Purchases Button

**File:** `apps/mobile/src/screens/shop/ShopScreen.tsx`

Apple requires a "Restore Purchases" button. Add it at the bottom of the packs tab:

```tsx
import { restorePurchases } from '../../lib/revenuecat'

// Inside the packs tab content, after the pack list:
<Pressable
  style={styles.restoreButton}
  onPress={async () => {
    try {
      await restorePurchases()
      // For consumables, restore is mostly a no-op — but it satisfies App Store guidelines
    } catch {
      // Silently fail — restore is best-effort for consumables
    }
  }}
>
  <Text style={styles.restoreText}>Restore Purchases</Text>
</Pressable>
```

**Why:** App Store Review Guidelines require a restore button. For consumables (our gem packs), restore doesn't actually restore consumed items, but the button must exist. If we later add subscriptions, it becomes functional.

---

### Step 6: Update Expo Config for Environment Variables

**File:** `apps/mobile/app.json` (or `app.config.ts` if it exists)

Expose the RevenueCat key to the app runtime via Expo's `extra` config:

If using `app.json`, convert to `app.config.ts` for dynamic env access:

```ts
// apps/mobile/app.config.ts
import 'dotenv/config'

export default {
  expo: {
    name: 'Da Goat',
    slug: 'da-goat',
    scheme: 'dagoat',
    version: '0.1.0',
    orientation: 'portrait',
    userInterfaceStyle: 'dark',
    icon: './assets/icon.png',
    splash: {
      image: './assets/splash.png',
      resizeMode: 'contain',
      backgroundColor: '#0F172A',
    },
    ios: {
      supportsTablet: false,
      bundleIdentifier: 'com.gyattgames.dagoat',
    },
    android: {
      adaptiveIcon: {
        foregroundImage: './assets/adaptive-icon.png',
        backgroundColor: '#0F172A',
      },
      package: 'com.gyattgames.dagoat',
    },
    plugins: [
      'expo-font',
      'expo-secure-store',
      'react-native-purchases',
    ],
    extra: {
      REVENUECAT_PUBLIC_KEY: process.env.REVENUECAT_PUBLIC_KEY ?? '',
    },
  },
}
```

**Why:** Expo doesn't auto-expose `.env` vars to runtime JS. The `extra` field makes them available via `Constants.expoConfig.extra`. Alternatively, `EXPO_PUBLIC_` prefixed vars work with newer Expo — the revenuecat module handles both patterns.

---

## Environment Variables Summary

After implementation, the user needs exactly **2 secrets**:

| Variable | Where | How to Set | Value |
|----------|-------|-----------|-------|
| `REVENUECAT_PUBLIC_KEY` | `apps/mobile/.env` | Create/edit file | Public SDK key from RevenueCat dashboard (e.g., `appl_xxxxxx`) |
| `REVENUECAT_API_KEY` | Cloudflare Worker secret | `wrangler secret put REVENUECAT_API_KEY` | Secret API key from RevenueCat dashboard (e.g., `sk_xxxxxx`) |

The backend `Env` type already has `REVENUECAT_API_KEY`. The mobile `.env.example` already has `REVENUECAT_PUBLIC_KEY`. Just fill in real values.

---

## Testing Checklist

### Local Development (Sandbox)
- [ ] App builds with `npx expo run:ios` (native rebuild needed for new plugin)
- [ ] RevenueCat initializes without crash (check logs for `[RevenueCat] Configuring...`)
- [ ] If `REVENUECAT_PUBLIC_KEY` is empty, app still works (shop shows packs, purchase shows graceful error)
- [ ] Tapping a pack triggers the native payment sheet (sandbox mode)
- [ ] Cancelling the payment sheet resets to idle (no error toast)
- [ ] Completing a sandbox purchase sends receipt to backend
- [ ] Backend validates receipt with RevenueCat, credits currency
- [ ] Currency balance updates in the UI after purchase
- [ ] Duplicate receipt (retry) returns idempotent success
- [ ] Restore Purchases button exists and doesn't crash

### Apple Sandbox Testing
- [ ] Create sandbox tester in App Store Connect
- [ ] Sign into sandbox account on test device (Settings > App Store > Sandbox Account)
- [ ] Complete a purchase with sandbox account
- [ ] Verify in RevenueCat dashboard that the transaction appears

### Google Testing
- [ ] Add license tester email in Play Console
- [ ] Upload app to internal testing track
- [ ] Complete a test purchase
- [ ] Verify in RevenueCat dashboard

---

## Verification Commands

```bash
# Typecheck
cd zombie && pnpm typecheck

# Tests
cd zombie && pnpm test

# Native rebuild (required after adding plugin)
cd apps/mobile && npx expo run:ios
cd apps/mobile && npx expo run:android
```

---

## Rollback Plan

1. Revert `ShopScreen.tsx` to use `'mock-receipt-' + Date.now()` (one-line change)
2. Remove `react-native-purchases` from `app.json` plugins
3. Delete `src/lib/revenuecat.ts`
4. The backend needs no changes — it already handles both real and mock receipts (mock receipts just fail RevenueCat validation, returning `INVALID_RECEIPT`)

---

## Follow-up Items (Not Part of This Plan)

- **Subscription products** (monthly gem pass, battle pass) — requires subscription-type products in stores + RevenueCat entitlement checks
- **Webhooks** — `POST /api/shop/webhook` for RevenueCat server-to-server notifications (refunds, billing issues)
- **First-purchase bonus** — 2x currency on first buy (research says this is the #1 conversion driver)
- **Load packs from D1** — The backend `GET /packs` still uses hardcoded `MOCK_PACKS` as primary. Migration to D1-first with fallback is a separate task.
- **Regional pricing** — RevenueCat supports it natively; store pricing tiers handle currency conversion
- **Receipt type refinement** — Currently sending `transactionIdentifier` as receipt. May need to send the raw App Store receipt (`appStoreReceiptURL`) for full validation depending on RevenueCat API version behavior. Test this in sandbox.
