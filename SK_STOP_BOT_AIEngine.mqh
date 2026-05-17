//+------------------------------------------------------------------+
//|  SK_STOP_BOT_AIEngine.mqh                                        |
//|  🧠 AI Engine — Confluence & Decision Executive Layer            |
//|  Sprint 12 | Build 20260516                                       |
//|                                                                   |
//|  FORMALLY SEPARATE FROM ML ENGINE:                               |
//|    ML Engine (SK_STOP_BOT_MLEngine.mqh):                        |
//|      → Feature Engineering + 7 native models                    |
//|      → Outputs: raw model scores (ML-01 to ML-07)               |
//|      → Domain: statistics, ONNX, pattern recognition            |
//|                                                                   |
//|    AI Engine (this file):                                        |
//|      → Confluence Executive + Decision Gate                      |
//|      → Takes ML scores + SMC context + Trend as inputs          |
//|      → Applies weighted confluence formula                       |
//|      → Final buy/sell confidence + entry/veto decision          |
//|      → Manual Analysis Trigger (on-demand cycle)                |
//|      → Domain: signal fusion, risk-adjusted decision making     |
//|                                                                   |
//|  Formula (Pure AI/ML mode):                                      |
//|    FinalConf = MLScore×MLSignalWeight                           |
//|              + SMCBonus×SMCSignalWeight                          |
//|              + TrendScore×TrendSignalWeight                      |
//|                                                                   |
//|  AUTH-08: AI Engine is advisory — adjusts lot/confidence only.  |
//|  AUTH-12: External AI failure NEVER halts trading.               |
//|  AUTH-10: All price comparisons use g_PipSize (universal asset). |
//|                                                                   |
//|  Independent input parameters: EnableAIEngine, AIEngine_*       |
//|  Independent enable switch: decoupled from EnableMLEngine        |
//|                                                                   |
//|  Dashboard: publishes AI decision state via NWS_PublishEvent     |
//|  Telegram: AI decisions trigger T21/T22 templates when enabled  |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_AIENGINE_MQH
#define SK_STOP_BOT_AIENGINE_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"

//════════════════════════════════════════════════════════════════════
//  SK_AIDecision STRUCT
//  Defined in Core.mqh so all modules can use it before AIEngine.mqh
//  is included. Do NOT redeclare here.
//  (Sprint 12 — include-order dependency resolution)
//════════════════════════════════════════════════════════════════════
// struct SK_AIDecision { ... }  ← defined in SK_STOP_BOT_Core.mqh

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════
SK_AIDecision g_AI_LastDecision;        // Most recent decision (broadcast to dashboard)
datetime      g_AI_LastRunTime    = 0;  // Timestamp of last evaluation
int           g_AI_RunsToday      = 0;  // Decision count today
int           g_AI_SignalsToday   = 0;  // Signals generated today (buy+sell)
bool          g_AI_Ready          = false;

//════════════════════════════════════════════════════════════════════
//  FORWARD DECLARATIONS
//  Public interface (AIEngine_Init/Evaluate/OnManualTrigger/DailyReset)
//  declared in Core.mqh so SignalGenerator can call them before this
//  file is compiled in the include chain.
//  Only internal helpers need forward-declaring here.
//════════════════════════════════════════════════════════════════════
void   AIEngine_PublishState();

// Internal helpers
double AIEngine_GetTrendScore(int direction);
double AIEngine_GetMLScore(int direction);
double AIEngine_GetSMCBonus(const SK_SMC_Context &ctx, int direction);
void   AIEngine_LogDecision(const SK_AIDecision &d, const string context);

//════════════════════════════════════════════════════════════════════
//  PUBLIC — AIEngine_Init
//  Called from OnInit() after MLEngine and SMCEngine are initialised.
//════════════════════════════════════════════════════════════════════
void AIEngine_Init() {
   if(!EnableAIEngine) {
      Log_Add(LOG_INFO, "🧠 [AIE] AI Engine disabled (EnableAIEngine=false)");
      return;
   }

   ZeroMemory(g_AI_LastDecision);
   g_AI_LastRunTime  = 0;
   g_AI_RunsToday    = 0;
   g_AI_SignalsToday = 0;
   g_AI_Ready        = true;

   // Validate weight sum (warn but don't block — Params_InitEffective_AIExt clamps)
   double wSum = MLSignalWeight + SMCSignalWeight + TrendSignalWeight;
   if(MathAbs(wSum - 1.0) > 0.05)
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [AIE] Signal weights sum = %.3f (not 1.0). Will be normalised.", wSum));

   Log_Add(LOG_INFO, StringFormat(
      "🧠 [AIE] AI Engine ready | ML:%.0f%% SMC:%.0f%% Trend:%.0f%% | "
      "Confirm:≥%.0f | Veto:<%.0f | ExtAI:%s | SemiAuto:%s",
      MLSignalWeight*100, SMCSignalWeight*100, TrendSignalWeight*100,
      g_P_MLConfirmThreshold*100, g_P_MLVetoThreshold*100,
      (EnableExternalAI && !g_IsTester) ? "ON" : "OFF",
      EnableSemiAutoMode ? "ON" : "OFF"));
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — AIEngine_Evaluate
//  Full confluence evaluation. Returns true if any signal fires.
//  Called by SignalGenerator_Evaluate() for both BUY and SELL legs.
//  Does NOT check position count or FSM state — caller decides.
//════════════════════════════════════════════════════════════════════
bool AIEngine_Evaluate(SK_AIDecision &out) {
   ZeroMemory(out);
   if(!EnableAIEngine || !g_AI_Ready) return false;

   // Consume Manual Analysis Trigger flag
   bool isManual = g_ForceMLAnalysis;
   if(isManual) {
      g_ForceMLAnalysis = false;
      Log_Add(LOG_INFO, "🧠 [AIE] Manual Analysis Trigger consumed — running forced cycle");
   }

   out.decisionTime = TimeCurrent();
   g_AI_RunsToday++;

   // ── Step 1: Get SMC context ──────────────────────────────────────
   SK_SMC_Context smcCtx;
   ZeroMemory(smcCtx);
   if(EnableSMCEngine) smcCtx = SMCEngine_GetContext();

   // ── Step 2: ML Engine scores ─────────────────────────────────────
   out.mlBuyScore  = AIEngine_GetMLScore(DIR_BUY);
   out.mlSellScore = AIEngine_GetMLScore(DIR_SELL);

   // ── Step 3: ML Engine veto check (overrides ALL signals) ────────
   bool mlVeto = EnableMLEngine && ML_IsVetoActive();
   if(mlVeto) {
      out.vetoActive   = true;
      out.buySignal    = false;
      out.sellSignal   = false;
      out.reason       = StringFormat("ML VETO | BuyScore:%.3f < VetoThreshold:%.3f",
                                       out.mlBuyScore, g_P_MLVetoThreshold);
      g_AI_LastDecision = out;
      if(AIEngine_JournalDecisions)
         AIEngine_LogDecision(out, isManual ? "MANUAL" : "AUTO");
      return false;
   }

   // ── Step 4: SMC confluence bonuses ───────────────────────────────
   out.smcBuyBonus  = AIEngine_GetSMCBonus(smcCtx, DIR_BUY);
   out.smcSellBonus = AIEngine_GetSMCBonus(smcCtx, DIR_SELL);

   // ── Step 5: Trend scores (EMA alignment + regime) ────────────────
   out.trendBuyScore  = AIEngine_GetTrendScore(DIR_BUY);
   out.trendSellScore = AIEngine_GetTrendScore(DIR_SELL);

   // ── Step 6: External AI modifier ─────────────────────────────────
   out.extAIBuyMod  = 0;
   out.extAISellMod = 0;
   if(EnableExternalAI && !g_IsTester) {
      out.extAIBuyMod  = ExternalAI_GetBuyModifier();
      out.extAISellMod = ExternalAI_GetSellModifier();
   }

   // ── Step 7: Weighted confluence formula ───────────────────────────
   // Pure AI/ML mode (PureAIConfluenceMode=true):
   //   FinalConf = ML×MLWeight + SMC×SMCWeight + Trend×TrendWeight [+ ExtAI modifier]
   // Legacy mode: only ML score is used directly
   double buyConf  = 0;
   double sellConf = 0;

   if(PureAIConfluenceMode) {
      // Normalise weights so they always sum to 1.0 (clamped by Params)
      double wML    = g_P_MLSignalWeight;
      double wSMC   = g_P_SMCSignalWeight;
      double wTrend = g_P_TrendSignalWeight;

      // ML scores are 0–1 from ML Engine; scale to 0–100 for confluence
      buyConf  = (out.mlBuyScore  * 100.0 * wML)
               + (out.smcBuyBonus         * wSMC)
               + (out.trendBuyScore        * wTrend)
               + out.extAIBuyMod;

      sellConf = (out.mlSellScore * 100.0 * wML)
               + (out.smcSellBonus        * wSMC)
               + (out.trendSellScore       * wTrend)
               + out.extAISellMod;
   } else {
      // Legacy mode: ML score directly as confidence (0–100)
      buyConf  = out.mlBuyScore  * 100.0 + out.extAIBuyMod;
      sellConf = out.mlSellScore * 100.0 + out.extAISellMod;
   }

   // Clamp to 0–100
   out.buyConfidence  = MathMax(0.0, MathMin(100.0, buyConf));
   out.sellConfidence = MathMax(0.0, MathMin(100.0, sellConf));

   // ── Step 8: Additional AI Engine gates ───────────────────────────

   // Gate A: RequireBOS — BOS/CHoCH must have fired recently
   if(AIEngine_RequireBOS && EnableSMCEngine) {
      bool bosOkBuy  = (smcCtx.recentBullBOS || smcCtx.recentBullCHoCH);
      bool bosOkSell = (smcCtx.recentBearBOS || smcCtx.recentBearCHoCH);
      if(!bosOkBuy)  out.buyConfidence  = MathMin(out.buyConfidence,  30.0);
      if(!bosOkSell) out.sellConfidence = MathMin(out.sellConfidence, 30.0);
   }

   // Gate B: RequireSweep — liquidity sweep must be confirmed
   if(AIEngine_RequireSweep && EnableSMCEngine) {
      if(!smcCtx.sweepDetected) {
         out.buyConfidence  = MathMin(out.buyConfidence,  25.0);
         out.sellConfidence = MathMin(out.sellConfidence, 25.0);
      }
   }

   // Gate C: MinMLScore — raw ML score floor (model quality gate)
   if(EnableMLEngine) {
      if(out.mlBuyScore  < AIEngine_MinMLScore) out.buyConfidence  *= 0.5;
      if(out.mlSellScore < AIEngine_MinMLScore) out.sellConfidence *= 0.5;
   }

   // ── Step 9: Signal decision ───────────────────────────────────────
   double confirmThresh = g_P_MLConfirmThreshold * 100.0;  // Convert 0–1 → 0–100
   out.buySignal  = (out.buyConfidence  >= confirmThresh) && !mlVeto;
   out.sellSignal = (out.sellConfidence >= confirmThresh) && !mlVeto;

   // ── Step 10: Semi-Auto gate ───────────────────────────────────────
   if(EnableSemiAutoMode && (out.buySignal || out.sellSignal)) {
      if(!SafetySystems_IsSemiAutoPending()) {
         out.semiAutoRequired = true;
         out.buySignal  = false;
         out.sellSignal = false;
         Log_Add(LOG_INFO, StringFormat(
            "🧠 [AIE] Semi-Auto gate: BUY:%.1f%% SELL:%.1f%% pending approval",
            out.buyConfidence, out.sellConfidence));
      }
   }

   // ── Step 11: Build reason string ─────────────────────────────────
   out.reason = StringFormat(
      "BUY:%.1f%%(%s) SELL:%.1f%%(%s) | ML:%.3f/%.3f | SMC:+%.1f/+%.1f"
      " | Trend:%.1f/%.1f | ExtAI:%+.2f/%+.2f | Thresh:%.0f%%",
      out.buyConfidence,  out.buySignal  ? "✅" : "—",
      out.sellConfidence, out.sellSignal ? "✅" : "—",
      out.mlBuyScore, out.mlSellScore,
      out.smcBuyBonus,  out.smcSellBonus,
      out.trendBuyScore, out.trendSellScore,
      out.extAIBuyMod, out.extAISellMod,
      confirmThresh);

   // ── Step 12: Store + log + publish ───────────────────────────────
   g_AI_LastDecision = out;
   g_AI_LastRunTime  = TimeCurrent();

   // ── Publish to Core snapshot for Dashboard (no circular include) ─
   // Dashboard.mqh is included before AIEngine.mqh so it cannot access
   // g_AI_LastDecision directly.  These Core-level globals are the bridge.
   g_AI_Snap_BuyConf    = out.buyConfidence;
   g_AI_Snap_SellConf   = out.sellConfidence;
   g_AI_Snap_VetoActive = out.vetoActive;
   g_AI_Snap_SemiAuto   = out.semiAutoRequired;
   g_AI_Snap_MLBuy      = out.mlBuyScore;
   g_AI_Snap_MLSell     = out.mlSellScore;
   g_AI_Snap_SMCBuy     = out.smcBuyBonus;
   g_AI_Snap_SMCSell    = out.smcSellBonus;
   g_AI_Snap_TrendBuy   = out.trendBuyScore;
   g_AI_Snap_TrendSell  = out.trendSellScore;
   g_AI_Snap_RunsToday  = g_AI_RunsToday;
   g_AI_Snap_SigsToday  = g_AI_SignalsToday;
   g_AI_Snap_LastRun    = out.decisionTime;
   g_AI_Snap_Reason     = out.reason;

   if(out.buySignal || out.sellSignal) {
      g_AI_SignalsToday++;
      if(AIEngine_JournalDecisions || isManual)
         AIEngine_LogDecision(out, isManual ? "MANUAL" : "AUTO");
      AIEngine_PublishState();
   }
   else if(isManual) {
      // Always log and publish on manual trigger even if no signal
      AIEngine_LogDecision(out, "MANUAL_NO_SIGNAL");
      AIEngine_PublishState();
   }

   return (out.buySignal || out.sellSignal);
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — AIEngine_OnManualTrigger
//  Called when NWS receives action="MANUAL_ANALYSIS".
//  Sets g_ForceMLAnalysis flag and immediately runs a fresh evaluation.
//  The result is published to the dashboard regardless of signal outcome.
//════════════════════════════════════════════════════════════════════
void AIEngine_OnManualTrigger() {
   if(!EnableAIEngine) return;
   Log_Add(LOG_INFO, "🧠 [AIE] Manual Analysis Trigger received — running on-demand cycle");
   g_ForceMLAnalysis = true;
   SK_AIDecision d;
   AIEngine_Evaluate(d);
   // d result already stored in g_AI_LastDecision and published via AIEngine_PublishState()
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — AIEngine_DailyReset
//  Called by daily reset sequence. Resets daily counters.
//════════════════════════════════════════════════════════════════════
void AIEngine_DailyReset() {
   g_AI_RunsToday    = 0;
   g_AI_SignalsToday = 0;
   Log_Add(LOG_INFO, "🧠 [AIE] Daily reset complete");
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — AIEngine_PublishState
//  Broadcasts the current AI decision state to the dashboard via NativeWS.
//  Called after each evaluation and after manual triggers.
//════════════════════════════════════════════════════════════════════
void AIEngine_PublishState() {
   if(!g_NWS_Ready) return;
   // MQL5: local reference variables are not supported — use a value copy.
   // g_AI_LastDecision is read-only here; a copy is correct and zero-overhead for a small struct.
   SK_AIDecision d = g_AI_LastDecision;
   string json = StringFormat(
      "{"
        "\"buyConf\":%.2f,\"sellConf\":%.2f,"
        "\"buySignal\":%s,\"sellSignal\":%s,"
        "\"vetoActive\":%s,\"semiAutoReqd\":%s,"
        "\"mlBuy\":%.4f,\"mlSell\":%.4f,"
        "\"smcBuyBonus\":%.2f,\"smcSellBonus\":%.2f,"
        "\"trendBuy\":%.2f,\"trendSell\":%.2f,"
        "\"extBuy\":%.3f,\"extSell\":%.3f,"
        "\"runsToday\":%d,\"signalsToday\":%d,"
        "\"pureAIMode\":%s,\"confirmThresh\":%.1f,"
        "\"lastRun\":\"%s\",\"reason\":\"%s\""
      "}",
      d.buyConfidence, d.sellConfidence,
      d.buySignal  ? "true":"false",
      d.sellSignal ? "true":"false",
      d.vetoActive      ? "true":"false",
      d.semiAutoRequired? "true":"false",
      d.mlBuyScore,  d.mlSellScore,
      d.smcBuyBonus, d.smcSellBonus,
      d.trendBuyScore, d.trendSellScore,
      d.extAIBuyMod, d.extAISellMod,
      g_AI_RunsToday, g_AI_SignalsToday,
      PureAIConfluenceMode ? "true":"false",
      g_P_MLConfirmThreshold * 100.0,
      TimeToString(g_AI_LastRunTime, TIME_DATE|TIME_SECONDS),
      NWS_EscJson(d.reason));

   NWS_PublishEvent("AI_DECISION", json);
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC GETTERS — for use by SignalGenerator and other modules
//════════════════════════════════════════════════════════════════════
SK_AIDecision AIEngine_GetLastDecision() { return g_AI_LastDecision; }
double        AIEngine_GetBuyConf()      { return g_AI_LastDecision.buyConfidence; }
double        AIEngine_GetSellConf()     { return g_AI_LastDecision.sellConfidence; }
bool          AIEngine_IsVetoActive()    { return g_AI_LastDecision.vetoActive; }
int           AIEngine_GetRunsToday()   { return g_AI_RunsToday; }

//════════════════════════════════════════════════════════════════════
//  INTERNAL — AIEngine_GetMLScore
//  Retrieves the ML Engine's raw probability score for a direction.
//  Returns 0.0 if ML Engine is disabled or score is unavailable.
//════════════════════════════════════════════════════════════════════
double AIEngine_GetMLScore(int direction) {
   if(!EnableMLEngine) return 0.5;   // Neutral when disabled

   // ML Engine exposes scores via ML_GetBuyScore() / ML_GetSellScore()
   // These aggregate the weighted average of ML-01 through ML-07 outputs.
   if(direction == DIR_BUY)  return MathMax(0.0, MathMin(1.0, ML_GetBuyScore()));
   if(direction == DIR_SELL) return MathMax(0.0, MathMin(1.0, ML_GetSellScore()));
   return 0.0;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — AIEngine_GetSMCBonus
//  Computes the SMC Engine confluence bonus for a given direction.
//  This is the total of all applicable SMC bonuses from the context.
//  Returns 0.0 if SMC Engine is disabled.
//  Values are 0–100 (bonus points to add to confluence score).
//════════════════════════════════════════════════════════════════════
double AIEngine_GetSMCBonus(const SK_SMC_Context &ctx, int direction) {
   if(!EnableSMCEngine) return 0.0;

   double bonus = 0.0;

   if(direction == DIR_BUY) {
      if(ctx.inBullOBZone)       bonus += SMC_OBConfluenceBonus;     // In bullish OB zone
      if(ctx.inBullFVG)          bonus += SMC_FVGConfluenceBonus;    // FVG fill at support
      if(ctx.recentBullBOS)      bonus += SMC_BOSConfluenceBonus;    // Bullish BOS confirmed
      if(ctx.recentBullCHoCH)    bonus += SMC_CHoCHConfluenceBonus;  // CHoCH → bullish reversal
      if(ctx.bullSweep)          bonus += SMC_SweepConfluenceBonus;  // Liquidity sweep below (bullish)
      if(ctx.multiTFAligned)     bonus += (double)SMC_MultiTFAlignBonus;
      bonus += ctx.bullConfluenceBonus; // Pre-computed in SMCEngine
   }
   else if(direction == DIR_SELL) {
      if(ctx.inBearOBZone)       bonus += SMC_OBConfluenceBonus;
      if(ctx.inBearFVG)          bonus += SMC_FVGConfluenceBonus;
      if(ctx.recentBearBOS)      bonus += SMC_BOSConfluenceBonus;
      if(ctx.recentBearCHoCH)    bonus += SMC_CHoCHConfluenceBonus;
      if(ctx.bearSweep)          bonus += SMC_SweepConfluenceBonus;
      if(ctx.multiTFAligned)     bonus += (double)SMC_MultiTFAlignBonus;
      bonus += ctx.bearConfluenceBonus;
   }

   // Cap SMC bonus at 100 to prevent single factor domination
   return MathMin(100.0, bonus);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — AIEngine_GetTrendScore
//  Computes trend/regime alignment score (0–100) for a direction.
//  Uses EMA stack, regime classifier, and market session context.
//  AUTH-10: all pip distances use g_PipSize (universal asset support).
//════════════════════════════════════════════════════════════════════
double AIEngine_GetTrendScore(int direction) {
   double score  = 0.0;
   double bid    = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   // EMA alignment check. GridEngine_UpdateEMAs() populates g_EMA20 (fast)
   // and g_EMA50 (slow) on each new bar. Both declared in Core.mqh.
   // Guard: may be zero on the very first tick before UpdateEMAs fires.
   if(g_EMA20 > 0 && g_EMA50 > 0) {
      bool bullStack = (bid > g_EMA20) && (g_EMA20 > g_EMA50);
      bool bearStack = (bid < g_EMA20) && (g_EMA20 < g_EMA50);

      if(direction == DIR_BUY) {
         if(bullStack)           score += 40.0;  // Price > EMA20 > EMA50 — bullish
         else if(bid > g_EMA50) score += 15.0;  // Partial: above slow EMA only
      }
      else if(direction == DIR_SELL) {
         if(bearStack)           score += 40.0;  // Price < EMA20 < EMA50 — bearish
         else if(bid < g_EMA50) score += 15.0;
      }
   } else {
      score += 25.0;  // Neutral contribution when EMAs not yet computed
   }

   // Regime contribution (g_Regime from GridEngine/Core)
   if(direction == DIR_BUY) {
      if(g_Regime == REGIME_BULL_TREND)   score += 35.0;
      else if(g_Regime == REGIME_RANGING) score += 15.0;
      else if(g_Regime == REGIME_BEAR_TREND) score += 0.0;
      else score += 20.0;  // VOLATILE or UNKNOWN — partial
   }
   else if(direction == DIR_SELL) {
      if(g_Regime == REGIME_BEAR_TREND)   score += 35.0;
      else if(g_Regime == REGIME_RANGING) score += 15.0;
      else if(g_Regime == REGIME_BULL_TREND) score += 0.0;
      else score += 20.0;
   }

   // ATR momentum: if ATR is expanding (price moving), trend is stronger
   if(g_CurrentATR > 0 && g_PipSize > 0) {
      double atrPips = g_CurrentATR / g_PipSize;
      if(atrPips > 15.0) score += 15.0;  // Trending market
      else if(atrPips > 8.0) score += 7.0;
      // Low ATR → no bonus (ranging or dead market)
   }

   // ML-02 regime confirmation (if ML Engine has classified regime)
   if(EnableMLEngine) {
      double mlRegimeScore = ML_GetRegimeScore(direction);
      score += mlRegimeScore * 10.0;  // ML regime = up to 10 bonus points
   }

   return MathMax(0.0, MathMin(100.0, score));
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — AIEngine_LogDecision
//  Writes a detailed decision entry to the EA Expert log.
//  Only fires when AIEngine_JournalDecisions=true or isManual.
//════════════════════════════════════════════════════════════════════
void AIEngine_LogDecision(const SK_AIDecision &d, const string context) {
   Log_Add(LOG_INFO, StringFormat(
      "🧠 [AIE] %s | %s", context, d.reason));

   if(d.buySignal || d.sellSignal) {
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [AIE] ✅ SIGNAL %s | BUY:%.1f%% SELL:%.1f%% | "
         "ML:%.3f/%.3f | SMC:+%.1f/+%.1f | Trend:%.1f/%.1f",
         d.buySignal ? "BUY" : "SELL",
         d.buyConfidence, d.sellConfidence,
         d.mlBuyScore, d.mlSellScore,
         d.smcBuyBonus, d.smcSellBonus,
         d.trendBuyScore, d.trendSellScore));
   }

   if(d.vetoActive) {
      Log_Add(LOG_WARNING, StringFormat(
         "🚫 [AIE] ML VETO active | ML score below threshold %.3f",
         g_P_MLVetoThreshold));
   }
}

#endif // SK_STOP_BOT_AIENGINE_MQH
