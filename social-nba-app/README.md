# Aeris + Novo — Social Signal Engine (React Command Center)

A React + Express command center over a Cortex Agent that turns real-time social
signals into ranked next-best-actions for a retail social-media team.

> Aeris and Novo are **fictional retail brands** used for this demo. Rebrand
> freely — see the "Customize this demo" section in the [top-level README](../README.md).

## Pages
- **Command Center** (`/`) — today's NBAs in three urgency lanes (Immediate / This Week / This Month)
- **Signal Dashboard** (`/dashboard`) — headline KPIs + top product×market by momentum
- **Virality Radar** (`/virality`) — live product×market virality, trend, days-of-supply, spillover flags
- **Creator ROI** (`/influencers`) — Renew/Watch/Drop leaderboard (EMV vs fee)
- **Content Verification** (`/videos`) — AI product-in-content verification + semantic content search
- **Ask the Agent** (`/ask`) — chat with the same agent that writes the daily briefing

## Run
```bash
cd social-nba-app
cp .env.example .env          # then set SNOWFLAKE_ACCOUNT and SNOWFLAKE_PAT
npm install
npm run dev                   # Express API on :3001, Vite UI on :5173
```

`SNOWFLAKE_PAT` is a Programmatic Access Token for a role that can use
`SOCIAL_NBA_WH`, the semantic views, and the `SOCIAL_NBA_AGENT`.

## Backend
All Snowflake objects live in `DEMO_DB.SOCIAL_NBA` (see [`../sql/`](../sql/)). The Express
server (`server/index.ts`) talks to the Snowflake SQL API and the Cortex Agent `:run`
endpoint using the PAT — the same pattern the daily Task uses server-side. The browser
calls `/api/*`; Vite proxies to the Express server on `:3001`.

## Brand / theme
- Logo: drop your wordmark at `public/logo.svg` (falls back to a styled text lockup).
- Colors: edit the `brand` / `brand2` / `gold` / `mocha` tokens in `tailwind.config.js`.
