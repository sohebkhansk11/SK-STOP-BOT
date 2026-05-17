# ████████████████████████████████████████████████████████████████████████
# SK STOP BOT — COMPLETE MASTER STRATEGY & DEVELOPMENT DOCUMENT
# PART 5 OF 6 — 12-Week Roadmap | QA Framework | Backtest Matrix |
#               MT5 Deployment | Historical Conflict Register
# ████████████████████████████████████████████████████████████████████████

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 29 — 12-WEEK IMPLEMENTATION ROADMAP (COMPLETE)         ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

29.1 FILE STRUCTURE (Week 1 Canonical — SK_EA_Part8A)
═══════════════════════════════════════════════════════

  SR_Grid_EA_v5/
  ├── Include/
  │   ├── Defines.mqh           — #define constants (SK_EA_BUILD, SK_MAX_*, etc.)
  │   ├── Structs.mqh           — all 9 (or 14 per Part8A) struct definitions
  │   ├── Enums.mqh             — all 13 enum definitions
  │   └── GlobalState.mqh       — all 38 global variable declarations
  ├── Modules/
  │   ├── Logger.mqh            — log levels, file+console output
  │   ├── PersistenceLayer.mqh  — GlobalVariables + FileIO state save/load
  │   ├── TimerManager.mqh      — 500ms dispatch table
  │   ├── TradeEventHandler.mqh — OnTradeTransaction fill detection
  │   ├── LevelDetector.mqh     — 5-TF S/R scanning + clustering
  │   ├── SignalGenerator.mqh   — confidence scoring + pattern confirmation
  │   ├── EntryEngine.mqh       — 9-gate check + order placement + retry
  │   ├── GridEngine.mqh        — grid trigger + lot escalation
  │   ├── ExitEngine.mqh        — TP detection + BE peak-tracking + cache
  │   ├── SafetySystems.mqh     — A3-031, A3-032, circuit breaker, NL booking
  │   ├── HedgeManager.mqh      — real + shadow + micro hedge
  │   └── [more modules added per week]
  └── SK_STOP_BOT.mq5           — main EA file (23-step OnInit, 13-step OnTick)

29.2 WEEK-BY-WEEK PLAN (12 Weeks, Day-by-Day Key Milestones)
══════════════════════════════════════════════════════════════

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 1 — FOUNDATION INFRASTRUCTURE (Layer 1)                  ║
  ║  Acceptance Gate G1: EA compiles, attaches, logs startup        ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 1–2: Core infrastructure
    ☐ Create all 4 Include/ files (Defines, Structs, Enums, GlobalState)
    ☐ Implement Logger.mqh (5 log levels, file output, emoji format)
    ☐ Implement PersistenceLayer.mqh (GlobalVariable save/load)
    ☐ Execute ALL 16 EXEC steps on foundation merged files (2–4h)
    ☐ Run EXEC-01: Rename P003→P005, P004→P006 in Merged-01

  Day 3–4: EA skeleton
    ☐ SK_STOP_BOT.mq5 main file with empty OnInit/OnTick/OnTimer/OnDeinit
    ☐ g_PipSize global initialization in OnInit() Step 3 (BEFORE any prices)
    ☐ All 104 input parameters declared from Parameters.mqh

  Day 5: State machine + timer
    ☐ SK_SetState() function with duplicate suppression
    ☐ TimerManager.mqh with 500ms dispatch table
    ☐ TradeEventHandler.mqh shell (OnTradeTransaction empty handler)

  Day 6–7: Initialization + patch engine
    ☐ OnInit() 25-step sequence (skeleton implementation)
    ☐ Update Engine (PatchEngine) basic implementation
    ☐ Params_ValidateOnInit() 6 validation rules
    G1 CHECK: Compile clean, attach to chart, "✅ SK STOP BOT v5.0.0 initialized"

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 2 — DATA MANAGEMENT (Layer 2)                             ║
  ║  Acceptance Gate G2: LevelDetector finds 3-8 XAUUSD levels      ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 8–9: Indicator calculators
    ☐ ATRCalculator.mqh — iATR handle, 14-period, multiple TF
    ☐ EMACalculator.mqh — 4 EMAs (9,34,50,200) on H1 always
    ☐ VolumeAnalyzer.mqh — 50-bar average, volume ratio, spike flag

  Day 10–11: Level detection
    ☐ LevelDetector.mqh — swing high/low, 500 bars, 5 TF scan
    ☐ Cluster merge (20-pip proximity, weighted average price)
    ☐ 6-factor level scoring (F1–F6, 100 pts total)
    ☐ Level status lifecycle (CANDIDATE → ARMED → ACTIVE)

  Day 12–13: Supporting data
    ☐ TrendlineDetector.mqh — 5-level system (20/30/50/70/100-bar)
    ☐ PivotCalculator.mqh — Classical + Fibonacci + Camarilla
    ☐ FibonacciEngine.mqh — 5 levels, auto-applied from swings

  Day 14:
    ☐ Integration: LevelDetector runs on Strategy Tester XAUUSD
    G2 CHECK: 3–8 S/R levels detected, scores correct, clusters merged

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 3 — DECISION ENGINE (Layer 3)                             ║
  ║  Acceptance Gate G3: Correct signals at S/R with confidence     ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 15–16: Pattern detection
    ☐ PatternDetector.mqh — all 26 candlestick patterns
    ☐ PatternDetector — all 14 chart patterns (forming/confirmed)
    ☐ Pattern confidence 4-factor scoring (30%+25%+25%+20%)

  Day 17–18: Confidence and signal
    ☐ ConfidenceScorer.mqh — 6-factor score → SK_ConfidenceResult
    ☐ MarketRegimeDetector (G3.07) — BREAKOUT/RANGING/TRENDING/VOLATILE
    ☐ SignalGenerator.mqh — touch zone, rejection measurement, trend filter

  Day 19–21: Integration + testing
    ☐ Semi-Auto mode flow (signal → suggestion → Telegram T27)
    ☐ Signal cooldown (SG_COOLDOWN_SECONDS = 60s)
    G3 CHECK: Signals fire at S/R levels, confidence = manual calculation ±1 pt

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 4 — EXECUTION ENGINE (Layer 4)                            ║
  ║  Acceptance Gate G4: Grid L1→TP cycle on Strategy Tester         ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 22–23: Lot sizing + order routing
    ☐ LotSizingEngine.mqh — all 5 methods (FIXED/RISK/BALANCE/ATR/AI)
    ☐ OrderRouter.mqh — MqlTradeRequest construction, 3-retry logic
    ☐ MagicNumber registry (base +0/100/200/300/400/500)

  Day 24–25: Grid engine
    ☐ GridEngine.mqh — trigger detection (BUY: fall | SELL: rise)
    ☐ GE_ScaleLot() — +10%/+15%/+20% per level (L9–L20)
    ☐ GE_IsGridTrigger() — sequential enforcement
    ☐ Level gates (L9–L12/L13–L16/L17–L20 margin requirements)

  Day 26–27: Pending trees
    ☐ PendingTrees.mqh — all 4 types (P001/P002/P007/P008)
    ☐ GTC vs 24h expiry handling
    ☐ OnTradeTransaction fill detection → EE_RegisterPosition()
    ☐ Base invalidation at 4× GridSpacing
    ☐ PositionManager.mqh — g_Positions[] sync + state tracking

  Day 28:
    ☐ Grid L1→L4 on Strategy Tester, TP cascade works
    G4 CHECK: Grid opens→TP cycle verified, 4 tree types place

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 5 — SAFETY SYSTEMS (Layer 5)                              ║
  ║  Acceptance Gate G5: All P1-P7 safeguards block correctly        ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 29–30: Core safety
    ☐ DailyLossGuard.mqh — realized+floating combined, reset at DayResetHour
    ☐ EquityProtection.mqh — L1–L4 (1.5%/3%/5%/7.5%) with distinct actions
    ☐ SpreadMonitor.mqh — 3-tick normalization confirmation

  Day 31–32: Advanced protection
    ☐ MarginLevelMonitor.mqh — FC_WATCH/FREEZE/DERISK/FORCE 4-tier FSM
    ☐ A3-032 Force Close Prevention — 30-second timer, per-tick FC_DERISK
    ☐ EmergencyStopEngine — 5-trigger circuit breaker, 6-char resume code

  Day 33–34: Priority ladder
    ☐ 8-Priority Safeguard Ladder implementation
    ☐ EE_SafetyGateCheck() — all 9 gates in correct order
    ☐ Loss streak pause (3600s at -5 losses) with GlobalVariable persistence

  Day 35:
    G5 CHECK: All P1–P7 block in unit tests; priority ordering verified

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 6 — RECOVERY SYSTEMS (Layer 6)                            ║
  ║  Acceptance Gate G6: Full hedge cycle complete                   ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 36–37: Exit engine + breakeven
    ☐ ExitEngine.mqh — XE_Cache peak-tracking, 6-step OnTick flow
    ☐ BreakevenEngine — directional formulas, BE restart inference
    ☐ Gap cascade detection → T31 template

  Day 38–39: Hedge system
    ☐ HedgeManager.mqh — tick-based breakthrough (NOT bar-based)
    ☐ Real hedge: HEDGE_BREAKOUT_S / HEDGE_BREAKOUT_B comments
    ☐ Shadow hedge: virtualPnL tracking, conversion threshold
    ☐ MicroHedgeRecovery: 3 steps, 60s cooldown

  Day 40–41: Additional recovery
    ☐ A3-031 No-Loss Auto-Booking 5-state machine
    ☐ TrailingStopEngine — activation at 15 pips, trail logic
    ☐ TimeBasedExitEngine — MaxPositionLifeHours, SessionCloseHour

  Day 42:
    ☐ Strategy Tester: trigger hedge, micro-recover 3 steps, all close
    G6 CHECK: Full hedge lifecycle executed, no orphaned positions

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 7 — REPORTING & ANALYTICS (Layer 7)                       ║
  ║  Acceptance Gate G7: Templates generate, CSV export works        ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 43–44: Analysis engine
    ☐ AnalysisEngine.mqh — 10-state AE machine, chunked generation
    ☐ Templates 10.1, 10.2 (most important, implement first)
    ☐ Templates 10.3, 10.4, 10.5, 10.6, 10.7

  Day 45–46: Performance + export
    ☐ PerformanceTracker.mqh — win rate, PF, Sharpe, FBR calculation
    ☐ ExportEngine.mqh — 23-column trades.csv, equity.csv
    ☐ DailySummaryGenerator — HTML report 5-section layout

  Day 47–49: History + voice (defer if needed)
    ☐ HistoryManager.mqh — SK_TradeRecord ring buffer (500)
    ☐ F.3 Decision Tree — 8-step validation scoring
    ☐ VoiceAlertEngine.mqh — SAPI via PowerShell + WAV fallback
    G7 CHECK: Template 10.1 > 800 chars, 9 sections, no {placeholders}

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 8 — DASHBOARD (Layer 8A)                                  ║
  ║  Acceptance Gate G8: 13 panels, no overlap, all toggles work    ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 50–51: ASCII dashboard base
    ☐ Dashboard.mqh — ASCII mode first (universal compatibility)
    ☐ Panel 1 (Header), Panel 2 (Mode Badge), Panel 3 (Account)
    ☐ Panel 4 (Positions list), Panel 5 (Market Levels)

  Day 52–53: Remaining panels
    ☐ Panels 6–9 (Activity Log, Pending Orders, Quick Actions, Toggles)
    ☐ Panels 10–13 (News, Analysis, Feature Toggles, Activity Feed)
    ☐ 12-toggle feature switch implementation

  Day 54–55: Glassmorphism + interactivity
    ☐ Glassmorphism mode (MT5 build 2600+ clickable objects)
    ☐ Button interactions (CLOSE ALL, HEDGE NOW, etc.) with confirmations
    ☐ Keyboard shortcuts (Ctrl+D/M/1–9)

  Day 56:
    ☐ All 13 panels visible simultaneously, no overlap
    G8 CHECK: 13 panels render, all 12 toggles functional, buttons respond

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 9 — TELEGRAM + VOICE (Layer 8B)                           ║
  ║  Acceptance Gate G9: All 70 commands respond, 51 templates fire  ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 57–59: Telegram infrastructure
    ☐ Telegram.mqh — polling 10s, HTML parse, T01–T51 all templates
    ☐ All 70 command handlers (parsing + action + response)
    ☐ Two-step confirmation pattern (/closeall → /confirmclose)

  Day 60–62: Telegram advanced + voice
    ☐ Semi-Auto inline keyboard buttons (/approve /reject /skip)
    ☐ T26 Circuit Breaker with 6-char resume code in message
    ☐ VoiceAlertEngine — SAPI queue, NumberToWords(), 27-event mapping

  Day 63:
    ☐ Test all 70 commands via Telegram
    G9 CHECK: All 70 commands respond < 3s, 51 templates correct format

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 10 — INTEGRATION (All Layers)                             ║
  ║  Acceptance Gate G10: 5-day demo test, 10+ signals, 0 crashes   ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 64–66: Adaptive + news
    ☐ AdaptiveLearning.mqh — G3.01–G3.09 (200 trade ring buffer)
    ☐ Rollback architecture (7-snapshot buffer, RevertWinRateDropPct)
    ☐ NewsCalendar.mqh — ForexFactory API + fallback chain + cache

  Day 67–68: WebSocket + external AI
    ☐ WebSocket.mqh — file-polling mode (ws_tick.json etc.)
    ☐ ExternalAI.mqh — Claude/GPT-4o/Gemini/Ollama failover chain
    ☐ MLEngine.mqh — ONNX loading, ML-01 through ML-07 inference

  Day 69–70: EXEC-15/16 (Analysis Engine)
    ☐ Expand 5 ellipsis instances in Part 07A/07B
    ☐ Replace 87 {PLACEHOLDER} tokens in Part 07A

  Day 70: Start 5-day continuous demo
    G10 CHECK: 5 days, 10+ signals, adaptive adjusts, 0 crashes

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 11 — QA & TESTING                                         ║
  ║  Acceptance Gate G11: BT-01 passes all targets                  ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 71–73: Unit + integration tests
    ☐ TestHarness.mq5 — run all 27 unit tests (100% pass required)
    ☐ IntegrationSuite.mq5 — run all 8 integration tests
    ☐ Fix any failing tests before continuing

  Day 74–77: Backtesting matrix
    ☐ BT-01 through BT-08 primary runs on Strategy Tester
    ☐ BT-09, BT-10 secondary sanity runs
    ☐ Parameter sensitivity (4 extra BT-01 variations)
    G11 CHECK: BT-01 PF ≥ 1.40, MaxDD ≤ 15%, WinRate ≥ 65%

  ╔══════════════════════════════════════════════════════════════════╗
  ║  WEEK 12 — DEPLOYMENT & GO-LIVE                                 ║
  ║  Acceptance Gate G12: MT5 deployment checklist cleared           ║
  ╠══════════════════════════════════════════════════════════════════╣

  Day 78–80: VPS setup
    ☐ Windows VPS provisioned per D.1 specs
    ☐ MT5 installed and connected to broker
    ☐ WebRequest URLs whitelisted in MT5 options
    ☐ EA .ex5 file copied to MQL5/Experts/

  Day 81–82: Demo run on VPS
    ☐ Run 72-hour demo on VPS (not local machine)
    ☐ Verify daily summaries received correctly
    ☐ Test VPS restart recovery (reboot VPS, verify EA resumes)

  Day 83–84: Go-live
    ☐ 15-item Pre-Live Go/No-Go matrix (all 15 = YES)
    ☐ Conservative live settings (lot=0.10, MaxDD=3%, Manual first)
    ☐ Monitor for 4 hours before increasing to normal parameters
    G12 CHECK: Live account, first trades placed, Telegram responding

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 30 — QA FRAMEWORK (COMPLETE SPECIFICATION)             ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

30.1 QA ARCHITECTURE
══════════════════════

  4-Tier QA Architecture:
    TIER 1: Unit Tests        (TestHarness.mq5 — MT5 Script mode, < 30s)
    TIER 2: Integration Tests (IntegrationSuite.mq5 — Strategy Tester, 1–5min)
    TIER 3: Backtesting Matrix (BatchBacktest.cmd + MT5 Tester, 1–12h)
    TIER 4: Stress Tests      (StressTest.mq5 + live demo, 48–72h)

  Coverage target: 100% critical path | 80% all functions
  Regression policy: ANY previously-passing test that now fails = BLOCKER

30.2 UNIT TESTS — 27 TESTS, 8 GROUPS (100% Pass Required)
═══════════════════════════════════════════════════════════

  UT-01: ATR CALCULATOR (4 tests)
    UT-01a: ATR(14) on EURUSD H1 — value matches TradingView within 0.1%
    UT-01b: ATR on multiple timeframes simultaneously — no handle conflicts
    UT-01c: ATR after period with zero volume — returns previous valid ATR
    UT-01d: pipSize calculation — 5-digit broker vs 4-digit broker

  UT-02: EMA CALCULATOR (2 tests)
    UT-02a: EMA(9,34,50,200) values match TradingView within 0.01%
    UT-02b: Cross detection — EMA9 > EMA34 transitions correctly

  UT-03: LEVEL DETECTOR (4 tests)
    UT-03a: MinTouchesRequired=3 — level with 2 touches NOT created
    UT-03b: No duplicate levels within LD_CLUSTER_PIPS=20 pips
    UT-03c: Level expiry — 3-breach invalidation removes level from registry
    UT-03d: Multi-TF confirmation — D1 presence adds +15 to raw score

  UT-04: LOT SIZING ENGINE (4 tests)
    UT-04a: LOT_FIXED — always returns exactly LotSize
    UT-04b: LOT_RISK_BASED — formula produces correct lots for known inputs
    UT-04c: LOT_ATR_DYNAMIC — higher ATR → smaller lots (inverse relationship)
    UT-04d: MaxLotSize cap — never exceeds MaxLotSize regardless of method

  UT-05: CONFIDENCE SCORER (3 tests)
    UT-05a: 6-factor sum never exceeds 100 pts
    UT-05b: All-zero input → 0 pts total
    UT-05c: MinConfidenceThreshold gate — score=69 blocked at default 70

  UT-06: GRID ENGINE (3 tests)
    UT-06a: MaxLevels cap — attempt to open L9 with EnableHighRiskGrid=false → BLOCKED
    UT-06b: MagicNumber uniqueness — grid/hedge/tree MagicNumbers all different
    UT-06c: Breakeven applied — peakFavorable tracked correctly after tick simulation

  UT-07: SAFEGUARD SYSTEM (4 tests)
    UT-07a: DailyLossLimit — trade blocked after simulated $500 loss
    UT-07b: SpreadMonitor — trade blocked at spread > MaxSpread
    UT-07c: 3-tick normalization — single below-MaxSpread tick does NOT resume
    UT-07d: FC_FREEZE — no entry placed when MarginLevel < 300%

  UT-08: ADAPTIVE LEARNING (3 tests)
    UT-08a: G3.04 TP expansion — avgWinPips > TP×1.5 → TP += 2
    UT-08b: Rollback trigger — winRate drop > 8% from snapshot → revert
    UT-08c: State file save/load — JSON round-trip preserves all fields

30.3 INTEGRATION TESTS — 8 SCENARIOS
═══════════════════════════════════════

  IT-01: FULL BUY CYCLE (Support Bounce → Take Profit)
    Setup: ManualSupport=1.09500, GridSpacing=10, TakeProfit=10
    Execute: Feed tick sequence: price touches support, bounces 30 pips
    Assert:
      L1 entry placed within 3 pips of bounce confirmation
      TP at exactly entryPrice + TakeProfit × pipSize
      Position closed when Bid >= TP
      Trade written to trades.csv (23 columns)
      T09 Telegram template sent

  IT-02: BREAKEVEN ACTIVATION (3-Level BUY Grid)
    Setup: 3 BUY positions open at L1/L2/L3
    Execute: Feed tick sequence: price rises to peak, reverses 50%
    Assert:
      peakFavorablePrice tracked correctly (highest Bid since L1)
      reversalPct >= BreakevenReversalPct (50%)
      SL on ALL 3 positions moved to entry + BreakevenBufferPips × pipSize
      Within 2 ticks of trigger

  IT-03: HEDGE ACTIVATION (Breakthrough)
    Setup: BUY grid L1–L3 active
    Execute: Feed tick: Bid falls HedgeBreakthroughPips below L1 entry
    Assert:
      Hedge SELL order placed with hedgeLots = totalBuyLots
      Hedge comment = "HEDGE_BREAKOUT_S"
      Hedge MagicNumber = MagicNumber + 100
      State → S4_HEDGE_ACTIVE
      T13 Telegram template sent

  IT-04: DAILY LOSS GUARD L4
    Setup: DailyLossLimit = $500
    Execute: Simulate realized losses totaling $500.01
    Assert:
      g_DailyLimitHit = true
      New trade attempt → blocked by Gate 2
      State → S8_EMERGENCY (if equity L4 threshold also hit)
      T29 Telegram template sent

  IT-05: SHADOW HEDGE DECISION
    Setup: EnableShadowHedge=true, HM_SHADOW_THRESHOLD=$50
    Execute: Simulate breakthrough → shadow tracks virtualPnL
    Assert:
      ShadowHedge_ShouldConvert() returns true when virtualPnL >= $50
      Conversion places real hedge order
      ShadowHedge_ShouldConvert() returns false when virtualPnL < $50

  IT-06: ADAPTIVE STREAK RESPONSE
    Setup: EnableAdaptiveLearning=true, EnableLossStreakProtect=true
    Execute: Simulate 3 consecutive losses then 5 consecutive losses
    Assert:
      At 3 losses: lots reduced by 15% (Telegram T30 warning)
      At 5 losses: g_LossStreakPaused=true; pause duration = 3600s
      After 3600s: g_LossStreakPaused=false (pause lifted)

  IT-07: TEMPLATE 10.1 GENERATION
    Setup: ManualSupport set, ManualResistance set, indicators initialized
    Execute: /analysis command trigger
    Assert:
      Output length > 800 chars
      All 9 section headers present (10.1.1 through 10.1.9 equivalent)
      No {PLACEHOLDER} strings in output
      Report ID format: ANLYS-{YYYYMMDD}-{HHMMSS}-{SYM}-{TF}-DETAILED

  IT-08: STATE MACHINE COMPLETENESS
    Setup: Fresh EA initialization
    Execute: Force each state transition via code injection
    Assert:
      All 9 states reachable (S0 through S8)
      S8 → S1 ONLY via /resumetrading command
      ANY → S8 transition on emergency condition
      Duplicate same-state transitions suppressed (no log spam)

30.4 BACKTESTING MATRIX — COMPLETE 10 RUNS
════════════════════════════════════════════

  PRIMARY RUNS (BT-01 through BT-08, ALL must pass):

  ┌──────┬─────────────────┬──────┬──────────────┬────────┬─────────┬──────────┐
  │ Run  │ Period          │  TF  │ Mode         │ Min PF │ Max DD  │ Min WR   │
  ├──────┼─────────────────┼──────┼──────────────┼────────┼─────────┼──────────┤
  │ BT-01│ 2020–2025 (5yr) │  H1  │ Manual       │  1.40  │  15%    │  65%     │
  │ BT-02│ 2020–2025 (5yr) │  H1  │ Auto         │  1.40  │  15%    │  62%     │
  │ BT-03│ 2020–2025 (5yr) │  H4  │ Auto         │  1.60  │  10%    │  68%     │
  │ BT-04│ 2020–2025 (5yr) │  H1  │ Conservative │  1.30  │   8%    │  70%     │
  │ BT-05│ 2020–2025 (5yr) │  H1  │ Aggressive   │  1.70  │  18%    │  60%     │
  │ BT-06│ 2022–2023 Bear  │  H1  │ Auto         │  1.30  │  15%    │  60%     │
  │ BT-07│ 2023–2024 Bull  │  H1  │ Auto         │  1.60  │  10%    │  68%     │
  │ BT-08│ 2024–2025 Vol.  │  H1  │ Auto         │  1.40  │  13%    │  63%     │
  └──────┴─────────────────┴──────┴──────────────┴────────┴─────────┴──────────┘

  ⛔ HARD BLOCKER: PF < 1.40 OR MaxDD > 15% OR Net Profit ≤ 0 → FAIL — NO GO-LIVE

  SECONDARY (sanity only, lower targets):
    BT-09: EURUSD H1 2022–2024 → PF ≥ 1.20 (EA optimized for XAUUSD — lower target)
    BT-10: GBPUSD H1 2022–2024 → PF ≥ 1.10 (sanity check only)

  PARAMETER SENSITIVITY (4 extra runs against BT-01 baseline):
    Run A: GridSpacing ±5 pips → PF change must be < ±0.20
    Run B: TakeProfit ±5 pips → PF change must be < ±0.15
    Run C: BounceDistance ±10 pips → PF change must be < ±0.20
    Run D: MinConfidence ±10 pts → PF change must be < ±0.25
    If any run causes PF drop > 0.30 → EA is over-fitted → investigate before live

30.5 STRESS TESTS — 8 SCENARIOS
═══════════════════════════════════

  ST-01: EXTREME SPREAD (80 pips vs 50 pips max)
    Inject: Set spread = 80 pips programmatically
    Assert: Entry blocked within 1 tick; existing positions unaffected; log "Spread blocked"

  ST-02: REAL HIGH-IMPACT NEWS (NFP Event)
    Setup: Configure news calendar with NFP in next 30 minutes
    Assert: Zero new trades in 35-min pre-event window (verified in MT5 log)

  ST-03: VPS NETWORK DROP 60 SECONDS
    Action: Disable VPS network adapter for 60 seconds, re-enable
    Assert: EA operational within 2 min of reconnect; g_Positions[] correct

  ST-04: OVERNIGHT VPS RESTART
    Action: Reboot VPS during active grid session
    Assert: State restored within 30s (GlobalVariables loaded); no position tracking loss

  ST-05: 200-TRADE ENDURANCE (7 days demo)
    Run: 7-day continuous demo operation
    Assert: No crashes; daily summaries received; memory footprint stable (no leaks)

  ST-06: 20-LEVEL BUY GRID + 300-PIP ADVERSE
    Execute: Force-enable all 20 grid levels; simulate 300-pip adverse move
    Assert: Grid respects MaxGridLevels; hedge locks loss; equity stays > MaxDD floor

  ST-07: 200 TELEGRAM MESSAGES IN 10 SECONDS
    Inject: Rapid-fire 200 Telegram command submissions
    Assert: No "429 Too Many Requests" crash; all delivered; queue handles correctly

  ST-08: ALL P1–P7 SAFEGUARDS SIMULTANEOUSLY
    Inject: Trigger all 7 priority conditions at the same time
    Assert: Highest priority (P2 Daily Loss) governs; log shows correct priority order

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 31 — MT5 DEPLOYMENT (COMPLETE SPEC)                    ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

31.1 VPS REQUIREMENTS
══════════════════════

  ┌─────────────────┬───────────────────┬─────────────────────────────┐
  │ Component       │ Minimum           │ Recommended                 │
  ├─────────────────┼───────────────────┼─────────────────────────────┤
  │ OS              │ Windows Server 2019│ Windows Server 2022         │
  │ CPU             │ 2 vCPU @ 2.0 GHz  │ 4 vCPU @ 3.0 GHz            │
  │ RAM             │ 4 GB              │ 8 GB                        │
  │ Storage         │ 60 GB SSD         │ 120 GB SSD                  │
  │ Network         │ 100 Mbps, <50ms   │ 1 Gbps, <10ms to broker     │
  │ Uptime SLA      │ 99.5%             │ 99.9%                       │
  └─────────────────┴───────────────────┴─────────────────────────────┘

  Recommended VPS providers with XAUUSD broker latency:
  ┌──────────────────────────────┬────────────────────┬──────────────┐
  │ Provider/Plan                │ Latency (IC Markets)│ Monthly Cost │
  ├──────────────────────────────┼────────────────────┼──────────────┤
  │ Contabo VPS S (4vCPU, 8GB)  │ ~18ms              │ ~$6.50       │
  │ AWS Lightsail us-east-1      │ ~8ms               │ ~$20.00      │
  │ Vultr New York (4vCPU, 8GB) │ ~12ms              │ ~$24.00      │
  │ Kamatera New York (4vCPU)   │ ~10ms              │ ~$22.00      │
  └──────────────────────────────┴────────────────────┴──────────────┘

31.2 MT5 WEBQUEST URLS (Required Before EA Attaches)
═════════════════════════════════════════════════════

  Path: MT5 → Tools → Options → Expert Advisors → Allow WebRequest for:
    https://api.telegram.org            (Telegram Bot API — MANDATORY)
    https://nfs.faireconomy.media       (ForexFactory news — MANDATORY)
    https://api.openai.com              (External AI — if GPT-4o enabled)
    https://api.anthropic.com           (External AI — if Claude enabled)
    https://generativelanguage.googleapis.com (External AI — if Gemini)
    http://localhost:11434              (Ollama local — if used)
    https://api.investing.com           (News fallback 1 — OPTIONAL)
    https://api.tradingeconomics.com    (News fallback 2 — OPTIONAL)
    https://api.coingecko.com           (Price validation — OPTIONAL)

31.3 15-ITEM PRE-LIVE GO/NO-GO MATRIX
════════════════════════════════════════

  ALL 15 must be YES before going live:

  ┌────┬─────────────────────────────────────────────────────────┬───────┐
  │ #  │ Check                                                   │ Y/N   │
  ├────┼─────────────────────────────────────────────────────────┼───────┤
  │  1 │ Demo ≥ 14 days continuous without crash                 │  [ ]  │
  │  2 │ Demo ≥ 30 completed trades                              │  [ ]  │
  │  3 │ Demo win rate ≥ 60%                                     │  [ ]  │
  │  4 │ Demo profit factor ≥ 1.40                              │  [ ]  │
  │  5 │ Demo max drawdown ≤ 10%                                 │  [ ]  │
  │  6 │ All 27 unit tests pass (100%)                           │  [ ]  │
  │  7 │ All 8 integration tests pass (100%)                     │  [ ]  │
  │  8 │ BT-01 backtest PF ≥ 1.40, MaxDD ≤ 15%, WR ≥ 65%      │  [ ]  │
  │  9 │ Telegram bot responding < 2 seconds average             │  [ ]  │
  │ 10 │ VPS uptime > 99% last 30 days                           │  [ ]  │
  │ 11 │ Broker raw spread account active (low spreads verified) │  [ ]  │
  │ 12 │ MaxDrawdownPercent = 3% (conservative for live start)   │  [ ]  │
  │ 13 │ MaxLotSize = 0.10 lots (conservative for live start)    │  [ ]  │
  │ 14 │ Emergency stop tested AND working (/emergency_stop)     │  [ ]  │
  │ 15 │ Account balance ≥ recommended minimum                   │  [ ]  │
  └────┴─────────────────────────────────────────────────────────┴───────┘
  ⛔ GO LIVE ONLY WHEN ALL 15 = YES

31.4 CONSERVATIVE LIVE START SETTINGS
═══════════════════════════════════════

  ┌────────────────────────┬──────────┬────────────┬─────────────┐
  │ Parameter              │ Demo     │ Live Start │ Live Full   │
  ├────────────────────────┼──────────┼────────────┼─────────────┤
  │ LotSize                │ 0.24     │ 0.10       │ 0.24        │
  │ MaxLotSize             │ 1.00     │ 0.20       │ 0.50        │
  │ MaxGridLevels          │ 8        │ 4          │ 8           │
  │ MaxDrawdownPercent     │ 5.0%     │ 3.0%       │ 5.0%        │
  │ DailyLossLimitPct      │ 5.0%     │ 3.0%       │ 5.0%        │
  │ EnableAutoMode         │ true     │ false      │ true        │
  │ EnableHedge            │ true     │ true       │ true        │
  │ EnableHighRiskGrid     │ false    │ false      │ false       │
  │ EnableMLEngine         │ false    │ false      │ optional    │
  │ EnableExternalAI       │ false    │ false      │ optional    │
  └────────────────────────┴──────────┴────────────┴─────────────┘

  Escalation timeline (increase to Live Full only after):
    Week 1 live: Monitor → only increase if MaxDD < 1% and PF > 1.5

31.5 PRODUCTION MONITORING THRESHOLDS
═══════════════════════════════════════

  ┌────────────────────────┬─────────────┬─────────────┬──────────────────────┐
  │ Metric                 │ Green       │ Yellow/Alert│ Red/Intervene        │
  ├────────────────────────┼─────────────┼─────────────┼──────────────────────┤
  │ Daily loss             │ < 1.5%      │ 1.5–3%      │ > 3% in one day      │
  │ Weekly drawdown        │ < 5%        │ 5–7%        │ > 7% in one week     │
  │ Consecutive losses     │ 0–4         │ 5–6         │ 7+ → manual review   │
  │ Telegram silent        │ < 1h        │ 1–4h        │ > 4h → RDP now       │
  │ Margin level           │ > 500%      │ 200–500%    │ < 300% → review      │
  └────────────────────────┴─────────────┴─────────────┴──────────────────────┘

31.6 EMERGENCY PROCEDURES (5)
══════════════════════════════

  EMERGENCY-01: EA Not Responding to Telegram
    1. RDP into VPS immediately
    2. Check MT5 status — is EA running? Is it green?
    3. Check Expert Advisors log for errors
    4. If crash → restart EA; check positions on broker platform
    5. If hanging → terminate process, restart MT5, re-attach EA

  EMERGENCY-02: Margin Call Warning (< 120%)
    1. Telegram /close_loss immediately (highest-priority action)
    2. If no response → RDP → close losing positions manually
    3. DO NOT add more money under panic — assess calmly first
    4. Document: which level triggered, what caused it

  EMERGENCY-03: Missed TP During Gap
    1. Check gap size vs grid spacing
    2. Verify orders in broker terminal
    3. If positions stuck: /close [ticket] individual closes
    4. Review MaxSlippage setting

  EMERGENCY-04: EA Attached But Not Trading (Inactive)
    1. Check EA status badge (S1_IDLE vs blocked state)
    2. Run /status via Telegram — check all blocked gates
    3. Check: spread? news block? daily limit? margin?
    4. Use /force_update to rescan levels

  EMERGENCY-05: VPS Rebooted During Grid Session
    1. Verify positions on broker (may still be open)
    2. Re-attach EA — it will load GlobalVariables state
    3. Verify g_Positions[] matches broker positions count
    4. If mismatch → manually set ManualSupport/Resistance, proceed Manual mode

31.7 EA FILE VERSIONING FORMAT
════════════════════════════════

  v[MAJOR].[MINOR].[PATCH]-[stage]

  MAJOR: Breaking architectural change (incompatible parameters)
  MINOR: New feature added backward-compatibly
  PATCH: Bug fix only
  stage: alpha / beta / rc / release

  Examples:
    v5.0.0-release  = Current production
    v5.1.0-release  = Add new template or command
    v5.0.1-release  = Fix ATR edge case
    v6.0.0-beta     = New ML architecture (breaking)

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 32 — HISTORICAL CONFLICT RESOLUTION LOG                ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

32.1 ALL RESOLVED CONFLICTS — AUTHORITATIVE FINAL VALUES
══════════════════════════════════════════════════════════

  ┌──────┬──────────────────────────┬──────────────────────┬────────────────────────────────┬──────────────────┐
  │  ID  │ Feature                  │ Old (Conflicted)     │ FINAL RESOLVED VALUE           │ Authority        │
  ├──────┼──────────────────────────┼──────────────────────┼────────────────────────────────┼──────────────────┤
  │ R-01 │ Architecture layers      │ 5-layer (Foundation) │ 8-layer (AUTH-09)              │ Merged-04 G      │
  │ R-02 │ MaxGridLevels            │ 8 / 18 / 20 / 30     │ 20 max, default 8 (AUTH-02)    │ Foundation 08A   │
  │ R-03 │ Dashboard panels         │ 9 / 10 / 12          │ 13 panels (AUTH-03)            │ Claude AI Phase G│
  │ R-04 │ Telegram commands        │ 11 / 50+ / 64 / 91  │ 70 total (AUTH-04)             │ Claude AI        │
  │ R-05 │ Telegram templates       │ 30 / 34 / 48         │ 51 total (AUTH-05)             │ Claude AI Code   │
  │ R-06 │ Candlestick patterns     │ 25 / 26              │ 26 (11+8+7) (AUTH-06)          │ Foundation 08A   │
  │ R-07 │ Chart patterns           │ 0 / 14               │ 14 (8 reversal+6 cont) AUTH-07 │ Foundation 08A   │
  │ R-08 │ Fibonacci levels         │ 3 / 4 / 5            │ 5 (23.6/38.2/50/61.8/78.6)    │ Updated_Plan.txt │
  │ R-09 │ Level invalidation       │ Single vs 3-breach   │ BOTH rules apply (CONFLICT-06) │ Merged-04        │
  │ R-10 │ Toggle count             │ 9 / 12               │ 12 toggles (CONFLICT-02)       │ Phase G          │
  │ R-11 │ Breakeven formula        │ Inverted direction   │ Directional peak-tracking      │ ERR-004 fix      │
  │ R-12 │ GridSpacing formula      │ × _Point (10× wrong) │ × pipSize (ERR-003)            │ AUTH-10          │
  │ R-13 │ Component P003/P004      │ = limit trees        │ P007/P008 = limit trees        │ NEW-01 forensic  │
  │ R-14 │ ATRPeriod declared       │ 2× in G.13           │ Single declaration in B2       │ EXEC-02          │
  │ R-15 │ EnableDynamicTP          │ 2× in G.13           │ Single declaration in Cat 4    │ EXEC-03          │
  │ R-16 │ WebSocket architecture   │ TCP server port 8765 │ File-polling only in v5.0      │ CFC-17 code      │
  │ R-17 │ Export CSV columns       │ 18 (Claude AI spec)  │ 23 columns (code wins)         │ CFC-15 code      │
  │ R-18 │ Event catalog count      │ 25 (Perplexity)      │ 27 E001–E027 (AUTH-12)         │ Claude AI        │
  │ R-19 │ ML trading scope         │ ML executes trades   │ Advisory score ONLY (AUTH-08)  │ AUTH-08          │
  │ R-20 │ BrokerCommission ID      │ B3-016 (old error)   │ B3-006 (correct)               │ GAP-NEW-A        │
  │ R-21 │ ScanM15 variable name    │ ScanTimeframeM15     │ ScanM15 (EXEC-14)              │ Code canonical   │
  │ R-22 │ MinConfidence name       │ MinConfidence        │ MinConfidenceThreshold         │ G.13 canonical   │
  │ R-23 │ Hedge check trigger      │ H1-bar-close         │ Tick-by-tick (CFC-07 code)     │ HedgeManager.mqh │
  │ R-24 │ Loss streak pause        │ 1800s (30 min) spec  │ 3600s (1 hour) code wins       │ EntryEngine.mqh  │
  │ R-25 │ Feature count            │ 192 / 372 / 521      │ 521 canonical (AUTH-11)        │ Section 7        │
  │ R-26 │ Template 10.9 content    │ = Manual Decision Tr │ = Pivot Point System           │ Part 07B         │
  │ R-27 │ Manual Decision Tree ID  │ Section 10.9 (wrong) │ F.3 (separate numbering)       │ Verified Report 1│
  │ R-28 │ Template 10.7 subsec.    │ 9 subsections        │ 11 subsections                 │ Part 07B         │
  │ R-29 │ No-Loss lock threshold   │ 25% (B8 param spec)  │ 50% (code SS_NOLOSS_LOCK_PCT)  │ CFC-01 code      │
  │ R-30 │ Template array indexing  │ T50/T51 labels vary  │ T50=Error, T51=Startup (0-idx) │ CFC-16 code      │
  │ R-31 │ BrokerCommission formula │ ×2 in some docs      │ Round-trip already = no ×2     │ Batch 21 re-read │
  │ R-32 │ Platform                 │ MT4+MT5              │ MT5/MQL5 only (AI=MT5-only)    │ Perplexity C-03  │
  │ R-33 │ Level refresh frequency  │ 4 hours (original)   │ 60 minutes (Updated_Plan.txt)  │ Updated_Plan.txt │
  │ R-34 │ MaxSpread validator      │ 2–20 range (wrong)   │ 0–50 range (EXEC-07)           │ Merged-04 fix    │
  │ R-35 │ LotSizingMethod count    │ 4 methods            │ 5 methods (LOT_AI_BASED added) │ Merged-04 H.30   │
  └──────┴──────────────────────────┴──────────────────────┴────────────────────────────────┴──────────────────┘

32.2 OPEN DEVELOPER DECISIONS (Unresolved Conflicts)
═════════════════════════════════════════════════════

  ┌──────────┬──────────────────────────────┬──────────────────────────────────┬──────────────────────────────┐
  │ ID       │ Feature                      │ Conflict                         │ Recommendation               │
  ├──────────┼──────────────────────────────┼──────────────────────────────────┼──────────────────────────────┤
  │ CFC-01   │ No-Loss trigger reversal     │ Spec: 25%; Code: 50%             │ Use 50% (code wins)          │
  │ CFC-02   │ A3-032 FREEZE margin         │ Perplexity <400%; Claude AI <300%│ Use 300% (Claude AI wins)    │
  │ CFC-04   │ CB trigger count             │ Spec: 5; Code: 5=pause, 10=CB    │ Use 10 for CB (code wins)    │
  │ CFC-07   │ Hedge breakthrough check     │ Spec: H1-bar-close; Code: tick   │ Use tick-based (code wins)   │
  │ CFC-12   │ Tree base invalidation       │ Spec: 3×; Code: 4×               │ Use 4× (code wins)           │
  │ CFC-15   │ Export CSV columns           │ Claude AI: 18; Code: 23          │ Use 23 columns (code wins)   │
  │ CFC-16   │ Template indexing            │ Various label conflicts           │ T50=Error, T51=Startup (code)│
  │ CFC-17   │ WebSocket                    │ Spec: TCP port 8765; Code: files │ File-polling (v5.0, code)    │
  │ CFC-pend │ SemiAuto expiry timeout      │ SafetySystems: 60s; SignalGen:300s│ Use 300s (5 min recommended) │
  │ Toggle10 │ Toggle 10/11/12 assignment   │ Perplexity C-02 vs Section 7.5.4 │ Verify against Claude AI docs│
  └──────────┴──────────────────────────────┴──────────────────────────────────┴──────────────────────────────┘

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 33 — MQL5 ERR-001 to ERR-009 CODE FIXES                ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

33.1 ALL 9 CRITICAL BUG FIXES (From Gap Closure Baseline)
══════════════════════════════════════════════════════════

  ERR-001: pipSize NOT used for price calculations
    Problem: All formulas use _Point (e.g., GridSpacing × _Point)
    Result:  10× underpriced entries on 5-digit brokers (spread calc wrong)
    Fix:     Add pipSize global in OnInit() BEFORE all price calculations
    Code:    double pipSize = (_Digits==5||_Digits==3) ? _Point×10 : _Point;

  ERR-002: MQL4 OrderSend syntax in code
    Problem: OP_BUY, OrderSelect, OrderProfit etc. won't compile in MQL5
    Fix:     Replace with MQL5 equivalents (see EXEC-05 list)

  ERR-003: GridSpacing × _Point produces too-small price difference
    Problem: Same as ERR-001 for grid trigger calculations
    Fix:     GridSpacing × pipSize everywhere
    Example: 10-pip grid on 5-digit EUR/USD: 10 × 0.00001 = 0.0001 (WRONG)
             10 × 0.00010 = 0.00100 (CORRECT — pipSize fixes this)

  ERR-004: Breakeven formula directionally inverted for BUY
    Problem: Old formula triggers BE when price FALLS below entry (wrong for BUY)
    Fix:     Directional peak-tracking (see Section 4.4.3 for correct formulas)

  ERR-005: MaxSpread validator rejects valid settings
    Problem: if(MaxSpread < 2 OR MaxSpread > 20) → blocks 0 (disabled) and 21–50
    Fix:     if(MaxSpread < 0 OR MaxSpread > 50) — allows 0 (disabled) and full range

  ERR-006: B3-004 double-labeled
    Problem: B3-004 label appears on both DailyLossLimitPercentage and MaxSpread
    Fix:     B3-004 = DailyLossLimitPct, B3-005 = MaxSpread, B3-006 = BrokerCommission

  ERR-007: ATRPeriod declared twice (compile error)
    Problem: Two input declarations for same variable name
    Fix:     Remove duplicate from G.13 Category 7

  ERR-008: EnableDynamicTP declared twice (compile error)
    Problem: Two input declarations for same variable name
    Fix:     Remove duplicate from G.13 Category 7

  ERR-009: MQL4 remnants in all foundation merged files
    Problem: Various MQL4 constants and function calls
    Fix:     Full replacement per EXEC-05 table (see Section 27.1)

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

END OF PART 5 — CONTINUES IN PART 6
Next: Phase G Integration Spec | Section 7 Registry Structure |
      XAUUSD Event Walkthroughs (E001, E003, E013) | Budget Detail |
      Document Inventory | Coding Priority Sequence | Final Checklist

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
