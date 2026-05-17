# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 4)
## Unique content from: Foundation Part 07A (Analysis Engine), ExitEngine.mqh, Telegram.mqh, Command.txt

---

# SECTION A — COMMAND.TXT: THE MASTER EXECUTION ORDER

**This is the developer's single-line instruction that governs the entire project:**

> *"Now you have Strategy Foundation of SK STOP BOT. All related 0 to 100 strategy documents, detailed line to line strategy, cross verification reports, gap reports, gap closure, total complete strategy documents I have provided in folder. So you have to read each and every document line by line word by word, then prepare MQL5 coding framework properly, with future update engine facility by inject update or any bug fix, instead of complete full coding to overcome the bug or upgradation. Now execute it properly, emoji and formatting enhancement keep maintained and enhance everywhere, dashboard, telegram etc. all and everywhere. Now execute."*

**Key mandates extracted:**
1. Read every document line by line, word by word — no skipping
2. Build a **future update engine** — inject patches/bug-fixes without full recompile
3. Maintain and enhance emoji + formatting everywhere (dashboard, Telegram, voice, logs)
4. Execute the complete coding framework

---

# SECTION B — TEMPLATE 10.1 COMPLETE VARIABLE REFERENCE (Foundation Part 07A)

Template 10.1 is the Detailed Analysis Report (800–1,200 words). The following variables and data points are confirmed from the live worked example in Part 07A:

## B.1 Section 1.1 — Market Snapshot Variables
```
{CURRENT_PRICE}       e.g., 1.1075
{CURRENT_SPREAD}      e.g., 2.0 pips (Normal/High/Very High/Extreme)
{24H_RANGE}           e.g., 1.0942–1.1142 (200 pips)
{24H_CHANGE_PIPS}     e.g., +85 pips (+0.77%)
{SESSION_NAME}        e.g., London/New York Overlap (High Activity)
{PRICE_POSITION_PCT}  e.g., 62.5% of daily range (Upper Third)
{DIRECTION}           e.g., Upward momentum from support bounce
{VELOCITY}            e.g., +12 pips/hour (Moderate)
```

## B.2 Section 1.2 — S/R Level Variables (per level)
```
{LEVEL_LABEL}         PRIMARY SUPPORT / SECONDARY SUPPORT / PRIMARY RESISTANCE
{LEVEL_PRICE}         e.g., 1.0950
{LEVEL_DISTANCE}      e.g., 125 pips below
{LEVEL_STRENGTH}      e.g., 91/100 (Very Strong) — star rating 1–5
{TOUCH_COUNT}         e.g., 11 successful bounces
{LAST_TEST}           e.g., 3 hours ago (successful bounce)
{MTF_CONFIRMATION}    e.g., Confirmed on M15, M30, H1, H4, D1
{CONFLUENCE_LIST}     List of up to 5 confirming factors (EMA, Fib, Round#, TL, Prev level)
{HISTORICAL_SUCCESS}  e.g., 87% bounce rate (last 20 tests)
{AI_ASSESSMENT}       e.g., HIGHLY RELIABLE - Excellent for BUY entries
{WEAKNESS_NOTE}       e.g., ⚠️ Reliability declining (recent breaks) — if applicable
```

## B.3 Section 1.3 — Trendline Variables (5-level system, per trendline)
```
{TL_LABEL}            [R1] through [R5] and [S1] through [S5]
{TL_LOOKBACK}         100-Bar / 70-Bar / 50-Bar / 30-Bar / 20-Bar
{TL_TYPE}             Primary / Secondary / Tertiary / Alternative
{TL_CURRENT_PRICE}    Current price where trendline sits
{TL_DISTANCE}         Distance in pips from current price
{TL_SLOPE}            +0.00045 (Moderate uptrend) / flat / descending
{TL_TOUCH_POINTS}     Number of confirmed touches with bar references
{TL_PRIORITY_SCORE}   e.g., 315/375 (Elite) for 100-bar with 6 touches
{TL_CONFIDENCE_PCT}   e.g., 97% (Excellent)
{TL_LAST_TOUCH}       e.g., 2 bars ago (just tested)
{TL_NESTED_LEVELS}    e.g., Contains 70-bar (+1 pip), 50-bar (+3 pips)
{TL_CONFLUENCE_ZONE}  e.g., 1.0945–1.0960 (4-level cluster)
{TL_VOLUME_CONF}      ✅ all touches on high volume (>130%) or ❌
{TL_SIGNAL}           🟢 MAJOR SUPPORT - Highest confidence BUY zone (etc.)
```

**Trendline priority scoring formula (Part 07A):**
```
Base score per lookback (max potential):
  100-bar: max 375 pts  (highest weight)
  70-bar:  max 250 pts
  50-bar:  max 150 pts
  30-bar:  max 100 pts
  20-bar:  max 75 pts

Score adds: 50 pts per touch + timeframe multiplier + recency + volume confirmation
Elite threshold: >85% of max score
```

## B.4 Section 1.4 — Multi-TF Trend Variables (per timeframe)
```
Per timeframe (M15/M30/H1/H4/D1):
  {TF_TREND}           ↗️ BULLISH / ↘️ BEARISH / → NEUTRAL
  {TF_STRENGTH}        Strength percentage (0–100%)
  {TF_EMA_ALIGNMENT}   9>34>50>200 ✅ perfect / mixed ⚠️ / inverted ❌
  {TF_EMA9}            Price value
  {TF_EMA34}           Price value
  {TF_EMA50}           Price value
  {TF_EMA200}          Price value
  {TF_CROSSOVER}       Recent crossover description with bar count
  {TF_MOMENTUM}        One-line momentum description
  {TF_ASSESSMENT}      One-line trend assessment

Overall trend box (synthesized):
  {SHORT_TERM}   M15–H1 average with confidence %
  {MEDIUM_TERM}  H4 with confidence %
  {LONG_TERM}    D1 with confidence %
  {WEIGHTED_OVERALL}   Final weighted average
  {INTERPRETATION}     2-sentence narrative interpretation
```

## B.5 Section 1.5 — Volatility Variables
```
ATR(14) analysis:
  {ATR_CURRENT}        e.g., 14 pips (H1 timeframe)
  {ATR_30D_AVG}        e.g., 14 pips
  {ATR_CLASSIFICATION} NORMAL / LOW / ELEVATED / HIGH / EXTREME
  {ATR_PERCENTILE}     e.g., 50th (median)
  {ATR_7D_RANGE}       e.g., 12–18 pips
  {ATR_SPIKE_THRESHOLD} e.g., 180% of average = 25 pips
  {ATR_LAST_SPIKE}     e.g., 3 days ago (28 pips during NFP)
  {ATR_NEXT_RISK}      e.g., Today 14:30 GMT (NFP - expect spike)

Momentum oscillators confirmed in template:
  RSI(14): value / zone (Bullish 50–70 / Overbought >70 / Oversold <30) / divergence check
  MACD(12,26,9): MACD line / signal line / histogram / crossover status
  Stochastic(14,3,3): %K / %D / status / crossover
```

## B.6 Section 1.6 — Pattern Variables (per pattern)
```
{PATTERN_RANK}        [Pattern 1] [Pattern 2] [Chart Pattern 1]
{PATTERN_NAME}        e.g., BULLISH ENGULFING / DOJI / SHOOTING STAR
{PATTERN_EMOJI}       🟢 bullish / 🔴 bearish / 🟡 neutral
{PATTERN_TF}          e.g., H1
{PATTERN_BAR_AGO}     e.g., Bar -12 (12 hours ago)
{PATTERN_LOCATION}    Price level where pattern formed
{PATTERN_DETAILS}     Open/Close/High/Low/Body/Wick details
{PATTERN_ENGULFMENT}  e.g., 100% (Bar 2 body fully engulfs Bar 1) — for engulfing
{PATTERN_CONFLUENCE}  Score breakdown (+25/+20/+15 etc.)
{PATTERN_CONFIDENCE}  e.g., 84/100 (High)
{PATTERN_WIN_RATE}    e.g., 78% (Bullish Engulfing at support, historical)
{PATTERN_SIGNAL}      e.g., 🔺 STRONG BUY (already triggered, still valid)
{PATTERN_RESULT}      e.g., Price rallied +123 pips from pattern (successful)

Chart pattern (forming):
{CHART_PATTERN_TYPE}  e.g., ASCENDING TRIANGLE (H4) - FORMING
{CHART_FORMATION_PCT} e.g., 65% complete (needs confirmation)
{CHART_APEX_DAYS}     e.g., Converging (estimated 2 days away)
{CHART_HEIGHT}        e.g., 200 pips (used for breakout target calculation)
{CHART_BREAKOUT_PROB} e.g., BULLISH (70% upward probability)
{CHART_BREAKOUT_TGT}  e.g., 1.1350 (current resistance + height)
{CHART_INVALIDATION}  e.g., Break below 1.0950 support
```

## B.7 Section 1.7 — Trading Recommendation Structure
```
{OVERALL_BIAS}        🟢 BULLISH / 🔴 BEARISH / ⏸️ NEUTRAL
{BIAS_CONFIDENCE}     e.g., 72% confidence
{PRIMARY_STRATEGY}    One-sentence description

Primary setup box:
  {SETUP1_NAME}          e.g., BUY AT SUPPORT BOUNCE (1.0950 zone)
  {SETUP1_TRIGGER}       Entry conditions list (4 conditions)
  {SETUP1_ENTRY}         Specific entry price
  {SETUP1_TP}            Specific TP (default: entry + 10 pips)
  {SETUP1_GRID}          e.g., 8 levels, 15-pip spacing
  {SETUP1_LOTS}          e.g., 0.24 lots per level (1.5% risk)
  {SETUP1_RR}            e.g., 1:2.8 (conservative)
  {SETUP1_PROBABILITY}   e.g., 87% (based on historical data)
  {SETUP1_CONFIDENCE}    e.g., 91/100 (Excellent setup)
  {SETUP1_RATIONALE}     6-point bulleted rationale list
  {SETUP1_TRIGGER_WINDOW} e.g., Next 4–12 hours
  {SETUP1_MODE_NOTE}     ✅ AUTO MODE: EA will execute / ⚠️ manual review advised

"Do not trade" box:
  Current price reason / news proximity / spread condition / ATR condition

Risk management summary:
  Daily loss used today / open positions / available capital / max recommended exposure
```

## B.8 Section 1.8 — News Events Variables
```
Per event (up to 3 listed):
  {EVENT_TIME}         e.g., TODAY 14:30 GMT (in 15 minutes)
  {EVENT_PRIORITY}     🔴 CRITICAL / 🔴 HIGH / 🟡 MEDIUM / 🟢 LOW
  {EVENT_COUNTRY}      🇺🇸 / 🇪🇺 / 🇬🇧 / 🇯🇵
  {EVENT_CURRENCY}     USD / EUR / GBP / JPY
  {EVENT_NAME}         e.g., Non-Farm Payrolls (NFP)
  {EVENT_FORECAST}     e.g., 195K jobs
  {EVENT_PREVIOUS}     e.g., 187K jobs
  {EVENT_IMPACT}       e.g., EXTREME (Highest volatility event)
  {EVENT_EXPECTED_MOVE} e.g., ±50–120 pips in first 15 minutes
  {EVENT_EA_ACTION}    e.g., 🛑 TRADING PAUSED (15 min before/after)
  {EVENT_SPREAD_WARNING} e.g., Expect 8–15 pip spreads during release
  {EVENT_RECOMMENDATION} e.g., CLOSE ALL POSITIONS before 14:15 GMT
```

## B.9 Section 1.9 — Confluence Cluster Analysis Variables
```
Cluster analysis (top 3 resistance + top 3 support clusters):
  {CLUSTER_RANGE}      e.g., 1.1145–1.1155
  {CLUSTER_CENTER}     Midpoint price
  {CLUSTER_SCORE}      /100 with label
  {CLUSTER_DISTANCE}   In pips and direction
  {CLUSTER_WIDTH}      Range in pips
  {CLUSTER_SOURCES}    List of contributing S/R factors (pivot, TL, Fib, SR level)

Pivot system variables (3 types: Classical, Camarilla, Fibonacci):
  Classical: PP / R1 / R2 / R3 / S1 / S2 / S3
  Camarilla: H1 / H2 / H3 / H4 / L1 / L2 / L3 / L4
  Fibonacci: R1 (38.2%) / R2 (61.8%) / R3 (100%) / S1 (38.2%) / S2 (61.8%) / S3 (100%)

Report ID format (unique per analysis):
  ANLYS-{YYYYMMDD}-{HHMMSS}-{SYMBOL}-{TF}-{TYPE}
  Example: ANLYS-20260118-143042-EURUSD-H1-DETAILED
```

---

# SECTION C — EXIT ENGINE PRECISE MECHANICS (From ExitEngine.mqh)

## C.1 Peak Tracking Cache System (Critical — Unique to Code)

The exit engine uses a **separate in-memory cache** (`XE_PosState`) to persist peak price and breakeven state across ticks. This is necessary because `EE_SyncPositions()` completely rebuilds `g_Positions[]` from MT5 every call, zeroing all in-memory fields.

**Cache structure:**
```cpp
struct XE_PosState {
   ulong  ticket;
   double peakFavorablePrice;   // Highest Bid seen (BUY) / Lowest Bid seen (SELL)
   bool   breakevenActive;      // True = BE SL already placed
};
// Array size: SK_MAX_GRID_LEVELS * 2 + 4 = 44 entries max
```

**Cache lifecycle per tick (exact order):**
1. `XE_ApplyCacheToPositions()` — restore peakFavorable + beActive from cache into g_Positions
2. `XE_CheckAllTPs()` — scan backwards through g_Positions, close any TP-hit positions
3. `XE_ApplyCacheToPositions()` (again) — re-apply because TP close shifted the array, zeroing fields
4. `XE_CheckAllBreakevens()` — update peaks, fire BE SL if reversal threshold met
5. `XE_SaveCacheFromPositions()` — persist updated state to cache
6. `XE_PruneCache()` — remove cache entries for positions no longer open

## C.2 TP Hit Conditions (Code-Confirmed)
```
BUY TP hit:   Bid >= pos.takeProfit   (checked every tick)
SELL TP hit:  Ask <= pos.takeProfit   (checked every tick)
```

**Gap cascade behavior:** Iterates backwards through `g_Positions[]`. Multiple TPs naturally close in one tick if price gaps past several TP levels. Counter `g_XE_TPsThisTick` tracks cascade count. If > 1: logs "⚡ GAP CASCADE: N positions TP-closed in one tick" and fires T31 Telegram template.

**Close direction:**
- BUY position TP close: `ORDER_TYPE_SELL` at Bid
- SELL position TP close: `ORDER_TYPE_BUY` at Ask

## C.3 Breakeven Direction Formulas (Authoritative — Code Confirms Part 04A)

**BUY breakeven (Event E011):**
```
Track: peakFavorablePrice = max(peakFavorablePrice, currentBid) every tick
peakGain    = peakFavorablePrice − entryPrice
currentGain = currentBid − entryPrice
reversalPct = (peakGain − currentGain) / peakGain × 100

if peakGain <= 0: return (not yet in profit — nothing to protect)
if reversalPct >= BreakevenReversalPct:
    newSL = entryPrice + BreakevenBufferPips × pipSize
    ModifySL(ticket, newSL)
    breakevenActive = true
```

**SELL breakeven (Event E012):**
```
Track: peakFavorablePrice = min(peakFavorablePrice, currentBid) every tick
peakGain    = entryPrice − peakFavorablePrice
currentGain = entryPrice − currentBid
reversalPct = (peakGain − currentGain) / peakGain × 100

if peakGain <= 0: return (not yet in profit)
if reversalPct >= BreakevenReversalPct:
    newSL = entryPrice − BreakevenBufferPips × pipSize
    ModifySL(ticket, newSL)
    breakevenActive = true
```

**EA restart BE detection:** After restart, infers if BE was already set by checking SL position:
- BUY: if SL >= entryPrice → BE was active → `beGuess = true`
- SELL: if SL > 0 AND SL <= entryPrice → BE was active → `beGuess = true`

## C.4 ExitEngine External API (Used by Other Modules)

```cpp
ExitEngine_ForceCloseAll(reason)          // Used by FC_FORCE tier + Circuit Breaker
ExitEngine_CloseDirection(dir, reason)    // Used by HedgeManager mesh reset
ExitEngine_CloseWorstPosition(dir, reason)// Used by NoLoss (A3-031) + FC_DERISK (A3-032)
ExitEngine_FloatingPnL(dir)              // Used by SafetySystems, NoLoss
ExitEngine_TotalFloatingPnL()            // Used by Circuit Breaker
ExitEngine_TPsThisTick()                 // Gap cascade detection (external check)
ExitEngine_IsBreakevenActive(ticket)     // Dashboard display
ExitEngine_PeakPrice(ticket)             // Dashboard display
```

## C.5 Session Reset Logic

When all positions on one side close:
```cpp
XE_ResetSessionIfComplete(DIR_BUY)   // called when last BUY position closes
  → ZeroMemory(g_BuySession)
  → If no BUY and no SELL positions: SK_SetState(S1_IDLE)
```
This returns EA to idle state, ready for the next signal.

---

# SECTION D — TELEGRAM MODULE PRECISE MECHANICS (From Telegram.mqh)

## D.1 Technical Constants
```
TG_API_BASE       = "https://api.telegram.org/bot"
TG_TIMEOUT_MS     = 5,000ms (per HTTP request)
TG_POLL_TIMEOUT_S = 0 (instant/non-blocking getUpdates)
TG_MAX_MSG_LEN    = 4,096 characters (Telegram API limit)
TG_VOICE_SOUNDS_DIR = "SK_STOP_BOT\sounds\"
TG_CMD_PREFIX     = '/' (slash)
Poll interval:    every 10 seconds (g_TG_PollIntervalSec = 10)
Parse mode:       HTML (supports <b> <i> formatting tags)
```

## D.2 All 51 Template Short Formats (Code-Authoritative)

The actual template strings in the MQL5 code (compact Telegram notification format):

```
T01: "📗 BUY L1 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Conf: {CONF}%"
T02: "📗 BUY L2 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Grid+"
T03: "📕 SELL L1 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Conf: {CONF}%"
T04: "📕 SELL L2 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Grid+"
T05: "📗 BUY L3 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}"
T06: "📕 SELL L3 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}"
T07: "📗 BUY L{L} | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}"      (L4–L8)
T08: "📕 SELL L{L} | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}"     (L4–L8)
T09: "💰 BUY TP HIT | {SYM} L{L}\nEntry: {ENTRY} → TP: {TP}\nPnL: {PNL} | Lots: {LOTS}"
T10: "💰 SELL TP HIT | {SYM} L{L}\nEntry: {ENTRY} → TP: {TP}\nPnL: {PNL} | Lots: {LOTS}"
T11: "🛡️ BUY BREAKEVEN | {SYM} #L{L}\nPeak: {ENTRY} | SL moved to BE+{LOTS}"
T12: "🛡️ SELL BREAKEVEN | {SYM} #L{L}\nPeak: {ENTRY} | SL moved to BE-{LOTS}"
T13: "⚠️ HEDGE SELL | {SYM} BUY grid breakthrough\nBT: {ENTRY} | Lots: {LOTS}"
T14: "⚠️ HEDGE BUY | {SYM} SELL grid breakthrough\nBT: {ENTRY} | Lots: {LOTS}"
T15: "👻 SHADOW HEDGE | {SYM} virtual {DIR}\nAnchor: {ENTRY} | Lots: {LOTS}"
T16: "💰 NO-LOSS BOOKING | {SYM}\nClosed: {LOTS} lots | {DIR} locked BE on runners"
T17: "⚠️ FC-PREVENTION | {SYM} → {DIR}\nMargin: {ENTRY}% | Action: {TP}"
T18: "🔁 MICRO RECOVERY | {SYM} step {L}/{LOTS}\n{DIR} hedge partial close"
T19: "🔍 AUTO LEVEL | {SYM}\n{DIR} @ {ENTRY} | Score: {CONF}/100"
T20: "❌ LEVEL INVALID | {SYM}\n{DIR} @ {ENTRY} | Breaches: {L}"
T21: "🌳 BUY STOP TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | Spacing: {LOTS}p"
T22: "🌳 SELL STOP TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | Spacing: {LOTS}p"
T23: "🌳 BUY LIMIT TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | GTC"
T24: "✅ LIMIT FILLED | {SYM} BUY\nPrice: {ENTRY} | Lots: {LOTS}"
T25: "🌳 SELL LIMIT TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | GTC"
T26: "🚨 CIRCUIT BREAKER | {SYM}\nTrigger: {DIR}\nResume code: {ENTRY}\n/cb_resume {TP}"
T27: "🤖 SEMI-AUTO | {SYM}\n{DIR} @ {ENTRY} | TP: {TP} | Lots: {LOTS} | Conf: {CONF}%\n/approve /reject /skip"
T28: "📊 DAILY SUMMARY | {SYM}\n{DIR}"
T29: "🚫 DAILY LOSS LIMIT | {SYM}\nPnL: {PNL} | Limit: {ENTRY}"
T30: "⏸️ LOSS STREAK PAUSE | {SYM}\n{L} consecutive losses | 1h pause"
T31: "⚡ GAP CASCADE | {SYM}\n{L} positions TP-closed in one tick"
T32: "✅ CB RESUMED | {SYM}\nTrading restarted by operator"
T33: "✅ HEDGE UNWOUND | {SYM} {DIR}\nAll {L} micro-steps complete"
T34: "🎯 SESSION COMPLETE | {SYM} {DIR}\nAll positions TP hit"
T35: "🚨 EMERGENCY CLOSE | {SYM}\nReason: {DIR} | {L} positions closed"
T36: "✅ APPROVED | {SYM} {DIR} @ {ENTRY}"
T37: "❌ REJECTED | {SYM} {DIR} suggestion discarded"
T38: "⏰ TIMEOUT | {SYM} {DIR} suggestion expired"
T39: "🗑️ TREE CANCELLED | {SYM} {DIR}\nReason: {ENTRY}"
T40: "🟡 PARTIAL FILL | {SYM} {DIR}\n{L}/{LOTS} levels filled @ {ENTRY}"
T41: "⚠️ HIGH RISK L{L} | {SYM}\nBUY @ {ENTRY} | Margin: {CONF}%"
T42: "⚠️ HIGH RISK L{L} | {SYM}\nSELL @ {ENTRY} | Margin: {CONF}%"
T43: "🔴 EXTREME RISK L{L} | {SYM}\nReply /confirm_l{L} within 60s to allow"
T44: "📰 NEWS BLOCK | {SYM}\nEvent: {DIR} in {ENTRY}min | Impact: {LOTS}"
T45: "✅ NEWS CLEAR | {SYM}\nTrading resumed after {DIR}"
T46: "⚠️ DRAWDOWN | {SYM}\nCurrent: {CONF}% | Limit: {ENTRY}%"
T47: "🔄 ADAPTIVE CHANGE | {SYM}\n{DIR}: {ENTRY} → {TP}"
T48: "🛡️ BE ALL | {SYM}\nSL moved to entry+buffer on {L} positions"
T49: "🔊 Voice: {DIR}"
T50: "❌ ERROR | {SYM}\n{DIR}: {ENTRY}"
T51: "🚀 SK STOP BOT v{DIR} STARTED\n{SYM} | Magic: {ENTRY} | {LOTS}"
```

**Template fill function:** `TG_Fill(templateIdx, sym, dir, entry, tp, lots, conf, lvl, pnl)` replaces placeholders inline. Missing parameters leave placeholder in place (benign — developer must always pass required fields).

## D.3 HTTP Implementation Details

```
API method: POST to https://api.telegram.org/bot{TOKEN}/{endpoint}
Headers: "Content-Type: application/x-www-form-urlencoded\r\n"
Body encoding: URL encoding with %XX hex escape, space = +
Response: HTTP 200 = success
Timeout: 5,000ms per request
Parse mode: HTML (enable with &parse_mode=HTML in body)
Silent mode: &disable_notification=true (for low-priority events)
MT5 requirement: Telegram API URL must be in Tools → Options → Expert Advisors → Allow WebRequest
  URL to whitelist: https://api.telegram.org
```

## D.4 Polling Mechanism

```
Interval: 10 seconds minimum between polls
Method: getUpdates with offset = lastUpdateId + 1
JSON parsing: custom TG_JsonGetStr() / TG_JsonGetLong() (no external JSON library)
Command detection: message.text starts with '/' (TG_CMD_PREFIX)
State tracking: g_TG_LastUpdateId (persists within session)
Message limit: truncated to 4,096 chars with "..." if longer
```

## D.5 New Templates Unique to Code (Not in Specification Documents)

```
T30: Loss streak pause notification (⏸️ — 5 consecutive losses → 1h pause)
T31: Gap cascade notification (⚡ — multiple TPs closed in one tick)
T32: Circuit breaker resumed (✅ CB RESUMED)
T34: Session complete (🎯 — all positions TP hit, session closes)
T38: Semi-Auto timeout (⏰ — suggestion expired)
T40: Partial tree fill (🟡 — some but not all tree levels filled)
T41/T42: High risk L9–L12 warning (⚠️ HIGH RISK)
T43: Extreme risk L17–L20 confirmation request (🔴 — requires /confirm_l{N} reply)
T49: Voice alert confirmation (🔊 — sent when voice fires)
```

---

# SECTION E — UPDATE ENGINE ARCHITECTURE (From Command.txt Mandate)

The project explicitly requires a **future update engine facility** — the ability to inject patches, bug fixes, and parameter updates WITHOUT complete recompilation. This was confirmed as a core requirement in Command.txt.

## E.1 Update Engine Concept

```mql5
// Defined in SK_STOP_BOT_Core.mqh:
#define SK_PATCH_FOLDER "SK_STOP_BOT\\patches\\"

// Module registration system:
SK_MAX_MODULES = 32   // Track up to 32 registered modules with version
// UE_RegisterModule("ExitEngine", "1.0.0") — called by each module at init

// Patch file format: SK_STOP_BOT\patches\patch_{version}.json
// Contains: parameter overrides, feature flags, module-level toggles
// Applied at OnInit() or on-demand via /apply_patch command
```

## E.2 Parameter Cache System (g_P_* variables)

The update engine uses an **effective parameter cache** — all strategy logic reads from `g_P_*` variables, never directly from input parameters. This allows the adaptive engine and patch engine to override values at runtime without changing input parameters:

```
g_P_LotSize              = LotSize (or adaptive override)
g_P_GridSpacing          = GridSpacing (or adaptive/ATR override)
g_P_TakeProfit           = TakeProfit (or adaptive override)
g_P_MaxGridLevels        = MaxGridLevels (or patch override)
g_P_BounceDistance       = BounceDistance
g_P_MaxSpread            = MaxSpread
g_P_BreakevenReversalPct = BreakevenReversalPct (or adaptive override)
g_P_TrendBooster         = TrendBoosterMultiplier
g_RiskScale              = 1.0 (global multiplier, set by adaptive engine)
```

**Key benefit:** If a bug fix changes default GridSpacing from 10 to 12, only `g_P_GridSpacing` needs to be patched at runtime. The input parameter shown in EA settings remains 10, but trading uses 12. On next EA start, the patch applies again.

---

# SECTION F — TEMPLATE 10.2 QUICK ANALYSIS (Partial — From Part 07A)

Template 10.2 (Quick Analysis, 250–350 words) structure confirmed from Part 07A:

```
Purpose:  Rapid pre-trade validation, mobile notification, fast market check
Time:     0.5–1.0 seconds to generate
Output:   250–350 words maximum
Delivery: Telegram, Dashboard popup, Voice summary

Sections (7):
  10.2.1 Current Market Snapshot     (current price, spread, session, ATR, direction)
  10.2.2 Key S/R Levels              (nearest support + resistance, distance, strength)
  10.2.3 Trend Assessment            (H1 and H4 EMA alignment summary — 2 lines)
  10.2.4 Momentum Indicators         (RSI + MACD digest — 2 lines)
  10.2.5 Pattern Detection           (any recent patterns at nearby S/R — 1–2 lines)
  10.2.6 Trading Recommendation      (BIAS + best setup in 3 sentences)
  10.2.7 Risk Alerts & News Events   (next 1 high-impact event + any active blocks)

7 trigger conditions (auto-generation):
  1. Scheduled: every 4 hours
  2. Price within 20 pips of any S/R level
  3. Pattern detected at S/R level (confidence ≥70%)
  4. News event completed (post-event analysis)
  5. Spread normalized after block
  6. A3-032 state changes
  7. On-demand: /analyze_quick command
```

---

# SECTION G — PART 07A SECTION 1.9 INTEGRATED S/R ANALYSIS

The section 1.9 of Template 10.1 combines three pivot systems:

**Classical Pivot formula:**
```
PP = (High + Low + Close) / 3  (previous day)
R1 = 2×PP − Low
R2 = PP + (High − Low)
R3 = High + 2×(PP − Low)
S1 = 2×PP − High
S2 = PP − (High − Low)
S3 = Low − 2×(High − PP)
```

**Camarilla Pivot formula (8 levels: H1–H4, L1–L4):**
```
H4 = Close + (High − Low) × 1.1/2
H3 = Close + (High − Low) × 1.1/4
H2 = Close + (High − Low) × 1.1/6
H1 = Close + (High − Low) × 1.1/12
L1 = Close − (High − Low) × 1.1/12
L2 = Close − (High − Low) × 1.1/6
L3 = Close − (High − Low) × 1.1/4
L4 = Close − (High − Low) × 1.1/2
```

**Fibonacci Pivot formula (5 levels):**
```
R1 = PP + 0.382 × (High − Low)
R2 = PP + 0.618 × (High − Low)
R3 = PP + 1.000 × (High − Low)
S1 = PP − 0.382 × (High − Low)
S2 = PP − 0.618 × (High − Low)
S3 = PP − 1.000 × (High − Low)
```

All three pivot systems use **previous daily bar** (High, Low, Close). Updated once per day at DayResetHour.

---

*Batch 4 complete. Files read: Part 07A (Analysis Engine, Templates 10.1–10.2 worked examples, Pivot formulas), ExitEngine.mqh (full 531 lines — TP logic, BE cache, directional formulas), Telegram.mqh (first 300 lines — all 51 templates, HTTP API, polling), Command.txt (master execution mandate).*  
*Total files read: 29 of 139.*  
*Most critical unique content now extracted. Remaining key files: Part 07B (26,539 lines), AdaptiveLearning.mqh, Dashboard.mqh, AdaptiveLearning.mqh, Perplexity gap closure.*
