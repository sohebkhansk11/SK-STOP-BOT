# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 19)
## 10 MQL5 SOURCE FILES READ 100%:
## SK_STOP_BOT_Parameters.mqh (236L) | SK_STOP_BOT_Core.mqh (608L) | SK_STOP_BOT_EntryEngine.mqh (547L)
## SK_STOP_BOT_GridEngine.mqh (396L) | SK_STOP_BOT_ExitEngine.mqh (531L) | SK_STOP_BOT_SafetySystems.mqh (682L)
## SK_STOP_BOT_HedgeManager.mqh (603L) | SK_STOP_BOT_SignalGenerator.mqh (505L)
## SK_STOP_BOT_LevelDetector.mqh (625L) | SK_STOP_BOT.mq5 (806L)
## TOTAL: 5,539 lines of production MQL5 code

---

# ═══════════════════════════════════════════════════════════════════
# SECTION A — PARAMETERS.MQH (236L) — AUTHORITATIVE FINAL PARAMETER REGISTRY
# ═══════════════════════════════════════════════════════════════════

## A.1 Parameter Category Revision — 9 Categories (NOT 7 or 8)

The implemented Parameters.mqh defines **B1 through B9** with a B7 extension group:

| Category | Name | Params | Status |
|---|---|---|---|
| B1 | Manual Mode | 12 | Different from spec (spec=15, code=12) |
| B2 | Auto Mode | 18 | Matches spec |
| B3 | Safety & Risk | 6 | Matches spec |
| B4 | Global | 12 | Matches spec |
| B5 | Notifications | 14 | Matches spec |
| B6 | News Filter | 6 | NEW CATEGORY (from Perplexity series — was External AI in spec) |
| B7 | Adaptive Learning | 8 | NEW CATEGORY (not in original spec; SemiAutoMode included) |
| B8 | Protection & Recovery | 13 | NEW CATEGORY (merges hedge/NL/breakeven into one group) |
| B9 | Export & Reporting | 6 | NEW CATEGORY (Perplexity export params) |
| B7-EXT | Adaptive Bounds | 9 | G3.04/G3.05/G3.06 boundary params |
| **TOTAL** | | **104 inputs** | + g_P_* effective cache (14 runtime vars) |

## A.2 B1 Parameters — Exact Implemented Declarations (12 params)
```mql5
input double   ManualSupport              = 0.0;        // Support level (0=auto)
input double   ManualResistance           = 0.0;        // Resistance level (0=auto)
input int      BounceDistance             = 30;         // Bounce pips before entry [5–100]
input int      GridSpacing                = 10;         // Grid step size (pips) [5–50]
input int      MaxGridLevels              = 8;          // Max grid legs [1–20]
input int      TakeProfit                 = 10;         // TP per leg (pips) [5–100]
input double   LotSize                    = 0.05;       // Fixed lot size [0.01–10.0]
input ENUM_SK_LOT_METHOD LotSizingMethod  = LOT_FIXED;  // Lot sizing method
input double   RiskPercentage             = 1.5;        // Risk % per trade [0.5–2.5]
input double   BalanceMultiplier          = 0.025;      // Balance-based lot [0.01–0.05]
input double   MaxLotSize                 = 2.0;        // Hard lot cap [0.5–10.0]
input bool     VolumeConfirmation         = true;       // Require volume confirmation
```
**NOTE:** B1 has 12 parameters (not 15 as in earlier spec). Missing: BreakevenReversalPercent, EnableBreakeven, EnableHedge — these moved to B8.

## A.3 B7 Adaptive Learning Params (8 params — includes SemiAutoMode!)
```mql5
input bool   EnableAdaptiveLearning   = true;
input bool   EnableStreakBooster       = true;
input bool   EnableLossStreakProtect   = true;
input int    AdaptiveReviewDays        = 7;
input double AdaptiveMaxLotAdjPct      = 10.0;
input int    AdaptiveMinTrades         = 10;
input bool   EnableRollback            = true;
input bool   SemiAutoMode              = false;  // ← Semi-Auto is a B7 param
```

## A.4 B8 Protection & Recovery — 13 params (Full List — New)
```mql5
input bool   EnableBreakeven            = true;
input int    BreakevenReversalPct       = 50;         // [30–80]
input int    BreakevenBufferPips        = 2;
input bool   EnableHedge                = true;
input int    HedgeBreakthroughPips      = 30;         // [10–100]
input bool   EnableShadowHedge          = false;
input bool   EnableMicroHedgeRecovery   = true;
input int    MicroHedgeDivisor          = 3;          // [1–10]
input bool   EnableNoLossAutoBooking    = true;
input double NoLossTriggerUSD           = 50.0;       // [10–5000]
input int    NoLossReversalPercent      = 25;         // [5–80]
input int    NoLossPartialClosePercent  = 50;         // [10–100]
input int    NoLossBufferPips           = 2;          // [0–20]
```

## A.5 B9 Export & Reporting — 6 params (New)
```mql5
input bool   EnableTradeExport         = true;
input bool   EnableDailySummary        = true;
input bool   EnableEquityCurveCSV      = true;
input bool   EnableWeeklyZip           = true;
input bool   SendExportsToTelegram     = false;
input int    EquitySampleSec           = 60;
```

## A.6 B7-EXT Adaptive Tuning Bounds — 9 params (New)
```mql5
input int    TP_ADAPTIVE_MIN           = 8;            // [5–20]
input int    TP_ADAPTIVE_MAX           = 30;           // [10–100]
input int    GRID_ADAPTIVE_MIN         = 5;            // [5–10]
input int    GRID_ADAPTIVE_MAX         = 20;           // [10–50]
input double ATRGridFactor_Adaptive    = 0.40;         // [0.10–1.00]
input bool   AdaptiveGlobalOverride    = false;
input bool   AutoResumeDailyReset      = true;
input double RevertWinRateDropPct      = 8.0;          // [2–20]
input double RevertPFDropRatio         = 0.85;         // [0.50–0.99]
```

## A.7 Effective Parameter Cache (g_P_* — 14 runtime variables)
```mql5
// These are the working copies — modified by adaptive engine and patches.
// All strategy logic reads g_P_* NOT the raw input params directly.
double g_P_LotSize, g_P_DailyLossLimit, g_P_RiskScale, g_P_TrendBooster;
int    g_P_GridSpacing, g_P_TakeProfit, g_P_MaxGridLevels, g_P_MinConfidence;
int    g_P_BreakevenReversalPct, g_P_MaxSpread, g_P_BounceDistance;
int    g_P_NoLossReversalPercent, g_P_NoLossPartialClosePct, g_P_NoLossBufferPips;
```

## A.8 Params_ValidateOnInit() — 5 Hard Validation Rules
```
1. BounceDistance < 5 → INIT_PARAMETERS_INCORRECT
2. MaxGridLevels < 1 OR > 20 → INIT_PARAMETERS_INCORRECT
3. TakeProfit < 5 → INIT_PARAMETERS_INCORRECT
4. MagicNumber <= 0 → INIT_PARAMETERS_INCORRECT
5. EnableAutoMode + Manual S/R set → LOG_WARNING (not error)
6. EnableTelegram + empty token/chatID → LOG_WARNING (not error)
```

## A.9 Update Engine (Patch System) — New Architecture Feature
```
Location: MQL5/Files/SK_STOP_BOT/patches/*.patch
Format: KEY=VALUE per line, # for comments
Auto-discovery: UE_FindLatestPatch() scans for sk_ea_*_bNNNNNN.patch, uses highest build number
Application: UE_LoadPatch() → loaded into g_PatchEntries[256]
Runtime reads: UE_GetPatchDouble("LotSize", default), UE_GetPatchInt(), UE_GetPatchBool()
This allows parameter overrides WITHOUT recompiling the EA
Module tracking: UE_RegisterModule(name, version) → g_Modules[SK_MAX_MODULES]
Registry print: UE_PrintRegistry() → full module list with patch status on startup
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION B — CORE.MQH (608L) — ALL ENUMS, STRUCTS, GLOBALS
# ═══════════════════════════════════════════════════════════════════

## B.1 Build Identity Constants
```mql5
#define SK_EA_NAME            "SK STOP BOT"
#define SK_EA_VERSION         "5.0.0"
#define SK_EA_BUILD           20260419
#define SK_MAX_MODULES        32
#define SK_MAX_GRID_LEVELS    20      // AUTH-02
#define SK_MAX_SR_LEVELS      50
#define SK_MAX_NEWS_EVENTS    100
#define SK_MAX_HISTORY        500
#define SK_MAX_PENDING_TREES  4
#define SK_PATCH_FOLDER       "SK_STOP_BOT\\patches\\"
#define SK_DATA_FOLDER        "SK_STOP_BOT\\"
```

## B.2 All 13 Enums (Complete)
```
ENUM_SK_LOT_METHOD:   LOT_FIXED(0), LOT_RISK_BASED(1), LOT_BALANCE(2), LOT_ATR_DYNAMIC(3)
ENUM_SK_TRADE_DIR:    DIR_BUY(0), DIR_SELL(1), DIR_NONE(-1)
ENUM_SK_MARKET_REGIME: REGIME_BULL_TREND(0), REGIME_BEAR_TREND(1), REGIME_RANGING(2), REGIME_VOLATILE(3)
ENUM_SK_SESSION:      SESSION_ASIAN(0), SESSION_LONDON(1), SESSION_NEW_YORK(2), SESSION_OVERLAP(3), SESSION_DEAD(4)
ENUM_SK_STATE:        S0_INIT(0) through S8_EMERGENCY(8) — 9 states
ENUM_SK_FC_TIER:      FC_WATCH(0), FC_FREEZE(1), FC_DERISK(2), FC_FORCE(3)
ENUM_SK_NO_LOSS_STATE: NL_MONITORING(0) through NL_RESET(4) — 5 states
ENUM_SK_LEVEL_STATUS: LEVEL_CANDIDATE(0), LEVEL_ARMED(1), LEVEL_WEAK(2), LEVEL_INVALID(3), LEVEL_ACTIVE(4)
ENUM_SK_PENDING_STATE: PEND_IDLE(0) through PEND_CANCELLED(4)
ENUM_SK_SEMI_AUTO_STATUS: SA_PENDING(0) through SA_FAILED(5) — 6 states
ENUM_SK_LOG_LEVEL:    LOG_DEBUG(0) through LOG_CRITICAL(4) — 5 levels
ENUM_SK_NOTIFICATION_LEVEL: NOTIFY_ALL(0), NOTIFY_IMPORTANT(1), NOTIFY_CRITICAL(2)
ENUM_SK_ADAPTIVE_STATE: ADP_LEARNING(0) through ADP_RESET(3) — 4 states
ENUM_SK_EVENT_ID:     EV_NONE(0) through EV_E027_ADAPTIVE(27) — 28 values
```

## B.3 All 9 Structs (Complete Field Listings)

### SK_GridPosition
```mql5
ulong ticket; int direction; int gridLevel; double entryPrice; double takeProfit;
double stopLoss; double lotSize; datetime openTime; double floatingPL;
double peakFavorablePrice; bool breakevenActive; bool trailingActive;
int entrySource; string comment;
```

### SK_SRLevel
```mql5
double price; ENUM_SK_TRADE_DIR direction; ENUM_SK_LEVEL_STATUS status;
int rawScore; int strength; int touchCount; int mtfAlignment; int breachCount;
datetime lastTouchTime; datetime detectedTime; double avgRejectionPips; double confidenceScore;
```

### SK_ConfidenceResult
```mql5
double totalScore; double f1_touch; double f2_mtf; double f3_age;
double f4_distance; double f5_pattern; double f6_volume;
```

### SK_GridSession
```mql5
ENUM_SK_TRADE_DIR direction; double entryPrice_L1; int activeCount; int maxLevelReached;
double avgEntryPrice; double totalLots; double totalFloatingPL; double peakFloatingPL;
bool hedgeActive; bool shadowHedgeActive; datetime sessionOpenTime;
double atrAtOpen; int spacingAtOpen;  // ← spacingAtOpen = frozen at session open (pips)
```

### SK_PendingTree
```mql5
ENUM_SK_PENDING_STATE state; ENUM_SK_TRADE_DIR direction; int treeType; // 0=BuyStop 1=SellStop 2=BuyLimit 3=SellLimit
ulong tickets[20]; int levelCount; int filledCount; double basePrice;
double spacing; datetime placedTime; datetime expiryTime; // 0=GTC
```

### SK_NewsEvent
```mql5
datetime eventTime; string title; string currency; int impactLevel; // 3=High 2=Medium 1=Low
string forecast; string previous; bool blockTriggered; bool postBlockActive;
```

### SK_AdaptiveSnapshot
```mql5
datetime snapshotTime; double preLotSize; int preGridSpacing; int preTakeProfit;
int preConfidenceThreshold; int preBreakevenPercent; double preRiskScale;
double weekWinRate; double weekProfitFactor; int weekTrades; string changeReason;
```

### SK_TradeRecord
```mql5
ulong ticket; int direction; double openPrice; double closePrice; double lots;
double grossPnL; double commission; double netPnL; double pips;
datetime openTime; datetime closeTime; int gridLevel; int eventId;
string closeReason; double confluenceScore;
```

### SK_SemiAutoSuggestion
```mql5
string suggestionId; ENUM_SK_TRADE_DIR direction; double proposedEntry;
double srLevel; double proposedTP; double proposedLots; int confidenceScore;
string patternDetected; datetime generatedAt; datetime expiresAt;
ENUM_SK_SEMI_AUTO_STATUS status;
```

## B.4 Global Runtime State Variables (Complete — All 38)
```mql5
// State machines
ENUM_SK_STATE g_State; ENUM_SK_FC_TIER g_FCTier;
ENUM_SK_NO_LOSS_STATE g_NLState; ENUM_SK_ADAPTIVE_STATE g_AdpState;
ENUM_SK_MARKET_REGIME g_Regime; ENUM_SK_SESSION g_Session;

// Boolean flags
bool g_EmergencyMode; bool g_NewsBlockActive; bool g_DailyLimitHit;
bool g_SpreadBlocked; bool g_LossStreakPaused;

// Market data
double g_PipSize; double g_TickValue; double g_ContractSize;
double g_DailyOpenBalance; double g_DailyClosedPnL;
double g_PeakEquity; double g_MaxDrawdownPct;
double g_RiskScale; double g_StreakBooster; double g_CurrentATR;
double g_EMA20; double g_EMA50;

// Trade tracking
int g_ConsecLosses; int g_ConsecWins; int g_TotalTodayTrades;
int g_TodayTPHits; int g_TodaySLHits;

// Timestamps
datetime g_LossStreakPauseUntil; datetime g_LastAutoScanTime;
datetime g_LastAdaptiveReview; datetime g_DayResetTime;

// Arrays
SK_GridSession g_BuySession; SK_GridSession g_SellSession;
SK_SRLevel g_SRLevels[50]; int g_SRLevelCount;
SK_GridPosition g_Positions[44]; int g_PositionCount;  // SK_MAX_GRID_LEVELS*2+4=44
SK_PendingTree g_PendingTrees[4];
SK_NewsEvent g_NewsEvents[100]; int g_NewsEventCount;
SK_TradeRecord g_History[500]; int g_HistoryCount;
SK_AdaptiveSnapshot g_AdpHistory[7]; int g_AdpHistCount;
SK_SemiAutoSuggestion g_SemiAutoSug;
```

## B.5 SK_SetState() — Transition Logging
```mql5
void SK_SetState(ENUM_SK_STATE newState) {
   if(g_State == newState) return;  // No-op if already in target state
   Log_Add(LOG_INFO, "🔄 State: " + SK_StateStr(g_State) + " → " + SK_StateStr(newState));
   g_State = newState;
}
```
Every state change is logged. Duplicate transitions suppressed (prevents log spam).

---

# ═══════════════════════════════════════════════════════════════════
# SECTION C — ENTRYENGINE.MQH (547L) — ORDER EXECUTION CORE
# ═══════════════════════════════════════════════════════════════════

## C.1 9-Gate Safety Check (EE_SafetyGateCheck) — Authoritative Production List
```
Gate 1: Emergency mode OR S8_EMERGENCY state → BLOCK
Gate 2: Daily loss limit (USD or %) breached → BLOCK
Gate 3: Loss streak pause active → BLOCK
Gate 4: FC Tier ≥ FC_FREEZE (margin < 300%) → BLOCK
Gate 5: gridLevel > g_P_MaxGridLevels → BLOCK
Gate 6: MaxDrawdownPercent breached → BLOCK
Gate 7: Spread in pips > g_P_MaxSpread → BLOCK
Gate 8: Lot outside [minLot, maxLot] or > MaxLotSize → BLOCK
Gate 9: gridLevel ≥ 9 AND EnableHighRiskGridMode=false → BLOCK
        gridLevel ≥ 9 AND MarginLevel < 300% → BLOCK
```

## C.2 EE_PlaceMarketOrder() — Exact MQL5 Production Code Pattern
```mql5
MqlTradeRequest request = {};
MqlTradeResult  result  = {};
request.action    = TRADE_ACTION_DEAL;
request.symbol    = _Symbol;
request.volume    = lots;
request.type      = (dir == DIR_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
request.price     = (dir == DIR_BUY) ? ask : bid;  // AUTH-09 enforced
request.sl        = 0.0;   // No hard SL — EA-managed via breakeven/hedge
request.tp        = NormalizeDouble(tp, _Digits);
request.deviation = MaxSlippage;
request.magic     = MagicNumber;
request.comment   = "SKBOT_" + (dir==DIR_BUY?"BUY":"SEL") + "L" + gridLevel;

// Retry loop: up to EE_MAX_RETRY(3) attempts with EE_RETRY_DELAY_MS(500ms) between
for(int attempt=1; attempt<=EE_MAX_RETRY; attempt++) {
   request.price = ... // Refresh price on each retry
   bool sent = OrderSend(request, result);
   if(sent && result.retcode == TRADE_RETCODE_DONE) { return true; }
   Sleep(EE_RETRY_DELAY_MS); // Only if not last attempt
}
```

## C.3 Loss-Streak Pause Threshold — IMPLEMENTED VALUE
```mql5
// Loss-streak pause: ≥5 consecutive losses → 1-hour pause (NOT 30-min as in spec)
if(EnableLossStreakProtect && g_ConsecLosses >= 5) {
   g_LossStreakPaused = true;
   g_LossStreakPauseUntil = TimeCurrent() + 3600; // 1-hour pause
}
```
**CONFLICT vs spec:** Part 7 specified 1800 seconds (30 minutes). Implementation uses 3600 seconds (1 hour). Authoritative: implementation (higher safeguard).

## C.4 Comment Convention (Exact)
```
Grid market orders:  "SKBOT_BUYL{N}" or "SKBOT_SELL{N}"
Grid level parse:    Parse from comment at string position after "_L"
Close orders:        "CLOSE_{reason}"   e.g. "CLOSE_EVENT-009_TP_L1"
```

## C.5 EE_SyncPositions() — How g_Positions[] Is Built
```mql5
// Rebuilds from scratch every call — scans all open positions
for(int i = 0; i < PositionsTotal(); i++) {
   ulong ticket = PositionGetTicket(i);
   if(PositionGetInteger(POSITION_MAGIC) != MagicNumber) continue;
   // Fields populated from PositionGet* calls
   // Grid level parsed from comment: "_L" + IntegerToString(level)
   // peakFavorablePrice and breakevenActive: ZEROED by sync → restored by ExitEngine cache
}
```
**CRITICAL:** EE_SyncPositions zeros `peakFavorablePrice` and `breakevenActive`. These are restored each tick by ExitEngine's XE_ApplyCacheToPositions().

## C.6 Daily Reset — 6 Fields Reset
```mql5
g_DailyClosedPnL   = 0.0;
g_DailyLimitHit    = false;
g_TotalTodayTrades = 0;
g_TodayTPHits      = 0;
g_TodaySLHits      = 0;
g_DailyOpenBalance = AccountInfoDouble(ACCOUNT_BALANCE);
g_EE_TodayTrades   = 0;
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION D — GRIDENGINE.MQH (396L) — GRID TRIGGER & LEVEL GATES
# ═══════════════════════════════════════════════════════════════════

## D.1 Lot Escalation Formula — Exact MQL5 Production
```mql5
double GE_ScaleLot(double baseLot, int level) {
   if(level <= 8)   return baseLot;
   if(level <= 12)  return baseLot * MathPow(1.10, level-8);  // 1.10, 1.21, 1.33, 1.46
   if(level <= 16)  return baseLot * MathPow(1.10,4) * MathPow(1.15, level-12); // ×1.4641 then ×1.15 per level
   return baseLot * MathPow(1.10,4) * MathPow(1.15,4) * MathPow(1.20, level-16); // L17-20 ×1.20
   // All results capped at MaxLotSize and rounded to SYMBOL_VOLUME_STEP
}
```

## D.2 Grid Trigger Logic — Exact Production Condition
```mql5
// BUY grid: adverse = Bid ≤ (lastEntry - effectiveSpacing × pipSize)
// SELL grid: adverse = Bid ≥ (lastEntry + effectiveSpacing × pipSize)
// Note: effectiveSpacing = GE_CalcEffectiveSpacing() which uses ATR × ATRGridFactor
// (ATR-dynamic mode) or g_P_GridSpacing (fixed mode)

bool GE_IsGridTrigger(ENUM_SK_TRADE_DIR dir, int nextLevel, double &triggerPrice) {
   // Must be sequential: nextLevel == currentLevels + 1
   // Finds last level's entry by scanning g_Positions[] for gridLevel == currentLevels
   // BUY: triggerPrice = lastEntry - effectiveSpacing × g_PipSize
   // SELL: triggerPrice = lastEntry + effectiveSpacing × g_PipSize
}
```

## D.3 Regime Detection — Exact Production Rules
```mql5
// Run on every new bar via GridEngine_UpdateEMAs()
REGIME_BULL_TREND: EMA20 > EMA50 AND Bid > EMA50
REGIME_BEAR_TREND: EMA20 < EMA50 AND Bid < EMA50
REGIME_VOLATILE:   currentATR > 29-bar historical ATR average × 1.50
REGIME_RANGING:    neither trending nor volatile (default)
```
**ATR Volatile Regime:** Uses 30 ATR values (bars[0..29]), bars[1..29] = baseline (29 values), bars[0] = current. If currentATR > avg29 × 1.50 → VOLATILE.

## D.4 L17–L20 State Transition on Entry
```mql5
// When L17+ is reached, EA automatically sets S6_SAFETY_FREEZE state
// to show critical state on dashboard — but does NOT block the entry
// (the gate already passed at this point)
SK_SetState(S6_SAFETY_FREEZE);
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION E — EXITENGINE.MQH (531L) — TP + BREAKEVEN MANAGEMENT
# ═══════════════════════════════════════════════════════════════════

## E.1 XE_PosState Cache — The Critical Architecture Detail
```mql5
struct XE_PosState {
   ulong  ticket;
   double peakFavorablePrice;  // Highest Bid (BUY) or Lowest Bid (SELL) seen since open
   bool   breakevenActive;     // BE SL already placed
};
XE_PosState g_XE_Cache[XE_CACHE_MAX]; // Persists across EE_SyncPositions() calls
```
**WHY:** EE_SyncPositions() completely rebuilds g_Positions[] every tick, zeroing all fields not explicitly set from MT5. peakFavorablePrice and breakevenActive would be lost every tick without this cache.

**Tick flow (ExitEngine_OnTick order):**
```
1. XE_ApplyCacheToPositions() — restore from cache into g_Positions[]
2. XE_CheckAllTPs()           — close any position where TP is hit
3. XE_ApplyCacheToPositions() — re-apply (TP close shifted the array, zeroing again)
4. XE_CheckAllBreakevens()    — update peak prices + fire BE SL when reversal met
5. XE_SaveCacheFromPositions() — save updated state to cache for next tick
6. XE_PruneCache()            — remove stale entries for externally-closed positions
```

## E.2 TP Hit Conditions (Authoritative)
```
BUY TP:  Bid >= pos.takeProfit → close via ORDER_TYPE_SELL at Bid
SELL TP: Ask <= pos.takeProfit → close via ORDER_TYPE_BUY at Ask
```
Gap cascade: iterates backwards through g_Positions[]. Multiple TPs in one tick → all close. Counter g_XE_TPsThisTick incremented per close.

## E.3 Breakeven Infer-from-SL Logic (EA Restart Detection)
```mql5
// When position seeded into cache at EA restart:
// BUY:  if(SL > 0 && SL >= entryPrice) → assume breakevenActive = true
// SELL: if(SL > 0 && SL <= entryPrice) → assume breakevenActive = true
// This detects if a prior session already moved SL to BE
```

## E.4 External API Functions Exposed by ExitEngine
```mql5
ExitEngine_ForceCloseAll(reason)           — used by Circuit Breaker, FC_FORCE tier
ExitEngine_CloseDirection(dir, reason)     — used by HedgeManager mesh reset
ExitEngine_CloseWorstPosition(dir, reason) — used by NoLoss Auto-Booking (E016)
ExitEngine_FloatingPnL(dir)                — used by SafetySystems, NoLoss
ExitEngine_TotalFloatingPnL()              — used by Circuit Breaker
ExitEngine_TPsThisTick()                   — gap cascade detection by external systems
ExitEngine_IsBreakevenActive(ticket)       — used by Dashboard for display
ExitEngine_PeakPrice(ticket)               — used by Dashboard for display
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION F — SAFETYSYSTEMS.MQH (682L) — A3-031/A3-032/E026/E027
# ═══════════════════════════════════════════════════════════════════

## F.1 Safety Systems Tick Order (Authoritative)
```mql5
void SafetySystems_OnTick() {
   SS_CB_OnTick();      // E026: Circuit Breaker — MUST RUN FIRST
   if(g_SS_CB_Active) return;  // All other systems suspended during CB
   SS_FCPrev_OnTick();  // E017: FC Prevention (manages margin tier, may close positions)
   SS_NoLoss_OnTick();  // E016: No-Loss Auto-Booking
   SS_SemiAuto_OnTick();// E027: Semi-Auto timeout check
}
```

## F.2 A3-032 FC Prevention — Exact Tier Actions
```
FC_WATCH:   Reset force timer if we recover — no trade changes
FC_FREEZE:  EntryEngine Gate 4 blocks entries — no action needed here
FC_DERISK:  Close the SINGLE most-negative floating position per direction
            (one close per tick maximum — called again next tick if still DERISK)
FC_FORCE:   30-second countdown timer starts (g_SS_FC_ForceFirstTime)
            Every 10 seconds: log countdown warning
            At 30s: ExitEngine_ForceCloseAll + HedgeManager_ForceCloseAll +
                    PendingTrees_CancelAll + SK_SetState(S8_EMERGENCY)
```

## F.3 Circuit Breaker — 5 Trigger Conditions (Exact Thresholds)
```
CB-T1: g_MaxDrawdownPct >= MaxDrawdownPercent
CB-T2: g_DailyClosedPnL <= -g_P_DailyLossLimit OR daily % limit breached
CB-T3: g_ConsecLosses >= 10 (NOT 5 — 5-loss = pause, 10-loss = circuit breaker)
CB-T4: AccountMarginLevel < SS_CB_MARGIN_COLLAPSE (50.0%) — extreme margin
CB-T5: Manual trigger via Telegram /emergency (sets g_EmergencyMode externally)
```

## F.4 CB Resume Code Format
```mql5
static string charset = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; // 32 chars (no ambiguous 0/O/1/I)
Code length: SS_CB_CODE_LEN = 6 characters
Generation: MathRand() % 32 × 6 iterations
```

## F.5 A3-031 No-Loss — SS_NOLOSS_LOCK_PCT = 0.50 (NOT 25%-30% from spec)
```
Arm: PnL ≥ NoLossTriggerUSD ($50)
Trigger: current PnL ≤ peak × SS_NOLOSS_LOCK_PCT (0.50 = 50% reversal from peak)
```
**CONFLICT vs spec:** Spec said NoLossReversalPercent=25 (25% from peak). Implementation uses 50% of peak as the lock threshold (SS_NOLOSS_LOCK_PCT=0.50). Developer must reconcile. The input param `NoLossReversalPercent` exists but the hardcoded constant SS_NOLOSS_LOCK_PCT overrides it.

## F.6 Semi-Auto — Implemented Details
```
Storage: g_SemiAutoSug struct (SK_SemiAutoSuggestion)
Expiry: SS_SEMI_AUTO_EXPIRY_SEC = 60 seconds
patternDetected field: = sig.patternConfirmed ? sig.triggerReason : "None"
srLevel field: = sig.level.price (flat double, not the full SK_SRLevel struct)
Slot locking: if status == SA_PENDING, new signals are SKIPPED (not queued)
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION G — HEDGEMANAGER.MQH (603L) — HEDGE/SHADOW/MICRO
# ═══════════════════════════════════════════════════════════════════

## G.1 Hedge Magic Number Isolation
```mql5
#define HM_HEDGE_MAGIC_OFFSET 100
// Hedge positions: MagicNumber + 100
// EE_SyncPositions() only syncs standard MagicNumber — hedge orders never enter g_Positions[]
// HedgeManager maintains its own HM_HedgeState structs for tracking
```

## G.2 HM_HedgeState Struct — Complete
```mql5
struct HM_HedgeState {
   bool   active;           bool   isShadow;    ulong  ticket;
   ENUM_SK_TRADE_DIR hedgeDir;  ENUM_SK_TRADE_DIR gridDir;
   double entryPrice;   double originalLots;  double currentLots;
   double virtualPnL;   int    microStepsDone; datetime openTime;
   datetime lastStepTime;   double breakthroughPrice;
};
// Two instances: g_HM_BuyGridHedge (SELL hedge) + g_HM_SellGridHedge (BUY hedge)
```

## G.3 Shadow Hedge Conversion Threshold
```mql5
#define HM_SHADOW_THRESHOLD 50.0   // USD profit before shadow → real conversion
// virtualPnL = pipsMoved × PipValuePerLot × lots
// Converts when virtualPnL >= HM_SHADOW_THRESHOLD ($50)
// NOTE: This matches the EA input EnableShadowHedge (parameter). If false → always real hedge.
```

## G.4 Micro Recovery Cooldown
```mql5
#define HM_MICRO_STEP_COOLDOWN 60  // seconds minimum between micro steps
// Steps trigger when: hedge floating PnL > 0 AND cooldown elapsed
// Last step: closes 100% of remaining volume (not just 1/MicroHedgeDivisor)
// State transition on last step: sess.hedgeActive=false + SK_SetState(S3_ACTIVE_TRADING)
```

## G.5 Breakthrough Detection — Exact Condition
```mql5
// BUY grid: bid <= (L1_entry - HedgeBreakthroughPips × g_PipSize)
// SELL grid: bid >= (L1_entry + HedgeBreakthroughPips × g_PipSize)
// L1_entry = g_BuySession.entryPrice_L1 (set at first grid level open)
// No H1-bar-close confirmation in code — real-time tick check (not spec'd confirmation)
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION H — SIGNALGENERATOR.MQH (505L) — SIGNAL DETECTION
# ═══════════════════════════════════════════════════════════════════

## H.1 Signal struct — SK_Signal (Complete)
```mql5
struct SK_Signal {
   bool valid; ENUM_SK_TRADE_DIR direction; SK_SRLevel level;
   SK_ConfidenceResult confidence; double proposedEntry;
   double proposedTP; double proposedLots; datetime signalTime;
   string triggerReason; double rejectionPips;
   bool volumeConfirmed; bool patternConfirmed; bool trendAligned;
};
```

## H.2 Touch Zone Check — Exact Formulas
```mql5
// BUY (support touch): bid <= (levelPrice + BounceDistance × pipSize) AND bid >= levelPrice
// SELL (resistance touch): bid >= (levelPrice - BounceDistance × pipSize) AND bid <= levelPrice
// NOTE: Opposite of older docs! BUY allows price from level UP to level+bounce zone.
//       Meaning: price must be AT or ABOVE support (confirming support held).
```

## H.3 Lot Sizing — AI Confidence Adjustment
```mql5
// AI confidence adjustment (±30% based on confidence 50-100):
if(EnableAILotSizing && confidenceScore >= 50) {
   double confFactor = 1.0 + ((confidenceScore - 70.0) / 100.0) * 0.3;
   confFactor = MathMax(0.7, MathMin(confFactor, 1.3));  // Clamp to 70%-130%
   lotSize *= confFactor;
}
// Trend booster (lot only — AUTH: never TP or grid spacing):
if(EnableTrendBooster && SG_IsTrendAligned(dir)) lotSize *= g_P_TrendBooster;
// Win-streak booster:
if(g_ConsecWins >= 3 && EnableStreakBooster) lotSize *= MathMin(1.0 + (g_ConsecWins-2)*0.05, 1.25);
```

## H.4 FinalConfidence Formula — Exact Production Code
```mql5
double baseConf  = suppLevel.confidenceScore;   // 0-100 from LevelDetector
double mlScore   = ML_ComputeAggregatedScore("BUY");   // -30 to +30
double apiScore  = ExternalAI_GetScoreModifier("BUY", ask, baseConf, mlScore); // -20 to +20
double finalConf = MathMax(0.0, MathMin(100.0, baseConf + mlScore + apiScore));

if(finalConf < g_P_MinConfidence) → BLOCK (fall through, don't return)
else → populate SK_Signal and return true
```

## H.5 Semi-Auto Mode in SignalGenerator_RequestSemiAutoApproval
```mql5
// If SemiAutoMode=false → return true (immediate execution)
// If SemiAutoMode=true:
//   - Populate g_SemiAutoSug with all signal details
//   - Expiry: TimeCurrent() + 300 seconds (5 minutes)
//   - Return false (do NOT execute — wait for Telegram /approve)
```
**CONFLICT vs SafetySystems.mqh:** SafetySystems.mqh uses SS_SEMI_AUTO_EXPIRY_SEC=60s. SignalGenerator uses 300s. Two different expiry values. SafetySystems is the authority (handles the timeout check).

---

# ═══════════════════════════════════════════════════════════════════
# SECTION I — LEVELDETECTOR.MQH (625L) — S/R DETECTION ENGINE
# ═══════════════════════════════════════════════════════════════════

## I.1 6 Scoring Factors — Exact Functions with Output Ranges
```
F1 TouchScore:  touches×5, max 25. 1→5, 2→10, 3→15, 4→20, 5+→25 pts
F2 MTFScore:    1TF→5, 2TF→10, 3TF→15, 4TF→18, 5TF→20 pts
F3 AgeScore:    <1d→5, 1-7d→10, 7-30d→15, 30-48d→12, >48d→8 pts (time-decay!)
F4 DistanceScore: 0-10pip→15, 10-20pip→12, 20-30pip→8, 30-50pip→4, >50pip→0 pts
F5 PatternScore: Hammer/ShootingStar within 20 pips and last 3 H1 bars: 15 pts
                 Engulfing (body > prevBody×1.2): 10 pts; None: 0 pts
F6 VolumeScore: vol≥VolumeThresholdPct%→10, vol≥120%→6, <120%→0 pts
                If EnableVolumeConfirmCheck=false: neutral 5 pts
```
**NOTE:** F1-F6 max = 25+20+15+15+15+10 = 100 pts (already normalised to 0-100 range).

## I.2 Cluster Merge — LD_CLUSTER_PIPS = 20 pips
Levels within 20-pip radius of same direction: merged (weighted average by touch count). TF bitmaps ORed. Earliest firstSeen and latest lastTouched kept.

## I.3 Level Invalidation — Exact Breach Condition
```mql5
// Support breach: strong H1 bar close below level by ≥15 pips
//   condition: (candleBody/candleRange ≥ 0.70) AND ((level - H1_close) / pip ≥ 15)
// Resistance breach: mirror for H1 close above level

// After 3 breaches (LD_INVALIDATION_BREACHES=3): status = LEVEL_INVALID
// After 1-2 breaches: status = LEVEL_WEAK

// Time-decay: 48h without test → confidence × 0.80 (20% confidence decay)
//   If confidence drops below MinConfidenceThreshold → status = LEVEL_WEAK
```

## I.4 Auto-Update Triggers
```
1. Hourly: (TimeCurrent() - g_LD_LastScanTime) >= 3600
2. ATR spike: lastCandleRange >= g_CurrentATR × 1.5
3. Volume spike: bar[1] volume > 10-bar average × 2.0
```

## I.5 Pivot Systems Implemented
```
Classical: PP, R1-R3, S1-S3 (all 6 points added to level pool)
Fibonacci:  PP ± 23.6%, ±38.2%, ±50.0%, ±61.8%, ±78.6% of range (AUTH-07: all 5 levels)
Camarilla: H3, H4, L3, L4 using 1.1/2 and 1.1/4 formulas (H1/H4/D1 only)
```

## I.6 LevelDetector_GetBestSupport/Resistance — Selection Logic
```mql5
// Returns the HIGHEST confidence non-INVALID level of the requested direction
// Iterates all g_SRLevels[], finds max confidenceScore with status != LEVEL_INVALID
// Returns: bool (true=found, false=no valid level), fills outLevel by reference
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION J — SK_STOP_BOT.MQ5 (806L) — MAIN ORCHESTRATION
# ═══════════════════════════════════════════════════════════════════

## J.1 19-Module Include Order (Strict Dependency Chain)
```mql5
// L0 Foundation (must be first)
#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
// L2-L3 Data and Decisions
#include "SK_STOP_BOT_LevelDetector.mqh"
#include "SK_STOP_BOT_SignalGenerator.mqh"
// L4 Execution
#include "SK_STOP_BOT_EntryEngine.mqh"
#include "SK_STOP_BOT_GridEngine.mqh"
#include "SK_STOP_BOT_PendingTrees.mqh"
#include "SK_STOP_BOT_ExitEngine.mqh"
// L5 Safety
#include "SK_STOP_BOT_HedgeManager.mqh"
#include "SK_STOP_BOT_SafetySystems.mqh"
// L7 Presentation
#include "SK_STOP_BOT_Dashboard.mqh"
#include "SK_STOP_BOT_Telegram.mqh"
// Sprint 9: Infrastructure
#include "SK_STOP_BOT_NewsCalendar.mqh"
#include "SK_STOP_BOT_AdaptiveLearning.mqh"
#include "SK_STOP_BOT_ExportEngine.mqh"
#include "SK_STOP_BOT_WebSocket.mqh"
// Sprint 10: AI/ML Brain
#include "SK_STOP_BOT_MLEngine.mqh"
#include "SK_STOP_BOT_ExternalAI.mqh"
#include "SK_STOP_BOT_AnalysisEngine.mqh"
```

## J.2 OnInit() — 23-Step Initialization Order
```
Step  1: Logger (Log_Init — MUST be first)
Step  2: Update Engine (UE_FindLatestPatch + UE_LoadPatch)
Step  3: Parameters (Params_InitEffective + Params_ValidateOnInit)
Step  4: Entry Engine (g_PipSize set here — AUTH-10)
Step  5: Level Detector (LevelDetector_Init + ForceRefresh)
Step  6: Signal Generator
Step  7: Grid Engine (ATR + EMA baseline)
Step  8: Pending Trees
Step  9: Exit Engine (seeds peak-price cache)
Step 10: Hedge Manager
Step 11: Safety Systems (restores CB from file)
Step 12: Dashboard (13 chart panels)
Step 13: Telegram (sends T50 startup)
Step 14: NewsCalendar (WebRequest check + live fetch; skipped if UseNewsFilter=false)
Step 15: ExportEngine
Step 16: WebSocket
Step 17: AdaptiveLearning (load state JSON; skipped if EnableAdaptiveLearning=false)
Step 18: MLEngine (ML_InitAllModels — always runs, never returns false)
Step 19: ExternalAI
Step 20: AnalysisEngine
Step 21: EventSetTimer(1)
Step 22: SK_PlaceInitialTrees (only if ManualSupport AND ManualResistance both > 0)
Step 23: UE_PrintRegistry + g_InitComplete = true
```

## J.3 OnTick() — 13-Step Execution Chain
```
Step  1: Guard checks (g_InitComplete + CB fast-exit)
Step  2: EE_SyncPositions() — must run before any module reading g_Positions[]
Step  3: EntryEngine_UpdateEquityTracker()
Step  4: LevelDetector_OnTick()
Step  5: New-bar subtasks (LevelDetector_OnNewBar, GridEngine_UpdateATR/EMAs,
                           PendingTrees_OnNewBar, EntryEngine_CheckStreakPause,
                           AdaptiveLearning_OnNewBar, ML_OnNewBar)
Step  6: SK_CheckDailyReset()
Step  7: PendingTrees_OnTick()
Step  8: SafetySystems_OnTick() + news block sync (g_NewsBlockActive)
Step  9: ExitEngine_OnTick() — TP + breakeven
Step 10: HedgeManager_OnTick() — breakthrough + shadow + micro
Step 11: GridEngine_OnTick() — adverse move + grid placement
Step 12: Signal entry (ML veto/delay guard → SignalGenerator_Evaluate → EntryEngine_ExecuteSignal)
Step 13: Dashboard_Update() + WebSocket_OnTick()
```

## J.4 ML Veto Guard in OnTick() — Exact Logic
```mql5
bool mlVeto  = EnableMLEngine && ML_IsVetoActive();
bool mlDelay = EnableMLEngine && ML03_IsDelayActive();

// Only evaluate new signals if:
// (a) ML not blocking via veto or delay
// (b) No positions open OR state is INIT/IDLE/SIGNAL_DETECT
if(!mlVeto && !mlDelay &&
   (g_PositionCount == 0 ||
    (g_State == S0_INIT || g_State == S1_IDLE || g_State == S2_SIGNAL_DETECT))) {
   SK_Signal sig;
   if(SignalGenerator_Evaluate(sig)) EntryEngine_ExecuteSignal(sig);
}
```

## J.5 OnTimer() — 7 Periodic Tasks
```
Telegram_OnTimer()         — command polling (internal throttle)
NewsCalendar_OnTimer()     — calendar refresh when NewsRefreshIntervalMin elapsed
ExportEngine_OnTimer()     — equity CSV sample + daily cycle check
WebSocket_OnTimer()        — heartbeat + queue rotation
AnalysisEngine_OnTimer()   — state machine + scheduled T10.2 reports
ML veto notification       — edge-detect: sends Telegram once per veto activation
AdaptiveLearning_Save()    — every 15 minutes (900 seconds), periodic state backup
```

## J.6 OnTradeTransaction() — Deal Processing
```
Filter: TRADE_TRANSACTION_DEAL_ADD only
Magic guard: accepts MagicNumber (grid) OR MagicNumber + HM_HEDGE_MAGIC_OFFSET (hedge)
DEAL_ENTRY_IN  → PendingTrees_OnFill(orderTicket, fillPrice, lots)
DEAL_ENTRY_OUT → ExportEngine_OnDealClose(...) + AdaptiveLearning_OnPositionClose(...)
```

## J.7 OnChartEvent() — Dashboard Interactions
```
CHARTEVENT_OBJECT_CLICK:
  "SK_CB_RESUME"  → display message (resume requires Telegram /cb_resume <code>)
  "SK_SA_APPROVE" → SS_SemiAuto_Approve() + Dashboard_Update()
  "SK_SA_REJECT"  → SS_SemiAuto_Reject() + Dashboard_Update()

CHARTEVENT_KEYDOWN:
  D (68) → Dashboard_SetGlassMode toggle
  R (82) → LevelDetector_ForceRefresh()
  P (80) → LevelDetector_PrintSummary()
  A (65) → AE_RequestAnalysis() (full T10.2 report)
  Q (81) → AE_RequestQuick() (quick T10.1 snapshot)
```

## J.8 OnDeinit() — Reverse-Layer Shutdown Order
```
EventKillTimer()
Telegram_Deinit()     — sends "EA stopped" notification first
Dashboard_Destroy()   — removes all 13 chart panel objects
AnalysisEngine_Deinit()
ML_Deinit()           — releases ONNX handles
AdaptiveLearning_Deinit() — saves adaptive_state_{symbol}.json
ExportEngine_OnDeinit()   — final equity sample + optional daily summary
WebSocket_Deinit()    — system shutdown message to queue file
Log_Close()           — ALWAYS LAST — records all deactivation log lines
```

---

# ═══════════════════════════════════════════════════════════════════
# SECTION K — CRITICAL CONFLICTS FOUND IN CODE vs SPECS
# ═══════════════════════════════════════════════════════════════════

| ID | Module | Spec Says | Code Does | Resolution |
|---|---|---|---|---|
| CFC-01 | EntryEngine | Loss streak pause = 30 min (1800s) | 3600s (1 hour) | Code wins — higher safeguard |
| CFC-02 | SafetySystems | NoLossReversalPercent=25% | SS_NOLOSS_LOCK_PCT=0.50 (50%) | Conflict — developer must pick one |
| CFC-03 | SignalGenerator | Semi-Auto expiry = 60s | 300s (5 min) | SafetySystems.mqh wins (60s) — it owns the timeout check |
| CFC-04 | Circuit Breaker | Loss streak 5 = CB trigger | 5=pause, 10=CB trigger | Code is more refined — 10 is CB |
| CFC-05 | B6 Category | Claude AI spec: B6=External AI | Code: B6=News Filter | Code wins — implementation is final |
| CFC-06 | B7 Category | Spec: separate category | Code: B7=Adaptive+SemiAutoMode | Code wins |
| CFC-07 | HedgeManager | Breakthrough requires H1 close confirmation | Code checks every tick (no bar-close) | Code is more responsive — note the difference |
| CFC-08 | LevelDetector | F3 age 7-30d = 15 pts (peak for recent) | Code: SAME — confirmed | No conflict |
| CFC-09 | Param count | Spec B1=15 params | Code B1=12 params | Code wins — 3 moved to B8 |
| CFC-10 | Update Engine | Not in any spec | Code: patch injection system | NEW FEATURE — document for production |

---

*Batch 19 complete. Total files fully read: 108 of 147 (10 files this batch).*
*Remaining: 39 files.*
*10 MQL5 source modules are ACTUAL PRODUCTION CODE — Sprint 10 build, version 5.0.0.*
*These are the authoritative implementation reference that overrides all spec documents where conflicts exist.*
*Next: Remaining 10 MQL5 modules (AdaptiveLearning, AnalysisEngine, Dashboard, ExportEngine, ExternalAI, MLEngine, NewsCalendar, PendingTrees, Telegram, WebSocket), then Merged Foundation files.*
