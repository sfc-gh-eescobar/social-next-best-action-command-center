-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 01 - Infrastructure Setup
-- Target: DEMO_DB.SOCIAL_NBA
-- ============================================================
-- Grounded in:
--   * Aeris & Novo "Social" use case (virality, spillover/inventory,
--     contextual benchmarking, spend levers, influencer ROI)
--   * Smart Investments (Media + SOA) slide (budget reallocation ROI,
--     ROAS cost-of-inaction, market ROI variance)
-- ============================================================

USE ROLE ACCOUNTADMIN;

CREATE DATABASE IF NOT EXISTS DEMO_DB;
CREATE SCHEMA IF NOT EXISTS DEMO_DB.SOCIAL_NBA;
USE SCHEMA DEMO_DB.SOCIAL_NBA;

CREATE WAREHOUSE IF NOT EXISTS SOCIAL_NBA_WH
    WITH WAREHOUSE_SIZE = 'MEDIUM'
    AUTO_SUSPEND = 120
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = TRUE;

USE WAREHOUSE SOCIAL_NBA_WH;

-- Internal stage for video thumbnails (multimodal AI verification + embeddings)
CREATE STAGE IF NOT EXISTS VIDEO_STAGE
    DIRECTORY = (ENABLE = TRUE)
    ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT = 'Holds TikTok/social video thumbnail images for AI_COMPLETE product verification and AI_EMBED similarity search';

-- Stage for strategy/playbook documents used by Cortex Search
CREATE STAGE IF NOT EXISTS PLAYBOOK_STAGE
    DIRECTORY = (ENABLE = TRUE)
    ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT = 'Holds social/media strategy playbook documents';

SELECT 'Setup complete: DEMO_DB.SOCIAL_NBA on SOCIAL_NBA_WH' AS status;
