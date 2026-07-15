-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 09 - Live Signal Simulation
-- Target: DEMO_DB.SOCIAL_NBA
-- ============================================================
-- Demo aid: simulate the engine "detecting a new trend as it happens".
--   * SIMULATE_LIVE_SIGNAL() - emits ONE new Immediate NBA for the top
--       trending Ascending product x market that is NOT already in today's
--       feed (the genuine "next signal" the engine would surface). Stamped
--       GENERATED_AT = now, STATUS = 'New', SOURCE = 'sim' so the React app's
--       poller diffs it against its baseline and plays the NEW-tile +
--       toast + bell notification sequence. Drill-down works because the row
--       references a REAL product/market that the detail views already cover.
--   * RESET_LIVE_SIGNAL() - removes simulated rows so each demo is clean.
-- Fire from the app (?demo=1 Demo Control) or directly: CALL SIMULATE_LIVE_SIGNAL();
-- Pre-req: today's board populated (CALL GENERATE_NBA_BOOTSTRAP();) so the
-- simulated row lands alongside MAX(GENERATED_AT::DATE) = today.
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA DEMO_DB.SOCIAL_NBA;
USE WAREHOUSE SOCIAL_NBA_WH;

CREATE OR REPLACE PROCEDURE SIMULATE_LIVE_SIGNAL()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    new_id INT;
BEGIN
    -- idempotent: clear any prior simulated signal first
    DELETE FROM NBA_RECOMMENDATIONS WHERE SOURCE = 'sim';

    INSERT INTO NBA_RECOMMENDATIONS
        (GENERATED_AT, URGENCY, TRIGGER_TYPE, PRODUCT_ID, PRODUCT_NAME, MARKET_ID, MARKET_NAME,
         CREATOR_ID, CREATOR_NAME, HEADLINE, ACTION_1, ACTION_2, ACTION_3,
         PROJECTED_ROI_UPLIFT, CONFIDENCE, RISK_NOTE, SUPPORTING_METRICS, EVIDENCE_POST_KEY, STATUS, SOURCE)
    WITH picked AS (
        -- top Ascending subject (highest virality, breaking out) NOT already surfaced today.
        -- NB: is_trending currently only tags Declining/Peak, so we rank Ascending by
        -- virality_score directly to find the genuine "next breakout" the engine would catch.
        SELECT v.product_id, v.product_name, v.market_id, v.market_name,
               v.virality_score, v.velocity_ratio, v.accel_ratio, v.days_of_supply,
               v.impressions_7d, v.trend_direction
        FROM VIRALITY_CURRENT v
        WHERE v.trend_direction = 'Ascending'
          AND COALESCE(v.stockout_risk, FALSE) = FALSE
          AND NOT EXISTS (
              SELECT 1 FROM NBA_RECOMMENDATIONS n
              WHERE n.GENERATED_AT::DATE = CURRENT_DATE()
                AND n.product_id = v.product_id
                AND n.market_id = v.market_id
          )
        QUALIFY ROW_NUMBER() OVER (ORDER BY v.virality_score DESC) = 1
    ),
    fallback AS (
        -- if every ascending subject is already in the feed, take the top one anyway
        SELECT v.product_id, v.product_name, v.market_id, v.market_name,
               v.virality_score, v.velocity_ratio, v.accel_ratio, v.days_of_supply,
               v.impressions_7d, v.trend_direction
        FROM VIRALITY_CURRENT v
        WHERE v.trend_direction = 'Ascending'
        QUALIFY ROW_NUMBER() OVER (ORDER BY v.virality_score DESC) = 1
    ),
    chosen AS (
        SELECT * FROM (
            SELECT picked.*, 1 AS pri FROM picked
            UNION ALL
            SELECT fallback.*, 2 AS pri FROM fallback
        )
        QUALIFY ROW_NUMBER() OVER (ORDER BY pri ASC, virality_score DESC) = 1
    ),
    evid AS (
        -- best verified post per product x market = "the trend is real" evidence
        SELECT product_id, market_id, post_key
        FROM SIGNALIQ_POSTS_DEDUP
        WHERE COALESCE(products_denormalized,'') ILIKE '%'||COALESCE(campaign_product,'')||'%'
          AND product_confidence NOT IN ('low','none')
        QUALIFY ROW_NUMBER() OVER (PARTITION BY product_id, market_id ORDER BY total_impressions DESC) = 1
    )
    SELECT
        -- stamp with the CURRENT board's latest timestamp so the sim row joins today's
        -- feed (the /api/nba endpoint only returns rows on MAX(GENERATED_AT::DATE)).
        -- COALESCE handles a fresh/empty table. "NEW" detection in the app is REC_ID-diff
        -- based, not date based, so this does not affect the live-detection sequence.
        COALESCE((SELECT MAX(GENERATED_AT) FROM NBA_RECOMMENDATIONS), CURRENT_TIMESTAMP())::TIMESTAMP_NTZ,
        'Immediate',
        'ASCENDING_TREND',
        c.product_id, c.product_name, c.market_id, c.market_name,
        NULL, NULL,
        c.product_name || ' breaking out in ' || c.market_name || ' - feed it now',
        'Add paid amplification behind the top organic posts within 24h to ride the spike.',
        'Brief 2-3 localized creators in ' || c.market_name || ' to extend reach while velocity is high.',
        'Confirm inventory depth (' || COALESCE(c.days_of_supply::STRING,'n/a') || ' days of supply) can absorb the surge.',
        '+0.4 ROAS',
        'High',
        'Acting late risks the organic window closing before paid can capture the lift.',
        OBJECT_CONSTRUCT('virality_score',c.virality_score,'velocity_ratio',c.velocity_ratio,
            'accel_ratio',c.accel_ratio,'days_of_supply',c.days_of_supply,
            'impressions_7d',c.impressions_7d,'trend',c.trend_direction),
        evid.post_key,
        'New', 'sim'
    FROM chosen c
    LEFT JOIN evid ON evid.product_id = c.product_id AND evid.market_id = c.market_id;

    SELECT MAX(REC_ID) INTO :new_id FROM NBA_RECOMMENDATIONS WHERE SOURCE = 'sim';
    RETURN 'Simulated live signal inserted: REC_ID ' || COALESCE(:new_id::STRING, '(none - no candidate found)');
END;
$$;

CREATE OR REPLACE PROCEDURE RESET_LIVE_SIGNAL()
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    DELETE FROM NBA_RECOMMENDATIONS WHERE SOURCE = 'sim';
    RETURN 'Simulated signals cleared';
END;
$$;
