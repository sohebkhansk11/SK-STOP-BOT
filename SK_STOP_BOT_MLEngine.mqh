//+------------------------------------------------------------------+
//|  SK_STOP_BOT_MLEngine.mqh                                        |
//|  🧠 System 2 — Machine Learning Intelligence Engine             |
//|  Sprint 10 | Build 20260506                                      |
//|                                                                  |
//|  Spec: SK_EA_PART10_ML_MODELS.md (Part 10 of 11)               |
//|  Models: ML-01 through ML-07 — 7-model ONNX + MQL5 engine      |
//|                                                                  |
//|  ML-01  Pattern Probability     (ONNX CNN/LightGBM, 32-feat)   |
//|  ML-02  Market Regime           (ONNX Random Forest, 20-feat)   |
//|  ML-03  Entry Timing Optimizer  (ONNX LSTM, 20×8 sequence)     |
//|  ML-04  SR Level Reliability    (ONNX XGBoost, 18-feat)        |
//|  ML-05  Volatility Forecast     (ONNX GRU/EWMA, 10×6 seq)     |
//|  ML-06  Statistical Calibration (Platt scaling, pure MQL5)     |
//|  ML-07  Cross-Pair Corr. Guard  (Pearson rolling, pure MQL5)   |
//|                                                                  |
//|  OUTPUT: ML Score −30 to +30 → adjusts ConfidenceScore        |
//|  VETO: ML-02 (regime) and ML-07 (correlation) can block entry  |
//|  FAILURE RULE: ONNX missing → score=0, trading NEVER halts     |
//|                                                                  |
//|  AUTH-01: MT5 only — zero MQL4 syntax                          |
//|  AUTH-08: Advisory only — no ML model executes trades          |
//|  AUTH-10: pip calculations use g_PipSize                       |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_MLENGINE_MQH
#define SK_STOP_BOT_MLENGINE_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"

//════════════════════════════════════════════════════════════════════
//  ML MODULE PARAMETERS
//  Defined here as globals (not inputs) — override via patch injection
//════════════════════════════════════════════════════════════════════
// EnableMLEngine is declared as input in Parameters.mqh — do NOT redeclare here.
bool   EnableML05Override         = false;  // Let ML-05 override grid spacing / TP
double MinCrossPairExposureToVeto = 0.10;   // ML-07 veto only if other-pair lots >= this

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define ML_MODEL_DIR       "models\\"               // Relative to MQL5/Files/
#define ML01_ONNX_FILE     "models\\ml01_pattern_prob.onnx"
#define ML02_ONNX_FILE     "models\\ml02_regime.onnx"
#define ML03_ONNX_FILE     "models\\ml03_timing.onnx"
#define ML04_ONNX_FILE     "models\\ml04_level_reliability.onnx"
#define ML05_ONNX_FILE     "models\\ml05_volatility.onnx"

// Feature counts per model
#define ML01_FEATURES      32
#define ML02_FEATURES      20
#define ML03_SEQ           20     // time steps
#define ML03_FEAT          8      // features per step → total 160
#define ML04_FEATURES      18
#define ML05_SEQ           10
#define ML05_FEAT          6      // total 60

// Output sizes
#define ML01_OUTPUTS       2
#define ML02_OUTPUTS       5
#define ML03_OUTPUTS       5
#define ML04_OUTPUTS       1
#define ML05_OUTPUTS       1

// ML-02 regime class indices
#define ML02_TRENDING_FAV  0
#define ML02_RANGING_NORM  1
#define ML02_TRENDING_ADV  2
#define ML02_HIGH_VOL      3
#define ML02_EXTREME_VOL   4

// ML-03 timing class indices
#define ML03_NOW           0
#define ML03_WAIT1         1
#define ML03_WAIT2         2
#define ML03_WAIT4         3
#define ML03_WAIT8         4

// Correlation pairs monitored by ML-07
#define ML07_PAIRS_MAX     10
// Wait bars cap
#define ML03_WAIT_BARS_MAX 8

//════════════════════════════════════════════════════════════════════
//  PATTERN CONTEXT — set by SignalGenerator before calling MLEngine
//  These allow ML-01 to access pattern detection results
//════════════════════════════════════════════════════════════════════
int    g_ML_PatternType        = -1;       // 0–25 encoded (−1 = no pattern)
double g_ML_PatternConfidence  = 0.0;      // 0.0–1.0 from PatternDetector
double g_ML_CandleBodyRatio    = 0.0;      // (close-open)/(high-low), normalised
double g_ML_UpperWickRatio     = 0.0;
double g_ML_LowerWickRatio     = 0.0;
int    g_ML_CandleDirection    = 0;        // −1 down, 0 doji, +1 up
double g_ML_CandleSizeATRRatio = 1.0;      // bar range / ATR(14)
double g_ML_GapFromPrevClose   = 0.0;      // normalised by ATR

// Set by LevelDetector before calling ML functions for a specific level
double g_ML_LevelNormScore     = 0.0;      // 0–100 normalised level score
int    g_ML_LevelTouchCount    = 0;
double g_ML_LevelAgeHours      = 0.0;
int    g_ML_LevelType          = 1;        // 1 = support, −1 = resistance
double g_ML_LevelDistATR       = 0.0;      // distance to level in ATR units
int    g_ML_ConfluenceCount    = 0;        // SR + Fib + Pivot + TL etc.
double g_ML_PriorSuccessRate   = 0.0;      // historical bounce success rate
int    g_ML_BreachCount        = 0;        // prior breach count
double g_ML_HoursSinceBreached = 720.0;

// Setter functions — called by SignalGenerator / LevelDetector
void ML_SetPatternContext(int typeEnc, double conf, double bodyR,
                          double upWick, double loWick, int dir,
                          double sizeATR, double gapATR) {
   g_ML_PatternType        = typeEnc;
   g_ML_PatternConfidence  = conf;
   g_ML_CandleBodyRatio    = bodyR;
   g_ML_UpperWickRatio     = upWick;
   g_ML_LowerWickRatio     = loWick;
   g_ML_CandleDirection    = dir;
   g_ML_CandleSizeATRRatio = sizeATR;
   g_ML_GapFromPrevClose   = gapATR;
}

void ML_SetLevelContext(double normScore, int touches, double ageH,
                        int lvlType, double distATR, int confCount,
                        double priorSucc, int breachCnt, double hrsSinceBreach) {
   g_ML_LevelNormScore    = normScore;
   g_ML_LevelTouchCount   = touches;
   g_ML_LevelAgeHours     = ageH;
   g_ML_LevelType         = lvlType;
   g_ML_LevelDistATR      = distATR;
   g_ML_ConfluenceCount   = confCount;
   g_ML_PriorSuccessRate  = priorSucc;
   g_ML_BreachCount       = breachCnt;
   g_ML_HoursSinceBreached= hrsSinceBreach;
}

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════
// ONNX handles
long g_ML01_Handle = INVALID_HANDLE;
long g_ML02_Handle = INVALID_HANDLE;
long g_ML03_Handle = INVALID_HANDLE;
long g_ML04_Handle = INVALID_HANDLE;
long g_ML05_Handle = INVALID_HANDLE;

// Online/offline flags per model
bool g_ML01_Online = false;
bool g_ML02_Online = false;
bool g_ML03_Online = false;
bool g_ML04_Online = false;
bool g_ML05_Online = false;

// ML-02 state
int    g_ML02_CurrentRegime   = ML02_RANGING_NORM; // Default: normal ranging
double g_ML02_RegimeConf      = 0.0;
bool   g_ML02_VetoActive      = false;
string g_ML02_RegimeNames[5]  = {"TRENDING_FAVORABLE","RANGING_NORMAL",
                                  "TRENDING_ADVERSE","HIGH_VOLATILITY",
                                  "EXTREME_VOLATILITY"};

// ML-03 state
bool   g_ML03_DelayRecommended = false;
int    g_ML03_WaitBarsLeft     = 0;     // Countdown to re-evaluate
int    g_ML03_RecommendedWait  = 0;

// ML-05 state
double g_ML05_PredictedATR    = 0.0;   // Next-bar ATR prediction

// ML-06 Platt calibration constants (updated after each monthly retraining)
const double ML06_A_ML01 = -2.145;   const double ML06_B_ML01 =  1.023;
const double ML06_A_ML02 = -1.872;   const double ML06_B_ML02 =  0.956;
const double ML06_A_ML04 = -2.310;   const double ML06_B_ML04 =  1.178;

// ML-07 correlation matrix
struct SK_CorrEntry {
   string   pair1;
   string   pair2;
   double   corr30d;
   double   corr7d;
   datetime lastUpdated;
};
SK_CorrEntry g_ML07_Matrix[ML07_PAIRS_MAX];
int          g_ML07_MatrixSize = 0;
datetime     g_ML07_LastUpdate = 0;

// Diagnostic counters
int    g_ML_CallsToday    = 0;
double g_ML_LastScore     = 0.0;
string g_ML_LastVetoReason= "";

//════════════════════════════════════════════════════════════════════
//  SECTION 3 — SHARED FEATURE EXTRACTION HELPERS
//════════════════════════════════════════════════════════════════════

//────────────────────────────────────────────────────────────────────
//  Get EMA(period, TF) value for a symbol
//────────────────────────────────────────────────────────────────────
double ML_EMA(string sym, ENUM_TIMEFRAMES tf, int period, int shift = 1) {
   int h = iMA(sym, tf, period, 0, MODE_EMA, PRICE_CLOSE);
   if(h == INVALID_HANDLE) return 0.0;
   double buf[1];
   if(CopyBuffer(h, 0, shift, 1, buf) != 1) { IndicatorRelease(h); return 0.0; }
   IndicatorRelease(h);
   return buf[0];
}

//────────────────────────────────────────────────────────────────────
//  Get RSI(period, TF) value for a symbol
//────────────────────────────────────────────────────────────────────
double ML_RSI(string sym, ENUM_TIMEFRAMES tf, int period, int shift = 1) {
   int h = iRSI(sym, tf, period, PRICE_CLOSE);
   if(h == INVALID_HANDLE) return 50.0;
   double buf[1];
   if(CopyBuffer(h, 0, shift, 1, buf) != 1) { IndicatorRelease(h); return 50.0; }
   IndicatorRelease(h);
   return buf[0];
}

//────────────────────────────────────────────────────────────────────
//  Get ATR(period, TF) for a symbol
//────────────────────────────────────────────────────────────────────
double ML_ATR(string sym, ENUM_TIMEFRAMES tf, int period, int shift = 1) {
   int h = iATR(sym, tf, period);
   if(h == INVALID_HANDLE) return 1.0;
   double buf[1];
   if(CopyBuffer(h, 0, shift, 1, buf) != 1) { IndicatorRelease(h); return 1.0; }
   IndicatorRelease(h);
   return (buf[0] > 0) ? buf[0] : 1.0;
}

//────────────────────────────────────────────────────────────────────
//  EMA direction alignment: +1 bullish, 0 neutral, −1 bearish
//  Rule: close > EMA20 and EMA20 > EMA50 → bullish; mirror → bearish
//────────────────────────────────────────────────────────────────────
int ML_EMAAlignment(string sym, ENUM_TIMEFRAMES tf) {
   double close = iClose(sym, tf, 1);
   double ema20 = ML_EMA(sym, tf, 20);
   double ema50 = ML_EMA(sym, tf, 50);
   if(close <= 0 || ema20 <= 0 || ema50 <= 0) return 0;
   if(close > ema20 && ema20 > ema50) return  1;
   if(close < ema20 && ema20 < ema50) return -1;
   return 0;
}

//────────────────────────────────────────────────────────────────────
//  Bollinger Band width normalised to price
//────────────────────────────────────────────────────────────────────
double ML_BBWidth(string sym, ENUM_TIMEFRAMES tf, int period = 20) {
   int hU = iBands(sym, tf, period, 0, 2.0, PRICE_CLOSE);
   if(hU == INVALID_HANDLE) return 0.02;
   double upper[1], lower[1], mid[1];
   if(CopyBuffer(hU, 1, 1, 1, upper) != 1 ||
      CopyBuffer(hU, 2, 1, 1, lower) != 1 ||
      CopyBuffer(hU, 0, 1, 1, mid  ) != 1) {
      IndicatorRelease(hU); return 0.02;
   }
   IndicatorRelease(hU);
   double price = mid[0];
   return (price > 0) ? (upper[0] - lower[0]) / price : 0.02;
}

//────────────────────────────────────────────────────────────────────
//  Average volume over N bars
//────────────────────────────────────────────────────────────────────
double ML_AvgVolume(string sym, ENUM_TIMEFRAMES tf, int bars, int startBar = 1) {
   double total = 0;
   for(int i = startBar; i < startBar + bars; i++)
      total += (double)iVolume(sym, tf, i);
   return (bars > 0) ? total / bars : 1.0;
}

//────────────────────────────────────────────────────────────────────
//  Volume ratio: current bar vs avg(50)
//────────────────────────────────────────────────────────────────────
double ML_VolumeRatio50(string sym, ENUM_TIMEFRAMES tf) {
   double cur = (double)iVolume(sym, tf, 1);
   double avg = ML_AvgVolume(sym, tf, 50, 2);
   return (avg > 0) ? cur / avg : 1.0;
}

//────────────────────────────────────────────────────────────────────
//  Session encoding (0.0–1.0): London=0.25, NY=0.50, Tokyo=0.75, Overlap=1.0
//────────────────────────────────────────────────────────────────────
double ML_SessionEncoded() {
   MqlDateTime dt;
   TimeGMT(dt);
   int h = dt.hour;
   // Tokyo: 00–08 UTC | London: 07–16 UTC | NY: 13–22 UTC | Overlap: 13–16 UTC
   bool tokyo   = (h >= 0  && h < 8);
   bool london  = (h >= 7  && h < 16);
   bool ny      = (h >= 13 && h < 22);
   bool overlap = (h >= 13 && h < 16);
   if(overlap)      return 1.00;
   if(london && ny) return 1.00;
   if(ny)           return 0.50;
   if(london)       return 0.25;
   if(tokyo)        return 0.75;
   return 0.0;   // Dead zone
}

//────────────────────────────────────────────────────────────────────
//  AvgATR over N bars (uses g_CurrentATR if ATR period matches)
//────────────────────────────────────────────────────────────────────
double ML_AvgATR(string sym, ENUM_TIMEFRAMES tf, int period, int avgBars) {
   int h = iATR(sym, tf, period);
   if(h == INVALID_HANDLE) return g_CurrentATR > 0 ? g_CurrentATR : 1.0;
   double sum = 0;
   double buf[];
   if(CopyBuffer(h, 0, 1, avgBars, buf) == avgBars) {
      for(int i = 0; i < avgBars; i++) sum += buf[i];
      IndicatorRelease(h);
      return (avgBars > 0) ? sum / avgBars : 1.0;
   }
   IndicatorRelease(h);
   return g_CurrentATR > 0 ? g_CurrentATR : 1.0;
}

//────────────────────────────────────────────────────────────────────
//  Daily pivot point: (H + L + C) / 3 of previous D1 bar
//────────────────────────────────────────────────────────────────────
double ML_DailyPivot(string sym) {
   double high  = iHigh(sym,  PERIOD_D1, 1);
   double low   = iLow(sym,   PERIOD_D1, 1);
   double close = iClose(sym, PERIOD_D1, 1);
   if(high <= 0 || low <= 0 || close <= 0) return SymbolInfoDouble(sym, SYMBOL_BID);
   return (high + low + close) / 3.0;
}

//────────────────────────────────────────────────────────────────────
//  Daily range coverage: how much of the ADR(20) has been consumed today
//────────────────────────────────────────────────────────────────────
double ML_ADRFillPct(string sym) {
   double dayHigh  = iHigh(sym, PERIOD_D1, 0);
   double dayLow   = iLow(sym,  PERIOD_D1, 0);
   double dayRange = dayHigh - dayLow;
   // Average daily range over 20 days
   double adrSum = 0;
   for(int i = 1; i <= 20; i++)
      adrSum += iHigh(sym, PERIOD_D1, i) - iLow(sym, PERIOD_D1, i);
   double adr = (adrSum > 0) ? adrSum / 20.0 : 1.0;
   return (adr > 0) ? dayRange / adr : 0.0;
}

//════════════════════════════════════════════════════════════════════
//  SECTION 4 — ML-01: PATTERN PROBABILITY MODEL
//  ONNX CNN/LightGBM ensemble | 32 features | output: float[1,2]
//  Score contribution: −10 to +10
//════════════════════════════════════════════════════════════════════

bool ML01_Init() {
   g_ML01_Handle = OnnxCreate(ML01_ONNX_FILE, ONNX_DEFAULT);
   if(g_ML01_Handle == INVALID_HANDLE) {
      Log_Add(LOG_WARNING, "🧠 [ML-01] ONNX file not found: " + ML01_ONNX_FILE +
              " — score=0, trading unaffected");
      g_ML01_Online = false;
      return false;
   }
   // Set input shape: batch=1, features=32
   long inputShape[] = {1, ML01_FEATURES};
   if(!OnnxSetInputShape(g_ML01_Handle, 0, inputShape)) {
      Log_Add(LOG_WARNING, "🧠 [ML-01] Failed to set input shape — going offline");
      OnnxRelease(g_ML01_Handle);
      g_ML01_Handle = INVALID_HANDLE;
      g_ML01_Online = false;
      return false;
   }
   g_ML01_Online = true;
   Log_Add(LOG_INFO, "🧠 [ML-01] Pattern Probability model loaded ✅");
   return true;
}

void ML01_BuildFeatures(float &f[]) {
   // Feature vector per Part 4 Section 22.2 canonical spec (32 features, 1-based f01–f32)
   // Group 1 (f01–f10): Candlestick + volume + pattern
   // Group 2 (f11–f20): Level context + EMA alignment + session
   // Group 3 (f21–f32): Market state (ATR, RSI, spread, account, time, pivot)
   ArrayResize(f, ML01_FEATURES);
   string sym = _Symbol;
   double atr = (g_CurrentATR > 0) ? g_CurrentATR : ML_ATR(sym, PERIOD_H1, 14);

   // ── Candlestick features (f01–f06) → f[0]–f[5] ─────────────────
   f[0]  = (float)g_ML_CandleBodyRatio;
   f[1]  = (float)g_ML_UpperWickRatio;
   f[2]  = (float)g_ML_LowerWickRatio;
   f[3]  = (float)g_ML_CandleDirection;
   f[4]  = (float)MathMin(g_ML_CandleSizeATRRatio, 5.0);
   f[5]  = (float)MathMax(-2.0, MathMin(2.0, g_ML_GapFromPrevClose));

   // ── Volume + pattern features (f07–f10) → f[6]–f[9] ────────────
   // f07: volume_ratio_50 — current H1 vol / avg 50-bar vol [0–10]
   f[6]  = (float)MathMin(ML_VolumeRatio50(sym, PERIOD_H1), 10.0);
   // f08: volume_spike_flag — 1 if vol_ratio > 1.5 else 0
   f[7]  = (float)((f[6] >= 1.5) ? 1.0 : 0.0);
   // f09: pattern_type_encoded — normalize 26 classes to [0–1]
   f[8]  = (float)MathMax(0, MathMin(25, g_ML_PatternType)) / 25.0f;
   // f10: pattern_confidence_raw [0–1]
   f[9]  = (float)MathMax(0.0, MathMin(1.0, g_ML_PatternConfidence));

   // ── Level context features (f11–f20) → f[10]–f[19] ─────────────
   f[10] = (float)(g_ML_LevelNormScore / 100.0);                          // f11
   f[11] = (float)(MathMin(g_ML_LevelTouchCount, 10) / 10.0);             // f12: min(N,10)/10
   f[12] = (float)(MathMin(g_ML_LevelAgeHours, 720.0) / 720.0);           // f13: /720 (1 month)
   f[13] = (float)g_ML_LevelType;                                          // f14: +1 support / −1 resistance
   f[14] = (float)MathMin(g_ML_LevelDistATR, 10.0);                       // f15: price-distance in ATR units
   f[15] = (float)(MathMin(g_ML_ConfluenceCount, 4) / 4.0);               // f16: /4
   f[16] = (float)ML_EMAAlignment(sym, PERIOD_H1);                        // f17: +1/0/−1
   f[17] = (float)ML_EMAAlignment(sym, PERIOD_H4);                        // f18
   f[18] = (float)ML_EMAAlignment(sym, PERIOD_D1);                        // f19
   f[19] = (float)ML_SessionEncoded();                                     // f20: [Tokyo,London,NY,Overlap]

   // ── Market state features (f21–f32) → f[20]–f[31] ──────────────
   double price = SymbolInfoDouble(sym, SYMBOL_BID);
   f[20] = (float)((price > 0) ? MathMin(atr / price, 0.05) : 0.01);     // f21: ATR/price
   double avgATR50 = ML_AvgATR(sym, PERIOD_H1, 14, 50);
   f[21] = (float)MathMax(0.3, MathMin(3.0, (avgATR50 > 0) ? atr / avgATR50 : 1.0)); // f22: ATR vs 50-day avg
   f[22] = (float)(ML_RSI(sym, PERIOD_H1, 14) / 100.0);                   // f23: RSI H1
   f[23] = (float)(ML_RSI(sym, PERIOD_H4, 14) / 100.0);                   // f24: RSI H4
   double spreadPts = SymbolInfoDouble(sym, SYMBOL_ASK) - SymbolInfoDouble(sym, SYMBOL_BID);
   f[24] = (float)MathMin((atr > 0) ? spreadPts / atr : 0.0, 1.0);       // f25: spread/ATR
   f[25] = (float)(g_NewsBlockActive ? 1.0 : 0.0);                        // f26: news flag
   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   double eq  = AccountInfoDouble(ACCOUNT_EQUITY);
   f[26] = (float)MathMax(-0.1, MathMin(0.1, (bal > 0) ? (eq - bal) / bal : 0.0)); // f27: daily PnL norm
   f[27] = (float)MathMin((double)g_PositionCount / MathMax(1.0,(double)g_P_MaxGridLevels), 1.0); // f28: positions norm
   f[28] = (float)MathMax(0.0, MathMin(1.0, (bal > 0) ? (bal - eq) / bal : 0.0)); // f29: drawdown norm
   MqlDateTime dt; TimeToStruct(TimeCurrent(), dt);
   f[29] = (float)(dt.day_of_week / 4.0);                                  // f30: day Mon–Fri /4
   f[30] = (float)(dt.hour / 23.0);                                        // f31: hour UTC /23
   double pivot = ML_DailyPivot(sym);
   f[31] = (float)MathMax(-5.0, MathMin(5.0, (atr > 0) ? (price - pivot) / atr : 0.0)); // f32: pivot dist
}

double ML01_GetScore() {
   if(!g_ML01_Online || g_ML01_Handle == INVALID_HANDLE) return 0.0;

   float inputs[];
   ML01_BuildFeatures(inputs);

   float outputs[ML01_OUTPUTS];
   if(!OnnxRun(g_ML01_Handle, ONNX_DEFAULT, inputs, outputs)) {
      Log_Add(LOG_WARNING, "🧠 [ML-01] Inference failed — score=0");
      return 0.0;
   }

   double P_success = (double)outputs[1];
   // ML-06 Platt calibration on raw probability (per-model constants)
   P_success = 1.0 / (1.0 + MathExp(-(ML06_A_ML01 * P_success + ML06_B_ML01)));

   // Score mapping per Part 4 Section 22.2 — range [−10, +10]
   // Contribution to aggregate: ML01 × 0.30 (max ±3.0 of total ±30 range)
   if(P_success >= 0.80) return  10.0;
   if(P_success >= 0.65) return   5.0;
   if(P_success >= 0.50) return   0.0;
   if(P_success >= 0.35) return  -5.0;
   return -10.0;
}

//════════════════════════════════════════════════════════════════════
//  SECTION 5 — ML-02: MARKET REGIME CLASSIFIER
//  ONNX Random Forest | 20 features | output: float[1,5]
//  Score: −15 to +15 | VETO: TRENDING_ADVERSE (conf>0.75) or EXTREME_VOL
//════════════════════════════════════════════════════════════════════

bool ML02_Init() {
   g_ML02_Handle = OnnxCreate(ML02_ONNX_FILE, ONNX_DEFAULT);
   if(g_ML02_Handle == INVALID_HANDLE) {
      Log_Add(LOG_WARNING, "🧠 [ML-02] ONNX file not found: " + ML02_ONNX_FILE +
              " — score=0, trading unaffected");
      g_ML02_Online = false;
      return false;
   }
   long inputShape[] = {1, ML02_FEATURES};
   if(!OnnxSetInputShape(g_ML02_Handle, 0, inputShape)) {
      Log_Add(LOG_WARNING, "🧠 [ML-02] Failed to set input shape — going offline");
      OnnxRelease(g_ML02_Handle);
      g_ML02_Handle = INVALID_HANDLE;
      g_ML02_Online = false;
      return false;
   }
   g_ML02_Online = true;
   Log_Add(LOG_INFO, "🧠 [ML-02] Market Regime Classifier loaded ✅");
   return true;
}

void ML02_BuildFeatures(float &f[]) {
   ArrayResize(f, ML02_FEATURES);
   string sym  = _Symbol;
   double atr  = (g_CurrentATR > 0) ? g_CurrentATR : ML_ATR(sym, PERIOD_H1, 14);
   double atr50 = ML_AvgATR(sym, PERIOD_H1, 14, 50);
   double atr200= ML_AvgATR(sym, PERIOD_H1, 14, 200);

   f[0]  = (float)MathMax(0.3, MathMin(5.0, (atr50  > 0) ? atr / atr50  : 1.0));
   f[1]  = (float)MathMax(0.3, MathMin(5.0, (atr200 > 0) ? atr / atr200 : 1.0));

   // EMA20 H1 slope: (EMA20_now − EMA20_5bars_ago) / ATR
   double ema20_now = ML_EMA(sym, PERIOD_H1, 20, 0);
   double ema20_5   = ML_EMA(sym, PERIOD_H1, 20, 5);
   f[2]  = (float)MathMax(-2.0, MathMin(2.0, (atr > 0) ? (ema20_now - ema20_5) / atr : 0.0));

   double ema50h4_now = ML_EMA(sym, PERIOD_H4, 50, 0);
   double ema50h4_5   = ML_EMA(sym, PERIOD_H4, 50, 5);
   double atrH4       = ML_ATR(sym, PERIOD_H4, 14);
   f[3]  = (float)MathMax(-2.0, MathMin(2.0, (atrH4 > 0) ? (ema50h4_now - ema50h4_5) / atrH4 : 0.0));

   double ema200d1_now = ML_EMA(sym, PERIOD_D1, 200, 0);
   double ema200d1_5   = ML_EMA(sym, PERIOD_D1, 200, 5);
   double atrD1        = ML_ATR(sym, PERIOD_D1, 14);
   f[4]  = (float)MathMax(-2.0, MathMin(2.0, (atrD1 > 0) ? (ema200d1_now - ema200d1_5) / atrD1 : 0.0));

   double price = SymbolInfoDouble(sym, SYMBOL_BID);
   f[5]  = (float)MathMax(-10.0, MathMin(10.0, (atr > 0) ? (price - ema200d1_now) / atr : 0.0));
   f[6]  = (float)MathMin(0.10, ML_BBWidth(sym, PERIOD_H1));
   f[7]  = (float)MathMin(2.0, ML_ADRFillPct(sym));

   double h1Range = iHigh(sym, PERIOD_H1, 1) - iLow(sym, PERIOD_H1, 1);
   f[8]  = (float)MathMin(5.0, (atr > 0) ? h1Range / atr : 1.0);

   // Count consecutive same-direction H1 bars (last 20)
   int sameDir = 0;
   int refDir = (iClose(sym, PERIOD_H1, 1) > iOpen(sym, PERIOD_H1, 1)) ? 1 : -1;
   for(int i = 1; i <= 20; i++) {
      int barDir = (iClose(sym, PERIOD_H1, i) > iOpen(sym, PERIOD_H1, i)) ? 1 : -1;
      if(barDir == refDir) sameDir++;
      else break;
   }
   f[9]  = (float)(sameDir / 20.0);
   f[10] = (float)(ML_RSI(sym, PERIOD_H1, 14) / 100.0);
   f[11] = (float)(ML_RSI(sym, PERIOD_H4, 14) / 100.0);
   f[12] = (float)(ML_RSI(sym, PERIOD_D1,  14) / 100.0);

   // Volume trend 10b: avg vol last 10 vs prev 10
   double avgVolLast10 = ML_AvgVolume(sym, PERIOD_H1, 10, 1);
   double avgVolPrev10 = ML_AvgVolume(sym, PERIOD_H1, 10, 11);
   f[13] = (float)MathMin(2.0, (avgVolPrev10 > 0) ? avgVolLast10 / avgVolPrev10 : 1.0);

   double spreadPts = SymbolInfoDouble(sym, SYMBOL_ASK) - price;
   f[14] = (float)MathMin(0.5, (atr > 0) ? spreadPts / atr : 0.0);

   // Count high-impact news in last 4 hours
   int newsCount = 0;
   for(int i = 0; i < g_NewsEventCount && i < ArraySize(g_NewsEvents); i++) {
      if(g_NewsEvents[i].impactLevel == 3 &&   // 3 = HIGH impact (Core.mqh: 3=High 2=Medium 1=Low)
         MathAbs((double)(TimeCurrent() - g_NewsEvents[i].eventTime)) <= 4 * 3600)
         newsCount++;
   }
   f[15] = (float)MathMin(5, newsCount);

   MqlDateTime dt; TimeToStruct(TimeGMT(), dt);
   f[16] = (float)(dt.day_of_week / 4.0);
   f[17] = (float)MathSin(2.0 * M_PI * dt.hour / 24.0);
   f[18] = (float)MathCos(2.0 * M_PI * dt.hour / 24.0);
   // f[19]: gold-DXY correlation placeholder — set to 0 (neutral) if DXY not available
   f[19] = 0.0f;
}

double ML02_GetRegimeScore() {
   g_ML02_VetoActive = false;

   if(!g_ML02_Online || g_ML02_Handle == INVALID_HANDLE) return 0.0;

   float inputs[];
   ML02_BuildFeatures(inputs);

   float outputs[ML02_OUTPUTS];
   if(!OnnxRun(g_ML02_Handle, ONNX_DEFAULT, inputs, outputs)) {
      Log_Add(LOG_WARNING, "🧠 [ML-02] Inference failed — score=0, no veto");
      return 0.0;
   }

   // Argmax → regime class
   int   regime     = 0;
   float maxProb    = outputs[0];
   for(int i = 1; i < ML02_OUTPUTS; i++) {
      if(outputs[i] > maxProb) { maxProb = outputs[i]; regime = i; }
   }
   g_ML02_CurrentRegime = regime;
   g_ML02_RegimeConf    = (double)maxProb;

   // ML-06 Platt calibration on regime confidence
   double calibConf = 1.0 / (1.0 + MathExp(-(ML06_A_ML02 * g_ML02_RegimeConf + ML06_B_ML02)));

   // Compute score and check veto
   double score = 0.0;
   switch(regime) {
      case ML02_TRENDING_FAV:
         score = +15.0; break;
      case ML02_RANGING_NORM:
         score = +10.0; break;
      case ML02_TRENDING_ADV:
         score = -15.0;
         if(calibConf > 0.75) {
            g_ML02_VetoActive  = true;
            g_ML_LastVetoReason= "ML-02 VETO: " + g_ML02_RegimeNames[regime] +
                                 " (" + DoubleToString(calibConf * 100, 1) + "%)";
            Log_Add(LOG_WARNING, "🚫 " + g_ML_LastVetoReason);
            TG_SendMessage("⚠️ ML-02 VETO: Trending Adverse regime detected. New entries blocked.", false);
         }
         break;
      case ML02_HIGH_VOL:
         score = -10.0; break;
      case ML02_EXTREME_VOL:
         score = -30.0;
         g_ML02_VetoActive  = true;
         g_ML_LastVetoReason= "ML-02 VETO: EXTREME_VOLATILITY (always active)";
         Log_Add(LOG_WARNING, "🚫 " + g_ML_LastVetoReason);
         TG_SendMessage("⚠️ ML-02 VETO: Extreme Volatility regime. All new entries blocked.", false);
         break;
   }

   Log_Add(LOG_DEBUG, StringFormat(
      "🧠 [ML-02] Regime: %s | Conf: %.1f%% | Score: %.1f | Veto: %s",
      g_ML02_RegimeNames[regime], calibConf * 100.0, score,
      g_ML02_VetoActive ? "YES" : "NO"));

   return score;
}

//════════════════════════════════════════════════════════════════════
//  SECTION 6 — ML-03: ENTRY TIMING OPTIMIZER
//  ONNX LSTM | 20 bars × 8 features = 160-element flat input
//  Output: float[1,5] → P_now / P_wait1 / P_wait2 / P_wait4 / P_wait8
//  Score: 0 to +8 (timing only — never blocks, only delays)
//════════════════════════════════════════════════════════════════════

bool ML03_Init() {
   g_ML03_Handle = OnnxCreate(ML03_ONNX_FILE, ONNX_DEFAULT);
   if(g_ML03_Handle == INVALID_HANDLE) {
      Log_Add(LOG_WARNING, "🧠 [ML-03] ONNX file not found: " + ML03_ONNX_FILE +
              " — score=0, timing deferred to rule-based");
      g_ML03_Online = false;
      return false;
   }
   // LSTM requires 3-D input: [batch=1, seq=20, feat=8]
   long inputShape[] = {1, ML03_SEQ, ML03_FEAT};
   if(!OnnxSetInputShape(g_ML03_Handle, 0, inputShape)) {
      Log_Add(LOG_WARNING, "🧠 [ML-03] Failed to set input shape — going offline");
      OnnxRelease(g_ML03_Handle);
      g_ML03_Handle = INVALID_HANDLE;
      g_ML03_Online = false;
      return false;
   }
   g_ML03_Online = true;
   Log_Add(LOG_INFO, "🧠 [ML-03] Entry Timing Optimizer loaded ✅");
   return true;
}

void ML03_BuildFeatures(float &f[]) {
   // 20 bars × 8 features = 160 floats (flat row-major for LSTM)
   ArrayResize(f, ML03_SEQ * ML03_FEAT);
   string sym = _Symbol;
   // Anchor normalisation: close of 21 bars ago
   double anchor = iClose(sym, PERIOD_H1, ML03_SEQ + 1);
   if(anchor <= 0) anchor = SymbolInfoDouble(sym, SYMBOL_BID);
   double avgVol20 = ML_AvgVolume(sym, PERIOD_H1, 20, 1);
   if(avgVol20 <= 0) avgVol20 = 1.0;

   for(int t = 0; t < ML03_SEQ; t++) {
      // bar index (1 = most recent closed bar, 20 = 20 bars ago)
      int bar = ML03_SEQ - t;   // fills oldest first for LSTM sequence order
      double barOpen  = iOpen(sym,   PERIOD_H1, bar);
      double barHigh  = iHigh(sym,   PERIOD_H1, bar);
      double barLow   = iLow(sym,    PERIOD_H1, bar);
      double barClose = iClose(sym,  PERIOD_H1, bar);
      double barVol   = (double)iVolume(sym, PERIOD_H1, bar);
      double barATR   = ML_ATR(sym, PERIOD_H1, 14, bar);
      if(barATR <= 0) barATR = 1.0;
      double barSpread= SymbolInfoDouble(sym, SYMBOL_ASK) - SymbolInfoDouble(sym, SYMBOL_BID);
      double barRSI   = ML_RSI(sym, PERIOD_H1, 14, bar);

      int base = t * ML03_FEAT;
      f[base + 0] = (float)((anchor > 0) ? barOpen  / anchor : 1.0f);
      f[base + 1] = (float)((anchor > 0) ? barHigh  / anchor : 1.0f);
      f[base + 2] = (float)((anchor > 0) ? barLow   / anchor : 1.0f);
      f[base + 3] = (float)((anchor > 0) ? barClose / anchor : 1.0f);
      f[base + 4] = (float)MathMin(5.0, (avgVol20 > 0) ? barVol / avgVol20 : 1.0);
      f[base + 5] = (float)MathMin(3.0, (barATR   > 0) ? (barHigh - barLow) / barATR : 1.0);
      f[base + 6] = (float)MathMin(0.5, (barATR   > 0) ? barSpread / barATR : 0.0);
      f[base + 7] = (float)(barRSI / 100.0);
   }
}

double ML03_GetTimingScore() {
   g_ML03_DelayRecommended = false;
   g_ML03_RecommendedWait  = 0;

   if(!g_ML03_Online || g_ML03_Handle == INVALID_HANDLE) return 0.0;

   float inputs[];
   ML03_BuildFeatures(inputs);

   float outputs[ML03_OUTPUTS];
   if(!OnnxRun(g_ML03_Handle, ONNX_DEFAULT, inputs, outputs)) {
      Log_Add(LOG_WARNING, "🧠 [ML-03] Inference failed — score=0");
      return 0.0;
   }

   // Identify highest-probability class
   int   bestClass = 0;
   float bestProb  = outputs[0];
   for(int i = 1; i < ML03_OUTPUTS; i++) {
      if(outputs[i] > bestProb) { bestProb = outputs[i]; bestClass = i; }
   }

   // P_now special case
   if(bestClass == ML03_NOW && (double)outputs[ML03_NOW] > 0.60) {
      Log_Add(LOG_DEBUG, StringFormat("🧠 [ML-03] Enter NOW (P=%.2f) → +8", outputs[ML03_NOW]));
      return 8.0;
   }

   // Delay cases
   static int waitBarsForClass[5] = {0, 1, 2, 4, 8};
   int wait = waitBarsForClass[bestClass];
   if(wait > 0) {
      g_ML03_DelayRecommended = true;
      g_ML03_WaitBarsLeft     = MathMin(wait, ML03_WAIT_BARS_MAX);
      g_ML03_RecommendedWait  = g_ML03_WaitBarsLeft;
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [ML-03] Delay recommended: wait %d H1 bar(s) before entry", wait));
   }

   double score = 0.0;
   switch(bestClass) {
      case ML03_NOW:    score = 8.0; break;
      case ML03_WAIT1:  score = 4.0; break;
      case ML03_WAIT2:  score = 2.0; break;
      case ML03_WAIT4:  score = 0.0; break;
      case ML03_WAIT8:  score = 0.0; break;
   }
   return score;
}

// Called from EntryEngine_ExecuteSignal before firing — checks if timing delay is active
bool ML03_IsDelayActive() {
   if(!EnableMLEngine)           return false;
   if(!g_ML03_DelayRecommended)  return false;
   if(g_ML03_WaitBarsLeft <= 0)  { g_ML03_DelayRecommended = false; return false; }
   return true;
}

// Called on each new H1 bar close to decrement wait counter
void ML03_OnNewBar() {
   if(g_ML03_WaitBarsLeft > 0) {
      g_ML03_WaitBarsLeft--;
      if(g_ML03_WaitBarsLeft == 0) {
         g_ML03_DelayRecommended = false;
         Log_Add(LOG_INFO, "🧠 [ML-03] Entry timing delay expired — signal re-evaluated");
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  SECTION 7 — ML-04: SR LEVEL RELIABILITY PREDICTOR
//  ONNX XGBoost | 18 features | output: float[1,1] → P_reliable
//  Score: −8 to +8
//════════════════════════════════════════════════════════════════════

bool ML04_Init() {
   g_ML04_Handle = OnnxCreate(ML04_ONNX_FILE, ONNX_DEFAULT);
   if(g_ML04_Handle == INVALID_HANDLE) {
      Log_Add(LOG_WARNING, "🧠 [ML-04] ONNX file not found: " + ML04_ONNX_FILE +
              " — score=0, trading unaffected");
      g_ML04_Online = false;
      return false;
   }
   long inputShape[] = {1, ML04_FEATURES};
   if(!OnnxSetInputShape(g_ML04_Handle, 0, inputShape)) {
      Log_Add(LOG_WARNING, "🧠 [ML-04] Failed to set input shape — going offline");
      OnnxRelease(g_ML04_Handle);
      g_ML04_Handle = INVALID_HANDLE;
      g_ML04_Online = false;
      return false;
   }
   g_ML04_Online = true;
   Log_Add(LOG_INFO, "🧠 [ML-04] SR Level Reliability Predictor loaded ✅");
   return true;
}

void ML04_BuildFeatures(float &f[]) {
   ArrayResize(f, ML04_FEATURES);
   string sym = _Symbol;
   double atr = (g_CurrentATR > 0) ? g_CurrentATR : ML_ATR(sym, PERIOD_H1, 14);
   double atrAtDetect = atr;  // Approximation (ideal: stored at level detection time)

   // Average volume quality at touches (approximated via recent vol ratio)
   double volAtTouch = ML_VolumeRatio50(sym, PERIOD_H1);

   f[0]  = (float)(MathMin(g_ML_LevelTouchCount, 10) / 10.0);
   f[1]  = (float)MathMin(2.0, volAtTouch);
   f[2]  = (float)(MathMin(g_ML_LevelAgeHours, 720.0) / 720.0);
   // Count TFs confirming level (from ConfluenceCount approximation)
   f[3]  = (float)(MathMin(g_ML_ConfluenceCount, 4) / 4.0);
   // Cluster width: approximate as 0.5 × ATR
   f[4]  = (float)(MathMin(0.5 * atr / MathMax(atr, 0.001), 1.0));
   // Pivot proximity: 1 if within 0.5×ATR of daily pivot
   double price = SymbolInfoDouble(sym, SYMBOL_BID);
   double pivot = ML_DailyPivot(sym);
   f[5]  = (float)((MathAbs(price - pivot) <= 0.5 * atr) ? 1.0 : 0.0);
   // Round-number proximity: $50 levels (XAUUSD context) or 100-pip for FX
   double roundLevel = MathRound(price / 50.0) * 50.0;
   f[6]  = (float)((MathAbs(price - roundLevel) <= 5.0) ? 1.0 : 0.0);
   f[7]  = (float)MathMax(0.0, MathMin(1.0, g_ML_PriorSuccessRate));
   f[8]  = (float)g_ML_LevelType;
   f[9]  = (float)MathMax(0.5, MathMin(2.0, (atr > 0) ? atrAtDetect / atr : 1.0));
   f[10] = (float)g_ML02_CurrentRegime;       // regime at detection time (approx current)
   f[11] = 0.5f;                              // Days since last success: default neutral
   f[12] = (float)((ML_EMAAlignment(sym, PERIOD_H1) + 1) / 2.0);  // Map −1..+1 → 0..1
   f[13] = (float)MathMin(5.0, ML_VolumeRatio50(sym, PERIOD_H1));
   f[14] = (float)MathMin(10.0, g_ML_LevelDistATR);
   f[15] = 0.2f;                              // Competing levels: placeholder neutral
   f[16] = (float)(MathMin(g_ML_BreachCount, 3) / 3.0);
   f[17] = (float)(MathMin(g_ML_HoursSinceBreached, 720.0) / 720.0);
}

double ML04_GetLevelScore() {
   if(!g_ML04_Online || g_ML04_Handle == INVALID_HANDLE) return 0.0;

   float inputs[];
   ML04_BuildFeatures(inputs);

   float outputs[ML04_OUTPUTS];
   if(!OnnxRun(g_ML04_Handle, ONNX_DEFAULT, inputs, outputs)) {
      Log_Add(LOG_WARNING, "🧠 [ML-04] Inference failed — score=0");
      return 0.0;
   }

   double P_reliable = (double)outputs[0];
   // ML-06 Platt calibration
   P_reliable = 1.0 / (1.0 + MathExp(-(ML06_A_ML04 * P_reliable + ML06_B_ML04)));

   if(P_reliable >= 0.85) return  8.0;
   if(P_reliable >= 0.70) return  4.0;
   if(P_reliable >= 0.55) return  0.0;
   if(P_reliable >= 0.40) return -4.0;
   return -8.0;
}

//════════════════════════════════════════════════════════════════════
//  SECTION 8 — ML-05: VOLATILITY FORECAST ENGINE
//  ONNX GRU/EWMA hybrid | 10 bars × 6 features = 60-element input
//  Output: float[1,1] → predicted next-bar ATR
//  Does NOT contribute to ML Score — overrides grid/TP params directly
//════════════════════════════════════════════════════════════════════

bool ML05_Init() {
   g_ML05_Handle = OnnxCreate(ML05_ONNX_FILE, ONNX_DEFAULT);
   if(g_ML05_Handle == INVALID_HANDLE) {
      Log_Add(LOG_WARNING, "🧠 [ML-05] ONNX file not found: " + ML05_ONNX_FILE +
              " — volatility forecast disabled, using ATR fallback");
      g_ML05_Online    = false;
      g_ML05_PredictedATR = g_CurrentATR;
      return false;
   }
   long inputShape[] = {1, ML05_SEQ, ML05_FEAT};
   if(!OnnxSetInputShape(g_ML05_Handle, 0, inputShape)) {
      Log_Add(LOG_WARNING, "🧠 [ML-05] Failed to set input shape — going offline");
      OnnxRelease(g_ML05_Handle);
      g_ML05_Handle = INVALID_HANDLE;
      g_ML05_Online = false;
      g_ML05_PredictedATR = g_CurrentATR;
      return false;
   }
   g_ML05_Online = true;
   Log_Add(LOG_INFO, "🧠 [ML-05] Volatility Forecast Engine loaded ✅");
   return true;
}

void ML05_BuildFeatures(float &f[]) {
   ArrayResize(f, ML05_SEQ * ML05_FEAT);
   string sym     = _Symbol;
   double atr     = (g_CurrentATR > 0) ? g_CurrentATR : ML_ATR(sym, PERIOD_H1, 14);
   double avgATR  = ML_AvgATR(sym, PERIOD_H1, 14, 20);
   if(avgATR <= 0) avgATR = atr;
   double avgVol50 = ML_AvgVolume(sym, PERIOD_H1, 50, 1);
   if(avgVol50 <= 0) avgVol50 = 1.0;

   for(int t = 0; t < ML05_SEQ; t++) {
      int bar = ML05_SEQ - t;
      double barAtr    = ML_ATR(sym, PERIOD_H1, 14, bar);
      if(barAtr <= 0) barAtr = atr;
      double barRange  = iHigh(sym, PERIOD_H1, bar) - iLow(sym, PERIOD_H1, bar);
      double barVol    = (double)iVolume(sym, PERIOD_H1, bar);
      double barSpread = SymbolInfoDouble(sym, SYMBOL_ASK) - SymbolInfoDouble(sym, SYMBOL_BID);
      double barRSI    = ML_RSI(sym, PERIOD_H1, 14, bar);
      double barRSI5   = ML_RSI(sym, PERIOD_H1, 14, bar + 5);

      int base = t * ML05_FEAT;
      f[base + 0] = (float)MathMin(3.0, (barAtr   > 0) ? barRange / barAtr : 1.0);
      f[base + 1] = (float)MathMax(0.3, MathMin(3.0, (avgATR > 0) ? barAtr / avgATR : 1.0));
      f[base + 2] = (float)MathMin(5.0, (avgVol50 > 0) ? barVol / avgVol50 : 1.0);
      f[base + 3] = (float)MathMin(0.5, (barAtr   > 0) ? barSpread / barAtr : 0.0);
      f[base + 4] = (float)(g_NewsBlockActive ? 1.0f : 0.0f);
      // RSI gradient: (rsi_now − rsi_5bars) / 50  — normalised rate of change
      f[base + 5] = (float)MathMax(-1.0, MathMin(1.0, (barRSI - barRSI5) / 50.0));
   }
}

void ML05_UpdatePrediction() {
   // Always maintain a prediction (fallback to current ATR if model offline)
   if(!g_ML05_Online || g_ML05_Handle == INVALID_HANDLE) {
      g_ML05_PredictedATR = (g_CurrentATR > 0) ? g_CurrentATR : 1.0;
      return;
   }

   float inputs[];
   ML05_BuildFeatures(inputs);

   float outputs[ML05_OUTPUTS];
   if(!OnnxRun(g_ML05_Handle, ONNX_DEFAULT, inputs, outputs)) {
      Log_Add(LOG_WARNING, "🧠 [ML-05] Inference failed — using current ATR as prediction");
      g_ML05_PredictedATR = g_CurrentATR;
      return;
   }

   double predicted = (double)outputs[0];
   // Sanity bounds: predicted ATR must be within 20% to 500% of current ATR
   double minATR = g_CurrentATR * 0.20;
   double maxATR = g_CurrentATR * 5.00;
   g_ML05_PredictedATR = MathMax(minATR, MathMin(maxATR, predicted));

   Log_Add(LOG_DEBUG, StringFormat(
      "🧠 [ML-05] Predicted ATR: %.5f (current: %.5f, ratio: %.2f)",
      g_ML05_PredictedATR, g_CurrentATR,
      (g_CurrentATR > 0) ? g_ML05_PredictedATR / g_CurrentATR : 0.0));
}

// Apply ML-05 volatility override to grid spacing and TP
// Called from GridEngine_OnTick and ExitEngine when EnableML05Override=true
void ML05_ApplyOverride() {
   if(!EnableMLEngine || !EnableML05Override) return;
   if(g_ML05_PredictedATR <= 0) return;

   double dynamicSpacing = g_ML05_PredictedATR * (double)ATRGridFactor;
   double dynamicSpacingPips = (g_PipSize > 0) ? dynamicSpacing / g_PipSize : 0;

   // Enforce adaptive bounds from B7-EXT parameters
   int spacingPips = (int)MathRound(dynamicSpacingPips);
   spacingPips = MathMax(GRID_ADAPTIVE_MIN, MathMin(GRID_ADAPTIVE_MAX, spacingPips));

   if(spacingPips != g_P_GridSpacing) {
      g_P_GridSpacing = spacingPips;
      Log_Add(LOG_INFO, StringFormat(
         "🧠 [ML-05] Dynamic grid spacing updated: %d pips (ATR=%.5f × %.2f)",
         g_P_GridSpacing, g_ML05_PredictedATR, (double)ATRGridFactor));
   }

   // Dynamic TP (use same factor scale as grid)
   double tpFactor = 0.35;  // TP factor = 35% of ATR
   double dynamicTPpips = (g_PipSize > 0)
      ? (g_ML05_PredictedATR * tpFactor) / g_PipSize : 0;
   int tpPips = (int)MathRound(dynamicTPpips);
   tpPips = MathMax(TP_ADAPTIVE_MIN, MathMin(TP_ADAPTIVE_MAX, tpPips));

   if(tpPips != g_P_TakeProfit) {
      g_P_TakeProfit = tpPips;
      Log_Add(LOG_DEBUG, StringFormat(
         "🧠 [ML-05] Dynamic TP updated: %d pips", g_P_TakeProfit));
   }

   // Extreme volatility warning
   double atrRatio = (g_CurrentATR > 0) ? g_ML05_PredictedATR / g_CurrentATR : 1.0;
   if(atrRatio > 2.5) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [ML-05] HIGH VOLATILITY PREDICTED: ATR ratio=%.2f", atrRatio));
   }
}

// Accessor for Dashboard / AnalysisEngine
double ML05_GetPredictedATR() { return g_ML05_PredictedATR; }

//════════════════════════════════════════════════════════════════════
//  SECTION 9 — ML-06: STATISTICAL CALIBRATION LAYER (pure MQL5)
//  Platt scaling for ML-01, ML-02, ML-04
//  Parameters updated after each monthly retraining cycle
//════════════════════════════════════════════════════════════════════

// Platt scaling: sigmoid(A × raw_score + B)
double ML06_Calibrate(double rawProb, double A, double B) {
   double logit = A * rawProb + B;
   return 1.0 / (1.0 + MathExp(-logit));
}

//════════════════════════════════════════════════════════════════════
//  SECTION 10 — ML-07: CROSS-PAIR CORRELATION GUARD (pure MQL5)
//  Pearson rolling window (30-day and 7-day) across monitored pairs
//  VETO if adverse correlation detected with open cross-pair position
//════════════════════════════════════════════════════════════════════

// Compute Pearson correlation coefficient between two price series
double ML07_PearsonCorr(const double &series1[], const double &series2[], int period) {
   if(ArraySize(series1) < period || ArraySize(series2) < period) return 0.0;

   double mean1 = 0.0, mean2 = 0.0;
   for(int i = 0; i < period; i++) { mean1 += series1[i]; mean2 += series2[i]; }
   mean1 /= period; mean2 /= period;

   double cov = 0.0, var1 = 0.0, var2 = 0.0;
   for(int i = 0; i < period; i++) {
      double d1 = series1[i] - mean1;
      double d2 = series2[i] - mean2;
      cov  += d1 * d2;
      var1 += d1 * d1;
      var2 += d2 * d2;
   }
   double denom = MathSqrt(var1 * var2);
   return (denom > 1e-10) ? cov / denom : 0.0;
}

// Update the correlation matrix (called every H4 bar close)
void ML07_UpdateMatrix() {
   string monitoredPairs[] = {"EURUSD","GBPUSD","USDJPY","USDCHF","XAUUSD"};
   int nPairs = ArraySize(monitoredPairs);

   g_ML07_MatrixSize = 0;
   for(int i = 0; i < nPairs && g_ML07_MatrixSize < ML07_PAIRS_MAX; i++) {
      for(int j = i + 1; j < nPairs && g_ML07_MatrixSize < ML07_PAIRS_MAX; j++) {
         // Build H1 close series for 30 days (720 H1 bars)
         double closes1[];
         double closes2[];
         int barsNeeded = 720;
         ArrayResize(closes1, barsNeeded);
         ArrayResize(closes2, barsNeeded);

         if(CopyClose(monitoredPairs[i], PERIOD_H1, 1, barsNeeded, closes1) < barsNeeded ||
            CopyClose(monitoredPairs[j], PERIOD_H1, 1, barsNeeded, closes2) < barsNeeded) {
            g_ML07_Matrix[g_ML07_MatrixSize].pair1       = monitoredPairs[i];
            g_ML07_Matrix[g_ML07_MatrixSize].pair2       = monitoredPairs[j];
            g_ML07_Matrix[g_ML07_MatrixSize].corr30d     = 0.0;
            g_ML07_Matrix[g_ML07_MatrixSize].corr7d      = 0.0;
            g_ML07_Matrix[g_ML07_MatrixSize].lastUpdated = TimeCurrent();
            g_ML07_MatrixSize++;
            continue;
         }

         double corr30 = ML07_PearsonCorr(closes1, closes2, 720);
         // 7-day: 168 H1 bars
         double sub1[], sub2[];
         ArrayResize(sub1, 168); ArrayResize(sub2, 168);
         ArrayCopy(sub1, closes1, 0, 0, 168);
         ArrayCopy(sub2, closes2, 0, 0, 168);
         double corr7 = ML07_PearsonCorr(sub1, sub2, 168);

         g_ML07_Matrix[g_ML07_MatrixSize].pair1       = monitoredPairs[i];
         g_ML07_Matrix[g_ML07_MatrixSize].pair2       = monitoredPairs[j];
         g_ML07_Matrix[g_ML07_MatrixSize].corr30d     = corr30;
         g_ML07_Matrix[g_ML07_MatrixSize].corr7d      = corr7;
         g_ML07_Matrix[g_ML07_MatrixSize].lastUpdated = TimeCurrent();
         g_ML07_MatrixSize++;
      }
   }
   g_ML07_LastUpdate = TimeCurrent();
}

double ML07_GetCorrelation(string pair1, string pair2) {
   for(int i = 0; i < g_ML07_MatrixSize; i++) {
      if((g_ML07_Matrix[i].pair1 == pair1 && g_ML07_Matrix[i].pair2 == pair2) ||
         (g_ML07_Matrix[i].pair1 == pair2 && g_ML07_Matrix[i].pair2 == pair1)) {
         // Weighted average: 60% recent 7-day, 40% 30-day
         return g_ML07_Matrix[i].corr30d * 0.40 + g_ML07_Matrix[i].corr7d * 0.60;
      }
   }
   return 0.0;  // Pair not monitored or data unavailable
}

bool ML07_CheckVeto(string signalDirection) {
   if(!EnableMLEngine) return false;

   // ML-07 checks cross-pair correlation across ALL broker positions, not just g_Positions[].
   // g_Positions[] only tracks this EA's positions on _Symbol.
   // Use MT5 native position API to iterate every open position across all symbols.
   int totalBrokerPos = PositionsTotal();
   if(totalBrokerPos == 0) return false;

   for(int i = 0; i < totalBrokerPos; i++) {
      ulong ticket = PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket)) continue;

      string otherSym = PositionGetString(POSITION_SYMBOL);
      if(otherSym == _Symbol) continue;  // Same symbol — no cross-pair issue

      double corr     = ML07_GetCorrelation(_Symbol, otherSym);
      long   posType  = PositionGetInteger(POSITION_TYPE);
      double posLots  = PositionGetDouble(POSITION_VOLUME);
      bool   adverseCorr = false;

      if(signalDirection == "BUY") {
         // Strongly negative corr with a BUY on other pair → adverse (both long, both lose together)
         if(corr < -0.75 && posType == POSITION_TYPE_BUY)  adverseCorr = true;
         // Strongly positive corr with a SELL on other pair → adverse
         if(corr > +0.75 && posType == POSITION_TYPE_SELL) adverseCorr = true;
      } else { // SELL
         if(corr < -0.75 && posType == POSITION_TYPE_SELL) adverseCorr = true;
         if(corr > +0.75 && posType == POSITION_TYPE_BUY)  adverseCorr = true;
      }

      if(adverseCorr && posLots >= MinCrossPairExposureToVeto) {
         g_ML_LastVetoReason = StringFormat(
            "ML-07 VETO: Corr(%s,%s)=%.2f | %s %.2f lots adverse",
            _Symbol, otherSym, corr,
            posType == POSITION_TYPE_BUY ? "BUY" : "SELL",
            posLots);
         Log_Add(LOG_WARNING, "🚫 " + g_ML_LastVetoReason);
         return true;  // VETO
      }
   }
   return false;
}

//════════════════════════════════════════════════════════════════════
//  SECTION 11 — SCORE AGGREGATION
//  Full 7-model composite score: −30 to +30
//  Called by SignalGenerator / EntryEngine before every entry decision
//════════════════════════════════════════════════════════════════════

double ML_ComputeAggregatedScore(string direction) {
   if(!EnableMLEngine) return 0.0;

   g_ML_CallsToday++;
   g_ML_LastVetoReason = "";

   // Step 1: Regime veto check FIRST (overrides everything)
   double ml02Score = ML02_GetRegimeScore();
   if(g_ML02_VetoActive) {
      g_ML_LastScore = -30.0;
      return -30.0;   // Effectively blocks trade via score collapse
   }

   // Step 2: Cross-pair correlation veto
   if(ML07_CheckVeto(direction)) {
      g_ML_LastScore = -30.0;
      return -30.0;
   }

   // Step 3: Entry timing check — if delay recommended, defer
   double ml03Score = ML03_GetTimingScore();
   if(g_ML03_DelayRecommended) {
      // Signal deferred — re-evaluated after ML03_WaitBarsLeft bars
      g_ML_LastScore = 0.0;
      return 0.0;
   }

   // Step 4: Pattern probability (ML-01)
   double ml01Score = ML01_GetScore();

   // Step 5: SR Level reliability (ML-04)
   double ml04Score = ML04_GetLevelScore();

   // Step 6: Weighted aggregation per Part 10 spec
   //   ML-01 × 0.30 + ML-02 × 0.25 + ML-03 × 0.15 + ML-04 × 0.30
   double rawScore = (ml01Score * 0.30) +
                     (ml02Score * 0.25) +
                     (ml03Score * 0.15) +
                     (ml04Score * 0.30);

   // Step 7: ML-06 calibration — normalise raw score to [−30, +30]
   double calibrated = ML06_Calibrate(rawScore / 30.0, -2.1, 1.0) * 60.0 - 30.0;
   calibrated = MathMax(-30.0, MathMin(30.0, calibrated));

   g_ML_LastScore = calibrated;

   Log_Add(LOG_DEBUG, StringFormat(
      "🧠 [ML] Score | ML01=%.1f ML02=%.1f ML03=%.1f ML04=%.1f"
      " | Raw=%.1f Calibrated=%.1f | Dir=%s",
      ml01Score, ml02Score, ml03Score, ml04Score,
      rawScore, calibrated, direction));

   return calibrated;
}

// Quick accessors for Dashboard and Telegram
bool   ML_IsVetoActive()    { return EnableMLEngine && (g_ML02_VetoActive || false); }
string ML_GetVetoReason()   { return g_ML_LastVetoReason; }
double ML_GetLastScore()    { return g_ML_LastScore; }
int    ML_GetRegime()       { return g_ML02_CurrentRegime; }
string ML_GetRegimeName()   { return g_ML02_RegimeNames[g_ML02_CurrentRegime]; }
bool   ML_IsTimingDelay()   { return g_ML03_DelayRecommended; }
int    ML_GetWaitBarsLeft() { return g_ML03_WaitBarsLeft; }

// ── AI Engine interface (Sprint 12 — Strict AI/ML Separation) ────────────
// Called by AIEngine_GetMLScore() to retrieve directional probability 0.0–1.0.
// ML_ComputeAggregatedScore returns -30..+30; normalised: prob=(raw+30)/60.
// Returns 0.5 (neutral) when MLEngine is disabled (AUTH-12: no halt on miss).
double ML_GetBuyScore() {
   if(!EnableMLEngine) return 0.5;
   double raw = ML_ComputeAggregatedScore("BUY");
   return MathMax(0.0, MathMin(1.0, (raw + 30.0) / 60.0));
}
double ML_GetSellScore() {
   if(!EnableMLEngine) return 0.5;
   double raw = ML_ComputeAggregatedScore("SELL");
   return MathMax(0.0, MathMin(1.0, (raw + 30.0) / 60.0));
}
double ML_GetRegimeScore(int direction = 0) {
   // Returns ML-02 regime confidence score (0.0–1.0) for the requested direction.
   // Uses ML02's own regime constants (separate from Core.mqh ENUM_SK_MARKET_REGIME):
   //   ML02_TRENDING_FAV (0) — regime favors continuation → good for direction-aligned entries
   //   ML02_RANGING_NORM (1) — flat market → neutral 0.5
   //   ML02_TRENDING_ADV (2) — regime adverse to continuation → lower entry quality
   //   ML02_HIGH_VOL     (3) — elevated volatility → cautious 0.35
   //   ML02_EXTREME_VOL  (4) — extreme volatility → very low 0.10
   // AUTH-12: returns 0.5 (neutral) when MLEngine disabled — no trading halt.
   // NOTE: TRENDING_FAV/ADV are relative to current trend, not absolute BUY/SELL.
   //       AIEngine uses g_Regime (Core.mqh) for absolute direction; this adds a
   //       quality-of-trend bonus (how strong the trend is), used at weight ×10 points.
   if(!EnableMLEngine) return 0.5;
   int regime = g_ML02_CurrentRegime;
   double conf = g_ML02_RegimeConf;  // 0.0–1.0 classifier confidence
   // Favorable trending — regime supports current trend direction
   if(regime == ML02_TRENDING_FAV) return MathMax(0.5, conf);
   // Normal ranging — neutral for both directions
   if(regime == ML02_RANGING_NORM) return 0.5;
   // Adverse trending — regime opposes current trend (counter-trend setup risk)
   if(regime == ML02_TRENDING_ADV) return MathMax(0.0, 0.5 - conf);
   // High / Extreme volatility — risky but tradeable (reduced quality score)
   if(regime == ML02_HIGH_VOL)     return 0.35;
   if(regime == ML02_EXTREME_VOL)  return 0.10;
   return 0.5; // unknown regime → neutral
}

//════════════════════════════════════════════════════════════════════
//  SECTION 12 — DIAGNOSTIC QUERY FUNCTIONS
//  Used by Dashboard (Panel 10), Telegram /mlstatus, AnalysisEngine
//════════════════════════════════════════════════════════════════════

string ML_GetStatusSummary() {
   if(!EnableMLEngine) return "ML ENGINE: DISABLED";
   return StringFormat(
      "ML ENGINE | Score=%.1f | Regime=%s (%.0f%%) | Veto=%s"
      " | ML01=%s ML02=%s ML03=%s ML04=%s ML05=%s | Calls=%d",
      g_ML_LastScore,
      g_ML02_RegimeNames[g_ML02_CurrentRegime],
      g_ML02_RegimeConf * 100.0,
      ML_IsVetoActive() ? "YES" : "no",
      g_ML01_Online ? "✅" : "❌",
      g_ML02_Online ? "✅" : "❌",
      g_ML03_Online ? "✅" : "❌",
      g_ML04_Online ? "✅" : "❌",
      g_ML05_Online ? "✅" : "❌",
      g_ML_CallsToday);
}

//════════════════════════════════════════════════════════════════════
//  SECTION 13 — LIFECYCLE FUNCTIONS
//════════════════════════════════════════════════════════════════════

//────────────────────────────────────────────────────────────────────
//  ML_InitAllModels — Called from OnInit()
//  Attempts to load all ONNX models. EA starts regardless of failures.
//  One or more failing means that model's score=0 (neutral contribution).
//────────────────────────────────────────────────────────────────────
bool ML_InitAllModels() {
   // ML-06 and ML-07 require no ONNX loading
   Log_Add(LOG_INFO, "🧠 [ML] Initialising ML Intelligence Engine...");

   bool ml01 = ML01_Init();
   bool ml02 = ML02_Init();
   bool ml03 = ML03_Init();
   bool ml04 = ML04_Init();
   bool ml05 = ML05_Init();
   // ML-06: pure math constants — always available
   // ML-07: initialise correlation matrix (statically allocated — no ArrayResize needed)
   g_ML07_MatrixSize = 0;
   ML07_UpdateMatrix();

   int onlineCount = (ml01?1:0) + (ml02?1:0) + (ml03?1:0) + (ml04?1:0) + (ml05?1:0);

   if(onlineCount < 5) {
      string offlineList = "";
      if(!ml01) offlineList += "ML-01 ";
      if(!ml02) offlineList += "ML-02 ";
      if(!ml03) offlineList += "ML-03 ";
      if(!ml04) offlineList += "ML-04 ";
      if(!ml05) offlineList += "ML-05 ";
      Log_Add(LOG_WARNING, StringFormat(
         "🧠 [ML] %d/5 ONNX models online | Offline: %s"
         " | Offline models contribute score=0 (neutral)",
         onlineCount, StringTrimRight(offlineList)));
      TG_SendMessage(StringFormat(
         "⚠️ ML Engine: %d/5 models online. Offline: %s"
         "\nTrading continues with partial ML.", onlineCount, StringTrimRight(offlineList)), false);
   } else {
      Log_Add(LOG_INFO, "🧠 [ML] All 5 ONNX models online ✅ + ML-06 (Platt) + ML-07 (Pearson)");
   }

   // Initial volatility prediction
   ML05_UpdatePrediction();

   UE_RegisterModule("MLEngine", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "🧠 [ML] Initialisation complete | EnableML=%s | ML05Override=%s",
      EnableMLEngine ? "YES" : "NO",
      EnableML05Override ? "YES" : "NO"));

   return true;  // Always returns true — EA never fails because of ML
}

//────────────────────────────────────────────────────────────────────
//  ML_OnNewBar — Called from OnTick new-bar block (PERIOD_H1 minimum)
//  Updates ML-05 prediction, decrements ML-03 wait timer,
//  refreshes ML-07 correlation matrix every H4 close.
//────────────────────────────────────────────────────────────────────
void ML_OnNewBar() {
   if(!EnableMLEngine) return;

   // Update volatility forecast (every H1 bar)
   ML05_UpdatePrediction();
   if(EnableML05Override) ML05_ApplyOverride();

   // Decrement ML-03 wait bars counter
   ML03_OnNewBar();

   // Refresh correlation matrix every H4 bar (≈ every 4 H1 bars)
   // Simple gate: update if last update was > 3.5 hours ago
   if(TimeCurrent() - g_ML07_LastUpdate > 3 * 3600 + 1800) {
      ML07_UpdateMatrix();
      Log_Add(LOG_DEBUG, StringFormat(
         "🧠 [ML-07] Correlation matrix refreshed | Pairs: %d", g_ML07_MatrixSize));
   }
}

//────────────────────────────────────────────────────────────────────
//  ML_DailyReset — Called from EntryEngine_DailyReset() (OnTimer daily)
//────────────────────────────────────────────────────────────────────
void ML_DailyReset() {
   g_ML_CallsToday = 0;
   Log_Add(LOG_INFO, "🧠 [ML] Daily counters reset");
}

//────────────────────────────────────────────────────────────────────
//  ML_Deinit — Called from OnDeinit()
//  Releases all ONNX handles gracefully
//────────────────────────────────────────────────────────────────────
void ML_Deinit() {
   if(g_ML01_Handle != INVALID_HANDLE) { OnnxRelease(g_ML01_Handle); g_ML01_Handle = INVALID_HANDLE; }
   if(g_ML02_Handle != INVALID_HANDLE) { OnnxRelease(g_ML02_Handle); g_ML02_Handle = INVALID_HANDLE; }
   if(g_ML03_Handle != INVALID_HANDLE) { OnnxRelease(g_ML03_Handle); g_ML03_Handle = INVALID_HANDLE; }
   if(g_ML04_Handle != INVALID_HANDLE) { OnnxRelease(g_ML04_Handle); g_ML04_Handle = INVALID_HANDLE; }
   if(g_ML05_Handle != INVALID_HANDLE) { OnnxRelease(g_ML05_Handle); g_ML05_Handle = INVALID_HANDLE; }
   Log_Add(LOG_INFO, "🧠 [ML] All ONNX handles released");
}

#endif // SK_STOP_BOT_MLENGINE_MQH
