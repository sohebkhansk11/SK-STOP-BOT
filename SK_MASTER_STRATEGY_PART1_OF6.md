# ████████████████████████████████████████████████████████████████████████
# SK STOP BOT — COMPLETE MASTER STRATEGY & DEVELOPMENT DOCUMENT
# S/R Grid Trading Expert Advisor v5.0 — Full System Bible
# ████████████████████████████████████████████████████████████████████████
#
# DOCUMENT: PART 1 of 6
# COVERS: Project Identity | Authority Hierarchy | Core Strategy Deep Dive |
#         Entry Logic Forensics | Grid Mechanics | Exit Engine | Hedge System |
#         No-Loss Booking | Trailing Stop | Breakeven Mechanics
#
# SOURCE: 147 files read 100% across 21 batches | 5,539 lines MQL5 code verified
# AUTHORITY: MQL5 Code > Claude AI Gap Closure > Perplexity > Foundation
# COMPILED: May 14, 2026 | Status: PRODUCTION-READY SPECIFICATION
# ████████████████████████████████████████████████████████████████████████

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║              SECTION 1 — PROJECT IDENTITY & VERSION CONTROL             ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

1.1 PRODUCT IDENTIFICATION
══════════════════════════

  EA Display Name:      SK STOP BOT
  EA Technical Name:    S/R Grid Trading Expert Advisor
  MQL5 Version:         v5.0.0
  Build Number:         20260419  (SK_EA_BUILD = 20260419)
  Specification Version: v3.0 (documentation track)
  Development Platform:  MetaTrader 5 (MT5) ONLY — zero MQL4 syntax permitted
  Language:             MQL5
  Author:               Soheb K.

  Code constants confirmed in SK_STOP_BOT_Core.mqh:
    #define SK_EA_NAME    "SK STOP BOT"
    #define SK_EA_VERSION "5.0.0"
    #define SK_EA_BUILD   20260419

1.2 STRATEGY CORE CONCEPT
══════════════════════════

  Primary Strategy:  Support & Resistance Bounce → Grid Expansion → Hedge/Recovery
  Execution Flow:    Detect S/R Level → Wait for Bounce Confirmation → Open L1 Entry
                     → If price continues against: Add Grid Levels → Activate Hedge
                     → Recover via Micro Hedge, Breakeven, No-Loss Auto-Booking

  Primary Instrument: XAUUSD (Gold) — optimised for gold volatility characteristics
  Secondary Targets:  EURUSD, GBPUSD, USDJPY and other major forex pairs
  Timeframe Logic:    Multi-TF analysis (M15/M30/H1/H4/D1). Primary execution: H1

1.3 SYSTEM SCALE
═════════════════

  Total Parameters:        104 input parameters (B1 through B9 + B7-EXT)
  Total Runtime Variables: 38 global state variables + 14 g_P_* effective cache vars
  Total Events:            27 canonical trading events (E001–E027)
  Total Components:        8 (P001, P002, P003, P004, P007, P008 + 2 internal)
  Total Patterns:          40 (26 candlestick + 14 chart patterns)
  Total Dashboard Panels:  13 (confirmed AUTH-03)
  Total Telegram Commands: 70 (confirmed AUTH-04)
  Total Telegram Templates:51 (confirmed AUTH-05)
  Total Enums (MQL5):      13 confirmed in Core.mqh
  Total Structs (MQL5):    9 confirmed in Core.mqh
  Total Source Files:      14 MQL5 files (1 main + 13 includes)
  Features Indexed:        521 (Section 7 feature registry A1–A13)
  Analysis Calculations:   1,247 per full analysis cycle
  Data Points:             2,845 candles across all timeframes

1.4 BUDGET & TIMELINE
══════════════════════

  Development Budget:   $25,000 – $35,000 USD

  Detailed Budget Breakdown (from Design Prospectus):
  ┌──────────────────────────────┬──────────┐
  │ Component                    │ Budget   │
  ├──────────────────────────────┼──────────┤
  │ Core EA Development          │ $12,000  │
  │ Dashboard UI/UX              │  $5,000  │
  │ WebSocket Server             │  $4,000  │
  │ Telegram Bot                 │  $2,500  │
  │ AI/Pattern Engine            │  $4,500  │
  │ Testing & QA                 │  $3,000  │
  │ Documentation                │  $2,000  │
  │ Contingency                  │  $2,000  │
  ├──────────────────────────────┼──────────┤
  │ TOTAL                        │ $35,000  │
  └──────────────────────────────┴──────────┘

  Development Timeline: 12 weeks (84 working days)
  Timeline Evolution (historical):
    Original estimate:   13 weeks (first Perplexity session)
    After corrections:   15 weeks (+trendline/EMA spec additions)
    After patterns:      17 weeks (+4 pattern detection weeks)
    After dashboard/EOD: 20-26 weeks (expanded scope)
    Design Prospectus:   12 weeks, $25K-$35K
    Claude AI Final:     12 weeks (authoritative)

1.5 OPERATING MODES
═════════════════════

  Four distinct operating modes (Foundation Part 01 + Merged-04):

  MODE 1 — MANUAL MODE
  ──────────────────────
    User explicitly sets ManualSupport and ManualResistance
    EA uses these exact prices as S/R levels — no auto-detection
    Confidence score hardcoded to 80 (SignalGenerator.mqh confirmed)
    Trigger: ManualSupport > 0 OR ManualResistance > 0
    Use case: Experienced traders who identify levels manually

  MODE 2 — AUTO MODE
  ───────────────────
    AI-driven S/R detection across 5 timeframes
    LevelDetector scans M15/M30/H1/H4/D1 simultaneously
    Confidence score calculated via 6-factor scoring (0-100)
    Trading executes autonomously when confidence >= MinConfidenceThreshold
    Use case: Fully automated operation, no manual intervention

  MODE 3 — SEMI-AUTO MODE
  ────────────────────────
    AI generates trade signals but executes NOTHING until user approval
    SemiAutoMode = true in B7 parameters
    Workflow:
      1. AI detects signal → creates SK_SemiAutoSuggestion struct
      2. Sends Telegram T27 with inline /approve /reject /skip buttons
      3. Dashboard shows confirmation popup with countdown timer
      4. User responds within SemiAutoConfirmTimeoutSec (300s = 5 minutes)
      5. /approve → executes trade via normal MQL5 path
      6. /reject → discards signal, logs reason
      7. /skip   → skips this signal, re-evaluates on next tick
      8. EXPIRE  → auto-discarded after timeout (logged)
    Use case: Traders who want AI analysis but human execution control

  MODE 4 — DEMO/SIMULATION MODE
  ───────────────────────────────
    Virtual paper trading — positions tracked in arrays, NOT sent to broker
    All dashboard, Telegram, voice alerts fire normally (full feature set)
    Performance metrics tracked separately (Demo Stats vs Live Stats)
    Switch with: /setdemo → Demo | /setlive → Live
    DemoState persists in DemoState.bin file
    DemoAccount struct tracks: virtual balance, virtual positions, virtual P&L
    Use case: Testing parameter changes without real money risk

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║              SECTION 2 — AUTHORITY HIERARCHY & CONFLICT RULES           ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

2.1 DOCUMENT AUTHORITY TIERS
══════════════════════════════

  TIER 1 (HIGHEST AUTHORITY) — MQL5 Production Code
  ────────────────────────────────────────────────────
    Files: SK_STOP_BOT.mq5, SK_STOP_BOT_Parameters.mqh, SK_STOP_BOT_Core.mqh,
           SK_STOP_BOT_EntryEngine.mqh, SK_STOP_BOT_GridEngine.mqh,
           SK_STOP_BOT_ExitEngine.mqh, SK_STOP_BOT_SafetySystems.mqh,
           SK_STOP_BOT_HedgeManager.mqh, SK_STOP_BOT_SignalGenerator.mqh,
           SK_STOP_BOT_LevelDetector.mqh, SK_STOP_BOT_AdaptiveLearning.mqh,
           SK_STOP_BOT_AnalysisEngine.mqh, SK_STOP_BOT_Dashboard.mqh,
           SK_STOP_BOT_Telegram.mqh, SK_STOP_BOT_ExportEngine.mqh,
           SK_STOP_BOT_ExternalAI.mqh, SK_STOP_BOT_MLEngine.mqh,
           SK_STOP_BOT_NewsCalendar.mqh, SK_STOP_BOT_PendingTrees.mqh,
           SK_STOP_BOT_WebSocket.mqh
    Rule:  Code beats documentation on every conflict. Always. No exceptions.

  TIER 2 — Claude AI 11-Part Gap Closure Series (Parts 1–11)
  ────────────────────────────────────────────────────────────
    Files: SK_EA_PART01 through SK_EA_PART11 (gap closure documents)
    Rule:  Supersedes Perplexity, Foundation Parts, and prepare_strategic_plan.md

  TIER 3 — Perplexity 8-Part Gap Closure Series (Parts 1–8)
  ────────────────────────────────────────────────────────────
    Files: SK_EA_Part1 through SK_EA_Part8C (Perplexity gap closure)
    Rule:  Valid where not contradicted by Code or Claude AI

  TIER 4 — MERGED Foundation Files (Merged-01 through Merged-04)
  ───────────────────────────────────────────────────────────────
    Files: PART-FOUNDATION-01 through 08B (original Perplexity sessions)
    Rule:  Historical baseline; superseded by gap closure on all resolved items

  TIER 5 (LOWEST) — Original Strategy Documents
  ───────────────────────────────────────────────
    Files: Strategy.txt, Updated_Strategic_Plan.txt, prepare_strategic_plan.md
    Rule:  Historical intent only; all conflicts resolved by higher tiers

2.2 IMMUTABLE AUTHORITY RULES (AUTH-01 to AUTH-12)
════════════════════════════════════════════════════

  ┌──────┬────────────────────────────────────────────────────────────────┐
  │ ID   │ Rule                                                           │
  ├──────┼────────────────────────────────────────────────────────────────┤
  │AUTH-01│ Higher tier document always wins on any conflict               │
  │AUTH-02│ MaxGridLevels = 20 maximum, default 8. "30" was a plan draft. │
  │AUTH-03│ Dashboard panels = 13. Never 9, 10, or 12.                    │
  │AUTH-04│ Telegram commands = 70 total. Never 64, 76, or 91.            │
  │AUTH-05│ Telegram templates = 51 total. Never 30, 34, or 48.           │
  │AUTH-06│ Candlestick patterns = 26. (11 single + 8 double + 7 triple)  │
  │AUTH-07│ Chart patterns = 14. (8 reversal + 6 continuation)            │
  │AUTH-08│ ML is advisory score ONLY. NEVER executes trades autonomously. │
  │AUTH-09│ Architecture = 8 layers. 5-layer is RETIRED permanently.      │
  │AUTH-10│ All price formulas use pipSize. NEVER _Point directly.        │
  │AUTH-11│ Feature count = 521 canonical (Section 7 A1–A13 registry).   │
  │AUTH-12│ Events = E001–E027 (27 canonical). Perplexity 25-event RETIRED│
  └──────┴────────────────────────────────────────────────────────────────┘

2.3 CRITICAL "NEVER VIOLATE" RULES (18 Rules)
══════════════════════════════════════════════

  RULE-01: NEVER use _Point directly. Always declare:
           double pipSize = (_Digits==5 || _Digits==3) ? _Point*10 : _Point;
           Initialize in OnInit() BEFORE any trading logic.

  RULE-02: NEVER use MQL4 constants or functions:
           Forbidden: OP_BUY, OP_SELL, OP_BUYSTOP, OP_SELLSTOP, OP_BUYLIMIT, OP_SELLLIMIT
           Forbidden: OrderSelect(), OrderProfit(), OrderLots(), OrderOpenPrice()
           Forbidden: OrderMagicNumber(), ArrowColor: field
           MQL5 replacements: ORDER_TYPE_BUY, PositionSelectByTicket(),
           PositionGetDouble(POSITION_PROFIT), POSITION_VOLUME, etc.

  RULE-03: NEVER apply TrendBoosterMultiplier to TP, GridSpacing, or any
           parameter except LOT SIZE ONLY. This is a hard architectural rule.

  RULE-04: NEVER force-close positions in FC_FREEZE state.
           FC_FREEZE only blocks new entries. Existing positions untouched.

  RULE-05: NEVER log, Telegram, or export EmailPassword or API keys.
           These are stored in B5-014 and B6-004/005/006. Never include in
           any log message, export file, Telegram notification, or GlobalVariable.

  RULE-06: NEVER declare ATRPeriod more than once.
           Single declaration in B2. Duplicate input declaration = compile error.

  RULE-07: NEVER reference P003/P004 as limit trees.
           P003 = Pending Order Monitoring System (line 428 in Merged-01)
           P004 = Dashboard Integration for Pending Orders (line 501)
           Buy Limit Tree = P007. Sell Limit Tree = P008.

  RULE-08: NEVER evaluate FC_FORCE_CLOSE conditions before the 30-second
           FC_DERISK timer has fully elapsed (SS_FC_FORCE_DELAY_SEC = 30).

  RULE-09: BUY entries always use Ask price. SELL entries always use Bid.
           EntryEngine.mqh: request.price = (dir==DIR_BUY) ? ask : bid;

  RULE-10: Always use MinTouchesRequired. NEVER MinTouchCount (undeclared).

  RULE-11: BrokerCommission parameter ID = B3-006 (not B3-016 — old error).

  RULE-12: External AI API failure → score = 0 (neutral). Trading NEVER halted.

  RULE-13: ML ONNX model missing/error → score = 0 (neutral). Trading NEVER halted.

  RULE-14: Strategy logic reads g_P_* effective cache, NEVER raw input parameters.
           This is what enables the adaptive engine and patch system to work.

  RULE-15: Hedge breakthrough = tick-by-tick check (NOT H1-bar-close).
           HedgeManager.mqh uses OnTick() level checking, not OnNewBar().

  RULE-16: WebSocket in v5.0 = file-polling ONLY (ws_tick.json, ws_events.json,
           ws_queue.json). Real TCP server on port 8765 = future work.

  RULE-17: Export CSV = 23 columns (code). Not 18 columns (Claude AI spec).
           Code is authoritative. See Section 14 for full column list.

  RULE-18: Loss streak pause per EntryEngine.mqh code = 3600 seconds (1 hour).
           Specification documents say 1800 seconds (30 min). CODE WINS = 1 hour.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║              SECTION 3 — 8-LAYER ARCHITECTURE (COMPLETE)               ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

3.1 LAYER DIAGRAM
══════════════════

  ╔════════════════════════════════════════════════════════════════════════╗
  ║  LAYER 8 — PRESENTATION & COMMUNICATION                              ║
  ║  DashboardEngine | TelegramBot | VoiceAlertEngine                    ║
  ║  WebSocketServer | ChartDrawingEngine                                ║
  ╠════════════════════════════════════════════════════════════════════════╣
  ║  LAYER 7 — REPORTING & ANALYTICS                                     ║
  ║  AnalysisEngine (Templates 10.1–10.9 + F.3) | PerformanceTracker    ║
  ║  HistoryManager | ExportEngine | DailySummaryGenerator               ║
  ╠════════════════════════════════════════════════════════════════════════╣
  ║  LAYER 6 — BUSINESS LOGIC: RECOVERY                                  ║
  ║  HedgeManager | ShadowHedgeTracker | MicroHedgeRecovery              ║
  ║  BreakevenEngine | TrailingStopEngine | TimeBasedExitEngine           ║
  ╠════════════════════════════════════════════════════════════════════════╣
  ║  LAYER 5 — BUSINESS LOGIC: SAFETY                                    ║
  ║  EquityProtectionSystem | DailyLossGuard | SpreadMonitor             ║
  ║  MarginLevelMonitor | CircuitBreakerSystem | EmergencyStopEngine     ║
  ║  PositionCorrelationTracker                                           ║
  ╠════════════════════════════════════════════════════════════════════════╣
  ║  LAYER 4 — BUSINESS LOGIC: EXECUTION                                 ║
  ║  GridEngine | PendingOrderManager | LotSizingEngine                  ║
  ║  PositionManager | OrderRouter | MagicNumberRegistry                  ║
  ╠════════════════════════════════════════════════════════════════════════╣
  ║  LAYER 3 — DECISION ENGINE                                           ║
  ║  SignalGenerator | ConfidenceScorer | PatternDetector | TrendAnalyzer║
  ║  NewsEventFilter | ConfluentZoneDetector | ScenarioSimulator          ║
  ║  AdaptiveLotCalculator | MarketRegimeDetector | VolatilityPredictor  ║
  ╠════════════════════════════════════════════════════════════════════════╣
  ║  LAYER 2 — DATA MANAGEMENT                                           ║
  ║  LevelDetector | TrendlineDetector | PivotCalculator                 ║
  ║  FibonacciEngine | VolumeAnalyzer | ATRCalculator | EMACalculator    ║
  ║  EconomicCalendarFetcher | TickDataStore | BarDataCache               ║
  ╠════════════════════════════════════════════════════════════════════════╣
  ║  LAYER 1 — MT5 FOUNDATION                                            ║
  ║  TickProcessor (OnTick) | BarProcessor (OnNewBar)                    ║
  ║  InitializationManager (OnInit) | DestroyManager (OnDeinit)          ║
  ║  TradeEventHandler (OnTradeTransaction)                               ║
  ║  TimerManager (OnTimer 500ms) | PersistenceLayer (GV + FileIO)       ║
  ╚════════════════════════════════════════════════════════════════════════╝

3.2 ONTICK() EXECUTION ORDER (13-Step Confirmed — SK_STOP_BOT.mq5)
═════════════════════════════════════════════════════════════════════

  Step 01: UpdateFloatingPL() — update all floating P&L from current Bid
  Step 02: SpreadMonitor_Check() — if spread > MaxSpread → set SpreadBlocked
  Step 03: EquityProtection_CheckAndRespond() — check 4-level equity system
  Step 04: EE_SyncPositions() — rebuild g_Positions[] from MT5
  Step 05: ExitEngine_ApplyCacheToPositions() — restore peakFavorable + beActive
  Step 06: ExitEngine_CheckAllTPs() — close any TP-hit positions
  Step 07: ExitEngine_ApplyCacheToPositions() (again — after TP closes shifted array)
  Step 08: ExitEngine_CheckAllBreakevens() — update peaks, fire BE SL if threshold
  Step 09: ExitEngine_SaveCacheFromPositions() — persist updated state
  Step 10: HedgeManager_CheckBreakthrough() — tick-by-tick breakthrough detection
  Step 11: HedgeManager_CheckShadowConvert() — shadow hedge virtual P&L update
  Step 12: SignalEngine_CheckAndFire() — run full signal check (gates + confidence)
  Step 13: GridEngine_CheckNextLevel() — check if next grid level should trigger

  IMPORTANT: Dashboard update is on timer (not OnTick) to prevent lag.

3.3 ONTIMER() DISPATCH TABLE (500ms interval — Confirmed TimerManager.mqh)
════════════════════════════════════════════════════════════════════════════

  Every 500ms:    Spread normalization check (3-tick counter)
                  Tick-frequency checks (price velocity, etc.)

  Every 5s:       EquityProtection_Check() (L1-L4 thresholds)
                  DailyLossGuard_Check()

  Every 10s:      TelegramBot_Poll() — getUpdates from Telegram API

  Every 30s:      Dashboard_Update() — all 13 panels refreshed
                  WebSocket_WriteFiles() — update ws_*.json polling files

  Every 60s:      NewsEngine_CheckActiveBlock() — evaluate news events

  Every 3600s:    AdaptiveLearningEngine_RunCycle() — G3.01–G3.09 review

  KEY RULE: NEVER run expensive operations on every 500ms call.
            Use internal counters (g_TimerCallCount % N == 0) for sub-intervals.

3.4 ONINIT() 25-STEP SEQUENCE (Confirmed from SK_STOP_BOT.mq5)
═══════════════════════════════════════════════════════════════

  Step 01: TERMINAL_TRADE_ALLOWED check — if false, abort with error
  Step 02: SYMBOL_TRADE_MODE check — if not full, warn user
  Step 03: Initialize g_PipSize, g_TickValue, g_ContractSize (computed globals)
  Step 04: Params_ValidateOnInit() — 6 validation rules (see Section 8.1.8)
  Step 05: Indicators_Init() — attach ATR, EMA handles (iATR, iMA × 4)
  Step 06: LevelDetector_Init() — zero SR level registry
  Step 07: GridEngine_Init() — zero grid sessions, calculate MagicNumber
  Step 08: HedgeManager_Init() — restore hedge state from existing positions
  Step 09: PendingTrees_Init() — attach to existing pending orders
  Step 10: PerformanceTracker_Init() — load history file if exists
  Step 11: Dashboard_Init() — create all chart objects (or HTML elements)
  Step 12: TelegramBot_Init() — verify token/chatID, send startup T51
  Step 13: WebSocket_Init() — create ws_*.json files (or TCP server)
  Step 14: VoiceAlert_Init() — test SAPI availability, fallback to WAV
  Step 15: PatchEngine_Init() — scan patches folder, load highest build patch
  Step 16: UpdateEngine_RegisterModules() — register all 20 modules
  Step 17: AdaptiveLearning_LoadState() — read adaptive_state_{SYMBOL}.json
  Step 18: Level_LoadAutoOrManual() — either scan auto or set manual levels
  Step 19: NewsCalendar_Fetch() — fetch economic calendar (with WebRequest)
  Step 20: ExportEngine_Init() — create export folder structure
  Step 21: SetDailyOpenBalance() — record starting balance for daily tracking
  Step 22: SK_SetState(S1_IDLE) — transition to operational
  Step 23: EventSetTimer(1) — start 1-second timer (dispatches 500ms internally)
  Step 24: PatchEngine_PrintRegistry() — log all modules + patch status
  Step 25: Log_Add(LOG_INFO, "✅ SK STOP BOT v5.0.0 initialized successfully")

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║              SECTION 4 — CORE TRADING STRATEGY (FULL FORENSIC DETAIL)  ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

4.1 SUPPORT/RESISTANCE BOUNCE — COMPLETE ENTRY MECHANISM
══════════════════════════════════════════════════════════

4.1.1 BUY ENTRY — EVENT E001 (Support Bounce)
───────────────────────────────────────────────

  Conceptual Flow:
  1. Price approaches a known support level
  2. Price touches or briefly pierces the support (see Touch Type classification)
  3. Price rejects and rises by BounceDistance pips (default 30 pips)
  4. Candlestick patterns confirm rejection (optional but adds confidence)
  5. Volume spikes above VolumeThresholdPercent (default 150% of 50-bar avg)
  6. All 9 safety gates pass (EE_SafetyGateCheck)
  7. Confidence score >= MinConfidenceThreshold (default 70)
  8. BUY market order opens at L1

  Touch Zone Geometry (SignalGenerator.mqh code-exact):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  Support Level: 1.0950  |  BounceDistance: 30 pips                 │
  │                                                                     │
  │  Touch Zone: 1.0950 ─────────────────────────── 1.0980             │
  │  (Valid if:  bid >= ManualSupport AND                               │
  │              bid <= ManualSupport + BounceDistance × pipSize)       │
  │                                                                     │
  │  1.0952 → distance 2 pips  < 30 pips  → VALID TOUCH ✓             │
  │  1.0975 → distance 25 pips < 30 pips  → VALID TOUCH ✓             │
  │  1.0985 → distance 35 pips > 30 pips  → INVALID ✗                 │
  └─────────────────────────────────────────────────────────────────────┘

  Rejection Measurement (SignalGenerator.mqh — M15 bars):
    BUY rejection = (levelPrice - lowestLow_last5M15bars) / pipSize
    Volume check:  on M15 bars (NOT H1) vs 50-bar average

  MQL5 Order Execution (EntryEngine.mqh — code-exact):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  MqlTradeRequest request = {};                                      │
  │  MqlTradeResult  result  = {};                                      │
  │  request.action    = TRADE_ACTION_DEAL;                             │
  │  request.symbol    = _Symbol;                                       │
  │  request.volume    = lots;      // After all scaling and gates      │
  │  request.type      = ORDER_TYPE_BUY;   // NOT OP_BUY               │
  │  request.price     = SymbolInfoDouble(_Symbol, SYMBOL_ASK);        │
  │  request.sl        = 0.0;       // NO hard SL — EA-managed safety  │
  │  request.tp        = NormalizeDouble(tp, _Digits);                  │
  │  request.deviation = MaxSlippage;                                   │
  │  request.magic     = MagicNumber;                                   │
  │  request.comment   = "SKBOT_BUYL1";                                │
  └─────────────────────────────────────────────────────────────────────┘

  Retry Logic (3 attempts, 500ms between):
    const int  EE_MAX_RETRY    = 3
    const int  EE_RETRY_DELAY  = 500 ms
    Price refreshed on EVERY retry attempt (no stale price submission)

  Signal Cooldown (SG_COOLDOWN_SECONDS = 60):
    After any signal fires (regardless of trade outcome), same-direction
    signals blocked for 60 seconds. Cross-direction signals unaffected.

4.1.2 SELL ENTRY — EVENT E003 (Resistance Rejection)
──────────────────────────────────────────────────────

  Mirror of BUY but for resistance:
    Touch Zone: bid <= ManualResistance AND bid >= ManualResistance - BounceDistance × pipSize
    Order type: ORDER_TYPE_SELL
    Price:      SymbolInfoDouble(_Symbol, SYMBOL_BID)  ← NOT Ask
    Comment:    "SKBOT_SELLL1"
    TP:         entryPrice - TakeProfit × pipSize

  Rejection Measurement:
    SELL rejection = (highestHigh_last5M15bars - levelPrice) / pipSize
    Must be >= BounceDistance for strong rejection

4.1.3 TOUCH TYPE CLASSIFICATION (Section 10.1 — New System)
─────────────────────────────────────────────────────────────

  LevelDetector classifies every S/R touch into 4 types:

  ┌─────────────┬──────────────────────────────────────┬──────────┬──────────┐
  │ Touch Type  │ Definition                           │ Success  │ Strength │
  ├─────────────┼──────────────────────────────────────┼──────────┼──────────┤
  │ PRECISE     │ Reaches within 2 pips, holds         │  100%    │ +25 pts  │
  │ NEAR MISS   │ Within 5 pips but doesn't touch      │   85%    │ +15 pts  │
  │ PIERCE      │ Briefly 1–5 pips through, reverses   │  100%    │ +20 pts  │
  │ BREAK       │ Closes >15 pips through (strong body)│    0%    │ 3-breach │
  └─────────────┴──────────────────────────────────────┴──────────┴──────────┘

  KEY INSIGHT: PIERCE touches (temporary spike through level then reversal)
  count as 100% successful — actually stronger confirmation than clean touches.
  Only BREAK touches fail the level (trigger breach counter).

  Implication: BounceDistance validation detects all three passing types.
  PRECISE touch is optimal for highest-quality entry scoring.

4.1.4 TREND ALIGNMENT EXACT FORMULA (SignalGenerator.mqh)
───────────────────────────────────────────────────────────

  EMA calculation timeframe: ALWAYS H1 regardless of chart timeframe.
  If EMA calculation fails (INVALID_HANDLE) → returns true (neutral, don't block).

  BUY aligned  = (EMA9_H1 > EMA34_H1) AND (Bid > EMA200_H1)
  SELL aligned = (EMA9_H1 < EMA34_H1) AND (Bid < EMA200_H1)

  Counter-trend trades: lot × 0.80 (20% reduction from base)
  Trend-aligned with TrendBooster: lot × TrendBoosterMultiplier (default 1.25)

4.1.5 CONFIDENCE-BASED LOT ADJUSTMENT (Signal Generator — Exact)
──────────────────────────────────────────────────────────────────

  When EnableAILotSizing = true AND confidenceScore >= 50:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  confFactor = 1.0 + ((confidenceScore - 70.0) / 100.0) × 0.3      │
  │  confFactor = clamp(confFactor, 0.7, 1.3)                          │
  │  lotSize    = lotSize × confFactor                                  │
  │                                                                     │
  │  At confidence 70:  factor = 1.00 (no change)                      │
  │  At confidence 85:  factor = 1.045 (+4.5%)                         │
  │  At confidence 100: factor = 1.30  (+30%)                          │
  │  At confidence 50:  factor = 0.94  (−6%)                           │
  │  At confidence 40:  factor = 0.70  (−30%, floored)                 │
  └─────────────────────────────────────────────────────────────────────┘

  Win streak booster (exact formula from SignalGenerator.mqh):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  if(g_ConsecWins >= 3 AND EnableStreakBooster):                     │
  │    multiplier = 1.0 + (g_ConsecWins - 2) × 0.05                   │
  │    multiplier = min(multiplier, 1.25)   // cap at 1.25×            │
  │    lotSize = lotSize × multiplier                                   │
  │                                                                     │
  │  At 3 consecutive wins: ×1.05 (+5%)                                │
  │  At 4 consecutive wins: ×1.10 (+10%)                               │
  │  At 5 consecutive wins: ×1.15 (+15%)                               │
  │  At 6+ consecutive wins: ×1.25 (capped at +25%)                    │
  └─────────────────────────────────────────────────────────────────────┘

4.2 GRID EXPANSION SYSTEM — COMPLETE MECHANICS
═══════════════════════════════════════════════

4.2.1 GRID TRIGGER LOGIC
──────────────────────────

  BUY Grid (adverse move = price FALLS):
    L2 triggers when: Bid <= lastEntry - effectiveSpacing × pipSize
    Each subsequent level: same formula from previous level's entry

  SELL Grid (adverse move = price RISES):
    L2 triggers when: Bid >= lastEntry + effectiveSpacing × pipSize
    Each subsequent level: same formula from previous level's entry

  Sequential requirement: nextLevel MUST equal currentLevels + 1
  Cannot skip grid levels — must be filled sequentially.
  GE_IsGridTrigger() verifies this before any placement.

4.2.2 ATR DYNAMIC GRID SPACING — COMPLETE FORMULA
───────────────────────────────────────────────────

  ATR Grid Mode (when ATRGridFactor > 0):
    effectiveSpacing = ATR(14) × ATRGridFactor (default 0.50)

  Session open freeze:
    spacingAtOpen captured at L1 open → stored in SK_GridSession.spacingAtOpen
    ALL subsequent grid levels (L2–L20) use spacingAtOpen — NOT live ATR
    Purpose: prevents mid-session drift if ATR changes dramatically
    ATR changes during session do NOT change active grid spacing

  GE_CalcEffectiveSpacing():
    If ATRGridFactor > 0 → return max(MinGridSpacing, ATR(14) × ATRGridFactor)
    If ATRGridFactor = 0 → return g_P_GridSpacing (fixed mode)

4.2.3 GRID LEVEL PERMISSION GATES (Full Detail)
──────────────────────────────────────────────────

  ┌──────────────┬─────────────────────────────────┬────────────────────────┐
  │ Level Range  │ Required Setting                │ Margin Minimum         │
  ├──────────────┼─────────────────────────────────┼────────────────────────┤
  │ L1–L8        │ Always allowed                  │ Any level              │
  │ L9–L12       │ EnableHighRiskGridMode (B4)      │ > 300% MarginLevel     │
  │              │ default = false (LOCKED)         │ GE_MIN_MARGIN_L9 = 300%│
  │ L13–L16      │ EnableHighRiskGridMode = true    │ > 300% + no hedge rec  │
  │              │ + explicit developer opt-in      │ GE_MIN_MARGIN_L13= 300%│
  │ L17–L20      │ EnableExtremeRiskGridMode = true │ > 400% MarginLevel     │
  │              │ + 60s Telegram confirmation      │ GE_MIN_MARGIN_L17= 400%│
  │              │ /confirm_l17 within 60s          │                        │
  └──────────────┴─────────────────────────────────┴────────────────────────┘

  L17+ SPECIAL BEHAVIOR: When L17 or higher is triggered:
    SK_SetState(S6_SAFETY_FREEZE) is called automatically
    Dashboard shows SAFETY_FREEZE badge (critical state)
    BUT: New entries AT this level still proceed (gate was passed before freeze)
    Effect: No ADDITIONAL grid levels can be added after L17 sets freeze

  EntryEngine.mqh Gate 9:
    gridLevel >= 9 AND EnableHighRiskGridMode = false → BLOCK
    gridLevel >= 9 AND MarginLevel < 300% → BLOCK

4.2.4 LOT ESCALATION PER GRID LEVEL (Exact MQL5 Formula)
──────────────────────────────────────────────────────────

  GridEngine.mqh — GE_ScaleLot() function:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  double GE_ScaleLot(double baseLot, int level) {                   │
  │     if(level <= 8)   return baseLot;                                │
  │     if(level <= 12)  return baseLot * MathPow(1.10, level-8);     │
  │     if(level <= 16)  return baseLot * MathPow(1.10,4)             │
  │                             * MathPow(1.15, level-12);             │
  │     return baseLot * MathPow(1.10,4) * MathPow(1.15,4)           │
  │                    * MathPow(1.20, level-16);                      │
  │     // All results capped at MaxLotSize + rounded to broker step   │
  │  }                                                                  │
  └─────────────────────────────────────────────────────────────────────┘

  Computed escalation table (baseLot = 0.05):
  ┌───────┬──────────┬───────────────────────────────────────────────┐
  │ Level │ Lots     │ Calculation                                   │
  ├───────┼──────────┼───────────────────────────────────────────────┤
  │  L1   │  0.0500  │ baseLot × 1.000                              │
  │  L2   │  0.0500  │ baseLot × 1.000                              │
  │  L3   │  0.0500  │ baseLot × 1.000                              │
  │  L4   │  0.0500  │ baseLot × 1.000                              │
  │  L5   │  0.0500  │ baseLot × 1.000                              │
  │  L6   │  0.0500  │ baseLot × 1.000                              │
  │  L7   │  0.0500  │ baseLot × 1.000                              │
  │  L8   │  0.0500  │ baseLot × 1.000                              │
  │  L9   │  0.0550  │ baseLot × 1.100 = MathPow(1.10, 1)          │
  │  L10  │  0.0605  │ baseLot × 1.210 = MathPow(1.10, 2)          │
  │  L11  │  0.0666  │ baseLot × 1.331 = MathPow(1.10, 3)          │
  │  L12  │  0.0733  │ baseLot × 1.464 = MathPow(1.10, 4)          │
  │  L13  │  0.0843  │ baseLot × 1.464 × 1.150                     │
  │  L14  │  0.0969  │ baseLot × 1.464 × 1.323                     │
  │  L15  │  0.1115  │ baseLot × 1.464 × 1.521                     │
  │  L16  │  0.1282  │ baseLot × 1.464 × 1.749                     │
  │  L17  │  0.1539  │ baseLot × 1.464 × 1.749 × 1.200            │
  │  L18  │  0.1847  │ baseLot × 1.464 × 1.749 × 1.440            │
  │  L19  │  0.2217  │ baseLot × 1.464 × 1.749 × 1.728            │
  │  L20  │  0.2660  │ baseLot × 1.464 × 1.749 × 2.074            │
  └───────┴──────────┴───────────────────────────────────────────────┘
  NOTE: All values HARD-CAPPED at MaxLotSize and rounded to broker step.

4.2.5 GRID STRUCTURE WORKED EXAMPLE (EURUSD, 8 levels)
────────────────────────────────────────────────────────

  Settings: MaxGridLevels=8, GridSpacing=10 pips, Entry=1.0984, Lots=0.24

  ┌──────┬────────┬────────────┬──────────────────────────────────┐
  │Level │  Price │  Distance  │  Notes                           │
  ├──────┼────────┼────────────┼──────────────────────────────────┤
  │  L1  │ 1.0984 │  Entry     │  Initial BUY entry               │
  │  L2  │ 1.0974 │  −10 pips  │  First grid addition             │
  │  L3  │ 1.0964 │  −20 pips  │                                  │
  │  L4  │ 1.0954 │  −30 pips  │  Approaching support 1.0950      │
  │  L5  │ 1.0944 │  −40 pips  │  Below support (EnableBelow gate)│
  │  L6  │ 1.0934 │  −50 pips  │                                  │
  │  L7  │ 1.0924 │  −60 pips  │                                  │
  │  L8  │ 1.0914 │  −70 pips  │  Maximum (default 8 levels)      │
  └──────┴────────┴────────────┴──────────────────────────────────┘

  Portfolio statistics:
    Total exposure:     8 × 0.24 = 1.92 lots
    Margin required:    ~$4,700 (at 1:100 leverage)
    Max floating loss:  −$672 (6.72% of $10,000 account)
    Recovery (all TPs): 8 × 10 pips × $24/pip = +$1,920 total TP income
    Avg entry:          (sum of all entries × 0.24) / 1.92 = 1.0949

  Hedge activation:  If price falls 30 pips below L1 entry (1.0984):
                     Hedge fires at 1.0954 (tick-by-tick check)

4.3 TAKE PROFIT SYSTEM — ALL VARIANTS
═══════════════════════════════════════

4.3.1 STATIC TP (DEFAULT)
───────────────────────────

  BUY leg:  TP = entryPrice + TakeProfit × pipSize
  SELL leg: TP = entryPrice - TakeProfit × pipSize

  Default: TakeProfit = 10 pips (range 5–100)

  TP vs Grid Spacing interaction (critical insight from E4-033 template):
    TP = Grid Spacing: Level N hits TP exactly when Level N+1 opens
         → Called "synchronized grid" — cleanest management
    TP > Grid Spacing: Level N TP is beyond Level N+1 entry (rides momentum)
    TP < Grid Spacing: Level N TP is below Level N+1 entry (possible skip)
    RULE: TP should equal or exceed GridSpacing for clean operation.

4.3.2 DYNAMIC TP (4-FACTOR)
────────────────────────────

  Applied when EnableDynamicTP = true:

  Factor 1 — Volatility (ATR ratio):
    atrRatio  = ATR(14)_current / ATR(14)_30day_avg
    atpMult   = clamp(atrRatio, 0.8, 2.0)
    Dynamic TP base = TakeProfit × atrMult

  Factor 2 — S/R Distance:
    Distance to next S/R level calculated
    TP capped at: 70% of distance to next S/R level
    Prevents TP from being set beyond the next logical barrier

  Factor 3 — Trend Strength:
    Aligned with trend: TP × 1.3 (30% extension)
    Counter-trend:      TP × 0.8 (20% reduction)
    Neutral:            TP × 1.0 (no change)

  Factor 4 — Session Quality:
    London/NY Overlap:  TP × 1.0 (no change — best session)
    London or NY only:  TP × 1.0
    Asian session:      TP × 0.7 (reduce — lower volatility)
    Dead session:       TP × 0.5 (halve — avoid dead hours)

  Final TP: clamp(combined_result, 5 pips, 30 pips)

  Mid-session fast market adjustment (from Strategy.txt original line 5):
    If price moves 20+ pips in one candle:
    → Adjust pending grid TPs by 5–10 pips to prevent over-shooting

4.3.3 ADAPTIVE TP (G3.04 — AdaptiveLearning.mqh Code-Exact)
──────────────────────────────────────────────────────────────

  ┌─────────────────────────────────────────────────────────────────────┐
  │  // G3.04-A: TP too tight — market travels much further than TP     │
  │  if(avgWinPips > g_P_TakeProfit × 1.5) {                           │
  │     g_P_TakeProfit += 2;                                           │
  │     g_P_TakeProfit = min(g_P_TakeProfit, TP_ADAPTIVE_MAX); // 30  │
  │     g_AL_CooldownTP = AdaptiveReviewDays; // block for 1 cycle     │
  │  }                                                                  │
  │                                                                     │
  │  // G3.04-B: TP too wide — trades rarely reach it                  │
  │  if(avgWinPips > 0 && avgWinPips < g_P_TakeProfit × 0.7) {        │
  │     g_P_TakeProfit -= 1;                                           │
  │     g_P_TakeProfit = max(g_P_TakeProfit, TP_ADAPTIVE_MIN); // 8  │
  │     g_AL_CooldownTP = AdaptiveReviewDays;                          │
  │  }                                                                  │
  │                                                                     │
  │  // Cooldown check prevents double-changes:                         │
  │  if(g_AL_CooldownTP > 0) skip G3.04 entirely this cycle           │
  └─────────────────────────────────────────────────────────────────────┘

  TP bounds: TP_ADAPTIVE_MIN = 8 pips (B7-EXT), TP_ADAPTIVE_MAX = 30 pips

4.4 EXIT ENGINE — COMPLETE FORENSIC DETAIL
════════════════════════════════════════════

4.4.1 PEAK-TRACKING CACHE SYSTEM (Critical Architecture)
──────────────────────────────────────────────────────────

  The ExitEngine uses a SEPARATE in-memory cache (XE_PosState[]) to persist
  peak prices and breakeven state across ticks.

  WHY: EE_SyncPositions() completely rebuilds g_Positions[] from MT5 on every
  call, ZEROING all in-memory fields including peakFavorablePrice and
  breakevenActive. The cache preserves these values.

  Cache structure (Core.mqh — code-exact):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  struct XE_PosState {                                               │
  │     ulong  ticket;                                                  │
  │     double peakFavorablePrice;  // Highest Bid (BUY)/Lowest Bid(SELL)│
  │     bool   breakevenActive;     // true = BE SL already placed      │
  │  };                                                                 │
  │  // Array: SK_MAX_GRID_LEVELS*2+4 = 44 entries maximum             │
  └─────────────────────────────────────────────────────────────────────┘

  Cache lifecycle per tick (EXACT ORDER — DO NOT CHANGE):
    1. XE_ApplyCacheToPositions() — restore peakFavorable + breActive from cache
    2. XE_CheckAllTPs() — scan backwards, close any TP-hit positions
    3. XE_ApplyCacheToPositions() — AGAIN (TP close shifted array → zeroed fields)
    4. XE_CheckAllBreakevens() — update peaks, fire BE SL if reversal threshold met
    5. XE_SaveCacheFromPositions() — persist updated state to cache
    6. XE_PruneCache() — remove entries for positions no longer open

4.4.2 TP HIT CONDITIONS (Code-Confirmed)
──────────────────────────────────────────

  BUY TP hit:  Bid >= pos.takeProfit    (checked every tick via OnTick)
  SELL TP hit: Ask <= pos.takeProfit    (checked every tick via OnTick)

  Close execution:
    BUY TP close:  ORDER_TYPE_SELL at current Bid
    SELL TP close: ORDER_TYPE_BUY at current Ask

  Gap Cascade Detection:
    Iterator backwards through g_Positions[]
    Multiple TPs naturally close in one tick if price gaps
    Counter g_XE_TPsThisTick tracks cascade count
    If > 1 TP in one tick: fires T31 Telegram template
    Log: "⚡ GAP CASCADE: N positions TP-closed in one tick"

4.4.3 BREAKEVEN PROTECTION — DIRECTIONAL FORMULAS (E011/E012)
───────────────────────────────────────────────────────────────

  BUY Breakeven (EVENT E011) — ExitEngine.mqh code-exact:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  // Track peak price every tick                                     │
  │  peakFavorablePrice = max(peakFavorablePrice, currentBid);         │
  │                                                                     │
  │  peakGain    = peakFavorablePrice - entryPrice;                    │
  │  currentGain = currentBid - entryPrice;                            │
  │                                                                     │
  │  // Only evaluate if position was ever in profit                    │
  │  if(peakGain <= 0) return;  // Never in profit — skip              │
  │                                                                     │
  │  reversalPct = (peakGain - currentGain) / peakGain × 100;         │
  │                                                                     │
  │  if(reversalPct >= BreakevenReversalPct) {   // default 50%       │
  │     newSL = entryPrice + BreakevenBufferPips × pipSize;            │
  │     ModifySL(ticket, newSL);                                       │
  │     breakevenActive = true;                                        │
  │  }                                                                  │
  └─────────────────────────────────────────────────────────────────────┘

  SELL Breakeven (EVENT E012) — ExitEngine.mqh code-exact:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  // Track peak price every tick (LOWEST bid = best for SELL)       │
  │  peakFavorablePrice = min(peakFavorablePrice, currentBid);         │
  │                                                                     │
  │  peakGain    = entryPrice - peakFavorablePrice;                    │
  │  currentGain = entryPrice - currentBid;                            │
  │                                                                     │
  │  if(peakGain <= 0) return;                                         │
  │                                                                     │
  │  reversalPct = (peakGain - currentGain) / peakGain × 100;         │
  │                                                                     │
  │  if(reversalPct >= BreakevenReversalPct) {                         │
  │     newSL = entryPrice - BreakevenBufferPips × pipSize;            │
  │     ModifySL(ticket, newSL);                                       │
  │     breakevenActive = true;                                        │
  │  }                                                                  │
  └─────────────────────────────────────────────────────────────────────┘

  EA Restart BE Inference:
    After restart, infers if BE was already set by checking SL position
    BUY:  if SL >= entryPrice → BE was active → breActive = true (guess)
    SELL: if SL > 0 AND SL <= entryPrice → BE was active → breActive = true

  Adaptive Breakeven (G3.08 — NEW):
    Risk increasing (daily loss > 2.5% OR drawdown > 4.0%):
      BreakevenReversalPct = max(BRT - 10, 30%)  ← tighten (protect faster)
    Risk declining (daily loss < 1.0% AND drawdown < 2.0%):
      BreakevenReversalPct = min(BRT + 5, 50%)   ← relax (allow more room)

  Breakeven trigger price formula (from Template E4-035):
    BE Trigger Price = SR_Level + (Bounce_Distance × BE_Percentage)
    Example: Support=1.0920, Bounce=60 pips (1.0980), BE%=60%:
    Trigger = 1.0920 + (60 × 0.60) = 1.0956 (6 pips above L1 entry)

4.4.4 SESSION RESET LOGIC
───────────────────────────

  When all positions on one side close:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  XE_ResetSessionIfComplete(DIR_BUY):                                │
  │     ZeroMemory(g_BuySession)                                        │
  │     if no BUY positions AND no SELL positions:                      │
  │        SK_SetState(S1_IDLE)   // Return to waiting state            │
  └─────────────────────────────────────────────────────────────────────┘

  This returns EA to idle state, ready for the next signal.

4.4.5 EXIT ENGINE EXTERNAL API (Functions Used by Other Modules)
─────────────────────────────────────────────────────────────────

  ExitEngine_ForceCloseAll(reason)          // FC_FORCE tier + Circuit Breaker
  ExitEngine_CloseDirection(dir, reason)    // HedgeManager mesh reset
  ExitEngine_CloseWorstPosition(dir, reason)// NoLoss (A3-031) + FC_DERISK (A3-032)
  ExitEngine_FloatingPnL(dir)              // SafetySystems, NoLoss checks
  ExitEngine_TotalFloatingPnL()            // Circuit Breaker total check
  ExitEngine_TPsThisTick()                 // Gap cascade detection
  ExitEngine_IsBreakevenActive(ticket)     // Dashboard Panel P3 display
  ExitEngine_PeakPrice(ticket)             // Dashboard Panel P3 display

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║              SECTION 5 — HEDGE SYSTEM (COMPLETE — ALL 3 MODES)         ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

5.1 HEDGE TRIGGER MECHANICS
════════════════════════════

  Breakthrough Detection (HedgeManager.mqh — TICK-BASED, not bar-based):
    Checked on EVERY TICK in OnTick() step 10.

  BUY grid hedge trigger (E013):
    outBreakthroughPx = sess.entryPrice_L1 - HedgeBreakthroughPips × pipSize
    → If Bid <= outBreakthroughPx → hedge activates

  SELL grid hedge trigger (E014):
    outBreakthroughPx = sess.entryPrice_L1 + HedgeBreakthroughPips × pipSize
    → If Bid >= outBreakthroughPx → hedge activates

  CRITICAL: Distance is measured from L1 ENTRY PRICE, not from the S/R level!
  Example: BounceDistance = 30 pips, HedgeBreakthroughPips = 30 pips
    → BUY entry at: Support(1.0950) + 30 pips = 1.0980
    → Hedge fires at: 1.0980 - 30 pips = 1.0950 (back at original support!)
    This means hedge fires exactly when price returns to the original S/R level.

5.2 MODE A — STANDARD REAL HEDGE
══════════════════════════════════

  Trigger: Breakthrough condition met (tick-based)
  Action:
    1. Calculate hedgeLots = sess.totalLots (exactly matches grid exposure)
       constrained by: min(MaxLotSize, broker_max_lot), rounded to step
    2. Open opposite-direction position via ORDER_TYPE_SELL (BUY grid) or BUY (SELL grid)
    3. request.tp = 0.0 (NO broker-level TP on hedge — EA-managed only)
    4. request.magic = MagicNumber + 100 (HM_HEDGE_MAGIC_OFFSET = 100)
    5. request.comment = "HEDGE_BREAKOUT_S" (sell hedge) or "HEDGE_BREAKOUT_B" (buy hedge)
       These EXACT strings identify hedge positions in HedgeManager filtering
    6. EA switches to MANUAL mode → clears pending signals
    7. Sends critical Telegram T13 or T14 template
    8. SK_SetState(S4_HEDGE_ACTIVE)

  MagicNumber isolation:
    EE_SyncPositions() only syncs MagicNumber positions → hedge never appears
    in g_Positions[] array → grid management unaffected by hedge order

  Retry logic: up to HM_RETRY_MAX (3) attempts with HM_RETRY_DELAY_MS (500ms) between

5.3 MODE B — SHADOW HEDGE (EnableShadowHedge = true)
══════════════════════════════════════════════════════

  Definition: No real hedge position opened. Virtual P&L tracked in-memory.

  Tracking:
    hstate.virtualPnL updated every tick:
    virtualPnL = (currentPrice - shadowEntryPrice) × shadowLots × tickValue × direction

  Conversion to real hedge:
    Condition A: virtualPnL >= HM_SHADOW_THRESHOLD ($50.00)
      → Convert: open real hedge position at current market
    Condition B: price continues adverse beyond 50 pips past shadow entry
      → Force convert to real hedge
    Condition C: user sends /convert_shadow Telegram command
      → Manual conversion

  Abandonment (no conversion):
    Shadow is abandoned when: price recovers to BUY grid average entry
    → Instead of converting: close BUY grid positions at breakeven
    → Shadow hedge virtual loss written off ($0 actual loss)

  Savings quantified (from R&D Part 03 analysis — 100 scenarios):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  Traditional real hedge cost per activation:                        │
  │    Spread:    $14.40  |  Avg swap: $5.20  |  Total: $19.60        │
  │  Abandon rate (price recovers, hedge unnecessary): 35%              │
  │  Wasted cost with traditional: 35 × $19.60 = $686.00               │
  │  Shadow hedge savings:          $686.00 (35% cost reduction)        │
  └─────────────────────────────────────────────────────────────────────┘

5.4 MODE C — MICRO HEDGE RECOVERY (EnableMicroHedgeRecovery = true)
═════════════════════════════════════════════════════════════════════

  Definition: Divide hedge lot into micro-steps and close incrementally.

  Parameters:
    MicroHedgeDivisor = 3 (B8) → each step = 1/3 of hedge lot = 33.3%
    HM_MICRO_STEP_COOLDOWN = 60 seconds between any two micro-closes
    Minimum 60 seconds between steps prevents rapid exhaustion

  Step-by-step flow:
    Step 1: When price moves favorably (partially recovers):
      → Close 1/3 of hedge lot at current market
      → Locks in partial recovery of the hedged loss
      → Wait 60 seconds minimum before step 2
    Step 2: If price continues favorable:
      → Close another 1/3 of hedge lot
    Step 3: Final 1/3 closed when price approaches full recovery
    → Send T33 Telegram: "✅ HEDGE UNWOUND | complete"

  Recovery Statistics (R&D Part 03 — 100 scenarios):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  Micro Hedge Disabled:  Avg locked loss −$387.50, recovery $0      │
  │  Micro Hedge Enabled:   Avg micro recovery $142.60 (36.8%)         │
  │  Average final loss:    −$244.90 (improvement: $142.60 per hedge)  │
  └─────────────────────────────────────────────────────────────────────┘

  SK_GridSession struct fields used:
    hedgeActive = true (real hedge open)
    shadowHedgeActive = true (shadow mode active)

5.5 HEDGE CROSS-FEATURE INTERACTIONS
══════════════════════════════════════

  Hedge vs Trailing Stop:
    If trailing stop is active when hedge activates:
    → Trailing stop is SUSPENDED during hedge active state
    → Hedge system takes full priority
    → Trailing stop can resume AFTER hedge fully closed

  Shadow Hedge vs Real Hedge (conversion rules — complete):
    Convert shadow to real when:
      → virtualPnL >= HM_SHADOW_THRESHOLD ($50) [primary trigger]
      → Price continues adverse beyond 50 pips past shadow entry [force convert]
      → /convert_shadow Telegram command [manual]
    Abandon shadow (no conversion, no real hedge) when:
      → Price recovers to BUY grid average entry [breakeven instead]

  Hedge vs News Lock:
    News lock BLOCKS new entries but does NOT close existing positions
    Hedge (as an exit mechanism) IS allowed during news lock
    New hedge PLACEMENT is blocked during news lock (hedge = new position)

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║              SECTION 6 — NO-LOSS AUTO-BOOKING (A3-031) COMPLETE        ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

6.1 5-STATE MACHINE (SafetySystems.mqh — Code-Confirmed)
══════════════════════════════════════════════════════════

  ┌─────────────────┬────────────────────────────────────────────────────┐
  │ State           │ Description                                        │
  ├─────────────────┼────────────────────────────────────────────────────┤
  │ NL_MONITORING   │ Watching floating P&L. Armed when >= NoLossTrigger │
  │ NL_TRIGGERED    │ Tracking peak, fires when drop to peak × 0.50      │
  │ NL_PARTIAL_CLOSE│ Closing worst position + locking BE on all        │
  │ NL_LOCKED       │ BE locked. Re-arms if P&L recovers above threshold │
  │ NL_RESET        │ All positions gone → back to MONITORING            │
  └─────────────────┴────────────────────────────────────────────────────┘

  State transitions:
    NL_MONITORING → NL_TRIGGERED: totalPnL >= NoLossTriggerUSD ($50)
    NL_TRIGGERED  → NL_PARTIAL_CLOSE: totalPnL <= g_SS_NL_PeakFloating × 0.50
    NL_PARTIAL_CLOSE → NL_LOCKED: close executed, BE set on all
    NL_LOCKED → NL_TRIGGERED: P&L recovers above threshold (re-arm)
    NL_LOCKED → NL_RESET: all positions closed

6.2 LOCK THRESHOLD
═══════════════════

  SS_NOLOSS_LOCK_PCT = 0.50 (hardcoded constant in SafetySystems.mqh)
  Lock condition: totalPnL <= g_SS_NL_PeakFloating × 0.50

  NOTE: Parameter NoLossReversalPercent (B8) = 25% may be for a different
  calculation path. The hardcoded 0.50 constant controls the actual lock.
  RULE-CFC-01: CODE WINS → 50% reversal from peak.

6.3 "WORST POSITION" CLOSE LOGIC
══════════════════════════════════

  Compares:  ExitEngine_FloatingPnL(DIR_BUY) vs ExitEngine_FloatingPnL(DIR_SELL)
  Closes:    The WORST direction's most-negative-floating position first
  Not:       A specific predetermined position — dynamically evaluated each trigger

6.4 COMPLETE WORKING EXAMPLE (XAUUSD)
═══════════════════════════════════════

  Scenario: BUY grid on XAUUSD, 3 positions open

  Setup:
    L1: BUY 0.24 lots @ 4820.00 (floating +$47.00)
    L2: BUY 0.24 lots @ 4810.00 (floating +$7.00)
    L3: BUY 0.24 lots @ 4800.00 (floating −$33.00)
    Total basket floating: +$21.00 (below $50 threshold → MONITORING)

  Price rises to 4830:
    L1: +$24/pip × 10 pips = +$240 floating
    L2: +$24/pip × 20 pips = +$480 floating
    L3: +$24/pip × 30 pips = +$720 floating
    Total basket: +$1,440 floating → ARMED (>= $50 threshold)
    NL_TRIGGERED: g_SS_NL_PeakFloating = $1,440

  Price reverses to 4822 (50% reversal condition):
    Current total: $1,440 × 0.50 = $720 lock level
    Current actual: ~$720 → TRIGGER
    Action: Close worst position (L3 least profitable) + lock BE on L1/L2

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║              SECTION 7 — TRAILING STOP SYSTEM (NEW FEATURE)            ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

7.1 OVERVIEW
═════════════

  Source:  Perplexity Part7 specification (absent from Claude AI 27-event catalog)
  Feature: Optional exit mechanism, separate from standard TP/BE system
  Default: DISABLED (TrailingStopPips = 0 means off)

7.2 PARAMETERS
═══════════════

  TrailingStopPips:    0 pips (disabled) — range: 0 or 5–100
  TrailingActivationPips: 15 pips — profit required before trail activates

7.3 MECHANICS
══════════════

  Activation condition:
    Position profit in pips >= TrailingActivationPips (default 15)

  Trail calculation:
    BUY trail:  newSL = currentBid - TrailingStopPips × pipSize
    SELL trail: newSL = currentBid + TrailingStopPips × pipSize

  RULE: SL only moves in favorable direction. Never loosens.

  Partial Close Variant:
    When trail reaches far enough profit for guaranteed gain:
    1. Close 50% of position at current market
    2. Tighten trail to 10 units on remaining 50%

7.4 QUANTIFIED IMPACT EXAMPLE (XAUUSD)
════════════════════════════════════════

  Scenario: BUY 0.24 lots XAUUSD @ 4790.00, TP = 4800.00 (+10 pips)

  Standard TP result:  +$24/pip × 10 pips = +$240 profit
  Trailing stop trail: Activates at 4805 (+15 pips profit)
                       Trail: 4835 (trail 30 pips, catches at +45 pips)
                       Trail catch: 4835 → SL hit → +$24 × 45 = +$1,080
  Partial close variant: Close 50% at 4835 (+$540) + run rest to trail
                         Potential total: +$2,000 vs standard +$240

  Improvement: +300% to +700%+ vs fixed TP (market-dependent)

7.5 CROSS-FEATURE INTERACTION (C-03)
══════════════════════════════════════

  Trailing stop vs Shadow hedge:
    C-03 Rule: Trailing Stop WINS
    If trailing SL trails past shadow hedge's virtual entry:
    → Shadow hedge is abandoned (no conversion)
    → Trailing stop continues unimpeded

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║              SECTION 8 — ALL 27 TRADING EVENTS (COMPLETE CATALOG)      ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

8.1 MASTER EVENT TABLE
═══════════════════════

  ┌───────┬───────────────────────────────────────┬──────────┬─────────────────────────────────────┐
  │ Event │ Name                                  │ Dir      │ Trigger → Primary Action            │
  ├───────┼───────────────────────────────────────┼──────────┼─────────────────────────────────────┤
  │ E001  │ Support Bounce BUY Entry              │ BUY      │ Support+bounce → Open BUY L1        │
  │ E002  │ BUY Grid L2 Added                     │ BUY      │ Falls GridSpacing → Open BUY L2     │
  │ E003  │ Resistance Rejection SELL Entry        │ SELL     │ Resistance+rejection → Open SELL L1 │
  │ E004  │ SELL Grid L2 Added                    │ SELL     │ Rises GridSpacing → Open SELL L2    │
  │ E005  │ BUY Grid L3 Added                     │ BUY      │ Falls GridSpacing from L2 → BUY L3  │
  │ E006  │ SELL Grid L3 Added                    │ SELL     │ Rises from SELL L2 → SELL L3        │
  │ E007  │ BUY Grid L4–L8 Added                  │ BUY      │ Each GridSpacing fall → grid adds   │
  │ E008  │ SELL Grid L4–L8 Added                 │ SELL     │ Each GridSpacing rise → grid adds   │
  │ E009  │ BUY Take Profit Hit                   │ BUY      │ Bid >= BUY TP → close + CSV         │
  │ E010  │ SELL Take Profit Hit                  │ SELL     │ Ask <= SELL TP → close + CSV        │
  │ E011  │ BUY Breakeven Trigger                 │ BUY      │ Peak reversal >= BEPct → SL to BE   │
  │ E012  │ SELL Breakeven Trigger                │ SELL     │ Peak reversal >= BEPct → SL to BE   │
  │ E013  │ Support Breakthrough → BUY Hedge      │ BOTH     │ Bid < L1−BreakthroughPips → SELL h  │
  │ E014  │ Resistance Breakthrough → SELL Hedge  │ BOTH     │ Bid > L1+BreakthroughPips → BUY h   │
  │ E015  │ Shadow Hedge Threshold Reached        │ BOTH     │ virtualPnL >= $50 → convert real    │
  │ E016  │ No-Loss Auto-Booking Triggered        │ BOTH     │ Peak reversal 50% → partial close   │
  │ E017  │ Force Close Prevention Activated      │ BOTH     │ A3-032 DERISK → partial + SL + timer│
  │ E018  │ Micro Hedge Recovery Close            │ BOTH     │ Price favorable → close 1/3 hedge   │
  │ E019  │ Auto Mode Level Detected              │ AUTO     │ LevelDetector qualifies → register  │
  │ E020  │ Auto Mode Level Invalidated           │ AUTO     │ 3 breaches → remove from registry   │
  │ E021  │ Buy Stop Tree Placed (P001)           │ BUY      │ Resistance breakout → 8 BuyStop     │
  │ E022  │ Sell Stop Tree Placed (P002)          │ SELL     │ Support breakdown → 8 SellStop      │
  │ E023  │ Buy Limit Tree Placed (P007)          │ BUY      │ Command/auto → 8 BuyLimit GTC       │
  │ E024  │ Buy Limit Level Filled                │ BUY      │ DEAL_ENTRY_IN → convert to position │
  │ E025  │ Sell Limit Tree Placed (P008)         │ SELL     │ Command/auto → 8 SellLimit GTC      │
  │ E026  │ Circuit Breaker Emergency Stop        │ BOTH     │ 5 triggers → halt + cancel + lock   │
  │ E027  │ Semi-Auto Confirmation Required       │ BOTH     │ Signal+SemiAuto → await approval    │
  └───────┴───────────────────────────────────────┴──────────┴─────────────────────────────────────┘

8.2 KEY EVENT DETAIL — E007/E008 (Grid L4–L8 Gates)
══════════════════════════════════════════════════════

  E007 — BUY Grid L4–L8:
    EnableBelowSupportGrid = false (default): Gate blocks L5+ if price < ManualSupport
    EnableBelowSupportGrid = true: Allows all levels below support (aggressive mode)
    Each level: 9-gate safety check runs fresh before placement

  E008 — SELL Grid L4–L8:
    EnableAboveResistanceGrid = false (default): Gate blocks L5+ if price > ManualResistance
    EnableAboveResistanceGrid = true: Allows all levels above resistance

8.3 KEY EVENT DETAIL — E026 (Circuit Breaker — 5 Triggers)
════════════════════════════════════════════════════════════

  5 Circuit Breaker triggers (SafetySystems.mqh code-confirmed — NOT 6 as some docs say):
    T1: MaxDrawdownPercent breach (peak to current equity)
    T2: DailyLossLimit breach (realized PnL today)
    T3: g_ConsecLosses >= 5 (5 consecutive losses — also triggers pause first)
    T4: MarginLevel < SS_CB_MARGIN_COLLAPSE (50.0% — extreme collapse)
    T5: Manual trigger (Telegram /emergency_stop OR dashboard button)

  Default behavior: g_SS_CB_KeepOpen = true → positions STAY OPEN when CB fires
    Only new entries blocked. Existing positions managed normally.
  Resume: /resumetrading [6-char-code] (SS_CB_CODE_LEN = 6)
  Persistence: State saved to SK_STOP_BOT\circuit_breaker.json (survives restart)

8.4 KEY EVENT DETAIL — E027 (Semi-Auto)
═════════════════════════════════════════

  Expiry: SemiAutoConfirmTimeoutSec
    SafetySystems.mqh: 60 seconds
    SignalGenerator.mqh: 300 seconds
    CONFLICT: Developer must align. Recommended: 300 seconds (5 minutes, more practical).

  SK_SemiAutoSuggestion struct fields:
    suggestionId, direction, proposedEntry, srLevel, proposedTP, proposedLots,
    confidenceScore, patternDetected, generatedAt, expiresAt, status (6-state)

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

END OF PART 1 — CONTINUES IN PART 2
Next: Confidence Scoring | Pattern Recognition | Level Detection |
      SR Level Scoring | Multi-TF Analysis | EMA System | Safety Systems |
      Force Close Prevention | 9-Gate Safety Check | Equity Protection

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
