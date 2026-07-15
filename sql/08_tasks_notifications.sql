-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 08 - Daily Task + Slack/Email Notifications
-- Target: DEMO_DB.SOCIAL_NBA
-- ============================================================
-- A daily Task generates NBAs (agent-via-REST, falling back to the
-- in-database bootstrap) and pushes Immediate items to Slack + email.
--
-- SET YOUR SLACK WEBHOOK before resuming the task:
--   1. In Slack: create an Incoming Webhook, copy the URL:
--        https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXX
--   2. Store the secret part (everything after /services/):
--        ALTER SECRET SOCIAL_NBA_SLACK_SECRET
--          SET SECRET_STRING = 'T00000000/B00000000/XXXXXXXXXXXX';
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA DEMO_DB.SOCIAL_NBA;
USE WAREHOUSE SOCIAL_NBA_WH;

-- ---- Slack webhook notification integration ----
CREATE SECRET IF NOT EXISTS SOCIAL_NBA_SLACK_SECRET
    TYPE = GENERIC_STRING
    SECRET_STRING = 'T00000000/B00000000/REPLACE_WITH_SLACK_WEBHOOK';

CREATE OR REPLACE NOTIFICATION INTEGRATION SOCIAL_NBA_SLACK_INT
    TYPE = WEBHOOK
    ENABLED = TRUE
    WEBHOOK_URL = 'https://hooks.slack.com/services/SNOWFLAKE_WEBHOOK_SECRET'
    WEBHOOK_SECRET = DEMO_DB.SOCIAL_NBA.SOCIAL_NBA_SLACK_SECRET
    WEBHOOK_BODY_TEMPLATE = '{"text": "SNOWFLAKE_WEBHOOK_MESSAGE"}'
    WEBHOOK_HEADERS = ('Content-Type' = 'application/json');

-- ---- Email notification integration ----
CREATE OR REPLACE NOTIFICATION INTEGRATION SOCIAL_NBA_EMAIL_INT
    TYPE = EMAIL
    ENABLED = TRUE
    ALLOWED_RECIPIENTS = ('evan.escobar@snowflake.com');

-- ============================================================
-- SEND_NBA_ALERTS : push today's Immediate items to Slack + email
-- ============================================================
CREATE OR REPLACE PROCEDURE SEND_NBA_ALERTS()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    msg STRING;
    n INT;
BEGIN
    SELECT COUNT(*) INTO :n FROM NBA_RECOMMENDATIONS
        WHERE URGENCY = 'Immediate' AND GENERATED_AT::DATE = CURRENT_DATE();
    IF (:n = 0) THEN
        RETURN 'No Immediate NBAs today; no alert sent.';
    END IF;

    SELECT 'Aeris & Novo Social NBA - ' || :n || ' IMMEDIATE action(s) for today:\n\n' ||
           LISTAGG('* ' || HEADLINE || '\n   -> ' || ACTION_1 ||
                   '  (' || COALESCE(PROJECTED_ROI_UPLIFT,'') || ', ' || COALESCE(CONFIDENCE,'') || ')', '\n')
           WITHIN GROUP (ORDER BY TRIGGER_TYPE)
      INTO :msg
    FROM NBA_RECOMMENDATIONS
    WHERE URGENCY = 'Immediate' AND GENERATED_AT::DATE = CURRENT_DATE();

    -- Email (reliable once recipient verified)
    BEGIN
        CALL SYSTEM$SEND_EMAIL('SOCIAL_NBA_EMAIL_INT', 'evan.escobar@snowflake.com',
            'Aeris & Novo Social NBA - ' || :n || ' immediate actions', :msg);
    EXCEPTION WHEN OTHER THEN NULL;
    END;

    -- Slack (no-op until webhook secret is set)
    BEGIN
        CALL SYSTEM$SEND_SNOWFLAKE_NOTIFICATION(
            SNOWFLAKE.NOTIFICATION.TEXT_PLAIN(
                SNOWFLAKE.NOTIFICATION.SANITIZE_WEBHOOK_CONTENT(:msg)),
            SNOWFLAKE.NOTIFICATION.INTEGRATION('SOCIAL_NBA_SLACK_INT'));
    EXCEPTION WHEN OTHER THEN NULL;
    END;

    RETURN 'Alerts sent for ' || :n || ' immediate NBAs.';
END;
$$;

-- ============================================================
-- RUN_DAILY_NBA : orchestration wrapper (agent REST, fallback bootstrap, then alert)
-- ============================================================
CREATE OR REPLACE PROCEDURE RUN_DAILY_NBA()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    res STRING;
BEGIN
    BEGIN
        CALL GENERATE_DAILY_NBA() INTO :res;
    EXCEPTION WHEN OTHER THEN
        res := 'agent path failed';
    END;
    -- Fall back to in-database generation if the agent path did not insert rows
    IF (:res NOT LIKE 'Agent NBA complete%') THEN
        CALL GENERATE_NBA_BOOTSTRAP() INTO :res;
        res := 'Fallback bootstrap used. ' || :res;
    END IF;
    CALL SEND_NBA_ALERTS();
    RETURN :res;
END;
$$;

-- ============================================================
-- Daily Task (created SUSPENDED; resume after secrets are set)
-- ============================================================
CREATE OR REPLACE TASK SOCIAL_NBA_DAILY_NBA
    WAREHOUSE = SOCIAL_NBA_WH
    SCHEDULE = 'USING CRON 0 7 * * * America/New_York'
    COMMENT = 'Daily 7am ET: generate Next Best Actions and alert the social team'
AS
    CALL RUN_DAILY_NBA();

SELECT 'Task + notifications created. Set secrets, then: ALTER TASK SOCIAL_NBA_DAILY_NBA RESUME;' AS status;
