# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 20)
## 10 MQL5 MODULES READ 100% (7,433 total lines):
## AdaptiveLearning(860L) | AnalysisEngine(1039L) | Dashboard(561L) | ExportEngine(646L)
## ExternalAI(618L) | MLEngine(1281L) | NewsCalendar(587L) | PendingTrees(508L)
## Telegram(918L) | WebSocket(415L)

---

# ═══════════════════════════════════════════════════════════════════
# SECTION A — ADAPTIVE LEARNING (860L) — G3.04/G3.05/G3.06 FULL CODE
# ═══════════════════════════════════════════════════════════════════

## A.1 Trade History Ring Buffer
```mql5
struct AL_TradeEntry {
   ulong ticket; bool isWin; double netPnL; double pips; double lots;
   ENUM_SK_TRADE_DIR dir; double entryPrice; double exitPrice;
   datetime openTime; datetime closeTime;
};
AL_TradeEntry g_AL_TradeHist[AL_TRADE_HIST_MAX]; // AL_TRADE_HIST_MAX = 200
int g_AL_TradeHead = 0;   // Next write position (ring, wraps at 200)
int g_AL_TradeCount = 0;  // Total entries (capped at 200)
```

## A.2 Constants (Authoritative)
```mql5
#define AL_TRADE_HIST_MAX    200    // Ring buffer capacity
#define AL_OBS_DAYS          7     // Observation window = one review cycle
#define AL_MIN_TRADES_SHARPE 5     // Min trades for valid Sharpe
#define AL_SHARPE_MIN        0.80  // Sharpe gate for lot scale-up
#define AL_FBR_WINDOW_SEC    7200  // 2-hour window for false breakout
#define AL_FBR_ADV_PIPS      10    // Pips adverse in 2h = false breakout
#define AL_CONF_FLOOR        60    // MinConfidence absolute minimum
#define AL_CONF_CEIL         90    // MinConfidence absolute maximum
#define AL_MAX_LOT_DRIFT     2.0   // Lot max = baseline × 2.0
#define AL_MIN_LOT_DRIFT     0.5   // Lot min = baseline × 0.5
```

## A.3 G3.01 Lot Sizing (in RunWeeklyReview)
```mql5
// Scale UP: winRate >= 80% AND Sharpe >= 0.80
//   newLot = g_P_LotSize × (1 + AdaptiveMaxLotAdjPct/100)  [default +10%]
// Scale DOWN: winRate < 50% AND trades >= AdaptiveMinTrades
//   newLot = g_P_LotSize × (1 - AdaptiveMaxLotAdjPct/100)  [default -10%]
// Sharpe gate: if scaling up AND Sharpe < 0.80 → block scale-up
```

## A.4 G3.04 Take Profit Rules (Exact Implemented)
```mql5
// G3.04-A (TP too tight): avgWinPips > g_P_TakeProfit × 1.5
//   → TP += 2 pips, capped at TP_ADAPTIVE_MAX (30)
// G3.04-B (TP too wide): avgWinPips < g_P_TakeProfit × 0.7
//   → TP -= 1 pip, floored at TP_ADAPTIVE_MIN (8)
// Cooldown: g_AL_CooldownTP = AdaptiveReviewDays (7) after any G3.04 change
```

## A.5 G3.05 Grid Spacing Rules (Exact Implemented)
```mql5
// Weekly component (AL_G3_05_Weekly):
//   PF < 1.2  → WeeklyGridBase += 2 (wider — too many losses)
//   PF > 2.5  → WeeklyGridBase -= 1 (tighter — dominating)
//   Clamped to [GRID_ADAPTIVE_MIN, GRID_ADAPTIVE_MAX]

// ATR overlay (AL_G3_05_ATRUpdate — every new bar):
//   atrSuggested = (currentATR / g_PipSize) × ATRGridFactor_Adaptive (0.40)
//   clampedATR   = CLAMP(atrSuggested, GRID_ADAPTIVE_MIN, GRID_ADAPTIVE_MAX)
//   effectiveSpacing = MAX(weeklyBase, ROUND(clampedATR))  ← ATR widens only, never tightens
//   g_P_GridSpacing = effectiveSpacing   ← Written to effective param every bar
```

## A.6 G3.06 Confidence Threshold Rules (Exact Implemented)
```mql5
// G3.06-A: falseBreakoutRate > 20%
//   delta = MIN(5, AL_CONF_CEIL - g_P_MinConfidence)
//   g_P_MinConfidence += delta
// G3.06-B: signalCount < 5 AND g_P_MinConfidence > 60 AND lastCycleWinRate >= 65%
//   delta = MIN(2, g_P_MinConfidence - AL_CONF_FLOOR)
//   g_P_MinConfidence -= delta
// G3.06-C: FBR <= 10% AND signalCount >= 8 → no change
```

## A.7 False Breakout Rate Definition (Exact)
```mql5
// A false breakout: trade closed within 2h (7200s) AND
//   BUY: exitPrice < entryPrice - 10 pips (AL_FBR_ADV_PIPS × g_PipSize)
//   SELL: exitPrice > entryPrice + 10 pips
// FBR = count(false breakouts) / count(all trades in window) × 100%
```

## A.8 Auto-Revert Logic (Safeguard-03)
```mql5
// Triggered when observation window ends (g_AL_ObsEndTime reached):
//   Compare current metrics vs snapshot taken before last change
//   winRateWorse: postWR < snapshot.weekWinRate - RevertWinRateDropPct (8.0%)
//   pfWorse:      postPF < snapshot.weekProfitFactor × RevertPFDropRatio (0.85)
//   IF either → revert ALL 4 params + g_AdpState = ADP_RESET + 7-day cooldown
//   IF neither → accept settings + g_AdpState = ADP_LEARNING
```

## A.9 State Machine Transitions (Exact)
```
ADP_LEARNING  → RunWeeklyReview fires (nextReview time reached)
              → transitions to ADP_ADAPTING during changes
              → transitions to ADP_MONITORING after changes (obs window starts)
ADP_MONITORING→ AL_CheckAndRevertIfNeeded (when g_AL_ObsEndTime reached):
              → if deterioration: ADP_RESET + 7-day cooldown
              → if accepted:      ADP_LEARNING
ADP_RESET     → ADP_LEARNING when g_AL_ResetCooldownEnd reached
Manual:       AdaptiveLearning_ForceReset() → ADP_LEARNING immediately
              AdaptiveLearning_ForceRevert() → restore snapshot + ADP_RESET
```

## A.10 State File: adaptive_state_{SYMBOL}.json — Full Schema (Implemented)
```json
{
  "symbol": "XAUUSD",
  "stateMachineState": "MONITORING",
  "currentLotSize": 0.055,
  "currentGridSpacing": 12,
  "currentTakeProfit": 12,
  "currentConfidence": 72,
  "baselineLotSize": 0.050,
  "baselineGridSpacing": 10,
  "baselineTakeProfit": 10,
  "baselineConfidence": 70,
  "weeklyAdaptiveGridBase": 12,
  "effectiveGridSpacing": 13,
  "adaptiveCooldownDaysTP": 6,
  "lastCycleWinRate": 67.3,
  "lastReviewTime": 1745280000,
  "obsEndTime": 1745884800,
  "snapshot": {
    "snapshotTime": 1745280000,
    "preLotSize": 0.050,
    "preGrid": 10,
    "preTP": 10,
    "preConf": 70,
    "preWinRate": 63.2,
    "prePF": 1.82,
    "preTrades": 14,
    "reason": "Weekly review: WR=63.2% PF=1.82 Trades=14"
  }
}
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION B — PENDING TREES (508L) — P001/P002/P007/P008 IMPLEMENTATION
# ═══════════════════════════════════════════════════════════════════

## B.1 Tree Type Constants and Mapping
```mql5
#define PT_BUY_STOP   0  // P001: ORDER_TYPE_BUY_STOP   — above current Ask
#define PT_SELL_STOP  1  // P002: ORDER_TYPE_SELL_STOP  — below current Bid
#define PT_BUY_LIMIT  2  // P007: ORDER_TYPE_BUY_LIMIT  — below current Bid
#define PT_SELL_LIMIT 3  // P008: ORDER_TYPE_SELL_LIMIT — above current Ask
```

## B.2 Order Price Formulas (Exact Production)
```mql5
// Buy Stop:   baseLevel + (n-1) × spacingPips × g_PipSize  (ascending above)
// Sell Stop:  baseLevel - (n-1) × spacingPips × g_PipSize  (descending below)
// Buy Limit:  baseLevel - (n-1) × spacingPips × g_PipSize  (descending into support)
// Sell Limit: baseLevel + (n-1) × spacingPips × g_PipSize  (ascending into resistance)
```

## B.3 TP Direction Per Tree Type
```mql5
if(treeType == PT_BUY_STOP || treeType == PT_BUY_LIMIT)
   tp = orderPrice + tpPips × g_PipSize;  // TP above for all BUY types
else
   tp = orderPrice - tpPips × g_PipSize;  // TP below for all SELL types
```

## B.4 Comment Conventions
```
BUYSTOPL1 through BUYSTOPL20    ← Buy Stop Tree levels
SELLSTOPL1 through SELLSTOPL20  ← Sell Stop Tree levels
BUYLIMITL1 through BUYLIMITL20  ← Buy Limit Tree levels
SELLLIMITL1 through SELLLIMITL20← Sell Limit Tree levels
```

## B.5 Auto-Cancel Conditions (PendingTrees_OnTick)
```
1. Emergency mode → cancel ALL
2. Daily loss limit → cancel ALL
3. S8_EMERGENCY state → cancel ALL
4. Expiry: expiryTime > 0 AND TimeCurrent() >= expiryTime → cancel that tree
```

## B.6 Base Invalidation (PendingTrees_OnNewBar)
```mql5
// Cancel if price moved more than 4× GridSpacing from base
double dist = MathAbs(bid - tree.basePrice) / pip;
double maxDist = (double)g_P_GridSpacing × 4.0;
if(dist > maxDist) CancelTree(t, "BASE_INVALIDATED");
```

## B.7 Fill Registration (OnTradeTransaction → PendingTrees_OnFill)
```mql5
// When pending fills (DEAL_ENTRY_IN event):
// 1. Find tree+level by matching filledTicket in tickets[] array
// 2. Increment tree.filledCount
// 3. Register via EE_RegisterPosition as grid level (i+1)
// 4. TP = fillPrice ± g_P_TakeProfit × g_PipSize (per direction)
// 5. entrySource = EV_E024_LIMIT_FILL
// 6. State: PARTIAL_FILL or COMPLETE when all filled
```

## B.8 GTC vs Timed Expiry
```mql5
// All trees default to GTC: req.expiration = 0 (no expiry date set)
// expiryTime in SK_PendingTree struct: 0 = GTC (no software expiry either)
// To set timed expiry: tree.expiryTime = TimeCurrent() + N_seconds
// Stop tree from main file (SK_PlaceInitialTrees): always GTC
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION C — TELEGRAM MODULE (918L) — 70 COMMANDS + 51 TEMPLATES
# ═══════════════════════════════════════════════════════════════════

## C.1 51 Template Array (Complete — g_TG_Templates[51])

| Index | Event | Text |
|---|---|---|
| T01 | E001 BUY L1 | `📗 BUY L1 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Conf: {CONF}%` |
| T02 | E002 BUY L2 | `📗 BUY L2 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Grid+` |
| T03 | E003 SELL L1 | `📕 SELL L1 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Conf: {CONF}%` |
| T04 | E004 SELL L2 | `📕 SELL L2 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Grid+` |
| T05 | E005 BUY L3 | `📗 BUY L3 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}` |
| T06 | E006 SELL L3 | `📕 SELL L3 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}` |
| T07 | E007 BUY L4-L8 | `📗 BUY L{L} | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}` |
| T08 | E008 SELL L4-L8 | `📕 SELL L{L} | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}` |
| T09 | E009 BUY TP Hit | `💰 BUY TP HIT | {SYM} L{L}\nEntry: {ENTRY} → TP: {TP}\nPnL: {PNL} | Lots: {LOTS}` |
| T10 | E010 SELL TP Hit | `💰 SELL TP HIT | {SYM} L{L}\nEntry: {ENTRY} → TP: {TP}\nPnL: {PNL} | Lots: {LOTS}` |
| T11 | E011 BUY BE | `🛡️ BUY BREAKEVEN | {SYM} #L{L}\nPeak: {ENTRY} | SL moved to BE+{LOTS}` |
| T12 | E012 SELL BE | `🛡️ SELL BREAKEVEN | {SYM} #L{L}\nPeak: {ENTRY} | SL moved to BE-{LOTS}` |
| T13 | E013 Hedge SELL | `⚠️ HEDGE SELL | {SYM} BUY grid breakthrough\nBT: {ENTRY} | Lots: {LOTS}` |
| T14 | E014 Hedge BUY | `⚠️ HEDGE BUY | {SYM} SELL grid breakthrough\nBT: {ENTRY} | Lots: {LOTS}` |
| T15 | E015 Shadow | `👻 SHADOW HEDGE | {SYM} virtual {DIR}\nAnchor: {ENTRY} | Lots: {LOTS}` |
| T16 | E016 No-Loss | `💰 NO-LOSS BOOKING | {SYM}\nClosed: {LOTS} lots | {DIR} locked BE on runners` |
| T17 | E017 FC-Prev | `⚠️ FC-PREVENTION | {SYM} → {DIR}\nMargin: {ENTRY}% | Action: {TP}` |
| T18 | E018 Micro | `🔁 MICRO RECOVERY | {SYM} step {L}/{LOTS}\n{DIR} hedge partial close` |
| T19 | E019 Auto Level | `🔍 AUTO LEVEL | {SYM}\n{DIR} @ {ENTRY} | Score: {CONF}/100` |
| T20 | E020 Invalid | `❌ LEVEL INVALID | {SYM}\n{DIR} @ {ENTRY} | Breaches: {L}` |
| T21 | E021 BuyStop | `🌳 BUY STOP TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | Spacing: {LOTS}p` |
| T22 | E022 SellStop | `🌳 SELL STOP TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | Spacing: {LOTS}p` |
| T23 | E023 BuyLimit | `🌳 BUY LIMIT TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | GTC` |
| T24 | E024 LimitFill | `✅ LIMIT FILLED | {SYM} BUY\nPrice: {ENTRY} | Lots: {LOTS}` |
| T25 | E025 SellLimit | `🌳 SELL LIMIT TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | GTC` |
| T26 | E026 CB | `🚨 CIRCUIT BREAKER | {SYM}\nTrigger: {DIR}\nResume code: {ENTRY}\n/cb_resume {TP}` |
| T27 | E027 SemiAuto | `🤖 SEMI-AUTO | {SYM}\n{DIR} @ {ENTRY} | TP: {TP} | Lots: {LOTS} | Conf: {CONF}%\n/approve /reject /skip` |
| T28 | Daily Summary | `📊 DAILY SUMMARY | {SYM}\n{DIR}` |
| T29 | Daily Loss | `🚫 DAILY LOSS LIMIT | {SYM}\nPnL: {PNL} | Limit: {ENTRY}` |
| T30 | Streak Pause | `⏸️ LOSS STREAK PAUSE | {SYM}\n{L} consecutive losses | 1h pause` |
| T31 | Gap Cascade | `⚡ GAP CASCADE | {SYM}\n{L} positions TP-closed in one tick` |
| T32 | CB Resumed | `✅ CB RESUMED | {SYM}\nTrading restarted by operator` |
| T33 | Hedge Unwound | `✅ HEDGE UNWOUND | {SYM} {DIR}\nAll {L} micro-steps complete` |
| T34 | Session Done | `🎯 SESSION COMPLETE | {SYM} {DIR}\nAll positions TP hit` |
| T35 | Emergency | `🚨 EMERGENCY CLOSE | {SYM}\nReason: {DIR} | {L} positions closed` |
| T36 | SA Approved | `✅ APPROVED | {SYM} {DIR} @ {ENTRY}` |
| T37 | SA Rejected | `❌ REJECTED | {SYM} {DIR} suggestion discarded` |
| T38 | SA Timeout | `⏰ TIMEOUT | {SYM} {DIR} suggestion expired` |
| T39 | Tree Cancelled | `🗑️ TREE CANCELLED | {SYM} {DIR}\nReason: {ENTRY}` |
| T40 | Partial Fill | `🟡 PARTIAL FILL | {SYM} {DIR}\n{L}/{LOTS} levels filled @ {ENTRY}` |
| T41 | BUY High Risk | `⚠️ HIGH RISK L{L} | {SYM}\nBUY @ {ENTRY} | Margin: {CONF}%` |
| T42 | SELL High Risk | `⚠️ HIGH RISK L{L} | {SYM}\nSELL @ {ENTRY} | Margin: {CONF}%` |
| T43 | L17-20 Extreme | `🔴 EXTREME RISK L{L} | {SYM}\nReply /confirm_l{L} within 60s to allow` |
| T44 | News Block | `📰 NEWS BLOCK | {SYM}\nEvent: {DIR} in {ENTRY}min | Impact: {LOTS}` |
| T45 | News Clear | `✅ NEWS CLEAR | {SYM}\nTrading resumed after {DIR}` |
| T46 | Drawdown Warn | `⚠️ DRAWDOWN | {SYM}\nCurrent: {CONF}% | Limit: {ENTRY}%` |
| T47 | Adaptive Chg | `🔄 ADAPTIVE CHANGE | {SYM}\n{DIR}: {ENTRY} → {TP}` |
| T48 | BE All | `🛡️ BE ALL | {SYM}\nSL moved to entry+buffer on {L} positions` |
| T49 | Voice Confirm | `🔊 Voice: {DIR}` |
| T50 | Error | `❌ ERROR | {SYM}\n{DIR}: {ENTRY}` |
| T51 | Startup | `🚀 SK STOP BOT v{DIR} STARTED\n{SYM} | Magic: {ENTRY} | {LOTS}` |

## C.2 Placeholder Mapping
```
{SYM}   = _Symbol
{DIR}   = direction text (BUY/SELL or other context)
{ENTRY} = price or primary value
{TP}    = take profit or secondary value
{LOTS}  = lots or tertiary value
{CONF}  = confidence score
{L}     = grid level number
{PNL}   = formatted P&L with sign (+/-)
```

## C.3 70 Command Handlers (Complete Category List)
```
STATUS (C01-C10):   /status /balance /positions /hedge /regime /drawdown
                    /performance /help /news /trees /nlstatus
GRID (C11-C20):     /closeall /closebuy /closesell /beall /pause /resume
HEDGE (C21-C30):    /hedgebuy /hedgesell /closehedgebuy /closehedgesell
CB (C31-C35):       /cbstatus /cb_resume <code> /cb_manual /fcstatus /nlreset
SEMI-AUTO (C36-40): /approve /reject /skip
CONFIG (C41-C60):   /settp <pips> /setspacing <pips> /setlots <lots>
                    /setbepct <pct> /setmaxlevels <n> /confmin <n>
                    /notifylevel <0-2> /version /shadowon /shadowoff
                    /dbglass /dbstandard
TREES (C61-C70):    /tree_buy_stop <price> /tree_sell_stop <price>
                    /tree_buy_limit <price> /tree_sell_limit <price>
                    /cancel_buy_stop /cancel_sell_stop
                    /cancel_buy_limit /cancel_sell_limit
                    /cancel_all_trees /tree_status
```

## C.4 Voice Alert Implementation (in Telegram.mqh)
```mql5
// Method A: PlaySound() with WAV files
void Voice_PlayWAV(string eventName) {
   PlaySound("SK_EA/" + eventName + ".wav");
}

// Method B: SAPI via PowerShell Shell() call
void Voice_Speak(string text) {
   // Sanitize: remove special chars
   // Build PS command: "Add-Type -AssemblyName System.Speech; $s = New-Object System.Speech.Synthesis.SpeechSynthesizer; $s.Volume=VoiceVolume; $s.Rate=VoiceSpeed; $s.Speak('text')"
   // Call via ShellExecuteA() from shell32.dll import
}
```

## C.5 Poll Interval and Throttle
```mql5
int g_TG_PollIntervalSec = 10;   // Poll every 10 seconds
// Telegram_OnTimer() called every 1 second → only polls every 10 calls
// TG_SendMessage() called for each notification — no send throttle
// All sends include optional silent=false flag (notification vs silent mode)
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION D — ANALYSIS ENGINE (1039L) — TEMPLATES + STATE MACHINE
# ═══════════════════════════════════════════════════════════════════

## D.1 7 Template Types
```
T10.1 (template 1): Detailed Analysis Report (800-1200 words) — /analysis
T10.2 (template 2): Quick Analysis Report (250-350 words) — /quick, auto every 4h
T10.3 (template 3): Support Level Deep Analysis — /analyze support <price>
T10.4 (template 4): Resistance Level Deep Analysis — /analyze resistance <price>
T10.5 (template 5): Pattern Alert (150-200 words) — auto on pattern ≥80% conf
T10.6 (template 6): Confluence Cluster Report — /clusters
T10.7 (template 7): Risk Assessment Report — /risk
```

## D.2 10-State Analysis State Machine
```mql5
enum ENUM_AE_STATE {
   AE_IDLE,           // No active job
   AE_COLLECT,        // Initialising job, clearing output buffer
   AE_SR_SECTION,     // Building S/R analysis text
   AE_TREND_SECTION,  // Building trend analysis text
   AE_PATTERN_SECTION,// Building pattern + volume text
   AE_RISK_SECTION,   // Building volatility + pivot + news + ML text
   AE_ML_SECTION,     // Building ML/AI section
   AE_ASSEMBLE,       // Final recommendation + assembly
   AE_DELIVER,        // Sending via Telegram/Dashboard/WebSocket
   AE_COMPLETE        // Job done — pick next from queue
};
```

## D.3 AE_Job Struct
```mql5
struct AE_Job {
   int           templateNumber;    // 1-7
   string        symbol;
   ENUM_AE_STATE state;
   datetime      startedAt;
   string        outputBuffer;      // Accumulates across OnTimer calls
   bool          deliverTelegram;
   bool          deliverDashboard;
   string        extraParam;        // e.g. price for T10.3/T10.4
};
AE_Job g_AE_Job;            // Single active job
AE_Job g_AE_Queue[];        // Dynamic queue for pending requests
```

## D.4 Schedule: 6 Times Per Day (UTC)
```mql5
const int AE_ScheduleHours[6] = {0, 4, 8, 12, 16, 20};
// Fires T10.2 Quick Report at each UTC hour
// Guard: g_AE_LastScheduledHour tracks last scheduled hour (no double-fire)
```

## D.5 F.3 Decision Tree — 8 Steps, Grading
```
Grade A: 90-100 → APPROVE (strong signal)
Grade B: 80-89  → APPROVE
Grade C: 68-79  → APPROVE (minimum threshold)
Grade D: 50-67  → REJECT
Grade F: 0-49   → REJECT (weak signal)
```

## D.6 Bias Statement Algorithm (Deterministic)
```mql5
// Checks EMA20 vs EMA50 on H1 and H4, plus S/R proximity
// Returns string: "BULLISH" | "CAUTIOUS BULLISH" | "NEUTRAL" | "CAUTIOUS BEARISH" | "BEARISH"
// + if CB/news block active → "AVOID"
// + current state badge appended
```

## D.7 AE Public API
```mql5
void AE_RequestAnalysis()  // Queue T10.1 → Telegram + Dashboard
void AE_RequestQuick()     // Queue T10.2 → Telegram + Dashboard
void AE_RequestRisk()      // Queue T10.7 → Telegram
void AE_RequestValidation(string dir, double price)  // F.3 decision tree
void AnalysisEngine_OnTimer()  // State machine tick
void AnalysisEngine_Init()     // Start + schedule first T10.2
void AnalysisEngine_Deinit()   // Cancel active job cleanly
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION E — DASHBOARD (561L) — 13 PANELS EXACT SPEC
# ═══════════════════════════════════════════════════════════════════

## E.1 Design Token Colors (Exact MQL5 Values)
```mql5
DS_COL_BG_PANEL    = C'18,26,42'     // Dark navy background
DS_COL_BG_GLASS    = C'28,40,65'     // Glass panel fill
DS_COL_PROFIT      = C'80,220,130'   // Profit green
DS_COL_LOSS        = C'230,80,80'    // Loss red
DS_COL_STATUS_OK   = C'80,200,100'   // Green status
DS_COL_STATUS_WARN = C'240,190,60'   // Yellow warning
DS_COL_STATUS_DANGER = C'240,120,40' // Orange danger
DS_COL_STATUS_CRIT = C'230,60,60'    // Red critical
DS_COL_HEDGE       = C'140,200,240'  // Blue for hedge state
DS_COL_NEUTRAL     = C'180,180,180'  // Gray neutral
DS_COL_TEXT_DIM    = C'120,140,160'  // Dim text
DS_COL_TITLE       = C'255,255,255'  // White titles
```

## E.2 Layout Constants
```mql5
#define DB_PANEL_WIDTH   280   // Pixels wide per panel
#define DB_TITLE_HEIGHT  20    // Title bar height
#define DB_LINE_HEIGHT   16    // Each data row height
#define DB_PANEL_PADDING  6    // Internal vertical padding
#define DB_PANEL_GAP      4    // Gap between panels
```

## E.3 13 Panels — Exact Content (Authoritative)

| Panel | Name | Rows | Content |
|---|---|---|---|
| P01 | EA STATUS | 4 | State badge, session, spread pips, uptime |
| P02 | MARKET REGIME | 3 | REGIME_* badge, ATR pips, EMA alignment |
| P03 | BUY GRID | 5 | Active levels, avg entry, floating PnL, lots, highest level |
| P04 | SELL GRID | 5 | Mirror of P03 for SELL direction |
| P05 | HEDGE STATUS | 3 | BUY grid hedge status, SELL grid hedge status, locked loss |
| P06 | NO-LOSS AUTO | 3 | NL state, peak floating PnL, arm threshold |
| P07 | FC-PREVENTION | 2 | FC tier badge + margin level %, force timer countdown |
| P08 | CIRCUIT BREAKER | 3 | CB active/standby, trigger reason, resume code |
| P09 | SEMI-AUTO | 3 | Pending suggestion details (dir/entry/TP/conf) + timer |
| P10 | PENDING TREES | 4 | P001 status, P002 status, P007 status, P008 status |
| P11 | PERFORMANCE | 5 | Trades today, TP hits, SL hits, today PnL, drawdown % |
| P12 | ECONOMIC CALENDAR | 3 | Next event title, time until, impact level |
| P13 | ADAPTIVE LEARNING | 3 | State, Sharpe, next review countdown |

## E.4 Dashboard Margin Color Thresholds
```mql5
// DB_MarginColor(marginLevel):
// >= 300% → DS_COL_STATUS_OK   (green)
// >= 200% → DS_COL_STATUS_WARN (yellow)
// >= 120% → DS_COL_STATUS_DANGER (orange)
// <  120% → DS_COL_STATUS_CRIT (red)
```

## E.5 Update Throttle
```mql5
g_DB_UpdateEvery = 3;  // Redraw every 3 ticks (performance optimization)
// g_DB_UpdateTick incremented each call; reset at DB_UpdateEvery
// On skip ticks: return immediately without redrawing
```

## E.6 Glassmorphism Mode Toggle
```mql5
void Dashboard_SetGlassMode(bool on) {
   g_DB_GlassMode = on;
   Dashboard_Destroy();  // Remove all existing objects
   Dashboard_Init(on);   // Recreate with new color scheme
}
// Standard: DS_COL_BG_PANEL (dark navy)
// Glass: DS_COL_BG_GLASS (slightly lighter with transparency effect)
// Keyboard shortcut: D key → toggles
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION F — ML ENGINE (1281L) — 7 MODELS FULL IMPLEMENTATION
# ═══════════════════════════════════════════════════════════════════

## F.1 ML Engine Module-Level Input Params
```mql5
bool   EnableMLEngine             = false;   // Default OFF (AUTH-08)
bool   EnableML05Override         = false;   // ML-05 can override grid/TP
double MinCrossPairExposureToVeto = 0.10;    // ML-07 veto threshold (lots)
```

## F.2 ML-01 Feature Vector (32 features, built by ML01_BuildFeatures)
```
f[0]  = ML_CandleBodyRatio        f[1]  = ML_UpperWickRatio
f[2]  = ML_LowerWickRatio         f[3]  = ML_CandleDirection (float)
f[4]  = ML_CandleSizeATRRatio     f[5]  = ML_GapFromPrevClose
f[6]  = ML_PatternType (norm)     f[7]  = ML_PatternConfidence
f[8]  = VolumeRatio50 (M15)       f[9]  = VolumeRatio50 (H1)
f[10] = EMAAlign(H1)              f[11] = EMAAlign(H4)
f[12] = RSI(H1,14)/100            f[13] = RSI(H4,14)/100
f[14] = ATR(H1)/ATR(D1)          f[15] = BBWidth(H1)
f[16] = ML_LevelNormScore/100     f[17] = ML_LevelTouchCount/20
f[18] = ML_LevelAgeHours/168      f[19] = ML_LevelType (0 or 1)
f[20] = ML_LevelDistATR           f[21] = ML_ConfluenceCount/5
f[22] = ML_PriorSuccessRate       f[23] = ML_BreachCount/5
f[24] = ML_HoursSinceBreached/720 f[25] = SessionEncoded (0-1)
f[26] = DayOfWeek/6               f[27] = SpreadRatio
f[28] = DailyPivot (0-1 normalized) f[29] = ADRFillPct
f[30] = AVGVolume50(H1)/100000    f[31] = Correlation factor
```

## F.3 ML-02 5-Regime System (Production)
```mql5
enum ML02_REGIME {
   ML02_TRENDING_FAV  = 0,  // +15 pts
   ML02_RANGING_NORM  = 1,  // +10 pts
   ML02_TRENDING_ADV  = 2,  // -15 pts + VETO if confidence > 0.75
   ML02_HIGH_VOL      = 3,  // -10 pts
   ML02_EXTREME_VOL   = 4   // -30 pts + VETO always
};
// Default: ML02_RANGING_NORM (safe fallback when model offline)
```

## F.4 ML-03 Timing Decision (bar-synchronous)
```mql5
// ML-03 output: 5-class (ENTER_NOW, WAIT1, WAIT2, WAIT4, WAIT8)
// g_ML03_WaitBarsLeft: set to wait bars, decremented each OnNewBar
// ML03_IsDelayActive(): returns (g_ML03_WaitBarsLeft > 0)
// ML_OnNewBar(): decrements g_ML03_WaitBarsLeft; re-evaluates when 0
```

## F.5 ML-05 Override Mechanism (when EnableML05Override=true)
```mql5
// ML05_ApplyOverride() called from ML_ComputeAggregatedScore:
//   predicted ATR range → determine regime (LOW/NORMAL/HIGH)
//   HIGH volatility (predictedATR > currentATR × 1.4):
//     SetDynamicSpacing(g_P_GridSpacing × 1.40)
//     g_P_TakeProfit (effective) = g_P_TakeProfit × 1.30
//   LOW volatility (predictedATR < currentATR × 0.7):
//     spacing × 0.85, TP × 0.85
// Override is DIRECT write to g_P_GridSpacing and g_P_TakeProfit
```

## F.6 ML Score Aggregation Formula (Exact Production)
```mql5
double ML_ComputeAggregatedScore(string direction) {
   if(!EnableMLEngine) return 0.0;

   double ml01Score = ML01_GetScore();   // -20 to +20 after calibration
   double ml02Score = ML02_GetRegimeScore(); // -30 to +15 + VETO flags
   double ml03Score = ML03_GetTimingScore(); // sets delay flag, 0 or +8
   double ml04Score = ML04_GetLevelScore();  // -10 to +10

   // ML-05: direct override (not a score contribution)
   if(EnableML05Override) ML05_ApplyOverride();

   // ML-07: correlation veto check
   bool ml07Veto = ML07_CheckVeto(direction);
   if(ml07Veto) {
      g_ML02_VetoActive  = true;
      g_ML_LastVetoReason = "ML-07 cross-pair correlation";
      return -30.0;  // Hard block
   }

   // ML-02 veto check (already in ML02_GetRegimeScore but double-checked)
   if(g_ML02_VetoActive) return -30.0;

   // Aggregate: ml01(30%) + ml02 contribution + ml04(30%)
   // ML-03 contributes via delay flag, not numeric score
   double raw = (ml01Score × 0.30) + (ml02Score × 0.25) + (ml04Score × 0.30);

   // ML-06 Platt calibration applied to rawScore if model trained
   // (PlattA, PlattB read from calibration_params_{symbol}.json)

   g_ML_LastScore = MathMax(-30.0, MathMin(30.0, raw));
   return g_ML_LastScore;
}
```

## F.7 ML-07 Correlation Veto Conditions
```mql5
// Veto triggers when: |correlation| > 0.80 AND
//   same direction on correlated pair AND
//   other pair has open position >= MinCrossPairExposureToVeto (0.10 lot)
// Correlation updated daily via ML07_UpdateMatrix()
// Matrix covers: EURUSD/GBPUSD/AUDUSD/NZDUSD/USDCHF/USDJPY/USDCAD/XAUUSD/XAGUSD
```

## F.8 ML Model Online Status
```mql5
bool g_ML01_Online = false;  // Set true when ONNX model loads successfully
bool g_ML02_Online = false;  // AUTH-13: missing model → score=0, not block
bool g_ML03_Online = false;
bool g_ML04_Online = false;
bool g_ML05_Online = false;
// ML-06 and ML-07 are in-EA (no ONNX) — always available
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION G — EXTERNAL AI (618L) — 4 PROVIDERS + FAILOVER
# ═══════════════════════════════════════════════════════════════════

## G.1 Module-Level Input Params
```mql5
bool   EnableExternalAI         = false;   // Default OFF (AUTH-08)
int    AIProviderPrimary        = 1;       // 1=Claude, 2=GPT-4o, 3=Gemini, 4=Ollama
int    AIProviderSecondary      = 2;       // Fallback provider
string AnthropicAPIKey          = "";      // NEVER log
string OpenAIAPIKey             = "";      // NEVER log
string GeminiAPIKey             = "";      // NEVER log
string OllamaEndpoint           = "http://localhost:11434/api/chat";
string OllamaModel              = "llama3.3";
int    MaxAPICallsPerDay        = 20;      // Hard cap
double MaxAPIBudgetUSD_Daily    = 2.00;    // Hard cap $
int    APICallCooldownMinutes   = 15;      // Min between calls
bool   OnlyCallOnHighConfidence = true;    // Only if BaseConf >= 70
int    AIRequestTimeoutMS       = 8000;    // 8-second WebRequest timeout
string AIModel_Claude           = "claude-sonnet-4-6";
string AIModel_GPT4o            = "gpt-4o";
string AIModel_Gemini           = "gemini-2.0-flash";
```

## G.2 Market Briefing Payload (Sent to AI)
```
Structured JSON briefing includes:
- Symbol, current bid/ask, direction signal, base confidence, ML score
- Level: normScore, touches, whether pattern confirmed, volume ratio
- EMA bias H1 + H4 (Bullish/Bearish/Neutral)
- RSI H1 and H4 values
- News: calendar source, block status, next event
- Open positions: count, directions, floating PnL
Max ~800 tokens
```

## G.3 System Prompt Key Rule
```
"You are a trading signal analyst. You are ADVISORY ONLY — the trading system
will make its final decision independently. Your role is to provide an
objective score and brief reasoning. Format your response EXACTLY as:
SCORE: [integer from -20 to +20]
REASONING: [maximum 2 sentences]"
```

## G.4 Failover Chain
```mql5
double AI_CallWithFailover(string direction, double price, ...) {
   // Try primary provider
   string resp = AI_CallProvider(AIProviderPrimary, userContent);
   if(resp != "") return AI_ParseResponse(resp);

   // Try secondary provider
   resp = AI_CallProvider(AIProviderSecondary, userContent);
   if(resp != "") return AI_ParseResponse(resp);

   // Always try Ollama as final fallback (free, local, no budget)
   if(AIProviderPrimary != 4 && AIProviderSecondary != 4) {
      resp = AI_CallOllama(userContent);
      if(resp != "") return AI_ParseResponse(resp);
   }

   // All failed → AUTH-12: return 0.0 (neutral, trading continues)
   g_AI_Available = false;
   return 0.0;
}
```

## G.5 Budget Tracking
```mql5
// GlobalVariable-based persistence across MT5 restarts:
// "SK_AI_BudgetToday" = cumulative USD spent
// "SK_AI_CallsToday"  = call count
// "SK_AI_LastCallTime_{symbol}" = timestamp for cooldown check
// Reset at DayResetHour via ExternalAI_DailyReset()
```

## G.6 Guard Conditions (AI_ShouldCallAPI)
```mql5
// Returns false (skip API call) if:
// 1. !EnableExternalAI
// 2. g_AI_CallsToday >= MaxAPICallsPerDay
// 3. g_AI_BudgetUsedToday >= MaxAPIBudgetUSD_Daily
// 4. Time since last call < APICallCooldownMinutes × 60
// 5. OnlyCallOnHighConfidence AND baseConf < 70
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION H — NEWS CALENDAR (587L) — 3-ENDPOINT FAILOVER
# ═══════════════════════════════════════════════════════════════════

## H.1 Three API Endpoints (Exact URLs)
```mql5
#define NC_PRIMARY_URL   "https://nfs.faireconomy.media/ff_calendar_thisweek.json"
#define NC_FALLBACK1_URL "https://www.investing.com/economic-calendar/Service/getCalendarFilteredData"
#define NC_FALLBACK2_URL "https://economic-calendar.tradingeconomics.com/calendar"
// Fallback1 = POST with JSON body (NC_BuildInvestingPayload builds date range)
// Fallback2 = GET request
```

## H.2 IsTradingPaused() Logic (Exact Production)
```mql5
// Uses TimeGMT() (NOT TimeCurrent()) for UTC accuracy
// Calculates pause windows live: eventTime ± (NewsBlockMin × 60)
// Returns true if ANY relevant, impact-filtered event has active window
// g_NC_Available MUST be true (API connected) for filter to activate
// If API failed (g_NC_Available=false) → always return false (don't block)
```

## H.3 Currency Relevance Detection
```mql5
void NC_GetRelevantCurrencies(string &currencies[]) {
   // Extracts base+quote from _Symbol (chars 0-2 and 3-5)
   // XAUUSD → {USD} (XAU mapped to USD)
   // XAGUSD → {USD}
   // EURUSD → {EUR, USD}
   // Unknown → {account currency}
}
```

## H.4 Cache Strategy
```mql5
#define NC_CACHE_FILE    "SK_STOP_BOT\\news_cache.json"
#define NC_TIMEOUT_MS    10000   // 10-second WebRequest timeout
// Cache written after each successful fetch
// Cache read at OnInit() as initial data source
// If cache > 4h old → degrade to warning mode
// If cache > 24h old → disable filter entirely
```

## H.5 WebRequest Access Check (OnInit)
```mql5
// NC_CheckWebRequestAccess():
//   Sends dummy GET to NC_PRIMARY_URL with 2-second timeout
//   If returns error 4014: URL not whitelisted → disable filter + Alert
//   If returns HTTP 200: available
//   Sets g_NC_Available flag
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION I — EXPORT ENGINE (646L) — TRADE CSV + DAILY EXPORT
# ═══════════════════════════════════════════════════════════════════

## I.1 Trade CSV (23 columns — Perplexity spec confirmed in code)
```
ticket, symbol, direction, open_time, close_time, open_price, close_price,
lots, gross_pnl, commission, net_pnl, pips_net, grid_level,
event_id, close_reason, confidence_score, spread_at_open,
balance_after, equity_after, sr_level_id, pattern_code,
session_at_open, hedge_flag
```
**NOTE:** 23 columns matches Perplexity spec (not 18 from Claude AI spec).

## I.2 Daily Export Bundle Contents
```
Exports folder structure: SK_STOP_BOT/exports/YYYY-MM/
  trades_YYYYMMDD.csv       — all closed trades today (append-only)
  equity_YYYYMMDD.csv       — equity samples at EquitySampleSec intervals
  daily_summary_YYYYMMDD.html — 5-page HTML report
  SK_EA_export_YYYYMMDD.zip — bundle of above 3 files
```

## I.3 Daily Cycle Trigger (EX_CheckDailyCycle)
```mql5
// Fires at DayResetHour + 1 (one hour after reset to ensure all trades captured)
// Generates HTML → writes equity final sample → creates ZIP → enforces retention
// Auto-sends ZIP via Telegram if SendExportsToTelegram=true
```

## I.4 HTML Report 5-Page Structure
```
Section 1: Account Header (balance, equity, daily PnL, win rate, total trades)
Section 2: Trade Table (all 23 columns for each closed trade)
Section 3: Level Performance (SR levels: touches, outcomes, avg rejection)
Section 4: Risk Events (news blocks, spread blocks, circuit breaker events)
Section 5: Adaptive Learning Snapshot (state, params, Sharpe, next review)
```

## I.5 Retention Policy
```mql5
// Retain last 90 days of individual CSV files
// Retain last 30 ZIP bundles
// EX_EnforceRetention() called after creating each new bundle
// Uses FileFindFirst/FileFindNext to enumerate and delete oldest files
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION J — WEBSOCKET ENGINE (415L) — POLLING QUEUE IMPLEMENTATION
# ═══════════════════════════════════════════════════════════════════

## J.1 Implementation Mode
```mql5
#define WS_MODE_POLLING  0   // Only mode implemented in v5.0
#define WS_MODE_SERVER   1   // Planned — not yet implemented

int g_WS_Mode = WS_MODE_POLLING;  // v5.0 uses polling mode only
bool g_WS_Enabled = false;         // Currently disabled by default
```

## J.2 Polling Mode Architecture
```
Polling mode: EA writes JSON files to MQL5/Files/SK_STOP_BOT/ws/
  ws_tick.json        — current bid/ask (updated every WS tick throttle)
  ws_events.json      — ring buffer of last N events
  ws_heartbeat.json   — updated every 30s by OnTimer
  ws_queue.json       — chronological message queue (up to g_WS_MaxQueue)

External process: reads these files and forwards to actual WebSocket clients
This is NOT a real embedded TCP server — it simulates WS via file polling
```

## J.3 Message Types and Builders
```mql5
WS_BuildTickMsg(bid, ask)           → {"type":"tick","bid":X,"ask":Y,"t":UTC}
WS_BuildEventMsg(eventId, dir, ...) → {"type":"event","id":...,"dir":...}
WS_BuildAlertMsg(alertType, reason) → {"type":"alert","alert":...}
WS_BuildPositionMsg(ticket, action) → {"type":"position","ticket":...}
WS_BuildSummaryMsg()                → {"type":"summary","buyPnL":...}
WS_BuildHeartbeatMsg()              → {"type":"heartbeat","t":UTC}
WS_BuildAuthChallenge()             → {"type":"auth_required"}
WS_BuildAuthSuccess(clientId)       → {"type":"auth_success","clientId":...}
```

## J.4 FNV-1a Auth (When WS_APIKey != "")
```mql5
bool WS_AuthenticateKey(string providedKey) {
   // FNV-1a 32-bit hash of providedKey, compared to stored hash
   if(StringLen(WS_APIKey) == 0) return true;  // No key = no auth
   // Localhost bypass: if connecting from 127.0.0.1 with empty key → allow
}
```

## J.5 Broadcast Functions (Public API)
```mql5
WebSocket_BroadcastEvent(eventId, direction, price, lots, ...)
WebSocket_BroadcastAlert(alertType, reason)
WebSocket_BroadcastPosition(ticket, action, direction, ...)
WebSocket_BroadcastAnalysis(reportText)
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION K — NEW CONFLICTS FOUND IN REMAINING MODULES
# ═══════════════════════════════════════════════════════════════════

| ID | Module | Spec Says | Code Does | Resolution |
|---|---|---|---|---|
| CFC-11 | AdaptiveLearning | G3.05 ATRGridFactor shared with GridEngine | Code uses separate ATRGridFactor_Adaptive (B7-EXT) vs ATRGridFactor (B2) | TWO SEPARATE PARAMS — distinct use cases |
| CFC-12 | PendingTrees | Base invalidation = 3× GridSpacing | Code: 4× GridSpacing | Code wins |
| CFC-13 | MLEngine | 5 regime classes described | Code: same 5, default=ML02_RANGING_NORM when offline | No conflict — confirmed |
| CFC-14 | ExternalAI | AIModel_Claude = "claude-sonnet-4-6" | Code: same | ✅ Confirmed |
| CFC-15 | ExportEngine | 18 CSV columns (Claude AI spec) | Code: 23 columns (Perplexity spec) | Code wins — 23 columns authoritative |
| CFC-16 | Telegram | Template T50 = "Startup notification" | Code: T50="Error notification", T51="Startup" | Code has 51 templates (index 0-50), T51 is startup |
| CFC-17 | WebSocket | Real TCP server on port 8765 | Code: polling via files (WS_MODE_POLLING) | File-polling mode only in v5.0. TCP server = future |
| CFC-18 | Dashboard | 13 panels (AUTH-03) | Code: 13 panels confirmed | ✅ AUTH-03 satisfied |
| CFC-19 | AnalysisEngine | 7 templates T10.1-T10.7 | Code: same 7, template number=1-7 | ✅ Confirmed |
| CFC-20 | NewsCalendar | g_NC_Available=false → don't block | Code: exact implementation | ✅ Confirmed — API failure never blocks trading |

---

*Batch 20 complete. Total files fully read: 118 of 147 (10 files this batch).*
*Remaining: 29 files.*
*All 20 MQL5 source modules now 100% read and forensically documented.*
*Next: Old CLAUDE AI docs (8 files), Verification files (5 files), Merged Foundation files (4 large), Consolidation files (2), Root-level files (4), BuyStop Initial stage R&D.*
