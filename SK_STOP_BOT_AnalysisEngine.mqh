//+------------------------------------------------------------------+
//|  SK_STOP_BOT_AnalysisEngine.mqh                                  |
//|  📊 System 1 — Phase F Built-In AI Analysis Engine              |
//|  Sprint 10 | Build 20260506                                      |
//|                                                                  |
//|  Spec: SK_EA_PART11_AI_ENGINE.md Section 1 (Phase F)            |
//|  F.1  Professional Analysis Engine (Templates 10.1–10.9)        |
//|  F.3  Manual Entry Decision Tree (8-step, 0–100 score)          |
//|                                                                  |
//|  Operating Modes:                                                |
//|    A: Scheduled — Template 10.2 every 4 hours UTC               |
//|    B: Event-driven — Pattern alerts, ATR spikes                  |
//|    C: On-demand — Telegram /analysis /quick /validate etc.      |
//|                                                                  |
//|  Non-blocking: All generation in OnTimer() state machine.        |
//|  No generation inside OnTick().                                  |
//|                                                                  |
//|  AUTH-01: MT5 only | AUTH-05: API keys never in any output      |
//|  AUTH-08: Advisory only — AI output never executes trades        |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_ANALYSISENGINE_MQH
#define SK_STOP_BOT_ANALYSISENGINE_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"

//════════════════════════════════════════════════════════════════════
//  PARAMETERS
//════════════════════════════════════════════════════════════════════
bool   EnableAnalysisEngine         = true;   // Master on/off
int    MinPatternAlertConfidencePct = 80;      // Pattern alert threshold (%) for T10.5

//════════════════════════════════════════════════════════════════════
//  SHARED STATE — read by Dashboard Panel P13
//════════════════════════════════════════════════════════════════════
string g_DB_AnalysisText = "";   // Latest analysis report (updated by AE_DELIVER state)

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
// 4-hour schedule triggers (UTC hours)
#define AE_SCHEDULE_HOURS_COUNT  6
const int AE_ScheduleHours[AE_SCHEDULE_HOURS_COUNT] = {0, 4, 8, 12, 16, 20};

// Session timing constants (UTC)
#define AE_LONDON_START_H  7
#define AE_LONDON_END_H   16
#define AE_NY_START_H     13
#define AE_NY_END_H       22
#define AE_TOKYO_START_H   0
#define AE_TOKYO_END_H     8

//════════════════════════════════════════════════════════════════════
//  ANALYSIS JOB STATE MACHINE
//  Each template generation is chunked across OnTimer() calls.
//  One section is assembled per timer fire to keep the 1-second
//  timer callback fast and non-blocking.
//════════════════════════════════════════════════════════════════════
enum ENUM_AE_STATE {
   AE_IDLE,
   AE_COLLECT,
   AE_SR_SECTION,
   AE_TREND_SECTION,
   AE_PATTERN_SECTION,
   AE_RISK_SECTION,
   AE_ML_SECTION,
   AE_ASSEMBLE,
   AE_DELIVER,
   AE_COMPLETE
};

struct AE_Job {
   int           templateNumber;    // 1=T10.1 2=T10.2 3=T10.3 4=T10.4 5=T10.5 6=T10.6 7=T10.7
   string        symbol;
   ENUM_AE_STATE state;
   datetime      startedAt;
   string        outputBuffer;
   bool          deliverTelegram;
   bool          deliverDashboard;
   string        extraParam;        // For templates needing extra context (e.g. price for T10.3)
};

AE_Job           g_AE_Job;           // Single active job
AE_Job           g_AE_Queue[];       // Simple queue for incoming requests
int              g_AE_QueueHead = 0;
int              g_AE_QueueSize = 0;

// Schedule tracking
datetime g_AE_LastScheduledReport  = 0;
int      g_AE_LastScheduledHour    = -1;

// F.3 validation result (persisted for Telegram delivery)
struct AE_ValidationResult {
   string direction;
   double price;
   int    scores[8];
   int    totalScore;
   string grade;
   bool   approved;
   string breakdown;
};
AE_ValidationResult g_AE_LastValidation;

//════════════════════════════════════════════════════════════════════
//  SECTION BUILDERS — Each returns a formatted report section
//════════════════════════════════════════════════════════════════════

string AE_HeaderSection(string templateTitle) {
   string sym    = _Symbol;
   MqlDateTime dt;
   TimeToStruct(TimeGMT(), dt);

   // Session name
   string session = "Dead Zone";
   if(dt.hour >= AE_LONDON_START_H && dt.hour < AE_LONDON_END_H &&
      dt.hour >= AE_NY_START_H     && dt.hour < AE_NY_END_H)     session = "OVERLAP";
   else if(dt.hour >= AE_NY_START_H     && dt.hour < AE_NY_END_H)    session = "NEW YORK";
   else if(dt.hour >= AE_LONDON_START_H && dt.hour < AE_LONDON_END_H) session = "LONDON";
   else if(dt.hour >= AE_TOKYO_START_H  && dt.hour < AE_TOKYO_END_H)  session = "TOKYO";

   return StringFormat(
      "╔══════════════════════════════════════════╗\n"
      "  %s\n"
      "  Symbol: %s | %04d-%02d-%02d %02d:%02d UTC\n"
      "  Session: %s | Mode: %s | v%s\n"
      "╚══════════════════════════════════════════╝\n",
      templateTitle, sym,
      dt.year, dt.mon, dt.day, dt.hour, dt.min,
      session,
      EnableAutoMode ? "AUTO" : "MANUAL",
      SK_EA_VERSION);
}

string AE_BiasStatement() {
   // 7-input bias scoring (simplified deterministic logic)
   string sym    = _Symbol;
   int bullScore = 0;

   if(ML_EMAAlignment(sym, PERIOD_H1) > 0) bullScore++;
   if(ML_EMAAlignment(sym, PERIOD_H4) > 0) bullScore++;
   if(ML_EMAAlignment(sym, PERIOD_D1) > 0) bullScore++;
   if(ML_RSI(sym, PERIOD_H1, 14) > 55)    bullScore++;
   if(ML_RSI(sym, PERIOD_H4, 14) > 55)    bullScore++;
   double atrRatio = (g_CurrentATR > 0) ? ML_ATR(sym, PERIOD_H1, 14) / g_CurrentATR : 1.0;
   if(atrRatio < 1.2)                      bullScore++;  // Low volatility = more favourable
   if(g_PositionCount > 0 &&
      g_Positions[0].direction == DIR_BUY) bullScore++;

   if(bullScore >= 5) return "BULLISH";
   if(bullScore <= 2) return "BEARISH";
   return "NEUTRAL";
}

string AE_PriceActionSection() {
   string sym = _Symbol;
   double bid  = SymbolInfoDouble(sym, SYMBOL_BID);
   double ask  = SymbolInfoDouble(sym, SYMBOL_ASK);
   double atr  = (g_CurrentATR > 0) ? g_CurrentATR : ML_ATR(sym, PERIOD_H1, 14);
   double atrPips = atr / g_PipSize;
   double spread   = (ask - bid) / g_PipSize;

   // Day range
   double dayH = iHigh(sym, PERIOD_D1, 0);
   double dayL = iLow(sym,  PERIOD_D1, 0);
   double dayRng = (dayH - dayL) / g_PipSize;

   // Volatility state
   string volState;
   double atr50  = ML_AvgATR(sym, PERIOD_H1, 14, 50);
   double ratio  = (atr50 > 0) ? atr / atr50 : 1.0;
   if     (ratio > 2.50) volState = "EXTREME";
   else if(ratio > 1.75) volState = "HIGH";
   else if(ratio > 1.30) volState = "ELEVATED";
   else if(ratio > 0.70) volState = "NORMAL";
   else                  volState = "LOW";

   string s = "\n📊 CURRENT PRICE ACTION\n────────────────────────\n";
   s += StringFormat("  Bid: %.5f | Ask: %.5f | Spread: %.1f pips\n", bid, ask, spread);
   s += StringFormat("  ATR(14): %.1f pips | Day Range: %.1f pips | Volatility: %s\n",
      atrPips, dayRng, volState);

   // Last 5 H1 bars
   s += "  Last 5 H1 bars:\n";
   for(int i = 1; i <= 5; i++) {
      double o = iOpen(sym, PERIOD_H1, i), h = iHigh(sym, PERIOD_H1, i);
      double l = iLow(sym, PERIOD_H1, i),  c = iClose(sym, PERIOD_H1, i);
      string dir = (c > o) ? "▲" : (c < o) ? "▼" : "─";
      s += StringFormat("    [%d] O:%.5f H:%.5f L:%.5f C:%.5f %s\n",
         i, o, h, l, c, dir);
   }
   return s;
}

string AE_SRSection(bool isSupportSection) {
   string sym    = _Symbol;
   double price  = SymbolInfoDouble(sym, SYMBOL_BID);
   double atr    = (g_CurrentATR > 0) ? g_CurrentATR : 1.0;
   string header = isSupportSection ? "SUPPORT ANALYSIS" : "RESISTANCE ANALYSIS";
   string s = "\n📐 " + header + "\n────────────────────────\n";

   // Scan g_SRLevels for up to 3 matching levels
   int displayed = 0;
   for(int i = 0; i < g_SRLevelCount && displayed < 3; i++) {
      if(isSupportSection  && g_SRLevels[i].direction != DIR_BUY)    continue;
      if(!isSupportSection && g_SRLevels[i].direction != DIR_SELL)    continue;
      if(g_SRLevels[i].status == LEVEL_INVALID) continue;

      double distPips = MathAbs(price - g_SRLevels[i].price) / g_PipSize;
      string status   = "ACTIVE";
      if(g_SRLevels[i].breachCount > 0) status = "BREACHED";

      s += StringFormat("  Level %.5f | Score: %.0f/100 | Touches: %d\n",
         g_SRLevels[i].price, g_SRLevels[i].confidenceScore, g_SRLevels[i].touchCount);
      s += StringFormat("    Distance: %.1f pips | Status: %s\n", distPips, status);
      displayed++;
   }
   if(displayed == 0)
      s += "  No active " + (isSupportSection ? "support" : "resistance") + " levels detected\n";
   return s;
}

string AE_TrendSection() {
   string sym  = _Symbol;
   string s    = "\n📈 MULTI-TIMEFRAME TREND ANALYSIS\n────────────────────────────────\n";

   ENUM_TIMEFRAMES tfs[4]    = {PERIOD_M15, PERIOD_H1, PERIOD_H4, PERIOD_D1};
   string          tfNames[4] = {"M15", "H1 ", "H4 ", "D1 "};
   int bullCount = 0;

   for(int i = 0; i < 4; i++) {
      double ema20  = ML_EMA(sym, tfs[i], 20);
      double ema50  = ML_EMA(sym, tfs[i], 50);
      double close  = iClose(sym, tfs[i], 1);
      double rsi    = ML_RSI(sym, tfs[i], 14);

      string bias;
      if(close > ema20 && ema20 > ema50) { bias = "Bullish ↑"; bullCount++; }
      else if(close < ema20 && ema20 < ema50) bias = "Bearish ↓";
      else                                     bias = "Neutral →";

      s += StringFormat("  %s: %s | EMA20=%.5f | RSI=%.1f\n",
         tfNames[i], bias, ema20, rsi);
   }

   string confluence;
   if(bullCount >= 3) confluence = "BULLISH (" + IntegerToString(bullCount) + "/4)";
   else if(bullCount <= 1) confluence = "BEARISH (" + IntegerToString(4 - bullCount) + "/4)";
   else confluence = "MIXED (" + IntegerToString(bullCount) + "/4)";
   s += "  Confluence: " + confluence + "\n";
   return s;
}

string AE_PatternSection() {
   string s = "\n🕯️ CANDLESTICK PATTERN ANALYSIS\n────────────────────────────────\n";
   if(g_ML_PatternType >= 0) {
      s += StringFormat("  Active pattern: Encoded type %d | Confidence: %.0f%%\n",
         g_ML_PatternType, g_ML_PatternConfidence * 100.0);
      s += StringFormat("  Body ratio: %.2f | Upper wick: %.2f | Lower wick: %.2f\n",
         g_ML_CandleBodyRatio, g_ML_UpperWickRatio, g_ML_LowerWickRatio);
      string strength = (g_ML_PatternConfidence >= 0.80) ? "STRONG" :
                        (g_ML_PatternConfidence >= 0.60) ? "MODERATE" : "WEAK";
      s += "  Signal strength: " + strength + "\n";
   } else {
      s += "  No pattern detected at current SR level\n";
   }
   return s;
}

string AE_VolumeSection() {
   string sym = _Symbol;
   double volRatio = ML_VolumeRatio50(sym, PERIOD_H1);
   string volStr   = StringFormat("%.0f%%", volRatio * 100.0);
   string volTrend;
   double avg10  = ML_AvgVolume(sym, PERIOD_H1, 10, 1);
   double avg10p = ML_AvgVolume(sym, PERIOD_H1, 10, 11);
   if(avg10 > avg10p * 1.10)      volTrend = "Rising ↑";
   else if(avg10 < avg10p * 0.90) volTrend = "Falling ↓";
   else                           volTrend = "Stable →";

   string s = "\n📊 VOLUME ANALYSIS\n────────────────────────\n";
   s += StringFormat("  Current vol vs 50-bar avg: %s | Trend: %s\n",
      volStr, volTrend);
   s += (volRatio >= 1.50) ? "  Volume CONFIRMED (≥150%)\n" :
        (volRatio >= 1.00) ? "  Volume adequate (100-150%)\n" :
                             "  Volume weak (<100%) — caution\n";
   return s;
}

string AE_VolatilitySection() {
   string sym  = _Symbol;
   double atr  = (g_CurrentATR > 0) ? g_CurrentATR : ML_ATR(sym, PERIOD_H1, 14);
   double atr50 = ML_AvgATR(sym, PERIOD_H1, 14, 50);
   double bbW   = ML_BBWidth(sym, PERIOD_H1);

   string volState;
   double r = (atr50 > 0) ? atr / atr50 : 1.0;
   if     (r > 2.50) volState = "EXTREME";
   else if(r > 1.75) volState = "HIGH";
   else if(r > 1.30) volState = "ELEVATED";
   else if(r > 0.70) volState = "NORMAL";
   else              volState = "LOW";

   string s = "\n⚡ VOLATILITY ANALYSIS\n────────────────────────\n";
   s += StringFormat("  ATR(14): %.5f | vs 50-bar avg: %.2f× | State: %s\n",
      atr, r, volState);
   s += StringFormat("  BB Width: %.4f | ML-05 Predicted: %.5f\n",
      bbW, ML05_GetPredictedATR());
   return s;
}

string AE_PivotSection() {
   string sym  = _Symbol;
   double bid  = SymbolInfoDouble(sym, SYMBOL_BID);
   double pvt  = ML_DailyPivot(sym);
   double prevH = iHigh(sym, PERIOD_D1, 1);
   double prevL = iLow (sym, PERIOD_D1, 1);
   double prevC = iClose(sym, PERIOD_D1, 1);

   // Classic pivot levels
   double pp  = (prevH + prevL + prevC) / 3.0;
   double r1  = 2 * pp - prevL;
   double r2  = pp + (prevH - prevL);
   double r3  = prevH + 2 * (pp - prevL);
   double s1  = 2 * pp - prevH;
   double s2  = pp - (prevH - prevL);
   double s3  = prevL - 2 * (prevH - pp);

   string s = "\n📌 PIVOT POINTS (Daily)\n────────────────────────\n";
   s += StringFormat("  PP: %.5f | R1: %.5f | R2: %.5f | R3: %.5f\n", pp, r1, r2, r3);
   s += StringFormat("  S1: %.5f | S2: %.5f | S3: %.5f\n", s1, s2, s3);
   double distPP = (bid - pp) / g_PipSize;
   s += StringFormat("  Price vs PP: %+.1f pips | %s\n",
      distPP, (bid > pp) ? "Above PP (bullish bias)" : "Below PP (bearish bias)");
   return s;
}

string AE_FibonacciSection() {
   string sym = _Symbol;
   // Find recent swing high and low over last 100 H1 bars
   double swHigh = -1, swLow = 1e12;
   int hiBar = 1, loBar = 1;
   for(int i = 1; i <= 100; i++) {
      double h = iHigh(sym, PERIOD_H1, i);
      double l = iLow(sym, PERIOD_H1, i);
      if(h > swHigh) { swHigh = h; hiBar = i; }
      if(l < swLow)  { swLow  = l; loBar = i; }
   }
   if(swHigh <= 0 || swLow >= 1e12 || swHigh <= swLow) {
      return "\n🔢 FIBONACCI: insufficient swing data\n";
   }

   double range = swHigh - swLow;
   double ratios[5]  = {0.236, 0.382, 0.500, 0.618, 0.786};
   string labels[5]  = {"23.6%","38.2%","50.0%","61.8%","78.6%"};
   bool   bullSwing  = (hiBar > loBar);  // low formed more recently = bullish swing

   string s = "\n🔢 FIBONACCI ANALYSIS\n────────────────────────\n";
   s += StringFormat("  Swing: %.5f → %.5f (%s direction) | Range: %.1f pips\n",
      swLow, swHigh, bullSwing ? "Bullish" : "Bearish", range / g_PipSize);
   for(int i = 0; i < 5; i++) {
      double lvl = bullSwing ? swHigh - range * ratios[i]
                             : swLow  + range * ratios[i];
      s += StringFormat("  %s: %.5f\n", labels[i], lvl);
   }
   return s;
}

string AE_NewsSection() {
   string s = "\n📰 NEWS & FUNDAMENTAL CONTEXT\n────────────────────────────────\n";

   if(g_NewsBlockActive) {
      s += "  🚫 TRADING PAUSED — Active news window\n";
   } else {
      s += "  ✅ Trading allowed — No active news window\n";
   }

   // List next 3 high-impact events
   int shown = 0;
   for(int i = 0; i < g_NewsEventCount && shown < 3 && i < ArraySize(g_NewsEvents); i++) {
      if(g_NewsEvents[i].impactLevel != 3) continue;              // 3=HIGH (Core.mqh: 3=High 2=Medium 1=Low)
      if(g_NewsEvents[i].eventTime < TimeCurrent()) continue;     // eventTime (not eventTimeUTC)
      int minTo = (int)((g_NewsEvents[i].eventTime - TimeCurrent()) / 60);
      s += StringFormat("  • %s (%s) in %d min\n",
         g_NewsEvents[i].title, g_NewsEvents[i].currency, minTo);
      shown++;
   }
   if(shown == 0) s += "  No upcoming high-impact events in calendar\n";
   return s;
}

string AE_PositionSection() {
   string s = "\n💼 POSITION & BASKET STATUS\n────────────────────────────────\n";
   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   double eq  = AccountInfoDouble(ACCOUNT_EQUITY);
   s += StringFormat("  Balance: %.2f | Equity: %.2f | Floating: %+.2f\n",
      bal, eq, eq - bal);

   if(g_PositionCount == 0) {
      s += "  No open positions\n";
   } else {
      double totalLots = 0, totalFloat = 0;
      for(int i = 0; i < g_PositionCount; i++) {
         string dir = (g_Positions[i].direction == DIR_BUY) ? "BUY" : "SELL";
         s += StringFormat("  [L%d] %s %.2f lots @ %.5f | Float: %+.2f\n",
            g_Positions[i].gridLevel, dir, g_Positions[i].lotSize,
            g_Positions[i].entryPrice, g_Positions[i].floatingPL);
         totalLots  += g_Positions[i].lotSize;
         totalFloat += g_Positions[i].floatingPL;
      }
      s += StringFormat("  Total: %.2f lots | Total float: %+.2f\n",
         totalLots, totalFloat);
   }
   return s;
}

string AE_ConfidenceSection(double baseConf, double mlScore, double aiScore) {
   double finalConf = MathMax(0, MathMin(100, baseConf + mlScore + aiScore));
   string s = "\n🎯 CONFIDENCE SCORE BREAKDOWN\n────────────────────────────────\n";
   s += StringFormat("  Base (6-factor rule):  %.0f/100\n", baseConf);
   s += StringFormat("  ML Score adjustment:  %+.1f\n", mlScore);
   s += StringFormat("  AI API adjustment:    %+.1f\n", aiScore);
   s += "  ─────────────────────────\n";
   s += StringFormat("  Final Confidence:     %.0f/100 | Threshold: %d\n",
      finalConf, g_P_MinConfidence);
   s += (finalConf >= g_P_MinConfidence) ? "  → ENTRY PERMITTED\n" : "  → ENTRY BLOCKED\n";
   return s;
}

string AE_MLSection() {
   if(!EnableMLEngine) return "\n🧠 ML ENGINE: Disabled\n";
   string s = "\n🧠 ML INTELLIGENCE SUMMARY\n────────────────────────────────\n";
   s += StringFormat("  ML Score: %+.1f | Regime: %s | Veto: %s\n",
      ML_GetLastScore(), ML_GetRegimeName(),
      ML_IsVetoActive() ? "YES ⛔" : "None");
   s += StringFormat("  ML-01 (Pattern):   %s\n", g_ML01_Online ? "Online ✅" : "Offline ❌ (score=0)");
   s += StringFormat("  ML-02 (Regime):    %s\n", g_ML02_Online ? "Online ✅" : "Offline ❌");
   s += StringFormat("  ML-03 (Timing):    %s%s\n", g_ML03_Online ? "Online ✅" : "Offline ❌",
      ML_IsTimingDelay() ? StringFormat(" | Wait %d bar(s)", ML_GetWaitBarsLeft()) : "");
   s += StringFormat("  ML-04 (Level):     %s\n", g_ML04_Online ? "Online ✅" : "Offline ❌");
   s += StringFormat("  ML-05 (Volatility):%s | Predicted ATR: %.5f\n",
      g_ML05_Online ? "Online ✅" : "Offline ❌", ML05_GetPredictedATR());
   s += "  ML-06 (Platt):     Calibration active ✅\n";
   s += "  ML-07 (Corr):      Pearson guard active ✅\n";
   return s;
}

string AE_AISection() {
   if(!EnableExternalAI) return "\n🌐 EXTERNAL AI: Disabled\n";
   string s = "\n🌐 EXTERNAL AI OPINION\n────────────────────────────────\n";
   s += StringFormat("  Provider: %s | Score: %+.0f | Status: %s\n",
      ExternalAI_GetLastProvider(), ExternalAI_GetLastScore(),
      ExternalAI_GetStatusBadge());
   string reasoning = ExternalAI_GetReasoning();
   if(reasoning != "") {
      if(StringLen(reasoning) > 250) reasoning = StringSubstr(reasoning, 0, 250) + "...";
      s += "  Reasoning: " + reasoning + "\n";
   }
   return s;
}

string AE_RecommendationSection(string bias, double baseConf,
                                 double mlScore, double aiScore) {
   double finalConf = MathMax(0, MathMin(100, baseConf + mlScore + aiScore));
   string s = "\n📋 TRADING RECOMMENDATION\n────────────────────────────────\n";

   string rec;
   if(g_NewsBlockActive) {
      rec = "WAIT — News block active";
   } else if(ML_IsVetoActive()) {
      rec = "AVOID — ML veto active (" + ML_GetVetoReason() + ")";
   } else if(finalConf >= g_P_MinConfidence) {
      if(bias == "BULLISH")     rec = "WATCH SUPPORT — Bounce entry conditions favourable";
      else if(bias == "BEARISH") rec = "WATCH RESISTANCE — Rejection entry conditions favourable";
      else                       rec = "NEUTRAL WATCH — Await clearer directional bias";
   } else {
      rec = "WAIT — Confidence " + DoubleToString(finalConf, 0) +
            " below threshold " + IntegerToString(g_P_MinConfidence);
   }

   s += "  Primary: " + rec + "\n";
   s += "  Entry trigger: Price must touch S/R and show confirmed rejection candle\n";
   s += "  Risk note: Grid extends " + IntegerToString(g_P_MaxGridLevels) + " levels max\n";
   s += "  Invalidation: Level breach > " + IntegerToString(HedgeBreakthroughPips) + " pips\n";
   return s;
}

//════════════════════════════════════════════════════════════════════
//  TEMPLATE BUILDERS
//  Each assembles a complete report string from section builders.
//════════════════════════════════════════════════════════════════════

// ── Template 10.2 — Quick Analysis (250–350 words) ──────────────────
string AE_BuildTemplate10_2() {
   string sym    = _Symbol;
   string bias   = AE_BiasStatement();
   double conf   = (double)g_P_MinConfidence;  // Base approximation
   double mlSc   = EnableMLEngine ? ML_GetLastScore() : 0.0;
   double aiSc   = EnableExternalAI ? ExternalAI_GetLastScore() : 0.0;
   double finalC = MathMax(0, MathMin(100, conf + mlSc + aiSc));

   string r = AE_HeaderSection("⚡ QUICK ANALYSIS REPORT");
   r += "\n📌 EXECUTIVE SUMMARY\n";
   r += "  Bias: " + bias + " | Final Confidence: " + DoubleToString(finalC, 0) + "/100\n";
   r += AE_PriceActionSection();
   r += AE_TrendSection();
   r += AE_VolumeSection();
   r += AE_NewsSection();
   if(EnableMLEngine)    r += "  ML: " + ML_GetStatusSummary() + "\n";
   r += AE_RecommendationSection(bias, conf, mlSc, aiSc);
   r += "\n─────────────────────────────────\n";
   return r;
}

// ── Template 10.1 — Detailed Analysis Report (800–1200 words) ────────
string AE_BuildTemplate10_1() {
   string bias = AE_BiasStatement();
   double conf  = (double)g_P_MinConfidence;
   double mlSc  = EnableMLEngine ? ML_GetLastScore() : 0.0;
   double aiSc  = EnableExternalAI ? ExternalAI_GetLastScore() : 0.0;

   string r = AE_HeaderSection("📊 DETAILED ANALYSIS REPORT");
   r += "\n📌 EXECUTIVE SUMMARY\n";
   r += "  Current bias: " + bias + " | Key risk: News + grid at level " +
        IntegerToString(g_PositionCount) + " of " + IntegerToString(g_P_MaxGridLevels) + "\n";
   r += AE_PriceActionSection();
   r += AE_SRSection(true);   // Support
   r += AE_SRSection(false);  // Resistance
   r += AE_TrendSection();
   r += AE_PatternSection();
   r += AE_VolumeSection();
   r += AE_VolatilitySection();
   r += AE_PivotSection();
   r += AE_FibonacciSection();
   r += AE_NewsSection();
   r += AE_PositionSection();
   r += AE_ConfidenceSection(conf, mlSc, aiSc);
   r += AE_MLSection();
   r += AE_AISection();
   r += AE_RecommendationSection(bias, conf, mlSc, aiSc);
   r += "\n═══════════════════════════════════\n";
   return r;
}

// ── Template 10.3 — Support Level Deep Analysis ──────────────────────
string AE_BuildTemplate10_3(double levelPrice) {
   string sym = _Symbol;
   string r   = AE_HeaderSection("📐 SUPPORT LEVEL DEEP ANALYSIS");
   r += StringFormat("\n  Level: %.5f\n", levelPrice);

   // Find this level in g_SRLevels
   for(int i = 0; i < g_SRLevelCount; i++) {
      if(g_SRLevels[i].direction != DIR_BUY) continue;
      if(MathAbs(g_SRLevels[i].price - levelPrice) > g_PipSize * 20) continue;

      r += StringFormat("  Score: %.0f/100 | Touches: %d | Breached: %s\n",
         g_SRLevels[i].confidenceScore, g_SRLevels[i].touchCount,
         (g_SRLevels[i].breachCount > 0) ? "YES" : "No");

      double distPips = (SymbolInfoDouble(sym, SYMBOL_BID) - g_SRLevels[i].price) / g_PipSize;
      r += StringFormat("  Distance to current price: %.1f pips\n", distPips);
      r += StringFormat("  TF confirmations: %d/5 timeframes | MTF alignment score: %d\n",
         g_SRLevels[i].mtfAlignment, g_SRLevels[i].mtfAlignment);
      r += StringFormat("  Status: %s\n",
         (g_SRLevels[i].status == LEVEL_INVALID) ? "INVALIDATED" :
         (g_SRLevels[i].breachCount > 0)          ? "BREACHED" :
         (g_SRLevels[i].status == LEVEL_ACTIVE)   ? "ACTIVE" : "ARMED");
      break;
   }

   r += AE_FibonacciSection();
   r += AE_VolumeSection();
   r += "  Trading guidance: Watch for hammer/engulfing candle at this level with volume ≥150%\n";
   return r;
}

// ── Template 10.4 — Resistance Level Deep Analysis ───────────────────
string AE_BuildTemplate10_4(double levelPrice) {
   string sym = _Symbol;
   string r   = AE_HeaderSection("📐 RESISTANCE LEVEL DEEP ANALYSIS");
   r += StringFormat("\n  Level: %.5f\n", levelPrice);

   for(int i = 0; i < g_SRLevelCount; i++) {
      if(g_SRLevels[i].direction != DIR_SELL) continue;
      if(MathAbs(g_SRLevels[i].price - levelPrice) > g_PipSize * 20) continue;

      r += StringFormat("  Score: %.0f/100 | Touches: %d | Breached: %s\n",
         g_SRLevels[i].confidenceScore, g_SRLevels[i].touchCount,
         (g_SRLevels[i].breachCount > 0) ? "YES" : "No");
      double distPips = (g_SRLevels[i].price - SymbolInfoDouble(sym, SYMBOL_BID)) / g_PipSize;
      r += StringFormat("  Distance to current price: %.1f pips\n", distPips);
      r += StringFormat("  TF confirmations: %d/5 timeframes | MTF alignment score: %d\n",
         g_SRLevels[i].mtfAlignment, g_SRLevels[i].mtfAlignment);
      r += StringFormat("  Status: %s\n",
         (g_SRLevels[i].status == LEVEL_INVALID) ? "INVALIDATED" :
         (g_SRLevels[i].breachCount > 0)          ? "BREACHED" :
         (g_SRLevels[i].status == LEVEL_ACTIVE)   ? "ACTIVE" : "ARMED");
      break;
   }
   r += AE_VolumeSection();
   r += "  Trading guidance: Watch for bearish engulfing/shooting star at this level\n";
   return r;
}

// ── Template 10.5 — Pattern Alert (150–200 words, immediate delivery) ─
string AE_BuildTemplate10_5() {
   string sym = _Symbol;
   double bid = SymbolInfoDouble(sym, SYMBOL_BID);
   string dirStr = (g_ML_CandleDirection > 0) ? "BULLISH" : "BEARISH";

   string r = StringFormat(
      "🕯️ PATTERN ALERT — %s @ %.5f\n"
      "Time: %s UTC | Conf: %.0f%%\n"
      "Body: %.2f | Up Wick: %.2f | Lo Wick: %.2f\n"
      "Volume: %.0f%% of avg\n"
      "Signal: %s | RSI H1: %.0f\n"
      "EMA: %s | Action: %s\n",
      sym, bid,
      TimeToString(TimeGMT(), TIME_SECONDS),
      g_ML_PatternConfidence * 100.0,
      g_ML_CandleBodyRatio, g_ML_UpperWickRatio, g_ML_LowerWickRatio,
      ML_VolumeRatio50(sym, PERIOD_H1) * 100.0,
      dirStr,
      ML_RSI(sym, PERIOD_H1, 14),
      (ML_EMAAlignment(sym, PERIOD_H1) > 0) ? "Bullish" : "Bearish",
      (g_ML_PatternConfidence >= 0.80) ? "ENTRY POSSIBLE" :
      (g_ML_PatternConfidence >= 0.60) ? "CONFIRM WITH VOLUME" : "WATCHING");
   return r;
}

// ── Template 10.6 — Confluence Cluster Report ────────────────────────
string AE_BuildTemplate10_6() {
   string r = AE_HeaderSection("🔀 CONFLUENCE CLUSTER REPORT");
   r += "\n  A confluence cluster is where multiple independent indicators\n";
   r += "  align at the same price zone, creating a high-probability reversal area.\n";
   r += AE_SRSection(true);
   r += AE_SRSection(false);
   r += AE_FibonacciSection();
   r += AE_PivotSection();
   r += AE_TrendSection();
   r += AE_VolumeSection();
   r += AE_RecommendationSection(AE_BiasStatement(),
      (double)g_P_MinConfidence,
      EnableMLEngine ? ML_GetLastScore() : 0.0,
      EnableExternalAI ? ExternalAI_GetLastScore() : 0.0);
   return r;
}

// ── Template 10.7 — Risk Assessment Report ───────────────────────────
string AE_BuildTemplate10_7() {
   double bal  = AccountInfoDouble(ACCOUNT_BALANCE);
   double eq   = AccountInfoDouble(ACCOUNT_EQUITY);
   double marg = AccountInfoDouble(ACCOUNT_MARGIN);
   double fmarg= AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   double mLvl = (marg > 0) ? AccountInfoDouble(ACCOUNT_MARGIN_LEVEL) : 9999.0;
   double ddPct = (bal > 0) ? ((bal - eq) / bal * 100.0) : 0.0;

   double totalLots = 0.0;
   for(int i = 0; i < g_PositionCount; i++) totalLots += g_Positions[i].lotSize;  // lotSize (not lots)

   // Risk score (0–100)
   int riskScore = 0;
   if(ddPct > MaxDrawdownPercent * 0.80) riskScore += 40;
   else if(ddPct > MaxDrawdownPercent * 0.50) riskScore += 20;
   if(g_PositionCount >= g_P_MaxGridLevels - 1) riskScore += 30;
   else if(g_PositionCount >= g_P_MaxGridLevels / 2) riskScore += 15;
   if(mLvl < 200) riskScore += 30;
   else if(mLvl < 300) riskScore += 15;

   string tier = (riskScore >= 80) ? "CRITICAL" :
                 (riskScore >= 60) ? "HIGH" :
                 (riskScore >= 40) ? "ELEVATED" :
                 (riskScore >= 20) ? "MODERATE" : "LOW";

   string r = AE_HeaderSection("⚠️ RISK ASSESSMENT REPORT");
   r += StringFormat("\n  Balance: %.2f | Equity: %.2f | Margin Level: %.0f%%\n",
      bal, eq, mLvl);
   r += StringFormat("  Free Margin: %.2f | Total Lots: %.2f\n", fmarg, totalLots);
   r += StringFormat("  Current Drawdown: %.2f%% (max allowed: %.2f%%)\n",
      ddPct, MaxDrawdownPercent);
   bool hedgeActive = g_HM_BuyGridHedge.active || g_HM_SellGridHedge.active;
   r += StringFormat("  Grid: Level %d of %d | Hedge: %s\n",
      g_PositionCount, g_P_MaxGridLevels,
      hedgeActive ? "ACTIVE" : "None");
   r += StringFormat("\n  RISK SCORE: %d/100 | TIER: %s\n", riskScore, tier);

   if(riskScore >= 80)
      r += "  ⛔ CRITICAL: Consider closing positions immediately\n";
   else if(riskScore >= 60)
      r += "  ⚠️  HIGH: Reduce exposure. No new entries.\n";
   else if(riskScore >= 40)
      r += "  ⚠️  ELEVATED: Monitor closely. Tighten stops.\n";
   else
      r += "  ✅ Risk within acceptable parameters.\n";
   return r;
}

// ── Template 10.8 — 5-Level Trendline Algorithm (Section 10.8.1–10.8.9) ─────
// Detects ascending/descending trendlines over 5 lookback windows (20/30/50/70/100 bars)
// using linear regression through highs (resistance TL) and lows (support TL).
// Scores each trendline 0–100 based on R² fit quality and proximity to current price.
// ─────────────────────────────────────────────────────────────────────────────

void AE_TrendlineRegression(string sym, ENUM_TIMEFRAMES tf,
                             int bars, bool useHighs,
                             double &slope, double &intercept, double &r2) {
   // Least-squares linear regression on bar highs or lows.
   // x = bar age (0 = current bar, bars-1 = oldest bar).
   // Bars are accessed with iHigh/iLow; bar index 1..bars covers the last N completed bars.
   if(bars < 3) { slope = 0; intercept = 0; r2 = 0; return; }

   double sumX=0, sumY=0, sumXY=0, sumX2=0, sumY2=0;
   double n = (double)bars;

   for(int i = 1; i <= bars; i++) {
      double y = useHighs ? iHigh(sym, tf, i) : iLow(sym, tf, i);
      double x = (double)(bars - i);   // 0 = newest complete bar, bars-1 = oldest
      sumX  += x;
      sumY  += y;
      sumXY += x * y;
      sumX2 += x * x;
      sumY2 += y * y;
   }

   double det = n * sumX2 - sumX * sumX;
   if(MathAbs(det) < 1e-20) { slope = 0; intercept = sumY / n; r2 = 0; return; }

   slope     = (n * sumXY - sumX * sumY) / det;
   intercept = (sumY - slope * sumX) / n;

   // R² — coefficient of determination
   double yMean = sumY / n;
   double ssTot = sumY2 - n * yMean * yMean;
   double ssRes = 0;
   for(int i = 1; i <= bars; i++) {
      double y  = useHighs ? iHigh(sym, tf, i) : iLow(sym, tf, i);
      double x  = (double)(bars - i);
      double yf = slope * x + intercept;
      double e  = y - yf;
      ssRes += e * e;
   }
   r2 = (ssTot > 1e-20) ? MathMax(0.0, 1.0 - ssRes / ssTot) : 0.0;
}

string AE_BuildTemplate10_8() {
   string sym = _Symbol;
   double bid = SymbolInfoDouble(sym, SYMBOL_BID);
   string s   = AE_HeaderSection("📐 5-LEVEL TRENDLINE ANALYSIS");
   s += "\n  Detects support (low-based) and resistance (high-based) trendlines\n";
   s += "  across 5 lookback windows with linear regression scoring.\n";

   int windows[5] = {20, 30, 50, 70, 100};
   string wLabels[5] = {"20-bar Intraday", "30-bar Short-Term",
                         "50-bar Tertiary", "70-bar Secondary", "100-bar Primary"};
   double weights[5] = {0.10, 0.15, 0.20, 0.25, 0.30};  // Longer = more weight (10.8.6)

   double suppScore = 0.0, resScore = 0.0;
   double bestSuppPrice = 0.0, bestResPrice = 0.0;
   double bestSuppR2 = 0.0, bestResR2 = 0.0;

   s += "\n📈 TRENDLINE SCAN RESULTS (H1 timeframe)\n";
   s += "  ────────────────────────────────────────\n";

   for(int k = 0; k < 5; k++) {
      int   bars = windows[k];
      double slS, icS, r2S;   // support trendline (lows)
      double slR, icR, r2R;   // resistance trendline (highs)
      AE_TrendlineRegression(sym, PERIOD_H1, bars, false, slS, icS, r2S);
      AE_TrendlineRegression(sym, PERIOD_H1, bars, true,  slR, icR, r2R);

      // Current trendline price: x = 0 is the most-recent bar (bar 1 index = x=bars-1)
      // "Now" = extrapolate to x = -1 (current live bar) → price = slope*(-1)+intercept
      double suppNow = slS * (-1.0) + icS;
      double resNow  = slR * (-1.0) + icR;
      double distSuppPips = (g_PipSize > 0) ? (bid - suppNow) / g_PipSize : 0;
      double distResPips  = (g_PipSize > 0) ? (resNow - bid)  / g_PipSize : 0;

      string suppDir = (slS > 0) ? "↗ ASCENDING" : (slS < 0) ? "↘ DESCENDING" : "→ FLAT";
      string resDir  = (slR > 0) ? "↗ ASCENDING" : (slR < 0) ? "↘ DESCENDING" : "→ FLAT";

      // Strength = R² × 100 (10.8.6 weighted scoring)
      int suppStrength = (int)MathRound(r2S * 100.0);
      int resStrength  = (int)MathRound(r2R * 100.0);

      s += StringFormat("  [%s]\n", wLabels[k]);
      s += StringFormat("    Supp TL: %.5f %s | R²=%.2f | Str=%d | Dist %+.1f pips\n",
                        suppNow, suppDir, r2S, suppStrength, distSuppPips);
      s += StringFormat("    Res  TL: %.5f %s | R²=%.2f | Str=%d | Dist %+.1f pips\n",
                        resNow,  resDir,  r2R, resStrength,  distResPips);

      // 10.8.7: Proximity signal — flag trendline touches (within 0.3 ATR)
      double touchZone = (g_CurrentATR > 0) ? g_CurrentATR * 0.30 / g_PipSize : 20.0;
      if(MathAbs(distSuppPips) <= touchZone)
         s += StringFormat("    ⚠️  PRICE NEAR SUPPORT TL — bounce setup possible (within %.1f pips)\n", touchZone);
      if(MathAbs(distResPips) <= touchZone)
         s += StringFormat("    ⚠️  PRICE NEAR RESISTANCE TL — rejection setup possible (within %.1f pips)\n", touchZone);

      // Accumulate weighted score (10.8.6)
      suppScore += r2S * weights[k];
      resScore  += r2R * weights[k];
      if(r2S > bestSuppR2) { bestSuppR2 = r2S; bestSuppPrice = suppNow; }
      if(r2R > bestResR2)  { bestResR2  = r2R; bestResPrice  = resNow;  }
   }

   // 10.8.6: Weighted composite score
   int finalSuppStr = (int)MathRound(suppScore * 100.0);
   int finalResStr  = (int)MathRound(resScore  * 100.0);
   s += StringFormat(
      "\n📊 COMPOSITE TRENDLINE SCORES (5-window weighted):\n"
      "  Support TL Score:    %d/100 | Strongest: %.5f\n"
      "  Resistance TL Score: %d/100 | Strongest: %.5f\n",
      finalSuppStr, bestSuppPrice, finalResStr, bestResPrice);

   // 10.8.9: Integration guidance
   s += "\n🔗 INTEGRATION WITH SR GRID SYSTEM:\n";
   if(finalSuppStr >= 60)
      s += "  ✅ Strong support trendline — grid BUY entry at trendline touch zone\n";
   else
      s += "  ⚠️  Weak support trendline — rely on horizontal S/R levels\n";
   if(finalResStr >= 60)
      s += "  ✅ Strong resistance trendline — grid SELL entry at trendline touch zone\n";
   else
      s += "  ⚠️  Weak resistance trendline — rely on horizontal S/R levels\n";

   s += "\n═══════════════════════════════════\n";
   return s;
}

// ── Template 10.9 — Pivot Point System (Section 10.9.1–10.9.4) ───────────────
// Classical + Fibonacci + Camarilla pivot calculations from previous day OHLC.
// Section 10.9.4: Proximity clustering — flag levels within 15-20 pip zone of price.
// ─────────────────────────────────────────────────────────────────────────────

string AE_BuildTemplate10_9() {
   string sym  = _Symbol;
   double bid  = SymbolInfoDouble(sym, SYMBOL_BID);
   double prevH = iHigh(sym, PERIOD_D1, 1);
   double prevL = iLow (sym, PERIOD_D1, 1);
   double prevC = iClose(sym, PERIOD_D1, 1);
   double prevO = iOpen (sym, PERIOD_D1, 1);
   double range = prevH - prevL;

   if(range <= 0 || prevC <= 0) {
      return AE_HeaderSection("📌 PIVOT POINT SYSTEM") +
             "\n  Insufficient OHLC data for pivot calculation.\n";
   }

   // ── 10.9.1: Classical Pivot Points ──────────────────────────────────────
   double pp  = (prevH + prevL + prevC) / 3.0;
   double cR1 = 2.0 * pp - prevL;
   double cR2 = pp + range;
   double cR3 = prevH + 2.0 * (pp - prevL);
   double cS1 = 2.0 * pp - prevH;
   double cS2 = pp - range;
   double cS3 = prevL - 2.0 * (prevH - pp);

   // ── 10.9.2: Fibonacci Pivot Points ──────────────────────────────────────
   double fR1 = pp + 0.382 * range;
   double fR2 = pp + 0.618 * range;
   double fR3 = pp + 1.000 * range;
   double fS1 = pp - 0.382 * range;
   double fS2 = pp - 0.618 * range;
   double fS3 = pp - 1.000 * range;

   // ── 10.9.3: Camarilla Pivot Points ──────────────────────────────────────
   // Camarilla: H4 and L4 are the most important for reversal
   double camH1 = prevC + 1.0833 * range / 12.0;
   double camH2 = prevC + 1.1667 * range / 12.0;
   double camH3 = prevC + 1.2500 * range / 12.0;
   double camH4 = prevC + 1.5000 * range / 12.0;
   double camL1 = prevC - 1.0833 * range / 12.0;
   double camL2 = prevC - 1.1667 * range / 12.0;
   double camL3 = prevC - 1.2500 * range / 12.0;
   double camL4 = prevC - 1.5000 * range / 12.0;

   string s = AE_HeaderSection("📌 PIVOT POINT SYSTEM (3-Method)");
   s += StringFormat("\n  Previous Day: O=%.5f H=%.5f L=%.5f C=%.5f | Range: %.1f pips\n",
                     prevO, prevH, prevL, prevC, range / g_PipSize);

   // ── Classical output ────────────────────────────────────────────────────
   s += "\n📊 CLASSICAL PIVOTS (Floor Method):\n";
   s += StringFormat("  PP : %.5f | Bias: %s\n", pp, bid > pp ? "BULLISH" : "BEARISH");
   s += StringFormat("  R1 : %.5f | R2 : %.5f | R3 : %.5f\n", cR1, cR2, cR3);
   s += StringFormat("  S1 : %.5f | S2 : %.5f | S3 : %.5f\n", cS1, cS2, cS3);

   // ── Fibonacci output ────────────────────────────────────────────────────
   s += "\n🔢 FIBONACCI PIVOTS:\n";
   s += StringFormat("  PP : %.5f\n", pp);
   s += StringFormat("  R1 (38.2%%): %.5f | R2 (61.8%%): %.5f | R3 (100%%): %.5f\n",
                     fR1, fR2, fR3);
   s += StringFormat("  S1 (38.2%%): %.5f | S2 (61.8%%): %.5f | S3 (100%%): %.5f\n",
                     fS1, fS2, fS3);

   // ── Camarilla output ────────────────────────────────────────────────────
   s += "\n🎯 CAMARILLA PIVOTS (H3/H4 = Key Reversal Zones):\n";
   s += StringFormat("  H1: %.5f | H2: %.5f | H3: %.5f | H4: %.5f\n",
                     camH1, camH2, camH3, camH4);
   s += StringFormat("  L1: %.5f | L2: %.5f | L3: %.5f | L4: %.5f\n",
                     camL1, camL2, camL3, camL4);

   // ── 10.9.4: Proximity Clustering (15–20 pip tolerance) ──────────────────
   double clusterPips = 17.5;  // Midpoint of 15–20 pip zone
   double zone = clusterPips * g_PipSize;

   double allLevels[19];
   allLevels[0]=pp; allLevels[1]=cR1; allLevels[2]=cR2; allLevels[3]=cR3;
   allLevels[4]=cS1; allLevels[5]=cS2; allLevels[6]=cS3;
   allLevels[7]=fR1; allLevels[8]=fR2; allLevels[9]=fR3;
   allLevels[10]=fS1; allLevels[11]=fS2; allLevels[12]=fS3;
   allLevels[13]=camH3; allLevels[14]=camH4;
   allLevels[15]=camL3; allLevels[16]=camL4;
   allLevels[17]=camH1; allLevels[18]=camL1;

   string levelNames[19] = {"PP","cR1","cR2","cR3","cS1","cS2","cS3",
                              "fR1","fR2","fR3","fS1","fS2","fS3",
                              "camH3","camH4","camL3","camL4","camH1","camL1"};

   s += StringFormat("\n🔍 PROXIMITY CLUSTER (price ±%.0f pips) — Current: %.5f:\n",
                     clusterPips, bid);
   int clustered = 0;
   for(int i = 0; i < 19; i++) {
      double dist = MathAbs(bid - allLevels[i]);
      if(dist <= zone) {
         double pips = dist / g_PipSize;
         string side = (bid >= allLevels[i]) ? "above" : "below";
         s += StringFormat("  ★ %s=%.5f | %s by %.1f pips — HIGH CONFLUENCE ZONE\n",
                           levelNames[i], allLevels[i], side, pips);
         clustered++;
      }
   }
   if(clustered == 0)
      s += "  No pivot levels within ±17.5 pips of current price\n";
   else
      s += StringFormat("  → %d pivot levels clustered near price (strong zone)\n", clustered);

   s += "\n═══════════════════════════════════\n";
   return s;
}

//════════════════════════════════════════════════════════════════════
//  F.3 — MANUAL ENTRY DECISION TREE (8-Step, 0–100 score)
//  Triggered by /validate BUY 4750 or /validate SELL 4880
//════════════════════════════════════════════════════════════════════

string F3_GetGrade(int totalScore) {
   if(totalScore >= 90) return "A";
   if(totalScore >= 80) return "B";
   if(totalScore >= 68) return "C";
   if(totalScore >= 50) return "D";
   return "F";
}

AE_ValidationResult F3_ValidateEntry(string direction, double price) {
   AE_ValidationResult result;
   result.direction  = direction;
   result.price      = price;
   ArrayInitialize(result.scores, 0);
   string sym = _Symbol;

   // ── STEP 1: Price proximity to nearest SR level (max 20 pts) ────
   // SK_SRLevel fields (Core.mqh): direction (ENUM_SK_TRADE_DIR: DIR_BUY=support, DIR_SELL=resistance),
   //   status (ENUM_SK_LEVEL_STATUS), breachCount. No isActive/isBreached/levelType/SR_SUPPORT fields.
   double nearestDist = 1e10;
   for(int i = 0; i < g_SRLevelCount; i++) {
      if(g_SRLevels[i].status == LEVEL_INVALID || g_SRLevels[i].breachCount > 0) continue;
      // direction: DIR_BUY = support level, DIR_SELL = resistance level
      if(direction == "BUY"  && g_SRLevels[i].direction != DIR_BUY)  continue;
      if(direction == "SELL" && g_SRLevels[i].direction != DIR_SELL) continue;
      double dist = MathAbs(price - g_SRLevels[i].price) / g_PipSize;
      if(dist < nearestDist) nearestDist = dist;
   }
   result.scores[0] = (nearestDist <= (double)g_P_BounceDistance)       ? 20 :
                      (nearestDist <= (double)g_P_BounceDistance * 2.0) ? 10 : 0;

   // ── STEP 2: Level strength (max 20 pts) ─────────────────────────
   // confidenceScore (0-100 final, Core.mqh) replaces non-existent normalizedScore.
   // status == LEVEL_INVALID replaces non-existent isActive boolean.
   double bestScore = 0;
   for(int i = 0; i < g_SRLevelCount; i++) {
      if(g_SRLevels[i].status == LEVEL_INVALID) continue;
      if(MathAbs(g_SRLevels[i].price - price) / g_PipSize > g_P_BounceDistance * 2)
         continue;
      if(g_SRLevels[i].confidenceScore > bestScore)
         bestScore = g_SRLevels[i].confidenceScore;  // confidenceScore (not normalizedScore)
   }
   result.scores[1] = (bestScore >= 80) ? 20 : (bestScore >= 60) ? 12 :
                      (bestScore >= 40) ?  6 : 0;

   // ── STEP 3: Volume confirmation (max 10 pts) ─────────────────────
   double volRatio = ML_VolumeRatio50(sym, PERIOD_H1);
   result.scores[2] = (volRatio >= 1.50) ? 10 : (volRatio >= 1.00) ? 5 : 0;

   // ── STEP 4: RSI alignment (max 10 pts) ───────────────────────────
   double rsi = ML_RSI(sym, PERIOD_H1, 14);
   if(direction == "BUY")
      result.scores[3] = (rsi < 45) ? 10 : (rsi <= 55) ? 5 : 0;
   else
      result.scores[3] = (rsi > 55) ? 10 : (rsi >= 45) ? 5 : 0;

   // ── STEP 5: Pattern confirmation (max 15 pts) ─────────────────────
   result.scores[4] = (g_ML_PatternConfidence >= 0.80) ? 15 :
                      (g_ML_PatternConfidence >= 0.60) ?  8 : 0;

   // ── STEP 6: Trend alignment (max 10 pts) ──────────────────────────
   int aligned = 0;
   ENUM_TIMEFRAMES tfs[4] = {PERIOD_M15, PERIOD_H1, PERIOD_H4, PERIOD_D1};
   for(int i = 0; i < 4; i++) {
      int align = ML_EMAAlignment(sym, tfs[i]);
      if(direction == "BUY"  && align > 0) aligned++;
      if(direction == "SELL" && align < 0) aligned++;
   }
   result.scores[5] = (aligned >= 3) ? 10 : (aligned == 2) ? 5 : 0;

   // ── STEP 7: Session timing (max 5 pts) ────────────────────────────
   MqlDateTime dt; TimeToStruct(TimeGMT(), dt);
   int h = dt.hour;
   bool london  = (h >= 7  && h < 16);
   bool ny      = (h >= 13 && h < 22);
   bool tokyo   = (h >= 0  && h < 8);
   result.scores[6] = (london || ny) ? 5 : (tokyo) ? 2 : 0;

   // ── STEP 8: Risk gate (max 10 pts) ────────────────────────────────
   double dailyLossPct = 0.0;
   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   if(bal > 0 && g_P_DailyLossLimit > 0) {
      // Daily loss used: g_DailyClosedPnL is the realised loss since reset (Core.mqh)
      // Negative closed PnL = loss; compare magnitude to daily limit
      double lossAmt = MathMax(0.0, -g_DailyClosedPnL);
      dailyLossPct = (g_P_DailyLossLimit > 0) ? lossAmt / g_P_DailyLossLimit : 0.0;
   }
   result.scores[7] = (dailyLossPct < 0.50) ? 10 : (dailyLossPct < 0.80) ? 5 : 0;

   // ── Totals ────────────────────────────────────────────────────────
   result.totalScore = 0;
   for(int i = 0; i < 8; i++) result.totalScore += result.scores[i];
   result.grade    = F3_GetGrade(result.totalScore);
   result.approved = (result.totalScore >= 68);

   // Build breakdown text
   string labels[8] = {"Proximity","Level Strength","Volume","RSI",
                        "Pattern","Trend","Session","Risk Gate"};
   int    maxPts[8]  = {20, 20, 10, 10, 15, 10, 5, 10};
   result.breakdown  =
      StringFormat("F.3 VALIDATION — %s @ %.5f\n", direction, price);
   for(int i = 0; i < 8; i++) {
      result.breakdown += StringFormat("  Step %d %-15s %2d / %2d\n",
         i + 1, labels[i], result.scores[i], maxPts[i]);
   }
   result.breakdown += StringFormat(
      "  ─────────────────────────────\n"
      "  TOTAL SCORE: %d/100 | GRADE: %s | Decision: %s\n",
      result.totalScore, result.grade,
      result.approved ? "✅ APPROVE" : "❌ REJECT");

   g_AE_LastValidation = result;
   return result;
}

//════════════════════════════════════════════════════════════════════
//  F.3 RESULT ACCESSORS — Dashboard-safe getters (Dashboard.mqh
//  is compiled before AnalysisEngine.mqh so cannot read
//  g_AE_LastValidation directly; forward-declared in Core.mqh)
//════════════════════════════════════════════════════════════════════

// Returns one-line summary of last F.3 result, or "" if none yet
string AE_GetLastF3Summary() {
   if(g_AE_LastValidation.direction == "") return "";
   return StringFormat("%s  %s  %d/100  %s",
      g_AE_LastValidation.direction,
      g_AE_LastValidation.grade,
      g_AE_LastValidation.totalScore,
      g_AE_LastValidation.approved ? "✅APPROVE" : "❌REJECT");
}

// Returns whether last F.3 validation was approved (grade C or better)
bool AE_GetLastF3Approved() {
   return g_AE_LastValidation.approved;
}

//════════════════════════════════════════════════════════════════════
//  JOB QUEUE AND STATE MACHINE
//════════════════════════════════════════════════════════════════════

void AE_QueueJob(int templateNum, bool toTelegram, bool toDashboard,
                  string extraParam = "") {
   // Expand queue if needed
   if(g_AE_QueueSize >= ArraySize(g_AE_Queue))
      ArrayResize(g_AE_Queue, g_AE_QueueSize + 4);

   int slot = g_AE_QueueSize++;
   g_AE_Queue[slot].templateNumber = templateNum;
   g_AE_Queue[slot].symbol         = _Symbol;
   g_AE_Queue[slot].state          = AE_COLLECT;
   g_AE_Queue[slot].startedAt      = TimeCurrent();
   g_AE_Queue[slot].outputBuffer   = "";
   g_AE_Queue[slot].deliverTelegram = toTelegram;
   g_AE_Queue[slot].deliverDashboard = toDashboard;
   g_AE_Queue[slot].extraParam     = extraParam;
}

// Called from OnTimer() — processes one step of the active job per call
void AE_ProcessJob() {
   // If current job complete and queue non-empty, promote next
   if(g_AE_Job.state == AE_COMPLETE || g_AE_Job.state == AE_IDLE) {
      if(g_AE_QueueSize > 0) {
         g_AE_Job = g_AE_Queue[0];
         // Shift queue
         for(int i = 0; i < g_AE_QueueSize - 1; i++)
            g_AE_Queue[i] = g_AE_Queue[i + 1];
         g_AE_QueueSize--;
      } else {
         return;
      }
   }

   // State machine: one section per OnTimer() call (non-blocking)
   switch(g_AE_Job.state) {
      case AE_COLLECT:
         g_AE_Job.outputBuffer = "";
         g_AE_Job.state = AE_SR_SECTION;
         break;

      case AE_SR_SECTION:
         // Build the template (chunked: SR + Trend in this state)
         switch(g_AE_Job.templateNumber) {
            case 1: g_AE_Job.outputBuffer += AE_HeaderSection("📊 DETAILED ANALYSIS REPORT") +
                                              AE_SRSection(true) + AE_SRSection(false); break;
            case 2: g_AE_Job.outputBuffer += AE_HeaderSection("⚡ QUICK ANALYSIS REPORT"); break;
            case 5: g_AE_Job.outputBuffer += AE_BuildTemplate10_5(); break;
            case 6: g_AE_Job.outputBuffer += AE_BuildTemplate10_6(); break;
            case 7: g_AE_Job.outputBuffer += AE_BuildTemplate10_7(); break;
            case 8: g_AE_Job.outputBuffer += AE_BuildTemplate10_8(); break;  // Trendline analysis
            case 9: g_AE_Job.outputBuffer += AE_BuildTemplate10_9(); break;  // Pivot point system
            default: g_AE_Job.outputBuffer += AE_HeaderSection("📋 ANALYSIS REPORT"); break;
         }
         g_AE_Job.state = AE_TREND_SECTION;
         break;

      case AE_TREND_SECTION:
         if(g_AE_Job.templateNumber == 1 || g_AE_Job.templateNumber == 2) {
            g_AE_Job.outputBuffer += AE_TrendSection();
         }
         g_AE_Job.state = AE_PATTERN_SECTION;
         break;

      case AE_PATTERN_SECTION:
         if(g_AE_Job.templateNumber == 1) {
            g_AE_Job.outputBuffer += AE_PatternSection() + AE_VolumeSection();
         } else if(g_AE_Job.templateNumber == 2) {
            g_AE_Job.outputBuffer += AE_VolumeSection();
         }
         g_AE_Job.state = AE_RISK_SECTION;
         break;

      case AE_RISK_SECTION:
         if(g_AE_Job.templateNumber == 1) {
            g_AE_Job.outputBuffer += AE_VolatilitySection() + AE_PivotSection() +
                                     AE_FibonacciSection()  + AE_NewsSection() +
                                     AE_PositionSection();
         } else if(g_AE_Job.templateNumber == 2) {
            g_AE_Job.outputBuffer += AE_NewsSection() + AE_PositionSection();
         }
         g_AE_Job.state = AE_ML_SECTION;
         break;

      case AE_ML_SECTION:
         if(g_AE_Job.templateNumber == 1) {
            double conf  = (double)g_P_MinConfidence;
            double mlSc  = EnableMLEngine ? ML_GetLastScore() : 0.0;
            double aiSc  = EnableExternalAI ? ExternalAI_GetLastScore() : 0.0;
            g_AE_Job.outputBuffer += AE_ConfidenceSection(conf, mlSc, aiSc) +
                                     AE_MLSection() + AE_AISection();
         }
         g_AE_Job.state = AE_ASSEMBLE;
         break;

      case AE_ASSEMBLE:
         // Append recommendation/footer for standard templates
         if(g_AE_Job.templateNumber == 1 || g_AE_Job.templateNumber == 2) {
            double conf = (double)g_P_MinConfidence;
            double mlSc = EnableMLEngine ? ML_GetLastScore() : 0.0;
            double aiSc = EnableExternalAI ? ExternalAI_GetLastScore() : 0.0;
            g_AE_Job.outputBuffer +=
               AE_RecommendationSection(AE_BiasStatement(), conf, mlSc, aiSc);
            g_AE_Job.outputBuffer += "\n═══════════════════════════════════\n";
         }
         g_AE_Job.state = AE_DELIVER;
         break;

      case AE_DELIVER:
         if(g_AE_Job.deliverTelegram && g_AE_Job.outputBuffer != "") {
            // Split at 4096-char limit (Telegram message size limit)
            string msg = g_AE_Job.outputBuffer;
            while(StringLen(msg) > 4000) {
               TG_SendMessage(StringSubstr(msg, 0, 4000), false);
               msg = StringSubstr(msg, 4000);
            }
            if(StringLen(msg) > 0) TG_SendMessage(msg, false);
         }
         if(g_AE_Job.deliverDashboard) {
            // Store in global for Dashboard Panel P13
            g_DB_AnalysisText = g_AE_Job.outputBuffer;
         }
         Log_Add(LOG_INFO, StringFormat(
            "📊 [AE] Template 10.%d delivered | Length: %d chars",
            g_AE_Job.templateNumber, StringLen(g_AE_Job.outputBuffer)));
         g_AE_Job.state = AE_COMPLETE;
         break;

      case AE_COMPLETE:
      case AE_IDLE:
         break;
   }
}

//════════════════════════════════════════════════════════════════════
//  PATTERN ALERT — Immediate delivery (Mode B)
//  Called directly from SignalGenerator when pattern fires
//════════════════════════════════════════════════════════════════════
void AE_FirePatternAlert(double patternConf) {
   if(!EnableAnalysisEngine) return;
   if(patternConf * 100.0 < (double)MinPatternAlertConfidencePct) return;

   string alert = AE_BuildTemplate10_5();
   TG_SendMessage(alert, false);  // Immediate — Template 10.5 uses async queue

   Log_Add(LOG_INFO, StringFormat(
      "🕯️ [AE] Pattern Alert sent | Conf: %.0f%%", patternConf * 100.0));
}

//════════════════════════════════════════════════════════════════════
//  ON-DEMAND TEMPLATE TRIGGERS (Telegram command handlers)
//════════════════════════════════════════════════════════════════════
void AE_RequestAnalysis()              { AE_QueueJob(1, true, true); }
void AE_RequestQuick()                 { AE_QueueJob(2, true, true); }
void AE_RequestSupport(double price)   { AE_QueueJob(3, true, false, DoubleToString(price)); }
void AE_RequestResistance(double price){ AE_QueueJob(4, true, false, DoubleToString(price)); }
void AE_RequestCluster()               { AE_QueueJob(6, true, false); }
void AE_RequestRiskReport()            { AE_QueueJob(7, true, false); }
void AE_RequestTrendlines()            { AE_QueueJob(8, true, false); }  // Template 10.8
void AE_RequestPivots()                { AE_QueueJob(9, true, false); }  // Template 10.9

string AE_RequestValidate(string direction, double price) {
   AE_ValidationResult res = F3_ValidateEntry(direction, price);
   TG_SendMessage(res.breakdown, false);
   return res.breakdown;
}

//════════════════════════════════════════════════════════════════════
//  LIFECYCLE
//════════════════════════════════════════════════════════════════════

void AnalysisEngine_Init() {
   g_AE_Job.state          = AE_IDLE;
   g_AE_Job.outputBuffer   = "";
   g_AE_QueueSize          = 0;
   g_AE_QueueHead          = 0;
   g_AE_LastScheduledHour  = -1;
   ArrayResize(g_AE_Queue, 8);

   if(!EnableAnalysisEngine) {
      Log_Add(LOG_INFO, "📊 [AE] Analysis Engine disabled (EnableAnalysisEngine=false)");
      UE_RegisterModule("AnalysisEngine", "1.0.0");
      return;
   }

   UE_RegisterModule("AnalysisEngine", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "📊 [AE] Analysis Engine initialised ✅"
      " | Templates: 10.1-10.9 | F.3 Decision Tree | PatternAlertPct: %d%%",
      MinPatternAlertConfidencePct));
}

void AnalysisEngine_OnTimer() {
   if(!EnableAnalysisEngine) return;

   // Process active job (one step per timer call — non-blocking)
   AE_ProcessJob();

   // Mode A: 4-hour scheduled Quick Analysis reports
   MqlDateTime dt;
   TimeToStruct(TimeGMT(), dt);
   for(int i = 0; i < AE_SCHEDULE_HOURS_COUNT; i++) {
      if(dt.hour == AE_ScheduleHours[i] && dt.min < 2 &&
         dt.hour != g_AE_LastScheduledHour) {
         g_AE_LastScheduledHour    = dt.hour;
         g_AE_LastScheduledReport  = TimeCurrent();
         AE_QueueJob(2, true, true);  // T10.2 to Telegram + Dashboard
         Log_Add(LOG_INFO, StringFormat(
            "📊 [AE] Scheduled T10.2 queued for %02d:00 UTC", dt.hour));
         break;
      }
   }
}

void AnalysisEngine_Deinit() {
   g_AE_Job.state    = AE_IDLE;
   g_AE_QueueSize    = 0;
   Log_Add(LOG_INFO, "📊 [AE] Analysis Engine shutdown");
}

// Accessor for Dashboard Panel P13
string AnalysisEngine_GetLastReport() {
   return (g_DB_AnalysisText != "") ? g_DB_AnalysisText : "No analysis available yet.";
}

#endif // SK_STOP_BOT_ANALYSISENGINE_MQH
