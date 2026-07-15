# Social Next Best Action — Command Center

A proactive, agent-driven decision engine for a retail social-media team. It converts
near-real-time social signals into **ranked next-best-actions** — bucketed by urgency
(**Immediate / This Week / This Month**) — instead of waiting to be asked questions like a
passive chatbot.

The demo is built around a **fictional retail house-of-brands** — **Aeris** (beauty, home,
cleaning) and **Novo** (kitchen, cooking, beverage) — so it is safe to share and easy to
re-skin for any consumer/retail prospect. Everything is synthetic; there is no customer data
in this repository.

It answers two families of questions a social + media team faces every morning:

- **Social signals** — what is going viral, where is the audience spilling geographically,
  which products are about to stock out, and which creators are worth their fee.
- **Media investment** — budget reallocation ROI, the cost of inaction on an ascending
  trend, and ROAS variance across markets (US / UK / DE / FR / MX).

Under the hood it demonstrates a full Snowflake Cortex stack — **semantic views + Cortex
Analyst, Cortex Search, a Cortex Agent, `AI_COMPLETE` verification, Tasks, and a custom
React front end** — over a realistic, two-layer synthetic social feed.

---

## What this demo does

1. **Mirrors a real social-listening / creator-analytics vendor feed** (here called
   **SignalIQ**) — a two-layer model (physical `SOCIAL_POSTS_FLAT` + a dbt-style staging
   view `SOCIAL_POSTS`, with a deliberately **non-unique `POST_KEY`**) plus 90 days of
   first-party commerce, media, and inventory with *engineered* viral moments.
2. **Verifies product placement two ways** — Path A cross-checks the vendor's computer-vision
   detection against the tagged campaign product; Path B runs independent Cortex AI over the
   post content ("trust, but independently verify the vendor").
3. **Scores signals into decision metrics** — virality velocity/acceleration, geographic
   audience spillover, stockout risk, creator EMV/fee ROI (Renew/Watch/Drop), and market
   ROAS variance.
4. **Reasons over it with a Cortex Agent** — text-to-SQL over semantic views + search over
   content and playbooks + optional live web search.
5. **Produces ranked NBAs on a daily cadence** — written to a table the UI reads, with
   optional email/Slack alerts for Immediate items.
6. **Surfaces everything in a React command center** (PAT-authenticated) and, optionally,
   Snowflake Intelligence.

---

## Architecture

```mermaid
flowchart TB
  subgraph feed [1 - SignalIQ social feed 02a]
    FLAT["SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT (physical, JSON payloads, POST_KEY not unique)"]
    VIEWK["SIGNALIQ.SOCIAL_POSTS (staging view)"]
    DEDUP["SIGNALIQ_POSTS_DEDUP (latest row per POST_KEY)"]
    FLAT --> VIEWK
    FLAT --> DEDUP
  end
  subgraph fp [2 - First-party dims and facts 02]
    P["PRODUCTS 40 - Aeris and Novo"]
    M["MARKETS 9"]
    C["CREATORS 120"]
    VE["VIRAL_EVENTS 6"]
    SD["SALES_DAILY"]
    INV["INVENTORY_DAILY"]
    MS["MEDIA_SPEND_DAILY"]
  end
  subgraph mm [3 - Independent verification 03]
    PB["AI_COMPLETE over description/caption/hook"]
  end
  subgraph anl [4 - Analytics and scoring views 04]
    VC["VIRALITY_CURRENT"]
    AS["AUDIENCE_SPILLOVER"]
    CR["CREATOR_ROI"]
    CV["CONTENT_VERIFICATION"]
    MR["MARKET_ROI"]
  end
  subgraph sem [5 and 6 - Semantic and search]
    SV1["SV_SOCIAL_SIGNAL"]
    SV2["SV_MEDIA_INVESTMENT"]
    CS1["SOCIAL_CONTENT_SEARCH"]
    CS2["PLAYBOOK_SEARCH"]
  end
  subgraph agt [6 - Cortex Agent]
    AG{{"SOCIAL_NBA_AGENT (5 tools)"}}
  end
  subgraph orch [7 and 8 - NBA orchestration]
    NBA[("NBA_RECOMMENDATIONS")]
    TASK["TASK SOCIAL_NBA_DAILY_NBA"]
  end
  subgraph ui [Front end]
    RX["React command center (Vite + Express)"]
  end
  DEDUP --> anl
  fp --> anl
  DEDUP --> mm
  anl --> sem
  sem --> AG
  AG --> NBA
  TASK --> NBA
  NBA --> RX
  mm --> RX
  AG --> RX
```

The **same agent object** answers the scheduled briefing and the interactive chat. The
scheduled path uses a Programmatic Access Token (PAT); the interactive path uses the PAT
(React) or the logged-in session role (Snowflake Intelligence).

---

## Data model

All objects live in **`DEMO_DB`**, on warehouse **`SOCIAL_NBA_WH`**, across three schemas:
**`SIGNALIQ_INGESTION`** (raw physical), **`SIGNALIQ`** (staging view), and **`SOCIAL_NBA`**
(first-party dims/facts + analytics/agent).

### The SignalIQ social feed (`02a_signaliq_social.sql`)

A two-layer model that mirrors how a real social-listening vendor feed lands in Snowflake:

| Object | What it holds |
|---|---|
| `SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT` | Physical table with raw JSON payloads. **`POST_KEY` is non-unique** — duplicate-key rows with a later `SYNCED_AT` reproduce a common vendor grain. |
| `SIGNALIQ.SOCIAL_POSTS` | dbt-style staging **view** (drops payloads). Pass-through, **not deduped**. |
| `SIGNALIQ_INGESTION.SOCIAL_POSTS_PRODUCTS_FLAT` | Per-detected-product rows (frames visible, screen-time). |
| `SIGNALIQ_INGESTION.SOCIAL_POSTS_SPILLOVER_REGIONS_FLAT` | Per-region geographic spillover rows. |
| `SOCIAL_NBA.SIGNALIQ_POSTS_DEDUP` | Convenience view: latest record per `POST_KEY`. **Everything downstream reads this** so metrics are not double-counted. |

Representative feed columns: `POST_KEY`, `USERNAME`, `CREATOR_TIER`, `TOTAL_IMPRESSIONS`,
`EMV`, `FEE`, `PRODUCT_CONFIDENCE`, `PRODUCT_SCREEN_TIME_PCT`, `PRODUCTS_DENORMALIZED`,
`HOME_REGION`, `SPILLOVER_PCT`, `AI_DESCRIPTION`, `HOOK_TEXT`, and more.

### First-party tables (`02_synthetic_data.sql`)

| Table | What it holds |
|---|---|
| `PRODUCTS` | 40 SKUs across 4 segments (13 hero); brands Aeris / Novo |
| `MARKETS` | 5 US sub-regions + UK / DE / FR / MX |
| `CREATORS` | 120 creators (username, tier nano to elite, region); ids 1-4 are fictional named talent |
| `VIRAL_EVENTS` | 6 engineered trend curves (ascending / peak / tapering) |
| `SALES_DAILY` | Daily units/revenue per product x market x channel |
| `INVENTORY_DAILY` | On-hand + days-of-supply (dips during spikes) |
| `MEDIA_SPEND_DAILY` | Paid spend/impressions/clicks per product x market x channel |
| `NBA_RECOMMENDATIONS` | Ranked next-best-actions the UI reads |

**Realism techniques baked in:**
- **Non-unique `POST_KEY`** with `SYNCED_AT` — every aggregation dedupes via
  `QUALIFY ROW_NUMBER() OVER (PARTITION BY POST_KEY ORDER BY SYNCED_AT DESC)=1` (the
  `SIGNALIQ_POSTS_DEDUP` view handles this once, centrally).
- Creator tier is **deterministic** (`MOD(...)`) — avoids `RANDOM()` constant-folding.
- Viral events use a triangular multiplier curve peaking on `peak_date`, so trends genuinely
  ascend, peak, and taper.
- A share of posts deliberately tag a product **not** detected in the content, so Path A and
  Path B verification have real mismatches to catch.

### Analytics views (`04_analytics_scores.sql`) — computed on read

| View | Produces |
|---|---|
| `VIRALITY_CURRENT` | Latest virality + velocity (7d vs 30d) + acceleration + `is_trending`, `is_spilling`, `stockout_risk` |
| `AUDIENCE_SPILLOVER` | Geographic audience bleed (home to destination region) for demand routing |
| `CREATOR_ROI` | **EMV-to-fee** ratio with verdict — **Renew >= 6x / Watch 3-6x / Drop < 3x** |
| `CONTENT_VERIFICATION` | Path A discrepancy detection (claimed vs detected product) |
| `MARKET_ROI` | ROAS + ROI variance across markets + `daily_revenue_at_risk` |

> Canonical examples the demo leans on: **AeroBlade in US-Northeast** surfaces as *stockout
> risk + audience spilling abroad* (expedite + geo-route), and **LumaGlow in US-West** as
> *trending + well-stocked + spilling* (feed the flames + spin up localized creators).

---

## The AI / Cortex layer

- **Product verification (two paths)** — Path A cross-checks the claimed `CAMPAIGN_PRODUCT`
  against the vendor's detected `PRODUCTS_DENORMALIZED` + confidence + screen-time (no media
  needed). Path B runs `AI_COMPLETE` over `AI_DESCRIPTION` + `CAPTION` + `HOOK_TEXT` to
  independently judge whether the tagged product is the item shown.
- **Semantic views (`05_semantic_views.sql`)** — `SV_SOCIAL_SIGNAL` (virality, EMV, creator
  ROI, spillover, verification, stockout) and `SV_MEDIA_INVESTMENT` (spend, sales, ROAS,
  market ROI variance) for Cortex Analyst text-to-SQL.
- **Cortex Search (`06_search_and_agent.sql`)** — `SOCIAL_CONTENT_SEARCH` over post content,
  and `PLAYBOOK_SEARCH` over strategy/policy docs the agent cites.
- **The agent — `SOCIAL_NBA_AGENT`** — orchestrates 5 tools: `social_signal` +
  `media_investment` (text-to-SQL), `content_search` + `playbook_search` (Cortex Search),
  and `web_search`. It ranks actions, tags urgency, leads with the action, then the data
  justification, and cites the playbook by name.

---

## NBA orchestration & delivery

| Object | File | Role |
|---|---|---|
| `NBA_RECOMMENDATIONS` | 07 | Target table the UI reads |
| `GENERATE_NBA_BOOTSTRAP()` | 07 | In-DB `AI_COMPLETE` generator over 6 trigger types — zero external deps; reliable fallback |
| `GENERATE_DAILY_NBA()` | 07b | Calls the agent's `:run` REST endpoint with a PAT (production path) |
| `SEND_NBA_ALERTS()` | 08 | Pushes Immediate items to email + Slack webhook |
| `TASK SOCIAL_NBA_DAILY_NBA` | 08 | CRON schedule (created **SUSPENDED**) |

**Six trigger types:** `STOCKOUT`, `ASCENDING_TREND`, `AUDIENCE_SPILLOVER`, `TAPERING_TREND`,
`CREATOR_DROP`, `MARKET_UNDERPERFORMANCE`.

---

## Repository layout

```
social_next_best_action_command_center/
├── README.md                     ← this file
├── LICENSE
├── .gitignore
├── sql/
│   ├── 01_setup.sql              DB / schema / warehouse / stages
│   ├── 02_synthetic_data.sql     first-party dims/facts (PRODUCTS, MARKETS, CREATORS, ...)
│   ├── 02a_signaliq_social.sql   SignalIQ two-layer feed (FLAT table + staging view)
│   ├── 03_video_multimodal.sql   Path B independent Cortex verification
│   ├── 04_analytics_scores.sql   virality / spillover / creator-ROI / verification / market views
│   ├── 05_semantic_views.sql     SV_SOCIAL_SIGNAL, SV_MEDIA_INVESTMENT
│   ├── 06_search_and_agent.sql   content + playbook search + the Cortex Agent
│   ├── 07_nba_orchestration.sql  NBA table + in-DB bootstrap generator (6 triggers)
│   ├── 07b_agent_rest_nba.sql    agent-via-REST generator (PAT, EAI, network rule)
│   ├── 08_tasks_notifications.sql daily Task + email/Slack alerts
│   └── 09_live_simulation.sql    optional "live signal detected" demo trigger
└── social-nba-app/               React + Express front end
    ├── server/index.ts           Express API + agent SSE proxy
    ├── src/pages/*.tsx           6 pages
    └── .env.example              SNOWFLAKE_ACCOUNT, PAT, DB/SCHEMA, WH
```

---

## How to build / run it from scratch

### 1 · Provision Snowflake (run in order, as a role that can create objects)
```sql
@sql/01_setup.sql
@sql/02_synthetic_data.sql
@sql/02a_signaliq_social.sql
@sql/03_video_multimodal.sql
@sql/04_analytics_scores.sql
@sql/05_semantic_views.sql
@sql/06_search_and_agent.sql      -- creates SOCIAL_NBA_AGENT
@sql/07_nba_orchestration.sql     -- seeds NBA_RECOMMENDATIONS via bootstrap
```

### 2 · (Optional) wire the scheduled agent path
```sql
-- Edit the account host in 07b first, then:
ALTER SECRET DEMO_DB.SOCIAL_NBA.SOCIAL_NBA_PAT SET SECRET_STRING = '<your-PAT>';
@sql/07b_agent_rest_nba.sql
@sql/08_tasks_notifications.sql
-- ALTER TASK DEMO_DB.SOCIAL_NBA.SOCIAL_NBA_DAILY_NBA RESUME;   -- when ready
```

### 3 · Run the React app
```bash
cd social-nba-app
cp .env.example .env        # set SNOWFLAKE_ACCOUNT and SNOWFLAKE_PAT
npm install
npm run dev                 # Express :3001 + Vite :5173
```

---

## Sample questions the agent answers
- "What are the next three best actions for the social team this morning?"
- "Which products are going viral right now and are we about to stock out anywhere?"
- "What is the cost of inaction on the LumaGlow ascending trend if we don't add paid spend within 24 hours?"
- "What is the ROI variance across our markets and what should we do about Germany?"
- "Which products have their audience spilling into other countries, and where should we pre-position inventory?"

---

## Decision frameworks encoded in the agent

| Framework | Rule |
|---|---|
| **Feed / Divest / Boost** | Ascending → add paid within 24h · Peak → divest, redirect · Tapering → non-organic boost · Declining → stop |
| **Audience spillover** | `avg_spillover_pct >= 30%` → pre-position inventory + spin up localized creators in the destination region |
| **Stockout risk** | `velocity >= 1.5x` AND `days_of_supply < 14` → alert logistics same day; `< 7 days` during a spike = sev-1 |
| **Creator ROI (EMV/fee)** | Renew >= 6x · Watch 3-6x · Drop < 3x (named talent get a relaxed threshold for brand-halo value) |
| **Market investment** | Shift budget from lowest-ROAS to highest-ROAS markets, not uniform cuts |

---

## Customize this demo for your prospect

Everything below is designed to be swapped:

1. **Brands & products** — edit the `PRODUCTS` and `CREATORS` inserts in
   `sql/02_synthetic_data.sql` (and the `VIRAL_EVENTS` narratives) to your prospect's
   catalog. Keep the `PRODUCT_ID` / `MARKET_ID` / `CREATOR_ID` values so the rest of the
   pipeline still joins.
2. **Vendor name** — this repo uses a fictional **SignalIQ** feed. To rename, find/replace
   `SIGNALIQ` (schemas, view names) and `SignalIQ` (prose) across `sql/` and the app.
3. **Snowflake object names** — generic by default: database `DEMO_DB`, schema `SOCIAL_NBA`,
   warehouse `SOCIAL_NBA_WH`, agent `SOCIAL_NBA_AGENT`. Rename if your account has
   conventions.
4. **Logo & colors** — drop your wordmark at `social-nba-app/public/logo.svg`; edit the
   `brand` / `brand2` / `gold` / `mocha` tokens in `social-nba-app/tailwind.config.js`.
5. **Account & auth** — set `SNOWFLAKE_ACCOUNT` and `SNOWFLAKE_PAT` in
   `social-nba-app/.env`, and the account host in `sql/07b_agent_rest_nba.sql`.

---

## Notes & constraints

- **Non-unique `POST_KEY`** is intentional (it mirrors real vendor feeds) — always dedupe via
  the `SIGNALIQ_POSTS_DEDUP` view.
- **In-Snowflake REST loopback** for `GENERATE_DAILY_NBA()` can be blocked by account network
  policies; `RUN_DAILY_NBA()` automatically falls back to the in-DB `GENERATE_NBA_BOOTSTRAP()`.
  The React app's REST calls work from an allowlisted client IP.
- **No media is staged** — the feed's structured CV fields + JSON payloads provide
  product-in-content evidence without pixels, so pixel-level image verification is out of scope.
- All data is **synthetic**. No customer data is included in this repository.
