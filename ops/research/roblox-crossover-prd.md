# PRD: Roblox Advertising & Game Crossover Strategy

**Date:** 2026-02-17
**Status:** Research / Pre-Planning
**Owner:** Gyatt Games

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Roblox Platform Overview](#2-roblox-platform-overview)
3. [Advertising Options](#3-advertising-options)
4. [Crossover Architecture](#4-crossover-architecture)
5. [Case Studies](#5-case-studies)
6. [Anime/Gacha on Roblox — Proof of Market](#6-animegacha-on-roblox--proof-of-market)
7. [Audience & Content Rating](#7-audience--content-rating)
8. [Technical Implementation](#8-technical-implementation)
9. [Revenue Model](#9-revenue-model)
10. [Legal & Regulatory](#10-legal--regulatory)
11. [Cost Estimates](#11-cost-estimates)
12. [Strategic Recommendations](#12-strategic-recommendations)

---

## 1. Executive Summary

Roblox has 151M+ daily active users, a fast-growing 17-24 age segment, and a proven anime/gacha audience (Anime Vanguards became the #1 earning game within 10 days of launch). This PRD covers two independent capabilities:

- **Roblox Advertising** — Promoting Zombie Waifus to Roblox's audience via Immersive Ads, Sponsored Experiences, and the Homepage Feature
- **Roblox Crossover Experience** — Building a standalone Roblox game that shares accounts, rewards, and events with the mobile game

Either can be pursued independently. Advertising is low-effort/high-reach. A crossover experience is higher investment but creates a permanent player acquisition funnel.

---

## 2. Roblox Platform Overview

### Demographics (Q3 2025)

| Segment | % of DAU | Notes |
|---------|----------|-------|
| Under 13 | ~33% | Restricted to Minimal/Mild content by default |
| 13-17 | ~40% | Largest segment |
| 17-24 | ~25% | **Fastest-growing** (50%+ growth rate) |
| 25+ | ~19% | Spends 40% more than younger users |

- **Total DAU:** 151.5 million
- **Gender split:** 51% male / 46% female (unusually balanced for gaming)
- **Geography:** APAC 35.7%, Europe 22.4%, NA 17.2%
- **400+ brands** activated on Roblox by end of 2024 (nearly 2x YoY)
- **$922.8M** paid out to developers in 2024

### Gacha Audience Overlap

- Roblox's 17-24 segment directly overlaps with young gacha players (core gacha audience: 18-35)
- Roblox's 13-17 segment is the "on-ramp" — they discover gacha mechanics on Roblox before moving to mobile gacha
- Games like Anime Vanguards (179M+ visits) and Anime Defenders prove this audience exists and spends heavily on Roblox

---

## 3. Advertising Options

### 3.1 Immersive Ads

Ads placed inside 3D game worlds. Three formats:

| Format | Description | Pricing |
|--------|-------------|---------|
| **Image Ads** | Billboards/posters in-world | CPM ($6-$10 typical) |
| **Portal Ads** | Clickable gateways that teleport players to your experience | CPP (cost per play) |
| **Rewarded Video** | 6-30s opt-in video for in-game rewards (13+ only) | CPV15 (cost per 15s view) |

**Rewarded Video Performance (launched April 2025 w/ Google):**
- 90%+ completion rates
- 95%+ viewability
- 1,000+ brands active
- Partnership with Google Ad Manager for programmatic buying

### 3.2 Sponsored Experiences

Pay for your Roblox experience to appear in the "Sponsored" sort on the homepage and search results.

- Uses same Ads Manager bidding (CPM or CPP)
- Search Ads: bid on up to 10 keywords
- Home + Search placements now combined into unified campaigns

### 3.3 Homepage Feature (New — January 2026)

Premium CPM-based placement directly on the Roblox homepage. Currently in closed beta.

- Early testers: e.l.f., Sam's Club, Universal Pictures (FNAF 2)
- "Always-on" mode coming (365 days/year)
- Pricing: "Comparable to CPMs on other platforms for similar units"

### 3.4 Ads Manager Setup

1. Create Ad Account (13+ with verified email)
2. Purchase Ad Credits (credit card or Robux; 1 Ad Credit = 285 Robux)
3. Create campaign → choose objective (Awareness / Visits / Video Views)
4. Set budget (daily or lifetime, up to $300/day cap)
5. Configure targeting (location, age, gender, device, genre)
6. Set bid → launch

**Targeting options:**
- Location: up to 10 regions/countries
- Age: 13-17, 18-24, 25+
- Gender: All / Male / Female (gender targeting for 13-17 prohibited in Europe)
- Device: Mobile / Tablet / Desktop / Console
- Genre: targets users who favor selected game genres

### 3.5 Programmatic Buying Partners (January 2026)

- **Demand side:** Google Ad Manager, Amazon DSP, Liftoff
- **Supply side:** Index Exchange, Magnite, PubMatic

### 3.6 Cost Benchmarks

| Metric | Range | Notes |
|--------|-------|-------|
| Immersive Image CPM | $6-$10 | Standard for in-world placements |
| Virtual Event CPM | As low as $3 | Volume-driven |
| CPC (Robux campaigns) | 1-5 Robux/click | Variable, higher at peak times |
| Cost per engagement | Under $0.10 | Virtual world benchmark |
| Click rate vs web display | 4-6x higher | Immersive ads outperform traditional display |

### 3.7 Ad Policies — Key Restrictions

- **Under-13 users see NO ads** — brands must use `PolicyService:AreAdsAllowed` to hide ad units
- Prohibited content: R-rated media, political/religious content, crypto/NFTs, financial services, gambling
- Ads must be clearly labeled ("ad," "paid," or "sponsored")
- Age verification (facial) now mandatory globally (January 2026)

---

## 4. Crossover Architecture

### Option A: Advertising Only (Low Effort)

Promote the mobile game to Roblox's audience without building a Roblox experience.

```
┌─────────────────────────────────────────────┐
│         Roblox Ads Manager                   │
│  Rewarded Video / Image / Portal Ads         │
│  → Drive installs of Zombie Waifus mobile    │
└─────────────────────────────────────────────┘
```

**Pros:** Fast, cheap, measurable
**Cons:** No persistent presence, no cross-platform engagement

### Option B: Standalone Roblox Experience (Medium Effort)

Build a Roblox game inspired by Zombie Waifus, no account linking.

```
Mobile Game                    Roblox Experience
┌───────────────┐              ┌───────────────┐
│ Full game      │              │ Simplified TD  │
│ 20 characters  │  (separate)  │ 5-8 characters │
│ Deep systems   │              │ Basic gacha     │
│ IAP            │              │ Game passes     │
└───────────────┘              └───────────────┘
```

**Pros:** Brand awareness, audience building, standalone revenue
**Cons:** No synergy between platforms, players may not cross over

### Option C: Linked Crossover Experience (High Effort — Recommended)

Full cross-platform integration with shared accounts and rewards.

```
Mobile Game (Zombie Waifus)          Roblox Experience
┌─────────────────────────┐          ┌─────────────────────────┐
│  Full gacha game         │          │  Simplified tower        │
│  All 20 characters       │◄────────►│  defense / arena combat  │
│  Infection mechanic      │  OAuth   │  5-8 starter characters  │
│  Deep progression        │  + API   │  Simplified gacha (daily │
│  Shop / IAP              │          │  free pulls)             │
│                          │          │  "Unlock full roster in  │
│  "Link Roblox" button    │──────────│  the mobile game!"       │
│  Cross-platform rewards  │          │  Game passes for QoL     │
└─────────────────────────┘          └─────────────────────────┘
         │                                      │
         └──────────┬───────────────────────────┘
                    │
         ┌──────────▼──────────┐
         │  Zombie Waifus API  │
         │  (Fly.io)           │
         │  Account linking    │
         │  Reward verification│
         │  Cross-platform     │
         │  inventory sync     │
         └─────────────────────┘
```

**Pros:** Player acquisition funnel, shared events, cross-platform rewards drive engagement in both
**Cons:** Highest development cost, ongoing maintenance, moderation burden

---

## 5. Case Studies

### 5.1 Successful Crossovers

| Brand/IP | Type | Results | Key Lesson |
|----------|------|---------|------------|
| **Charli XCX x Dress to Impress** | Music artist x Roblox game | +41% daily visits (22M → 34M) | Themed content + visual overhaul drives massive spikes |
| **Lil Nas X Concert** | Virtual concert | 33M views, merch sales "near 8 figures", 820% merch increase | Live events + exclusive merch = explosive revenue |
| **Nike (NIKELAND)** | Brand world | Massive participation | Persistent world for brand loyalty |
| **Gucci Town** | Luxury brand world | One bag resold for $4,000+ (more than physical) | Digital scarcity creates real value |
| **Walmart** | Commerce integration | 28.8M visits | Real-world product sales through Roblox |
| **Superdrug** | Retail crossover | 1.2M visits, 15K in-store redemptions | Roblox → real-world conversion is possible |
| **Bomb Pop** | Brand activation | 20M virtual items sold (2x goal) | Simple mechanics, clear brand tie-in |
| **Mattel (Monster High)** | Self-published game | First self-published (vs licensed) | Trend: brands moving from licensing to publishing |

### 5.2 Failed Crossovers — What to Avoid

**My Hero Academia Ultimate (September 2025):**
- Gamefam Studios built official licensed MHA game for Roblox
- Used DMCA takedowns to remove fan-made MHA games (Anime Adventures had ~2B visits)
- Official game launched with **37% rating** and low player count
- Fan-made games had billions of combined visits; removing them created enormous backlash

**Key lessons:**
- Never launch by attacking the existing community
- Quality must match or exceed what fans already built
- Licensing alone doesn't guarantee success — the game has to be good

### 5.3 Roblox Platform Events (Cross-Game)

| Event | Format | Scale |
|-------|--------|-------|
| **The Hunt (2024/2025)** | Cross-game scavenger hunt | 15+ games, $1M grand prize (2025) |
| **The Classic (2024)** | Retro-themed cross-game event | 15 experiences with central hub |
| **The Takeover (Sept 2025)** | Crew-based teamwork event | Dozens of games, shared progression |

These events use `TeleportService` to move players between games and shared reward systems.

---

## 6. Anime/Gacha on Roblox — Proof of Market

### Top Anime Gacha Games

| Game | Visits | Revenue | Gacha Mechanics |
|------|--------|---------|-----------------|
| **Anime Vanguards** | 179M+ | #1 earner within 10 days of launch | Mythic pity: 400, Legendary pity: 50, Selection Banner (24h rotation) |
| **Anime Defenders** | Major | Top earner | Legendary pity: 50, Mythic pity: 400, 60-minute banner rotation |
| **Anime Adventures** | ~2B (pre-DMCA) | Major | Rates: R 50%, SR 15%, UR 5%, LR 1%, SCR 0.1% |
| **Blox Fruits** | 52.95B | Consistent top-5 | Anime-inspired (One Piece), not pure gacha |

### Common Patterns Across All Successful Roblox Gacha Games

1. **Pity system** — guarantee after X pulls (50 for rare, 400 for mythic is standard)
2. **Rotating banners** — 24h to 60-minute rotation creates urgency/FOMO
3. **Multiple rarity tiers** — 4-6 tiers from common to ultra-rare
4. **Tower defense or RPG combat** — characters are functional, not just collectible
5. **Shiny/variant system** — extra rarity layer for collectors
6. **Game passes for QoL** — 2x Luck, Auto-Farm, VIP, Shiny Hunter ($5-$15 range)
7. **Visible rates** — all successful games show pull probabilities transparently

### Revenue Benchmarks

| Game | Revenue |
|------|---------|
| Adopt Me! | $50M+ total (highest all-time) |
| Grow a Garden | $5M+/month net; $12M in May 2025 |
| Anime Vanguards | #1 earner within 10 days |

---

## 7. Audience & Content Rating

### Roblox Content Maturity System

| Rating | Age Access | What's Allowed |
|--------|-----------|----------------|
| **Minimal** | All ages | Occasional mild violence, light unrealistic blood |
| **Mild** | Most users | Repeated mild violence, heavy unrealistic blood |
| **Moderate** | 13+ (or parental consent for <13) | Moderate violence, light realistic blood, moderate fear |
| **Restricted** | 18+ ID-verified only | Strong violence, heavy realistic blood, romantic themes |

### Recommended Rating: Mild to Moderate (13+)

**Zombie themes:** Well-established on Roblox in the Mild category. Many popular zombie games exist. Stylized/cartoon art avoids issues.

**"Waifu" branding risk:** Roblox's AI moderation has flagged anime character designs that appear too sexualized, even when non-explicit. Automated false positives are a documented problem.

**Recommended adaptations for Roblox:**
- Rebrand from "Waifus" to "Heroines" or "Champions" on Roblox
- Keep character designs modest (no excessive skin, no romantic themes)
- Use the supernatural/elemental fighter framing
- Stylize zombie enemies as cartoony rather than horror
- Target "Mild" rating to access the largest audience

### Under-13 Restrictions (Critical)
- Under-9 users restricted to Minimal/Mild content by default (November 2024)
- Under-13 users see NO advertising
- Gender targeting for 13-17 prohibited in Europe
- Mandatory facial age verification rolled out globally January 2026

---

## 8. Technical Implementation

### 8.1 Roblox Studio & Luau

- **Platform:** Roblox Studio (Windows 10 1809+ or macOS 10.14+)
- **Language:** Luau (derived from Lua 5.1, with optional static typing)
- **Testing:** Must publish to test TeleportService; Studio testing is limited

### 8.2 Data & Persistence

| System | Purpose | Scope |
|--------|---------|-------|
| `DataStoreService` | Persistent key-value storage | Per-universe (shared across all places in one game) |
| `MemoryStoreService` | Ephemeral shared state (sorted maps, queues) | Per-universe, volatile |
| `HttpService` | HTTP calls to external APIs | Server-side only, rate-limited |

**Cross-universe data (Roblox ↔ mobile game):** Not natively supported. Requires an external backend accessed via `HttpService` — our Fly.io API.

### 8.3 Account Linking Flow

Roblox supports OAuth 2.0. The flow for cross-platform linking:

```
1. Player opens Zombie Waifus mobile app
2. Taps "Link Roblox Account"
3. OAuth 2.0 flow opens → player authorizes on Roblox
4. Backend stores: { game_user_id → roblox_user_id }
5. Player joins Roblox experience
6. Roblox server calls Fly.io API via HttpService with roblox_user_id
7. API returns linked account status + cross-platform rewards
8. Roblox game grants items/currency accordingly
```

**Important policy constraint:** Roblox requires promotional codes to be publicly accessible and freely redeemable. You CANNOT use private per-user codes. Account linking via OAuth is the correct approach.

### 8.4 Open Cloud API (External → Roblox)

| API | Use Case for Us |
|-----|-----------------|
| **Datastores v1 & v2** | Read/write player data from our backend |
| **Messaging Service v2** | Push events to game servers (e.g., "new banner live") |
| **User Inventory** | Validate item ownership |
| **Developer Products & Game Passes** | Programmatically manage monetization |
| **Webhooks** | Get notified of refunds, subscription changes |

### 8.5 Roblox Economy

| Mechanism | Description | Our Cut |
|-----------|-------------|---------|
| Game Passes | One-time purchase (VIP, 2x Luck) | 70% (in Robux) |
| Developer Products | Consumable (summon currency, rerolls) | 70% (in Robux) |
| Engagement Payouts | Premium subscriber time in our game | Variable |

**DevEx rate:** 350 Robux = $1 USD → effective take is ~$2.00 per 1,000 Robux spent

### 8.6 Key Limitation

There is **no SDK for embedding Roblox inside a non-Roblox game**. The integration is API-level only. The Roblox experience must be a standalone game that communicates with our backend.

---

## 9. Revenue Model

### 9.1 Roblox Experience Revenue Streams

| Stream | Description | Price Range |
|--------|-------------|-------------|
| **2x Luck Pass** | Doubles gacha rates | 499-799 Robux (~$6-$10) |
| **VIP Pass** | Exclusive perks, cosmetics | 799-1499 Robux (~$10-$19) |
| **Auto-Battle Pass** | AFK farming | 299-499 Robux (~$4-$6) |
| **Shiny Hunter Pass** | Increased shiny variant chance | 499 Robux (~$6) |
| **Summon Currency Packs** | Consumable pull currency | 99-999 Robux (~$1-$12) |
| **Engagement Payouts** | Premium subscriber playtime | Passive |
| **Rewarded Video Ads** | Opt-in ads for in-game rewards | eCPM $15-$25 |

### 9.2 Cross-Platform Revenue Synergies

- Roblox experience acts as a **free-to-play acquisition funnel** for the mobile game
- Players who link accounts get exclusive rewards in BOTH games
- Limited-time crossover events drive engagement spikes on both platforms
- "Unlock the full roster in the mobile game" messaging converts Roblox players to mobile installs

### 9.3 Revenue Projections (Rough)

Based on comparable anime gacha games on Roblox:

| Scenario | Monthly Robux Revenue | USD Equivalent (after DevEx) |
|----------|----------------------|------------------------------|
| Modest (100K DAU) | 5-15M Robux | $14K-$43K/mo |
| Good (500K DAU) | 25-75M Robux | $71K-$214K/mo |
| Breakout (1M+ DAU) | 100M+ Robux | $285K+/mo |

These are Roblox-side only. Cross-platform conversion to the mobile game (where ARPU is higher) adds additional revenue.

---

## 10. Legal & Regulatory

### 10.1 Roblox Policy on Gacha

- Simulated and actual gambling is **prohibited**
- Gacha/summoning mechanics are **tolerated and widespread** (Anime Vanguards is #1 earner)
- The distinction: **gacha for game characters = OK** vs. **casino-style Robux gambling = banned**

### 10.2 Legal Landscape

- Class action lawsuit filed against Roblox (September 2024) for gambling-like activities targeting minors
- University of Sydney study (2025) called Roblox spending "literally just child gambling"
- Global tightening: probability disclosure required in Taiwan, South Korea, China; gambling law enforcement in Belgium, Netherlands

### 10.3 Risk Mitigation

1. **Display pull rates transparently** (standard in all successful Roblox gacha games)
2. **Target 13+ (Moderate) rating** to avoid "children gambling" optics
3. **Implement pity system** (50 for rare, 400 for mythic — Roblox community expectation)
4. **Use in-game earnable currency** as primary summon resource (reduce pay-to-pull pressure)
5. **Consider making Roblox experience a funnel, not primary monetization** — generous free pulls on Roblox, deeper monetization on mobile

---

## 11. Cost Estimates

### 11.1 Roblox Advertising

| Campaign Type | Budget | Expected Reach |
|---------------|--------|----------------|
| Test campaign (Image Ads) | $500-$1,000 | 50K-100K impressions |
| Moderate push (Rewarded Video) | $5,000-$10,000/mo | 500K-1M views |
| Aggressive launch (Homepage Feature) | $20,000+/mo | Millions of impressions |

### 11.2 Roblox Experience Development

| Scope | Cost | Timeline |
|-------|------|----------|
| Basic TD with gacha (MVP) | $5,000-$10,000 | 4-8 weeks |
| Polished multiplayer with custom assets | $15,000-$25,000 | 2-4 months |
| Brand-quality activation (full crossover) | $30,000-$50,000 | 4-6 months |
| Freelance Roblox developer rate | $30-$120/hr | — |

### 11.3 Ongoing Costs

| Item | Monthly Cost |
|------|-------------|
| Roblox developer maintenance | $2,000-$5,000 |
| Content updates (new characters, events) | $3,000-$8,000 |
| Advertising budget | $5,000-$20,000 |
| Moderation/community management | $1,000-$3,000 |

---

## 12. Strategic Recommendations

### Phase 1: Advertising (Weeks 1-4)

**Goal:** Test Roblox as a player acquisition channel for the mobile game

1. Set up Roblox Ads Manager account
2. Create Rewarded Video ad (30s trailer of Zombie Waifus gameplay)
3. Target: 13-24 age bracket, mobile device users, anime/RPG genre fans
4. Budget: $2,000-$5,000 test campaign
5. Measure: install attribution, cost per install, retention of Roblox-sourced users

### Phase 2: Standalone Roblox MVP (Months 1-3)

**Goal:** Establish presence on Roblox with a simplified Zombie Waifus experience

1. Hire/contract a Roblox developer (via Brand Developer Directory or DevForum)
2. Build a tower defense game with 5-8 starter characters
3. Implement simplified gacha: daily free pulls, visible rates, pity at 50/400
4. Game passes: 2x Luck, VIP, Auto-Battle
5. Target "Mild" rating — rebrand to "Zombie Heroines" or "Undead Champions"
6. No account linking yet — standalone experience
7. Use Sponsored Experiences to drive initial traffic

### Phase 3: Cross-Platform Integration (Months 3-6)

**Goal:** Link Roblox and mobile game for shared rewards

1. Implement OAuth 2.0 account linking in the mobile app
2. Add Roblox-facing endpoints to the Fly.io API (reward verification, inventory sync)
3. Roblox experience calls our API via `HttpService` for linked accounts
4. Cross-platform rewards: play on Roblox → earn premium currency in mobile (and vice versa)
5. Exclusive characters/skins that require playing both platforms

### Phase 4: Live Events & Scaling (Ongoing)

**Goal:** Drive recurring engagement spikes on both platforms

1. Synchronized banner events (new character launches on mobile + Roblox simultaneously)
2. Roblox-exclusive mini-events that grant mobile game rewards
3. Participate in Roblox platform events (The Hunt, The Classic, etc.)
4. Commerce integration (Shopify) for physical merchandise
5. Scale advertising based on Phase 1 learnings

### Key Decisions Needed

| Decision | Options | Recommendation |
|----------|---------|----------------|
| Roblox branding | "Zombie Waifus" / "Zombie Heroines" / "Undead Champions" | "Undead Champions" (safest for Roblox moderation) |
| Development | In-house / Contract Roblox dev / Agency | Contract via Brand Developer Directory |
| Monetization focus | Roblox-heavy / Mobile-funnel / Balanced | Mobile-funnel (Roblox is generous/free, drives mobile installs) |
| Content rating | Mild / Moderate | Mild (largest audience), upgrade to Moderate if needed |
| Account linking | OAuth + API / No linking / Code redemption | OAuth + API (codes are policy-prohibited for private use) |

---

## Appendix A: Roblox Advertising Timeline (2025-2026)

| Date | Change |
|------|--------|
| April 2025 | Rewarded Video Ads launched + Google partnership |
| May 2025 | Commerce APIs (Shopify) + AMP program launched |
| September 2025 | Expanded Creator Hub tooling, earnings forecaster |
| November 2025 | Mandatory age verification announced |
| Late 2025 | Developer revenue share increased 8.5% |
| December 2025 | Models sellable on Creator Store |
| January 2026 | Homepage Feature ad format (beta); Classic Ads Manager deprecated; 5 new programmatic partners (Amazon DSP, Liftoff, Index Exchange, Magnite, PubMatic); Global age verification rollout |

## Appendix B: Roblox Open Cloud API Reference

| API | Purpose |
|-----|---------|
| Datastores v1 & v2 | Read/write player data externally |
| Ordered Datastores | Leaderboards |
| Messaging Service v2 | Push messages to game servers |
| Place Publishing | Automate deployments |
| User Inventory | Validate item ownership |
| Groups API | Manage group membership |
| Developer Products & Game Passes | Create/manage monetization |
| Assets API | Upload assets programmatically |
| Webhooks | Event notifications (refunds, etc.) |
| User Info | Query profiles |

## Appendix C: Sources

### Roblox Advertising
- [Roblox Advertising Playbook 2025](https://www.guptamedia.com/insights/roblox-advertising)
- [Roblox Ads Manager Docs](https://create.roblox.com/docs/production/promotion/ads-manager)
- [Roblox Immersive Ads Docs](https://create.roblox.com/docs/production/monetization/immersive-ads)
- [Roblox Rewarded Video Launch](https://about.roblox.com/newsroom/2025/04/roblox-scales-video-ads-partners-with-google)
- [Roblox Expands Ad Platform (Jan 2026)](https://about.roblox.com/newsroom/2026/01/roblox-expands-advertising-platform)
- [Roblox Homepage Feature at CES 2026](https://gamesbeat.com/roblox-reveals-new-homepage-feature-ad-format-at-ces/)
- [Advertising Standards](https://en.help.roblox.com/hc/en-us/articles/13722260778260-Advertising-Standards)
- [Brand Safety on Roblox](https://brands.roblox.com/brand-safety)

### Brand Partnerships & Crossovers
- [Roblox for Brands](https://brands.roblox.com/)
- [Brand Developer Directory](https://create.roblox.com/docs/creator-programs/brand-developer-directory)
- [Roblox Brand Activation Tracker 2025](https://www.futurecommerce.com/posts/roblox-brand-activation-tracker)
- [10 Roblox Brand Partnerships Engaging Gen Z](https://100cgi.com/blog/roblox-brand-experiences/)
- [Roblox Partner Program](https://digiday.com/marketing/how-robloxs-partner-program-is-helping-the-platform-assert-its-legitimacy-as-a-marketing-channel/)

### Anime/Gacha on Roblox
- [Anime Vanguards Surpasses Blox Fruits](https://beebom.com/anime-vanguards-surpasses-blox-fruits-top-earning-roblox-game/)
- [Anime Vanguards Banner Guide](https://www.droidgamers.com/guides/anime-vanguards-banner/)
- [Anime Defenders Banner Guide](https://www.gamezebo.com/walkthroughs/anime-defenders-banner/)

### MHA Case Study (What Not to Do)
- [MHA Ultimate Launch](https://finalweapon.net/2025/09/05/my-hero-academia-ultimate-launches-september-6-exclusively-on-roblox/)
- [Roblox DMCA Anime Games](https://www.sportskeeda.com/roblox-news/news-roblox-enforces-dmca-anime-games-face-danger)
- [Three Giant Roblox Games Disappear](https://www.pockettactics.com/anime-adventures/private)

### Technical
- [Open Cloud API](https://create.roblox.com/docs/cloud)
- [OAuth 2.0 Overview](https://create.roblox.com/docs/cloud/auth/oauth2-overview)
- [Commerce APIs / Shopify](https://create.roblox.com/docs/production/monetization/commerce-products)
- [HttpService Guide](https://devforum.roblox.com/t/a-guide-to-external-apis-http-requests/2575952)
- [Promo Offers Policy](https://en.help.roblox.com/hc/en-us/articles/10549651908244-Promo-Offers-for-Virtual-Rewards)

### Legal
- [Roblox Gambling Lawsuit](https://wjlta.com/2025/03/10/the-legal-implications-of-the-roblox-gambling-lawsuit/)
- [University of Sydney Study](https://www.sydney.edu.au/news-opinion/news/2025/03/24/literally-just-child-gambling-study-urges-swift-regulation-of-roblox.html)

### Revenue & Economics
- [Roblox Developer Payouts 2024](https://www.statista.com/statistics/1376672/roblox-developer-payout/)
- [Roblox Marketplace Fees](https://create.roblox.com/docs/marketplace/marketplace-fees-and-commissions)
- [Roblox Monetization Guide 2025](https://boostroom.com/blog/monetization-for-creators-gamepasses-dev-products)
- [How Much Does a Roblox Game Cost](https://game-ace.com/blog/how-much-does-it-cost-to-make-a-roblox-game/)
- [Grow a Garden $5M/Month](https://nwn.blogs.com/nwn/2025/05/roblox-grow-a-garden.html)
