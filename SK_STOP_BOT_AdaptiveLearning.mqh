//+------------------------------------------------------------------+
//|  SK_STOP_BOT_AdaptiveLearning.mqh                               |
//|  🧠 Adaptive Learning Engine G3.04 / G3.05 / G3.06             |
//|  Sprint 8B | Build 20260506                                     |
//|                                                                  |
//|  G3.04: Adaptive Take Profit (±1–2 pips/cycle, bounds 8–30)    |
//|  G3.05: Adaptive Grid Spacing (weekly PF + real-time ATR)      |
//|  G3.06: Adaptive Confidence Threshold (±5 pts/cycle, 60–90)    |
//|                                                                  |
//|  Safeguard-01: 7-day observation window (no double-changes)     |
//|  Safeguard-02: Rollback snapshot (all 4 parameters)            |
//|  Safeguard-03: Auto-revert on performance deterioration         |
//|  Safeguard-04: 2× max drift from user-configured baseline      |
//|  Safeguard-05: Per-symbol state isolation (adaptive_state_SYM) |
//|  Safeguard-06: 4-state machine LEARNING→ADAPTING→MONITORING    |
//|                                                                  |
//|  State persisted to: adaptive_state_{SYMBOL}.json              |
//|  B7 params: EnableAdaptiveLearning, AdaptiveReviewDays, etc.   |
//|  B7-EXT params: TP_ADAPTIVE_MIN/MAX, GRID_ADAPTIVE_MIN/MAX,    |
//|                 RevertWinRateDropPct, RevertPFDropRatio         |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_ADAPTIVELEARNING_MQH
#define SK_STOP_BOT_ADAPTIVELEARNING_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_ExitEngine.mqh"

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define AL_TRADE_HIST_MAX     200    // Ring buffer for weekly trade tracking
#define AL_OBS_DAYS           7     // Observation window in days (= one review cycle)
#define AL_MIN_TRADES_SHARPE  5     // Min trades before Sharpe is valid
#define AL_SHARPE_MIN         0.80  // Sharpe threshold to permit lot scale-up
#define AL_FBR_WINDOW_SEC     7200  // 2-hour window for false breakout detection
#define AL_FBR_ADV_PIPS       10    // Pips adverse in 2h = false breakout
#define AL_CONF_FLOOR         60    // Absolute minimum confidence threshold
#define AL_CONF_CEIL          90    // Absolute maximum confidence threshold
#define AL_MAX_LOT_DRIFT      2.0   // Lot size max drift multiplier (2× baseline)
#define AL_MIN_LOT_DRIFT      0.5   // Lot size min drift multiplier (0.5× baseline)

//════════════════════════════════════════════════════════════════════
//  TRADE HISTORY RING BUFFER
//  Tracks recent closed trades for weekly metric calculation.
//════════════════════════════════════════════════════════════════════

struct AL_TradeEntry {
   ulong    ticket;
   bool     isWin;
   double   netPnL;
   double   pips;          // Signed: + = favorable direction
   double   lots;
   ENUM_SK_TRADE_DIR dir;
   double   entryPrice;
   double   exitPrice;
   datetime openTime;
   datetime closeTime;
};

AL_TradeEntry g_AL_TradeHist[AL_TRADE_HIST_MAX];
int           g_AL_TradeHead  = 0;   // Next write position (ring)
int           g_AL_TradeCount = 0;   // Total entries in buffer

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════

// Baseline values — captured at OnInit(), never modified by adaptive engine
double   g_AL_BaseLotSize       = 0.05;
int      g_AL_BaseGridSpacing   = 10;
int      g_AL_BaseTakeProfit    = 10;
int      g_AL_BaseConfidence    = 70;

// Runtime adaptive values (written to g_P_* after each adjustment)
int      g_AL_WeeklyGridBase    = 10;   // After G3.01/G3.05 weekly adjustment
int      g_AL_EffectiveSpacing  = 10;   // After ATR overlay reconciliation
int      g_AL_CooldownTP        = 0;    // Days remaining before G3.04 can fire again
int      g_AL_SignalCountWeek   = 0;    // SR-touch signals evaluated this week
double   g_AL_LastCycleWinRate  = 0.0; // Win rate from previous review cycle

// Review cycle timing
datetime g_AL_LastReviewTime    = 0;
datetime g_AL_ObsEndTime        = 0;
datetime g_AL_ResetCooldownEnd  = 0;

// Snapshot (rollback)
SK_AdaptiveSnapshot g_AL_Snapshot;

// Persisted snapshot for JSON load
bool     g_AL_SnapshotValid     = false;

//════════════════════════════════════════════════════════════════════
//  STATE FILE PATH (Safeguard-05: per-symbol isolation)
//════════════════════════════════════════════════════════════════════
string AL_GetStateFile() {
   if(AdaptiveGlobalOverride)
      return "adaptive_state_GLOBAL.json";
   // Strip broker suffix from symbol
   string sym = _Symbol;
   StringReplace(sym, ".", "_");
   StringReplace(sym, "-", "_");
   return "adaptive_state_" + sym + ".json";
}

//════════════════════════════════════════════════════════════════════
//  SIMPLE JSON SERIALIZER / PARSER
//  Same helper pattern used in NewsCalendar — pure MQL5 string ops.
//════════════════════════════════════════════════════════════════════

string AL_JsonStr(string key, string val) {
   return "\"" + key + "\":\"" + val + "\"";
}
string AL_JsonNum(string key, double val, int digits = 4) {
   return "\"" + key + "\":" + DoubleToString(val, digits);
}
string AL_JsonInt(string key, int val) {
   return "\"" + key + "\":" + IntegerToString(val);
}
string AL_JsonBool(string key, bool val) {
   return "\"" + key + "\":" + (val ? "true" : "false");
}

// Extract double from JSON key
double AL_ParseDouble(string json, string key, double def = 0) {
   string search = "\"" + key + "\":";
   int pos = StringFind(json, search);
   if(pos < 0) return def;
   int start = pos + StringLen(search);
   int end   = start;
   while(end < StringLen(json)) {
      ushort ch = StringGetCharacter(json, end);
      if(ch == ',' || ch == '}' || ch == '\n') break;
      end++;
   }
   return StringToDouble(StringSubstr(json, start, end - start));
}

// Extract int from JSON key
int AL_ParseInt(string json, string key, int def = 0) {
   return (int)AL_ParseDouble(json, key, (double)def);
}

// Extract quoted string from JSON key
string AL_ParseStr(string json, string key, string def = "") {
   string search = "\"" + key + "\":\"";
   int pos = StringFind(json, search);
   if(pos < 0) return def;
   int start = pos + StringLen(search);
   int end   = StringFind(json, "\"", start);
   if(end < 0) return def;
   return StringSubstr(json, start, end - start);
}

//════════════════════════════════════════════════════════════════════
//  STATE PERSISTENCE — Save / Load adaptive_state_{SYM}.json
//════════════════════════════════════════════════════════════════════

string AL_BuildStateJSON() {
   string j = "{\n";
   j += "  " + AL_JsonStr("symbol",               _Symbol)                   + ",\n";
   j += "  " + AL_JsonStr("stateMachineState",     EnumToString(g_AdpState)) + ",\n";
   j += "  " + AL_JsonNum("currentLotSize",        g_P_LotSize, 3)           + ",\n";
   j += "  " + AL_JsonInt("currentGridSpacing",    g_P_GridSpacing)           + ",\n";
   j += "  " + AL_JsonInt("currentTakeProfit",     g_P_TakeProfit)            + ",\n";
   j += "  " + AL_JsonInt("currentConfidence",     g_P_MinConfidence)         + ",\n";
   j += "  " + AL_JsonNum("baselineLotSize",       g_AL_BaseLotSize, 3)      + ",\n";
   j += "  " + AL_JsonInt("baselineGridSpacing",   g_AL_BaseGridSpacing)     + ",\n";
   j += "  " + AL_JsonInt("baselineTakeProfit",    g_AL_BaseTakeProfit)      + ",\n";
   j += "  " + AL_JsonInt("baselineConfidence",    g_AL_BaseConfidence)      + ",\n";
   j += "  " + AL_JsonInt("weeklyAdaptiveGridBase",g_AL_WeeklyGridBase)      + ",\n";
   j += "  " + AL_JsonInt("effectiveGridSpacing",  g_AL_EffectiveSpacing)    + ",\n";
   j += "  " + AL_JsonInt("adaptiveCooldownDaysTP",g_AL_CooldownTP)          + ",\n";
   j += "  " + AL_JsonNum("lastCycleWinRate",      g_AL_LastCycleWinRate, 3) + ",\n";
   j += "  " + AL_JsonNum("lastReviewTime",        (double)g_AL_LastReviewTime, 0) + ",\n";
   j += "  " + AL_JsonNum("obsEndTime",            (double)g_AL_ObsEndTime, 0) + ",\n";
   // Snapshot sub-object
   j += "  \"snapshot\":{\n";
   j += "    " + AL_JsonNum("snapshotTime",  (double)g_AL_Snapshot.snapshotTime, 0) + ",\n";
   j += "    " + AL_JsonNum("preLotSize",    g_AL_Snapshot.preLotSize, 3)           + ",\n";
   j += "    " + AL_JsonInt("preGrid",       g_AL_Snapshot.preGridSpacing)          + ",\n";
   j += "    " + AL_JsonInt("preTP",         g_AL_Snapshot.preTakeProfit)           + ",\n";
   j += "    " + AL_JsonInt("preConf",       g_AL_Snapshot.preConfidenceThreshold)  + ",\n";
   j += "    " + AL_JsonNum("preWinRate",    g_AL_Snapshot.weekWinRate, 3)          + ",\n";
   j += "    " + AL_JsonNum("prePF",         g_AL_Snapshot.weekProfitFactor, 3)     + ",\n";
   j += "    " + AL_JsonInt("preTrades",     g_AL_Snapshot.weekTrades)              + ",\n";
   j += "    " + AL_JsonStr("reason",        g_AL_Snapshot.changeReason)            + "\n";
   j += "  }\n";
   j += "}";
   return j;
}

void AdaptiveLearning_Save() {
   if(!g_Toggle_Adaptive) return;  // g_Toggle_Adaptive = runtime ON/OFF
   string filename = AL_GetStateFile();
   int fh = FileOpen(filename, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) {
      Log_Add(LOG_ERROR, "🧠 [AL] Cannot write state file: " + filename);
      return;
   }
   FileWriteString(fh, AL_BuildStateJSON());
   FileClose(fh);
   Log_Add(LOG_DEBUG, "🧠 [AL] State saved: " + filename);
}

void AL_ParseLoadedState(string json) {
   // Restore effective params
   g_P_LotSize       = AL_ParseDouble(json, "currentLotSize",     g_P_LotSize);
   g_P_GridSpacing   = AL_ParseInt   (json, "currentGridSpacing", g_P_GridSpacing);
   g_P_TakeProfit    = AL_ParseInt   (json, "currentTakeProfit",  g_P_TakeProfit);
   g_P_MinConfidence = AL_ParseInt   (json, "currentConfidence",  g_P_MinConfidence);

   g_AL_BaseLotSize      = AL_ParseDouble(json, "baselineLotSize",     g_AL_BaseLotSize);
   g_AL_BaseGridSpacing  = AL_ParseInt   (json, "baselineGridSpacing", g_AL_BaseGridSpacing);
   g_AL_BaseTakeProfit   = AL_ParseInt   (json, "baselineTakeProfit",  g_AL_BaseTakeProfit);
   g_AL_BaseConfidence   = AL_ParseInt   (json, "baselineConfidence",  g_AL_BaseConfidence);
   g_AL_WeeklyGridBase   = AL_ParseInt   (json, "weeklyAdaptiveGridBase", g_AL_WeeklyGridBase);
   g_AL_EffectiveSpacing = AL_ParseInt   (json, "effectiveGridSpacing",   g_AL_EffectiveSpacing);
   g_AL_CooldownTP       = AL_ParseInt   (json, "adaptiveCooldownDaysTP", g_AL_CooldownTP);
   g_AL_LastCycleWinRate = AL_ParseDouble(json, "lastCycleWinRate",     g_AL_LastCycleWinRate);
   g_AL_LastReviewTime   = (datetime)AL_ParseDouble(json, "lastReviewTime", 0);
   g_AL_ObsEndTime       = (datetime)AL_ParseDouble(json, "obsEndTime",     0);

   // Parse state machine state string
   string stateStr = AL_ParseStr(json, "stateMachineState", "ADP_LEARNING");
   if(stateStr == "ADP_ADAPTING")   g_AdpState = ADP_ADAPTING;
   else if(stateStr == "ADP_MONITORING") g_AdpState = ADP_MONITORING;
   else if(stateStr == "ADP_RESET") g_AdpState = ADP_RESET;
   else                             g_AdpState = ADP_LEARNING;

   // Parse snapshot
   int snipPos = StringFind(json, "\"snapshot\"");
   if(snipPos >= 0) {
      string snipJson = StringSubstr(json, snipPos);
      g_AL_Snapshot.snapshotTime           = (datetime)AL_ParseDouble(snipJson, "snapshotTime", 0);
      g_AL_Snapshot.preLotSize             = AL_ParseDouble(snipJson, "preLotSize",  g_AL_BaseLotSize);
      g_AL_Snapshot.preGridSpacing         = AL_ParseInt   (snipJson, "preGrid",     g_AL_BaseGridSpacing);
      g_AL_Snapshot.preTakeProfit          = AL_ParseInt   (snipJson, "preTP",       g_AL_BaseTakeProfit);
      g_AL_Snapshot.preConfidenceThreshold = AL_ParseInt   (snipJson, "preConf",     g_AL_BaseConfidence);
      g_AL_Snapshot.weekWinRate            = AL_ParseDouble(snipJson, "preWinRate",  0);
      g_AL_Snapshot.weekProfitFactor       = AL_ParseDouble(snipJson, "prePF",       1.0);
      g_AL_Snapshot.weekTrades             = AL_ParseInt   (snipJson, "preTrades",   0);
      g_AL_Snapshot.changeReason           = AL_ParseStr   (snipJson, "reason",      "");
      g_AL_SnapshotValid = (g_AL_Snapshot.snapshotTime > 0);
   }
}

void AL_Load() {
   string filename = AL_GetStateFile();
   int fh = FileOpen(filename, FILE_READ | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) {
      Log_Add(LOG_INFO, "🧠 [AL] No state file — starting fresh: " + filename);
      return;
   }
   string json = "";
   while(!FileIsEnding(fh)) json += FileReadString(fh);
   FileClose(fh);

   if(StringLen(json) > 10) {
      AL_ParseLoadedState(json);
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [AL] State restored | State: %s | Lot: %.3f | Grid: %d"
         " | TP: %d | Conf: %d",
         EnumToString(g_AdpState), g_P_LotSize, g_P_GridSpacing,
         g_P_TakeProfit, g_P_MinConfidence));
   }
}

//════════════════════════════════════════════════════════════════════
//  SAFEGUARD-02: ROLLBACK SNAPSHOT
//  Capture state BEFORE any adaptive change is applied.
//════════════════════════════════════════════════════════════════════

void AL_CaptureSnapshot(string reason, double winRate, double pf, int trades) {
   g_AL_Snapshot.snapshotTime           = TimeCurrent();
   g_AL_Snapshot.preLotSize             = g_P_LotSize;
   g_AL_Snapshot.preGridSpacing         = g_P_GridSpacing;
   g_AL_Snapshot.preTakeProfit          = g_P_TakeProfit;
   g_AL_Snapshot.preConfidenceThreshold = g_P_MinConfidence;
   g_AL_Snapshot.preBreakevenPercent    = g_P_BreakevenReversalPct;
   g_AL_Snapshot.preRiskScale           = g_P_RiskScale;
   g_AL_Snapshot.weekWinRate            = winRate;
   g_AL_Snapshot.weekProfitFactor       = pf;
   g_AL_Snapshot.weekTrades             = trades;
   g_AL_Snapshot.changeReason           = reason;
   g_AL_SnapshotValid                   = true;
   Log_Add(LOG_INFO, "🧠 [AL] Snapshot captured before: " + reason);
}

//════════════════════════════════════════════════════════════════════
//  SAFEGUARD-04: DRIFT LIMITS — enforce 2× cap from baseline
//════════════════════════════════════════════════════════════════════

void AL_EnforceDriftLimits() {
   // Lot size
   g_P_LotSize = MathMin(g_P_LotSize, g_AL_BaseLotSize * AL_MAX_LOT_DRIFT);
   g_P_LotSize = MathMax(g_P_LotSize,
                 MathMax(g_AL_BaseLotSize * AL_MIN_LOT_DRIFT,
                         SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN)));
   g_P_LotSize = NormalizeDouble(g_P_LotSize, 2);

   // Grid spacing: 2× baseline, capped at GRID_ADAPTIVE_MAX, min 5
   g_P_GridSpacing = (int)MathMin(g_P_GridSpacing,
                     MathMin(g_AL_BaseGridSpacing * 2, GRID_ADAPTIVE_MAX));
   g_P_GridSpacing = MathMax(g_P_GridSpacing, GRID_ADAPTIVE_MIN);

   // Take profit: bounded by adaptive min/max params
   g_P_TakeProfit = MathMin(g_P_TakeProfit, TP_ADAPTIVE_MAX);
   g_P_TakeProfit = MathMax(g_P_TakeProfit, TP_ADAPTIVE_MIN);

   // Confidence: absolute floor/ceil
   g_P_MinConfidence = MathMin(g_P_MinConfidence, AL_CONF_CEIL);
   g_P_MinConfidence = MathMax(g_P_MinConfidence, AL_CONF_FLOOR);
}

//════════════════════════════════════════════════════════════════════
//  WEEKLY METRIC CALCULATIONS
//  Uses the ring buffer g_AL_TradeHist[] for the last review period.
//════════════════════════════════════════════════════════════════════

// Count entries within last N days
int AL_RecentCount(int days) {
   datetime cutoff = TimeCurrent() - (datetime)(days * 86400);
   int count = 0;
   int total = MathMin(g_AL_TradeCount, AL_TRADE_HIST_MAX);
   for(int i = 0; i < total; i++) {
      int idx = (g_AL_TradeHead - 1 - i + AL_TRADE_HIST_MAX) % AL_TRADE_HIST_MAX;
      if(g_AL_TradeHist[idx].closeTime < cutoff) break;
      count++;
   }
   return count;
}

// Win rate (%) for trades in last N days
double AL_WinRate(int days) {
   datetime cutoff = TimeCurrent() - (datetime)(days * 86400);
   int wins = 0, total = 0;
   int histSize = MathMin(g_AL_TradeCount, AL_TRADE_HIST_MAX);
   for(int i = 0; i < histSize; i++) {
      int idx = (g_AL_TradeHead - 1 - i + AL_TRADE_HIST_MAX) % AL_TRADE_HIST_MAX;
      if(g_AL_TradeHist[idx].closeTime < cutoff) break;
      total++;
      if(g_AL_TradeHist[idx].isWin) wins++;
   }
   return (total > 0) ? (double)wins / total * 100.0 : 0.0;
}

// Profit factor = gross wins / gross losses
double AL_ProfitFactor(int days) {
   datetime cutoff = TimeCurrent() - (datetime)(days * 86400);
   double grossWin = 0, grossLoss = 0;
   int histSize = MathMin(g_AL_TradeCount, AL_TRADE_HIST_MAX);
   for(int i = 0; i < histSize; i++) {
      int idx = (g_AL_TradeHead - 1 - i + AL_TRADE_HIST_MAX) % AL_TRADE_HIST_MAX;
      if(g_AL_TradeHist[idx].closeTime < cutoff) break;
      double pnl = g_AL_TradeHist[idx].netPnL;
      if(pnl > 0) grossWin  += pnl;
      else        grossLoss -= pnl;
   }
   return (grossLoss > 0) ? grossWin / grossLoss : (grossWin > 0 ? 9.99 : 1.0);
}

// Sharpe ratio (annualised, daily returns) for last 30 trades
double AL_Sharpe30() {
   int histSize = MathMin(g_AL_TradeCount, AL_TRADE_HIST_MAX);
   if(histSize < AL_MIN_TRADES_SHARPE) return 0.0;

   // Collect PnL values (last 30 or all if fewer)
   int count = MathMin(histSize, 30);
   double returns[];
   ArrayResize(returns, count);
   double sumR = 0;
   for(int i = 0; i < count; i++) {
      int idx = (g_AL_TradeHead - 1 - i + AL_TRADE_HIST_MAX) % AL_TRADE_HIST_MAX;
      returns[i] = g_AL_TradeHist[idx].netPnL;
      sumR += returns[i];
   }
   double avgR = sumR / count;
   double variance = 0;
   for(int i = 0; i < count; i++)
      variance += MathPow(returns[i] - avgR, 2);
   double stdDev = MathSqrt(variance / count);
   if(stdDev <= 0) return 0.0;
   return (avgR / stdDev) * MathSqrt(252.0); // Annualised
}

// False breakout rate: trades where price went 10+ pips against direction within 2h
double AL_FalseBreakoutRate(int days) {
   datetime cutoff = TimeCurrent() - (datetime)(days * 86400);
   int total = 0, falseBreaks = 0;
   int histSize = MathMin(g_AL_TradeCount, AL_TRADE_HIST_MAX);
   for(int i = 0; i < histSize; i++) {
      int idx = (g_AL_TradeHead - 1 - i + AL_TRADE_HIST_MAX) % AL_TRADE_HIST_MAX;
      // Static array — cannot alias with &; use g_AL_TradeHist[idx] directly
      if(g_AL_TradeHist[idx].closeTime < cutoff) break;
      total++;
      // A false breakout: adverse move ≥ AL_FBR_ADV_PIPS within AL_FBR_WINDOW_SEC
      long duration = (long)(g_AL_TradeHist[idx].closeTime - g_AL_TradeHist[idx].openTime);
      if(duration <= AL_FBR_WINDOW_SEC) {
         bool isFalseBreak = false;
         if(g_AL_TradeHist[idx].dir == DIR_BUY  && g_AL_TradeHist[idx].exitPrice < g_AL_TradeHist[idx].entryPrice - AL_FBR_ADV_PIPS * g_PipSize)
            isFalseBreak = true;
         if(g_AL_TradeHist[idx].dir == DIR_SELL && g_AL_TradeHist[idx].exitPrice > g_AL_TradeHist[idx].entryPrice + AL_FBR_ADV_PIPS * g_PipSize)
            isFalseBreak = true;
         if(isFalseBreak) falseBreaks++;
      }
   }
   return (total > 0) ? (double)falseBreaks / total * 100.0 : 0.0;
}

// Average win in pips for trades in last N days
double AL_AvgWinPips(int days) {
   datetime cutoff = TimeCurrent() - (datetime)(days * 86400);
   double sumPips = 0; int wins = 0;
   int histSize = MathMin(g_AL_TradeCount, AL_TRADE_HIST_MAX);
   for(int i = 0; i < histSize; i++) {
      int idx = (g_AL_TradeHead - 1 - i + AL_TRADE_HIST_MAX) % AL_TRADE_HIST_MAX;
      if(g_AL_TradeHist[idx].closeTime < cutoff) break;
      if(g_AL_TradeHist[idx].isWin) {
         sumPips += MathAbs(g_AL_TradeHist[idx].pips);
         wins++;
      }
   }
   return (wins > 0) ? sumPips / wins : 0.0;
}

//════════════════════════════════════════════════════════════════════
//  G3.04 — ADAPTIVE TAKE PROFIT ADJUSTMENT
//════════════════════════════════════════════════════════════════════

void AL_G3_04(double avgWinPips) {
   if(g_AL_CooldownTP > 0) return; // On cooldown

   // Rule G3.04-A: TP too tight
   if(avgWinPips > g_P_TakeProfit * 1.5) {
      int oldTP = g_P_TakeProfit;
      g_P_TakeProfit = MathMin(g_P_TakeProfit + 2, TP_ADAPTIVE_MAX);
      g_AL_CooldownTP = AdaptiveReviewDays;
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [AL] G3.04-A: TP expanded %d → %d pips (avg win %.1f pips)",
         oldTP, g_P_TakeProfit, avgWinPips));
      return;
   }

   // Rule G3.04-B: TP too wide
   if(avgWinPips > 0 && avgWinPips < g_P_TakeProfit * 0.7) {
      int oldTP = g_P_TakeProfit;
      g_P_TakeProfit = MathMax(g_P_TakeProfit - 1, TP_ADAPTIVE_MIN);
      g_AL_CooldownTP = AdaptiveReviewDays;
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [AL] G3.04-B: TP tightened %d → %d pips (avg win only %.1f pips)",
         oldTP, g_P_TakeProfit, avgWinPips));
   }
}

//════════════════════════════════════════════════════════════════════
//  G3.05 — ADAPTIVE GRID SPACING (weekly PF + real-time ATR)
//════════════════════════════════════════════════════════════════════

// Called at end of weekly review (static PF-based component)
void AL_G3_05_Weekly(double weekPF) {
   int oldBase = g_AL_WeeklyGridBase;

   if(weekPF < 1.2) {
      g_AL_WeeklyGridBase = MathMin(g_AL_WeeklyGridBase + 2, GRID_ADAPTIVE_MAX);
   } else if(weekPF > 2.5) {
      g_AL_WeeklyGridBase = MathMax(g_AL_WeeklyGridBase - 1, GRID_ADAPTIVE_MIN);
   }

   // Clamp to bounds
   g_AL_WeeklyGridBase = MathMax(GRID_ADAPTIVE_MIN,
                         MathMin(GRID_ADAPTIVE_MAX, g_AL_WeeklyGridBase));

   if(g_AL_WeeklyGridBase != oldBase) {
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [AL] G3.05 Weekly base: %d → %d pips (PF=%.2f)",
         oldBase, g_AL_WeeklyGridBase, weekPF));
   }
}

// Called on each new bar — real-time ATR overlay reconciliation
void AL_G3_05_ATRUpdate() {
   if(g_CurrentATR <= 0 || g_PipSize <= 0) {
      g_AL_EffectiveSpacing = g_P_GridSpacing;
      return;
   }

   // ATR-based suggested spacing (using the B7-EXT ATRGridFactor_Adaptive)
   double atrPips          = g_CurrentATR / g_PipSize;
   double atrSuggested     = atrPips * ATRGridFactor_Adaptive;
   double clampedATR       = MathMax(GRID_ADAPTIVE_MIN,
                             MathMin(GRID_ADAPTIVE_MAX, atrSuggested));

   // Reconciliation: max(weeklyBase, roundedATR) — ATR can widen but not tighten
   int newSpacing = (int)MathMax((double)g_AL_WeeklyGridBase, MathRound(clampedATR));

   if(newSpacing != g_AL_EffectiveSpacing) {
      Log_Add(LOG_DEBUG, StringFormat(
         "🧠 [AL] G3.05 Spacing: base=%d ATR-sug=%.1f effective=%d",
         g_AL_WeeklyGridBase, atrSuggested, newSpacing));
   }
   g_AL_EffectiveSpacing = newSpacing;
   g_P_GridSpacing = g_AL_EffectiveSpacing; // Write to effective param
}

//════════════════════════════════════════════════════════════════════
//  G3.06 — ADAPTIVE CONFIDENCE THRESHOLD ADJUSTMENT
//════════════════════════════════════════════════════════════════════

void AL_G3_06(double falseBreakoutRate, int signalCount, double lastCycleWR) {
   // Rule G3.06-A: Raise threshold (too many false breakouts)
   if(falseBreakoutRate > 20.0) {
      int delta = MathMin(5, AL_CONF_CEIL - g_P_MinConfidence);
      if(delta > 0) {
         g_P_MinConfidence += delta;
         Log_Add(LOG_INFO, StringFormat(
            "🧠 [AL] G3.06-A: Threshold raised +%d → %d (FBR=%.1f%%)",
            delta, g_P_MinConfidence, falseBreakoutRate));
      }
      return;
   }

   // Rule G3.06-B: Lower threshold (too few signals)
   if(signalCount < 5 && g_P_MinConfidence > AL_CONF_FLOOR
      && lastCycleWR >= 65.0) {
      int delta = MathMin(2, g_P_MinConfidence - AL_CONF_FLOOR);
      if(delta > 0) {
         g_P_MinConfidence -= delta;
         Log_Add(LOG_INFO, StringFormat(
            "🧠 [AL] G3.06-B: Threshold lowered -%d → %d (%d signals this week)",
            delta, g_P_MinConfidence, signalCount));
      }
      return;
   }

   // Rule G3.06-C: Stability
   if(falseBreakoutRate <= 10.0 && signalCount >= 8) {
      Log_Add(LOG_DEBUG, StringFormat(
         "🧠 [AL] G3.06-C: No adjustment needed (FBR=%.1f%%, signals=%d)",
         falseBreakoutRate, signalCount));
   }
}

//════════════════════════════════════════════════════════════════════
//  SHARPE WIRING (Part 05A Section 1)
//  Gate for lot scale-up: Sharpe must be ≥ 0.80
//════════════════════════════════════════════════════════════════════

bool AL_SharpeGatePasses(double sharpe, double adjustedLot) {
   if(sharpe < AL_SHARPE_MIN && adjustedLot > g_P_LotSize) {
      Log_Add(LOG_WARNING, StringFormat(
         "🧠 [AL] Lot scale-up blocked: Sharpe %.2f < %.2f threshold",
         sharpe, AL_SHARPE_MIN));
      return false;
   }
   return true;
}

//════════════════════════════════════════════════════════════════════
//  SAFEGUARD-03: AUTO-REVERT ON PERFORMANCE DETERIORATION
//════════════════════════════════════════════════════════════════════

void AL_CheckAndRevertIfNeeded() {
   if(!EnableRollback || !g_AL_SnapshotValid) return;
   if(TimeCurrent() < g_AL_ObsEndTime) return; // Window not finished

   double postWR = AL_WinRate(AL_OBS_DAYS);
   double postPF = AL_ProfitFactor(AL_OBS_DAYS);

   bool winRateWorse = (postWR < g_AL_Snapshot.weekWinRate - RevertWinRateDropPct);
   bool pfWorse      = (postPF < g_AL_Snapshot.weekProfitFactor * RevertPFDropRatio);

   if(winRateWorse || pfWorse) {
      // Revert all 4 parameters
      g_P_LotSize       = g_AL_Snapshot.preLotSize;
      g_P_GridSpacing   = g_AL_Snapshot.preGridSpacing;
      g_P_TakeProfit    = g_AL_Snapshot.preTakeProfit;
      g_P_MinConfidence = g_AL_Snapshot.preConfidenceThreshold;
      g_AL_WeeklyGridBase = g_AL_Snapshot.preGridSpacing;
      g_AL_EffectiveSpacing = g_AL_Snapshot.preGridSpacing;

      g_AdpState           = ADP_RESET;
      g_AL_ResetCooldownEnd = TimeCurrent() + (datetime)(AL_OBS_DAYS * 86400);

      Log_Add(LOG_WARNING, StringFormat(
         "🧠 [AL] AUTO-REVERT triggered | PostWR=%.1f%% (was %.1f%%) | PostPF=%.2f (was %.2f)"
         " | Reverted to: Lot=%.3f Grid=%d TP=%d Conf=%d",
         postWR, g_AL_Snapshot.weekWinRate,
         postPF, g_AL_Snapshot.weekProfitFactor,
         g_P_LotSize, g_P_GridSpacing, g_P_TakeProfit, g_P_MinConfidence));

      AdaptiveLearning_Save();
   } else {
      // Accept the new settings
      g_AdpState = ADP_LEARNING;
      g_AL_LastCycleWinRate = postWR;
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [AL] Settings ACCEPTED after observation | WR=%.1f%% | PF=%.2f",
         postWR, postPF));
      AdaptiveLearning_Save();
   }
}

//════════════════════════════════════════════════════════════════════
//  WEEKLY REVIEW CYCLE — Main orchestration
//════════════════════════════════════════════════════════════════════

void AL_RunWeeklyReview() {
   if(!g_Toggle_Adaptive) return;

   int reviewDays = AdaptiveReviewDays;
   if(reviewDays < 1) reviewDays = 7;

   int    weekTrades = AL_RecentCount(reviewDays);
   double weekWR     = AL_WinRate(reviewDays);
   double weekPF     = AL_ProfitFactor(reviewDays);
   double avgWinPips = AL_AvgWinPips(reviewDays);
   double fbr        = AL_FalseBreakoutRate(reviewDays);
   double sharpe     = AL_Sharpe30();

   Log_Add(LOG_INFO, StringFormat(
      "🧠 [AL] Weekly review | Trades=%d WR=%.1f%% PF=%.2f"
      " AvgWin=%.1fpips FBR=%.1f%% Sharpe=%.2f",
      weekTrades, weekWR, weekPF, avgWinPips, fbr, sharpe));

   if(weekTrades < AdaptiveMinTrades) {
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [AL] Skipping review: only %d trades (need %d)",
         weekTrades, AdaptiveMinTrades));
      g_AL_LastReviewTime = TimeCurrent();
      return;
   }

   // Safeguard-02: capture snapshot before any changes
   string reason = StringFormat(
      "Weekly review: WR=%.1f%% PF=%.2f Trades=%d", weekWR, weekPF, weekTrades);
   AL_CaptureSnapshot(reason, weekWR, weekPF, weekTrades);

   // Transition to ADAPTING
   g_AdpState = ADP_ADAPTING;
   bool anyChange = false;

   // G3.01 Lot sizing (existing + Sharpe gate)
   double newLot = g_P_LotSize;
   if(weekWR >= 80.0 && EnableStreakBooster) {
      double proposed = g_P_LotSize * (1.0 + AdaptiveMaxLotAdjPct / 100.0);
      if(AL_SharpeGatePasses(sharpe, proposed)) {
         newLot = proposed;
         anyChange = true;
      }
   } else if(weekWR < 50.0 && weekTrades >= AdaptiveMinTrades) {
      newLot = g_P_LotSize * (1.0 - AdaptiveMaxLotAdjPct / 100.0);
      anyChange = true;
   }
   if(MathAbs(newLot - g_P_LotSize) > 0.001) {
      double oldLot = g_P_LotSize;
      g_P_LotSize = NormalizeDouble(newLot, 2);
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [AL] Lot size: %.3f → %.3f (WR=%.1f%%)", oldLot, g_P_LotSize, weekWR));
   }

   // G3.05: Adaptive grid spacing (weekly component)
   AL_G3_05_Weekly(weekPF);
   anyChange = true; // Always run ATR update

   // G3.04: Adaptive TP
   if(g_AL_CooldownTP <= 0) AL_G3_04(avgWinPips);

   // G3.06: Adaptive confidence threshold
   AL_G3_06(fbr, g_AL_SignalCountWeek, g_AL_LastCycleWinRate);

   // Safeguard-04: enforce drift limits
   AL_EnforceDriftLimits();

   // Start observation window (Safeguard-01)
   g_AdpState      = ADP_MONITORING;
   g_AL_ObsEndTime = TimeCurrent() + (datetime)(AL_OBS_DAYS * 86400);

   // Reset weekly signal counter
   g_AL_SignalCountWeek = 0;

   // Decrement TP cooldown
   if(g_AL_CooldownTP > 0) g_AL_CooldownTP--;

   g_AL_LastReviewTime = TimeCurrent();
   AdaptiveLearning_Save();

   Log_Add(LOG_INFO, StringFormat(
      "🧠 [AL] Review complete | New: Lot=%.3f Grid=%d TP=%d Conf=%d"
      " | Observation ends: %s",
      g_P_LotSize, g_P_GridSpacing, g_P_TakeProfit, g_P_MinConfidence,
      TimeToString(g_AL_ObsEndTime, TIME_DATE)));
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC INTERFACE
//════════════════════════════════════════════════════════════════════

// Called from ExportEngine (or main EA) when a position closes
void AdaptiveLearning_OnPositionClose(ulong ticket, bool isWin,
                                      double netPnL, double pips,
                                      double lots, ENUM_SK_TRADE_DIR dir,
                                      double entryPrice, double exitPrice,
                                      datetime openTime) {
   // Add to ring buffer
   int idx = g_AL_TradeHead % AL_TRADE_HIST_MAX;
   g_AL_TradeHist[idx].ticket     = ticket;
   g_AL_TradeHist[idx].isWin      = isWin;
   g_AL_TradeHist[idx].netPnL     = netPnL;
   g_AL_TradeHist[idx].pips       = pips;
   g_AL_TradeHist[idx].lots       = lots;
   g_AL_TradeHist[idx].dir        = dir;
   g_AL_TradeHist[idx].entryPrice = entryPrice;
   g_AL_TradeHist[idx].exitPrice  = exitPrice;
   g_AL_TradeHist[idx].openTime   = openTime;
   g_AL_TradeHist[idx].closeTime  = TimeCurrent();
   g_AL_TradeHead = (g_AL_TradeHead + 1) % AL_TRADE_HIST_MAX;
   if(g_AL_TradeCount < AL_TRADE_HIST_MAX) g_AL_TradeCount++;
}

// Called from SignalGenerator when a signal is evaluated (signal count for G3.06)
void AdaptiveLearning_OnSignalEvaluated() {
   g_AL_SignalCountWeek++;
}

// Return current effective grid spacing (used by GridEngine instead of raw g_P_GridSpacing)
int AdaptiveLearning_GetEffectiveSpacing() {
   return (g_Toggle_Adaptive) ? g_AL_EffectiveSpacing : g_P_GridSpacing;
}

// Query functions for Dashboard and Telegram
ENUM_SK_ADAPTIVE_STATE AdaptiveLearning_GetState() { return g_AdpState; }
double AdaptiveLearning_GetSharpe()  { return AL_Sharpe30(); }
double AdaptiveLearning_GetWinRate() { return AL_WinRate(AdaptiveReviewDays); }
int    AdaptiveLearning_GetTradeCount() { return g_AL_TradeCount; }
datetime AdaptiveLearning_GetObsEnd()   { return g_AL_ObsEndTime; }
datetime AdaptiveLearning_GetNextReview() {
   if(g_AL_LastReviewTime == 0) return TimeCurrent();
   return g_AL_LastReviewTime + (datetime)(AdaptiveReviewDays * 86400);
}

// Force reset to LEARNING (Telegram /resetadaptive)
void AdaptiveLearning_ForceReset() {
   g_AdpState      = ADP_LEARNING;
   g_AL_ObsEndTime = 0;
   g_AL_CooldownTP = 0;
   g_AL_SignalCountWeek = 0;
   AdaptiveLearning_Save();
   Log_Add(LOG_INFO, "🧠 [AL] Forced reset to LEARNING state");
}

// Force revert to snapshot (Telegram /adaptiverevert)
void AdaptiveLearning_ForceRevert() {
   if(!g_AL_SnapshotValid) {
      Log_Add(LOG_WARNING, "🧠 [AL] ForceRevert: no snapshot available");
      return;
   }
   g_P_LotSize       = g_AL_Snapshot.preLotSize;
   g_P_GridSpacing   = g_AL_Snapshot.preGridSpacing;
   g_P_TakeProfit    = g_AL_Snapshot.preTakeProfit;
   g_P_MinConfidence = g_AL_Snapshot.preConfidenceThreshold;
   g_AL_WeeklyGridBase   = g_AL_Snapshot.preGridSpacing;
   g_AL_EffectiveSpacing = g_AL_Snapshot.preGridSpacing;
   g_AdpState = ADP_RESET;
   AdaptiveLearning_Save();
   Log_Add(LOG_INFO, "🧠 [AL] Manual revert complete");
}

//════════════════════════════════════════════════════════════════════
//  ON NEW BAR — ATR overlay update + review trigger
//════════════════════════════════════════════════════════════════════

void AdaptiveLearning_OnNewBar() {
   if(!g_Toggle_Adaptive) return;

   // Update ATR overlay every bar
   AL_G3_05_ATRUpdate();

   // Check if observation window has ended
   if(g_AdpState == ADP_MONITORING && g_AL_ObsEndTime > 0) {
      AL_CheckAndRevertIfNeeded();
   }

   // Check if reset cooldown has expired
   if(g_AdpState == ADP_RESET && g_AL_ResetCooldownEnd > 0) {
      if(TimeCurrent() >= g_AL_ResetCooldownEnd) {
         g_AdpState = ADP_LEARNING;
         g_AL_ResetCooldownEnd = 0;
         AdaptiveLearning_Save();
         Log_Add(LOG_INFO, "🧠 [AL] RESET cooldown complete — back to LEARNING");
      }
   }

   // Weekly review trigger: only when in LEARNING state
   if(g_AdpState != ADP_LEARNING) return;
   if(g_AL_LastReviewTime == 0) {
      g_AL_LastReviewTime = TimeCurrent();
      return;
   }
   datetime nextReview = g_AL_LastReviewTime + (datetime)(AdaptiveReviewDays * 86400);
   if(TimeCurrent() >= nextReview) {
      AL_RunWeeklyReview();
   }
}

//════════════════════════════════════════════════════════════════════
//  INITIALISE
//════════════════════════════════════════════════════════════════════

void AdaptiveLearning_Init() {
   g_AL_TradeHead  = 0;
   g_AL_TradeCount = 0;
   g_AL_SignalCountWeek = 0;
   ZeroMemory(g_AL_Snapshot);
   g_AL_SnapshotValid = false;

   // Set baselines from current effective params
   g_AL_BaseLotSize     = g_P_LotSize;
   g_AL_BaseGridSpacing = g_P_GridSpacing;
   g_AL_BaseTakeProfit  = g_P_TakeProfit;
   g_AL_BaseConfidence  = g_P_MinConfidence;
   g_AL_WeeklyGridBase  = g_P_GridSpacing;
   g_AL_EffectiveSpacing = g_P_GridSpacing;
   g_AL_CooldownTP      = 0;

   if(g_Toggle_Adaptive) {
      AL_Load(); // Restore persisted state (may override baselines)

      // If state was restored as MONITORING but obs window already expired: check revert
      if(g_AdpState == ADP_MONITORING && g_AL_ObsEndTime > 0 &&
         TimeCurrent() >= g_AL_ObsEndTime) {
         AL_CheckAndRevertIfNeeded();
      }
   } else {
      g_AdpState = ADP_LEARNING; // Passive mode — no changes
   }

   UE_RegisterModule("AdaptiveLearning", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "🧠 [AL] AdaptiveLearning initialised | State: %s | Baseline: Lot=%.3f"
      " Grid=%d TP=%d Conf=%d | Review: %dd",
      EnumToString(g_AdpState),
      g_AL_BaseLotSize, g_AL_BaseGridSpacing,
      g_AL_BaseTakeProfit, g_AL_BaseConfidence,
      AdaptiveReviewDays));
}

//════════════════════════════════════════════════════════════════════
//  DEINIT — Save state before shutdown
//════════════════════════════════════════════════════════════════════

void AdaptiveLearning_Deinit() {
   AdaptiveLearning_Save();
   Log_Add(LOG_INFO, StringFormat(
      "🧠 [AL] Deinit | State: %s | Trades logged: %d",
      EnumToString(g_AdpState), g_AL_TradeCount));
}

#endif // SK_STOP_BOT_ADAPTIVELEARNING_MQH
