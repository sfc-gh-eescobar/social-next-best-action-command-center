import express from 'express';
import cors from 'cors';
import * as fs from 'fs';
import * as path from 'path';

function loadEnv() {
  try {
    const envPath = path.resolve(process.cwd(), '.env');
    const content = fs.readFileSync(envPath, 'utf-8');
    for (const line of content.split('\n')) {
      const t = line.trim();
      if (!t || t.startsWith('#')) continue;
      const i = t.indexOf('=');
      if (i === -1) continue;
      const k = t.slice(0, i).trim();
      let v = t.slice(i + 1).trim();
      if ((v.startsWith('"') && v.endsWith('"')) || (v.startsWith("'") && v.endsWith("'"))) v = v.slice(1, -1);
      if (!process.env[k]) process.env[k] = v;
    }
  } catch {}
}
loadEnv();

const app = express();
app.use(cors());
app.use(express.json());

const SF_ACCOUNT = process.env.SNOWFLAKE_ACCOUNT || '';
const SF_PAT = process.env.SNOWFLAKE_PAT || '';
const SF_WAREHOUSE = process.env.SNOWFLAKE_WAREHOUSE || 'SOCIAL_NBA_WH';
const SF_DATABASE = process.env.SNOWFLAKE_DATABASE || 'DEMO_DB';
const SF_SCHEMA = process.env.SNOWFLAKE_SCHEMA || 'SOCIAL_NBA';
const SF_ROLE = process.env.SNOWFLAKE_ROLE || 'ACCOUNTADMIN';
const AGENT_NAME = 'SOCIAL_NBA_AGENT';

const SF_HOST = `${SF_ACCOUNT}.snowflakecomputing.com`;
const SQL_API_URL = `https://${SF_HOST}/api/v2/statements`;

if (!SF_PAT) {
  console.error('ERROR: SNOWFLAKE_PAT is required in .env');
  process.exit(1);
}

const cache = new Map<string, { data: any; ts: number }>();
const CACHE_TTL = 30_000;

async function executeSql(sql: string, timeout = 120): Promise<any> {
  const res = await fetch(SQL_API_URL, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${SF_PAT}`,
      'X-Snowflake-Authorization-Token-Type': 'PROGRAMMATIC_ACCESS_TOKEN',
      Accept: 'application/json',
    },
    body: JSON.stringify({ statement: sql, timeout, database: SF_DATABASE, schema: SF_SCHEMA, warehouse: SF_WAREHOUSE, role: SF_ROLE }),
  });
  const data: any = await res.json();
  if (!res.ok) throw new Error(data?.message || `SQL API error ${res.status}`);
  return data;
}

function parseRows(result: any): any[] {
  if (!result?.data) return [];
  const cols = (result.resultSetMetaData?.rowType || []).map((c: any) => c.name);
  return result.data.map((row: any[]) => {
    const obj: Record<string, any> = {};
    cols.forEach((col: string, i: number) => {
      let val: any = row[i];
      const type = result.resultSetMetaData?.rowType?.[i]?.type;
      if (val !== null && val !== undefined) {
        if (type === 'fixed' || type === 'real') val = Number(val);
        else if (type === 'boolean') val = val === true || val === 'true';
        else if (type?.startsWith('timestamp')) {
          const epoch = parseFloat(val);
          if (!isNaN(epoch) && epoch > 1e8) val = new Date(epoch * 1000).toISOString();
        }
      }
      obj[col] = val;
    });
    return obj;
  });
}

async function cachedQuery(key: string, sql: string): Promise<any[]> {
  const c = cache.get(key);
  if (c && Date.now() - c.ts < CACHE_TTL) return c.data;
  const rows = parseRows(await executeSql(sql));
  cache.set(key, { data: rows, ts: Date.now() });
  return rows;
}

// ---------- KPIs ----------
app.get('/api/kpis', async (_req, res) => {
  try {
    const sql = `
      SELECT
        (SELECT ROUND(SUM(GMV)) FROM SALES_DAILY WHERE CHANNEL='TikTok Shop' AND SALE_DATE >= DATEADD('day',-30,CURRENT_DATE())) AS tiktok_gmv_30d,
        (SELECT ROUND(SUM(ATTRIBUTED_REVENUE)/NULLIF(SUM(SPEND),0),2) FROM MEDIA_SPEND_DAILY WHERE SPEND_DATE >= DATEADD('day',-30,CURRENT_DATE())) AS blended_roas,
        (SELECT ROUND(SUM(SPEND)) FROM MEDIA_SPEND_DAILY WHERE MEDIA_CHANNEL='Influencer' AND SPEND_DATE >= DATEADD('day',-30,CURRENT_DATE())) AS influencer_spend_30d,
        (SELECT COUNT(*) FROM VIRALITY_CURRENT WHERE IS_TRENDING) AS trending_count,
        (SELECT COUNT(*) FROM VIRALITY_CURRENT WHERE STOCKOUT_RISK) AS stockout_count,
        (SELECT COUNT(*) FROM VIRALITY_CURRENT WHERE IS_SPILLING) AS spilling_count,
        (SELECT COUNT(*) FROM NBA_RECOMMENDATIONS WHERE URGENCY='Immediate' AND GENERATED_AT::DATE=(SELECT MAX(GENERATED_AT::DATE) FROM NBA_RECOMMENDATIONS)) AS immediate_nba
    `;
    const rows = await cachedQuery('kpis', sql);
    res.json({ data: rows[0] || {} });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

// ---------- NBA feed (latest generation) ----------
app.get('/api/nba', async (_req, res) => {
  try {
    const sql = `
      SELECT REC_ID, URGENCY, TRIGGER_TYPE, PRODUCT_NAME, MARKET_NAME, CREATOR_NAME,
        HEADLINE, ACTION_1, ACTION_2, ACTION_3, PROJECTED_ROI_UPLIFT, CONFIDENCE, RISK_NOTE,
        EVIDENCE_POST_KEY, SUPPORTING_METRICS, SOURCE
      FROM NBA_RECOMMENDATIONS
      WHERE GENERATED_AT::DATE = (SELECT MAX(GENERATED_AT::DATE) FROM NBA_RECOMMENDATIONS)
      ORDER BY CASE URGENCY WHEN 'Immediate' THEN 1 WHEN 'This Week' THEN 2 ELSE 3 END, TRIGGER_TYPE
    `;
    res.json({ data: await cachedQuery('nba', sql) });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

// ---------- Demo: simulate / reset a live trend detection ----------
app.post('/api/simulate', async (_req, res) => {
  try {
    const rows = parseRows(await executeSql(`CALL DEMO_DB.SOCIAL_NBA.SIMULATE_LIVE_SIGNAL()`));
    cache.delete('nba');
    cache.delete('kpis');
    const msg = rows[0]?.SIMULATE_LIVE_SIGNAL || '';
    const m = /REC_ID\s+(\d+)/.exec(String(msg));
    res.json({ data: { recId: m ? Number(m[1]) : null, message: msg } });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

app.post('/api/simulate/reset', async (_req, res) => {
  try {
    await executeSql(`CALL DEMO_DB.SOCIAL_NBA.RESET_LIVE_SIGNAL()`);
    cache.delete('nba');
    cache.delete('kpis');
    res.json({ data: { ok: true } });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

// ---------- NBA drill-down detail ----------
app.get('/api/nba-detail', async (req, res) => {
  try {
    const recId = parseInt(String(req.query.recId || ''), 10);
    if (!recId) return res.status(400).json({ error: 'recId required' });
    const recRows = parseRows(await executeSql(`
      SELECT REC_ID, TRIGGER_TYPE, URGENCY, PRODUCT_ID, PRODUCT_NAME, MARKET_ID, MARKET_NAME,
        CREATOR_ID, CREATOR_NAME, HEADLINE, ACTION_1, ACTION_2, ACTION_3, PROJECTED_ROI_UPLIFT,
        CONFIDENCE, RISK_NOTE, TO_JSON(SUPPORTING_METRICS) AS SUPPORTING_METRICS, EVIDENCE_POST_KEY
      FROM DEMO_DB.SOCIAL_NBA.NBA_RECOMMENDATIONS WHERE REC_ID = ${recId}`));
    const rec = recRows[0];
    if (!rec) return res.status(404).json({ error: 'not found' });

    const trig = rec.TRIGGER_TYPE;
    const pid = rec.PRODUCT_ID, mid = rec.MARKET_ID, cid = rec.CREATOR_ID;
    const sections: { title: string; columns: string[]; rows: any[][] }[] = [];
    const pushRows = (title: string, rows: any[]) => {
      if (rows.length) sections.push({ title, columns: Object.keys(rows[0]), rows: rows.map((r) => Object.values(r)) });
    };

    if (['STOCKOUT', 'ASCENDING_TREND', 'TAPERING_TREND'].includes(trig) && pid && mid) {
      pushRows('Signal snapshot', parseRows(await executeSql(`
        SELECT VIRALITY_SCORE, VELOCITY_RATIO, TREND_DIRECTION, IMPRESSIONS_7D,
          DAYS_OF_SUPPLY, UNITS_ON_HAND, UNITS_IN_TRANSIT, ROUND(AVG_SPILLOVER_PCT,2) AS AVG_SPILLOVER_PCT, FULFILLMENT_CENTER
        FROM DEMO_DB.SOCIAL_NBA.VIRALITY_CURRENT WHERE PRODUCT_ID=${pid} AND MARKET_ID=${mid}`)));
      pushRows('Top posts driving the trend', parseRows(await executeSql(`
        SELECT USERNAME, PLATFORM, TOTAL_IMPRESSIONS, ROUND(EMV) AS EMV, CAMPAIGN_PRODUCT, TO_VARCHAR(UPLOADED_AT,'MM/DD') AS POSTED
        FROM DEMO_DB.SOCIAL_NBA.SIGNALIQ_POSTS_DEDUP WHERE PRODUCT_ID=${pid} AND MARKET_ID=${mid}
        ORDER BY TOTAL_IMPRESSIONS DESC LIMIT 6`)));
    } else if (trig === 'AUDIENCE_SPILLOVER' && pid) {
      pushRows('Audience spilling abroad', parseRows(await executeSql(`
        SELECT HOME_REGION, SPILLOVER_REGION, POSTS_14D, ROUND(AVG_REGION_SHARE,3) AS AVG_REGION_SHARE, EST_SPILLOVER_IMPRESSIONS
        FROM DEMO_DB.SOCIAL_NBA.AUDIENCE_SPILLOVER WHERE PRODUCT_ID=${pid}
        ORDER BY EST_SPILLOVER_IMPRESSIONS DESC LIMIT 8`)));
    } else if (trig === 'CREATOR_DROP' && cid) {
      pushRows('Creator ROI', parseRows(await executeSql(`
        SELECT DISPLAY_NAME, CREATOR_TIER, POSTS_30D, IMPRESSIONS_30D, EMV_30D, COST_30D, ROI_RATIO, VERDICT
        FROM DEMO_DB.SOCIAL_NBA.CREATOR_ROI WHERE CREATOR_ID=${cid}`)));
      pushRows('Recent posts', parseRows(await executeSql(`
        SELECT PLATFORM, CAMPAIGN_PRODUCT, TOTAL_IMPRESSIONS, ROUND(EMV) AS EMV, ROUND(FEE) AS FEE, TO_VARCHAR(UPLOADED_AT,'MM/DD') AS POSTED
        FROM DEMO_DB.SOCIAL_NBA.SIGNALIQ_POSTS_DEDUP WHERE CREATOR_ID=${cid} ORDER BY UPLOADED_AT DESC LIMIT 6`)));
    } else if (trig === 'MARKET_UNDERPERFORMANCE' && mid) {
      pushRows('Market ROI', parseRows(await executeSql(`
        SELECT MARKET_NAME, SPEND_30D, ATTRIBUTED_REVENUE_30D, ROAS, GLOBAL_ROAS, ROAS_VARIANCE_VS_GLOBAL, DAILY_REVENUE_AT_RISK
        FROM DEMO_DB.SOCIAL_NBA.MARKET_ROI WHERE MARKET_ID=${mid}`)));
      pushRows('Spend by channel (30d)', parseRows(await executeSql(`
        SELECT MEDIA_CHANNEL, ROUND(SUM(SPEND)) AS SPEND, ROUND(SUM(ATTRIBUTED_REVENUE)) AS REVENUE,
          ROUND(SUM(ATTRIBUTED_REVENUE)/NULLIFZERO(SUM(SPEND)),2) AS ROAS
        FROM DEMO_DB.SOCIAL_NBA.MEDIA_SPEND_DAILY WHERE MARKET_ID=${mid} AND SPEND_DATE>=DATEADD('day',-30,CURRENT_DATE())
        GROUP BY MEDIA_CHANNEL ORDER BY SPEND DESC`)));
    }

    let evidence: any = null;
    if (rec.EVIDENCE_POST_KEY) {
      const ev = parseRows(await executeSql(`
        SELECT POST_KEY, USERNAME, PLATFORM, CAMPAIGN_PRODUCT, PRODUCTS_DENORMALIZED AS DETECTED_PRODUCT,
          PRODUCT_CONFIDENCE, ROUND(TOTAL_IMPRESSIONS) AS TOTAL_IMPRESSIONS, AI_DESCRIPTION
        FROM DEMO_DB.SOCIAL_NBA.SIGNALIQ_POSTS_DEDUP WHERE POST_KEY='${String(rec.EVIDENCE_POST_KEY).replace(/'/g, "")}' LIMIT 1`));
      evidence = ev[0] || null;
    }

    let metrics: any = {};
    try { metrics = JSON.parse(rec.SUPPORTING_METRICS || '{}'); } catch {}
    res.json({ data: { rec, metrics, sections, evidence } });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

// ---------- Virality radar ----------
app.get('/api/virality', async (_req, res) => {
  try {
    const sql = `
      SELECT PRODUCT_NAME, BRAND, SEGMENT, MARKET_NAME, COUNTRY_CODE, VIRALITY_SCORE, VELOCITY_RATIO,
        TREND_DIRECTION, IMPRESSIONS_7D, DAYS_OF_SUPPLY, AVG_SPILLOVER_PCT,
        IS_TRENDING, IS_SPILLING, STOCKOUT_RISK, FULFILLMENT_CENTER
      FROM VIRALITY_CURRENT
      WHERE VIRALITY_SCORE > 0
      ORDER BY VIRALITY_SCORE DESC, IMPRESSIONS_7D DESC
      LIMIT 60
    `;
    res.json({ data: await cachedQuery('virality', sql) });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

// ---------- Audience spillover (geographic demand routing) ----------
app.get('/api/spillover', async (_req, res) => {
  try {
    const sql = `
      SELECT PRODUCT_NAME, BRAND, SEGMENT, HOME_REGION, SPILLOVER_REGION,
        POSTS_14D, AVG_REGION_SHARE, EST_SPILLOVER_IMPRESSIONS
      FROM AUDIENCE_SPILLOVER
      ORDER BY EST_SPILLOVER_IMPRESSIONS DESC
      LIMIT 40
    `;
    res.json({ data: await cachedQuery('spillover', sql) });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

// ---------- Creator ROI (EMV vs fee) ----------
app.get('/api/creators', async (_req, res) => {
  try {
    const sql = `
      SELECT DISPLAY_NAME, USERNAME, CREATOR_TIER, IS_NAMED_TALENT, CONTRACT_TYPE, FOLLOWER_COUNT,
        CREATOR_REGION, POSTS_30D, IMPRESSIONS_30D, EMV_30D, COST_30D, ROI_RATIO, COST_PER_1K_IMPRESSIONS, VERDICT
      FROM CREATOR_ROI
      WHERE POSTS_30D > 0
      ORDER BY EMV_30D DESC
      LIMIT 40
    `;
    res.json({ data: await cachedQuery('creators', sql) });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

// ---------- Content verification gallery (Path A: SignalIQ CV vs claimed) ----------
app.get('/api/content', async (req, res) => {
  try {
    const verified = req.query.verified;
    const filter = verified === 'false' ? 'AND IS_VERIFIED = FALSE' : verified === 'true' ? 'AND IS_VERIFIED = TRUE' : '';
    const sql = `
      SELECT POST_KEY, CAMPAIGN_PRODUCT, PRODUCTS_DENORMALIZED AS DETECTED_PRODUCT, USERNAME,
        MARKET_NAME, COUNTRY_CODE, PLATFORM, TOTAL_IMPRESSIONS, EMV, PRODUCT_CONFIDENCE,
        ROUND(PRODUCT_SCREEN_TIME_PCT,2) AS PRODUCT_SCREEN_TIME_PCT, IS_VERIFIED, MISMATCH_REASON,
        AI_DESCRIPTION, CAPTION, HOOK_TEXT
      FROM CONTENT_VERIFICATION
      WHERE 1=1 ${filter}
      ORDER BY TOTAL_IMPRESSIONS DESC
      LIMIT 36
    `;
    res.json({ data: await cachedQuery('content:' + (verified || 'all'), sql) });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

// ---------- Semantic content search (Cortex Search service) ----------
app.get('/api/content-search', async (req, res) => {
  try {
    const q = String(req.query.q || '').replace(/["'\\]/g, ' ').slice(0, 200);
    if (!q.trim()) return res.json({ data: [] });
    const sql = `
      SELECT
        r.value:POST_KEY::string AS POST_KEY,
        r.value:USERNAME::string AS USERNAME,
        r.value:PLATFORM::string AS PLATFORM,
        r.value:CAMPAIGN_PRODUCT::string AS CAMPAIGN_PRODUCT,
        r.value:DETECTED_PRODUCT::string AS DETECTED_PRODUCT,
        r.value:PRODUCT_CONFIDENCE::string AS PRODUCT_CONFIDENCE,
        r.value:HOME_REGION::string AS HOME_REGION,
        r.value:IS_VERIFIED::boolean AS IS_VERIFIED
      FROM TABLE(FLATTEN(input => PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
        'DEMO_DB.SOCIAL_NBA.SOCIAL_CONTENT_SEARCH',
        '{"query": "${q}", "columns": ["POST_KEY","USERNAME","PLATFORM","CAMPAIGN_PRODUCT","DETECTED_PRODUCT","PRODUCT_CONFIDENCE","HOME_REGION","IS_VERIFIED"], "limit": 8}'
      )):results)) r
    `;
    res.json({ data: parseRows(await executeSql(sql)) });
  } catch (e) { res.status(500).json({ error: String(e) }); }
});

// ---------- Agent chat (SSE proxy) ----------
app.post('/api/chat', async (req, res) => {
  const { message, history } = req.body;
  res.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache', Connection: 'keep-alive', 'X-Accel-Buffering': 'no' });
  try {
    const agentUrl = `https://${SF_HOST}/api/v2/databases/${SF_DATABASE}/schemas/${SF_SCHEMA}/agents/${AGENT_NAME}:run`;
    const msgs = (history || []).slice(-6).map((m: any) => ({ role: m.role, content: [{ type: 'text', text: m.content }] }));
    msgs.push({ role: 'user', content: [{ type: 'text', text: message }] });
    const response = await fetch(agentUrl, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${SF_PAT}`,
        'X-Snowflake-Authorization-Token-Type': 'PROGRAMMATIC_ACCESS_TOKEN',
        Accept: 'text/event-stream',
      },
      body: JSON.stringify({ messages: msgs, stream: true }),
    });
    if (!response.ok || !response.body) {
      res.write(`data: ${JSON.stringify({ type: 'error', text: `Agent error: ${response.status}` })}\n\n`);
      res.write(`data: ${JSON.stringify({ type: 'done' })}\n\n`); res.end(); return;
    }
    const send = (obj: any) => res.write(`data: ${JSON.stringify(obj)}\n\n`);
    // Convert a Cortex/SQL-API ResultSet into a simple {columns, rows} table.
    const resultSetToTable = (rs: any, title?: string) => {
      const meta = rs?.resultSetMetaData;
      const cols = (meta?.rowType || []).map((c: any) => c.name);
      const rows = rs?.data || [];
      if (!cols.length || !rows.length) return null;
      return { type: 'table', title: title || 'Result', columns: cols, rows };
    };
    const seenTables = new Set<string>();
    const emitTable = (rs: any, title?: string) => {
      const t = resultSetToTable(rs, title);
      if (!t) return;
      const sig = JSON.stringify([t.columns, t.rows.length, t.rows[0]]);
      if (seenTables.has(sig)) return;
      seenTables.add(sig);
      send(t);
    };

    // The agent intermittently inlines reference tags like
    // <table>{"tool_use_id":"…","title":"…"}</table> inside its prose stream.
    // The real data arrives separately via response.table, so strip these tags.
    const TAG_RE = /<(table|chart)\b[^>]*>[\s\S]*?<\/\1>/gi;
    let textHold = '';
    const flushText = (final = false) => {
      textHold = textHold.replace(TAG_RE, '');
      if (final) {
        textHold = textHold.replace(/<(table|chart)\b[\s\S]*$/i, '');
        if (textHold) send({ type: 'text', text: textHold });
        textHold = '';
        return;
      }
      const open = /<(table|chart)\b/i.exec(textHold);
      if (open) {
        const emit = textHold.slice(0, open.index);
        if (emit) send({ type: 'text', text: emit });
        textHold = textHold.slice(open.index);
        return;
      }
      // hold a trailing partial '<…' that might be the start of a tag
      const lt = textHold.lastIndexOf('<');
      if (lt !== -1 && /^<\/?[a-z]{0,5}$/i.test(textHold.slice(lt))) {
        const emit = textHold.slice(0, lt);
        if (emit) send({ type: 'text', text: emit });
        textHold = textHold.slice(lt);
        return;
      }
      if (textHold) { send({ type: 'text', text: textHold }); textHold = ''; }
    };

    let buffer = '';
    const decoder = new TextDecoder();
    for await (const chunk of response.body as any) {
      buffer += decoder.decode(chunk as Buffer, { stream: true });
      const lines = buffer.split('\n');
      buffer = lines.pop() || '';
      let evt = '';
      for (const line of lines) {
        const t = line.trim();
        if (!t) { evt = ''; continue; }
        if (t.startsWith('event:')) { evt = t.slice(6).trim(); continue; }
        if (!t.startsWith('data:')) continue;
        const payload = t.slice(5).trim();
        if (payload === '[DONE]') { flushText(true); send({ type: 'done' }); continue; }
        let d: any;
        try { d = JSON.parse(payload); } catch { evt = ''; continue; }
        try {
          switch (evt) {
            case 'response.thinking.delta':
              if (d.text) send({ type: 'thinking', text: d.text });
              break;
            case 'response.text.delta':
              if (d.text) { textHold += d.text; flushText(false); }
              break;
            case 'response.status':
              if (d.message || d.status) send({ type: 'status', text: d.message || d.status });
              break;
            case 'response.tool_use':
              send({ type: 'tool', name: d.name || d.type || 'tool' });
              break;
            case 'response.tool_result.status':
              if (d.message) send({ type: 'status', text: d.message });
              break;
            case 'response.tool_result.analyst.delta': {
              const delta = d.delta || d;
              if (delta?.result_set) emitTable(delta.result_set);
              break;
            }
            case 'response.table':
              emitTable(d.result_set, d.title);
              break;
            case 'response.warning':
              if (d.message) send({ type: 'warning', text: d.message });
              break;
            case 'error':
              send({ type: 'error', text: `${d.message || 'Agent error'}${d.code ? ` (code ${d.code})` : ''}` });
              break;
            // response.thinking / response.text (aggregates) and unknown events: ignore gracefully
            default:
              break;
          }
        } catch { /* ignore malformed event */ }
        evt = '';
      }
    }
    flushText(true);
    if (!res.writableEnded) { send({ type: 'done' }); res.end(); }
  } catch (e: any) {
    res.write(`data: ${JSON.stringify({ type: 'error', text: e?.message || 'error' })}\n\n`);
    res.write(`data: ${JSON.stringify({ type: 'done' })}\n\n`); res.end();
  }
});

const PORT = 3001;
app.listen(PORT, () => {
  console.log(`Social NBA Command Center API on http://localhost:${PORT}`);
  console.log(`Account ${SF_ACCOUNT} | ${SF_DATABASE}.${SF_SCHEMA} | agent ${AGENT_NAME}`);
});
