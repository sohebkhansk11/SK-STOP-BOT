//+------------------------------------------------------------------+
//|  SK_STOP_BOT_Parameters.mqh                                      |
//|  ⚙️ Layer 0 — All Input Parameters B1–B9 + Patch Override        |
//|  111 parameters across 9 categories + B7-EXT adaptive bounds     |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_PARAMETERS_MQH
#define SK_STOP_BOT_PARAMETERS_MQH

#include "SK_STOP_BOT_Core.mqh"

//════════════════════════════════════════════════════════════════════
//  ⚙️ CATEGORY B1 — MANUAL MODE (13 params)
//════════════════════════════════════════════════════════════════════
input group "━━━ 📌 B1 · MANUAL MODE ━━━"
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
input double   BaseLotSizeAI              = 0.05;       // Base lot for LOT_AI_BASED method [0.01–1.0]
input double   MaxLotSize                 = 2.0;        // Hard lot cap [0.5–10.0]
input bool     VolumeConfirmation         = true;       // Require volume confirmation

//════════════════════════════════════════════════════════════════════
//  🤖 CATEGORY B2 — AUTO MODE (18 params)
//════════════════════════════════════════════════════════════════════
input group "━━━ 🤖 B2 · AUTO MODE ━━━"
input bool     EnableAutoMode             = true;       // Enable auto S/R detection
input ENUM_TIMEFRAMES AutoDetectionTF     = PERIOD_H1;  // Primary detection timeframe
input int      MinConfidenceThreshold     = 70;         // Min confidence score [50–95]
input bool     MultiTimeframeAnalysis     = true;       // Use multi-TF confirmation
input bool     EnableAILotSizing          = true;       // AI adjusts lot with confidence
input bool     ScanM15                    = true;       // Scan M15 timeframe
input bool     ScanM30                    = true;       // Scan M30 timeframe
input bool     ScanH1                     = true;       // Scan H1 timeframe
input bool     ScanH4                     = true;       // Scan H4 timeframe
input bool     ScanD1                     = true;       // Scan D1 timeframe
input int      MinTouchesRequired         = 3;          // Min S/R touches [2–10]
input int      LevelStrengthMin           = 40;         // Min level score to enter registry [0–70] (Part 6 §34.7)
input bool     EnablePatternDetection     = true;       // Detect candlestick patterns
input bool     EnableVolumeConfirmCheck   = true;       // Volume filter in auto mode
input int      VolumeThresholdPercent      = 150;        // Volume % threshold [100–300] (R3-002 canonical name)
input bool     EnableTrendBooster         = false;      // Scale lots with trend
input double   TrendBoosterMultiplier     = 1.25;       // Lot multiplier [1.0–2.0]
input int      ATRPeriod                  = 14;         // ATR period [5–50]
input double   ATRGridFactor              = 0.50;       // ATR × factor = grid step [0.2–1.0]
input double   ATRLotMultiplier           = 1.50;       // ATR lot scaling factor [0.5–3.0] (LOT_ATR_DYNAMIC only, EXEC-14)

//════════════════════════════════════════════════════════════════════
//  🛡️ CATEGORY B3 — SAFETY & RISK (7 params)
//════════════════════════════════════════════════════════════════════
input group "━━━ 🛡️ B3 · SAFETY & RISK ━━━"
input double   MaxDrawdownPercent         = 20.0;       // Max account drawdown % [5–50]
input double   DailyLossLimit             = 500.0;      // Daily $ loss limit [50–10000]
input double   DailyLossLimitPct          = 5.0;        // Daily % loss limit [0=off]
input ENUM_SPREAD_CATEGORY SpreadCategory = SPREAD_CUSTOM; // Spread preset: MAJOR(5)/MINOR(10)/EXOTIC(40)/CUSTOM
input int      MaxSpread                  = 10000;      // Max spread pips (AUTO-SCALED at init for crypto/exotic)
input double   BrokerCommission           = 0.0;        // Commission $/lot round-trip
input bool     EnableBelowSupportGrid     = false;      // Allow grid below support L5+

//════════════════════════════════════════════════════════════════════
//  🌐 CATEGORY B4 — GLOBAL (13 params)
//════════════════════════════════════════════════════════════════════
input group "━━━ 🌐 B4 · GLOBAL ━━━"
input int      MagicNumber                = 20260419;   // EA magic number
input int      MaxSlippage                = 3;          // Max slippage (points) [0–50]
input string   TradeComment               = "SKBOT_v5"; // Order comment
input int      ServerTimezone             = 2;          // Server GMT offset [-12..+14]
input bool     DaylightSavingAdjust       = true;       // Auto DST adjustment
input ENUM_SK_LOG_LEVEL LogLevel          = LOG_INFO;   // Log verbosity
input bool     LogToFile                  = true;       // Write log to file
input int      BackupIntervalHours        = 24;         // State backup frequency [1–168]
input string   ExportPath                 = "SK_STOP_BOT\\"; // Export folder
input string   AutoProfileLoad            = "";         // Auto-load profile file
input int      DayResetHour               = 0;          // Daily reset hour (server) [0–23]
input bool     EnableHighRiskGridMode     = false;      // Allow L9–L16 (requires MarginLvl≥300%/400%)
input bool     EnableExtremeRiskGridMode  = false;      // Allow L17–L20 (requires MarginLvl≥400% + 60s Telegram confirm)

//════════════════════════════════════════════════════════════════════
//  📣 CATEGORY B5 — NOTIFICATIONS (18 params)
//════════════════════════════════════════════════════════════════════
input group "━━━ 📣 B5 · NOTIFICATIONS ━━━"
input bool     EnableTelegram             = true;       // Telegram notifications
input string   TelegramBotToken           = "";         // Bot API token
input string   TelegramChatID             = "";         // Chat/channel ID
input ENUM_SK_NOTIFICATION_LEVEL NotifyLevel = NOTIFY_IMPORTANT; // Notification level
input ENUM_SK_TELEGRAM_FILTER TelegramNotifyFilter = TG_FILTER_ALL; // Event group filter: ALL/ENTRIES/EXITS/ENTRIES_EXITS/RISK/SYSTEM/AI/NONE
input bool     EnableVoiceAlerts          = true;       // Voice (SAPI) alerts
input int      VoiceVolume                = 80;         // Voice volume [0–100]
input int      VoiceSpeed                 = 0;          // Voice speed [-10..+10]
input bool     PushNotifications          = false;      // MT5 push to phone
input bool     EmailAlerts                = false;      // Email alerts on critical events
input string   EmailSMTP                  = "";         // SMTP host (e.g. smtp.gmail.com)
input int      EmailPort                  = 587;        // SMTP port (587=TLS, 465=SSL)
input string   EmailUser                  = "";         // Email account username
input string   EmailPassword              = "";         // Email password — NEVER logged or exported
input bool     AlertOnTradeOpen           = true;       // Alert on grid open
input bool     AlertOnTPHit               = true;       // Alert on TP
input bool     AlertOnSLHit               = true;       // Alert on SL/hedge
input bool     AlertOnBreakeven           = true;       // Alert on breakeven
input bool     AlertOnDailyLimit          = true;       // Alert on daily limit hit

//════════════════════════════════════════════════════════════════════
//  📰 CATEGORY B6 — NEWS FILTER (6 params)
//════════════════════════════════════════════════════════════════════
input group "━━━ 📰 B6 · NEWS FILTER ━━━"
input bool     UseNewsFilter              = true;       // Enable news blocking
input bool     BlockHighImpactNews        = true;       // Block HIGH impact events
input bool     BlockMediumImpactNews      = false;      // Block MEDIUM impact events
input int      NewsBlockMinBefore         = 30;         // Block minutes before event
input int      NewsBlockMinAfter          = 30;         // Block minutes after event
input int      NewsRefreshIntervalMin     = 60;         // Calendar refresh [15–240]

//════════════════════════════════════════════════════════════════════
//  🔄 CATEGORY B7 — ADAPTIVE LEARNING (8 params)
//════════════════════════════════════════════════════════════════════
input group "━━━ 🔄 B7 · ADAPTIVE LEARNING ━━━"
input bool     EnableAdaptiveLearning     = true;       // Adaptive parameter tuning
input bool     EnableStreakBooster        = true;       // Scale lots on win streak
input bool     EnableLossStreakProtect    = true;       // Pause on −5 loss streak
input int      AdaptiveReviewDays         = 7;          // Review window (days) [1–30]
input double   AdaptiveMaxLotAdjPct       = 10.0;       // Max lot adj % per review
input int      AdaptiveMinTrades          = 10;         // Min trades for valid review
input bool     EnableRollback             = true;       // Auto-rollback on degradation
input bool     SemiAutoMode               = false;      // Require approval for auto trades

//════════════════════════════════════════════════════════════════════
//  📊 CATEGORY B8 — PROTECTION & RECOVERY (13 params)
//════════════════════════════════════════════════════════════════════
input group "━━━ 📊 B8 · PROTECTION & RECOVERY ━━━"
input bool     EnableBreakeven            = true;       // Breakeven protection
input int      BreakevenReversalPct       = 50;         // Reversal % to trigger BE [30–80]
input int      BreakevenBufferPips        = 2;          // BE SL buffer pips
input bool     EnableHedge                = true;       // Hedge on breakthrough
input int      HedgeBreakthroughPips      = 30;         // Breakthrough distance [10–100]
input bool     EnableShadowHedge          = false;      // Virtual hedge tracking
input bool     EnableMicroHedgeRecovery   = true;       // Micro unwind of hedge
input int      MicroHedgeDivisor          = 3;          // Steps to unwind hedge [1–10]
input bool     EnableNoLossAutoBooking    = true;       // Auto-book profit on reversal
input double   NoLossTriggerUSD           = 50.0;       // Min floating profit to arm [10–5000]
input int      NoLossReversalPercent      = 25;         // Reversal % from peak to trigger NL [5–80]
input int      NoLossPartialClosePercent  = 50;         // % of position closed on NL trigger [10–100]
input int      NoLossBufferPips           = 2;          // Buffer pips above entry after NL booking [0–20]

//════════════════════════════════════════════════════════════════════
//  📤 CATEGORY B9 — EXPORT & REPORTING (6 params)
//════════════════════════════════════════════════════════════════════
input group "━━━ 📤 B9 · EXPORT ━━━"
input bool     EnableTradeExport          = true;       // Export trade CSV log
input bool     EnableDailySummary         = true;       // Daily summary report
input bool     EnableEquityCurveCSV       = true;       // Equity curve CSV (60s sample)
input bool     EnableWeeklyZip            = true;       // Weekly archive ZIP
input bool     SendExportsToTelegram      = false;      // Send files to Telegram
input int      EquitySampleSec            = 60;         // Equity curve sample interval

//════════════════════════════════════════════════════════════════════
//  🔄 CATEGORY B7 EXTENSION — ADAPTIVE TUNING BOUNDS (9 params)
//  G3.04 / G3.05 / G3.06 adaptive boundary parameters.
//  Added Sprint 8B per SK_EA_PART05A_ADAPTIVE_G304_G306_SAFEGUARDS.md
//════════════════════════════════════════════════════════════════════
input group "━━━ 🔄 B7-EXT · ADAPTIVE BOUNDS ━━━"
input int      TP_ADAPTIVE_MIN           = 8;      // Min pips G3.04 may reduce TP to [5–20]
input int      TP_ADAPTIVE_MAX           = 30;     // Max pips G3.04 may expand TP to [10–100]
input int      GRID_ADAPTIVE_MIN         = 5;      // Min grid spacing G3.05 may use [5–10]
input int      GRID_ADAPTIVE_MAX         = 20;     // Max grid spacing G3.05 may use [10–50]
input double   ATRGridFactor_Adaptive    = 0.40;   // ATR multiplier for adaptive grid [0.10–1.00]
input bool     AdaptiveGlobalOverride    = false;  // Share one adaptive state across all symbols
input bool     AutoResumeDailyReset      = true;   // Auto-resume after daily loss CB at next day
input double   RevertWinRateDropPct      = 8.0;    // Win rate drop % that triggers auto-revert [2–20]
input double   RevertPFDropRatio         = 0.85;   // PF ratio drop multiplier that triggers revert [0.5–0.99]

//════════════════════════════════════════════════════════════════════
//  EFFECTIVE PARAMETER CACHE  —  patched at runtime
//════════════════════════════════════════════════════════════════════
// These are the working copies — modified by adaptive engine / patches.
// Strategy logic always reads from g_P_* not directly from inputs.
//════════════════════════════════════════════════════════════════════

double g_P_LotSize                  = 0.05;
int    g_P_GridSpacing              = 10;
int    g_P_TakeProfit               = 10;
int    g_P_MaxGridLevels            = 8;
int    g_P_MinConfidence            = 70;
int    g_P_BreakevenReversalPct     = 50;
double g_P_RiskScale                = 1.0;
double g_P_TrendBooster             = 1.0;
double g_P_DailyLossLimit           = 500.0;
int    g_P_MaxSpread                = 5;
int    g_P_BounceDistance           = 30;
// A3-031 No-Loss companion params (added Sprint 8)
int    g_P_NoLossReversalPercent    = 25;
int    g_P_NoLossPartialClosePct    = 50;
int    g_P_NoLossBufferPips         = 2;

void Params_InitEffective() {
   g_P_LotSize              = UE_GetPatchDouble("LotSize",              LotSize);
   g_P_GridSpacing          = UE_GetPatchInt   ("GridSpacing",          GridSpacing);
   g_P_TakeProfit           = UE_GetPatchInt   ("TakeProfit",           TakeProfit);
   g_P_MaxGridLevels        = UE_GetPatchInt   ("MaxGridLevels",        MathMin(MaxGridLevels, SK_MAX_GRID_LEVELS));
   g_P_MinConfidence        = UE_GetPatchInt   ("MinConfidenceThreshold",MinConfidenceThreshold);
   g_P_BreakevenReversalPct = UE_GetPatchInt   ("BreakevenReversalPct", BreakevenReversalPct);
   g_P_DailyLossLimit       = UE_GetPatchDouble("DailyLossLimit",       DailyLossLimit);
   g_P_MaxSpread            = UE_GetPatchInt   ("MaxSpread",            MaxSpread);
   // SpreadCategory preset override — applies when not SPREAD_CUSTOM
   // Values: MAJOR=5 pips, MINOR=10 pips, EXOTIC=40 pips, CUSTOM=reads MaxSpread directly
   switch(SpreadCategory) {
      case SPREAD_MAJOR:  g_P_MaxSpread = 5;  break;
      case SPREAD_MINOR:  g_P_MaxSpread = 10; break;
      case SPREAD_EXOTIC: g_P_MaxSpread = 40; break;
      case SPREAD_CUSTOM: /* use MaxSpread input as-is */  break;
   }
   g_P_BounceDistance       = UE_GetPatchInt   ("BounceDistance",       BounceDistance);
   g_P_RiskScale                = 1.0;
   g_P_TrendBooster             = EnableTrendBooster ? TrendBoosterMultiplier : 1.0;
   // A3-031 No-Loss effective params
   g_P_NoLossReversalPercent    = UE_GetPatchInt("NoLossReversalPercent",   NoLossReversalPercent);
   g_P_NoLossPartialClosePct    = UE_GetPatchInt("NoLossPartialClosePercent",NoLossPartialClosePercent);
   g_P_NoLossBufferPips         = UE_GetPatchInt("NoLossBufferPips",         NoLossBufferPips);
   // Telegram group filter — stored as int bitmask for bitwise checks in Telegram.mqh
   g_TelegramFilter             = (int)TelegramNotifyFilter;
}

bool Params_ValidateOnInit() {
   bool ok = true;
   if(BounceDistance < 5) {
      Alert("❌ BounceDistance must be ≥ 5 pips. Got: ", BounceDistance);
      ok = false;
   }
   if(MaxGridLevels < 1 || MaxGridLevels > 20) {
      Alert("❌ MaxGridLevels must be 1–20. Got: ", MaxGridLevels);
      ok = false;
   }
   if(TakeProfit < 5) {
      Alert("❌ TakeProfit must be ≥ 5 pips. Got: ", TakeProfit);
      ok = false;
   }
   if(MagicNumber <= 0) {
      Alert("❌ MagicNumber must be > 0.");
      ok = false;
   }
   if(EnableAutoMode && ManualSupport > 0 && ManualResistance > 0) {
      Log_Add(LOG_WARNING, "⚠️ AutoMode ON but Manual S/R set — Manual takes priority");
   }
   if(EnableTelegram && (TelegramBotToken == "" || TelegramChatID == "")) {
      Log_Add(LOG_WARNING, "⚠️ Telegram enabled but token/chatID empty — alerts disabled");
   }
   return ok;
}

//════════════════════════════════════════════════════════════════════
//  🤖 CATEGORY B10 — PURE AI / ML ENGINE  (30 params)
//  Replaces the legacy 0–100 static weight-scoring system entirely.
//  When PureAIConfluenceMode=true the old F1–F6 factor scores are
//  bypassed; final entry decision is driven solely by the SMC feature
//  vector fed through the ML/AI confluence pipeline.
//  AUTH-08: ML/AI is advisory — it adjusts lot size and confidence
//            threshold but never directly places or blocks orders.
//  AUTH-12: External AI failure NEVER halts trading.
//  AUTH-13: ONNX file missing → score=0, trading continues.
//════════════════════════════════════════════════════════════════════
input group "━━━ 🤖 B10 · PURE AI/ML ENGINE ━━━"
input bool     PureAIConfluenceMode       = false;     // TRUE = Pure AI/ML (requires trained ONNX models)
input bool     EnableMLEngine             = true;       // Enable on-device ONNX ML models
input bool     EnableExternalAI           = false;      // Enable cloud AI (Claude/GPT/Gemini)
input double   MLSignalWeight             = 0.40;       // ML contribution to final confidence [0–1.0]
input double   SMCSignalWeight            = 0.35;       // SMC contribution to final confidence [0–1.0]
input double   TrendSignalWeight          = 0.25;       // Trend/EMA contribution [0–1.0]
input double   MLVetoThreshold            = 0.20;       // ML adverse score below which entry is vetoed [0–0.5]
input double   MLConfirmThreshold         = 0.60;       // ML score required for full-size entry [0.5–1.0]
input double   MLReducedSizeThreshold     = 0.45;       // ML score for half-size entry [0.3–0.6]
input int      MLLookbackBars             = 50;         // Feature window bars for ML models [10–200]
input bool     MLAdaptiveThresholds       = true;       // Adjust ML thresholds to current regime
input double   ML01_RSIWeight             = 0.15;       // ML-01 RSI predictor weight
input double   ML02_RegimeWeight          = 0.25;       // ML-02 regime classifier weight
input double   ML03_TimingWeight          = 0.20;       // ML-03 session timing weight
input double   ML04_PatternWeight         = 0.20;       // ML-04 candlestick pattern weight
input double   ML05_MomentumWeight        = 0.20;       // ML-05 GRU momentum weight
input int      ML_FeatureNormWindow       = 100;        // Bars for feature normalisation [20–500]
input bool     EnableMLVetoNotify         = true;       // Notify Telegram when ML veto fires
input string   ExternalAIProvider        = "CLAUDE";   // Provider: CLAUDE | GPT4O | GEMINI | OLLAMA
input string   ExternalAIApiKey          = "";          // API key (never logged or exported)
input string   ExternalAIEndpoint        = "";          // Custom endpoint (OLLAMA local override)
input double   ExternalAIBudgetUSD       = 5.0;        // Max daily API spend USD [0=unlimited]
input int      ExternalAIMaxCallsPerDay  = 50;          // Max API calls per day [1–1000]
input int      ExternalAITimeoutMs       = 8000;        // HTTP timeout ms [1000–30000]
input double   ExternalAIScoreWeight     = 0.20;        // External AI contribution to confidence [0–0.5]
input double   ExternalAIVetoThreshold   = 0.15;        // AI score below which entry is vetoed [0–0.4]
input bool     EnableAIRegimeAdaptation  = true;        // AI adapts grid spacing to detected regime
input bool     EnableAILotOptimisation   = true;        // AI fine-tunes lot via Kelly-fraction estimate
input double   AIKellyFraction           = 0.25;        // Kelly fraction (conservative) [0.1–0.5]
input bool     EnableAIJournaling        = true;        // AI writes rationale to Expert log each trade

//════════════════════════════════════════════════════════════════════
//  🧠 CATEGORY B10-AIE — AI ENGINE (Confluence Executive Layer)
//  Sprint 12 — Strict AI/ML Separation Directive
//  AIEngine is FORMALLY SEPARATE from MLEngine:
//    MLEngine   → Feature Engineering + 7 native models (raw scores)
//    AIEngine   → Confluence Executive (weighted fusion + gates + veto)
//  When EnableAIEngine=true the SignalGenerator routes all PureAI
//  confluence decisions through AIEngine_Evaluate() rather than
//  computing inline. Manual trigger available via Dashboard/Telegram.
//════════════════════════════════════════════════════════════════════
input group "━━━ 🧠 B10-AIE · AI ENGINE (Confluence Executive) ━━━"
input bool     EnableAIEngine             = true;       // Enable AI Confluence Executive Layer (Sprint 12)
input bool     AIEngine_RequireBOS        = false;      // Gate: entry only when BOS/CHoCH confirmed [AUTH-08]
input bool     AIEngine_RequireSweep      = false;      // Gate: entry only after liquidity sweep confirmed
input double   AIEngine_MinMLScore        = 0.30;       // Min raw ML model score floor gate [0.0–0.5]
input bool     AIEngine_JournalDecisions  = true;       // Journal every AI confluence decision to Expert log

//════════════════════════════════════════════════════════════════════
//  📐 CATEGORY B11 — SMC ENGINE (Smart Money Concepts)  (20 params)
//  SMC features are computed by SK_STOP_BOT_SMCEngine.mqh and fed
//  directly into the Pure AI/ML confluence pipeline as primary inputs.
//  Disabling SMC falls back to pure price-action / EMA regime signals.
//════════════════════════════════════════════════════════════════════
input group "━━━ 📐 B11 · SMC ENGINE ━━━"
input bool     EnableSMCEngine            = true;       // Enable Smart Money Concepts engine
input int      SMC_OrderBlockLookback     = 20;         // OB detection lookback bars [5–100]
input double   SMC_OrderBlockMinBodyPct   = 60.0;       // Min body/range % for valid OB [30–90]
input double   SMC_FVGMinPips             = 3.0;        // Min FVG gap size (pips) [1–20]
input int      SMC_FVGLookback            = 15;         // FVG detection lookback bars [3–50]
input bool     EnableBOSDetection         = true;       // Break of Structure detection
input int      SMC_BOSSwingLookback       = 10;         // Swing high/low lookback for BOS [3–30]
input bool     EnableCHoCHDetection       = true;       // Change of Character detection
input double   SMC_CHoCHConfirmPips       = 5.0;        // Minimum pip displacement to confirm CHoCH
input bool     EnableLiquiditySweep       = true;       // Liquidity sweep / stop-hunt detection
input double   SMC_SweepSpikeMaxPips      = 15.0;       // Max spike size to qualify as sweep [3–50]
input int      SMC_SweepConfirmBars       = 2;          // Bars to confirm reversal after sweep [1–5]
input double   SMC_OBConfluenceBonus      = 15.0;       // Confidence bonus when price in OB zone [0–30]
input double   SMC_FVGConfluenceBonus     = 10.0;       // Confidence bonus when FVG fill detected [0–25]
input double   SMC_BOSConfluenceBonus     = 12.0;       // Confidence bonus on confirmed BOS [0–25]
input double   SMC_CHoCHConfluenceBonus   = 18.0;       // Confidence bonus on CHoCH (strong reversal) [0–35]
input double   SMC_SweepConfluenceBonus   = 20.0;       // Confidence bonus on liquidity sweep [0–40]
input bool     SMC_RequireOBForEntry      = false;      // Require Order Block zone for entry
input bool     SMC_RequireFVGFill         = false;      // Require FVG fill for entry
input int      SMC_MultiTFAlignBonus      = 10;         // Extra bonus when SMC aligns M15+H1 [0–20]

//════════════════════════════════════════════════════════════════════
//  🌐 CATEGORY B12 — WEB DASHBOARD (Native WebSocket — Zero Python)
//  EA runs its own WebSocket server directly via ws2_32.dll.
//  No Python, no ZMQ, no external process required.
//  Dashboard HTML connects to: ws://127.0.0.1:{NWS_ServerPort}
//  EA also serves the HTML page via HTTP on the same port.
//  Open dashboard: http://127.0.0.1:{NWS_ServerPort}/
//════════════════════════════════════════════════════════════════════
input group "━━━ 🌐 B12 · WEB DASHBOARD (Native WS) ━━━"
input bool     EnableWebDashboard         = true;       // Enable native WebSocket dashboard server
input int      NWS_ServerPort             = 8765;       // WebSocket/HTTP port [1024–65535]
input int      NWS_PublishIntervalMs      = 250;        // Dashboard update interval ms [100–2000]
input bool     NWS_PublishTicks           = true;       // Stream bid/ask/equity on each tick gate
input bool     NWS_PublishSMC            = true;        // Stream SMC context updates
input bool     NWS_PublishAI             = true;        // Stream AI/ML engine state
input bool     NWS_StreamGrid            = true;        // Stream grid session state
input bool     NWS_StreamLog             = true;        // Mirror EA Expert log to dashboard
input bool     WebDashboardAutoLaunch     = false;      // Auto-open dashboard in browser on attach

//════════════════════════════════════════════════════════════════════
//  EFFECTIVE PARAMETER CACHE — AI/ML + SMC additions
//════════════════════════════════════════════════════════════════════

// Manual Analysis Trigger flag: set true by NWS_DispatchCommand("MANUAL_ANALYSIS")
// Consumed and cleared by AIEngine_Evaluate() on the next call to force a fresh analysis cycle.
bool g_ForceMLAnalysis = false;

// EnableSemiAutoMode — canonical name used by AIEngine.mqh.
// Maps to B7 SemiAutoMode input. Preprocessor alias avoids duplicate input declaration.
// SignalGenerator also references SemiAutoMode directly (legacy path).
#define EnableSemiAutoMode SemiAutoMode

double g_P_MLSignalWeight      = 0.40;
double g_P_SMCSignalWeight     = 0.35;
double g_P_TrendSignalWeight   = 0.25;
double g_P_MLVetoThreshold     = 0.20;
double g_P_MLConfirmThreshold  = 0.60;

// Extend Params_InitEffective to cache new params — called from original function
void Params_InitEffective_AIExt() {
   g_P_MLSignalWeight     = MLSignalWeight;
   g_P_SMCSignalWeight    = SMCSignalWeight;
   g_P_TrendSignalWeight  = TrendSignalWeight;
   // Clamp so weights sum to ≤ 1.0
   double wSum = g_P_MLSignalWeight + g_P_SMCSignalWeight + g_P_TrendSignalWeight;
   if(wSum > 1.0 && wSum > 0) {
      g_P_MLSignalWeight    /= wSum;
      g_P_SMCSignalWeight   /= wSum;
      g_P_TrendSignalWeight /= wSum;
   }
   g_P_MLVetoThreshold    = MLVetoThreshold;
   g_P_MLConfirmThreshold = MLConfirmThreshold;
}

#endif // SK_STOP_BOT_PARAMETERS_MQH
