-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 05 - Semantic Views (Cortex Analyst)
-- Target: DEMO_DB.SOCIAL_NBA
-- ============================================================
-- Two semantic views power the agent's text-to-SQL tools:
--   * SV_SOCIAL_SIGNAL    - SignalIQ virality, engagement, EMV, creator ROI,
--                           audience spillover, content verification, stockout risk
--   * SV_MEDIA_INVESTMENT - media spend, sales, ROAS, market ROI variance
-- The social model reads SIGNALIQ_POSTS_DEDUP (the latest record per SignalIQ POST_KEY)
-- so metrics are never double-counted across the non-unique grain.
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA DEMO_DB.SOCIAL_NBA;
USE WAREHOUSE SOCIAL_NBA_WH;

-- ============================================================
-- SV_SOCIAL_SIGNAL  (over the deduped SignalIQ feed + scoring views)
-- ============================================================
CREATE OR REPLACE SEMANTIC VIEW SV_SOCIAL_SIGNAL
    TABLES (
        posts AS SIGNALIQ_POSTS_DEDUP PRIMARY KEY (POST_KEY),
        products AS PRODUCTS PRIMARY KEY (PRODUCT_ID),
        markets AS MARKETS PRIMARY KEY (MARKET_ID),
        creators AS CREATORS PRIMARY KEY (CREATOR_ID),
        virality AS VIRALITY_CURRENT PRIMARY KEY (PRODUCT_ID, MARKET_ID),
        creator_roi AS CREATOR_ROI PRIMARY KEY (CREATOR_ID)
    )
    RELATIONSHIPS (
        posts_to_products AS posts (PRODUCT_ID) REFERENCES products (PRODUCT_ID),
        posts_to_markets AS posts (MARKET_ID) REFERENCES markets (MARKET_ID),
        posts_to_creators AS posts (CREATOR_ID) REFERENCES creators (CREATOR_ID),
        virality_to_products AS virality (PRODUCT_ID) REFERENCES products (PRODUCT_ID),
        virality_to_markets AS virality (MARKET_ID) REFERENCES markets (MARKET_ID),
        roi_to_creators AS creator_roi (CREATOR_ID) REFERENCES creators (CREATOR_ID)
    )
    FACTS (
        posts.total_impressions AS TOTAL_IMPRESSIONS,
        posts.total_likes AS TOTAL_LIKES,
        posts.total_comments AS TOTAL_COMMENTS,
        posts.total_shares AS TOTAL_SHARES,
        posts.total_saves AS TOTAL_SAVES,
        posts.emv AS EMV,
        posts.fee AS FEE,
        posts.engagement_rate AS ENGAGEMENT_RATE,
        posts.spillover_pct AS SPILLOVER_PCT,
        posts.product_screen_time_pct AS PRODUCT_SCREEN_TIME_PCT,
        posts.brand_integration_score AS BRAND_INTEGRATION_SCORE,
        virality.virality_score AS VIRALITY_SCORE,
        virality.velocity_ratio AS VELOCITY_RATIO,
        virality.impressions_7d AS IMPRESSIONS_7D,
        virality.avg_spillover_pct AS AVG_SPILLOVER_PCT,
        virality.days_of_supply AS DAYS_OF_SUPPLY,
        virality.units_on_hand AS UNITS_ON_HAND,
        creator_roi.roi_ratio AS ROI_RATIO,
        creator_roi.emv_30d AS EMV_30D,
        creator_roi.cost_30d AS COST_30D,
        creator_roi.cost_per_1k_impressions AS COST_PER_1K_IMPRESSIONS
    )
    DIMENSIONS (
        products.product_name AS PRODUCT_NAME,
        products.brand AS BRAND,
        products.segment AS SEGMENT,
        products.subcategory AS SUBCATEGORY,
        products.is_hero AS IS_HERO,
        markets.market_name AS MARKET_NAME,
        markets.country_code AS COUNTRY_CODE,
        markets.fulfillment_center AS FULFILLMENT_CENTER,
        creators.display_name AS DISPLAY_NAME,
        creators.username AS USERNAME,
        creators.creator_tier AS CREATOR_TIER,
        creators.creator_region AS CREATOR_REGION,
        creators.contract_type AS CONTRACT_TYPE,
        creators.is_named_talent AS IS_NAMED_TALENT,
        posts.platform AS PLATFORM,
        posts.post_type AS POST_TYPE,
        posts.campaign_product AS CAMPAIGN_PRODUCT,
        posts.product_confidence AS PRODUCT_CONFIDENCE,
        posts.home_region AS HOME_REGION,
        posts.uploaded_at AS UPLOADED_AT,
        virality.trend_direction AS TREND_DIRECTION,
        virality.is_trending AS IS_TRENDING,
        virality.is_spilling AS IS_SPILLING,
        virality.stockout_risk AS STOCKOUT_RISK,
        virality.reorder_flag AS REORDER_FLAG,
        creator_roi.verdict AS VERDICT
    )
    METRICS (
        posts.total_impressions_sum AS SUM(posts.total_impressions),
        posts.total_engagements AS SUM(posts.total_likes + posts.total_comments + posts.total_shares + posts.total_saves),
        posts.total_emv AS SUM(posts.emv),
        posts.avg_engagement_rate AS AVG(posts.engagement_rate),
        posts.avg_spillover_share AS AVG(posts.spillover_pct),
        posts.post_count AS COUNT(posts.post_key),
        virality.avg_virality_score AS AVG(virality.virality_score),
        virality.max_virality_score AS MAX(virality.virality_score),
        virality.min_days_of_supply AS MIN(virality.days_of_supply),
        creator_roi.avg_roi_ratio AS AVG(creator_roi.roi_ratio),
        creator_roi.total_emv_30d AS SUM(creator_roi.emv_30d)
    )
    COMMENT = 'Social signal model over the SignalIQ feed: virality scores, impressions/engagement, earned media value (EMV), creator ROI (Renew/Watch/Drop), geographic audience spillover, content verification, and first-party inventory stockout risk by product, market, and creator.';

-- ============================================================
-- SV_MEDIA_INVESTMENT
-- ============================================================
CREATE OR REPLACE SEMANTIC VIEW SV_MEDIA_INVESTMENT
    TABLES (
        spend AS MEDIA_SPEND_DAILY PRIMARY KEY (SPEND_DATE, PRODUCT_ID, MARKET_ID, MEDIA_CHANNEL),
        sales AS SALES_DAILY PRIMARY KEY (SALE_DATE, PRODUCT_ID, MARKET_ID, CHANNEL),
        products AS PRODUCTS PRIMARY KEY (PRODUCT_ID),
        markets AS MARKETS PRIMARY KEY (MARKET_ID),
        market_roi AS MARKET_ROI PRIMARY KEY (MARKET_ID)
    )
    RELATIONSHIPS (
        spend_to_products AS spend (PRODUCT_ID) REFERENCES products (PRODUCT_ID),
        spend_to_markets AS spend (MARKET_ID) REFERENCES markets (MARKET_ID),
        sales_to_products AS sales (PRODUCT_ID) REFERENCES products (PRODUCT_ID),
        sales_to_markets AS sales (MARKET_ID) REFERENCES markets (MARKET_ID),
        roi_to_markets AS market_roi (MARKET_ID) REFERENCES markets (MARKET_ID)
    )
    FACTS (
        spend.spend AS SPEND,
        spend.impressions AS IMPRESSIONS,
        spend.clicks AS CLICKS,
        spend.attributed_revenue AS ATTRIBUTED_REVENUE,
        sales.units_sold AS UNITS_SOLD,
        sales.revenue AS REVENUE,
        sales.gmv AS GMV,
        market_roi.market_roas AS ROAS,
        market_roi.roas_variance AS ROAS_VARIANCE_VS_GLOBAL,
        market_roi.daily_revenue_at_risk AS DAILY_REVENUE_AT_RISK
    )
    DIMENSIONS (
        products.product_name AS PRODUCT_NAME,
        products.brand AS BRAND,
        products.segment AS SEGMENT,
        products.is_hero AS IS_HERO,
        markets.market_name AS MARKET_NAME,
        markets.country_code AS COUNTRY_CODE,
        spend.media_channel AS MEDIA_CHANNEL,
        spend.spend_date AS SPEND_DATE,
        sales.sales_channel AS CHANNEL,
        sales.sale_date AS SALE_DATE
    )
    METRICS (
        spend.total_spend AS SUM(spend.spend),
        spend.total_attributed_revenue AS SUM(spend.attributed_revenue),
        spend.blended_roas AS SUM(spend.attributed_revenue) / NULLIF(SUM(spend.spend), 0),
        spend.total_impressions AS SUM(spend.impressions),
        sales.total_units AS SUM(sales.units_sold),
        sales.total_revenue AS SUM(sales.revenue),
        sales.total_tiktok_gmv AS SUM(sales.gmv)
    )
    COMMENT = 'Media investment model: spend, ROAS and ROI variance across US/UK/DE/FR/MX, plus sales and TikTok Shop GMV by product, market, and channel. Supports budget reallocation and cost-of-inaction analysis.';

SHOW SEMANTIC VIEWS;
