-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 02 - Synthetic Data Generation
-- Target: DEMO_DB.SOCIAL_NBA
-- ============================================================
-- Generates ~90 days of commerce + media + social data with
-- engineered viral events and stockout-during-spike scenarios.
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA DEMO_DB.SOCIAL_NBA;
USE WAREHOUSE SOCIAL_NBA_WH;

-- ============================================================
-- TABLE: PRODUCTS  (~40 SKUs across 4 segments)
-- ============================================================
CREATE OR REPLACE TABLE PRODUCTS (
    PRODUCT_ID    INT,
    SKU           VARCHAR(20),
    PRODUCT_NAME  VARCHAR(100),
    BRAND         VARCHAR(20),
    SEGMENT       VARCHAR(40),
    SUBCATEGORY   VARCHAR(50),
    PRICE         FLOAT,
    LAUNCH_DATE   DATE,
    IS_HERO       BOOLEAN
);

INSERT INTO PRODUCTS VALUES
-- Beauty & Home (heroes + supporting) ---------------------------------------
(1,  'AE-FLOWSTYLE',   'Aeris FlowStyle Air Styler',         'Aeris', 'Beauty & Home', 'Hair Care',         279, '2024-09-01', TRUE),
(2,  'AE-SWIFTDRY',    'Aeris SwiftDry Hair Dryer',          'Aeris', 'Beauty & Home', 'Hair Care',         199, '2024-11-15', TRUE),
(3,  'AE-LUMAGLOW',    'Aeris LumaGlow LED Face Mask',       'Aeris', 'Beauty & Home', 'Skin Care',         349, '2025-01-10', TRUE),
(4,  'AE-AEROBLADE',   'Aeris AeroBlade Fan',                'Aeris', 'Beauty & Home', 'Home Environment',  299, '2025-04-01', TRUE),
(5,  'AE-BREEZEFLOW',  'Aeris BreezeFlow Outdoor Fan',       'Aeris', 'Beauty & Home', 'Home Environment',  149, '2024-05-01', TRUE),
(6,  'AE-LUMAEYE',     'Aeris LumaGlow Under-Eye',           'Aeris', 'Beauty & Home', 'Skin Care',         249, '2025-02-20', FALSE),
(7,  'AE-FLOWFUSION',  'Aeris FlowFusion Styler',            'Aeris', 'Beauty & Home', 'Hair Care',         229, '2025-03-15', FALSE),
-- Cooking & Beverage (heroes + supporting) ----------------------------------
(8,  'NV-FROSTICREAM', 'Novo FrostiCream Ice Cream Maker',   'Novo', 'Cooking & Beverage', 'Frozen Treats', 199, '2023-06-01', TRUE),
(9,  'NV-SWIRLPRO',    'Novo SwirlPro Soft Serve',           'Novo', 'Cooking & Beverage', 'Frozen Treats', 349, '2025-03-01', TRUE),
(10, 'NV-FROSTISLUSH', 'Novo FrostiSlush Frozen Drink Maker','Novo', 'Cooking & Beverage', 'Frozen Drinks', 349, '2024-10-01', TRUE),
(11, 'NV-SIPSTER',     'Novo Sipster Drink System',          'Novo', 'Cooking & Beverage', 'Beverages',     99,  '2024-02-01', TRUE),
(12, 'NV-FROSTICRMDLX','Novo FrostiCream Deluxe',            'Novo', 'Cooking & Beverage', 'Frozen Treats', 249, '2024-04-01', FALSE),
(13, 'NV-ZIP',         'Novo Zip Portable Blender',          'Novo', 'Cooking & Beverage', 'Blenders',      59,  '2023-08-01', FALSE),
(14, 'NV-SENSEBLEND',  'Novo SenseBlend Power Blender',      'Novo', 'Cooking & Beverage', 'Blenders',      199, '2024-09-01', FALSE),
(15, 'NV-PROBLEND',    'Novo Professional Blender',          'Novo', 'Cooking & Beverage', 'Blenders',      99,  '2022-01-01', FALSE),
(16, 'NV-BARISTA',     'Novo Espresso & Coffee Barista',     'Novo', 'Cooking & Beverage', 'Coffee',        249, '2024-08-01', FALSE),
(17, 'NV-DUALBREW',    'Novo DualBrew Coffee Maker',         'Novo', 'Cooking & Beverage', 'Coffee',        199, '2023-03-01', FALSE),
-- Food Prep -----------------------------------------------------------------
(18, 'NV-CHEF14',      'Novo ChefPro 14-in-1',               'Novo', 'Food Prep', 'Multi-Cooker',          229, '2023-01-01', FALSE),
(19, 'NV-QUICKPOT',    'Novo QuickPot Rapid Cooker',         'Novo', 'Food Prep', 'Multi-Cooker',          159, '2023-05-01', FALSE),
(20, 'NV-AIRFRYPRO',   'Novo Air Fryer Pro',                 'Novo', 'Food Prep', 'Air Fryer',             129, '2022-06-01', TRUE),
(21, 'NV-DBLSTACK',    'Novo DoubleStack Air Fryer',         'Novo', 'Food Prep', 'Air Fryer',             229, '2024-07-01', FALSE),
(22, 'NV-COMBI',       'Novo Combi All-in-One',              'Novo', 'Food Prep', 'Multi-Cooker',          279, '2024-03-01', FALSE),
(23, 'NV-CRISPAIR',    'Novo CrispAir Fryer System',         'Novo', 'Food Prep', 'Air Fryer',             169, '2024-10-01', TRUE),
(24, 'NV-CHEFPC',      'Novo ChefPro Pressure Cooker',       'Novo', 'Food Prep', 'Pressure Cooker',       199, '2022-02-01', FALSE),
(25, 'NV-FOODPROC',    'Novo Professional Food Processor',   'Novo', 'Food Prep', 'Food Processor',        99,  '2022-09-01', FALSE),
(26, 'NV-EMBER',       'Novo Ember Outdoor Grill',           'Novo', 'Food Prep', 'Outdoor Cooking',       369, '2023-04-01', FALSE),
(27, 'NV-EMBERPIZZA',  'Novo Ember Pizza Oven',              'Novo', 'Food Prep', 'Outdoor Cooking',       399, '2024-05-01', FALSE),
-- Cleaning ------------------------------------------------------------------
(28, 'AE-SUMMIT',      'Aeris Summit Upright Vacuum',        'Aeris', 'Cleaning', 'Upright Vacuum',         399, '2023-02-01', FALSE),
(29, 'AE-SENSEPRO',    'Aeris SensePro Cordless',            'Aeris', 'Cleaning', 'Cordless Vacuum',        499, '2024-08-01', TRUE),
(30, 'AE-POWERSENSE',  'Aeris PowerSense Robot Vacuum',      'Aeris', 'Cleaning', 'Robot Vacuum',           599, '2024-09-15', TRUE),
(31, 'AE-GRIDPLUS',    'Aeris Grid Plus Robot Vacuum',       'Aeris', 'Cleaning', 'Robot Vacuum',           449, '2023-07-01', FALSE),
(32, 'AE-SUMMITCORD',  'Aeris Summit Cordless',              'Aeris', 'Cleaning', 'Cordless Vacuum',        449, '2023-03-01', FALSE),
(33, 'AE-AQUAVAC',    'Aeris AquaVac Cordless',             'Aeris', 'Cleaning', 'Wet/Dry Vacuum',         299, '2023-09-01', FALSE),
(34, 'AE-STEAMMOP',    'Aeris Steam Mop',                    'Aeris', 'Cleaning', 'Steam Mop',              99,  '2021-01-01', FALSE),
(35, 'AE-AIULTRA',     'Aeris AI Ultra Robot Vacuum',        'Aeris', 'Cleaning', 'Robot Vacuum',           379, '2022-10-01', FALSE),
(36, 'AE-CARPETPRO',   'Aeris CarpetPro',                    'Aeris', 'Cleaning', 'Carpet Cleaner',         349, '2023-06-01', FALSE),
(37, 'AE-CYCLONEMAX',  'Aeris CycloneMax Handheld',          'Aeris', 'Cleaning', 'Handheld Vacuum',        99,  '2021-05-01', FALSE),
(38, 'AE-SENSEHOME',   'Aeris SensePro Home Cleaning',       'Aeris', 'Cleaning', 'Cordless Vacuum',        549, '2025-01-20', FALSE),
(39, 'AE-CLEANCADDY',  'Aeris CleanCaddy Robot',             'Aeris', 'Cleaning', 'Robot Vacuum',           699, '2025-02-01', FALSE),
(40, 'NV-LUXECAFE',    'Novo Luxe Cafe Espresso',            'Novo', 'Cooking & Beverage', 'Coffee',       399, '2024-11-01', FALSE);

-- ============================================================
-- TABLE: MARKETS  (5 US sub-regions + UK/DE/FR/MX)
-- ============================================================
CREATE OR REPLACE TABLE MARKETS (
    MARKET_ID          INT,
    MARKET_NAME        VARCHAR(40),
    COUNTRY_CODE       VARCHAR(4),
    REGION_GROUP       VARCHAR(20),
    CURRENCY           VARCHAR(4),
    FULFILLMENT_CENTER VARCHAR(20),
    DEMAND_WEIGHT      FLOAT
);

INSERT INTO MARKETS VALUES
(1, 'US-Northeast', 'US', 'Americas', 'USD', 'FC-NJ', 0.18),
(2, 'US-Southeast', 'US', 'Americas', 'USD', 'FC-GA', 0.16),
(3, 'US-Midwest',   'US', 'Americas', 'USD', 'FC-IL', 0.14),
(4, 'US-West',      'US', 'Americas', 'USD', 'FC-CA', 0.17),
(5, 'US-Southwest', 'US', 'Americas', 'USD', 'FC-TX', 0.13),
(6, 'UK',           'UK', 'EMEA',     'GBP', 'FC-UK', 0.09),
(7, 'Germany',      'DE', 'EMEA',     'EUR', 'FC-DE', 0.06),
(8, 'France',       'FR', 'EMEA',     'EUR', 'FC-FR', 0.04),
(9, 'Mexico',       'MX', 'Americas', 'MXN', 'FC-MX', 0.03);

-- ============================================================
-- TABLE: CREATORS  (named celebs + generated long tail)
-- Aligned to the SignalIQ vendor feed: USERNAME, CREATOR_TIER
-- (nano/micro/mid/macro/elite), FOLLOWER_COUNT, CREATOR_REGION,
-- CREATOR_MEDIAN_VIEWS. First-party economics (fee/commission/deals)
-- are kept for ROI even though SignalIQ also carries per-post FEE/EMV.
-- ============================================================
CREATE OR REPLACE TABLE CREATORS (
    CREATOR_ID           INT,
    USERNAME             VARCHAR(60),
    DISPLAY_NAME         VARCHAR(80),
    CREATOR_TIER         VARCHAR(10),   -- nano | micro | mid | macro | elite
    FOLLOWER_COUNT       INT,
    CREATOR_MEDIAN_VIEWS INT,
    CREATOR_REGION       VARCHAR(8),
    PRIMARY_PLATFORM     VARCHAR(20),
    CONTRACT_TYPE        VARCHAR(12),
    MONTHLY_FEE          FLOAT,
    COMMISSION_RATE      FLOAT,
    HOME_MARKET_ID       INT,
    PRIMARY_SEGMENT      VARCHAR(40),
    IS_NAMED_TALENT      BOOLEAN
);

-- Named, high-profile talent
INSERT INTO CREATORS VALUES
(1, '@mayarivera',    'Maya Rivera',      'elite', 8200000,  2500000, 'US', 'TikTok',    'Paid', 120000, 0.08, 4, 'Beauty & Home', TRUE),
(2, '@marcusdeanfit',  'Marcus Dean',      'elite', 15000000, 3000000, 'US', 'Instagram', 'Paid', 250000, 0.05, 1, 'Cooking & Beverage', TRUE),
(3, '@jennaharlow',    'Jenna Harlow',     'elite', 12000000, 1800000, 'US', 'Instagram', 'Paid', 180000, 0.05, 4, 'Cleaning', TRUE),
(4, '@thehartleyhome', 'Dana Hartley',     'macro', 2400000,  800000, 'US', 'TikTok',    'Paid', 45000,  0.10, 5, 'Cooking & Beverage', TRUE);

-- Generated long tail (ids 5..120). Tier derived from a deterministic
-- per-row bucket (an uncorrelated RANDOM() subquery gets constant-folded).
INSERT INTO CREATORS
WITH gen AS (
    SELECT (SEQ4() + 5) AS creator_id
    FROM TABLE(GENERATOR(ROWCOUNT => 116))
),
firsts AS (SELECT column1 AS nm, column2 AS rn FROM VALUES
    ('Ava',1),('Liam',2),('Mia',3),('Noah',4),('Zoe',5),('Ethan',6),('Lily',7),('Mason',8),
    ('Chloe',9),('Lucas',10),('Ella',11),('Jack',12),('Nora',13),('Leo',14),('Aria',15),('Owen',16),
    ('Maya',17),('Kai',18),('Ruby',19),('Finn',20),('Ivy',21),('Jude',22),('Skye',23),('Cole',24),
    ('Demi',25),('Reed',26),('Layla',27),('Beau',28),('Remi',29),('Tate',30)),
lasts AS (SELECT column1 AS nm, column2 AS rn FROM VALUES
    ('Rivera',1),('Chen',2),('Patel',3),('Kim',4),('Lopez',5),('Nguyen',6),('Walsh',7),('Brooks',8),
    ('Diaz',9),('Cole',10),('Hayes',11),('Ford',12),('Ramos',13),('Pratt',14),('Quinn',15),('Vance',16),
    ('Wells',17),('Stone',18),('Reyes',19),('Frost',20)),
bucketed AS (
    SELECT g.creator_id, f.nm AS fnm, l.nm AS lnm,
        MOD(g.creator_id * 7 + 3, 10) AS b
    FROM gen g
    JOIN firsts f ON f.rn = MOD(g.creator_id, 30) + 1
    JOIN lasts  l ON l.rn = MOD(g.creator_id, 20) + 1
),
tiered AS (
    SELECT *,
        CASE WHEN b = 0 THEN 'elite' WHEN b BETWEEN 1 AND 2 THEN 'macro'
             WHEN b BETWEEN 3 AND 5 THEN 'mid'  WHEN b BETWEEN 6 AND 8 THEN 'micro'
             ELSE 'nano' END AS creator_tier,
        UNIFORM(1, 9, RANDOM()) AS home_market_id
    FROM bucketed
)
SELECT
    creator_id,
    '@' || LOWER(fnm) || LOWER(lnm) || MOD(creator_id, 97) AS username,
    fnm || ' ' || lnm AS display_name,
    creator_tier,
    CASE creator_tier
        WHEN 'elite' THEN UNIFORM(5000000, 15000000, RANDOM())
        WHEN 'macro' THEN UNIFORM(1000000, 4999999, RANDOM())
        WHEN 'mid'   THEN UNIFORM(250000, 999999, RANDOM())
        WHEN 'micro' THEN UNIFORM(50000, 249999, RANDOM())
        ELSE UNIFORM(5000, 49999, RANDOM()) END AS follower_count,
    ROUND(follower_count * UNIFORM(5, 25, RANDOM()) / 100.0) AS creator_median_views,
    CASE WHEN home_market_id <= 5 THEN 'US' WHEN home_market_id = 6 THEN 'UK'
         WHEN home_market_id = 7 THEN 'DE' WHEN home_market_id = 8 THEN 'FR'
         ELSE 'MX' END AS creator_region,
    CASE WHEN UNIFORM(1,10,RANDOM()) <= 7 THEN 'TikTok'
         WHEN UNIFORM(1,10,RANDOM()) <= 9 THEN 'Instagram' ELSE 'YouTube' END AS primary_platform,
    CASE WHEN UNIFORM(1,10,RANDOM()) <= 5 THEN 'Affiliate'
         WHEN UNIFORM(1,10,RANDOM()) <= 8 THEN 'Paid' ELSE 'Gifted' END AS contract_type,
    CASE creator_tier
        WHEN 'elite' THEN UNIFORM(40000, 120000, RANDOM())
        WHEN 'macro' THEN UNIFORM(8000, 40000, RANDOM())
        WHEN 'mid'   THEN UNIFORM(3000, 12000, RANDOM())
        WHEN 'micro' THEN UNIFORM(800, 4000, RANDOM())
        ELSE UNIFORM(100, 900, RANDOM()) END AS monthly_fee,
    ROUND(UNIFORM(5, 15, RANDOM()) / 100.0, 2) AS commission_rate,
    home_market_id,
    CASE UNIFORM(1,4,RANDOM())
        WHEN 1 THEN 'Beauty & Home' WHEN 2 THEN 'Cooking & Beverage'
        WHEN 3 THEN 'Food Prep' ELSE 'Cleaning' END AS primary_segment,
    FALSE AS is_named_talent
FROM tiered;

SELECT 'Products, Markets, Creators loaded' AS status,
    (SELECT COUNT(*) FROM PRODUCTS) AS products,
    (SELECT COUNT(*) FROM MARKETS) AS markets,
    (SELECT COUNT(*) FROM CREATORS) AS creators;

-- ============================================================
-- TABLE: VIRAL_EVENTS  (the engineered narrative spikes)
-- Dates are relative to CURRENT_DATE so the demo always looks "live".
-- Drives boosted metrics in SOCIAL_POSTS + SALES_DAILY, and stockouts.
-- ============================================================
CREATE OR REPLACE TABLE VIRAL_EVENTS (
    EVENT_ID            INT,
    PRODUCT_ID          INT,
    MARKET_ID           INT,
    PLATFORM            VARCHAR(20),
    EVENT_START         DATE,
    PEAK_DATE           DATE,
    EVENT_END           DATE,
    PEAK_MULTIPLIER     FLOAT,
    WAS_ORGANIC         BOOLEAN,
    TRIGGER_CREATOR_ID  INT,
    CAUSES_STOCKOUT     BOOLEAN,
    EXPECTED_TREND      VARCHAR(12),
    NARRATIVE           VARCHAR(400)
);

INSERT INTO VIRAL_EVENTS
SELECT column1, column2, column3, column4,
    DATEADD('day', column5, CURRENT_DATE()),
    DATEADD('day', column6, CURRENT_DATE()),
    DATEADD('day', column7, CURRENT_DATE()),
    column8, column9, column10, column11, column12, column13
FROM VALUES
-- id, prod, mkt, platform, start_off, peak_off, end_off, mult, organic, trigger_creator, stockout, trend, narrative
(1, 3, 4, 'TikTok', -14, -1, 12, 14, FALSE, 1, FALSE, 'Ascending',
   'Maya Rivera LumaGlow paid partnership reposted organically (behind-the-scenes travel vlog). Engagement still climbing in US-West.'),
(2, 4, 1, 'TikTok', -22, -4, 10, 20, TRUE, NULL, TRUE, 'Peak',
   'AeroBlade oscillating-fan bedroom video set to a trending audio hit 32M+ views. Now the most-viewed product of all time. US-Northeast inventory under pressure.'),
(3, 10, 6, 'TikTok', -34, -20, -2, 9, TRUE, NULL, FALSE, 'Tapering',
   'FrostiSlush frozen-cocktail summer trend in the UK. Past peak, attention tapering - candidate for paid reinforcement.'),
(4, 9, 5, 'TikTok', -58, -45, -28, 12, FALSE, 4, FALSE, 'Declining',
   'SwirlPro launch with a macro home-and-family creator - sold 1 unit every 8 seconds at launch. Now well past the launch curve.'),
(5, 1, 7, 'TikTok', -42, -30, -14, 8, TRUE, NULL, TRUE, 'Declining',
   'FlowStyle blowout trend spiked in Germany. DE fulfillment center stocked out mid-spike - missed demand.'),
(6, 3, 6, 'TikTok', -10, 2, 20, 7, FALSE, 1, FALSE, 'Ascending',
   'LumaGlow spillover into the UK market following US momentum. Early-stage ascending trend.');

-- ============================================================
-- NOTE: The social-post layer now lives in 02a_signaliq_social.sql, which
-- builds a SignalIQ-shaped two-layer model (SIGNALIQ_INGESTION.SOCIAL_POSTS_FLAT
-- physical table + SIGNALIQ.SOCIAL_POSTS staging view). Run 02a after 02.
-- ============================================================

-- ============================================================
-- TABLE: SALES_DAILY  (date x product x market x channel; ~1.3M rows)
-- TikTok Shop gets full viral lift; other channels get spillover.
-- Stockout events suppress fulfillable units post-peak (missed demand).
-- ============================================================
CREATE OR REPLACE TABLE SALES_DAILY (
    SALE_DATE      DATE,
    PRODUCT_ID     INT,
    MARKET_ID      INT,
    CHANNEL        VARCHAR(16),
    UNITS_SOLD     INT,
    REVENUE        FLOAT,
    GMV            FLOAT,
    UNITS_RETURNED INT,
    EVENT_ID       INT
);

INSERT INTO SALES_DAILY
WITH dates AS (
    SELECT DATEADD('day', -1*SEQ4(), CURRENT_DATE()) AS sale_date
    FROM TABLE(GENERATOR(ROWCOUNT => 90))
),
channels AS (
    SELECT column1 AS channel, column2 AS share FROM VALUES
        ('TikTok Shop', 0.18), ('Amazon', 0.38), ('DTC', 0.20), ('Retail', 0.24)
),
grid AS (
    SELECT d.sale_date, p.product_id, p.price, p.is_hero,
           m.market_id, m.demand_weight, c.channel, c.share
    FROM dates d
    CROSS JOIN PRODUCTS p
    CROSS JOIN MARKETS m
    CROSS JOIN channels c
),
evented AS (
    SELECT g.*, ve.event_id, ve.causes_stockout, ve.peak_date, ve.event_end,
        CASE WHEN ve.event_id IS NULL THEN 1.0
            ELSE 1 + (ve.peak_multiplier - 1) * GREATEST(0,
                1 - ABS(DATEDIFF('day', ve.peak_date, g.sale_date)) /
                    NULLIF(IFF(g.sale_date <= ve.peak_date,
                               DATEDIFF('day', ve.event_start, ve.peak_date),
                               DATEDIFF('day', ve.peak_date, ve.event_end)), 0))
        END AS event_mult
    FROM grid g
    LEFT JOIN VIRAL_EVENTS ve
        ON ve.product_id = g.product_id AND ve.market_id = g.market_id
       AND g.sale_date BETWEEN ve.event_start AND ve.event_end
),
calc AS (
    SELECT *,
        CASE WHEN price < 100 THEN 320 WHEN price < 250 THEN 144
             WHEN price < 400 THEN 72 ELSE 40 END AS base_units,
        IFF(is_hero, 2.2, 1.0) AS hero_mult,
        (demand_weight * 5) AS market_w,
        IFF(channel = 'TikTok Shop', event_mult, 1 + (event_mult - 1) * 0.25) AS applied_mult,
        CASE WHEN event_id IS NOT NULL AND causes_stockout
                  AND sale_date BETWEEN DATEADD('day', -1, peak_date) AND event_end
                  AND channel IN ('TikTok Shop', 'DTC') THEN 0.3 ELSE 1.0 END AS stockout_factor
    FROM evented
),
final AS (
    SELECT sale_date, product_id, market_id, channel, price, event_id,
        GREATEST(0, ROUND(base_units * hero_mult * market_w * share
            * (UNIFORM(60,140,RANDOM())/100.0) * applied_mult * stockout_factor)) AS units_sold
    FROM calc
)
SELECT sale_date, product_id, market_id, channel,
    units_sold,
    ROUND(units_sold * price, 2) AS revenue,
    IFF(channel = 'TikTok Shop', ROUND(units_sold * price, 2), 0) AS gmv,
    ROUND(units_sold * UNIFORM(3,12,RANDOM())/100.0) AS units_returned,
    event_id
FROM final;

-- ============================================================
-- TABLE: INVENTORY_DAILY  (date x product x fulfillment center)
-- Stockout events drive days_of_supply to ~0 during the spike.
-- ============================================================
CREATE OR REPLACE TABLE INVENTORY_DAILY (
    SNAPSHOT_DATE      DATE,
    PRODUCT_ID         INT,
    MARKET_ID          INT,
    FULFILLMENT_CENTER VARCHAR(20),
    UNITS_ON_HAND      INT,
    UNITS_IN_TRANSIT   INT,
    DAILY_DEMAND_EST   INT,
    DAYS_OF_SUPPLY     FLOAT,
    REORDER_FLAG       BOOLEAN
);

INSERT INTO INVENTORY_DAILY
WITH dates AS (
    SELECT DATEADD('day', -1*SEQ4(), CURRENT_DATE()) AS snapshot_date
    FROM TABLE(GENERATOR(ROWCOUNT => 90))
),
grid AS (
    SELECT d.snapshot_date, p.product_id, p.price, p.is_hero,
           m.market_id, m.demand_weight, m.fulfillment_center
    FROM dates d CROSS JOIN PRODUCTS p CROSS JOIN MARKETS m
),
evented AS (
    SELECT g.*, ve.event_id, ve.causes_stockout, ve.peak_date, ve.event_end,
        CASE WHEN ve.event_id IS NULL THEN 1.0
            ELSE 1 + (ve.peak_multiplier - 1) * GREATEST(0,
                1 - ABS(DATEDIFF('day', ve.peak_date, g.snapshot_date)) /
                    NULLIF(IFF(g.snapshot_date <= ve.peak_date,
                               DATEDIFF('day', ve.event_start, ve.peak_date),
                               DATEDIFF('day', ve.peak_date, ve.event_end)), 0))
        END AS event_mult
    FROM grid g
    LEFT JOIN VIRAL_EVENTS ve
        ON ve.product_id = g.product_id AND ve.market_id = g.market_id
       AND g.snapshot_date BETWEEN ve.event_start AND ve.event_end
),
calc AS (
    SELECT *,
        ROUND((CASE WHEN price < 100 THEN 320 WHEN price < 250 THEN 144
                    WHEN price < 400 THEN 72 ELSE 40 END)
              * IFF(is_hero, 2.2, 1.0) * (demand_weight * 5) * event_mult) AS daily_demand_est,
        CASE WHEN event_id IS NOT NULL AND causes_stockout
                  AND snapshot_date BETWEEN DATEADD('day', -1, peak_date) AND event_end
             THEN TRUE ELSE FALSE END AS in_stockout
    FROM evented
)
SELECT snapshot_date, product_id, market_id, fulfillment_center,
    CASE WHEN in_stockout THEN GREATEST(0, ROUND(daily_demand_est * UNIFORM(0,10,RANDOM())/100.0))
         ELSE ROUND(GREATEST(daily_demand_est,1) * UNIFORM(2000,6000,RANDOM())/100.0) END AS units_on_hand,
    CASE WHEN in_stockout THEN ROUND(GREATEST(daily_demand_est,1) * UNIFORM(2000,6000,RANDOM())/100.0)
         ELSE ROUND(GREATEST(daily_demand_est,1) * UNIFORM(500,2000,RANDOM())/100.0) END AS units_in_transit,
    GREATEST(daily_demand_est, 1) AS daily_demand_est,
    ROUND(DIV0(
        CASE WHEN in_stockout THEN GREATEST(0, ROUND(daily_demand_est * UNIFORM(0,10,RANDOM())/100.0))
             ELSE ROUND(GREATEST(daily_demand_est,1) * UNIFORM(2000,6000,RANDOM())/100.0) END,
        GREATEST(daily_demand_est, 1)), 1) AS days_of_supply,
    IFF(in_stockout, TRUE, FALSE) AS reorder_flag
FROM calc;

-- ============================================================
-- TABLE: MEDIA_SPEND_DAILY  (date x product x market x media channel)
-- Structural market ROAS variance (US high, FR/MX lower) + event lift.
-- ============================================================
CREATE OR REPLACE TABLE MEDIA_SPEND_DAILY (
    SPEND_DATE         DATE,
    PRODUCT_ID         INT,
    MARKET_ID          INT,
    MEDIA_CHANNEL      VARCHAR(16),
    SPEND              FLOAT,
    IMPRESSIONS        INT,
    CLICKS             INT,
    ATTRIBUTED_REVENUE FLOAT,
    EVENT_ID           INT
);

INSERT INTO MEDIA_SPEND_DAILY
WITH dates AS (
    SELECT DATEADD('day', -1*SEQ4(), CURRENT_DATE()) AS spend_date
    FROM TABLE(GENERATOR(ROWCOUNT => 90))
),
mchannels AS (
    SELECT column1 AS media_channel, column2 AS base_spend, column3 AS base_roas FROM VALUES
        ('Paid Social', 1.0, 3.2), ('Affiliate', 0.6, 4.5), ('Search', 0.8, 5.0),
        ('Influencer', 1.2, 3.8), ('CTV', 0.7, 2.4)
),
grid AS (
    SELECT d.spend_date, p.product_id, p.price, p.is_hero,
           m.market_id, m.country_code, m.demand_weight,
           c.media_channel, c.base_spend, c.base_roas
    FROM dates d CROSS JOIN PRODUCTS p CROSS JOIN MARKETS m CROSS JOIN mchannels c
),
evented AS (
    SELECT g.*, ve.event_id,
        CASE WHEN ve.event_id IS NULL THEN 1.0
            ELSE 1 + (ve.peak_multiplier - 1) * GREATEST(0,
                1 - ABS(DATEDIFF('day', ve.peak_date, g.spend_date)) /
                    NULLIF(IFF(g.spend_date <= ve.peak_date,
                               DATEDIFF('day', ve.event_start, ve.peak_date),
                               DATEDIFF('day', ve.peak_date, ve.event_end)), 0))
        END AS event_mult
    FROM grid g
    LEFT JOIN VIRAL_EVENTS ve
        ON ve.product_id = g.product_id AND ve.market_id = g.market_id
       AND g.spend_date BETWEEN ve.event_start AND ve.event_end
),
calc AS (
    SELECT *,
        -- market efficiency: US strongest, MX/FR weakest -> ROI variance story
        CASE country_code WHEN 'US' THEN 1.15 WHEN 'UK' THEN 1.0
             WHEN 'DE' THEN 0.9 WHEN 'FR' THEN 0.75 ELSE 0.65 END AS market_eff,
        ROUND(base_spend * IFF(is_hero, 2.5, 1.0) * (demand_weight*5)
              * (UNIFORM(60,140,RANDOM())/100.0) * 1500) AS spend_amt
    FROM evented
)
SELECT spend_date, product_id, market_id, media_channel,
    spend_amt AS spend,
    ROUND(spend_amt / (UNIFORM(8,18,RANDOM())/1000.0)) AS impressions,
    ROUND(spend_amt / (UNIFORM(8,18,RANDOM())/1000.0) * UNIFORM(8,30,RANDOM())/1000.0) AS clicks,
    ROUND(spend_amt * base_roas * market_eff
          * (1 + (event_mult-1)*0.5) * (UNIFORM(70,130,RANDOM())/100.0), 2) AS attributed_revenue,
    event_id
FROM calc;

-- ============================================================
-- TABLE: SOCIAL_BENCHMARKS  (internal metric vs internet trend)
-- date x topic x country : external search index + share-of-voice
-- ============================================================
CREATE OR REPLACE TABLE SOCIAL_BENCHMARKS (
    BENCHMARK_DATE         DATE,
    TOPIC                  VARCHAR(40),
    COUNTRY_CODE           VARCHAR(4),
    PLATFORM               VARCHAR(20),
    EXTERNAL_SEARCH_INDEX  FLOAT,
    CATEGORY_SHARE_OF_VOICE FLOAT,
    COMPETITOR_SOV         FLOAT
);

INSERT INTO SOCIAL_BENCHMARKS
WITH dates AS (
    SELECT DATEADD('day', -1*SEQ4(), CURRENT_DATE()) AS benchmark_date
    FROM TABLE(GENERATOR(ROWCOUNT => 90))
),
topics AS (
    SELECT column1 AS topic FROM VALUES
        ('Frozen Treats'), ('Hair Styling'), ('LED Skincare'), ('Outdoor Fans'),
        ('Robot Vacuums'), ('Air Fryers'), ('Frozen Drinks'), ('Cordless Vacuums')
),
countries AS (SELECT DISTINCT country_code FROM MARKETS)
SELECT d.benchmark_date, t.topic, c.country_code, 'TikTok' AS platform,
    ROUND(50 + 30*SIN(DATEDIFF('day','2026-01-01',d.benchmark_date)/14.0)
          + UNIFORM(-10,10,RANDOM()), 1) AS external_search_index,
    ROUND(UNIFORM(15,45,RANDOM()) + 10*SIN(DATEDIFF('day','2026-01-01',d.benchmark_date)/20.0), 1) AS category_share_of_voice,
    ROUND(UNIFORM(25,55,RANDOM()), 1) AS competitor_sov
FROM dates d CROSS JOIN topics t CROSS JOIN countries c;

-- ============================================================
-- TABLE: CREATOR_DEALS  (active paid/affiliate deals per creator)
-- ============================================================
CREATE OR REPLACE TABLE CREATOR_DEALS (
    DEAL_ID        INT,
    CREATOR_ID     INT,
    PRODUCT_ID     INT,
    SEGMENT        VARCHAR(40),
    START_DATE     DATE,
    END_DATE       DATE,
    TOTAL_FEE      FLOAT,
    DELIVERABLES   INT
);

INSERT INTO CREATOR_DEALS
WITH paid AS (
    SELECT creator_id, monthly_fee, primary_segment
    FROM CREATORS
    WHERE contract_type IN ('Paid','Affiliate')
),
matched AS (
    SELECT pr.creator_id, pr.monthly_fee, p.product_id, p.segment
    FROM paid pr
    JOIN PRODUCTS p ON p.segment = pr.primary_segment
    QUALIFY ROW_NUMBER() OVER (PARTITION BY pr.creator_id ORDER BY HASH(pr.creator_id, p.product_id)) = 1
)
SELECT
    ROW_NUMBER() OVER (ORDER BY creator_id) AS deal_id,
    creator_id, product_id, segment,
    DATEADD('day', -1*UNIFORM(40,90,RANDOM()), CURRENT_DATE()) AS start_date,
    DATEADD('day', UNIFORM(10,60,RANDOM()), CURRENT_DATE()) AS end_date,
    ROUND(monthly_fee * UNIFORM(1,3,RANDOM()), 2) AS total_fee,
    UNIFORM(2,8,RANDOM()) AS deliverables
FROM matched;

SELECT 'Fact tables loaded' AS status,
    (SELECT COUNT(*) FROM SALES_DAILY) AS sales_rows,
    (SELECT COUNT(*) FROM INVENTORY_DAILY) AS inventory_rows,
    (SELECT COUNT(*) FROM MEDIA_SPEND_DAILY) AS media_rows,
    (SELECT COUNT(*) FROM SOCIAL_BENCHMARKS) AS benchmark_rows,
    (SELECT COUNT(*) FROM CREATOR_DEALS) AS deals;
