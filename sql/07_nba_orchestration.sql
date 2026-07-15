-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 07 - NBA Orchestration  (SignalIQ-aligned)
-- Target: DEMO_DB.SOCIAL_NBA
-- ============================================================
-- NBA_RECOMMENDATIONS holds the ranked next-best-actions the UI reads.
-- Two producers write to it:
--   * GENERATE_NBA_BOOTSTRAP() - in-database AI_COMPLETE generation over the
--       SignalIQ-aligned scoring views. Zero external dependencies; seeds the demo
--       and is the safe live-demo fallback.
--   * GENERATE_DAILY_NBA() (07b) - calls the SAME agent via REST :run.
-- Six trigger types: STOCKOUT, ASCENDING_TREND, AUDIENCE_SPILLOVER,
--   TAPERING_TREND, CREATOR_DROP, MARKET_UNDERPERFORMANCE.
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA DEMO_DB.SOCIAL_NBA;
USE WAREHOUSE SOCIAL_NBA_WH;

CREATE OR REPLACE TABLE NBA_RECOMMENDATIONS (
    REC_ID               INT AUTOINCREMENT START 1 INCREMENT 1,
    GENERATED_AT         TIMESTAMP_NTZ,
    URGENCY              VARCHAR(12),          -- Immediate | This Week | This Month
    TRIGGER_TYPE         VARCHAR(40),
    PRODUCT_ID           INT,
    PRODUCT_NAME         VARCHAR(100),
    MARKET_ID            INT,
    MARKET_NAME          VARCHAR(60),
    CREATOR_ID           INT,
    CREATOR_NAME         VARCHAR(80),
    HEADLINE             VARCHAR(300),
    ACTION_1             VARCHAR(500),
    ACTION_2             VARCHAR(500),
    ACTION_3             VARCHAR(500),
    PROJECTED_ROI_UPLIFT VARCHAR(120),
    CONFIDENCE           VARCHAR(12),
    RISK_NOTE            VARCHAR(600),
    SUPPORTING_METRICS   VARIANT,
    EVIDENCE_POST_KEY    VARCHAR(40),
    STATUS               VARCHAR(12) DEFAULT 'Open',
    SOURCE               VARCHAR(12)
);

-- ============================================================
-- GENERATE_NBA_BOOTSTRAP : detect triggers + AI_COMPLETE narrative
-- ============================================================
CREATE OR REPLACE PROCEDURE GENERATE_NBA_BOOTSTRAP()
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    DELETE FROM NBA_RECOMMENDATIONS WHERE SOURCE = 'bootstrap' AND GENERATED_AT::DATE = CURRENT_DATE();

    INSERT INTO NBA_RECOMMENDATIONS
        (GENERATED_AT, URGENCY, TRIGGER_TYPE, PRODUCT_ID, PRODUCT_NAME, MARKET_ID, MARKET_NAME,
         CREATOR_ID, CREATOR_NAME, HEADLINE, ACTION_1, ACTION_2, ACTION_3,
         PROJECTED_ROI_UPLIFT, CONFIDENCE, RISK_NOTE, SUPPORTING_METRICS, EVIDENCE_POST_KEY, STATUS, SOURCE)
    WITH candidates AS (
        -- STOCKOUT: demand surge + thin supply -> IMMEDIATE
        SELECT 'STOCKOUT' AS trigger_type, 'Immediate' AS urgency,
            product_id, product_name, market_id, market_name,
            NULL::INT AS creator_id, NULL::VARCHAR AS creator_name,
            OBJECT_CONSTRUCT('virality_score',virality_score,'velocity_ratio',velocity_ratio,
                'days_of_supply',days_of_supply,'units_on_hand',units_on_hand,'impressions_7d',impressions_7d,
                'avg_spillover_pct',avg_spillover_pct,'fulfillment_center',fulfillment_center,'trend',trend_direction) AS metrics
        FROM VIRALITY_CURRENT WHERE stockout_risk = TRUE
        QUALIFY ROW_NUMBER() OVER (ORDER BY days_of_supply ASC, velocity_ratio DESC) <= 5
        UNION ALL
        -- ASCENDING viral, healthy supply -> feed the flames, IMMEDIATE
        SELECT 'ASCENDING_TREND', 'Immediate',
            product_id, product_name, market_id, market_name, NULL, NULL,
            OBJECT_CONSTRUCT('virality_score',virality_score,'velocity_ratio',velocity_ratio,
                'accel_ratio',accel_ratio,'days_of_supply',days_of_supply,'impressions_7d',impressions_7d,'trend',trend_direction)
        FROM VIRALITY_CURRENT
        WHERE is_trending = TRUE AND trend_direction = 'Ascending' AND COALESCE(stockout_risk,FALSE) = FALSE
        QUALIFY ROW_NUMBER() OVER (ORDER BY virality_score DESC) <= 4
        UNION ALL
        -- AUDIENCE SPILLOVER: viral at home, audience bleeding abroad -> route demand, THIS WEEK
        SELECT 'AUDIENCE_SPILLOVER', 'This Week',
            product_id, product_name, NULL::INT, home_region || ' -> ' || spillover_region,
            NULL, NULL,
            OBJECT_CONSTRUCT('home_region',home_region,'spillover_region',spillover_region,
                'avg_region_share',avg_region_share,'est_spillover_impressions',est_spillover_impressions)
        FROM AUDIENCE_SPILLOVER
        QUALIFY ROW_NUMBER() OVER (ORDER BY est_spillover_impressions DESC) <= 4
        UNION ALL
        -- TAPERING/PEAK trending -> sustain with paid, THIS WEEK
        SELECT 'TAPERING_TREND', 'This Week',
            product_id, product_name, market_id, market_name, NULL, NULL,
            OBJECT_CONSTRUCT('virality_score',virality_score,'velocity_ratio',velocity_ratio,
                'accel_ratio',accel_ratio,'impressions_7d',impressions_7d,'trend',trend_direction)
        FROM VIRALITY_CURRENT
        WHERE is_trending = TRUE AND trend_direction IN ('Tapering','Peak') AND COALESCE(stockout_risk,FALSE) = FALSE
        QUALIFY ROW_NUMBER() OVER (ORDER BY virality_score DESC) <= 3
        UNION ALL
        -- CREATOR DROP with real spend -> reallocate, THIS WEEK
        SELECT 'CREATOR_DROP', 'This Week',
            NULL, NULL, NULL, NULL, creator_id, display_name,
            OBJECT_CONSTRUCT('roi_ratio',roi_ratio,'cost_30d',cost_30d,'emv_30d',emv_30d,
                'verdict',verdict,'creator_tier',creator_tier,'posts_30d',posts_30d)
        FROM CREATOR_ROI WHERE verdict = 'Drop' AND cost_30d > 4000 AND posts_30d > 0
        QUALIFY ROW_NUMBER() OVER (ORDER BY cost_30d DESC) <= 4
        UNION ALL
        -- MARKET UNDERPERFORMANCE -> phased reallocation, THIS MONTH
        SELECT 'MARKET_UNDERPERFORMANCE', 'This Month',
            NULL, NULL, market_id, market_name, NULL, NULL,
            OBJECT_CONSTRUCT('roas',roas,'roas_variance_vs_global',roas_variance_vs_global,
                'daily_revenue_at_risk',daily_revenue_at_risk,'spend_30d',spend_30d)
        FROM MARKET_ROI WHERE roas_variance_vs_global < -0.3
        QUALIFY ROW_NUMBER() OVER (ORDER BY daily_revenue_at_risk DESC) <= 3
    ),
    enriched AS (
        SELECT c.*,
            AI_COMPLETE('claude-4-sonnet',
                'You are Aeris & Novo''s social Next-Best-Action engine. Trigger type: ' || c.trigger_type ||
                '. Product: ' || COALESCE(c.product_name,'(n/a)') ||
                '. Market/lane: ' || COALESCE(c.market_name,'(n/a)') ||
                '. Creator: ' || COALESCE(c.creator_name,'(n/a)') ||
                '. Signal metrics JSON: ' || c.metrics::STRING ||
                '. Apply the Aeris & Novo playbooks: ASCENDING_TREND=feed the flames (add paid within 24h); '||
                'TAPERING_TREND=inject paid to sustain attention; '||
                'STOCKOUT=alert logistics same day to expedite/transfer stock and consider capping paid; '||
                'AUDIENCE_SPILLOVER=audience is bleeding into the destination region, so pre-position inventory and spin up localized creators there; '||
                'CREATOR_DROP=pause and reallocate budget (ROI = EMV/fee below 3x); '||
                'MARKET_UNDERPERFORMANCE=shift budget from lowest to highest ROAS market. '||
                'Return ONLY minified JSON with keys: headline (<=12 words), action_1, action_2, action_3, '||
                'projected_roi_uplift (e.g. "+$420K GMV" or "+0.4 ROAS"), confidence (High|Medium|Low), '||
                'risk_note (one sentence cost-of-inaction). No markdown.'
            ) AS ai_raw
        FROM candidates c
    ),
    parsed AS (
        SELECT e.*, TRY_PARSE_JSON(REGEXP_REPLACE(ai_raw, '```json|```', '')) AS j FROM enriched e
    ),
    evid AS (
        -- best verified post per product x market = evidence the trend is real and on-brand
        SELECT product_id, market_id, post_key
        FROM SIGNALIQ_POSTS_DEDUP
        WHERE COALESCE(products_denormalized,'') ILIKE '%'||COALESCE(campaign_product,'')||'%'
          AND product_confidence NOT IN ('low','none')
        QUALIFY ROW_NUMBER() OVER (PARTITION BY product_id, market_id ORDER BY total_impressions DESC) = 1
    )
    SELECT
        CURRENT_TIMESTAMP()::TIMESTAMP_NTZ, p.urgency, p.trigger_type, p.product_id, p.product_name, p.market_id, p.market_name,
        p.creator_id, p.creator_name,
        p.j:headline::STRING, p.j:action_1::STRING, p.j:action_2::STRING, p.j:action_3::STRING,
        p.j:projected_roi_uplift::STRING, p.j:confidence::STRING, p.j:risk_note::STRING, p.metrics,
        evid.post_key,
        'Open', 'bootstrap'
    FROM parsed p
    LEFT JOIN evid ON evid.product_id = p.product_id AND evid.market_id = p.market_id;

    RETURN 'NBA bootstrap complete: ' || (SELECT COUNT(*) FROM NBA_RECOMMENDATIONS WHERE SOURCE='bootstrap' AND GENERATED_AT::DATE = CURRENT_DATE())::STRING || ' recommendations';
END;
$$;

CALL GENERATE_NBA_BOOTSTRAP();
