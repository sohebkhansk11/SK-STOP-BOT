//+------------------------------------------------------------------+
//|  SK_STOP_BOT.mq5                                                 |
//|  🚀 SK STOP BOT — SR Grid Trading EA v5.1                       |
//|  Main Orchestration File                                         |
//|  Sprint 12 — AI Engine Separation + Native WebSocket Dashboard  |
//|  Build 20260516                                                  |
//|                                                                  |
//|  Architecture: 8-Layer (L0 Foundation → L7 Presentation)        |
//|  Strategy: S/R Bounce → SMC Confluence → AIEngine Decision       |
//|             → Grid Expansion → Hedge/Recovery                   |
//|  Events: E001–E027 (27 trading events)                          |
//|  Components: P001/P002 Stop Trees | P007/P008 Limit Trees        |
//|  Modules: 21 (+3: SMCEngine, AIEngine, NativeWS)                |
//|                                                                  |
//|  AUTH-01: MT5 only — zero MQL4 syntax                           |
//|  AUTH-02: Max 20 grid levels                                     |
//|  AUTH-08: ML/AI advisory only — never executes trades            |
//|  AUTH-10: pipSize = (_Digits==5||_Digits==3)?_Point*10:_Point    |
//|  AUTH-12: External AI failure NEVER halts trading                |
//|  AUTH-13: ONNX file missing → score=0, trading continues         |
//|                                                                  |
//|  ⚠️  STRATEGY TESTER COMPATIBILITY                              |
//|  g_IsTester flag detected in OnInit via MQLInfoInteger(MQL_TESTER)|
//|  When true: Telegram / NewsCalendar / WebSocket / ExternalAI /   |
//|  ZMQ / Dashboard are all silently skipped. Pure trading logic    |
//|  (SignalGenerator → EntryEngine → GridEngine → ExitEngine →      |
//|  HedgeManager → SafetySystems → SMCEngine → MLEngine) runs       |
//|  fully in tester with correct bar-by-bar simulation.             |
//|                                                                  |
//|  📁 MASTER FOLDER RULE                                          |
//|  All edits occur ONLY in the master source folder.               |
//|  Copy → MetaQuotes\MQL5 folder to deploy. Never edit deploy copy.|
//+------------------------------------------------------------------+
#property copyright   "SK STOP BOT — © 2026"
#property link        ""
#property version     "5.10"
#property description "SR Grid + Pure AI/ML + SMC | Strategy Tester Compatible"
#property strict

//════════════════════════════════════════════════════════════════════
//  INCLUDE ALL 21 MODULES + 3 SPRINT 12 ADDITIONS — strict dependency order
//  Sprint 11 additions: SMCEngine (L3)
//  Sprint 12 additions: NativeWS (L7, replaces ZMQPublisher), AIEngine (L3)
//  Must follow: Core → Parameters → LevelDetector → SMCEngine → SignalGenerator
//  AIEngine MUST be LAST (depends on NativeWS + MLEngine + ExternalAI + SafetySystems)
//════════════════════════════════════════════════════════════════════
#include "SK_STOP_BOT_Core.mqh"              // L0: enums, structs, globals, logger, UE
#include "SK_STOP_BOT_Parameters.mqh"        // L0: B1–B12 input params + g_P_* effective cache
#include "SK_STOP_BOT_LevelDetector.mqh"     // L2: multi-TF S/R detection, 6-factor confidence
#include "SK_STOP_BOT_SMCEngine.mqh"         // L3: Order Blocks / FVG / BOS / CHoCH / Sweeps (NEW)
#include "SK_STOP_BOT_SignalGenerator.mqh"   // L3: Pure AI/ML confluence entry signal (UPGRADED)
#include "SK_STOP_BOT_EntryEngine.mqh"       // L4: market order execution, position sync, streaks
#include "SK_STOP_BOT_GridEngine.mqh"        // L4: grid trigger, ATR spacing, level gate matrix
#include "SK_STOP_BOT_PendingTrees.mqh"      // L4: P001/P002/P007/P008 pending order trees
#include "SK_STOP_BOT_ExitEngine.mqh"        // L4: TP + directional BE E009–E012
#include "SK_STOP_BOT_HedgeManager.mqh"      // L5: hedge + shadow + micro recovery E013–E015/E018
#include "SK_STOP_BOT_SafetySystems.mqh"     // L5: NL/FC/CB/SemiAuto E016/E017/E026/E027
#include "SK_STOP_BOT_Dashboard.mqh"         // L7: 13-panel chart dashboard (P004)
#include "SK_STOP_BOT_Telegram.mqh"          // L7: 70 commands + 51 templates (P005/P006)
// ── Sprint 9 additions ────────────────────────────────────────────
#include "SK_STOP_BOT_NewsCalendar.mqh"      // L3: B6 news filter — WebRequest calendar API
#include "SK_STOP_BOT_AdaptiveLearning.mqh"  // L3: G3.04/G3.05/G3.06 adaptive parameter tuning
#include "SK_STOP_BOT_ExportEngine.mqh"      // L7: trades.csv, daily HTML, ZIP archive
#include "SK_STOP_BOT_WebSocket.mqh"         // L7: legacy polling queue (retained for compatibility)
// ── Sprint 10: Dual AI/ML Brain ──────────────────────────────────
#include "SK_STOP_BOT_MLEngine.mqh"          // L3: System 2 — ML-01 to ML-07 (ONNX + MQL5)
#include "SK_STOP_BOT_ExternalAI.mqh"        // L3: System 3 — Claude/GPT-4o/Gemini/Ollama
#include "SK_STOP_BOT_AnalysisEngine.mqh"    // L7: System 1 — Templates 10.1-10.9 + F.3 tree
// ── Sprint 12: Native WebSocket Dashboard (Zero Python) ──────────
// ZMQPublisher.mqh REPLACED by NativeWS — no Python, no ZMQ DLL required.
// The EA runs a self-contained ws2_32.dll WebSocket server on NWS_ServerPort.
#include "SK_STOP_BOT_NativeWS.mqh"          // L7: Native WS server → Browser Dashboard (Sprint 12)
// ── Sprint 12: AI Confluence Executive (Strict AI/ML Separation) ─
// MUST be included AFTER NativeWS (uses NWS_PublishEvent/NWS_EscJson)
// MUST be included AFTER MLEngine + ExternalAI (uses ML_GetBuyScore/ExternalAI_Get*)
// MUST be included AFTER SMCEngine (uses SMCEngine_GetContext)
#include "SK_STOP_BOT_AIEngine.mqh"          // L3: AI Confluence Executive — Sprint 12 Directive

//════════════════════════════════════════════════════════════════════
//  MAIN-EA-ONLY GLOBALS
//════════════════════════════════════════════════════════════════════

datetime g_LastBarTime    = 0;
datetime g_LastDailyReset = 0;
datetime g_LastBackupTime = 0;
int      g_OnTick_Count   = 0;
bool     g_InitComplete   = false;

// ── STRATEGY TESTER COMPATIBILITY FLAG ───────────────────────────
// Detected ONCE in OnInit. All network/UI operations are gated on
// !g_IsTester so the tester runs purely on trading logic with zero
// blocking WebRequest or socket calls.
bool     g_IsTester       = false;
bool     g_IsOptimization = false; // true during parameter optimisation

//════════════════════════════════════════════════════════════════════
//  SK_IsNewBar — fires once per PERIOD_CURRENT bar
//════════════════════════════════════════════════════════════════════
bool SK_IsNewBar() {
   datetime barTime = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(barTime != g_LastBarTime) {
      g_LastBarTime = barTime;
      return true;
   }
   return false;
}

//════════════════════════════════════════════════════════════════════
//  SK_CheckDailyReset — fires at DayResetHour, max once per day
//════════════════════════════════════════════════════════════════════
void SK_CheckDailyReset() {
   MqlDateTime now;
   TimeToStruct(TimeCurrent(), now);
   if(now.hour != DayResetHour) return;
   if(TimeCurrent() - g_LastDailyReset < 23 * 3600) return;

   g_LastDailyReset = TimeCurrent();
   Log_Add(LOG_INFO, StringFormat(
      "🔄 [MAIN] ═══ DAILY RESET BEGIN | %02d:%02d | Balance: %.2f ═══",
      now.hour, now.min, AccountInfoDouble(ACCOUNT_BALANCE)));

   g_DailyLimitHit = true;
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 1/12: Entries locked");

   EE_SyncPositions();
   for(int i = g_PositionCount - 1; i >= 0; i--) {
      double minClose = BrokerCommission * g_Positions[i].lotSize * 2.0;
      if(g_Positions[i].floatingPL > 0.0 && g_Positions[i].floatingPL < minClose)
         EntryEngine_ClosePosition(g_Positions[i].ticket, "DAILY_RESET_LOW_PROFIT");
   }
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 2/12: Low-profit positions reviewed");

   double eodBalance = AccountInfoDouble(ACCOUNT_BALANCE);
   double eodEquity  = AccountInfoDouble(ACCOUNT_EQUITY);
   Log_Add(LOG_INFO, StringFormat(
      "🔄 [MAIN] Reset 3/12: EOD snapshot | Balance: %.2f | Equity: %.2f",
      eodBalance, eodEquity));

   EntryEngine_DailyReset();
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 4/12: Daily accumulators reset");

   if(EnableAdaptiveLearning) AdaptiveLearning_Save();
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 5/12: Adaptive baselines saved");

   if(EnableAdaptiveLearning) AdaptiveLearning_OnNewBar();
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 6/12: G3.01 review cycle");

   if(!g_IsTester && EnableDailySummary) ExportEngine_ForceDaily();
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 7/12: Daily HTML report");

   if(!g_IsTester && EnableWeeklyZip) ExportEngine_ForceBundle();
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 8/12: ZIP archive");

   if(!g_IsTester) {
      double winRate  = EnableAdaptiveLearning ? AdaptiveLearning_GetWinRate() : 0.0;
      double pnlToday = ExportEngine_PnLToday();
      double commToday= ExportEngine_CommToday();
      string summary  = StringFormat(
         "📊 Daily Summary %s\n"
         "Balance: $%.2f | Equity: $%.2f\n"
         "Trades: %d | TP: %d | SL: %d\n"
         "PnL: $%.2f | Comm: $%.2f | Net: $%.2f\n"
         "Win Rate: %.1f%%",
         TimeToString(TimeCurrent(), TIME_DATE),
         eodBalance, eodEquity,
         g_TotalTodayTrades, g_TodayTPHits, g_TodaySLHits,
         pnlToday, commToday, pnlToday - commToday, winRate);
      TG_Send(summary, NOTIFY_IMPORTANT);
   }
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 9/12: Telegram summary");

   g_DailyLimitHit = false;
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 10/12: Entries unlocked");
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 11/12: G3.06 session quality evaluation");

   if(EnableMLEngine)  ML_DailyReset();
   if(!g_IsTester)    ExternalAI_DailyReset();
   if(EnableAIEngine) AIEngine_DailyReset();
   Log_Add(LOG_INFO, "🔄 [MAIN] Reset 12/12: ML/AI/AIEngine daily counters reset");

   Log_Add(LOG_INFO, StringFormat(
      "🔄 [MAIN] ═══ DAILY RESET COMPLETE | %02d:%02d | Balance: %.2f ═══",
      now.hour, now.min, AccountInfoDouble(ACCOUNT_BALANCE)));
}

//════════════════════════════════════════════════════════════════════
//  SK_PlaceInitialTrees — manual S/R mode
//════════════════════════════════════════════════════════════════════
void SK_PlaceInitialTrees() {
   bool manualSet = (ManualSupport > 0.0 && ManualResistance > 0.0);
   if(!manualSet) {
      Log_Add(LOG_INFO, "🌲 [MAIN] Auto mode — pending trees deferred to level detection");
      return;
   }
   if(!PendingTrees_PlaceBuyStopTree(ManualResistance))
      Log_Add(LOG_WARNING, StringFormat("⚠️ [MAIN] P001 BuyStop FAILED | Base: %.5f", ManualResistance));
   if(!PendingTrees_PlaceSellStopTree(ManualSupport))
      Log_Add(LOG_WARNING, StringFormat("⚠️ [MAIN] P002 SellStop FAILED | Base: %.5f", ManualSupport));
   if(!PendingTrees_PlaceBuyLimitTree(ManualSupport))
      Log_Add(LOG_WARNING, StringFormat("⚠️ [MAIN] P007 BuyLimit FAILED | Base: %.5f", ManualSupport));
   if(!PendingTrees_PlaceSellLimitTree(ManualResistance))
      Log_Add(LOG_WARNING, StringFormat("⚠️ [MAIN] P008 SellLimit FAILED | Base: %.5f", ManualResistance));
   Log_Add(LOG_INFO, StringFormat(
      "🌲 [MAIN] Initial trees placed | Support: %.5f | Resistance: %.5f",
      ManualSupport, ManualResistance));
}

//════════════════════════════════════════════════════════════════════
//  OnInit — 27-step initialisation (25 original + 2 Sprint 11)
//
//  TESTER COMPATIBILITY: Steps flagged [SKIP-TESTER] are entirely
//  bypassed when g_IsTester=true to prevent blocking WebRequest or
//  socket operations. All pure trading-logic steps run normally.
//════════════════════════════════════════════════════════════════════
int OnInit() {

   //── Pre-step: detect tester / optimisation ───────────────────────
   g_IsTester       = (bool)MQLInfoInteger(MQL_TESTER);
   g_IsOptimization = (bool)MQLInfoInteger(MQL_OPTIMIZATION);

   //── Step 1: Logger ────────────────────────────────────────────────
   Log_Init(LogLevel, LogToFile && !g_IsTester); // no file log in tester
   Log_Add(LOG_INFO, "═══════════════════════════════════════════════════════");
   Log_Add(LOG_INFO, StringFormat(
      "🚀 %s v%s (Build %d) | %s %s | Magic: %d%s",
      SK_EA_NAME, "5.10", 20260517,
      _Symbol, EnumToString(Period()), MagicNumber,
      g_IsTester ? " | 🧪 TESTER MODE" : ""));
   Log_Add(LOG_INFO, StringFormat(
      "   PureAI: %s | SMC: %s | MLEngine: %s | AIEngine: %s | ExtAI: %s | WebDash: %s",
      PureAIConfluenceMode ? "ON" : "OFF",
      EnableSMCEngine      ? "ON" : "OFF",
      EnableMLEngine       ? "ON" : "OFF",
      EnableAIEngine       ? "ON" : "OFF",
      (EnableExternalAI && !g_IsTester) ? "ON" : (g_IsTester ? "SKIP(TESTER)" : "OFF"),
      (EnableWebDashboard && !g_IsTester) ? "ON" : (g_IsTester ? "SKIP(TESTER)" : "OFF")));
   Log_Add(LOG_INFO, "═══════════════════════════════════════════════════════");

   //── Step 2: Update Engine ─────────────────────────────────────────
   if(!g_IsTester) {
      string patchFile = UE_FindLatestPatch();
      if(patchFile != "") {
         if(UE_LoadPatch(patchFile))
            Log_Add(LOG_INFO, StringFormat("🔧 [MAIN] Patch: %s", patchFile));
         else
            Log_Add(LOG_WARNING, StringFormat("⚠️ [MAIN] Patch load failed: %s", patchFile));
      }
   } else {
      Log_Add(LOG_INFO, "🔧 [MAIN] Step 2: Patch engine skipped in tester");
   }

   //── Step 3: Parameters ────────────────────────────────────────────
   Params_InitEffective();
   Params_InitEffective_AIExt(); // Sprint 11: AI/ML weight caching
   if(!Params_ValidateOnInit()) {
      Log_Add(LOG_CRITICAL, "❌ [MAIN] Parameter validation FAILED");
      return INIT_PARAMETERS_INCORRECT;
   }

   //── Step 4: Terminal / symbol trade checks ────────────────────────
   if(!g_IsTester) { // tester always allows trading
      if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)) {
         Log_Add(LOG_CRITICAL, "❌ [MAIN] TERMINAL_TRADE_ALLOWED=false");
         return INIT_PARAMETERS_INCORRECT;
      }
   }
   ENUM_SYMBOL_TRADE_MODE tradeMode =
      (ENUM_SYMBOL_TRADE_MODE)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE);
   if(tradeMode == SYMBOL_TRADE_MODE_DISABLED || tradeMode == SYMBOL_TRADE_MODE_CLOSEONLY) {
      Log_Add(LOG_CRITICAL, StringFormat(
         "❌ [MAIN] Symbol %s trade mode = %s", _Symbol, EnumToString(tradeMode)));
      return INIT_PARAMETERS_INCORRECT;
   }

   //── Step 5: Entry Engine (pip size + tick value) ──────────────────
   EntryEngine_Init();
   // g_PipSize dynamically normalised for any symbol here (AUTH-10)

   //── Step 6: Level Detector ────────────────────────────────────────
   // LevelDetector_Init() already calls ForceRefresh() internally.
   // Calling ForceRefresh() again explicitly was causing a DOUBLE full scan
   // on every init — 2× the buffer overflow warnings on BTCUSD M1 (600+ lines
   // at 16:13:52 in the log). LevelDetector_Init() is sufficient.
   LevelDetector_Init();

   //── Step 7: SMC Engine (NEW Sprint 11) ───────────────────────────
   if(EnableSMCEngine) {
      SMCEngine_Init();
      Log_Add(LOG_INFO, StringFormat(
         "📐 [MAIN] SMCEngine initialised | OB lookback: %d | FVG min: %.1f pips | BOS: %s | CHoCH: %s | Sweeps: %s",
         SMC_OrderBlockLookback, SMC_FVGMinPips,
         EnableBOSDetection ? "ON" : "OFF",
         EnableCHoCHDetection ? "ON" : "OFF",
         EnableLiquiditySweep ? "ON" : "OFF"));
   } else {
      Log_Add(LOG_INFO, "📐 [MAIN] SMCEngine disabled (EnableSMCEngine=false)");
   }

   //── Step 8: Signal Generator (Pure AI/ML confluence) ─────────────
   SignalGenerator_Init();

   //── Step 9: Grid Engine ───────────────────────────────────────────
   GridEngine_Init();

   //── Step 10: Pending Trees ────────────────────────────────────────
   PendingTrees_Init();

   //── Step 11: Exit Engine ──────────────────────────────────────────
   ExitEngine_Init();

   //── Step 12: Hedge Manager ────────────────────────────────────────
   HedgeManager_Init();

   //── Step 13: Safety Systems ───────────────────────────────────────
   SafetySystems_Init();

   //── Step 14: Dashboard [SKIP-TESTER] ─────────────────────────────
   if(!g_IsTester) {
      Dashboard_Init(false);
   } else {
      Log_Add(LOG_INFO, "📊 [MAIN] Step 14: Dashboard skipped in tester");
   }

   //── Step 15: Telegram [SKIP-TESTER] ──────────────────────────────
   if(!g_IsTester && EnableTelegram) {
      Telegram_Init();
   } else if(g_IsTester) {
      Log_Add(LOG_INFO, "📣 [MAIN] Step 15: Telegram skipped in tester");
   }

   //── Step 16: NewsCalendar [SKIP-TESTER] ──────────────────────────
   // WebRequest is not allowed in the MT5 strategy tester.
   // g_NewsBlockActive remains false in tester → all trades allowed.
   if(!g_IsTester && UseNewsFilter) {
      NewsCalendar_Init();
   } else if(g_IsTester) {
      Log_Add(LOG_INFO, "📰 [MAIN] Step 16: NewsCalendar skipped (tester — WebRequest blocked)");
      g_NewsBlockActive = false;
   } else {
      Log_Add(LOG_INFO, "📰 [MAIN] Step 16: NewsCalendar skipped (UseNewsFilter=false)");
   }

   //── Step 17: ExportEngine [SKIP-TESTER] ──────────────────────────
   if(!g_IsTester) {
      ExportEngine_Init();
   } else {
      Log_Add(LOG_INFO, "📤 [MAIN] Step 17: ExportEngine skipped in tester");
   }

   //── Step 18: Legacy WebSocket [SUPERSEDED — do NOT init] ─────────
   // WebSocket.mqh (polling mode) has been REPLACED by NativeWS.mqh
   // (Sprint 12). Both modules bind port 8765. If WebSocket_Init() is
   // called, it binds FIRST and captures all browser connections before
   // NativeWS can — causing "Handshake failed" on every connect because
   // the legacy socket cannot complete RFC 6455 negotiation.
   // FIX: Never call WebSocket_Init(). The module is still #include-d
   // (for compile compatibility) but its init/tick/timer/deinit are all
   // skipped so NativeWS owns port 8765 exclusively.
   Log_Add(LOG_INFO, "🔌 [MAIN] Step 18: Legacy WebSocket SUPPRESSED — NativeWS owns port exclusively");

   //── Step 19: AdaptiveLearning ─────────────────────────────────────
   // AL runs in tester — it improves parameter quality from backtest data.
   // File I/O is allowed in tester (reads/writes MQL5\Files).
   if(EnableAdaptiveLearning) {
      AdaptiveLearning_Init();
   } else {
      Log_Add(LOG_INFO, "🧠 [MAIN] Step 19: AdaptiveLearning disabled");
   }

   //── Step 20: MLEngine ─────────────────────────────────────────────
   // ONNX inference runs in tester. AUTH-13: missing ONNX → score=0.
   ML_InitAllModels();

   //── Step 21: ExternalAI [SKIP-TESTER] ────────────────────────────
   if(!g_IsTester) {
      ExternalAI_Init();
   } else {
      Log_Add(LOG_INFO, "🤖 [MAIN] Step 21: ExternalAI skipped in tester (AUTH-12 safe)");
   }

   //── Step 22: AnalysisEngine [SKIP-TESTER partially] ──────────────
   // AnalysisEngine sends Telegram reports — skip that in tester.
   // Core state-machine logic is tester-safe.
   if(!g_IsTester) {
      AnalysisEngine_Init();
   } else {
      Log_Add(LOG_INFO, "📊 [MAIN] Step 22: AnalysisEngine Telegram reporting skipped in tester");
   }

   //── Step 23: Native WebSocket Server [SKIP-TESTER] (Sprint 12) ──
   // Zero Python dependency. EA binds a WebSocket server via ws2_32.dll.
   // Dashboard HTML served at http://127.0.0.1:{NWS_ServerPort}/
   if(!g_IsTester && EnableWebDashboard) {
      NWS_Init();
      Log_Add(LOG_INFO, StringFormat(
         "🌐 [MAIN] Step 23: NativeWS server ready | ws://127.0.0.1:%d | "
         "Dashboard: http://127.0.0.1:%d/", NWS_ServerPort, NWS_ServerPort));
   } else if(g_IsTester) {
      Log_Add(LOG_INFO, "🌐 [MAIN] Step 23: NativeWS/Dashboard skipped in tester");
   }

   //── Step 23b: AI Engine [TESTER-SAFE] (Sprint 12 — Strict Separation) ─
   // AIEngine runs in tester — pure confluence math, no network calls.
   // Depends on: MLEngine (Step 20) + SMCEngine (Step 7) + NativeWS (Step 23).
   // NativeWS must be initialised first so g_NWS_Ready is valid for publishing.
   if(EnableAIEngine) {
      AIEngine_Init();
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [MAIN] Step 23b: AIEngine ready | ML:%.0f%% SMC:%.0f%% Trend:%.0f%%"
         " | RequireBOS:%s | RequireSweep:%s | MinML:%.2f | Journal:%s",
         MLSignalWeight*100, SMCSignalWeight*100, TrendSignalWeight*100,
         AIEngine_RequireBOS    ? "ON" : "off",
         AIEngine_RequireSweep  ? "ON" : "off",
         AIEngine_MinMLScore,
         AIEngine_JournalDecisions ? "ON" : "off"));
   } else {
      Log_Add(LOG_INFO, "🧠 [MAIN] Step 23b: AIEngine disabled (EnableAIEngine=false)");
   }

   //── Step 24: 500ms timer [TESTER-SAFE] ───────────────────────────
   // OnTimer does NOT fire in strategy tester by default.
   // When it does fire (visual tester), all network tasks are gated
   // on !g_IsTester inside OnTimer — fully safe.
   if(!g_IsTester) {
      if(!EventSetMillisecondTimer(500))
         Log_Add(LOG_WARNING, "⚠️ [MAIN] EventSetMillisecondTimer(500) failed");
   }

   //── Step 25: Initial pending trees ───────────────────────────────
   SK_PlaceInitialTrees();

   //── Step 26: Registry + finalise ─────────────────────────────────
   if(!g_IsTester) UE_PrintRegistry();
   g_InitComplete   = true;
   g_LastDailyReset = TimeCurrent();

   // FSM: advance from S0_INIT → S1_IDLE to confirm EA is ready.
   // Without this, g_State remains S0_INIT indefinitely when no signal
   // fires on the first few ticks, causing misleading "Dead Session"
   // display on the dashboard. S1_IDLE = init done, awaiting signal.
   if(g_State == S0_INIT) g_State = S1_IDLE;

   // Initial session update so first dashboard render shows real session.
   // Also detects crypto symbol (caches g_IsCrypto) before OnTimer fires.
   SK_UpdateSession();

   Log_Add(LOG_INFO, StringFormat(
      "✅ [MAIN] Init complete | SR levels: %d | Positions: %d | State: %s"
      " | PipSize: %.5f | TickVal: %.5f | Regime: %s",
      LevelDetector_ActiveCount(), g_PositionCount,
      EnumToString(g_State), g_PipSize, g_TickValue,
      EnumToString(g_Regime)));

   return INIT_SUCCEEDED;
}

//════════════════════════════════════════════════════════════════════
//  OnTick — 14-step chain (13 original + SMC update)
//
//  TESTER: All steps run. Network/UI gated inside each module.
//  PERFORMANCE NOTE: In optimisation mode, log verbosity auto-drops
//  to LOG_WARNING to minimise I/O overhead.
//════════════════════════════════════════════════════════════════════
void OnTick() {

   //── Step 1: Guard ────────────────────────────────────────────────
   if(!g_InitComplete) return;
   g_OnTick_Count++;

   // Reduce log noise during mass-optimisation runs
   if(g_IsOptimization && g_OnTick_Count == 1)
      Log_SetLevel(LOG_WARNING);

   if(SafetySystems_CBActive()) return;

   //── Step 2: Position sync ─────────────────────────────────────────
   EE_SyncPositions();

   //── Step 3: Equity tracker ────────────────────────────────────────
   EntryEngine_UpdateEquityTracker();

   //── Step 4: Level detector tick ───────────────────────────────────
   LevelDetector_OnTick();

   //── Step 5: New-bar sub-tasks ─────────────────────────────────────
   bool newBar = SK_IsNewBar();
   if(newBar) {
      LevelDetector_OnNewBar();
      GridEngine_UpdateATR();
      GridEngine_UpdateEMAs();
      PendingTrees_OnNewBar();
      EntryEngine_CheckStreakPause();
      if(EnableAdaptiveLearning) AdaptiveLearning_OnNewBar();
      if(EnableMLEngine)         ML_OnNewBar();

      // Sprint 11: SMC Engine full scan on each new bar
      // (FVG / OB / BOS / CHoCH are bar-level structures)
      if(EnableSMCEngine) SMCEngine_OnNewBar();
   }

   //── Step 5b: SMC intra-tick update (sweep detection requires tick data)
   if(EnableSMCEngine && EnableLiquiditySweep) SMCEngine_OnTick();

   //── Step 6: Daily reset ───────────────────────────────────────────
   SK_CheckDailyReset();

   //── Step 7: Pending trees ─────────────────────────────────────────
   PendingTrees_OnTick();

   //── Step 8: Safety systems ────────────────────────────────────────
   SafetySystems_OnTick();
   if(!g_IsTester && UseNewsFilter)
      g_NewsBlockActive = NewsCalendar_IsTradingPaused();

   //── Step 9: Exit engine ───────────────────────────────────────────
   ExitEngine_OnTick();

   //── Step 10: Hedge manager ────────────────────────────────────────
   HedgeManager_OnTick();

   //── Step 11: Grid engine ──────────────────────────────────────────
   GridEngine_OnTick();

   //── Step 12: Initial entry signal (Pure AI/ML confluence) ─────────
   // ML-02 adverse regime VETO + ML-07 cross-pair VETO block entries.
   // ML-03 timing delay defers entry to next bar.
   // SMCEngine context injected into SignalGenerator for feature vector.
   bool mlVeto  = EnableMLEngine && ML_IsVetoActive();
   bool mlDelay = EnableMLEngine && ML03_IsDelayActive();

   if(!mlVeto && !mlDelay &&
      (g_PositionCount == 0 ||
       g_State == S0_INIT || g_State == S1_IDLE || g_State == S2_SIGNAL_DETECT)) {
      SK_Signal sig;
      if(SignalGenerator_Evaluate(sig)) {
         EntryEngine_ExecuteSignal(sig);
      }
   } else if(mlVeto && newBar) {
      Log_Add(LOG_WARNING, "🚫 [MAIN] ML VETO — new entries blocked");
      if(!g_IsTester && EnableMLVetoNotify)
         TG_Send("🚫 [ML VETO] ML-02/ML-07 guard active. Entries blocked.", NOTIFY_IMPORTANT);
   } else if(mlDelay && newBar) {
      Log_Add(LOG_INFO, "⏳ [MAIN] ML-03 timing delay — entry deferred");
   }

   //── Step 13: NativeWS tick — accept new connections + poll commands ─
   if(!g_IsTester && EnableWebDashboard)
      NWS_OnTick();

   //── Step 14: WebSocket legacy tick ───────────────────────────────
   // Legacy WebSocket_OnTick() SUPPRESSED — NativeWS owns port exclusively.
}


//════════════════════════════════════════════════════════════════════
//  OnTimer — 500ms repeating
//  ALL network/UI tasks gated on !g_IsTester
//════════════════════════════════════════════════════════════════════
void OnTimer() {
   if(!g_InitComplete || g_IsTester) return;
   datetime now = TimeCurrent();

   static datetime s_Last5s    = 0;
   static datetime s_Last10s   = 0;
   static datetime s_Last60s   = 0;
   static datetime s_Last3600s = 0;

   //── Every 500ms: Session update + Dashboard + NativeWS broadcast ─
   SK_UpdateSession();           // Update forex/crypto session label (never SESSION_DEAD for crypto)
   Dashboard_Update();
   // Legacy WebSocket_OnTimer() SUPPRESSED — NativeWS owns port exclusively.
   if(EnableWebDashboard) NWS_OnTimer();

   //── Every 5s: Telegram + ML veto notify ──────────────────────────
   if(now - s_Last5s >= 5) {
      s_Last5s = now;
      if(EnableTelegram) Telegram_OnTimer();
      {
         static bool s_VetoNotified = false;
         bool vetoNow = (EnableMLEngine && ML_IsVetoActive());
         if(vetoNow && !s_VetoNotified) {
            TG_Send("🚫 [ML VETO] ML-02/ML-07 active. Entries blocked.", NOTIFY_IMPORTANT);
            s_VetoNotified = true;
         } else if(!vetoNow) {
            s_VetoNotified = false;
         }
      }
   }

   //── Every 10s: AnalysisEngine ────────────────────────────────────
   if(now - s_Last10s >= 10) {
      s_Last10s = now;
      AnalysisEngine_OnTimer();
   }

   //── Every 60s: ExportEngine + NewsCalendar ────────────────────────
   if(now - s_Last60s >= 60) {
      s_Last60s = now;
      ExportEngine_OnTimer();
      if(UseNewsFilter) NewsCalendar_OnTimer();
   }

   //── Every 3600s: AdaptiveLearning backup ─────────────────────────
   if(now - s_Last3600s >= 3600) {
      s_Last3600s = now;
      if(EnableAdaptiveLearning) {
         AdaptiveLearning_Save();
         g_LastBackupTime = now;
         Log_Add(LOG_INFO, "💾 [MAIN] Hourly AdaptiveLearning backup");
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  OnTradeTransaction — fill dispatch + close logging
//════════════════════════════════════════════════════════════════════
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest     &request,
                        const MqlTradeResult      &result) {
   if(!g_InitComplete) return;
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(trans.deal)) return;

   long dealMagic = HistoryDealGetInteger(trans.deal, DEAL_MAGIC);
   if(!EE_IsOurMagic(dealMagic)) return;

   long   dealEntry   = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   ulong  orderTicket = (ulong)HistoryDealGetInteger(trans.deal, DEAL_ORDER);
   double fillPrice   = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
   double lots        = HistoryDealGetDouble(trans.deal, DEAL_VOLUME);

   if(orderTicket == 0 || fillPrice <= 0 || lots <= 0) return;

   if(dealEntry == DEAL_ENTRY_IN) {
      PendingTrees_OnFill(orderTicket, fillPrice, lots);
      Log_Add(LOG_INFO, StringFormat(
         "✅ [MAIN] Fill | Order: %llu | Deal: %llu | Price: %.5f | Lots: %.2f",
         orderTicket, trans.deal, fillPrice, lots));
      // Notify dashboard via NativeWS
      if(!g_IsTester && EnableWebDashboard)
         NWS_PublishEvent("TRADE_OPEN", StringFormat(
            "{\"ticket\":%llu,\"price\":%.5f,\"lots\":%.2f}", orderTicket, fillPrice, lots));
      return;
   }

   if(dealEntry == DEAL_ENTRY_OUT) {
      double   grossPnL  = HistoryDealGetDouble(trans.deal, DEAL_PROFIT);
      datetime closeTime = (datetime)HistoryDealGetInteger(trans.deal, DEAL_TIME);

      if(!g_IsTester) ExportEngine_OnDealClose(trans.deal, orderTicket, closeTime, fillPrice, lots, grossPnL);

      if(EnableAdaptiveLearning) {
         double            entryPrice = fillPrice;
         datetime          openTime   = closeTime;
         ENUM_SK_TRADE_DIR dir        = DIR_BUY;
         long posId = HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
         if(HistorySelectByPosition(posId)) {
            int total = HistoryDealsTotal();
            for(int i = 0; i < total; i++) {
               ulong d = HistoryDealGetTicket(i);
               if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN) {
                  entryPrice = HistoryDealGetDouble(d, DEAL_PRICE);
                  openTime   = (datetime)HistoryDealGetInteger(d, DEAL_TIME);
                  long dType = HistoryDealGetInteger(d, DEAL_TYPE);
                  dir = (dType == DEAL_TYPE_BUY) ? DIR_BUY : DIR_SELL;
                  break;
               }
            }
         }
         double pips = (g_PipSize > 0)
            ? ((dir==DIR_BUY) ? (fillPrice-entryPrice)/g_PipSize : (entryPrice-fillPrice)/g_PipSize)
            : 0;
         double commission = BrokerCommission * lots;
         double netPnL     = grossPnL - commission;
         AdaptiveLearning_OnPositionClose(
            orderTicket, (netPnL > 0), netPnL, pips, lots, dir,
            entryPrice, fillPrice, openTime);
      }

      Log_Add(LOG_INFO, StringFormat(
         "✅ [MAIN] Close | Order: %llu | Price: %.5f | Lots: %.2f | PnL: %.2f",
         orderTicket, fillPrice, lots, grossPnL));

      if(!g_IsTester && EnableWebDashboard)
         NWS_PublishEvent("TRADE_CLOSE", StringFormat(
            "{\"ticket\":%llu,\"price\":%.5f,\"lots\":%.2f,\"pnl\":%.2f}",
            orderTicket, fillPrice, lots, grossPnL));
      return;
   }
}

//════════════════════════════════════════════════════════════════════
//  OnDeinit — graceful shutdown L7 → L0
//════════════════════════════════════════════════════════════════════
void OnDeinit(const int reason) {
   EventKillTimer();

   string reasonStr;
   switch(reason) {
      case REASON_REMOVE:      reasonStr = "REMOVE";      break;
      case REASON_RECOMPILE:   reasonStr = "RECOMPILE";   break;
      case REASON_CHARTCHANGE: reasonStr = "CHARTCHANGE"; break;
      case REASON_CHARTCLOSE:  reasonStr = "CHARTCLOSE";  break;
      case REASON_PARAMETERS:  reasonStr = "PARAMETERS";  break;
      case REASON_ACCOUNT:     reasonStr = "ACCOUNT";     break;
      case REASON_TEMPLATE:    reasonStr = "TEMPLATE";    break;
      case REASON_INITFAILED:  reasonStr = "INITFAILED";  break;
      default: reasonStr = "OTHER(" + IntegerToString(reason) + ")"; break;
   }
   Log_Add(LOG_INFO, StringFormat(
      "⏹️ [MAIN] OnDeinit | %s | Ticks: %d | Positions: %d",
      reasonStr, g_OnTick_Count, g_PositionCount));

   if(!g_IsTester) {
      Telegram_Deinit();
      Dashboard_Destroy();
      AnalysisEngine_Deinit();
      ExportEngine_OnDeinit();
      // Legacy WebSocket_Deinit() SUPPRESSED — NativeWS owns port exclusively.
      if(EnableWebDashboard) NWS_Deinit();
   }

   ML_Deinit();
   if(EnableSMCEngine) SMCEngine_Deinit();
   if(EnableAdaptiveLearning) AdaptiveLearning_Deinit();

   Log_Add(LOG_INFO, "✅ [MAIN] Shutdown complete");
   Log_Close();
}

//════════════════════════════════════════════════════════════════════
//  OnChartEvent — dashboard buttons + keyboard shortcuts
//════════════════════════════════════════════════════════════════════
void OnChartEvent(const int     id,
                  const long   &lparam,
                  const double &dparam,
                  const string &sparam) {
   if(!g_InitComplete || g_IsTester) return;

   if(id == CHARTEVENT_OBJECT_CLICK) {
      // Route ALL dashboard clicks through Dashboard_OnClick().
      // This handles: tab buttons (SK_DB_TAB_1..5), SA approve/reject,
      // CB resume prompt, and any future dashboard controls.
      if(Dashboard_OnClick(sparam)) return;
   }

   if(id == CHARTEVENT_KEYDOWN) {
      int key = (int)lparam;
      // Tab switching: keys 1–5 (numrow)
      if(key == 49) { Dashboard_SetTab(1); }    // 1 — OVERVIEW
      if(key == 50) { Dashboard_SetTab(2); }    // 2 — GRID
      if(key == 51) { Dashboard_SetTab(3); }    // 3 — AI/ML
      if(key == 52) { Dashboard_SetTab(4); }    // 4 — SAFETY
      if(key == 53) { Dashboard_SetTab(5); }    // 5 — NEWS CALENDAR
      if(key == 54) { Dashboard_SetTab(6); }    // 6 — ANALYSIS ENGINE
      // Global controls
      if(key == 68) { Dashboard_SetGlassMode(!g_DB_GlassMode); }          // D — glass mode
      if(key == 82) { LevelDetector_ForceRefresh(); Dashboard_Update(); }  // R — refresh levels
      if(key == 80) { LevelDetector_PrintSummary(); }                      // P — print levels
      if(key == 65) { AE_RequestAnalysis(); }                              // A — AI analysis
      if(key == 81) { AE_RequestQuick(); }                                 // Q — quick analysis
      if(key == 83) { SMCEngine_PrintSummary(); }                          // S — SMC summary
   }
}

//+------------------------------------------------------------------+
//  END OF FILE
//+------------------------------------------------------------------+
