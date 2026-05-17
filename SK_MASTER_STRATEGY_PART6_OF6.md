# ████████████████████████████████████████████████████████████████████████
# SK STOP BOT — COMPLETE MASTER STRATEGY & DEVELOPMENT DOCUMENT
# PART 6 OF 6 — FINAL PART
# Continues precisely from Part 5 (ERR-009 last item)
# COVERS: Section 7 Registries | Phase G Integration | XAUUSD Event Walkthroughs |
#         Pre-Coding 16 EXEC Steps | Score Normalization Bridge | Magic Number Formula |
#         Section 7 Bot Indexing | DS-COLOR Design Tokens | Budget Full Breakdown |
#         Complete Document Inventory | Final Coding Priority | Master Checklist
# ████████████████████████████████████████████████████████████████████████

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 34 — SECTION 7 BOT INDEXING (8 REGISTRIES — COMPLETE)       ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

34.1 SECTION 7 OVERVIEW
════════════════════════

  Section 7 is a NEW DOCUMENT deliverable — it was completely absent from
  all 25 original foundation files. It serves as the traceability "navigation
  spine" of the entire project, linking every feature to its parameter,
  event, component, panel, and command.

  8 Registries:
    7.1: Conflict Override Registry      (23 conflicts resolved)
    7.2: Parameter Registry              (all 104 params with owner module)
    7.3: Event Registry                  (all 27 events with status)
    7.4: Component Registry              (all 8 components P001–P008)
    7.5: Feature-to-Module Traceability  (521 features mapped to modules)
    7.6: Panel-Command-Template Matrix   (13 panels + 70 commands + 51 templates)
    7.7: Runtime State Ownership Map     (scoring, TrendBooster scope, pipSize)
    7.8: Coding Priority Dependency Graph (11 phases, 84 days)

34.2 SECTION 7.1 — CONFLICT OVERRIDE REGISTRY (23 Conflicts)
═════════════════════════════════════════════════════════════

  CON-001: MaxGridLevels = 20 max, default 8 (not 30, not 18)
  CON-002: Dashboard toggles = 12 (not 9)
  CON-003: Platform = MT5 primary (MT4 core-only conversion)
  CON-004: Candlestick patterns = 26 (11+11+4 confirmed)
  CON-005: Fibonacci = 5 levels (23.6/38.2/50/61.8/78.6%)
  CON-006: Level invalidation = BOTH rules simultaneously
  CON-007: Event catalog = 27 (E001–E027), Perplexity 25 RETIRED
  CON-008: Architecture = 8 layers, 5-layer RETIRED
  CON-009: Feature count = 521 (not 372 or 192)
  CON-010: AUTH-10 = pipSize formula mandatory everywhere
  CON-011: B3-004 = DailyLossLimitPercentage, B3-005 = MaxSpread, B3-006 = BrokerCommission
  CON-012: P003 = Pending Order Monitoring System (occupied — line 428 Merged-01)
  CON-013: P004 = Dashboard Integration for Pending Orders (occupied — line 501)
           P007 = Buy Limit Tree, P008 = Sell Limit Tree
  CON-014: ATRPeriod — single declaration only (B2 only)
  CON-015: EnableDynamicTP — single declaration only
  CON-016: BreakthroughThreshold — renamed HedgeBreakthroughThreshold (remove bare form)
  CON-017: VolumeThresholdPct → VolumeThresholdPercent (canonical long form)
  CON-018: MicroHedgeRecoveryThreshold → MicroHedgeDivisor (rename)
  CON-019: MinTouchesRequired canonical (not MinTouchCount)
  CON-020: EnableTrendBooster default = false (not true)
  CON-021: Score normalization: 135-pt raw → 100-pt normalized (see Section 34.7)
  CON-022: TrendBoosterMultiplier applies to LOT SIZE ONLY (never TP/GridSpacing)
  CON-023: AUTH-09 version precedence = higher tier always wins

34.3 SECTION 7.2 — PARAMETER REGISTRY COLUMN SCHEMA
═════════════════════════════════════════════════════

  Each parameter entry in the registry must contain:
  ┌──────────────────────┬──────────────────────────────────────────────┐
  │ Column               │ Content                                      │
  ├──────────────────────┼──────────────────────────────────────────────┤
  │ Parameter ID         │ B1-001 through B9-006                        │
  │ Canonical Name       │ Exact MQL5 input variable name               │
  │ Type                 │ bool/int/double/string/enum                  │
  │ Default Value        │ Default from Parameters.mqh                  │
  │ Range/Options        │ Valid range or enum values                   │
  │ Owner Module         │ Which .mqh reads this parameter              │
  │ Validation Rule      │ OnInit() validation logic                    │
  │ g_P_* Cache          │ Which effective cache var it maps to         │
  │ Hot Reload Allowed   │ Can patch system override at runtime?        │
  │ UI Exposure          │ Dashboard panel + Telegram command           │
  └──────────────────────┴──────────────────────────────────────────────┘

34.4 SECTION 7.3 — EVENT REGISTRY COLUMN SCHEMA
═════════════════════════════════════════════════

  Each event entry:
  ┌──────────────────────┬──────────────────────────────────────────────┐
  │ Column               │ Content                                      │
  ├──────────────────────┼──────────────────────────────────────────────┤
  │ Event ID             │ E001 through E027                            │
  │ Event Name           │ Canonical descriptive name                   │
  │ Direction            │ BUY / SELL / BOTH / AUTO                     │
  │ Trigger Source       │ OnTick / OnNewBar / OnTimer / Telegram       │
  │ Preconditions        │ State and parameter requirements             │
  │ Safety Gates         │ Which of 9 gates apply                       │
  │ Execution Path       │ Module function call chain                   │
  │ Output Objects       │ MT5 orders, structs, log entries created     │
  │ Dashboard Action     │ Which panel updates + badge changes          │
  │ Telegram Template    │ T01–T51 template number                      │
  │ Voice Alert          │ Priority level + text                        │
  │ Backtest Coverage    │ Is this event tested in BT matrix?           │
  └──────────────────────┴──────────────────────────────────────────────┘

34.5 SECTION 7.4 — COMPONENT REGISTRY
═══════════════════════════════════════

  ┌──────┬────────────────────────────────┬────────────┬──────────────────────────────────┐
  │ ID   │ Component Name                 │ Module     │ State / Key Behaviors            │
  ├──────┼────────────────────────────────┼────────────┼──────────────────────────────────┤
  │ P001 │ Buy Stop Tree                  │ PendingTrees│ IDLE→ACTIVE→PARTIAL/COMPLETE     │
  │      │ ORDER_TYPE_BUY_STOP            │            │ 20 tickets, GTC or timed         │
  ├──────┼────────────────────────────────┼────────────┼──────────────────────────────────┤
  │ P002 │ Sell Stop Tree                 │ PendingTrees│ Mirror of P001 (SELL direction)  │
  ├──────┼────────────────────────────────┼────────────┼──────────────────────────────────┤
  │ P003 │ Pending Order Monitoring Sys   │ EntryEngine │ Monitors all pending orders      │
  │      │ (line 428 Merged-01)           │            │ Expiry checking, status updates  │
  ├──────┼────────────────────────────────┼────────────┼──────────────────────────────────┤
  │ P004 │ Dashboard Integration          │ Dashboard  │ Pending order display in Panel 8 │
  │      │ (line 501 Merged-01)           │            │ Real-time status visualization   │
  ├──────┼────────────────────────────────┼────────────┼──────────────────────────────────┤
  │ P005 │ [was P003 before rename]       │ —          │ Renamed per EXEC-01             │
  ├──────┼────────────────────────────────┼────────────┼──────────────────────────────────┤
  │ P006 │ [was P004 before rename]       │ —          │ Renamed per EXEC-01             │
  ├──────┼────────────────────────────────┼────────────┼──────────────────────────────────┤
  │ P007 │ Buy Limit Tree                 │ PendingTrees│ ORDER_TYPE_BUY_LIMIT, GTC only  │
  │      │                               │            │ Descending levels into support   │
  ├──────┼────────────────────────────────┼────────────┼──────────────────────────────────┤
  │ P008 │ Sell Limit Tree                │ PendingTrees│ ORDER_TYPE_SELL_LIMIT, GTC only │
  │      │                               │            │ Ascending levels into resistance │
  └──────┴────────────────────────────────┴────────────┴──────────────────────────────────┘

34.6 SECTION 7.5 — TOGGLE DEFINITIONS (Authoritative — Part3 Section 7.5.4)
══════════════════════════════════════════════════════════════════════════

  Resolution: Part3 Section 7.5.4 defines Toggles 10/11/12 (Section 7 authority).
  Part1 ERR-020 alternative names are SUPERSEDED by Part3.

  ┌────────┬─────────────────────────────────────────┬──────────────────────────────────┐
  │ Toggle │ Feature                                  │ Telegram Command                 │
  ├────────┼─────────────────────────────────────────┼──────────────────────────────────┤
  │  1     │ Grid Trading ON/OFF                      │ /toggle_grid                     │
  │  2     │ Auto S/R Detection ON/OFF                │ /toggle_autodetect               │
  │  3     │ Hedging ON/OFF                           │ /toggle_hedge                    │
  │  4     │ Breakeven Protection ON/OFF              │ /toggle_breakeven                │
  │  5     │ Telegram Notifications ON/OFF            │ /toggle_telegram                 │
  │  6     │ Voice Alerts ON/OFF                      │ /toggle_voice                    │
  │  7     │ Volume Filter ON/OFF                     │ /toggle_volume_filter            │
  │  8     │ Trend Filter ON/OFF                      │ /toggle_trend_filter             │
  │  9     │ Dynamic TP ON/OFF                        │ /toggle_dynamic_tp               │
  │ 10     │ No-Loss Auto-Booking (A3-031) ON/OFF     │ /togglenoloss                    │
  │ 11     │ Force Close Prevention (A3-032) ON/OFF   │ /toggleforceprev                 │
  │ 12     │ Adaptive Learning Engine ON/OFF          │ /toggleadaptive                  │
  └────────┴─────────────────────────────────────────┴──────────────────────────────────┘

34.7 SECTION 7.7 — SCORE NORMALIZATION BRIDGE (Resolves CON-021)
═════════════════════════════════════════════════════════════════

  Two-tier scoring system in sequence (never conflate):

  TIER 1 — LevelRawScore (0–135 points, Foundation Part 01 version):
  ┌──────────────────────────────────────────────────────────────────────┐
  │  Touch Count:           0–60 pts (+10 per touch, max 5+ = 60)        │
  │  MTF presence:          +10 each for M15/M30/H1 | +15 each for H4/D1│
  │  Tested last 24h:       +10 pts                                      │
  │  Round number level:    +5 pts                                       │
  │  Maximum possible:      135 pts                                      │
  └──────────────────────────────────────────────────────────────────────┘

  TIER 2 — Normalization and Confidence Score assembly:
  ┌──────────────────────────────────────────────────────────────────────┐
  │  Step 1: LevelStrengthNorm = ROUND((LevelRawScore / 135.0) × 100)  │
  │                                                                      │
  │  Step 2: Gate check — IF LevelStrengthNorm >= LevelStrengthMin:     │
  │             TRADABLE (default minimum = 40)                         │
  │             ELSE: INACTIVE (level exists but not tradeable yet)     │
  │                                                                      │
  │  Step 3: Factor-1 contribution to confidence score:                 │
  │             Factor1 = LevelStrengthNorm × 0.25  (max 25 pts)        │
  │                                                                      │
  │  Step 4: Full 6-factor TradeConfidenceScore assembled               │
  │  Step 5: TradeConfidenceScore >= MinConfidenceThreshold → trade     │
  │                                                                      │
  │  SEQUENCE: LevelRawScore → gates tradability → Factor1 → gate entry │
  └──────────────────────────────────────────────────────────────────────┘

34.8 SECTION 7.7 — MAGIC NUMBER FORMULA (Multi-Instance)
═════════════════════════════════════════════════════════

  Formula (from Part04A forensic analysis):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  MagicNumber = (EATypeCode × 100000) + (SymbolCode × 1000)         │
  │              + InstanceNumber                                        │
  │                                                                     │
  │  EATypeCode = 12 (fixed for SK STOP BOT)                           │
  │                                                                     │
  │  SymbolCode table:                                                  │
  │    EURUSD=10, GBPUSD=11, USDJPY=12, USDCHF=13, AUDUSD=14          │
  │    NZDUSD=15, USDCAD=16, EURGBP=17, EURJPY=18, GBPJPY=19          │
  │    XAUUSD=20, XAGUSD=21 (extension), Other=99                      │
  │                                                                     │
  │  InstanceNumber: 1–999 (user-configured, default 1)                │
  │                                                                     │
  │  Example: EURUSD Instance 1 = 12×100000 + 10×1000 + 1 = 1,210,001 │
  │  Example: XAUUSD Instance 1 = 12×100000 + 20×1000 + 1 = 1,220,001 │
  └─────────────────────────────────────────────────────────────────────┘

  Tree offsets (added to base magic):
    Hedge:       +100   Grid positions: +0 (base)
    Buy Stop:    +200   Sell Stop:      +300
    Buy Limit:   +400   Sell Limit:     +500

  Collision detection:
    CheckMagicNumberCollision() in OnInit()
    Scans all open positions on account
    If same MagicNumber on different symbol → INIT_PARAMETERS_INCORRECT
    Prevents cross-symbol position confusion

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 35 — PHASE G INTEGRATION SPECIFICATION                      ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

35.1 PHASE G — G-INT.1 MODULE-TO-MODULE DATA FLOW MAP
═══════════════════════════════════════════════════════

  L1 Foundation provides to all layers:
    TickProcessor → currentBid, currentAsk, currentSpread per tick
    BarProcessor  → bar index on timeframe change
    TimerManager  → 500ms dispatch to all timer consumers

  L2 Data provides to L3 Decision:
    LevelDetector    → SK_SRLevel[50] array (level quality + scores)
    EMACalculator    → EMA9/34/50/200 on H1 (for trend alignment)
    ATRCalculator    → ATR(14) on primary TF (for spacing + volatility)
    PivotCalculator  → Classical/Fib/Camarilla pivot levels
    FibonacciEngine  → 5 Fibonacci levels from recent swing
    VolumeAnalyzer   → volume ratios vs N-period averages

  L3 Decision provides to L4 Execution:
    SignalGenerator  → SK_Signal struct with direction, confidence, pattern
    ConfidenceScorer → TradeConfidenceScore (0–100) per setup
    MarketRegimeDetector → g_Regime (BULL/BEAR/RANGING/VOLATILE)
    MLEngine         → MLScore (−30 to +30) or 0 if offline
    ExternalAI       → APIScore (−20 to +20) or 0 if disabled

  L4 Execution provides to L6 Recovery:
    EntryEngine   → filled positions (SK_GridPosition structs)
    GridEngine    → session state (SK_GridSession with totalLots, avgEntry)
    ExitEngine    → floating P&L per position, peakFavorablePrice

  L5 Safety provides to L4 Execution:
    SafetySystems → g_FCTier, g_NLState, g_EmergencyMode (blocks entries)
    DailyLossGuard → g_DailyLimitHit
    SpreadMonitor  → g_SpreadBlocked

  L6 Recovery provides to L5 Safety:
    HedgeManager   → hedge open/closed status, virtualPnL
    BreakevenEngine → breakevenActive flags per position

  L7 Reporting reads from all layers:
    PerformanceTracker → win rate, PF, Sharpe from SK_TradeRecord history
    ExportEngine       → generates CSV/HTML/ZIP from trade records
    AnalysisEngine     → generates text reports from L2/L3 data

  L8 Presentation reads from all layers:
    Dashboard   → reads all g_* global state for display
    TelegramBot → reads state for /status response + fires templates
    VoiceAlert  → triggered by events from any layer

35.2 PHASE G — G-INT.2 SEMI-AUTO MODE ARCHITECTURE
═════════════════════════════════════════════════════

  Semi-Auto Mode (SemiAutoMode = true in B7):

  Step 1: SignalGenerator detects qualifying signal (same as Auto Mode)
  Step 2: INSTEAD of executing → creates SK_SemiAutoSuggestion struct
    suggestionId = "SA-{YYYYMMDD}-{HHMMSS}-{SYMBOL}-{DIR}"
    All fields populated (direction, entry, TP, lots, confidence, pattern)
    expiresAt = TimeCurrent() + SemiAutoConfirmTimeoutSec (300s recommended)
    status = SA_PENDING

  Step 3: Dashboard overlay popup with:
    Trade details + confidence breakdown
    Countdown timer (T-30s: orange warning, T-10s: red + voice)
    3 buttons: [APPROVE] [REJECT] [SKIP]

  Step 4: Telegram T27 with inline keyboard:
    /approve [id]  /reject [id]  /skip [id]  /mute_1h

  Step 5: User response handling:
    APPROVE: Execute trade via normal EE_PlaceMarketOrder path
             entrySource = ENTRY_SEMI_AUTO_APPROVED
    REJECT:  Discard suggestion + 15-minute suppress for this level
    SKIP:    Discard + re-evaluate on next signal trigger
    TIMEOUT: Auto-discard + log + Telegram T38 notification

  Stats tracking:
    g_SA_TotalSuggestions, g_SA_ApprovedCount, g_SA_RejectedCount
    g_SA_SkippedCount, g_SA_TimeoutCount, g_SA_ApprovalRate
    Available via /semiautostats command

35.3 PHASE G — G-INT.3 DEMO MODE ARCHITECTURE
═══════════════════════════════════════════════

  Demo/Paper Trading (Mode 4):
    DemoAccount struct tracks virtual balance, virtual positions, virtual P&L
    State persisted in: MQL5/Files/SK_STOP_BOT/DemoState.bin
    All dashboard, Telegram, voice alerts fire normally (full feature test)
    Performance tracked separately: Demo Stats vs Live Stats
    Switch commands: /setdemo → Demo mode | /setlive → Live mode
    /resetdemo → clears all demo state and restarts at configured balance

35.4 PHASE H — REQUIRED FLOWCHARTS (55+ Diagrams)
════════════════════════════════════════════════════

  Trading Flows (15+):
    E001–E010 entry/exit cycles | E011/E012 BE directional
    E013/E014 hedge activation | E015/E018 shadow/micro recovery
    E016/E017 NL/FC prevention | E019/E020 level detect/invalidate
    E021–E025 pending trees | E026 CB emergency | E027 semi-auto

  Safety Flows (10+):
    Equity curve smoothing | 4-level equity protection path
    Spread block/resume (3-tick) | Daily loss guard | CB resume
    A3-032 4-tier margin | A3-031 5-state NL | Loss streak pause

  Dashboard Flows (10+):
    Panel update sequence | Glassmorphism toggle | Confirm dialog flows
    Emergency overlay | Semi-auto countdown | ANALYZE NOW popup

  Analysis Flows (10+):
    Template 10.1–10.7 generation paths | F.3 decision tree
    AE 10-state machine | Scheduled vs on-demand dispatch

  Infrastructure Flows (10+):
    News API 3-endpoint chain | Cache fallback sequence
    Export daily cycle | WebSocket polling write sequence
    ONNX model load/fail | External AI failover chain

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 36 — XAUUSD EVENT WALKTHROUGHS (KEY SCENARIOS)              ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

36.1 EVENT E001 — SUPPORT BOUNCE BUY ENTRY (XAUUSD)
═════════════════════════════════════════════════════

  Setup:
    Symbol:     XAUUSD | Support level: 4750.00 | Resistance: 4880.00
    Balance:    $10,000 | RiskPercentage: 1.5% | LotSize: 0.24

  12-Step Walkthrough:

  Step 01 — Level Detection:
    LevelDetector scans H1 bars → 4750.00 identified
    Touch count: 11 | Score: F1=22 F2=18 F3=14 F4=12 F5=15 F6=9 = 90/100
    Status: LEVEL_ARMED (above 40 threshold)

  Step 02 — Price approach:
    Bid falls to 4753.20 (enters touch zone: 4750–4780)
    Touch type: NEAR MISS (within 5 pips, +15 pts strength)
    Signal cooldown check: 60s since last BUY signal ✓

  Step 03 — Bounce detection:
    M15 lookback 5 bars: lowestLow = 4748.70 (brief pierce 1.30 pips)
    BounceDistance = 30 pips | current bid = 4753.20
    Bounce from low: (4753.20 − 4748.70) / 0.1 = 45 pips > 30 ✓
    Touch reclassified: PIERCE (brief pierce + reversal, +20 pts)

  Step 04 — Pattern detection:
    H1 bar -1: body = 28 pips, lower wick = 18 pips, upper = 4 pips
    Pattern: HAMMER (lower wick >= 2× body) | Confidence: 82%
    Pattern F5 score: 15 pts ✓

  Step 05 — Volume confirmation:
    M15 volume at touch bars: avg 195.8% of 50-bar avg
    VolumeThresholdPercent = 150% | 195.8% > 150% ✓
    F6 volume score: 10 pts ✓

  Step 06 — Final confidence calculation:
    TradeConfidenceScore = 90 + Confluence bonus (+5, 5 signals aligned)
    AdjustedConfidence = 95 (no ML/AI active)
    MinConfidenceThreshold = 70 | 95 >= 70 ✓

  Step 07 — 9-Gate Safety Check:
    Gate 1: g_EmergencyMode = false ✓
    Gate 2: dailyLoss = -$12.50 vs limit $500 ✓
    Gate 3: g_LossStreakPaused = false ✓
    Gate 4: g_FCTier = FC_WATCH, margin 1240% > 300% ✓
    Gate 5: gridLevel=1 ≤ MaxGridLevels=8 ✓
    Gate 6: drawdown 0.1% < 20% ✓
    Gate 7: spread = 1.8 pips ≤ MaxSpread=5 ✓
    Gate 8: lots=0.24 within [0.01, 2.0] ✓
    Gate 9: gridLevel=1 < 9, no high-risk gate ✓
    ALL 9 GATES PASS ✓

  Step 08 — Lot calculation:
    LOT_RISK_BASED: ($10,000 × 1.5%) / (10 pips × $1/pip XAUUSD)
    = $150 / $10 = 15.0 lots → exceeds MaxLotSize=2.0
    Final: min(15.0, MaxLotSize) = 0.24 lots (broker-rounded)

  Step 09 — Order placement:
    MqlTradeRequest: BUY, XAUUSD, 0.24 lots, Ask=4753.40
    TP = 4753.40 + 10×0.10 = 4754.40
    Magic = 1,220,001 | Comment = "SKBOT_BUYL1"
    result.retcode = TRADE_RETCODE_DONE ✓

  Step 10 — Position registration:
    EE_RegisterPosition: ticket=985199, gridLevel=1
    g_BuySession.entryPrice_L1 = 4753.40
    g_BuySession.spacingAtOpen = 10 (frozen)
    g_BuySession.activeCount = 1
    SK_SetState(S3_ACTIVE_TRADING)

  Step 11 — Notifications:
    Dashboard Panel 3: Updated (1 BUY position)
    Activity Log: "✅ Position opened: BUY 0.24 lots @ 4753.40"
    Telegram T01: "📗 BUY L1 | XAUUSD @ 4753.40\nTP: 4754.40 | Lots: 0.24 | Conf: 95%"
    Voice: "Buy position opened on Gold"

  Step 12 — Monitoring begins:
    ExitEngine monitors Bid >= 4754.40 for TP
    peakFavorablePrice tracking starts (currently 4753.20)
    HedgeManager monitors Bid <= (4753.40 − 30 pips) = 4750.40
    Next grid trigger: Bid <= 4753.40 − 10 pips = 4752.40

36.2 EVENT E003 — RESISTANCE REJECTION SELL ENTRY (XAUUSD)
════════════════════════════════════════════════════════════

  Setup:
    XAUUSD resistance: 4880.00 | Current price bid: 4877.30
    All confidence gates same logic as E001 but SELL direction

  Key SELL-specific differences:

  Touch Zone (SELL):
    isSellTouch = (bid <= resistance) AND (bid >= resistance − BounceDistance × pipSize)
    = bid <= 4880.00 AND bid >= 4850.00 (30 pip range below)
    4877.30 is within zone ✓

  Rejection measure (SELL):
    M15 lookback 5 bars: highestHigh = 4882.50
    SELL rejection = (4882.50 − 4880.00) / 0.1 = 25 pips (brief wick pierce)
    Touch type: PIERCE (1–5 pips through resistance) ✓

  Order (SELL):
    request.type = ORDER_TYPE_SELL
    request.price = SymbolInfoDouble(_Symbol, SYMBOL_BID) = 4877.30
    TP = 4877.30 − 10 pips = 4876.30
    Comment = "SKBOT_SELLL1"

  Pattern (SELL):
    SHOOTING STAR detected (long upper wick, small body at top)
    Confidence 78% → F5 score: 10 pts

  Hedge activation for SELL (breakthrough):
    If Ask >= (4877.30 + 30 pips) = 4880.30 → BUY hedge opens
    Comment: "HEDGE_BREAKOUT_B" | Magic: 1,220,101

36.3 EVENT E013 — SUPPORT BREAKTHROUGH → HEDGE (XAUUSD)
═════════════════════════════════════════════════════════

  Scenario: BUY grid open (L1=4753.40, L2=4752.40), price falls to 4723.40

  Breakthrough detection:
    Breakthrough price = L1_entry − HedgeBreakthroughPips × pipSize
    = 4753.40 − 30×0.1 = 4750.40
    Current Bid = 4723.40 < 4750.40 → BREAKTHROUGH CONFIRMED

  Hedge placement sequence:
    hedgeLots = g_BuySession.totalLots = 0.48 lots (0.24 × 2 levels)
    SELL hedge: 0.48 lots at Bid=4723.40
    TP: none (req.tp = 0.0 — no broker TP on hedge)
    Magic: 1,220,101 (+100 offset)
    Comment: "HEDGE_BREAKOUT_S"
    Net exposure: +0.48 BUY + -0.48 SELL = ~0.00 (fully hedged)

  Locked loss calculation:
    L1 floating: (4723.40 − 4753.40) × 10 × 0.24 = −$72.00
    L2 floating: (4723.40 − 4752.40) × 10 × 0.24 = −$69.60
    Total locked at hedge: −$141.60

  State changes:
    g_BuySession.hedgeActive = true
    SK_SetState(S4_HEDGE_ACTIVE)
    TradingMode → MANUAL (clear auto signals)
    Telegram T13: "⚠️ HEDGE SELL | XAUUSD BUY grid breakthrough"
    Voice CRITICAL: "Hedge activated on Gold"
    Dashboard P5: "HEDGE ACTIVE -$141.60 locked"

  Recovery path (if micro hedge enabled):
    MicroHedgeDivisor=3 → Step 1 closes 0.16 lots of hedge
    At 4726.40 (+3 pips from hedge open):
    Step 1 hedgeClose PnL = (4723.40 − 4726.40) × 10 × 0.16 = −$4.80
    BUY L2 close PnL = (4726.40 − 4752.40) × 10 × 0.24 = −$62.40
    Net step 1: −$67.20 (reduced from −$141.60 locked)

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 37 — PRE-CODING EXEC CHECKLIST (16 STEPS — DETAILED)        ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

37.1 OVERVIEW
═════════════

  Execute ALL 16 steps on the 4 foundation merged files BEFORE writing any .mq5 code.
  Estimated time: 2–4 hours. These fix known compile errors and runtime crashes.

  Foundation merged files to edit:
    PART-FOUNDATION-01 Merged(Part 1+2+3).txt
    PART-FOUNDATION-02 Merged(Part 4+5+6).txt
    PART-FOUNDATION-03 Merged(Part 7A+7B).md
    PART-FOUNDATION-04 Merged(Part 8A+8B).md

37.2 COMPILE-ERROR FIXES (EXEC-01 to EXEC-05)
═══════════════════════════════════════════════

  EXEC-01: Rename P003→P005 and P004→P006 in Merged-01
  ─────────────────────────────────────────────────────
    Location: PART-FOUNDATION-01, approximately lines 428 and 501
    Find:    "COMPONENT-P003" → Replace: "COMPONENT-P005"
    Find:    "COMPONENT-P004" → Replace: "COMPONENT-P006"
    Verify:  grep "COMPONENT-P003\|COMPONENT-P004" → 0 results
    Also:    Any references to "P003" as "Buy Limit Tree" → change to "P007"
             Any references to "P004" as "Sell Limit Tree" → change to "P008"

  EXEC-02: Remove duplicate ATRPeriod declaration from G.13 Category 7
  ─────────────────────────────────────────────────────────────────────
    Location: PART-FOUNDATION-04, G.13 Category 7 (search for second ATRPeriod)
    Action:  Delete the entire duplicate input line
    Keep:    The FIRST declaration in G.13 Category 5 (or wherever the authoritative one is)
    Verify:  grep -c "input int ATRPeriod\|input.*ATRPeriod" → exactly 1 result

  EXEC-03: Remove duplicate EnableDynamicTP declaration from G.13 Category 7
  ──────────────────────────────────────────────────────────────────────────
    Location: PART-FOUNDATION-04, G.13 Category 7
    Action:  Delete the duplicate EnableDynamicTP input line
    Keep:    The first declaration in Category 4
    Verify:  grep -c "input bool EnableDynamicTP" → exactly 1 result

  EXEC-04: Remove bare BreakthroughThreshold — keep HedgeBreakthroughThreshold only
  ─────────────────────────────────────────────────────────────────────────────────
    Find:    Lines with "BreakthroughThreshold" NOT preceded by "Hedge"
    Action:  Delete or rename bare form → only "HedgeBreakthroughThreshold" permitted
    Verify:  grep "BreakthroughThreshold" | grep -v "Hedge" → 0 results

  EXEC-05: Remove all MQL4 syntax from all 4 merged files
  ────────────────────────────────────────────────────────
    Complete replacement table:
    ┌────────────────────────────────┬──────────────────────────────────────┐
    │ MQL4 (remove)                  │ MQL5 (replace with)                  │
    ├────────────────────────────────┼──────────────────────────────────────┤
    │ OP_BUY                         │ ORDER_TYPE_BUY                       │
    │ OP_SELL                        │ ORDER_TYPE_SELL                      │
    │ OP_BUYSTOP                     │ ORDER_TYPE_BUY_STOP                  │
    │ OP_SELLSTOP                    │ ORDER_TYPE_SELL_STOP                 │
    │ OP_BUYLIMIT                    │ ORDER_TYPE_BUY_LIMIT                 │
    │ OP_SELLLIMIT                   │ ORDER_TYPE_SELL_LIMIT                │
    │ OrderSelect(                   │ PositionSelectByTicket(              │
    │ OrderProfit()                  │ PositionGetDouble(POSITION_PROFIT)   │
    │ OrderLots()                    │ PositionGetDouble(POSITION_VOLUME)   │
    │ OrderOpenPrice()               │ PositionGetDouble(POSITION_PRICE_OPEN)│
    │ OrderStopLoss()                │ PositionGetDouble(POSITION_SL)       │
    │ OrderTakeProfit()              │ PositionGetDouble(POSITION_TP)       │
    │ OrderMagicNumber()             │ PositionGetInteger(POSITION_MAGIC)   │
    │ OrderComment()                 │ PositionGetString(POSITION_COMMENT)  │
    │ OrderSymbol()                  │ PositionGetString(POSITION_SYMBOL)   │
    │ ArrowColor:                    │ [DELETE this field entirely]         │
    └────────────────────────────────┴──────────────────────────────────────┘
    Verify: grep -E "OP_BUY|OP_SELL|OrderSelect|ArrowColor" all 4 files → 0 results

37.3 RUNTIME-CRASH FIXES (EXEC-06 to EXEC-10)
═══════════════════════════════════════════════

  EXEC-06: Fix B3-004 double-label and insert B3-006 BrokerCommission
  ──────────────────────────────────────────────────────────────────────
    Problem: Both DailyLossLimitPercentage and MaxSpread labeled as "B3-004"
    Fix:
      B3-004 = DailyLossLimitPercentage (keep)
      B3-005 = MaxSpread (correct to B3-005)
      INSERT after B3-005: "B3-006 BrokerCommission" with default 0.0 and range 0–50 $/lot
    Verify: Parameter sequence B3-001 through B3-006 is unique and ordered

  EXEC-07: Fix MaxSpread validator in Merged-04 (2 locations)
  ─────────────────────────────────────────────────────────────
    Search for: if(MaxSpread < 2 || MaxSpread > 20)
    Location 1: Merged-04 approximately line 3745
    Location 2: Merged-04 approximately line 8755
    Replace with: if(MaxSpread < 0 || MaxSpread > 50)
    Verify: grep "MaxSpread > 20" all files → 0 results

  EXEC-08: Apply global pipSize fix throughout all merged files
  ──────────────────────────────────────────────────────────────
    Add at top of Merged-04 (OnInit or global scope):
      double g_PipSize;  // declared globally
    Populate in OnInit():
      g_PipSize = (_Digits==5 || _Digits==3) ? _Point*10 : _Point;

    Replace ALL instances of:
      _Point × GridSpacing    → g_PipSize × GridSpacing
      _Point × TakeProfit     → g_PipSize × TakeProfit
      _Point × BounceDistance → g_PipSize × BounceDistance
      _Point × HedgeBreakthroughPips → g_PipSize × HedgeBreakthroughPips
    Also: Any formula using Point (without underscore)

    Verify: grep "GridSpacing \* _Point\|\* Point" → 0 results

  EXEC-09: Remove conflicting breakeven formula from Merged-04
  ─────────────────────────────────────────────────────────────
    Search: Merged-04 approximately line 1246 (inverted BE formula)
    Old wrong formula: fires when price FALLS for BUY (wrong direction)
    Action: Delete the old formula entirely
    Keep: Only the directional peak-tracking formula pattern (per Section 4.4.3)
    Verify: Only one breakeven evaluation block exists per direction

  EXEC-10: Wire Sharpe ratio into G3.01 adaptive review function
  ──────────────────────────────────────────────────────────────
    Location: G3.01 weekly review function in Merged-04
    Problem: weekSharpe field declared in AdaptiveSnapshot struct but
             Perf_GetSharpeRatio() function is never called (dead wire)
    Fix — add exactly ONE line at end of G3.01 review function:
      adaptiveReview.weekSharpe = Perf_GetSharpeRatio();
    Verify: grep "weekSharpe.*=.*GetSharpe\|Sharpe.*weekSharpe" → 1 result

37.4 PARAMETER INSERTIONS (EXEC-11 to EXEC-13)
═══════════════════════════════════════════════

  EXEC-11: Insert all 38 missing parameters into Merged-01 parameter blocks
  ─────────────────────────────────────────────────────────────────────────
    Using CANONICAL SHORT NAMES (not alternative long forms):

    Insert to B2 group (after existing B2 params):
      ScanM15, ScanM30, ScanH1, ScanH4, ScanD1 (bool, all default true)
      MinTouchesRequired (int, default 3)
      EnablePatternDetection (bool, default true)
      EnableVolumeConfirmCheck (bool, default true)
      VolumeThresholdPercent (int, default 150)
      EnableTrendBooster (bool, default false)
      TrendBoosterMultiplier (double, default 1.25)
      [ATRPeriod already exists — cross-reference only, DO NOT add again]

    Insert to B3 group:
      MaxDrawdownPercent (double, default 20.0) — insert BEFORE first B3 param
      BrokerCommission (double, default 0.0) — insert AFTER MaxSpread

    Insert to B4 group (add all 11 new B4 params):
      MaxSlippage (int, default 3)
      TradeComment (string, "SKBOT_v5")
      ServerTimezone (int, default 2)
      DaylightSavingAdjust (bool, true)
      LogLevel (ENUM_SK_LOG_LEVEL, LOG_INFO)
      LogToFile (bool, true)
      BackupIntervalHours (int, 24)
      ExportPath (string, "SK_STOP_BOT\\")
      AutoProfileLoad (string, "")
      DayResetHour (int, 0)
      EnableHighRiskGridMode (bool, false)
      EnableExtremeRiskGridMode (bool, false)   ← NEW — needed for L17–L20

    Insert to B5 group:
      PushNotifications (bool, false)
      EmailAlerts (bool, false)
      AlertOnTradeOpen, AlertOnTPHit, AlertOnSLHit, AlertOnBreakeven, AlertOnDailyLimit (all bool true)
      EmailSMTP, EmailPort, EmailUser, EmailPassword (with password NEVER_LOG comment)

  EXEC-12: Insert B6 External AI parameters into a new B6 group
  ─────────────────────────────────────────────────────────────
    EnableExternalAI (bool, false)
    AIProviderPrimary (int, 1)
    AIProviderSecondary (int, 2)
    AnthropicAPIKey (string, "") — NEVER LOG
    OpenAIAPIKey (string, "") — NEVER LOG
    GeminiAPIKey (string, "") — NEVER LOG
    OllamaEndpoint (string, "http://localhost:11434/api/chat")
    OllamaModel (string, "llama3.3")
    MaxAPICallsPerDay (int, 20)
    MaxAPIBudgetUSD_Daily (double, 2.00)
    APICallCooldownMinutes (int, 15)
    OnlyCallOnHighConfidence (bool, true)
    AIRequestTimeoutMS (int, 8000)
    AIModel_Claude (string, "claude-sonnet-4-6")

  EXEC-13: Insert B7 ML Engine parameters into a new B7 group
  ─────────────────────────────────────────────────────────────
    EnableMLEngine (bool, false)
    EnableML05Override (bool, false)
    MinCrossPairExposureToVeto (double, 0.10)
    ML01_ModelPath (string, "models\\ml01_pattern_prob.onnx")
    ML02_ModelPath (string, "models\\ml02_regime.onnx")
    ML03_ModelPath (string, "models\\ml03_timing.onnx")
    ML04_ModelPath (string, "models\\ml04_level_reliability.onnx")
    ML05_ModelPath (string, "models\\ml05_volatility.onnx")
    [ML-06 and ML-07 are built-in — no paths needed]

37.5 NAMING CANONICALIZATION (EXEC-14)
═══════════════════════════════════════

  EXEC-14: Grep-replace all non-canonical names throughout ALL 4 merged files
  ─────────────────────────────────────────────────────────────────────────────

  ┌─────────────────────────────┬──────────────────────────────────────────┐
  │ Old Name (find)             │ Canonical Name (replace with)            │
  ├─────────────────────────────┼──────────────────────────────────────────┤
  │ MinTouchCount               │ MinTouchesRequired                       │
  │ ScanTimeframeM15            │ ScanM15                                  │
  │ ScanTimeframeM30            │ ScanM30                                  │
  │ ScanTimeframeH1             │ ScanH1                                   │
  │ ScanTimeframeH4             │ ScanH4                                   │
  │ ScanTimeframeD1             │ ScanD1                                   │
  │ MinConfidence               │ MinConfidenceThreshold                   │
  │ ATRMultiplier               │ ATRLotMultiplier                         │
  │ VolumeThresholdPct          │ VolumeThresholdPercent                   │
  │ BreakthroughThreshold       │ HedgeBreakthroughThreshold               │
  │ MicroHedgeRecoveryThreshold │ MicroHedgeDivisor                        │
  └─────────────────────────────┴──────────────────────────────────────────┘

  Verify each: grep "[old_name]" all 4 merged files → 0 results
  Log: Create rename_audit.txt listing every file + line where rename occurred

37.6 ANALYSIS ENGINE FIXES (EXEC-15 to EXEC-16 — Deferred to Week 10)
═══════════════════════════════════════════════════════════════════════

  These two steps are safe to defer until Sprint 8 (Week 10).
  They do NOT block any trading functionality. Defer if pressed for time.

  EXEC-15: Expand 5 ellipsis instances in Foundation Part 07A/07B
  ──────────────────────────────────────────────────────────────────
    Locations (exact line numbers from forensic analysis):
      Part 07A line 1083:  "..." in Template 10.1 Section 1.7
      Part 07A line 1849:  "..." in Template 10.3 subsection
      Part 07A line 4131:  "..." in Template 10.5 content
      Part 07A line 6116:  "..." in Template 10.6 Section 10.6.4
      Part 07B line 26428: "..." in Template 10.7 Section 10.7.9

    Action: Expand each ellipsis to complete the sentence/paragraph
    Based on context from neighboring content + specification intent
    Verify: grep "\.\.\." Part-07A Part-07B → 0 results

  EXEC-16: Replace all 87 {PLACEHOLDER} tokens in Foundation Part 07A
  ─────────────────────────────────────────────────────────────────────
    Total confirmed: 87 {PLACEHOLDER} tokens in Part 07A analysis templates
    Replacement source: Use ERR-001 mapping table from Claude AI gap closure
                        + Section 4.4.2 (Template variable reference)
    Common replacements:
      {SYMBOL}           → _Symbol output
      {CURRENT_PRICE}    → current Bid formatted
      {CONFIDENCE_SCORE} → TradeConfidenceScore formatted
      {GRID_LEVEL}       → current active grid level
      {ANALYSIS_TIME}    → current UTC timestamp
      {ATR_CURRENT}      → ATR(14) current value in pips
    Verify: grep "{[A-Z_]{3,}}" Part-07A → 0 results

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 38 — GLASSMORPHISM COLOR SYSTEM (DS-COLOR TOKENS)            ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

38.1 COMPLETE DS-COLOR TOKEN SET (DS-COLOR-001 to DS-COLOR-020)
════════════════════════════════════════════════════════════════

  From Perplexity Part1 ERR-010 (unique — not in Claude AI series):

  Background tokens:
    DS-COLOR-001: BG-Primary     = #0D1117  (very dark — chart background)
    DS-COLOR-002: BG-Panel       = #161B22  (dark — panel fill)
    DS-COLOR-003: BG-Glass       = rgba(22,27,34,0.85) (glass with transparency)
    DS-COLOR-004: BORDER-Glass   = rgba(255,255,255,0.08) (subtle white border)

  Text tokens:
    DS-COLOR-005: TEXT-Primary   = #E6EDF3  (near-white — main text)
    DS-COLOR-006: TEXT-Secondary = #8B949E  (gray — secondary labels)
    DS-COLOR-007: TEXT-Muted     = #484F58  (dark gray — disabled/muted)

  Accent tokens:
    DS-COLOR-008: ACCENT-Green   = #3FB950  (profit, success)
    DS-COLOR-009: ACCENT-Red     = #F85149  (loss, error, danger)
    DS-COLOR-010: ACCENT-Blue    = #58A6FF  (info, links)
    DS-COLOR-011: ACCENT-Orange  = #D29922  (warning, caution)
    DS-COLOR-012: ACCENT-Purple  = #BC8CFF  (critical, emergency)
    DS-COLOR-013: ACCENT-Cyan    = #39D353  (active status, live)

  Structure tokens:
    DS-COLOR-014: GRID-Line      = #21262D  (subtle dividers)
    DS-COLOR-015: SHADOW-Glass   = rgba(0,0,0,0.3) (panel shadow)

  State highlight tokens:
    DS-COLOR-016: HIGHLIGHT-Profit  = #1C2B1F  (green-tinted row BG for profit)
    DS-COLOR-017: HIGHLIGHT-Loss    = #2D1B1B  (red-tinted row BG for loss)
    DS-COLOR-018: HIGHLIGHT-Neutral = #1B1F2A  (blue-tinted row BG for neutral)

  Status tokens:
    DS-COLOR-019: STATUS-Active  = #3FB950  (same as ACCENT-Green — EA running)
    DS-COLOR-020: STATUS-Paused  = #D29922  (same as ACCENT-Orange — EA paused)

  MQL5 color equivalents (code declarations):
    DS_COL_BG_PANEL    = C'22,27,34'     // rgba(22,27,34) → MT5 C' format
    DS_COL_PROFIT      = C'63,185,80'    // #3FB950
    DS_COL_LOSS        = C'248,81,73'    // #F85149
    DS_COL_WARNING     = C'210,153,34'   // #D29922
    DS_COL_INFO        = C'88,166,255'   // #58A6FF
    DS_COL_CRITICAL    = C'188,140,255'  // #BC8CFF
    DS_COL_TEXT_PRIMARY   = C'230,237,243' // #E6EDF3
    DS_COL_TEXT_SECONDARY = C'139,148,158' // #8B949E
    DS_COL_GRID_LINE      = C'33,38,45'    // #21262D

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 39 — COMPLETE DOCUMENT INVENTORY (ALL 147 FILES)            ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

39.1 DOCUMENT GROUPS
═════════════════════

  GROUP A — ROOT STRATEGY FILES (3 files):
    Strategy.txt (13 lines — original user query)
    Updated_Strategic_Plan.txt (394 lines)
    Command.txt (1 line — master mandate)

  GROUP B — MQL5 SOURCE CODE (20 files):
    SK_STOP_BOT.mq5 (806 lines — main EA file)
    SK_STOP_BOT_Parameters.mqh (236 lines)
    SK_STOP_BOT_Core.mqh (608 lines)
    SK_STOP_BOT_EntryEngine.mqh (547 lines)
    SK_STOP_BOT_GridEngine.mqh (396 lines)
    SK_STOP_BOT_ExitEngine.mqh (531 lines)
    SK_STOP_BOT_SafetySystems.mqh (682 lines)
    SK_STOP_BOT_HedgeManager.mqh (603 lines)
    SK_STOP_BOT_SignalGenerator.mqh (505 lines)
    SK_STOP_BOT_LevelDetector.mqh (625 lines)
    SK_STOP_BOT_AdaptiveLearning.mqh (860 lines)
    SK_STOP_BOT_AnalysisEngine.mqh (1039 lines)
    SK_STOP_BOT_Dashboard.mqh (561 lines)
    SK_STOP_BOT_ExportEngine.mqh (646 lines)
    SK_STOP_BOT_ExternalAI.mqh (618 lines)
    SK_STOP_BOT_MLEngine.mqh (1281 lines)
    SK_STOP_BOT_NewsCalendar.mqh (587 lines)
    SK_STOP_BOT_PendingTrees.mqh (508 lines)
    SK_STOP_BOT_Telegram.mqh (918 lines)
    SK_STOP_BOT_WebSocket.mqh (415 lines)
    TOTAL MQL5: ~11,763 lines of production code

  GROUP C — MERGED FOUNDATION PARTS (4 files):
    PART-FOUNDATION-01 Merged(Part 1+2+3).txt (4,348 lines / 187 KB)
    PART-FOUNDATION-02 Merged(Part 4+5+6).txt (522 KB)
    PART-FOUNDATION-03 Merged(Part 7A+7B).md (1.58 MB — largest file)
    PART-FOUNDATION-04 Merged(Part 8A+8B).md (442 KB)

  GROUP D — PERPLEXITY ORIGINAL FOUNDATION (25 files):
    PART-FOUNDATION-01 through PART-FOUNDATION-08B
    Verification Report 1, Verification Report 2
    Core_Consolidated_Plan.txt (7,822 lines)
    1.md, 2.md, 3.md (original gap analysis docs)
    R&D PART-03-COMPLETE.txt, prepare_strategic_plan.md (6753 lines)

  GROUP E — DASHBOARD SPECS (5 files):
    Dashboard_Conversion_Documentation.md (712 lines)
    PART-04-COMPLETION-PANELS-6-9.txt (810 lines)
    now_check_attached_parts.md (630 lines)
    RESPONSE 2 PRIORITY 2.md (1344 lines)
    Design Prospectus (various)

  GROUP F — PERPLEXITY GAP CLOSURE (25 files):
    SK_EA_Part1 through SK_EA_Part8C
    SK_EA_Part5A through SK_EA_Part5D (event walkthroughs)
    SK_EA_Part7 (Adaptive + FSM)
    SK_EA_Part8A_12WeekRoadmap, SK_EA_Part8B_QA, SK_EA_Part8C_Deployment
    SK_EA_Part8_Conflicts, SK_EA_Part8_Superseded_Register

  GROUP G — TELEGRAM TEMPLATES (8 files):
    PART-05-CONTINUATION.md (1181 lines)
    PART-06-COMPLETE_01 through PART-06-COMPLETE_08 (6 files, 9,000+ lines total)

  GROUP H — CLAUDE AI GAP CLOSURE (11 files):
    SK_EA_PART01 through SK_EA_PART11
    (Parts 1–11 of the Claude AI Gap Closure series)

  GROUP I — CLAUDE AI VERIFICATION FILES (9 files):
    SK_EA_MASTER_FORENSIC_COMPLETION_REPORT.md
    SK_EA_COMPLETE_GAP_CLOSURE_CODING_BASELINE.md
    SK_EA_PRECODING_AUDIT_CLAUDE_CODE_MANIFEST.md
    SK_EA_PART02A_CORRECTIONS_ACCURACY_AUDIT.md
    SK_EA_PART02A_PARAMETER_COMPLETIONS.md
    SK_EA_PART02B_CORRECTED_AI_ML_ARCHITECTURE.md
    SK_EA_PART02B_ADVANCED_AI_ML_SYSTEM.md
    SK_EA_FORENSIC_ANALYSIS.md
    SK_EA_Master_Gap_Closure_Precision_Baseline.md
    SK_MASTER_CONSOLIDATED_ALL_REPORTS.md (2.9MB)
    Analysis verification 1.md (2.2MB — contains images)

  GROUP J — BUY STOP R&D (varies):
    Multiple R&D research documents in BUYSELL STOP/R&D folder

  TOTALS:
    Source files read: 147
    Total content: ~13.5 million characters across all files
    MQL5 code lines: ~11,763 (production code)
    Specification lines: ~85,000+ (all documentation)
    Batches to read all: 21 batches (Batch 1 through Batch 21)
    Unique findings captured: 21 batch addition documents

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 40 — CODING PRIORITY SEQUENCE (CANONICAL)                   ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

40.1 FILE CREATION ORDER (From Claude Code Manifest)
═════════════════════════════════════════════════════

  Load in this order to avoid forward-reference compile errors:

  PHASE 0 — Execute 16 EXEC steps on foundation merged files (2–4 hours)

  PHASE 1 — Core types (must compile first):
    1. Defines.mqh         — All #define constants
    2. Enums.mqh           — All 13 enums
    3. Structs.mqh         — All 9 structs (depends on enums)
    4. GlobalState.mqh     — All 38 global variable declarations

  PHASE 2 — Infrastructure (depends on Phase 1):
    5. Parameters.mqh      — All 104 inputs + g_P_* init + Update Engine
    6. Logger.mqh          — Log levels + file output
    7. PersistenceLayer.mqh— GlobalVariable save/load
    8. TimerManager.mqh    — 500ms dispatch table

  PHASE 3 — Data layer (depends on Phase 1–2):
    9. ATRCalculator.mqh
    10. EMACalculator.mqh
    11. VolumeAnalyzer.mqh
    12. BarDataCache.mqh

  PHASE 4 — Detection (depends on Phase 1–3):
    13. LevelDetector.mqh
    14. TrendlineDetector.mqh
    15. PivotCalculator.mqh
    16. FibonacciEngine.mqh

  PHASE 5 — Decision (depends on Phase 1–4):
    17. PatternDetector.mqh
    18. ConfidenceScorer.mqh
    19. MarketRegimeDetector.mqh
    20. SignalGenerator.mqh

  PHASE 6 — Execution (depends on Phase 1–5):
    21. LotSizingEngine.mqh
    22. EntryEngine.mqh
    23. GridEngine.mqh
    24. ExitEngine.mqh
    25. PendingTrees.mqh

  PHASE 7 — Safety (depends on Phase 1–6):
    26. HedgeManager.mqh
    27. SafetySystems.mqh

  PHASE 8 — Adaptive (depends on Phase 1–7):
    28. AdaptiveLearning.mqh

  PHASE 9 — Infrastructure (depends on Phase 1–8):
    29. NewsCalendar.mqh
    30. ExportEngine.mqh
    31. WebSocket.mqh

  PHASE 10 — Interface (depends on all previous):
    32. Dashboard.mqh
    33. Telegram.mqh
    34. VoiceAlert.mqh
    35. AnalysisEngine.mqh

  PHASE 11 — Optional AI/ML (depends on all):
    36. MLEngine.mqh
    37. ExternalAI.mqh

  PHASE 12 — Main file (last):
    38. SK_STOP_BOT.mq5    — includes all above, implements all event handlers

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 41 — FINAL MASTER CHECKLIST (ZERO-MISS VERIFICATION)        ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

41.1 PRE-CODING VERIFICATION (✓ all before writing first .mq5 file)
══════════════════════════════════════════════════════════════════════

  □ EXEC-01: P003→P005, P004→P006 renamed in Merged-01
  □ EXEC-02: ATRPeriod single declaration only
  □ EXEC-03: EnableDynamicTP single declaration only
  □ EXEC-04: Bare BreakthroughThreshold removed
  □ EXEC-05: All MQL4 syntax removed from all 4 merged files
  □ EXEC-06: B3-004 fixed, B3-006 BrokerCommission inserted
  □ EXEC-07: MaxSpread validator corrected (0–50 range)
  □ EXEC-08: pipSize formula applied globally
  □ EXEC-09: Wrong breakeven formula removed from Merged-04
  □ EXEC-10: Sharpe ratio wired in G3.01
  □ EXEC-11: 38 missing parameters inserted with canonical names
  □ EXEC-12: B6 External AI parameters inserted
  □ EXEC-13: B7 ML Engine parameters inserted
  □ EXEC-14: All non-canonical names grep-replaced

41.2 CODING COMPLETENESS CHECKLIST (✓ before QA begins)
═════════════════════════════════════════════════════════

  Architecture:
  □ 8-layer architecture implemented (not 5-layer)
  □ 9-state FSM (S0–S8) with GlobalVariable persistence
  □ SK_SetState() no-op on duplicate transitions
  □ Update Engine patch system functional
  □ pipSize global computed in OnInit() (NEVER use _Point directly)

  Parameters:
  □ All 104 input parameters declared (B1–B9 + B7-EXT)
  □ All g_P_* effective cache vars initialized from inputs
  □ Params_ValidateOnInit() returns INIT_PARAMETERS_INCORRECT on any violation
  □ Magic number collision detection runs at startup

  Trading Logic:
  □ BUY entries use Ask price | SELL entries use Bid price
  □ Grid trigger: BUY falls | SELL rises (sequential L1→L20)
  □ spacingAtOpen frozen at L1 open, all L2–L20 use frozen value
  □ Per-level lot escalation: MathPow(1.10/1.15/1.20, level) formula
  □ L9–L12 require EnableHighRiskGridMode=true + 300% margin
  □ L17–L20 require EnableExtremeRiskGridMode + 400% margin + 60s Telegram confirm
  □ L17+ places SK_SetState(S6_SAFETY_FREEZE) automatically

  Exit Engine:
  □ XE_PosState cache (44-entry) persists peakFavorablePrice across ticks
  □ Cache restore order: Apply → TP check → Apply again → BE check → Save → Prune
  □ Directional BE: BUY tracks highest Bid | SELL tracks lowest Bid
  □ Gap cascade detection (multiple TPs in one tick → T31 template)
  □ Session reset: all positions closed → g_BuySession/g_SellSession zeroed → S1_IDLE

  Safety Systems:
  □ 9-gate EE_SafetyGateCheck() runs before EVERY order
  □ FC_FREEZE tier: ONLY blocks new entries (doesn't close existing)
  □ FC_FORCE: requires 30-second timer from DERISK (SS_FC_FORCE_DELAY_SEC=30)
  □ CB default: KEEP_OPEN=true (positions stay open, only new entries blocked)
  □ CB resume code: 6-char alphanumeric, no ambiguous 0/O/1/I
  □ CB state: persists in circuit_breaker.json across EA restart
  □ Spread: 3-tick consecutive normalization for resume (not 1-tick)
  □ Loss streak pause: 3600 seconds (1 hour) — code value wins over 30-min spec

  Hedge System:
  □ Hedge breakthrough: tick-based (NOT H1-bar-close) — CFC-07
  □ Breakthrough measured from L1 ENTRY PRICE (not S/R level)
  □ Hedge MagicNumber = BaseMagicNumber + 100
  □ Hedge comment: "HEDGE_BREAKOUT_S" or "HEDGE_BREAKOUT_B"
  □ No broker TP on hedge: req.tp = 0.0
  □ MicroHedgeDivisor=3: 33.3% per step (NOT 25%)
  □ Micro step cooldown: HM_MICRO_STEP_COOLDOWN = 60 seconds

  Pending Trees:
  □ P007=Buy Limit, P008=Sell Limit (NOT P003/P004)
  □ Base invalidation: 4× GridSpacing (NOT 3×) — CFC-12
  □ All trees default GTC: req.expiration = 0
  □ Fill detection: OnTradeTransaction() DEAL_ENTRY_IN → EE_RegisterPosition()
  □ Volume gate: require >120% volume at breakout before placing stop trees

  Dashboard:
  □ 13 panels (AUTH-03) — not 9, 10, or 12
  □ 12 toggles — Toggle 10=NoLoss, Toggle 11=ForceClose, Toggle 12=Adaptive
  □ DB_PANEL_WIDTH = 280 pixels (code constant)
  □ 3-tick update throttle (g_DB_UpdateEvery = 3)
  □ Glassmorphism toggle: Dashboard_Destroy() + Dashboard_Init() (full rebuild)

  Telegram:
  □ 70 commands (AUTH-04) — verified sum across all categories
  □ 51 templates (AUTH-05) — T01 (index 0) through T51 (index 50)
  □ T50=Error (index 49), T51=Startup (index 50)
  □ Poll interval: 10 seconds
  □ T27 includes inline keyboard for semi-auto (/approve /reject /skip)

  Export:
  □ trades.csv: 23 columns (CFC-15 — code wins over 18-column spec)
  □ close_reason: exactly 13 values
  □ WebSocket: file-polling only (CFC-17) — NOT TCP server in v5.0

  ML/AI:
  □ EnableMLEngine = false (default) — AUTH-08
  □ Missing ONNX → score = 0, trading continues (AUTH-13)
  □ External AI failure → score = 0, trading continues (AUTH-12)
  □ API keys never logged anywhere
  □ Budget tracked in GlobalVariables (survives MT5 restart)
  □ ML-05: direct override to g_P_GridSpacing/g_P_TakeProfit (not score)
  □ ML-07 veto: |correlation| > 0.80 AND other pair exposed

41.3 PRE-BACKTEST GATE (Before any live/demo deployment)
═════════════════════════════════════════════════════════

  □ All 27 unit tests PASS (0 failures allowed)
  □ All 8 integration tests PASS
  □ BT-01: 2020–2025 H1 Manual → PF ≥ 1.40, MaxDD ≤ 15%, WinRate ≥ 65%
  □ BT-02: 2020–2025 H1 Auto → same targets
  □ BT-03: 2020–2025 H4 Auto → PF ≥ 1.60, MaxDD ≤ 10%
  □ BT-08: 2024–2025 volatile → PF ≥ 1.40, MaxDD ≤ 13%
  □ Zero crashes in 5-day demo run
  □ All 13 dashboard panels visible and updating correctly
  □ All 70 Telegram commands respond correctly
  □ All 51 templates fire at expected events
  □ Adaptive engine adjusts at least one parameter after day 2 of demo

41.4 PRODUCTION GO-LIVE GATE
══════════════════════════════

  □ Demo→Live 15-item checklist completed (see Section 31 in Part 5)
  □ VPS: 4 CPU / 8GB RAM / SSD / < 10ms latency to broker
  □ MT5 WebRequest URLs: all 5+ provider URLs whitelisted
  □ Paper trading: 5 consecutive days profitable
  □ Max recommended live lot: 50% of backtested optimal
  □ DailyLossLimit: 50% of backtested optimal
  □ Emergency stop command tested and confirmed working
  □ Telegram alerts received on live account startup

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         ████ END OF MASTER STRATEGY DOCUMENT — ALL 6 PARTS ████        ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

DOCUMENT SERIES SUMMARY:
  Part 1: Project Identity | Authority Hierarchy | Core Strategy | Entry/Grid | Exit | Hedge
  Part 2: Confidence Scoring | Patterns (40) | Level Detection | Safety Systems | Params (104)
  Part 3: Dashboard (13 panels) | Telegram (70 cmds) | Templates (51) | Voice | Infrastructure | AI Analysis Engine
  Part 4: ML Intelligence (7 models) | External AI | MQL5 Structs+Enums | 9-State FSM | Cross-Feature | Update Engine
  Part 5: 12-Week Roadmap | QA (27 unit tests) | Backtest Matrix (10 runs) | Deployment | Conflict Log | Code Fixes
  Part 6: Section 7 Registries | Phase G Integration | XAUUSD Walkthroughs | 16 EXEC Steps | Color Tokens | Final Checklist

TOTAL DOCUMENT SIZE (all 6 parts combined):
  Parts 1+2+3B+4+5+6: Approximately 6,800+ lines | ~465KB raw text
  Source authority: 147 files | 21 reading batches | 5,539 lines MQL5 code verified

ZERO DATA LOSS — Every finding from all 147 source files is captured.
READY FOR CODING — Execute 16 EXEC steps, then begin Sprint 1.
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
