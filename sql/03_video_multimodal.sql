-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 03 - Path B Independent Verification
-- Target: DEMO_DB.SOCIAL_NBA  (reads the SignalIQ feed)
-- ============================================================
-- SignalIQ already runs upstream CV product detection (PRODUCT_CONFIDENCE,
-- PRODUCT_SCREEN_TIME_PCT, PRODUCTS_DENORMALIZED, PRODUCT_FRAMES_VISIBLE,
-- PRODUCT_DETECTION_PAYLOAD) - that powers Path A discrepancy detection in
-- CONTENT_VERIFICATION (04). This script adds the INDEPENDENT layer:
--   * SIGNALIQ_VERIFICATION_AI - Path B: Snowflake Cortex (AI_COMPLETE) reads the
--       post content (AI_DESCRIPTION + CAPTION + HOOK_TEXT) and independently
--       judges whether the tagged CAMPAIGN_PRODUCT is the item actually shown,
--       then we compare that to SignalIQ's own detection. "Trust, but verify the
--       third-party feed" - Snowflake adds value beyond the vendor's CV.
--
-- NOTE: no media is staged. The SignalIQ dataset's structured CV fields + JSON
-- payloads already provide product-in-video evidence without pixels, so the
-- legacy image on-ramp (03b) and thumbnail staging are retired.
-- Semantic search over post content is served by the SOCIAL_CONTENT_SEARCH
-- Cortex Search service (06), not a bespoke embeddings table.
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA DEMO_DB.SOCIAL_NBA;
USE WAREHOUSE SOCIAL_NBA_WH;

-- Retire the legacy multimodal artifacts (verification now lives on the SignalIQ feed)
DROP TABLE IF EXISTS VIDEOS_AI;
DROP TABLE IF EXISTS VIDEOS;
DROP TABLE IF EXISTS CONTENT_EMBEDDINGS;

-- ============================================================
-- PATH B: independent Cortex verification.
-- Sample = all seeded mismatches + a control set of high-impression posts,
-- so we can report an independent catch rate without scanning all 80k posts.
-- ============================================================
CREATE OR REPLACE TABLE SIGNALIQ_VERIFICATION_AI AS
WITH picked AS (
    SELECT post_key, username, platform, home_region, campaign_product,
        products_denormalized, product_confidence, product_screen_time_pct,
        total_impressions, is_mismatch, ai_description, caption, hook_text
    FROM SIGNALIQ_POSTS_DEDUP
    QUALIFY ROW_NUMBER() OVER (ORDER BY is_mismatch DESC, total_impressions DESC) <= 400
)
SELECT s.*,
    AI_COMPLETE('claude-haiku-4-5',
        'You are a brand-safety analyst for Aeris & Novo. A creator post was TAGGED with this campaign product: "'
        || s.campaign_product || '". Read the post content and decide whether that product is the item ACTUALLY featured. '
        || 'CONTENT: ' || s.ai_description || ' | CAPTION: ' || s.caption || ' | HOOK: ' || s.hook_text || ' '
        || 'Return ONLY strict minified JSON with keys: features_claimed_product (boolean), '
        || 'detected_product (string, the product actually shown), summary (string, max 15 words). No markdown.'
    ) AS ai_raw
FROM picked s;

-- Parse + compare Path B (Cortex) against Path A (SignalIQ CV)
CREATE OR REPLACE VIEW SIGNALIQ_VERIFICATION AS
WITH parsed AS (
    SELECT v.*, TRY_PARSE_JSON(REGEXP_REPLACE(v.ai_raw, '```json|```', '')) AS j
    FROM SIGNALIQ_VERIFICATION_AI v
)
SELECT
    post_key, username, platform, home_region, campaign_product,
    products_denormalized AS signaliq_detected_product, product_confidence,
    ROUND(product_screen_time_pct, 2) AS product_screen_time_pct, total_impressions,
    is_mismatch AS seeded_mismatch,
    j:features_claimed_product::BOOLEAN AS ai_features_claimed_product,
    j:detected_product::STRING AS ai_detected_product,
    j:summary::STRING AS ai_summary,
    -- Path A verdict (SignalIQ CV) for comparison
    (COALESCE(products_denormalized,'') ILIKE '%'||COALESCE(campaign_product,'')||'%'
     AND product_confidence NOT IN ('low','none') AND product_screen_time_pct >= 0.05) AS path_a_verified
FROM parsed;

SELECT 'Path B verification built' AS status,
    (SELECT COUNT(*) FROM SIGNALIQ_VERIFICATION_AI) AS verified_sample,
    (SELECT ROUND(100.0 * COUNT_IF(seeded_mismatch AND ai_features_claimed_product = FALSE)
                  / NULLIFZERO(COUNT_IF(seeded_mismatch)), 1) FROM SIGNALIQ_VERIFICATION) AS path_b_catch_rate_pct;
