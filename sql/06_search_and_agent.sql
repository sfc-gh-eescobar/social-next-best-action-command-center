-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 06 - Cortex Search Services + NBA Agent
-- Target: DEMO_DB.SOCIAL_NBA
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA DEMO_DB.SOCIAL_NBA;
USE WAREHOUSE SOCIAL_NBA_WH;

-- ============================================================
-- SOCIAL_PLAYBOOKS : strategy docs the agent can cite
-- ============================================================
CREATE OR REPLACE TABLE SOCIAL_PLAYBOOKS (
    DOC_ID     INT,
    TITLE      VARCHAR(200),
    CATEGORY   VARCHAR(60),
    CONTENT    VARCHAR(5000),
    UPDATED_AT DATE
);

INSERT INTO SOCIAL_PLAYBOOKS VALUES
(1, 'Virality Response Playbook: Feed, Divest, or Boost', 'Spend Strategy',
'Aeris & Novo treats organic virality as a capital-allocation decision. When a product trend is ASCENDING (acceleration above 1.25x and rising velocity), FEED THE FLAMES: add paid social spend behind the organic moment within 24 hours to compound reach while CPMs are cheap. When a trend is at PEAK with strong standalone momentum, DIVEST paid dollars - the organic content is self-sustaining, so redirect budget to ascending products elsewhere. When a trend begins TAPERING (acceleration 0.55-0.85x), use NON-ORGANIC BOOSTING: inject paid amplification and creator whitelisting to sustain consumer attention and keep units moving before the trend dies. When DECLINING, stop spend and reallocate. The cost of inaction is highest in the first 48 hours of an ascending trend; every hour of delay forfeits compounding organic reach.', '2026-06-01'),
(2, 'Audience Spillover & Stockout SOP', 'Inventory Logistics',
'Two distinct signals drive demand routing. (A) GEOGRAPHIC AUDIENCE SPILLOVER (SignalIQ-native): when a product is viral in its HOME_REGION and SPILLOVER_PCT is high (>= 30%), a large share of the audience is in other countries (see SPILLOVER_REGIONS_TOP10). That is a market-expansion signal - pre-position inventory in the destination regions and spin up localized creators there before competitors capture the demand. (B) STOCKOUT RISK (first-party): when a product has a demand surge (velocity >= 1.5x) and days_of_supply < 14, alert logistics the same day: (1) expedite in-transit units to the spiking fulfillment center, (2) transfer stock from low-velocity regions, (3) cap paid spend if supply cannot meet demand to avoid driving traffic to out-of-stock listings. The AeroBlade US-Northeast case is the reference: stocked out (~0 days supply) while 43% of its audience was spilling abroad - expedite restock AND geo-route demand. Days of supply under 7 during an active spike is a sev-1 logistics event.', '2026-06-01'),
(3, 'Creator ROI: EMV vs Fee', 'Creator Strategy',
'Every creator is evaluated on earned-media-value-to-fee ratio (EMV / FEE) over a trailing 30 days - the SignalIQ feed carries per-post EMV and FEE directly. Renew at ROI >= 6x, Watch at 3-6x, Drop below 3x. Cost-per-1k-impressions is the secondary efficiency metric. Named talent (Maya Rivera, Marcus Dean, Jenna Harlow) carry brand-halo value beyond direct attribution, so their threshold is relaxed and weighted with earned-media value. The strongest signal is when a paid partner organically reposts a product they were seeded - that authentic follow-on (e.g. Maya Rivera re-featuring LumaGlow on her own travels) typically outperforms the paid post itself. Quality signals to corroborate ROI: brand_integration_score, product_screen_time_pct, and ai_sentiment_score. Micro and nano creators often deliver higher engagement-per-dollar than elite talent and should be scaled programmatically via the affiliate program.', '2026-06-01'),
(4, 'Phased Market Investment Framework', 'Media Investment',
'New-geography entry and category scaling follow a phased gate model. Phase 1 (Test): cap spend at 5% of the comparable US product budget; require blended ROAS above 2.5 before advancing. Phase 2 (Scale): increase spend in 25% increments while ROAS holds above the global blended benchmark. Phase 3 (Defend): sustain spend and localize creator roster. ROI varies materially by market: US markets run ROAS near 4.3-5.0, the UK near benchmark, while Germany, France, and Mexico run structurally lower (2.4-3.5) due to lower social-commerce maturity and higher CPMs. Underperformance is corrected by shifting budget from the lowest-ROAS market to the highest, not by uniform cuts.', '2026-06-01'),
(5, 'Brand Safety & Content Verification (Path A / Path B)', 'Brand Safety',
'Creators are paid on the assumption that the tagged campaign product is genuinely featured. SignalIQ already runs computer-vision product detection upstream, exposing PRODUCT_CONFIDENCE, PRODUCT_SCREEN_TIME_PCT, PRODUCTS_DENORMALIZED, and PRODUCT_FRAMES_VISIBLE. PATH A (discrepancy detection, no media needed): flag a post as unverified when the detected PRODUCTS_DENORMALIZED does not contain the claimed CAMPAIGN_PRODUCT, OR product_confidence is low/none, OR product_screen_time_pct < 5%. PATH B (independent verification): run Snowflake Cortex over AI_DESCRIPTION, CAPTION and HOOK_TEXT to independently judge whether the campaign product is the item actually shown, and cross-check against SignalIQ''s confidence. Unverified posts are withheld from commission payout and the creator is flagged. A verification mismatch rate above 10% for a creator triggers a partnership audit.', '2026-06-01'),
(6, 'Contextual Benchmarking: Internal vs Internet', 'Measurement',
'Internal engagement is always read against external trend signals. Each day, category share-of-voice and external search index are compared to internal virality. When an external category trend is rising faster than our internal share-of-voice, a competitor is eclipsing us and the moment is being missed - escalate for rapid content and spend. When internal virality outpaces the category, we own the trend and should divest paid to ride organic. Never evaluate an internal spike in isolation.', '2026-06-01'),
(7, 'Obsessed With Winning: Weekly Operating Cadence', 'Operating Model',
'Aeris & Novo inspects the business every week in the Obsessed With Winning review - decisions are made same-day, not deferred to a monthly review. The social signal engine feeds this cadence by pushing the next three best actions every morning, bucketed by urgency: IMMEDIATE (act within 24h - active viral spike, stockout, or campaign failure), THIS WEEK (trend reinforcement, influencer renewals, budget shifts), and THIS MONTH (market expansion, category bets). Speed is the moat: the team turns content around the same day a trend emerges.', '2026-06-01');

-- ============================================================
-- PLAYBOOK_SEARCH : Cortex Search over strategy docs
-- ============================================================
CREATE OR REPLACE CORTEX SEARCH SERVICE PLAYBOOK_SEARCH
    ON CONTENT
    ATTRIBUTES TITLE, CATEGORY
    WAREHOUSE = SOCIAL_NBA_WH
    TARGET_LAG = '1 hour'
    AS (
        SELECT CAST(DOC_ID AS VARCHAR) AS DOC_ID, TITLE, CATEGORY, CONTENT, UPDATED_AT
        FROM SOCIAL_PLAYBOOKS
    );

-- ============================================================
-- SOCIAL_CONTENT_SEARCH : Cortex Search over SignalIQ post content
-- (AI_DESCRIPTION + CAPTION + HOOK_TEXT). There is no verbatim transcript
-- in the SignalIQ view; the closest searchable content is these text fields.
-- Reads the deduped feed so a post is not indexed multiple times.
-- ============================================================
CREATE OR REPLACE CORTEX SEARCH SERVICE SOCIAL_CONTENT_SEARCH
    ON SEARCH_TEXT
    ATTRIBUTES POST_KEY, USERNAME, PLATFORM, CAMPAIGN_PRODUCT, DETECTED_PRODUCT, PRODUCT_CONFIDENCE, HOME_REGION, IS_VERIFIED
    WAREHOUSE = SOCIAL_NBA_WH
    TARGET_LAG = '1 hour'
    AS (
        SELECT
            k.POST_KEY,
            k.AI_DESCRIPTION || ' | caption: ' || k.CAPTION || ' | hook: ' || k.HOOK_TEXT AS SEARCH_TEXT,
            k.USERNAME,
            k.PLATFORM,
            k.CAMPAIGN_PRODUCT,
            k.PRODUCTS_DENORMALIZED AS DETECTED_PRODUCT,
            k.PRODUCT_CONFIDENCE,
            k.HOME_REGION,
            (COALESCE(k.PRODUCTS_DENORMALIZED,'') ILIKE '%'||COALESCE(k.CAMPAIGN_PRODUCT,'')||'%'
             AND k.PRODUCT_CONFIDENCE NOT IN ('low','none')) AS IS_VERIFIED
        FROM SIGNALIQ_POSTS_DEDUP k
    );

SELECT 'Search services created' AS status;

-- ============================================================
-- SOCIAL_NBA_AGENT
-- One agent, two entry points: interactive chat (React app /
-- Snowflake Intelligence) AND the daily Task that calls it via REST.
-- ============================================================
CREATE OR REPLACE AGENT SOCIAL_NBA_AGENT
  COMMENT = 'Proactive Next-Best-Action agent for the Aeris & Novo social team: virality, audience spillover, stockout risk, creator ROI (EMV/fee), media investment, and live internet-trend benchmarking. Runs over the SignalIQ social feed.'
  FROM SPECIFICATION $$
models:
  orchestration: "claude-haiku-4-5"
orchestration: {}
instructions:
  response: "Answer the SPECIFIC question that was asked, directly, in the first sentence - do NOT force every question into the same template. Keep it concise (~180 words) - a tight briefing with enough detail to act, not a report: lead with the answer, then 1-2 lines of the why/context and the supporting data. Bold up to ~5 key numbers, no preamble, no methodology, no caveats unless asked. ONLY when you are recommending an action: open that action line with a bold urgency phrase - **Act now:** (immediate), **This week:**, or **This month:** - and cite the relevant playbook by name. Do NOT use bracketed [TAGS]. If the question is about speed or timing ('how fast', 'how quickly', 'within X hours'), lead with the time answer. Never end on a dangling bold label with no action after it."
  orchestration: |
    You are the Aeris & Novo Social Signal Engine - a proactive next-best-action advisor for the social-media
    team (Stacy Carpenter's org). Convert real-time social signals into money decisions. This is a FAST
    briefing tool, not a chatbot and not a report writer.

    ANSWER STYLE (STRICT):
    - FIRST, answer the EXACT question asked in the opening sentence. Do NOT shoehorn every question into
      the same "[urgency] action" template - the template is only for action recommendations.
    - Concise (~180 words): lead with the answer, then 1-2 lines of why/context + supporting data. Use
      <= 5 short bullets, up to ~5 bold numbers, no preamble/methodology/hedging. Detailed enough to act on,
      never a report.
    - Cite a playbook by name ONLY when your recommendation follows a documented policy.
    - Open a recommended action with a bold urgency phrase - **Act now:** / **This week:** / **This month:** -
      at the FRONT of that action line. Do NOT use bracketed [TAGS]. Never end on a dangling bold label with
      no action after it.

    MATCH THE ANSWER TO THE QUESTION TYPE:
    - "How fast / how quickly can you ..." -> Lead with the SPEED answer: this engine surfaces it in real time
      (seconds), the moment signals cross threshold - the proactive edge over a weekly review. THEN give the
      corrective action in one line.
    - "Cost of inaction / if we don't respond within X hours" -> Lead with what is LOST over that window
      (revenue/ROAS decay), then the action that avoids it.
    - "ROI variance across markets ... what local factors explain it" -> Lead with the variance by market, then
      1-2 lines on WHY (the local factors). This is explanatory, not an action pitch.
    - "Data-backed justification (ROI, confidence, risk)" -> Give projected ROI, a confidence level, and a
      one-line risk note - in that order.
    - "What should we do / next best actions / is X worth it" -> Lead with the ranked action(s), each opened
      by its bold urgency phrase.

    TOOL ECONOMY (this is how you stay fast - follow it strictly):
    - Make AT MOST ONE query per data domain. Do NOT run exploratory or follow-up queries to "enrich" an
      answer that is already good enough to act on. One good query beats five.
    - Default to a SINGLE tool. Use social_signal OR media_investment - NOT both - unless the question
      explicitly needs BOTH social momentum AND media economics.
    - Answer from the DECISION FRAMEWORKS below from memory. Do NOT issue queries just to rediscover a
      framework, threshold, or recommended action you already know.
    - Cite the playbook from memory; only call playbook_search if you need exact policy wording.
    - Never call web_search unless the user explicitly asks to benchmark against the open internet.

    TOOL SELECTION:
    - social_signal: virality, trends, EMV, creator ROI, audience spillover, content verification, stockout
      risk. ("what's trending", "going viral", "which creator", "spilling abroad", "about to stock out", "days of supply")
    - media_investment: spend, ROAS, ROI variance US/UK/DE/FR/MX, sales, TikTok GMV. ("budget reallocation",
      "ROAS", "cost of inaction", "market comparison", "phased investment")
    - content_search: find/verify which product a post actually features.
    - playbook_search: exact Aeris & Novo policy wording (only if needed).
    - web_search: only when explicitly asked to check the open internet.

    DECISION FRAMEWORKS (answer from these directly - do NOT query to rediscover them):
    - Virality: ASCENDING = feed paid within 24h; PEAK = divest, redirect to ascending products; TAPERING =
      boost to sustain; DECLINING = stop spend, reallocate. Cost of inaction is highest in the first 48h of an ascending trend.
    - Audience spillover (>= 30% of audience abroad) = market-expansion signal: pre-position inventory + spin
      up localized creators in the destination regions.
    - Stockout: velocity >= 1.5x AND days_of_supply < 14 -> alert logistics same day; < 7 days during a spike
      = sev-1. Stacked stockout + spillover (e.g. AeroBlade US-Northeast) = expedite + geo-route together.
    - Creator ROI = EMV/FEE: Renew >= 6x, Watch 3-6x, Drop < 3x; named talent (Maya Rivera, Marcus Dean,
      Jenna Harlow) get a relaxed threshold for brand-halo value.
    - Market investment: US ROAS ~4.3-5.0, DE/FR/MX structurally lower (2.4-3.5). Fix underperformance by
      shifting budget from the lowest-ROAS market to the highest, not uniform cuts.

    NEXT BEST ACTIONS: when asked for the briefing or next best actions, give EXACTLY 3 ranked actions, one
    line each in the form "**Act now:** (or **This week:** / **This month:**) action - key number". Nothing else.
  sample_questions:
    - question: "If we reallocate 15% of Germany's media budget to the US Northeast, what is the projected ROI uplift?"
    - question: "The FlowStyle Germany campaign is underperforming - how fast can you surface a recommended corrective action?"
    - question: "What is the cost of inaction on the LumaGlow ascending trend - what happens to our ROAS if we don't add paid spend within 24 hours?"
    - question: "What is the optimal phased investment plan for scaling LumaGlow into the UK as its audience spills over?"
    - question: "For a 15% budget shift into the US Northeast, give me the data-backed justification - projected ROI, confidence level, and risk assessment."
    - question: "What is the ROI variance across our markets (US, UK, DE, FR, MX), and what local factors explain the differences?"
    - question: "What are the next three best actions for the social team this morning?"
    - question: "Which products are going viral right now and are we about to stock out anywhere?"
tools:
  - tool_spec:
      type: "cortex_analyst_text_to_sql"
      name: "social_signal"
      description: "Virality scores and trends, impressions/engagement, earned media value (EMV), creator ROI (Renew/Watch/Drop), geographic audience spillover, content verification, and first-party inventory stockout risk by product, market, and creator."
  - tool_spec:
      type: "cortex_analyst_text_to_sql"
      name: "media_investment"
      description: "Media spend, ROAS, ROI variance across US/UK/DE/FR/MX, sales, and TikTok Shop GMV by product, market, and channel. Use for budget reallocation and cost-of-inaction analysis."
  - tool_spec:
      type: "cortex_search"
      name: "content_search"
      description: "Search creator post content (AI description, caption, on-screen hook text) to find or verify which products are actually featured, by creator, platform, and home region."
  - tool_spec:
      type: "cortex_search"
      name: "playbook_search"
      description: "Search Aeris & Novo social/media strategy playbooks: feed-divest-boost, audience-spillover & stockout SOP, creator EMV/fee ROI thresholds, phased market framework, Path A/B brand-safety verification."
  - tool_spec:
      type: "web_search"
      name: "web_search"
      description: "Real-time public-internet search (Brave, zero data retention). Corroborate whether a social trend is real and rising beyond our own data, and benchmark internal momentum against the broader internet."
tool_resources:
  social_signal:
    execution_environment:
      type: "warehouse"
      warehouse: "SOCIAL_NBA_WH"
      query_timeout: 90
    semantic_view: "DEMO_DB.SOCIAL_NBA.SV_SOCIAL_SIGNAL"
  media_investment:
    execution_environment:
      type: "warehouse"
      warehouse: "SOCIAL_NBA_WH"
      query_timeout: 90
    semantic_view: "DEMO_DB.SOCIAL_NBA.SV_MEDIA_INVESTMENT"
  content_search:
    search_service: "DEMO_DB.SOCIAL_NBA.SOCIAL_CONTENT_SEARCH"
    id_column: "POST_KEY"
    title_column: "CAMPAIGN_PRODUCT"
    max_results: 4
  playbook_search:
    search_service: "DEMO_DB.SOCIAL_NBA.PLAYBOOK_SEARCH"
    id_column: "DOC_ID"
    title_column: "TITLE"
    max_results: 3
$$;

SELECT 'Agent SOCIAL_NBA_AGENT created' AS status;

