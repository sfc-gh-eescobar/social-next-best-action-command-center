-- ============================================================
-- SOCIAL NBA "NEXT BEST ACTION" DEMO
-- 07b - Agent-via-REST NBA generation (PRODUCTION PATH)
-- Target: DEMO_DB.SOCIAL_NBA
-- ============================================================
-- Calls the SAME agent the analyst chats with, via its REST :run
-- endpoint, on a daily schedule. Requires a PAT stored as a secret.
--
-- SET YOUR PAT:  (mint at Snowsight > profile > Programmatic access tokens,
--                 for a role that can use the agent + SOCIAL_NBA_WH)
--   ALTER SECRET SOCIAL_NBA_PAT SET SECRET_STRING = '<your-PAT>';
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA DEMO_DB.SOCIAL_NBA;
USE WAREHOUSE SOCIAL_NBA_WH;

-- Egress only to this account's own host (Cortex Agent REST endpoint)
CREATE OR REPLACE NETWORK RULE SOCIAL_NBA_AGENT_NETRULE
    MODE = EGRESS
    TYPE = HOST_PORT
    VALUE_LIST = ('YOUR_ACCOUNT.snowflakecomputing.com');  -- e.g. abc12345.us-east-1.snowflakecomputing.com

-- PAT secret (placeholder until you set it)
CREATE SECRET IF NOT EXISTS SOCIAL_NBA_PAT
    TYPE = GENERIC_STRING
    SECRET_STRING = 'REPLACE_WITH_PAT';

CREATE OR REPLACE EXTERNAL ACCESS INTEGRATION SOCIAL_NBA_AGENT_EAI
    ALLOWED_NETWORK_RULES = (SOCIAL_NBA_AGENT_NETRULE)
    ALLOWED_AUTHENTICATION_SECRETS = (SOCIAL_NBA_PAT)
    ENABLED = TRUE;

-- ============================================================
-- GENERATE_DAILY_NBA : invoke the agent via REST, parse, persist
-- ============================================================
CREATE OR REPLACE PROCEDURE GENERATE_DAILY_NBA()
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
HANDLER = 'run'
EXTERNAL_ACCESS_INTEGRATIONS = (SOCIAL_NBA_AGENT_EAI)
PACKAGES = ('snowflake-snowpark-python', 'requests')
SECRETS = ('pat' = SOCIAL_NBA_PAT)
AS
$$
import _snowflake, requests, json, re
from snowflake.snowpark.functions import lit, current_timestamp

HOST = 'YOUR_ACCOUNT.snowflakecomputing.com'  # set to your account host, e.g. abc12345.us-east-1.snowflakecomputing.com
AGENT_URL = f'https://{HOST}/api/v2/databases/DEMO_DB/schemas/SOCIAL_NBA/agents/SOCIAL_NBA_AGENT:run'

PROMPT = (
    "Generate today's Next Best Action briefing for the Aeris & Novo social team. "
    "Use your tools to find and rank the most important moves across: "
    "(1) products at STOCKOUT risk (demand surge AND low days of supply), "
    "(2) ascending viral trends to feed with paid, "
    "(3) products whose AUDIENCE is spilling into other countries (pre-position inventory + localize creators), "
    "(4) tapering/peak trends to sustain or divest, "
    "(5) creators to drop and reallocate (EMV/fee ROI below 3x), "
    "(6) underperforming markets to rebalance. "
    "Return ONLY a JSON array (no prose, no markdown) of 8 to 12 objects, each with keys: "
    "urgency (one of Immediate, This Week, This Month), trigger_type, product_name, market_name, "
    "creator_name, headline, action_1, action_2, action_3, projected_roi_uplift, confidence, risk_note. "
    "Use null for fields that do not apply."
)

def run(session):
    pat = _snowflake.get_generic_secret_string('pat')
    headers = {
        "Content-Type": "application/json",
        "Authorization": f"Bearer {pat}",
        "X-Snowflake-Authorization-Token-Type": "PROGRAMMATIC_ACCESS_TOKEN",
        "Accept": "text/event-stream",
    }
    body = {"messages": [{"role": "user", "content": [{"type": "text", "text": PROMPT}]}], "stream": True}
    resp = requests.post(AGENT_URL, headers=headers, data=json.dumps(body), timeout=230)
    if resp.status_code != 200:
        return f"Agent error {resp.status_code}: {resp.text[:400]}"

    # Accumulate streamed text deltas
    text = ""
    for line in resp.text.splitlines():
        line = line.strip()
        if not line.startswith("data:"):
            continue
        payload = line[5:].strip()
        if payload in ("", "[DONE]"):
            continue
        try:
            d = json.loads(payload)
        except Exception:
            continue
        if isinstance(d, dict):
            if isinstance(d.get("text"), str):
                text += d["text"]
            elif isinstance(d.get("delta"), dict) and isinstance(d["delta"].get("text"), str):
                text += d["delta"]["text"]

    m = re.search(r'\[.*\]', text, re.S)
    if not m:
        return f"Agent returned no JSON array (chars={len(text)}). First 300: {text[:300]}"
    try:
        arr = json.loads(m.group(0))
    except Exception as e:
        return f"JSON parse error: {e}"

    session.sql("DELETE FROM NBA_RECOMMENDATIONS WHERE SOURCE='agent' AND GENERATED_AT::DATE = CURRENT_DATE()").collect()

    cols = ["URGENCY","TRIGGER_TYPE","PRODUCT_NAME","MARKET_NAME","CREATOR_NAME","HEADLINE",
            "ACTION_1","ACTION_2","ACTION_3","PROJECTED_ROI_UPLIFT","CONFIDENCE","RISK_NOTE"]
    rows = []
    for o in arr:
        if not isinstance(o, dict):
            continue
        rows.append(tuple(o.get(c.lower()) for c in cols))
    if not rows:
        return "Parsed array but no rows."

    df = session.create_dataframe(rows, schema=cols)
    df = df.with_column("GENERATED_AT", current_timestamp()) \
           .with_column("STATUS", lit("Open")) \
           .with_column("SOURCE", lit("agent"))
    df.write.mode("append").save_as_table("DEMO_DB.SOCIAL_NBA.NBA_RECOMMENDATIONS", column_order="name")
    return f"Agent NBA complete: inserted {len(rows)} recommendations"
$$;

-- After setting the PAT, test with:
--   CALL GENERATE_DAILY_NBA();
SELECT 'REST NBA objects created (set PAT, then CALL GENERATE_DAILY_NBA())' AS status;
