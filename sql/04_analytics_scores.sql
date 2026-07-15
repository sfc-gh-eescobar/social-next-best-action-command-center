-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 04 - Analytics / Scoring Layer  (SignalIQ-aligned)
-- Target: DEMO_DB.SOCIAL_NBA
-- ============================================================
-- Live views over the SignalIQ feed + first-party commerce/media that turn
-- raw signals into the decision metrics the agent reasons over.
--   * VIRALITY_DAILY      - daily virality time series per product x market
--   * VIRALITY_CURRENT     - latest virality + audience spillover + STOCKOUT risk
--   * AUDIENCE_SPILLOVER   - geographic audience bleed (SignalIQ-native demand routing)
--   * CREATOR_ROI          - EMV-to-FEE ROI with Renew/Watch/Drop verdict
--   * CONTENT_VERIFICATION - Path A product-in-content discrepancy detection
--   * MARKET_ROI           - ROAS + ROI variance across US/UK/DE/FR/MX + cost of inaction
-- IMPORTANT: SignalIQ POST_KEY is NOT unique. Every read of SOCIAL_POSTS_FLAT
-- dedupes with QUALIFY ROW_NUMBER() OVER (PARTITION BY POST_KEY ORDER BY SYNCED_AT DESC)=1.
-- Analytics joins use the ingestion-table carry-through keys (_PRODUCT_ID/_MARKET_ID),
-- which map each SignalIQ campaign post to Aeris & Novo's internal product/market dims.
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA DEMO_DB.SOCIAL_NBA;
USE WAREHOUSE SOCIAL_NBA_WH;

-- Reusable deduped projection of the SignalIQ feed (latest record per POST_KEY)
CREATE OR REPLACE VIEW SIGNALIQ_POSTS_DEDUP AS
SELECT
    POST_KEY, _PRODUCT_ID AS PRODUCT_ID, _MARKET_ID AS MARKET_ID, _CREATOR_ID AS CREATOR_ID,
    _EVENT_ID AS EVENT_ID, _IS_MISMATCH AS IS_MISMATCH,
    PLATFORM, USERNAME, POST_TYPE, UPLOADED_AT, DATE(UPLOADED_AT) AS UPLOADED_DATE,
    TOTAL_IMPRESSIONS, PAID_IMPRESSIONS_EST, ORGANIC_IMPRESSIONS_EST,
    TOTAL_LIKES, TOTAL_COMMENTS, TOTAL_SHARES, TOTAL_SAVES, TOTAL_WEIGHTED_ENGAGEMENTS,
    ENGAGEMENT_RATE, WER, EMV, FEE, PERFORMANCE_RATIO,
    CAMPAIGN_PRODUCT, PRODUCT_NAME, PRODUCTS_DENORMALIZED, PRODUCT_CONFIDENCE,
    PRODUCT_SCREEN_TIME_PCT, BRAND_INTEGRATION_SCORE, AI_SENTIMENT_SCORE,
    AI_DESCRIPTION, CAPTION, HOOK_TEXT,
    HOME_REGION, HOME_REGION_PCT, SPILLOVER_PCT, SPILLOVER_COUNTRIES,
    SPILLOVER_TOTAL_COMMENTERS, SPILLOVER_REGIONS_TOP10
FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT
QUALIFY ROW_NUMBER() OVER (PARTITION BY POST_KEY ORDER BY SYNCED_AT DESC) = 1;

-- ============================================================
-- VIRALITY_DAILY : daily score series per product x market
-- velocity = 7d impressions vs 30d baseline; acceleration = last 3d vs prior
-- ============================================================
CREATE OR REPLACE VIEW VIRALITY_DAILY AS
WITH daily AS (
    SELECT product_id, market_id, uploaded_date AS score_date,
        SUM(total_impressions) AS impressions,
        SUM(total_likes + total_comments + total_shares + total_saves) AS engagements,
        SUM(emv) AS emv
    FROM SIGNALIQ_POSTS_DEDUP
    GROUP BY 1,2,3
),
roll AS (
    SELECT d.*,
        SUM(impressions) OVER (PARTITION BY product_id, market_id ORDER BY score_date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS impressions_7d,
        AVG(impressions) OVER (PARTITION BY product_id, market_id ORDER BY score_date ROWS BETWEEN 37 PRECEDING AND 8 PRECEDING) AS baseline_daily_30d,
        SUM(impressions) OVER (PARTITION BY product_id, market_id ORDER BY score_date ROWS BETWEEN 1 PRECEDING AND CURRENT ROW) AS impressions_48h,
        AVG(impressions) OVER (PARTITION BY product_id, market_id ORDER BY score_date ROWS BETWEEN 7 PRECEDING AND 2 PRECEDING) AS prior_daily_avg
    FROM daily d
),
scored AS (
    SELECT *,
        DIV0(impressions_7d, NULLIFZERO(baseline_daily_30d * 7)) AS velocity_ratio,
        DIV0(impressions_48h / 2.0, NULLIFZERO(prior_daily_avg)) AS accel_ratio
    FROM roll
)
SELECT product_id, market_id, score_date, impressions, engagements, emv,
    impressions_7d, ROUND(baseline_daily_30d) AS baseline_daily_30d,
    ROUND(velocity_ratio, 2) AS velocity_ratio,
    ROUND(accel_ratio, 2) AS accel_ratio,
    ROUND(LEAST(100, GREATEST(0, 100 * (1 - 1/(1 + velocity_ratio/3.0))))) AS virality_score,
    CASE
        WHEN accel_ratio >= 1.3 THEN 'Ascending'
        WHEN accel_ratio >= 0.9 THEN 'Peak'
        WHEN accel_ratio >= 0.6 THEN 'Tapering'
        ELSE 'Declining'
    END AS trend_direction
FROM scored;

-- ============================================================
-- VIRALITY_CURRENT : current-state per product x market.
-- Combines virality velocity, SignalIQ audience spillover, and first-party
-- inventory STOCKOUT risk - the core daily decision signal.
-- ============================================================
CREATE OR REPLACE VIEW VIRALITY_CURRENT AS
WITH daily AS (
    SELECT product_id, market_id, uploaded_date AS d,
        SUM(total_impressions) AS impressions,
        SUM(total_likes+total_comments+total_shares+total_saves) AS engagements,
        SUM(emv) AS emv
    FROM SIGNALIQ_POSTS_DEDUP GROUP BY 1,2,3
),
win AS (
    SELECT product_id, market_id,
        SUM(IFF(d >= DATEADD('day',-6,CURRENT_DATE()), impressions, 0)) AS impressions_7d,
        SUM(IFF(d >= DATEADD('day',-6,CURRENT_DATE()), engagements, 0)) AS engagements_7d,
        SUM(IFF(d >= DATEADD('day',-6,CURRENT_DATE()), emv, 0)) AS emv_7d,
        AVG(IFF(d BETWEEN DATEADD('day',-37,CURRENT_DATE()) AND DATEADD('day',-8,CURRENT_DATE()), impressions, NULL)) AS baseline_daily_30d,
        SUM(IFF(d >= DATEADD('day',-2,CURRENT_DATE()), impressions, 0)) / 3.0 AS avg_last3,
        SUM(IFF(d BETWEEN DATEADD('day',-6,CURRENT_DATE()) AND DATEADD('day',-3,CURRENT_DATE()), impressions, 0)) / 4.0 AS avg_prev4
    FROM daily GROUP BY 1,2
),
scored AS (
    SELECT *,
        DIV0(impressions_7d, NULLIFZERO(baseline_daily_30d * 7)) AS velocity_ratio,
        DIV0(avg_last3, NULLIFZERO(avg_prev4)) AS accel_ratio
    FROM win
),
spill AS (
    SELECT product_id, market_id,
        AVG(spillover_pct) AS avg_spillover_pct,
        MAX(spillover_countries) AS spillover_countries
    FROM SIGNALIQ_POSTS_DEDUP
    WHERE uploaded_date >= DATEADD('day',-7,CURRENT_DATE())
    GROUP BY 1,2
),
inv AS (
    SELECT product_id, market_id, days_of_supply, units_on_hand, units_in_transit, reorder_flag
    FROM INVENTORY_DAILY
    QUALIFY ROW_NUMBER() OVER (PARTITION BY product_id, market_id ORDER BY snapshot_date DESC) = 1
)
SELECT
    s.product_id, p.product_name, p.brand, p.segment, p.is_hero,
    s.market_id, m.market_name, m.country_code, m.fulfillment_center,
    CURRENT_DATE() AS score_date, s.impressions_7d, s.engagements_7d, ROUND(s.emv_7d) AS emv_7d,
    ROUND(s.velocity_ratio, 2) AS velocity_ratio,
    ROUND(s.accel_ratio, 2) AS accel_ratio,
    ROUND(s.virality_score_calc) AS virality_score,
    CASE
        WHEN s.velocity_ratio < 1.2 AND s.accel_ratio < 0.7 THEN 'Declining'
        WHEN s.accel_ratio >= 1.25 THEN 'Ascending'
        WHEN s.accel_ratio >= 0.85 THEN 'Peak'
        WHEN s.accel_ratio >= 0.55 THEN 'Tapering'
        ELSE 'Declining'
    END AS trend_direction,
    ROUND(COALESCE(sp.avg_spillover_pct,0), 2) AS avg_spillover_pct,
    COALESCE(sp.spillover_countries,0) AS spillover_countries,
    inv.days_of_supply, inv.units_on_hand, inv.units_in_transit, inv.reorder_flag,
    (s.virality_score_calc >= 50 AND s.velocity_ratio >= 1.8) AS is_trending,
    (COALESCE(sp.avg_spillover_pct,0) >= 0.30) AS is_spilling,
    -- stockout risk fires on any meaningful demand surge with thin supply, not
    -- only full "viral" status: a spike past peak can still strand demand.
    (s.velocity_ratio >= 1.5 AND inv.days_of_supply < 14) AS stockout_risk
FROM (SELECT *, LEAST(100, GREATEST(0, 100 * (1 - 1/(1 + velocity_ratio/3.0)))) AS virality_score_calc FROM scored) s
JOIN PRODUCTS p ON p.product_id = s.product_id
JOIN MARKETS m ON m.market_id = s.market_id
LEFT JOIN spill sp ON sp.product_id = s.product_id AND sp.market_id = s.market_id
LEFT JOIN inv ON inv.product_id = s.product_id AND inv.market_id = s.market_id;

-- ============================================================
-- AUDIENCE_SPILLOVER : SignalIQ-native geographic audience bleed.
-- A product viral in its HOME_REGION whose audience is spilling into other
-- countries = a market-expansion / demand-routing signal. Pre-position
-- inventory + spin up localized creators in the destination regions.
-- ============================================================
CREATE OR REPLACE VIEW AUDIENCE_SPILLOVER AS
WITH dedup AS (
    SELECT POST_KEY, _PRODUCT_ID AS product_id, HOME_REGION, TOTAL_IMPRESSIONS,
           SPILLOVER_TOTAL_COMMENTERS, SPILLOVER_REGIONS_TOP10
    FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT
    WHERE DATE(UPLOADED_AT) >= DATEADD('day',-14,CURRENT_DATE())
    QUALIFY ROW_NUMBER() OVER (PARTITION BY POST_KEY ORDER BY SYNCED_AT DESC) = 1
),
exploded AS (
    SELECT d.product_id, d.home_region,
        sr.value:region::STRING AS spillover_region,
        sr.value:pct::FLOAT     AS spillover_region_pct,
        d.total_impressions
    FROM dedup d, LATERAL FLATTEN(input => d.spillover_regions_top10) sr
)
SELECT
    e.product_id, p.product_name, p.brand, p.segment,
    e.home_region, e.spillover_region,
    COUNT(*) AS posts_14d,
    ROUND(AVG(e.spillover_region_pct), 3) AS avg_region_share,
    ROUND(SUM(e.total_impressions * e.spillover_region_pct)) AS est_spillover_impressions
FROM exploded e
JOIN PRODUCTS p ON p.product_id = e.product_id
WHERE e.spillover_region <> e.home_region
GROUP BY 1,2,3,4,5,6
HAVING SUM(e.total_impressions * e.spillover_region_pct) > 0
ORDER BY est_spillover_impressions DESC;

-- ============================================================
-- CREATOR_ROI : earned-media-value vs fee (trailing 30d).
-- Uses SignalIQ-native EMV / FEE plus first-party deal fees.
-- ============================================================
CREATE OR REPLACE VIEW CREATOR_ROI AS
WITH perf AS (
    SELECT creator_id,
        COUNT(*) AS posts,
        SUM(total_impressions) AS total_impressions,
        SUM(emv) AS total_emv,
        SUM(fee) AS post_fees
    FROM SIGNALIQ_POSTS_DEDUP
    WHERE uploaded_date >= DATEADD('day', -30, CURRENT_DATE())
    GROUP BY 1
),
deals AS (
    SELECT creator_id, SUM(total_fee) AS deal_fees FROM CREATOR_DEALS GROUP BY 1
)
SELECT
    c.creator_id, c.username, c.display_name, c.creator_tier, c.follower_count,
    c.contract_type, c.is_named_talent, c.primary_segment, c.creator_region,
    COALESCE(perf.posts, 0) AS posts_30d,
    COALESCE(perf.total_impressions, 0) AS impressions_30d,
    ROUND(COALESCE(perf.total_emv, 0)) AS emv_30d,
    -- cost basis: actual deal fees if present, else summed per-post fees, else 1 month retainer
    ROUND(GREATEST(COALESCE(NULLIF(d.deal_fees,0), NULLIF(perf.post_fees,0), c.monthly_fee),1)) AS cost_30d,
    ROUND(DIV0(GREATEST(COALESCE(NULLIF(d.deal_fees,0), NULLIF(perf.post_fees,0), c.monthly_fee),1) * 1000, NULLIFZERO(perf.total_impressions)), 2) AS cost_per_1k_impressions,
    ROUND(DIV0(perf.total_emv, NULLIFZERO(GREATEST(COALESCE(NULLIF(d.deal_fees,0), NULLIF(perf.post_fees,0), c.monthly_fee),1))), 2) AS roi_ratio,
    CASE
        WHEN DIV0(perf.total_emv, NULLIFZERO(GREATEST(COALESCE(NULLIF(d.deal_fees,0), NULLIF(perf.post_fees,0), c.monthly_fee),1))) >= 6 THEN 'Renew'
        WHEN DIV0(perf.total_emv, NULLIFZERO(GREATEST(COALESCE(NULLIF(d.deal_fees,0), NULLIF(perf.post_fees,0), c.monthly_fee),1))) >= 3 THEN 'Watch'
        ELSE 'Drop'
    END AS verdict
FROM CREATORS c
LEFT JOIN perf  ON perf.creator_id = c.creator_id
LEFT JOIN deals d ON d.creator_id = c.creator_id;

-- ============================================================
-- CONTENT_VERIFICATION : Path A product-in-content discrepancy detection.
-- Cross-checks the CLAIMED campaign product against SignalIQ's CV-DETECTED
-- products + confidence + screen-time. Unverified posts are withheld from
-- commission payout (per the verification playbook).
-- ============================================================
CREATE OR REPLACE VIEW CONTENT_VERIFICATION AS
SELECT
    k.POST_KEY, k.PLATFORM, k.USERNAME, k.POST_TYPE,
    k.PRODUCT_ID, m.market_name, m.country_code,
    k.CAMPAIGN_PRODUCT, k.PRODUCTS_DENORMALIZED, k.PRODUCT_CONFIDENCE,
    k.PRODUCT_SCREEN_TIME_PCT, k.BRAND_INTEGRATION_SCORE, k.TOTAL_IMPRESSIONS, ROUND(k.EMV) AS EMV,
    k.AI_DESCRIPTION, k.CAPTION, k.HOOK_TEXT,
    NOT (COALESCE(k.PRODUCTS_DENORMALIZED,'') NOT ILIKE '%'||COALESCE(k.CAMPAIGN_PRODUCT,'')||'%'
         OR k.PRODUCT_CONFIDENCE IN ('low','none')
         OR COALESCE(k.PRODUCT_SCREEN_TIME_PCT,0) < 0.05) AS IS_VERIFIED,
    CASE
        WHEN COALESCE(k.PRODUCTS_DENORMALIZED,'') NOT ILIKE '%'||COALESCE(k.CAMPAIGN_PRODUCT,'')||'%' THEN 'detected product differs from tagged campaign product'
        WHEN k.PRODUCT_CONFIDENCE IN ('low','none') THEN 'low detection confidence'
        WHEN COALESCE(k.PRODUCT_SCREEN_TIME_PCT,0) < 0.05 THEN 'product on screen <5% of video'
        ELSE NULL
    END AS MISMATCH_REASON
FROM SIGNALIQ_POSTS_DEDUP k
JOIN MARKETS m ON m.market_id = k.MARKET_ID;

-- ============================================================
-- MARKET_ROI : ROAS + variance across markets + cost of inaction
-- Answers the Smart Investments slide's geo ROI-variance questions.
-- ============================================================
CREATE OR REPLACE VIEW MARKET_ROI AS
WITH spend AS (
    SELECT m.market_id, m.market_name, m.country_code,
        SUM(md.spend) AS total_spend,
        SUM(md.attributed_revenue) AS attributed_revenue
    FROM MEDIA_SPEND_DAILY md
    JOIN MARKETS m ON m.market_id = md.market_id
    WHERE md.spend_date >= DATEADD('day', -30, CURRENT_DATE())
    GROUP BY 1,2,3
),
glob AS (SELECT DIV0(SUM(attributed_revenue), NULLIFZERO(SUM(total_spend))) AS global_roas FROM spend)
SELECT
    s.market_id, s.market_name, s.country_code,
    ROUND(s.total_spend) AS spend_30d,
    ROUND(s.attributed_revenue) AS attributed_revenue_30d,
    ROUND(DIV0(s.attributed_revenue, NULLIFZERO(s.total_spend)), 2) AS roas,
    ROUND((SELECT global_roas FROM glob), 2) AS global_roas,
    ROUND(DIV0(s.attributed_revenue, NULLIFZERO(s.total_spend)) - (SELECT global_roas FROM glob), 2) AS roas_variance_vs_global,
    ROUND(s.attributed_revenue / 30.0 *
          GREATEST(0, (SELECT global_roas FROM glob) - DIV0(s.attributed_revenue, NULLIFZERO(s.total_spend)))
          / NULLIFZERO((SELECT global_roas FROM glob))) AS daily_revenue_at_risk
FROM spend s
ORDER BY roas DESC;

SELECT 'Scoring views created' AS status;
