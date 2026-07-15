-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 02a - SignalIQ Social Feed (two-layer view-over-flat model)
-- Target: DEMO_DB.SIGNALIQ_INGESTION (physical) + DEMO_DB.SIGNALIQ (staging view)
-- ============================================================
-- Mirrors Aeris & Novo's real SignalIQ vendor feed exactly:
--   RAW.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT  (physical table, ~106 cols incl JSON payloads)
--   RAW.SIGNALIQ.SOCIAL_POSTS                 (dbt staging view, 96 cols, payloads dropped)
-- Faithful gotchas reproduced:
--   * POST_KEY is NOT unique - a post appears as multiple rows with
--     different SYNCED_AT. Dedupe with QUALIFY ROW_NUMBER() before aggregating.
--   * No verbatim transcript in the view; it lives only in the dropped
--     VIDEO_ANALYSIS_PAYLOAD JSON in the FLAT table.
--   * Geographic AUDIENCE spillover (HOME_REGION / SPILLOVER_PCT), distinct
--     from first-party inventory stockout risk.
--   * Native CV product verification (CAMPAIGN_PRODUCT vs PRODUCTS_DENORMALIZED,
--     PRODUCT_CONFIDENCE, PRODUCT_SCREEN_TIME_PCT) -> ~15% seeded mismatches.
-- Run AFTER 02_synthetic_data.sql (needs PRODUCTS / MARKETS / CREATORS / VIRAL_EVENTS).
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE SOCIAL_NBA_WH;

CREATE SCHEMA IF NOT EXISTS DEMO_DB.SIGNALIQ_INGESTION;
CREATE SCHEMA IF NOT EXISTS DEMO_DB.SIGNALIQ;

-- ============================================================
-- PHYSICAL BASE TABLE: SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT
-- 96 staging columns + raw JSON payload columns the view drops.
-- ============================================================
CREATE OR REPLACE TABLE DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT AS
WITH base AS (
    SELECT
        SEQ8() AS post_seq,
        CASE WHEN UNIFORM(1,100,RANDOM())<=55 THEN 'tiktok'
             WHEN UNIFORM(1,100,RANDOM())<=85 THEN 'instagram' ELSE 'youtube' END AS platform,
        UNIFORM(1,40,RANDOM()) AS product_id,
        CASE WHEN UNIFORM(1,10,RANDOM())<=7 THEN UNIFORM(1,5,RANDOM()) ELSE UNIFORM(6,9,RANDOM()) END AS market_id,
        DATEADD('second', -1 * UNIFORM(0, 7689600, RANDOM()), CURRENT_TIMESTAMP())::TIMESTAMP_NTZ AS uploaded_at
    FROM TABLE(GENERATOR(ROWCOUNT => 80000))
),
typed AS (
    SELECT b.*,
        DATE(uploaded_at) AS uploaded_date,
        CASE WHEN UNIFORM(1,100,RANDOM())<=55 THEN 'ugc'
             WHEN UNIFORM(1,100,RANDOM())<=82 THEN 'paid' ELSE 'organic_social' END AS post_type,
        MOD(post_seq, 7) = 0 AS is_mismatch
    FROM base b
),
geo AS (
    SELECT t.*,
        p.product_name, p.brand AS product_brand, p.segment, p.subcategory, p.price,
        palt.product_name AS alt_product_name, m.country_code, m.market_name,
        ve.event_id, ve.expected_trend, ve.trigger_creator_id,
        CASE WHEN ve.event_id IS NULL THEN 1.0
            ELSE 1 + (ve.peak_multiplier - 1) * GREATEST(0,
                1 - ABS(DATEDIFF('day', ve.peak_date, t.uploaded_date)) /
                    NULLIF(IFF(t.uploaded_date <= ve.peak_date, DATEDIFF('day', ve.event_start, ve.peak_date),
                               DATEDIFF('day', ve.peak_date, ve.event_end)), 0)) END AS event_mult
    FROM typed t
    JOIN DEMO_DB.SOCIAL_NBA.PRODUCTS p    ON p.product_id = t.product_id
    JOIN DEMO_DB.SOCIAL_NBA.PRODUCTS palt ON palt.product_id = MOD(t.product_id*3+5, 40) + 1
    JOIN DEMO_DB.SOCIAL_NBA.MARKETS m     ON m.market_id = t.market_id
    LEFT JOIN DEMO_DB.SOCIAL_NBA.VIRAL_EVENTS ve
        ON ve.product_id = t.product_id AND ve.market_id = t.market_id
       AND t.uploaded_date BETWEEN ve.event_start AND ve.event_end
),
creatored AS (
    -- bias ~60% of viral-event posts to the event's trigger creator so named
    -- talent (top-tier creators) actually drive their marquee moments.
    SELECT g.*,
        CASE WHEN g.trigger_creator_id IS NOT NULL AND UNIFORM(1,10,RANDOM())<=6
             THEN g.trigger_creator_id ELSE UNIFORM(1,120,RANDOM()) END AS creator_id
    FROM geo g
),
joined AS (
    SELECT cd.*, c.username, c.display_name, c.follower_count, c.creator_tier,
        c.creator_region, c.creator_median_views, c.monthly_fee
    FROM creatored cd JOIN DEMO_DB.SOCIAL_NBA.CREATORS c ON c.creator_id = cd.creator_id
),
metric AS (
    SELECT j.*,
        GREATEST(500, ROUND((follower_count * UNIFORM(1,8,RANDOM())/100.0) * event_mult * (UNIFORM(70,130,RANDOM())/100.0))) AS total_impressions,
        CASE WHEN post_type='paid' THEN UNIFORM(40,90,RANDOM())/100.0
             WHEN post_type='organic_social' THEN UNIFORM(0,12,RANDOM())/100.0
             ELSE UNIFORM(0,22,RANDOM())/100.0 END AS paid_views_ratio
    FROM joined j
),
eng AS (
    SELECT m.*,
        ROUND(total_impressions * paid_views_ratio) AS paid_impressions_est,
        ROUND(total_impressions * (1 - paid_views_ratio)) AS organic_impressions_est,
        ROUND(total_impressions * UNIFORM(30,90,RANDOM())/1000.0) AS total_likes,
        ROUND(total_impressions * UNIFORM(1,4,RANDOM())/1000.0)   AS total_comments,
        ROUND(total_impressions * UNIFORM(2,8,RANDOM())/1000.0)   AS total_shares,
        ROUND(total_impressions * UNIFORM(1,5,RANDOM())/1000.0)   AS total_saves,
        ROUND(total_impressions/1000.0 * UNIFORM(15,40,RANDOM()), 2) AS emv,
        IFF(post_type='paid', ROUND(monthly_fee * UNIFORM(10,40,RANDOM())/100.0, 2), 0) AS fee
    FROM metric m
),
derived AS (
    SELECT eng.*,
        (total_likes + 2*total_comments + 3*total_shares + 1.5*total_saves) AS total_weighted_engagements,
        ROUND(DIV0(total_likes+total_comments+total_shares+total_saves, total_impressions), 4) AS engagement_rate
    FROM eng
)
SELECT
    -- 1-10 identifiers & creator
    'KY' || post_seq::STRING                                            AS POST_KEY,
    'KY' || post_seq::STRING                                            AS POST_ID,
    platform                                                            AS PLATFORM,
    username                                                            AS USERNAME,
    'https://www.' || platform || '.com/@' || REPLACE(username,'@','') || '/video/' || post_seq::STRING AS POST_URL,
    uploaded_at                                                         AS UPLOADED_AT,
    follower_count                                                      AS FOLLOWER_COUNT,
    creator_region                                                      AS CREATOR_REGION,
    creator_median_views                                               AS CREATOR_MEDIAN_VIEWS,
    creator_tier                                                        AS CREATOR_TIER,
    -- 11-23 post & campaign attributes
    post_type                                                          AS POST_TYPE,
    CASE WHEN post_type='ugc' THEN 'creator_upload' ELSE 'campaign_brief' END AS POST_SOURCE,
    CASE WHEN platform='youtube' THEN 'short' ELSE 'reel' END          AS POST_FORMAT,
    segment || ' - ' || country_code || ' Q' || CEIL(MONTH(uploaded_date)/3.0) AS CAMPAIGN_NAME,
    'CMP-' || LEFT(UPPER(REPLACE(REPLACE(segment,' ',''),'&','')),4) || '-' || country_code AS CAMPAIGN_ID,
    country_code                                                       AS CAMPAIGN_COUNTRY,
    NULL::VARCHAR                                                      AS CAMPAIGN_ADDITIONAL_COUNTRIES,
    product_name                                                       AS CAMPAIGN_PRODUCT,
    ARRAY_CONSTRUCT(creator_tier, post_type)                           AS CREATOR_TYPES,
    CASE WHEN post_type='paid' THEN 'contracted' WHEN post_type='ugc' THEN 'organic' ELSE 'seeded' END AS RELATIONSHIP_STATUS,
    (post_type='paid')                                                AS IS_AD,
    ROUND(paid_views_ratio + UNIFORM(-5,5,RANDOM())/100.0, 3)          AS PAID_MEDIA_PROBABILITY,
    ROUND(paid_views_ratio, 3)                                         AS PAID_VIEWS_RATIO,
    -- 24-41 impression & engagement metrics
    total_impressions                                                  AS TOTAL_IMPRESSIONS,
    paid_impressions_est                                               AS PAID_IMPRESSIONS_EST,
    organic_impressions_est                                            AS ORGANIC_IMPRESSIONS_EST,
    ROUND(total_weighted_engagements * paid_views_ratio, 1)            AS PAID_WEIGHTED_ENGAGEMENTS_EST,
    ROUND(total_weighted_engagements, 1)                               AS TOTAL_WEIGHTED_ENGAGEMENTS,
    ROUND(total_weighted_engagements * (1-paid_views_ratio), 1)        AS ORGANIC_WEIGHTED_ENGAGEMENTS_EST,
    total_likes                                                        AS TOTAL_LIKES,
    total_comments                                                     AS TOTAL_COMMENTS,
    total_shares                                                       AS TOTAL_SHARES,
    total_saves                                                        AS TOTAL_SAVES,
    engagement_rate                                                    AS ENGAGEMENT_RATE,
    ROUND(DIV0(total_weighted_engagements, total_impressions), 4)      AS WER,
    ROUND(DIV0(total_weighted_engagements, total_impressions), 4)      AS TOTAL_WEIGHTED_ENGAGEMENT_RATE,
    ROUND(DIV0(total_weighted_engagements*paid_views_ratio, NULLIFZERO(paid_impressions_est)), 4) AS PAID_WEIGHTED_ENGAGEMENT_RATE,
    ROUND(DIV0(total_weighted_engagements*(1-paid_views_ratio), NULLIFZERO(organic_impressions_est)), 4) AS ORGANIC_WEIGHTED_ENGAGEMENT_RATE,
    emv                                                                AS EMV,
    fee                                                                AS FEE,
    ROUND(DIV0(total_impressions, NULLIFZERO(creator_median_views)), 2) AS PERFORMANCE_RATIO,
    -- 42-49 content scoring (0-1)
    ROUND(IFF(is_mismatch, UNIFORM(10,40,RANDOM()), UNIFORM(55,95,RANDOM()))/100.0, 2) AS BRAND_INTEGRATION_SCORE,
    ROUND(IFF(is_mismatch, UNIFORM(5,35,RANDOM()), UNIFORM(45,90,RANDOM()))/100.0, 2)  AS DEPTH_OF_MENTION,
    ROUND(IFF(is_mismatch, UNIFORM(5,30,RANDOM()), UNIFORM(50,95,RANDOM()))/100.0, 2)  AS PRODUCT_VISIBILITY,
    ROUND(UNIFORM(40,98,RANDOM())/100.0, 2)                            AS AI_SENTIMENT_SCORE,
    ROUND(UNIFORM(20,95,RANDOM())/100.0, 2)                            AS CALL_TO_ACTION,
    ROUND(IFF(is_mismatch, UNIFORM(0,30,RANDOM()), UNIFORM(45,95,RANDOM()))/100.0, 2)  AS PRODUCT_USAGE,
    ROUND(IFF(is_mismatch, UNIFORM(2,8,RANDOM()), UNIFORM(15,70,RANDOM()))/100.0, 2)   AS SCREEN_TIME,
    ROUND(IFF(is_mismatch, UNIFORM(0,25,RANDOM()), UNIFORM(40,95,RANDOM()))/100.0, 2)  AS DEMONSTRATION,
    -- 50-69 content attributes
    CASE WHEN UNIFORM(1,10,RANDOM())<=6 THEN 'casual' WHEN UNIFORM(1,10,RANDOM())<=9 THEN 'semi_professional' ELSE 'professional' END AS FILMING_QUALITY,
    CASE WHEN UNIFORM(1,3,RANDOM())=1 THEN 'kitchen' WHEN UNIFORM(1,3,RANDOM())=2 THEN 'bedroom' ELSE 'living_room' END AS FILMING_LOCATION,
    CASE WHEN UNIFORM(1,10,RANDOM())<=6 THEN 'trending_audio' WHEN UNIFORM(1,10,RANDOM())<=9 THEN 'voiceover' ELSE 'original_sound' END AS AUDIO_TYPE,
    CASE WHEN post_type='ugc' THEN 'review' WHEN UNIFORM(1,3,RANDOM())=1 THEN 'tutorial' WHEN UNIFORM(1,3,RANDOM())=2 THEN 'unboxing' ELSE 'demo' END AS CONTENT_TYPE,
    CASE WHEN UNIFORM(1,10,RANDOM())<=7 THEN 'positive' WHEN UNIFORM(1,10,RANDOM())<=9 THEN 'neutral' ELSE 'mixed' END AS CREATIVE_SENTIMENT,
    'Creator ' || username || ' features the ' ||
        IFF(is_mismatch, alt_product_name, product_name) ||
        '. ' || CASE WHEN is_mismatch THEN 'Tagged campaign product is not the item actually shown on screen.'
                     ELSE 'Hands-on demo with clear product close-ups and an on-screen result.' END AS AI_DESCRIPTION,
    CASE WHEN UNIFORM(1,10,RANDOM())<=8 THEN 'en' WHEN country_code='DE' THEN 'de' WHEN country_code='FR' THEN 'fr' WHEN country_code='MX' THEN 'es' ELSE 'en' END AS LANGUAGE,
    CASE WHEN UNIFORM(1,4,RANDOM())=1 THEN 'question' WHEN UNIFORM(1,4,RANDOM())=2 THEN 'bold_claim' WHEN UNIFORM(1,4,RANDOM())=3 THEN 'before_after' ELSE 'pov' END AS HOOK,
    'Opens with a ' || CASE WHEN UNIFORM(1,3,RANDOM())=1 THEN 'curiosity' WHEN UNIFORM(1,3,RANDOM())=2 THEN 'shock' ELSE 'relatable' END || ' hook in the first 2s.' AS HOOK_DESCRIPTION,
    CASE WHEN UNIFORM(1,4,RANDOM())=1 THEN 'visual' WHEN UNIFORM(1,4,RANDOM())=2 THEN 'audio' WHEN UNIFORM(1,4,RANDOM())=3 THEN 'visual_text' ELSE 'all_three' END AS HOOK_CHANNEL,
    'POV: you finally tried the ' || IFF(is_mismatch, alt_product_name, product_name) AS HOOK_TEXT,
    CASE WHEN UNIFORM(1,10,RANDOM())<=4 THEN 'satisfaction' WHEN UNIFORM(1,10,RANDOM())<=7 THEN 'excitement' WHEN UNIFORM(1,10,RANDOM())<=9 THEN 'joy' ELSE 'surprise' END AS EMOTIONAL_TONE,
    CASE WHEN UNIFORM(1,4,RANDOM())=1 THEN 'social_proof' WHEN UNIFORM(1,4,RANDOM())=2 THEN 'demonstration' WHEN UNIFORM(1,4,RANDOM())=3 THEN 'problem_solution' ELSE 'aspiration' END AS PRIMARY_LEVER,
    ARRAY_CONSTRUCT('discount', 'tutorial')                            AS SECONDARY_LEVERS,
    (UNIFORM(1,10,RANDOM())<=8)                                        AS FACE_PRESENCE,
    CASE WHEN UNIFORM(1,3,RANDOM())=1 THEN 'moderate' WHEN UNIFORM(1,3,RANDOM())=2 THEN 'fast' ELSE 'very_fast' END AS EDIT_PACE,
    UNIFORM(1,4,RANDOM())                                              AS NUMBER_OF_PEOPLE,
    UNIFORM(3,18,RANDOM())                                             AS ESTIMATED_SCENE_COUNT,
    ROUND(IFF(is_mismatch, UNIFORM(60,95,RANDOM()), UNIFORM(2,30,RANDOM()))/100.0, 2) AS PRODUCT_FIRST_APPEARANCE_PCT,
    CASE WHEN UNIFORM(1,4,RANDOM())=1 THEN 'shop_now' WHEN UNIFORM(1,4,RANDOM())=2 THEN 'link_in_bio' WHEN UNIFORM(1,4,RANDOM())=3 THEN 'use_code' ELSE 'learn_more' END AS CTA_TYPE,
    -- 70-79 product details
    (post_type='paid')                                                AS IS_DISCLOSED_AD,
    product_brand                                                     AS PRODUCT_BRAND,
    subcategory                                                       AS PRODUCT_CATEGORY,
    CASE WHEN is_mismatch THEN IFF(UNIFORM(1,2,RANDOM())=1,'low','none')
         WHEN UNIFORM(1,10,RANDOM())<=7 THEN 'high' ELSE 'medium' END  AS PRODUCT_CONFIDENCE,
    ROUND(IFF(is_mismatch, UNIFORM(0,4,RANDOM()), UNIFORM(8,60,RANDOM()))/100.0, 2) AS PRODUCT_SCREEN_TIME_PCT,
    ARRAY_CONSTRUCT(UNIFORM(1,30,RANDOM()), UNIFORM(31,90,RANDOM()), UNIFORM(91,160,RANDOM())) AS PRODUCT_FRAMES_VISIBLE,
    IFF(is_mismatch, alt_product_name, product_name)                  AS PRODUCT_NAME,
    (NOT is_mismatch)                                                 AS PRODUCT_USAGE_SHOWN,
    ARRAY_CONSTRUCT(OBJECT_CONSTRUCT(
        'name', IFF(is_mismatch, alt_product_name, product_name),
        'brand', product_brand,
        'confidence', CASE WHEN is_mismatch THEN 'low' WHEN UNIFORM(1,10,RANDOM())<=7 THEN 'high' ELSE 'medium' END)) AS PRODUCTS_JSON,
    IFF(is_mismatch, alt_product_name, product_name)                  AS PRODUCTS_DENORMALIZED,
    -- 80-87 comment analysis
    ROUND(UNIFORM(45,85,RANDOM())/100.0, 2)                           AS COMMENT_SENTIMENT_POSITIVE,
    ROUND(UNIFORM(8,30,RANDOM())/100.0, 2)                            AS COMMENT_SENTIMENT_NEUTRAL,
    ROUND(UNIFORM(2,20,RANDOM())/100.0, 2)                            AS COMMENT_SENTIMENT_NEGATIVE,
    ARRAY_CONSTRUCT('quality', 'price', 'where_to_buy')               AS COMMENT_THEMES,
    ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('insight','high purchase intent in comments')) AS COMMENT_INSIGHTS,
    ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('phrase','need this', 'count', UNIFORM(5,200,RANDOM()))) AS COMMENT_PHRASES,
    ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('theme','where_to_buy','sentiment','positive')) AS COMMENT_THEME_INSIGHTS,
    ARRAY_CONSTRUCT(LOWER(SPLIT_PART(product_name,' ',2)), product_brand) AS MATCHED_KEYWORDS_LIST,
    -- 88-96 metadata & geographic spillover
    CASE WHEN is_mismatch THEN 'Honestly not sure what gadget this is but the vibe is immaculate'
         ELSE 'Obsessed with my new ' || product_name || ' 😍 #Aeris & Novo #' || REPLACE(product_brand,' ','') END AS CAPTION,
    DATEADD('hour', UNIFORM(1,6,RANDOM()), uploaded_at)               AS SYNCED_AT,
    country_code                                                      AS HOME_REGION,
    ROUND(IFF(expected_trend IN ('Ascending','Peak') AND country_code='US',
              UNIFORM(45,70,RANDOM()), UNIFORM(72,96,RANDOM()))/100.0, 2) AS HOME_REGION_PCT,
    ROUND(1 - IFF(expected_trend IN ('Ascending','Peak') AND country_code='US',
              UNIFORM(45,70,RANDOM()), UNIFORM(72,96,RANDOM()))/100.0, 2) AS SPILLOVER_PCT,
    IFF(expected_trend IN ('Ascending','Peak'), UNIFORM(4,12,RANDOM()), UNIFORM(0,4,RANDOM())) AS SPILLOVER_COUNTRIES,
    ROUND(total_comments * IFF(expected_trend IN ('Ascending','Peak'), UNIFORM(20,45,RANDOM()), UNIFORM(2,12,RANDOM()))/100.0) AS SPILLOVER_TOTAL_COMMENTERS,
    ROUND(total_comments * IFF(expected_trend IN ('Ascending','Peak'), UNIFORM(25,55,RANDOM()), UNIFORM(3,15,RANDOM()))/100.0) AS SPILLOVER_TOTAL_COMMENTS,
    CASE WHEN country_code='US' THEN ARRAY_CONSTRUCT(
            OBJECT_CONSTRUCT('region','DE','pct', ROUND(UNIFORM(8,22,RANDOM())/100.0,2)),
            OBJECT_CONSTRUCT('region','UK','pct', ROUND(UNIFORM(6,18,RANDOM())/100.0,2)),
            OBJECT_CONSTRUCT('region','FR','pct', ROUND(UNIFORM(4,14,RANDOM())/100.0,2)),
            OBJECT_CONSTRUCT('region','MX','pct', ROUND(UNIFORM(3,10,RANDOM())/100.0,2)))
         ELSE ARRAY_CONSTRUCT(
            OBJECT_CONSTRUCT('region','US','pct', ROUND(UNIFORM(10,30,RANDOM())/100.0,2))) END AS SPILLOVER_REGIONS_TOP10,
    -- 97-106 raw JSON payload columns (dropped by the staging view)
    OBJECT_CONSTRUCT('source','signaliq','ingested', uploaded_at)         AS SOURCE_RECORD,
    OBJECT_CONSTRUCT('post_id','KY'||post_seq::STRING,'platform',platform) AS PAYLOAD,
    OBJECT_CONSTRUCT('impressions',total_impressions,'likes',total_likes) AS POST_METRICS_PAYLOAD,
    OBJECT_CONSTRUCT('model','signaliq-vision-2','sentiment',ROUND(UNIFORM(40,98,RANDOM())/100.0,2)) AS AI_ANALYSIS_PAYLOAD,
    OBJECT_CONSTRUCT('transcript',
        'Hey guys, today I am trying the ' || IFF(is_mismatch, alt_product_name, product_name) ||
        ' and honestly it did not disappoint. Link in my bio, use my code to save.',
        'frame_count', UNIFORM(120,400,RANDOM()))                     AS VIDEO_ANALYSIS_PAYLOAD,
    OBJECT_CONSTRUCT('detected', IFF(is_mismatch, alt_product_name, product_name),
        'confidence', CASE WHEN is_mismatch THEN 'low' ELSE 'high' END) AS PRODUCT_DETECTION_PAYLOAD,
    OBJECT_CONSTRUCT('positive', ROUND(UNIFORM(45,85,RANDOM())/100.0,2)) AS COMMENT_ANALYSIS_PAYLOAD,
    OBJECT_CONSTRUCT('home', country_code)                            AS SPILLOVER_PAYLOAD,
    OBJECT_CONSTRUCT('segment', segment)                              AS CLASSIFICATION_PAYLOAD,
    CURRENT_TIMESTAMP()                                               AS DBT_LOADED_AT,
    -- carry-throughs used to build companion tables / analytics (also kept on FLAT)
    product_id   AS _PRODUCT_ID,
    market_id    AS _MARKET_ID,
    creator_id   AS _CREATOR_ID,
    event_id     AS _EVENT_ID,
    is_mismatch  AS _IS_MISMATCH
FROM derived;

-- Inject ~14% duplicate POST_KEY rows (later SYNCED_AT, jittered metrics) to
-- reproduce SignalIQ's documented non-unique grain.
INSERT INTO DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT
SELECT
    POST_KEY, POST_ID, PLATFORM, USERNAME, POST_URL, UPLOADED_AT, FOLLOWER_COUNT,
    CREATOR_REGION, CREATOR_MEDIAN_VIEWS, CREATOR_TIER, POST_TYPE, POST_SOURCE, POST_FORMAT,
    CAMPAIGN_NAME, CAMPAIGN_ID, CAMPAIGN_COUNTRY, CAMPAIGN_ADDITIONAL_COUNTRIES, CAMPAIGN_PRODUCT,
    CREATOR_TYPES, RELATIONSHIP_STATUS, IS_AD, PAID_MEDIA_PROBABILITY, PAID_VIEWS_RATIO,
    ROUND(TOTAL_IMPRESSIONS * 1.08), ROUND(PAID_IMPRESSIONS_EST*1.08), ROUND(ORGANIC_IMPRESSIONS_EST*1.08),
    PAID_WEIGHTED_ENGAGEMENTS_EST, TOTAL_WEIGHTED_ENGAGEMENTS, ORGANIC_WEIGHTED_ENGAGEMENTS_EST,
    ROUND(TOTAL_LIKES*1.08), ROUND(TOTAL_COMMENTS*1.08), ROUND(TOTAL_SHARES*1.08), ROUND(TOTAL_SAVES*1.08),
    ENGAGEMENT_RATE, WER, TOTAL_WEIGHTED_ENGAGEMENT_RATE, PAID_WEIGHTED_ENGAGEMENT_RATE, ORGANIC_WEIGHTED_ENGAGEMENT_RATE,
    ROUND(EMV*1.08,2), FEE, PERFORMANCE_RATIO,
    BRAND_INTEGRATION_SCORE, DEPTH_OF_MENTION, PRODUCT_VISIBILITY, AI_SENTIMENT_SCORE, CALL_TO_ACTION,
    PRODUCT_USAGE, SCREEN_TIME, DEMONSTRATION, FILMING_QUALITY, FILMING_LOCATION, AUDIO_TYPE, CONTENT_TYPE,
    CREATIVE_SENTIMENT, AI_DESCRIPTION, LANGUAGE, HOOK, HOOK_DESCRIPTION, HOOK_CHANNEL, HOOK_TEXT,
    EMOTIONAL_TONE, PRIMARY_LEVER, SECONDARY_LEVERS, FACE_PRESENCE, EDIT_PACE, NUMBER_OF_PEOPLE,
    ESTIMATED_SCENE_COUNT, PRODUCT_FIRST_APPEARANCE_PCT, CTA_TYPE, IS_DISCLOSED_AD, PRODUCT_BRAND,
    PRODUCT_CATEGORY, PRODUCT_CONFIDENCE, PRODUCT_SCREEN_TIME_PCT, PRODUCT_FRAMES_VISIBLE, PRODUCT_NAME,
    PRODUCT_USAGE_SHOWN, PRODUCTS_JSON, PRODUCTS_DENORMALIZED, COMMENT_SENTIMENT_POSITIVE,
    COMMENT_SENTIMENT_NEUTRAL, COMMENT_SENTIMENT_NEGATIVE, COMMENT_THEMES, COMMENT_INSIGHTS, COMMENT_PHRASES,
    COMMENT_THEME_INSIGHTS, MATCHED_KEYWORDS_LIST, CAPTION,
    DATEADD('hour', UNIFORM(8,40,RANDOM()), SYNCED_AT) AS SYNCED_AT,
    HOME_REGION, HOME_REGION_PCT, SPILLOVER_PCT, SPILLOVER_COUNTRIES, SPILLOVER_TOTAL_COMMENTERS,
    SPILLOVER_TOTAL_COMMENTS, SPILLOVER_REGIONS_TOP10, SOURCE_RECORD, PAYLOAD, POST_METRICS_PAYLOAD,
    AI_ANALYSIS_PAYLOAD, VIDEO_ANALYSIS_PAYLOAD, PRODUCT_DETECTION_PAYLOAD, COMMENT_ANALYSIS_PAYLOAD,
    SPILLOVER_PAYLOAD, CLASSIFICATION_PAYLOAD, CURRENT_TIMESTAMP() AS DBT_LOADED_AT,
    _PRODUCT_ID, _MARKET_ID, _CREATOR_ID, _EVENT_ID, _IS_MISMATCH
FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT
WHERE MOD(TRY_TO_NUMBER(SUBSTR(POST_KEY,3)), 7) = 3;

-- ============================================================
-- STAGING VIEW: SIGNALIQ.SOCIAL_POSTS  (96 columns, payloads dropped)
-- Pass-through (NOT deduped) - mirrors dbt model stg_signaliq__social_posts.
-- ============================================================
CREATE OR REPLACE VIEW DEMO_DB.SIGNALIQ.SOCIAL_POSTS
    COMMENT = 'dbt-style staging view over SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT. POST_KEY is NOT unique - dedupe with QUALIFY ROW_NUMBER() OVER (PARTITION BY POST_KEY ORDER BY SYNCED_AT DESC)=1 before aggregating metrics.'
AS SELECT
    POST_KEY, POST_ID, PLATFORM, USERNAME, POST_URL, UPLOADED_AT, FOLLOWER_COUNT,
    CREATOR_REGION, CREATOR_MEDIAN_VIEWS, CREATOR_TIER, POST_TYPE, POST_SOURCE, POST_FORMAT,
    CAMPAIGN_NAME, CAMPAIGN_ID, CAMPAIGN_COUNTRY, CAMPAIGN_ADDITIONAL_COUNTRIES, CAMPAIGN_PRODUCT,
    CREATOR_TYPES, RELATIONSHIP_STATUS, IS_AD, PAID_MEDIA_PROBABILITY, PAID_VIEWS_RATIO,
    TOTAL_IMPRESSIONS, PAID_IMPRESSIONS_EST, ORGANIC_IMPRESSIONS_EST, PAID_WEIGHTED_ENGAGEMENTS_EST,
    TOTAL_WEIGHTED_ENGAGEMENTS, ORGANIC_WEIGHTED_ENGAGEMENTS_EST, TOTAL_LIKES, TOTAL_COMMENTS,
    TOTAL_SHARES, TOTAL_SAVES, ENGAGEMENT_RATE, WER, TOTAL_WEIGHTED_ENGAGEMENT_RATE,
    PAID_WEIGHTED_ENGAGEMENT_RATE, ORGANIC_WEIGHTED_ENGAGEMENT_RATE, EMV, FEE, PERFORMANCE_RATIO,
    BRAND_INTEGRATION_SCORE, DEPTH_OF_MENTION, PRODUCT_VISIBILITY, AI_SENTIMENT_SCORE, CALL_TO_ACTION,
    PRODUCT_USAGE, SCREEN_TIME, DEMONSTRATION, FILMING_QUALITY, FILMING_LOCATION, AUDIO_TYPE, CONTENT_TYPE,
    CREATIVE_SENTIMENT, AI_DESCRIPTION, LANGUAGE, HOOK, HOOK_DESCRIPTION, HOOK_CHANNEL, HOOK_TEXT,
    EMOTIONAL_TONE, PRIMARY_LEVER, SECONDARY_LEVERS, FACE_PRESENCE, EDIT_PACE, NUMBER_OF_PEOPLE,
    ESTIMATED_SCENE_COUNT, PRODUCT_FIRST_APPEARANCE_PCT, CTA_TYPE, IS_DISCLOSED_AD, PRODUCT_BRAND,
    PRODUCT_CATEGORY, PRODUCT_CONFIDENCE, PRODUCT_SCREEN_TIME_PCT, PRODUCT_FRAMES_VISIBLE, PRODUCT_NAME,
    PRODUCT_USAGE_SHOWN, PRODUCTS_JSON, PRODUCTS_DENORMALIZED, COMMENT_SENTIMENT_POSITIVE,
    COMMENT_SENTIMENT_NEUTRAL, COMMENT_SENTIMENT_NEGATIVE, COMMENT_THEMES, COMMENT_INSIGHTS, COMMENT_PHRASES,
    COMMENT_THEME_INSIGHTS, MATCHED_KEYWORDS_LIST, CAPTION, SYNCED_AT, HOME_REGION, HOME_REGION_PCT,
    SPILLOVER_PCT, SPILLOVER_COUNTRIES, SPILLOVER_TOTAL_COMMENTERS, SPILLOVER_TOTAL_COMMENTS,
    SPILLOVER_REGIONS_TOP10
FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT;

-- ============================================================
-- COMPANION FLAT TABLES (mirror RAW.SIGNALIQ_INGESTION siblings)
-- ============================================================
-- Per-product detection rows (one per detected product per post)
CREATE OR REPLACE TABLE DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_PRODUCTS_FLAT AS
SELECT
    f.POST_KEY,
    pj.value:name::STRING        AS PRODUCT_NAME,
    pj.value:brand::STRING       AS PRODUCT_BRAND,
    pj.value:confidence::STRING  AS PRODUCT_CONFIDENCE,
    f.PRODUCT_SCREEN_TIME_PCT,
    f.PRODUCT_FRAMES_VISIBLE      AS FRAMES_VISIBLE,
    ARRAY_SIZE(f.PRODUCT_FRAMES_VISIBLE) AS FRAMES_VISIBLE_COUNT,
    f.SYNCED_AT
FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT f,
     LATERAL FLATTEN(input => f.PRODUCTS_JSON) pj;

-- Per-region geographic spillover rows
CREATE OR REPLACE TABLE DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_SPILLOVER_REGIONS_FLAT AS
SELECT
    f.POST_KEY,
    f._PRODUCT_ID                AS PRODUCT_ID,
    f.HOME_REGION,
    sr.value:region::STRING      AS SPILLOVER_REGION,
    sr.value:pct::FLOAT          AS SPILLOVER_REGION_PCT,
    f.SYNCED_AT
FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT f,
     LATERAL FLATTEN(input => f.SPILLOVER_REGIONS_TOP10) sr;

SELECT 'SignalIQ social feed loaded' AS status,
    (SELECT COUNT(*) FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT) AS flat_rows,
    (SELECT COUNT(DISTINCT POST_KEY) FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT) AS distinct_post_keys,
    (SELECT COUNT(*) FROM DEMO_DB.SIGNALIQ.SOCIAL_POSTS) AS view_rows,
    (SELECT COUNT(*) FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_PRODUCTS_FLAT) AS product_rows,
    (SELECT COUNT(*) FROM DEMO_DB.SIGNALIQ_INGESTION.SOCIAL_POSTS_SPILLOVER_REGIONS_FLAT) AS spillover_rows;
