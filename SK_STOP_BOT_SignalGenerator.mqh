//+------------------------------------------------------------------+
//|  SK_STOP_BOT_SignalGenerator.mqh                                 |
//|  🎯 Layer 3 — Signal Detection: Bounce/Rejection + Confluence    |
//|  Sprint 2 | Sprint 10 (ML wiring) | Sprint 11 (Pure AI/ML + SMC)|
//|  Build 20260517                                                  |
//|                                                                  |
//|  EVENT-001: Support Touch BUY                                    |
//|  EVENT-003: Resistance Touch SELL                                |
//|                                                                  |
//|  ── CONFIDENCE ENGINE ─────────────────────────────────────────  |
//|  PureAIConfluenceMode = false (legacy Sprint 10):                |
//|    FinalConf = BaseConf + MLScore(-30..+30) + APIScore(-20..+20) |
//|    Clamped 0–100.                                                |
//|                                                                  |
//|  PureAIConfluenceMode = true (Sprint 11 — default):             |
//|    MLScore_0_100   = blend(ML_prob, ExtAI_prob) × 100           |
//|    SMCScore_0_100  = NormSMCBonus(SMCEngine_GetConfluenceBonus)  |
//|    TrendScore_0_100 = EMA9×EMA34×EMA200 + SMC trend (0/20/40/   |
//|                        60/80/100)                                |
//|    FinalConf = ML×g_P_MLSignalWeight + SMC×g_P_SMCSignalWeight  |
//|                + Trend×g_P_TrendSignalWeight   [clamped 0–100]  |
//|    ML Veto  gate: mlProb < g_P_MLVetoThreshold  → block         |
//|    ML Reduce gate: mlProb < g_P_MLConfirmThreshold → lots ×0.5  |
//|    SMC mandatory gates: RequireOBForEntry / RequireFVGFill       |
//|                                                                  |
//|  AUTH-08: ML/AI advisory only — never executes trades            |
//|  AUTH-10: pipSize = g_PipSize (normalised per symbol)            |
//|  AUTH-12: External AI failure → score=0, trading continues       |
//|  AUTH-13: ONNX missing → score=0, trading continues              |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_SIGNALGENERATOR_MQH
#define SK_STOP_BOT_SIGNALGENERATOR_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_LevelDetector.mqh"

//════════════════════════════════════════════════════════════════════
//  SIGNAL RESULT STRUCT
//  Sprint 11: added smcContext, mlRawScore, smcBonus, trendScore
//════════════════════════════════════════════════════════════════════
struct SK_Signal {
   bool              valid;
   ENUM_SK_TRADE_DIR direction;
   SK_SRLevel        level;             // S/R level that triggered
   SK_ConfidenceResult confidence;      // 6-factor breakdown
   double            proposedEntry;     // Ask (BUY) or Bid (SELL)
   double            proposedTP;        // Entry ± TakeProfit * pipSize
   double            proposedLots;      // Calculated lot size
   datetime          signalTime;
   string            triggerReason;     // Human-readable log line
   double            rejectionPips;     // Measured rejection from level
   bool              volumeConfirmed;
   bool              patternConfirmed;
   bool              trendAligned;
   // ── Sprint 11 additions ─────────────────────────────────────────
   SK_SMC_Context    smcContext;         // SMC snapshot at signal time
   double            mlRawScore;         // Raw ML probability 0.0–1.0 (post-ExtAI blend)
   double            smcBonus;           // Raw SMC confluence bonus (pre-normalisation)
   double            trendScore;         // Trend alignment score 0.0–100.0
};

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════
SK_Signal  g_SG_LastSignal;
datetime   g_SG_LastSignalTime  = 0;
int        g_SG_CooldownSeconds = 60; // Min seconds between same-direction signals

//════════════════════════════════════════════════════════════════════
//  EMA CALCULATION HELPER
//  Creates a one-shot iMA handle, copies 1 value, releases handle.
//  AUTH-10: g_PipSize used in all distance calculations — not _Point.
//════════════════════════════════════════════════════════════════════
double SG_CalcEMA(int period, int shift = 0) {
   int handle = iMA(_Symbol, PERIOD_H1, period, 0, MODE_EMA, PRICE_CLOSE);
   if(handle == INVALID_HANDLE) return 0;
   double buf[];
   ArraySetAsSeries(buf, true);
   if(CopyBuffer(handle, 0, shift, 1, buf) <= 0) { IndicatorRelease(handle); return 0; }
   IndicatorRelease(handle);
   return buf[0];
}

//════════════════════════════════════════════════════════════════════
//  TREND ALIGNMENT — boolean
//  Returns true when trade direction matches EMA9×EMA34 + EMA200 side.
//  Used in lot-sizing (counter-trend reduction) and signal flagging.
//════════════════════════════════════════════════════════════════════
bool SG_IsTrendAligned(ENUM_SK_TRADE_DIR dir) {
   double ema9   = SG_CalcEMA(9);
   double ema34  = SG_CalcEMA(34);
   double ema200 = SG_CalcEMA(200);
   if(ema9 <= 0 || ema34 <= 0 || ema200 <= 0) return true; // neutral if calc fails
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(dir == DIR_BUY)  return (ema9 > ema34) && (bid > ema200);
   if(dir == DIR_SELL) return (ema9 < ema34) && (bid < ema200);
   return false;
}

//════════════════════════════════════════════════════════════════════
//  SG_ComputeTrendScore — Sprint 11
//  Returns directional trend quality as 0–100 for Pure AI/ML engine.
//
//  Scoring:
//    EMA9 vs EMA34 momentum aligned  → +40
//    Price side of EMA200            → +40
//    SMC swing structure aligned     → +20
//    Total: 0 / 20 / 40 / 60 / 80 / 100
//
//  Returns 50.0 when EMA data is unavailable (neutral, not a block).
//════════════════════════════════════════════════════════════════════
double SG_ComputeTrendScore(ENUM_SK_TRADE_DIR dir) {
   double ema9   = SG_CalcEMA(9);
   double ema34  = SG_CalcEMA(34);
   double ema200 = SG_CalcEMA(200);
   if(ema9 <= 0 || ema34 <= 0 || ema200 <= 0) return 50.0;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   bool momentumAligned, priceAligned, smcAligned;

   if(dir == DIR_BUY) {
      momentumAligned = (ema9 > ema34);
      priceAligned    = (bid  > ema200);
      smcAligned      = EnableSMCEngine ? g_SMC_TrendBullish : (bid > ema200);
   } else {
      momentumAligned = (ema9 < ema34);
      priceAligned    = (bid  < ema200);
      smcAligned      = EnableSMCEngine ? (!g_SMC_TrendBullish) : (bid < ema200);
   }

   double score = 0.0;
   if(momentumAligned) score += 40.0;
   if(priceAligned)    score += 40.0;
   if(smcAligned)      score += 20.0;
   return score;
}

//════════════════════════════════════════════════════════════════════
//  SG_NormSMCBonus — Sprint 11
//  Normalises a raw SMC confluence bonus value (additive stack of
//  configured per-type bonuses) to the 0–100 scale needed by the
//  weighted Pure AI/ML formula.
//
//  Maximum practical bonus per evaluation:
//    OBConfluenceBonus(15) + FVGConfluenceBonus(10) +
//    BOSConfluenceBonus(12) + CHoCHConfluenceBonus(18) +
//    SweepConfluenceBonus(20) + MultiTFAlignBonus(10) = 85
//  We normalise against 85. Any surplus is clamped at 100.
//════════════════════════════════════════════════════════════════════
double SG_NormSMCBonus(double rawBonus) {
   if(rawBonus <= 0.0) return 0.0;
   return MathMin(100.0, rawBonus / 85.0 * 100.0);
}

//════════════════════════════════════════════════════════════════════
//  BOUNCE / REJECTION MEASUREMENT
//  BUY:  Rejection = level.price - lowest_low in last N M15 bars
//  SELL: Rejection = highest_high in last N M15 bars - level.price
//  AUTH-10: g_PipSize in all distance calculations
//════════════════════════════════════════════════════════════════════
double SG_MeasureRejection(double levelPrice, ENUM_SK_TRADE_DIR dir, int lookbackBars = 5) {
   double pip = g_PipSize;
   if(pip <= 0) return 0;
   double extremum = (dir == DIR_BUY)
      ? iLow(_Symbol,  PERIOD_M15, iLowest (_Symbol, PERIOD_M15, MODE_LOW,  lookbackBars, 1))
      : iHigh(_Symbol, PERIOD_M15, iHighest(_Symbol, PERIOD_M15, MODE_HIGH, lookbackBars, 1));
   double rej = (dir == DIR_BUY)
      ? (levelPrice - extremum) / pip
      : (extremum - levelPrice) / pip;
   return MathMax(rej, 0.0);
}

//════════════════════════════════════════════════════════════════════
//  VOLUME CONFIRMATION CHECK
//  Condition: current M15 tick volume > VolumeThresholdPercent% of 50-bar avg
//════════════════════════════════════════════════════════════════════
bool SG_IsVolumeConfirmed() {
   if(!g_Toggle_VolumeFilter) return true;  // g_Toggle_VolumeFilter = runtime ON/OFF
   double avgVol = 0;
   for(int i = 1; i <= 50; i++) avgVol += (double)iVolume(_Symbol, PERIOD_M15, i);
   avgVol /= 50.0;
   if(avgVol <= 0) return false;
   double curVol = (double)iVolume(_Symbol, PERIOD_M15, 0);
   return (curVol / avgVol * 100.0) >= (double)VolumeThresholdPercent;
}

//════════════════════════════════════════════════════════════════════
//  SPREAD GATE — block signal if spread too wide
//════════════════════════════════════════════════════════════════════
bool SG_IsSpreadAcceptable() {
   if(g_P_MaxSpread == 0) return true;
   int    spreadPoints = (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   double spreadPips   = (spreadPoints * _Point) / g_PipSize;
   return (spreadPips <= (double)g_P_MaxSpread);
}

//════════════════════════════════════════════════════════════════════
//  LOT SIZE CALCULATION
//  Supports: LOT_FIXED | LOT_RISK_BASED | LOT_BALANCE |
//            LOT_ATR_DYNAMIC | LOT_AI_BASED
//  AUTH: TrendBoosterMultiplier applies to lot size ONLY — never TP/grid
//════════════════════════════════════════════════════════════════════
double SG_CalcLotSize(double confidenceScore, ENUM_SK_TRADE_DIR dir) {
   double lotSize  = g_P_LotSize;
   double pip      = g_PipSize;
   double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double stepLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   switch(LotSizingMethod) {
      case LOT_FIXED:
         lotSize = g_P_LotSize;
         break;

      case LOT_RISK_BASED: {
         double balance = AccountInfoDouble(ACCOUNT_BALANCE);
         double riskAmt = balance * (RiskPercentage / 100.0);
         double tpPrice = (double)g_P_TakeProfit * pip;
         double tickVal = g_TickValue;
         if(tpPrice > 0 && tickVal > 0)
            lotSize = riskAmt / (tpPrice / pip * tickVal);
         break;
      }

      case LOT_BALANCE:
         lotSize = AccountInfoDouble(ACCOUNT_BALANCE) * BalanceMultiplier;
         break;

      case LOT_ATR_DYNAMIC: {
         // EXEC-14: atrRatio = currentATR / normalATR → higher vol = smaller lots
         double normalATR = 0.0;
         {
            int _atrH = iATR(_Symbol, PERIOD_CURRENT, ATRPeriod);
            if(_atrH != INVALID_HANDLE) {
               double _buf[1];
               if(CopyBuffer(_atrH, 0, 1, 1, _buf) > 0) normalATR = _buf[0];
               IndicatorRelease(_atrH);
            }
         }
         double currentATR = g_CurrentATR;
         if(normalATR > 0 && currentATR > 0) {
            double atrRatio = currentATR / normalATR;
            if(atrRatio > 0)
               lotSize = g_P_LotSize * ATRLotMultiplier / atrRatio;
         }
         break;
      }

      case LOT_AI_BASED: {
         // Merged-04 H.30: baseLots = BaseLotSizeAI × (Balance/10000) × (conf/100 + 0.30)
         double balance       = AccountInfoDouble(ACCOUNT_BALANCE);
         double balanceFactor = (balance > 0) ? balance / 10000.0 : 1.0;
         double confRatio     = (confidenceScore / 100.0) + 0.30;
         lotSize = BaseLotSizeAI * balanceFactor * confRatio;
         break;
      }
   }

   // AI confidence ±30% scaling (applies to all sizing methods)
   if(EnableAILotSizing && confidenceScore >= 50) {
      double confFactor = 1.0 + ((confidenceScore - 70.0) / 100.0) * 0.3;
      confFactor = MathMax(0.7, MathMin(confFactor, 1.3));
      lotSize *= confFactor;
   }

   // Trend booster (lot size only — AUTH rule)
   if(g_Toggle_TrendFilter && SG_IsTrendAligned(dir))  // g_Toggle_TrendFilter = runtime ON/OFF
      lotSize = MathMin(lotSize * g_P_TrendBooster, MaxLotSize);

   // Counter-trend 20% reduction (always active — spec risk rule)
   if(!SG_IsTrendAligned(dir)) {
      lotSize *= 0.80;
      Log_Add(LOG_INFO, StringFormat(
         "⚠️ [SG] Counter-trend entry — lot size reduced 20%% → %.2f", lotSize));
   }

   // Adaptive risk scale from AdaptiveLearning module
   lotSize *= g_RiskScale;

   // Win-streak booster
   if(g_ConsecWins >= 3 && EnableStreakBooster)
      lotSize *= MathMin(1.0 + (double)(g_ConsecWins - 2) * 0.05, 1.25);

   // Hard constraints + step rounding
   lotSize = MathMax(minLot, MathMin(lotSize, MathMin(MaxLotSize, maxLot)));
   if(stepLot > 0) lotSize = MathFloor(lotSize / stepLot) * stepLot;
   lotSize = NormalizeDouble(lotSize, 2);
   return MathMax(lotSize, minLot);
}

//════════════════════════════════════════════════════════════════════
//  TOUCH ZONE CHECK
//  BUY:  bid is within BounceDistance pips ABOVE level (support zone)
//  SELL: bid is within BounceDistance pips BELOW level (resistance zone)
//  AUTH-10: all distances via g_PipSize
//════════════════════════════════════════════════════════════════════
bool SG_IsInTouchZone(double levelPrice, ENUM_SK_TRADE_DIR dir) {
   double bid        = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double pip        = g_PipSize;
   double bounceZone = (double)g_P_BounceDistance * pip;
   if(dir == DIR_BUY)  return (bid <= levelPrice + bounceZone) && (bid >= levelPrice);
   if(dir == DIR_SELL) return (bid >= levelPrice - bounceZone) && (bid <= levelPrice);
   return false;
}

//════════════════════════════════════════════════════════════════════
//  COOLDOWN CHECK — prevent duplicate same-direction signals
//════════════════════════════════════════════════════════════════════
bool SG_IsCooldownExpired(ENUM_SK_TRADE_DIR dir) {
   if(g_SG_LastSignalTime == 0) return true;
   if(g_SG_LastSignal.direction != dir) return true;
   return (TimeCurrent() - g_SG_LastSignalTime) >= g_SG_CooldownSeconds;
}

//════════════════════════════════════════════════════════════════════
//  NEWS BLOCK CHECK
//════════════════════════════════════════════════════════════════════
bool SG_IsNewsBlocked() {
   return (UseNewsFilter && g_NewsBlockActive);
}

//════════════════════════════════════════════════════════════════════
//  MANUAL LEVEL HYDRATION
//  Populates SK_SRLevel structs from ManualSupport / ManualResistance.
//  Manual levels are treated as confidence=80 (user-authorised).
//════════════════════════════════════════════════════════════════════
bool SG_GetManualLevels(SK_SRLevel &outSupport, SK_SRLevel &outResistance) {
   bool hasManual = false;
   if(ManualSupport > 0) {
      outSupport.price           = ManualSupport;
      outSupport.direction       = DIR_BUY;
      outSupport.status          = LEVEL_ARMED;
      outSupport.confidenceScore = 80;
      outSupport.touchCount      = 3;
      outSupport.mtfAlignment    = 1;
      outSupport.detectedTime    = TimeCurrent();
      outSupport.lastTouchTime   = TimeCurrent();
      hasManual = true;
   }
   if(ManualResistance > 0) {
      outResistance.price           = ManualResistance;
      outResistance.direction       = DIR_SELL;
      outResistance.status          = LEVEL_ARMED;
      outResistance.confidenceScore = 80;
      outResistance.touchCount      = 3;
      outResistance.mtfAlignment    = 1;
      outResistance.detectedTime    = TimeCurrent();
      outResistance.lastTouchTime   = TimeCurrent();
      hasManual = true;
   }
   return hasManual;
}

//════════════════════════════════════════════════════════════════════
//  MAIN SIGNAL EVALUATION — called every tick from OnTick step 12
//
//  Gate chain (applies to both BUY and SELL):
//    1. Global blocking conditions (emergency, daily limit, news…)
//    2. Level availability (auto-detected or manual)
//    3. Touch zone (price within BounceDistance of level)
//    4. Cooldown (min interval between same-direction signals)
//    5. Rejection (price has bounced sufficiently from level)
//    6. Volume (optional, gated by EnableVolumeConfirmCheck)
//    7. Base confidence (level detector score >= MinConfidenceThreshold)
//    8. SMC mandatory gates (RequireOBForEntry / RequireFVGFill) — PureAI only
//    9. ML Veto gate (mlProb < MLVetoThreshold) — PureAI only
//   10. Final confidence threshold (finalConf >= MinConfidenceThreshold)
//   11. Lot sizing + ML size reduction — PureAI only
//
//  Returns: true if outSignal.valid is set and EntryEngine should fire.
//════════════════════════════════════════════════════════════════════
bool SignalGenerator_Evaluate(SK_Signal &outSignal) {
   outSignal.valid = false;

   //── Gate 1: global blocking conditions ───────────────────────────
   if(g_EmergencyMode)             return false;
   if(g_DailyLimitHit)             return false;
   if(g_LossStreakPaused)          return false;
   if(g_State == S8_EMERGENCY)     return false;
   if(g_State == S6_SAFETY_FREEZE) return false;
   if(g_State == S7_SAFETY_PAUSED) return false;
   if(SG_IsNewsBlocked())          return false;
   if(!SG_IsSpreadAcceptable())    { g_SpreadBlocked = true;  return false; }
   g_SpreadBlocked = false;

   //── Sprint 12: AI Engine pre-computation ─────────────────────────
   // AIEngine_Evaluate() computes BOTH BUY and SELL confluence scores
   // simultaneously using ML + SMC + Trend inputs. Run once per call
   // and reuse the result in both direction evaluation blocks below.
   // When EnableAIEngine=false OR EnableAIEngine=true but PureAI=false,
   // the inline legacy path is used instead (sg_AIEvaluated remains false).
   SK_AIDecision sg_AIDec;
   ZeroMemory(sg_AIDec);
   bool sg_AIEvaluated = false;
   if(PureAIConfluenceMode && EnableAIEngine) {
      sg_AIEvaluated = AIEngine_Evaluate(sg_AIDec);
      // Note: AIEngine_Evaluate returns true if any signal fires, but the
      // decision struct is populated regardless. We use the struct fields
      // directly — not the bool return — so confidence levels are available
      // even when neither direction meets the threshold.
   }

   //── Gate 2: gather candidate S/R levels ──────────────────────────
   SK_SRLevel suppLevel, resLevel;
   bool haveLevels = false;

   if(!g_Toggle_AutoDetect && (ManualSupport > 0 || ManualResistance > 0))
      haveLevels = SG_GetManualLevels(suppLevel, resLevel);    // manual S/R when AutoDetect OFF

   if(g_Toggle_AutoDetect || !haveLevels) {
      bool gotSupp = LevelDetector_GetBestSupport(suppLevel);
      bool gotRes  = LevelDetector_GetBestResistance(resLevel);
      haveLevels   = (gotSupp || gotRes);
   }

   if(!haveLevels) return false;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double pip = g_PipSize;

   //══════════════════════════════════════════════════════════════════
   //  BUY SIGNAL EVALUATION — EVENT-001 (Support Touch BUY)
   //══════════════════════════════════════════════════════════════════
   if(ManualSupport > 0 || LevelDetector_GetBestSupport(suppLevel)) {
      if(suppLevel.status != LEVEL_INVALID &&
         SG_IsInTouchZone(suppLevel.price, DIR_BUY) &&
         SG_IsCooldownExpired(DIR_BUY)) {

         double rej     = SG_MeasureRejection(suppLevel.price, DIR_BUY, 5);
         bool   rejOK   = (rej >= (double)g_P_BounceDistance);
         bool   volOK   = SG_IsVolumeConfirmed();
         bool   minConf = (suppLevel.confidenceScore >= (double)g_P_MinConfidence);

         if(rejOK && minConf && (volOK || !g_Toggle_VolumeFilter)) {
            SK_ConfidenceResult confRes = LevelDetector_GetConfidence(suppLevel);
            double baseConf = suppLevel.confidenceScore;

            //── Feed level context to MLEngine (AUTH-08: advisory only) ─
            if(EnableMLEngine) {
               ML_SetLevelContext(
                  baseConf / 100.0,
                  suppLevel.touchCount,
                  (double)(TimeCurrent() - suppLevel.detectedTime) / 3600.0,
                  0,   // lvlType: 0 = support
                  (g_CurrentATR > 0)
                     ? MathAbs(ask - suppLevel.price) / g_CurrentATR : 0.0,
                  suppLevel.mtfAlignment,
                  0.5,
                  suppLevel.breachCount,
                  g_ML_HoursSinceBreached);
            }

            //── CONFIDENCE PATH SELECTION ─────────────────────────────
            double finalConf = 0.0;
            double calcLots  = 0.0;
            double mlProbOut  = 0.0;
            double smcBonusOut = 0.0;
            double trendScrOut = 0.0;
            SK_SMC_Context smcCtx;
            ZeroMemory(smcCtx);      // ensure clean state when EnableSMCEngine=false
            bool   buySignalOK = false;

            if(PureAIConfluenceMode) {
               //══════════════════════════════════════════════════════
               //  PURE AI/ML CONFLUENCE ENGINE (Sprint 11)
               //══════════════════════════════════════════════════════

               //── Gate 8: SMC mandatory requirements ───────────────
               bool smcGateOK = true;
               if(EnableSMCEngine) {
                  smcCtx = SMCEngine_GetContext();
                  if(SMC_RequireOBForEntry && !smcCtx.obRequirementMet) {
                     smcGateOK = false;
                     Log_Add(LOG_INFO, StringFormat(
                        "⛔ [SG] BUY SMC-OB gate: price not in OB zone | Support: %.5f",
                        suppLevel.price));
                  }
                  if(SMC_RequireFVGFill && !smcCtx.fvgRequirementMet) {
                     smcGateOK = false;
                     Log_Add(LOG_INFO, StringFormat(
                        "⛔ [SG] BUY SMC-FVG gate: no FVG fill in progress | Support: %.5f",
                        suppLevel.price));
                  }
               }

               if(smcGateOK) {
                  if(sg_AIEvaluated) {
                     //═══════════════════════════════════════════════
                     //  AI ENGINE PATH (Sprint 12 — Strict Separation)
                     //  AIEngine_Evaluate() already ran above and
                     //  computed both BUY+SELL confluence internally.
                     //  Use its pre-computed BUY decision here.
                     //═══════════════════════════════════════════════

                     //── Gate 9: AI Engine veto ────────────────────
                     if(sg_AIDec.vetoActive) {
                        Log_Add(LOG_INFO, StringFormat(
                           "⛔ [SG] BUY VETO (AIEngine) | %s | Support: %.5f",
                           sg_AIDec.reason, suppLevel.price));
                        // fall through to SELL evaluation — do NOT return

                     } else if(sg_AIDec.semiAutoRequired) {
                        // AIEngine raised Semi-Auto gate — signal is
                        // deferred to Telegram approval (handled in
                        // AIEngine_Evaluate via SafetySystems_IsSemiAutoPending).
                        Log_Add(LOG_INFO, StringFormat(
                           "⏳ [SG] BUY Semi-Auto pending (AIEngine) | Conf: %.1f%% | Support: %.5f",
                           sg_AIDec.buyConfidence, suppLevel.price));

                     } else {
                        //── Extract AIEngine scores ────────────────
                        finalConf   = sg_AIDec.buyConfidence;
                        mlProbOut   = sg_AIDec.mlBuyScore;
                        smcBonusOut = sg_AIDec.smcBuyBonus;
                        trendScrOut = sg_AIDec.trendBuyScore;

                        //── Gate 10: minimum confidence ───────────
                        if(finalConf < (double)g_P_MinConfidence) {
                           Log_Add(LOG_INFO, StringFormat(
                              "⛔ [SG] BUY: AIE conf=%.1f < min=%.0f"
                              " | ML=%.0f%% SMC=+%.1f Trend=%.0f | Support: %.5f",
                              finalConf, (double)g_P_MinConfidence,
                              mlProbOut * 100.0, smcBonusOut, trendScrOut,
                              suppLevel.price));
                        } else {
                           //── Lot sizing + ML size reduction ──────
                           calcLots = SG_CalcLotSize(finalConf, DIR_BUY);

                           // Use AIEngine's raw ML score for lot reduction gates
                           if(mlProbOut < g_P_MLConfirmThreshold) {
                              double reduceFactor = (mlProbOut < MLReducedSizeThreshold)
                                 ? 0.50   // half-size below reduced threshold
                                 : 0.75;  // three-quarter below confirm threshold
                              double minLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
                              double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
                              calcLots = MathMax(minLot, calcLots * reduceFactor);
                              if(stepLot > 0) calcLots = MathFloor(calcLots / stepLot) * stepLot;
                              calcLots = NormalizeDouble(MathMax(calcLots, minLot), 2);
                              Log_Add(LOG_INFO, StringFormat(
                                 "⚠️ [SG] BUY lots reduced ×%.2f | mlScore=%.3f | lots=%.2f",
                                 reduceFactor, mlProbOut, calcLots));
                           }

                           buySignalOK = true;
                           outSignal.triggerReason = StringFormat(
                              "📈 BUY [AIE] | Support: %.5f | Rej: %.1f pip"
                              " | Conf: %.1f%% | ML:%.0f%% SMC:+%.1f Trend:%.0f"
                              " | Lots: %.2f | Vol: %s | Trend: %s",
                              suppLevel.price, rej,
                              finalConf, mlProbOut * 100.0, smcBonusOut, trendScrOut,
                              calcLots,
                              volOK ? "✅" : "⚠️",
                              SG_IsTrendAligned(DIR_BUY) ? "✅ aligned" : "⚠️ counter");
                        }
                     }

                  } else {
                     //═══════════════════════════════════════════════
                     //  INLINE PATH (EnableAIEngine=false — Sprint 11)
                     //  ML_ComputeAggregatedScore returns -30..+30.
                     //  Normalise to probability 0.0–1.0:
                     //    prob = (raw + 30) / 60   → -30→0, 0→0.5, +30→1.0
                     //═══════════════════════════════════════════════
                     double mlRaw  = EnableMLEngine ? ML_ComputeAggregatedScore("BUY") : 0.0;
                     double mlProb = MathMax(0.0, MathMin(1.0, (mlRaw + 30.0) / 60.0));

                     double apiRaw  = ExternalAI_GetScoreModifier("BUY", ask, baseConf, mlRaw);
                     double apiProb = MathMax(0.0, MathMin(1.0, (apiRaw + 20.0) / 40.0));

                     bool   extAILive = (EnableExternalAI && !g_IsTester && ExternalAIScoreWeight > 0);
                     double mlBlended = extAILive
                        ? (mlProb * (1.0 - ExternalAIScoreWeight) + apiProb * ExternalAIScoreWeight)
                        : mlProb;
                     double MLScore_0_100 = mlBlended * 100.0;

                     if(mlBlended < g_P_MLVetoThreshold) {
                        Log_Add(LOG_INFO, StringFormat(
                           "⛔ [SG] BUY ML VETO | prob=%.2f < threshold=%.2f | Support: %.5f",
                           mlBlended, g_P_MLVetoThreshold, suppLevel.price));
                     } else {
                        smcBonusOut = EnableSMCEngine
                           ? SMCEngine_GetConfluenceBonus(DIR_BUY)
                           : 0.0;
                        double SMCScore_0_100 = SG_NormSMCBonus(smcBonusOut);
                        trendScrOut = SG_ComputeTrendScore(DIR_BUY);

                        finalConf = MathMax(0.0, MathMin(100.0,
                           MLScore_0_100  * g_P_MLSignalWeight   +
                           SMCScore_0_100 * g_P_SMCSignalWeight  +
                           trendScrOut    * g_P_TrendSignalWeight));
                        mlProbOut = mlBlended;

                        if(finalConf < (double)g_P_MinConfidence) {
                           Log_Add(LOG_INFO, StringFormat(
                              "⛔ [SG] BUY: PureAI conf=%.1f < min=%.0f"
                              " | ML=%.1f(%+.0f) SMC=%.1f Trend=%.0f | Support: %.5f",
                              finalConf, (double)g_P_MinConfidence,
                              MLScore_0_100, mlRaw, SMCScore_0_100, trendScrOut,
                              suppLevel.price));
                        } else {
                           calcLots = SG_CalcLotSize(finalConf, DIR_BUY);

                           if(mlBlended < g_P_MLConfirmThreshold) {
                              double reduceFactor = (mlBlended < MLReducedSizeThreshold)
                                 ? 0.50 : 0.75;
                              double minLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
                              double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
                              calcLots = MathMax(minLot, calcLots * reduceFactor);
                              if(stepLot > 0) calcLots = MathFloor(calcLots / stepLot) * stepLot;
                              calcLots = NormalizeDouble(MathMax(calcLots, minLot), 2);
                              Log_Add(LOG_INFO, StringFormat(
                                 "⚠️ [SG] BUY lots reduced ×%.2f | mlProb=%.2f | lots=%.2f",
                                 reduceFactor, mlBlended, calcLots));
                           }

                           buySignalOK = true;
                           outSignal.triggerReason = StringFormat(
                              "📈 BUY | Support: %.5f | Rej: %.1f pip"
                              " | ML=%.0f(raw=%+.0f) SMC=+%.1f Trend=%.0f"
                              " | Final: %.1f%% | Lots: %.2f | Vol: %s | Trend: %s",
                              suppLevel.price, rej,
                              MLScore_0_100, mlRaw, smcBonusOut, trendScrOut,
                              finalConf, calcLots,
                              volOK ? "✅" : "⚠️",
                              SG_IsTrendAligned(DIR_BUY) ? "✅ aligned" : "⚠️ counter");
                        }
                     }
                  } // end inline path
               }

            } else {
               //══════════════════════════════════════════════════════
               //  LEGACY CONFIDENCE ENGINE (Sprint 10 — PureAI=false)
               //  FinalConf = BaseConf + MLScore(-30..+30) + APIScore(-20..+20)
               //══════════════════════════════════════════════════════
               double mlScore  = EnableMLEngine
                  ? ML_ComputeAggregatedScore("BUY")
                  : 0.0;
               double apiScore = ExternalAI_GetScoreModifier("BUY", ask, baseConf, mlScore);
               finalConf = MathMax(0.0, MathMin(100.0, baseConf + mlScore + apiScore));

               if(finalConf < (double)g_P_MinConfidence) {
                  Log_Add(LOG_INFO, StringFormat(
                     "⛔ [SG] BUY BLOCKED | Support: %.5f | Base: %.0f | ML: %+.1f"
                     " | AI: %+.1f | Final: %.0f < %.0f threshold",
                     suppLevel.price, baseConf, mlScore, apiScore,
                     finalConf, (double)g_P_MinConfidence));
               } else {
                  calcLots = SG_CalcLotSize(finalConf, DIR_BUY);
                  buySignalOK = true;
                  outSignal.triggerReason = StringFormat(
                     "📈 BUY | Support: %.5f | Rej: %.1f pip"
                     " | Base: %.0f%% | ML: %+.1f | AI: %+.1f | Final: %.0f%%"
                     " | Vol: %s | Trend: %s",
                     suppLevel.price, rej, baseConf, mlScore, apiScore, finalConf,
                     volOK ? "✅" : "⚠️",
                     SG_IsTrendAligned(DIR_BUY) ? "✅ aligned" : "⚠️ counter");
               }
            }

            //── Emit BUY signal ───────────────────────────────────────
            if(buySignalOK) {
               outSignal.valid                  = true;
               outSignal.direction              = DIR_BUY;
               outSignal.level                  = suppLevel;
               outSignal.confidence             = confRes;
               outSignal.confidence.totalScore  = finalConf;
               outSignal.proposedEntry          = ask;
               outSignal.proposedTP             = ask + (double)g_P_TakeProfit * pip;
               outSignal.proposedLots           = calcLots;
               outSignal.signalTime             = TimeCurrent();
               outSignal.rejectionPips          = rej;
               outSignal.volumeConfirmed        = volOK;
               outSignal.patternConfirmed       = confRes.f5_pattern > 0;
               outSignal.trendAligned           = SG_IsTrendAligned(DIR_BUY);
               // Sprint 11 fields
               outSignal.smcContext             = smcCtx;
               outSignal.mlRawScore             = mlProbOut;
               outSignal.smcBonus               = smcBonusOut;
               outSignal.trendScore             = trendScrOut;

               Log_Add(LOG_INFO, outSignal.triggerReason);
               g_SG_LastSignal     = outSignal;
               g_SG_LastSignalTime = TimeCurrent();
               return true;
            }
         }
      }
   }

   //══════════════════════════════════════════════════════════════════
   //  SELL SIGNAL EVALUATION — EVENT-003 (Resistance Touch SELL)
   //══════════════════════════════════════════════════════════════════
   if(ManualResistance > 0 || LevelDetector_GetBestResistance(resLevel)) {
      if(resLevel.status != LEVEL_INVALID &&
         SG_IsInTouchZone(resLevel.price, DIR_SELL) &&
         SG_IsCooldownExpired(DIR_SELL)) {

         double rej     = SG_MeasureRejection(resLevel.price, DIR_SELL, 5);
         bool   rejOK   = (rej >= (double)g_P_BounceDistance);
         bool   volOK   = SG_IsVolumeConfirmed();
         bool   minConf = (resLevel.confidenceScore >= (double)g_P_MinConfidence);

         if(rejOK && minConf && (volOK || !g_Toggle_VolumeFilter)) {
            SK_ConfidenceResult confRes = LevelDetector_GetConfidence(resLevel);
            double baseConf = resLevel.confidenceScore;

            //── Feed level context to MLEngine ───────────────────────
            if(EnableMLEngine) {
               ML_SetLevelContext(
                  baseConf / 100.0,
                  resLevel.touchCount,
                  (double)(TimeCurrent() - resLevel.detectedTime) / 3600.0,
                  1,   // lvlType: 1 = resistance
                  (g_CurrentATR > 0)
                     ? MathAbs(bid - resLevel.price) / g_CurrentATR : 0.0,
                  resLevel.mtfAlignment,
                  0.5,
                  resLevel.breachCount,
                  g_ML_HoursSinceBreached);
            }

            //── CONFIDENCE PATH SELECTION ─────────────────────────────
            double finalConf = 0.0;
            double calcLots  = 0.0;
            double mlProbOut  = 0.0;
            double smcBonusOut = 0.0;
            double trendScrOut = 0.0;
            SK_SMC_Context smcCtx;
            ZeroMemory(smcCtx);      // ensure clean state when EnableSMCEngine=false
            bool   sellSignalOK = false;

            if(PureAIConfluenceMode) {
               //══════════════════════════════════════════════════════
               //  PURE AI/ML CONFLUENCE ENGINE (Sprint 11)
               //══════════════════════════════════════════════════════

               //── Gate 8: SMC mandatory requirements ───────────────
               bool smcGateOK = true;
               if(EnableSMCEngine) {
                  smcCtx = SMCEngine_GetContext();
                  if(SMC_RequireOBForEntry && !smcCtx.obRequirementMet) {
                     smcGateOK = false;
                     Log_Add(LOG_INFO, StringFormat(
                        "⛔ [SG] SELL SMC-OB gate: price not in OB zone | Resistance: %.5f",
                        resLevel.price));
                  }
                  if(SMC_RequireFVGFill && !smcCtx.fvgRequirementMet) {
                     smcGateOK = false;
                     Log_Add(LOG_INFO, StringFormat(
                        "⛔ [SG] SELL SMC-FVG gate: no FVG fill in progress | Resistance: %.5f",
                        resLevel.price));
                  }
               }

               if(smcGateOK) {
                  if(sg_AIEvaluated) {
                     //═══════════════════════════════════════════════
                     //  AI ENGINE PATH (Sprint 12 — Strict Separation)
                     //  Use pre-computed SELL decision from AIEngine.
                     //═══════════════════════════════════════════════

                     //── Gate 9: AI Engine veto ────────────────────
                     if(sg_AIDec.vetoActive) {
                        Log_Add(LOG_INFO, StringFormat(
                           "⛔ [SG] SELL VETO (AIEngine) | %s | Resistance: %.5f",
                           sg_AIDec.reason, resLevel.price));

                     } else if(sg_AIDec.semiAutoRequired) {
                        Log_Add(LOG_INFO, StringFormat(
                           "⏳ [SG] SELL Semi-Auto pending (AIEngine) | Conf: %.1f%% | Resistance: %.5f",
                           sg_AIDec.sellConfidence, resLevel.price));

                     } else {
                        //── Extract AIEngine scores ────────────────
                        finalConf   = sg_AIDec.sellConfidence;
                        mlProbOut   = sg_AIDec.mlSellScore;
                        smcBonusOut = sg_AIDec.smcSellBonus;
                        trendScrOut = sg_AIDec.trendSellScore;

                        //── Gate 10: minimum confidence ───────────
                        if(finalConf < (double)g_P_MinConfidence) {
                           Log_Add(LOG_INFO, StringFormat(
                              "⛔ [SG] SELL: AIE conf=%.1f < min=%.0f"
                              " | ML=%.0f%% SMC=+%.1f Trend=%.0f | Resistance: %.5f",
                              finalConf, (double)g_P_MinConfidence,
                              mlProbOut * 100.0, smcBonusOut, trendScrOut,
                              resLevel.price));
                        } else {
                           //── Lot sizing + ML size reduction ──────
                           calcLots = SG_CalcLotSize(finalConf, DIR_SELL);

                           if(mlProbOut < g_P_MLConfirmThreshold) {
                              double reduceFactor = (mlProbOut < MLReducedSizeThreshold)
                                 ? 0.50 : 0.75;
                              double minLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
                              double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
                              calcLots = MathMax(minLot, calcLots * reduceFactor);
                              if(stepLot > 0) calcLots = MathFloor(calcLots / stepLot) * stepLot;
                              calcLots = NormalizeDouble(MathMax(calcLots, minLot), 2);
                              Log_Add(LOG_INFO, StringFormat(
                                 "⚠️ [SG] SELL lots reduced ×%.2f | mlScore=%.3f | lots=%.2f",
                                 reduceFactor, mlProbOut, calcLots));
                           }

                           sellSignalOK = true;
                           outSignal.triggerReason = StringFormat(
                              "📉 SELL [AIE] | Resistance: %.5f | Rej: %.1f pip"
                              " | Conf: %.1f%% | ML:%.0f%% SMC:+%.1f Trend:%.0f"
                              " | Lots: %.2f | Vol: %s | Trend: %s",
                              resLevel.price, rej,
                              finalConf, mlProbOut * 100.0, smcBonusOut, trendScrOut,
                              calcLots,
                              volOK ? "✅" : "⚠️",
                              SG_IsTrendAligned(DIR_SELL) ? "✅ aligned" : "⚠️ counter");
                        }
                     }

                  } else {
                     //═══════════════════════════════════════════════
                     //  INLINE PATH (EnableAIEngine=false — Sprint 11)
                     //═══════════════════════════════════════════════
                     double mlRaw  = EnableMLEngine ? ML_ComputeAggregatedScore("SELL") : 0.0;
                     double mlProb = MathMax(0.0, MathMin(1.0, (mlRaw + 30.0) / 60.0));

                     double apiRaw  = ExternalAI_GetScoreModifier("SELL", bid, baseConf, mlRaw);
                     double apiProb = MathMax(0.0, MathMin(1.0, (apiRaw + 20.0) / 40.0));

                     bool   extAILive = (EnableExternalAI && !g_IsTester && ExternalAIScoreWeight > 0);
                     double mlBlended = extAILive
                        ? (mlProb * (1.0 - ExternalAIScoreWeight) + apiProb * ExternalAIScoreWeight)
                        : mlProb;
                     double MLScore_0_100 = mlBlended * 100.0;

                     if(mlBlended < g_P_MLVetoThreshold) {
                        Log_Add(LOG_INFO, StringFormat(
                           "⛔ [SG] SELL ML VETO | prob=%.2f < threshold=%.2f | Resistance: %.5f",
                           mlBlended, g_P_MLVetoThreshold, resLevel.price));
                     } else {
                        smcBonusOut = EnableSMCEngine
                           ? SMCEngine_GetConfluenceBonus(DIR_SELL)
                           : 0.0;
                        double SMCScore_0_100 = SG_NormSMCBonus(smcBonusOut);
                        trendScrOut = SG_ComputeTrendScore(DIR_SELL);

                        finalConf = MathMax(0.0, MathMin(100.0,
                           MLScore_0_100  * g_P_MLSignalWeight   +
                           SMCScore_0_100 * g_P_SMCSignalWeight  +
                           trendScrOut    * g_P_TrendSignalWeight));
                        mlProbOut = mlBlended;

                        if(finalConf < (double)g_P_MinConfidence) {
                           Log_Add(LOG_INFO, StringFormat(
                              "⛔ [SG] SELL: PureAI conf=%.1f < min=%.0f"
                              " | ML=%.1f(%+.0f) SMC=%.1f Trend=%.0f | Resistance: %.5f",
                              finalConf, (double)g_P_MinConfidence,
                              MLScore_0_100, mlRaw, SMCScore_0_100, trendScrOut,
                              resLevel.price));
                        } else {
                           calcLots = SG_CalcLotSize(finalConf, DIR_SELL);

                           if(mlBlended < g_P_MLConfirmThreshold) {
                              double reduceFactor = (mlBlended < MLReducedSizeThreshold)
                                 ? 0.50 : 0.75;
                              double minLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
                              double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
                              calcLots = MathMax(minLot, calcLots * reduceFactor);
                              if(stepLot > 0) calcLots = MathFloor(calcLots / stepLot) * stepLot;
                              calcLots = NormalizeDouble(MathMax(calcLots, minLot), 2);
                              Log_Add(LOG_INFO, StringFormat(
                                 "⚠️ [SG] SELL lots reduced ×%.2f | mlProb=%.2f | lots=%.2f",
                                 reduceFactor, mlBlended, calcLots));
                           }

                           sellSignalOK = true;
                           outSignal.triggerReason = StringFormat(
                              "📉 SELL | Resistance: %.5f | Rej: %.1f pip"
                              " | ML=%.0f(raw=%+.0f) SMC=+%.1f Trend=%.0f"
                              " | Final: %.1f%% | Lots: %.2f | Vol: %s | Trend: %s",
                              resLevel.price, rej,
                              MLScore_0_100, mlRaw, smcBonusOut, trendScrOut,
                              finalConf, calcLots,
                              volOK ? "✅" : "⚠️",
                              SG_IsTrendAligned(DIR_SELL) ? "✅ aligned" : "⚠️ counter");
                        }
                     }
                  } // end inline path
               }

            } else {
               //══════════════════════════════════════════════════════
               //  LEGACY CONFIDENCE ENGINE (PureAI=false)
               //══════════════════════════════════════════════════════
               double mlScore  = EnableMLEngine
                  ? ML_ComputeAggregatedScore("SELL")
                  : 0.0;
               double apiScore = ExternalAI_GetScoreModifier("SELL", bid, baseConf, mlScore);
               finalConf = MathMax(0.0, MathMin(100.0, baseConf + mlScore + apiScore));

               if(finalConf < (double)g_P_MinConfidence) {
                  Log_Add(LOG_INFO, StringFormat(
                     "⛔ [SG] SELL BLOCKED | Resistance: %.5f | Base: %.0f | ML: %+.1f"
                     " | AI: %+.1f | Final: %.0f < %.0f threshold",
                     resLevel.price, baseConf, mlScore, apiScore,
                     finalConf, (double)g_P_MinConfidence));
               } else {
                  calcLots = SG_CalcLotSize(finalConf, DIR_SELL);
                  sellSignalOK = true;
                  outSignal.triggerReason = StringFormat(
                     "📉 SELL | Resistance: %.5f | Rej: %.1f pip"
                     " | Base: %.0f%% | ML: %+.1f | AI: %+.1f | Final: %.0f%%"
                     " | Vol: %s | Trend: %s",
                     resLevel.price, rej, baseConf, mlScore, apiScore, finalConf,
                     volOK ? "✅" : "⚠️",
                     SG_IsTrendAligned(DIR_SELL) ? "✅ aligned" : "⚠️ counter");
               }
            }

            //── Emit SELL signal ──────────────────────────────────────
            if(sellSignalOK) {
               outSignal.valid                  = true;
               outSignal.direction              = DIR_SELL;
               outSignal.level                  = resLevel;
               outSignal.confidence             = confRes;
               outSignal.confidence.totalScore  = finalConf;
               outSignal.proposedEntry          = bid;
               outSignal.proposedTP             = bid - (double)g_P_TakeProfit * pip;
               outSignal.proposedLots           = calcLots;
               outSignal.signalTime             = TimeCurrent();
               outSignal.rejectionPips          = rej;
               outSignal.volumeConfirmed        = volOK;
               outSignal.patternConfirmed       = confRes.f5_pattern > 0;
               outSignal.trendAligned           = SG_IsTrendAligned(DIR_SELL);
               // Sprint 11 fields
               outSignal.smcContext             = smcCtx;
               outSignal.mlRawScore             = mlProbOut;
               outSignal.smcBonus               = smcBonusOut;
               outSignal.trendScore             = trendScrOut;

               Log_Add(LOG_INFO, outSignal.triggerReason);
               g_SG_LastSignal     = outSignal;
               g_SG_LastSignalTime = TimeCurrent();
               return true;
            }
         }
      }
   }

   return false;
}

//════════════════════════════════════════════════════════════════════
//  SEMI-AUTO APPROVAL — EVENT-E026
//  If SemiAutoMode=true: signal is queued, execution deferred until
//  the user approves via Telegram /approve command.
//════════════════════════════════════════════════════════════════════
bool SignalGenerator_RequestSemiAutoApproval(const SK_Signal &sig) {
   if(!SemiAutoMode) return true; // Direct execution — no approval needed

   // GAP-07 canonical SA_ID: "SA-{YYYYMMDD}-{HHMMSS}-{SYMBOL}-{DIR}"
   MqlDateTime _dt;
   TimeToStruct(TimeGMT(), _dt);
   string sugId = StringFormat("SA-%04d%02d%02d-%02d%02d%02d-%s-%s",
      _dt.year, _dt.mon, _dt.day, _dt.hour, _dt.min, _dt.sec,
      _Symbol, SK_DirStr(sig.direction));

   g_SemiAutoSug.suggestionId    = sugId;
   g_SemiAutoSug.direction       = sig.direction;
   g_SemiAutoSug.proposedEntry   = sig.proposedEntry;
   g_SemiAutoSug.srLevel         = sig.level.price;
   g_SemiAutoSug.proposedTP      = sig.proposedTP;
   g_SemiAutoSug.proposedLots    = sig.proposedLots;
   g_SemiAutoSug.confidenceScore = (int)sig.confidence.totalScore;
   g_SemiAutoSug.patternDetected = sig.patternConfirmed ? "PATTERN" : "NONE";
   g_SemiAutoSug.generatedAt     = TimeCurrent();
   g_SemiAutoSug.expiresAt       = TimeCurrent() + SS_SEMI_AUTO_EXPIRY_SEC;
   g_SemiAutoSug.status          = SA_PENDING;

   Log_Add(LOG_INFO, StringFormat(
      "⏳ [SemiAuto] %s pending | Dir: %s | Entry: %.5f | TP: %.5f"
      " | Lots: %.2f | Conf: %.0f | Expires: %s",
      sugId, SK_DirStr(sig.direction),
      sig.proposedEntry, sig.proposedTP, sig.proposedLots,
      sig.confidence.totalScore,
      TimeToString(g_SemiAutoSug.expiresAt, TIME_SECONDS)));

   // GAP-07: T27 Telegram notification with inline keyboard [Approve / Reject / Skip]
   TG_SendT27_SemiAuto(sugId, sig.direction,
                        sig.proposedEntry, sig.proposedTP,
                        sig.proposedLots, g_SemiAutoSug.confidenceScore,
                        g_SemiAutoSug.patternDetected, SS_SEMI_AUTO_EXPIRY_SEC);

   return false; // Do NOT execute — wait for Telegram approval
}

//════════════════════════════════════════════════════════════════════
//  MODULE INITIALISE
//════════════════════════════════════════════════════════════════════
void SignalGenerator_Init() {
   ZeroMemory(g_SG_LastSignal);
   g_SG_LastSignalTime = 0;
   Log_Add(LOG_INFO, StringFormat(
      "🎯 [SG] SignalGenerator initialised | Mode: %s | Weights: ML=%.2f SMC=%.2f Trend=%.2f",
      PureAIConfluenceMode ? "PureAI/ML" : "Legacy(F1-F6)",
      g_P_MLSignalWeight, g_P_SMCSignalWeight, g_P_TrendSignalWeight));
}

#endif // SK_STOP_BOT_SIGNALGENERATOR_MQH
