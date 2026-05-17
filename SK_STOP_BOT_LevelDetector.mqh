//+------------------------------------------------------------------+
//|  SK_STOP_BOT_LevelDetector.mqh                                   |
//|  🔍 Layer 2 — Multi-TF S/R Level Detection & Scoring Engine      |
//|  Sprint 2 | Build 20260505                                        |
//|  ⚡ Update-engine compatible — no recompile for param patches     |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_LEVELDETECTOR_MQH
#define SK_STOP_BOT_LEVELDETECTOR_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define LD_MAX_SWING_BARS       500    // Max bars to scan for swing highs/lows
#define LD_CLUSTER_PIPS         20     // Cluster radius for proximity grouping (pips)
#define LD_MAX_RAW_LEVELS       500    // Max raw levels before cluster merge (increased from 100 — BTCUSD M1 generates 300+ raw points per full scan)
#define LD_SCORE_TOUCH_MAX      25     // F1: Touch count contribution max
#define LD_SCORE_MTF_MAX        20     // F2: Multi-TF alignment contribution max
#define LD_SCORE_AGE_MAX        15     // F3: Level age contribution max
#define LD_SCORE_DISTANCE_MAX   15     // F4: Price-to-level distance contribution max
#define LD_SCORE_PATTERN_MAX    15     // F5: Candlestick pattern contribution max
#define LD_SCORE_VOLUME_MAX     10     // F6: Volume confirmation contribution max
#define LD_SCORE_TOTAL_MAX      100    // Normalised total (from 135-pt raw)
#define LD_PIVOT_CLASSICAL      0
#define LD_PIVOT_FIBONACCI      1
#define LD_PIVOT_CAMARILLA      2
#define LD_INVALIDATION_BREACHES 3     // Consecutive breaches to invalidate a level

//════════════════════════════════════════════════════════════════════
//  INTERNAL STRUCTS
//════════════════════════════════════════════════════════════════════

struct LD_RawLevel {
   double   price;
   int      direction;      // DIR_BUY (support) or DIR_SELL (resistance)
   int      touchCount;
   int      tfBitmap;       // Bit flags: bit0=M15, bit1=M30, bit2=H1, bit3=H4, bit4=D1
   datetime firstSeen;
   datetime lastTouched;
   double   totalRejectionPips;
   int      rawScore;       // 0–135 before normalisation
};

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════

datetime    g_LD_LastScanTime  = 0;
int         g_LD_RawCount      = 0;
LD_RawLevel g_LD_RawLevels[LD_MAX_RAW_LEVELS];

//════════════════════════════════════════════════════════════════════
//  HELPER — Timeframe index ↔ bit flag mapping
//════════════════════════════════════════════════════════════════════

int LD_TFBit(ENUM_TIMEFRAMES tf) {
   if(tf == PERIOD_M15) return 1;
   if(tf == PERIOD_M30) return 2;
   if(tf == PERIOD_H1)  return 4;
   if(tf == PERIOD_H4)  return 8;
   if(tf == PERIOD_D1)  return 16;
   return 0;
}

int LD_CountTFBits(int bitmap) {
   int count = 0;
   for(int i = 0; i < 5; i++)
      if((bitmap & (1 << i)) != 0) count++;
   return count;
}

//════════════════════════════════════════════════════════════════════
//  F1: TOUCH COUNT SCORE (0–25 pts of 135 raw)
//════════════════════════════════════════════════════════════════════
//  1 touch=5, 2=10, 3=15, 4=20, 5+=25
double LD_F1_TouchScore(int touches) {
   if(touches <= 0) return 0;
   double pts = touches * 5.0;
   return MathMin(pts, (double)LD_SCORE_TOUCH_MAX);
}

//════════════════════════════════════════════════════════════════════
//  F2: MULTI-TIMEFRAME ALIGNMENT (0–20 pts of 135 raw)
//════════════════════════════════════════════════════════════════════
//  1 TF=5, 2 TF=10, 3 TF=15, 4 TF=18, 5 TF=20
double LD_F2_MTFScore(int tfBitmap) {
   int n = LD_CountTFBits(tfBitmap);
   if(n <= 0) return 0;
   if(n == 1) return 5;
   if(n == 2) return 10;
   if(n == 3) return 15;
   if(n == 4) return 18;
   return 20;
}

//════════════════════════════════════════════════════════════════════
//  F3: LEVEL AGE (0–15 pts of 135 raw)
//════════════════════════════════════════════════════════════════════
//  Age in days: <1=5, 1–7=10, 7–30=15, 30–48=12, >48=8
//  Recent levels are more reliable than very old ones
double LD_F3_AgeScore(datetime firstSeen) {
   double ageDays = (double)(TimeCurrent() - firstSeen) / 86400.0;
   if(ageDays < 1.0)   return 5;
   if(ageDays < 7.0)   return 10;
   if(ageDays < 30.0)  return 15;
   if(ageDays < 48.0)  return 12;
   return 8; // Time-decay for very old levels
}

//════════════════════════════════════════════════════════════════════
//  F4: PRICE-TO-LEVEL DISTANCE (0–15 pts of 135 raw)
//════════════════════════════════════════════════════════════════════
//  Distance in pips: 0–10=15, 10–20=12, 20–30=8, 30–50=4, >50=0
double LD_F4_DistanceScore(double levelPrice) {
   double pip  = g_PipSize;
   if(pip <= 0) return 0;
   double bid  = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double dist = MathAbs(bid - levelPrice) / pip;
   if(dist <= 10)  return 15;
   if(dist <= 20)  return 12;
   if(dist <= 30)  return 8;
   if(dist <= 50)  return 4;
   return 0;
}

//════════════════════════════════════════════════════════════════════
//  F5: CANDLESTICK PATTERN AT LEVEL (0–15 pts of 135 raw)
//════════════════════════════════════════════════════════════════════
//  Pattern present at level on last touch = +15; recent pivot = +10; none = 0
double LD_F5_PatternScore(double levelPrice, int direction) {
   if(!EnablePatternDetection) return 0;
   double pip = g_PipSize;
   if(pip <= 0) return 0;
   // Check last 3 bars on H1 for confirmed pattern near this level
   for(int i = 1; i <= 3; i++) {
      double hi  = iHigh(_Symbol,  PERIOD_H1, i);
      double lo  = iLow(_Symbol,   PERIOD_H1, i);
      double cls = iClose(_Symbol, PERIOD_H1, i);
      double opn = iOpen(_Symbol,  PERIOD_H1, i);
      double body = MathAbs(cls - opn);
      double range = hi - lo;
      if(range <= 0) continue;
      // Near-level proximity check (within 20 pips)
      bool nearLevel = (MathAbs((direction == DIR_BUY ? lo : hi) - levelPrice) / pip) <= 20;
      if(!nearLevel) continue;
      // Hammer (bullish reversal at support): long lower wick, small body near top
      if(direction == DIR_BUY) {
         double lowerWick = opn < cls ? (opn - lo) : (cls - lo);
         if(lowerWick >= range * 0.6 && body <= range * 0.25) return 15;
      }
      // Shooting Star (bearish reversal at resistance): long upper wick, small body near bottom
      if(direction == DIR_SELL) {
         double upperWick = opn > cls ? (hi - opn) : (hi - cls);
         if(upperWick >= range * 0.6 && body <= range * 0.25) return 15;
      }
      // Engulfing pattern (simplified): body > previous bar body
      if(i > 1) {
         double prevBody = MathAbs(iClose(_Symbol, PERIOD_H1, i + 1) - iOpen(_Symbol, PERIOD_H1, i + 1));
         if(body > prevBody * 1.2) return 10;
      }
   }
   return 0;
}

//════════════════════════════════════════════════════════════════════
//  F6: VOLUME CONFIRMATION (0–10 pts of 135 raw)
//════════════════════════════════════════════════════════════════════
//  Volume on last touch > 150% average = 10; > 120% = 6; < 120% = 0
double LD_F6_VolumeScore() {
   if(!EnableVolumeConfirmCheck) return 5; // neutral if not checking
   double avg = 0;
   int bars   = 50;
   for(int i = 1; i <= bars; i++)
      avg += (double)iVolume(_Symbol, PERIOD_H1, i);
   avg /= bars;
   double lastVol = (double)iVolume(_Symbol, PERIOD_H1, 1);
   if(avg <= 0) return 0;
   double pct = (lastVol / avg) * 100.0;
   if(pct >= (double)VolumeThresholdPercent) return 10;
   if(pct >= 120.0) return 6;
   return 0;
}

//════════════════════════════════════════════════════════════════════
//  RAW SCORE → NORMALISED CONFIDENCE (0–100)
//════════════════════════════════════════════════════════════════════
//  Raw max = 25+20+15+15+15+10 = 100 (already normalised)
double LD_NormaliseScore(double rawScore) {
   return MathMin(MathMax(rawScore, 0.0), 100.0);
}

//════════════════════════════════════════════════════════════════════
//  SWING HIGH / LOW DETECTION on a given timeframe
//════════════════════════════════════════════════════════════════════

bool LD_IsSwingHigh(ENUM_TIMEFRAMES tf, int bar, int lookback = 3) {
   double hi = iHigh(_Symbol, tf, bar);
   for(int j = bar - lookback; j <= bar + lookback; j++) {
      if(j == bar) continue;
      if(j < 0) continue;
      if(iHigh(_Symbol, tf, j) >= hi) return false;
   }
   return true;
}

bool LD_IsSwingLow(ENUM_TIMEFRAMES tf, int bar, int lookback = 3) {
   double lo = iLow(_Symbol, tf, bar);
   for(int j = bar - lookback; j <= bar + lookback; j++) {
      if(j == bar) continue;
      if(j < 0) continue;
      if(iLow(_Symbol, tf, j) <= lo) return false;
   }
   return true;
}

//════════════════════════════════════════════════════════════════════
//  CLUSTER MERGE — combine raw levels within LD_CLUSTER_PIPS
//════════════════════════════════════════════════════════════════════

void LD_ClusterMerge() {
   double pip = g_PipSize;
   if(pip <= 0) return;
   // AUTH-10 Universal Asset Scaling: for high-price instruments (BTCUSD, XAUUSD) a fixed
   // 20-pip cluster radius collapses to ~$0.20 — far too tight to merge anything.
   // Use 0.5× ATR when available; fall back to pip-based constant for FX instruments.
   double clusterPrice = (g_CurrentATR > 0)
                         ? g_CurrentATR * 0.50
                         : LD_CLUSTER_PIPS * pip;
   for(int i = 0; i < g_LD_RawCount; i++) {
      if(g_LD_RawLevels[i].touchCount == 0) continue;
      for(int j = i + 1; j < g_LD_RawCount; j++) {
         if(g_LD_RawLevels[j].touchCount == 0) continue;
         if(g_LD_RawLevels[i].direction != g_LD_RawLevels[j].direction) continue;
         if(MathAbs(g_LD_RawLevels[i].price - g_LD_RawLevels[j].price) <= clusterPrice) {
            // Merge j into i (weighted average by touch count)
            double w1 = (double)g_LD_RawLevels[i].touchCount;
            double w2 = (double)g_LD_RawLevels[j].touchCount;
            g_LD_RawLevels[i].price           = (g_LD_RawLevels[i].price * w1 + g_LD_RawLevels[j].price * w2) / (w1 + w2);
            g_LD_RawLevels[i].touchCount     += g_LD_RawLevels[j].touchCount;
            g_LD_RawLevels[i].tfBitmap       |= g_LD_RawLevels[j].tfBitmap;
            g_LD_RawLevels[i].totalRejectionPips += g_LD_RawLevels[j].totalRejectionPips;
            if(g_LD_RawLevels[j].firstSeen < g_LD_RawLevels[i].firstSeen)
               g_LD_RawLevels[i].firstSeen = g_LD_RawLevels[j].firstSeen;
            if(g_LD_RawLevels[j].lastTouched > g_LD_RawLevels[i].lastTouched)
               g_LD_RawLevels[i].lastTouched = g_LD_RawLevels[j].lastTouched;
            g_LD_RawLevels[j].touchCount = 0; // Mark merged (tombstone)
         }
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  ADD RAW LEVEL to buffer (price, direction, tf)
//════════════════════════════════════════════════════════════════════

void LD_AddRaw(double price, int direction, ENUM_TIMEFRAMES tf, datetime barTime, double rejPips) {
   if(g_PipSize <= 0) return;
   // AUTH-10 Universal Asset Scaling: ATR-based cluster radius prevents buffer explosion on BTCUSD/XAUUSD
   double clusterRadius = (g_CurrentATR > 0)
                          ? g_CurrentATR * 0.50
                          : LD_CLUSTER_PIPS * g_PipSize;
   // Check for near-duplicate within cluster radius
   for(int i = 0; i < g_LD_RawCount; i++) {
      if(g_LD_RawLevels[i].direction != direction) continue;
      if(MathAbs(g_LD_RawLevels[i].price - price) <= clusterRadius) {
         g_LD_RawLevels[i].touchCount++;
         g_LD_RawLevels[i].tfBitmap      |= LD_TFBit(tf);
         g_LD_RawLevels[i].lastTouched    = barTime;
         g_LD_RawLevels[i].totalRejectionPips += rejPips;
         return;
      }
   }
   // New level slot
   if(g_LD_RawCount >= LD_MAX_RAW_LEVELS) {
      Log_Add(LOG_WARNING, "⚠️ [LD] Raw level buffer full — oldest removed");
      for(int i = 0; i < g_LD_RawCount - 1; i++) g_LD_RawLevels[i] = g_LD_RawLevels[i + 1];
      g_LD_RawCount--;
   }
   g_LD_RawLevels[g_LD_RawCount].price              = price;
   g_LD_RawLevels[g_LD_RawCount].direction          = direction;
   g_LD_RawLevels[g_LD_RawCount].touchCount         = 1;
   g_LD_RawLevels[g_LD_RawCount].tfBitmap           = LD_TFBit(tf);
   g_LD_RawLevels[g_LD_RawCount].firstSeen          = barTime;
   g_LD_RawLevels[g_LD_RawCount].lastTouched        = barTime;
   g_LD_RawLevels[g_LD_RawCount].totalRejectionPips = rejPips;
   g_LD_RawLevels[g_LD_RawCount].rawScore           = 0;
   g_LD_RawCount++;
}

//════════════════════════════════════════════════════════════════════
//  SCAN A SINGLE TIMEFRAME for swing highs (resistance) and lows (support)
//════════════════════════════════════════════════════════════════════

void LD_ScanTF(ENUM_TIMEFRAMES tf, int barsBack) {
   int bars = MathMin(barsBack, iBars(_Symbol, tf) - 5);
   for(int i = 3; i < bars; i++) {
      // Swing HIGH → resistance level
      if(LD_IsSwingHigh(tf, i)) {
         double hi  = iHigh(_Symbol, tf, i);
         double lo  = iLow(_Symbol, tf, i);
         double rej = (hi - lo) / g_PipSize;
         LD_AddRaw(hi, DIR_SELL, tf, iTime(_Symbol, tf, i), rej);
      }
      // Swing LOW → support level
      if(LD_IsSwingLow(tf, i)) {
         double hi  = iHigh(_Symbol, tf, i);
         double lo  = iLow(_Symbol, tf, i);
         double rej = (hi - lo) / g_PipSize;
         LD_AddRaw(lo, DIR_BUY, tf, iTime(_Symbol, tf, i), rej);
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  PIVOT POINT CALCULATION (Classical, Fibonacci, Camarilla)
//  AUTH-07: Fibonacci levels = 23.6, 38.2, 50.0, 61.8, 78.6
//════════════════════════════════════════════════════════════════════

void LD_AddPivots(ENUM_TIMEFRAMES tf) {
   // Use previous completed bar's H/L/C for pivot calculation
   double prevHigh  = iHigh(_Symbol,  tf, 1);
   double prevLow   = iLow(_Symbol,   tf, 1);
   double prevClose = iClose(_Symbol, tf, 1);
   datetime prevTime = iTime(_Symbol, tf, 1);
   if(prevHigh <= 0 || prevLow <= 0) return;

   double PP   = (prevHigh + prevLow + prevClose) / 3.0;
   double range = prevHigh - prevLow;

   // ── Classical Pivots ──────────────────────────────────────────
   double R1c = (2.0 * PP) - prevLow;
   double S1c = (2.0 * PP) - prevHigh;
   double R2c = PP + range;
   double S2c = PP - range;
   double R3c = prevHigh + 2.0 * (PP - prevLow);
   double S3c = prevLow  - 2.0 * (prevHigh - PP);
   LD_AddRaw(R1c, DIR_SELL, tf, prevTime, 0);
   LD_AddRaw(R2c, DIR_SELL, tf, prevTime, 0);
   LD_AddRaw(R3c, DIR_SELL, tf, prevTime, 0);
   LD_AddRaw(S1c, DIR_BUY,  tf, prevTime, 0);
   LD_AddRaw(S2c, DIR_BUY,  tf, prevTime, 0);
   LD_AddRaw(S3c, DIR_BUY,  tf, prevTime, 0);

   // ── Fibonacci Pivots (AUTH-07: 5 levels: 23.6, 38.2, 50.0, 61.8, 78.6) ──
   double fibLevels[5] = {0.236, 0.382, 0.500, 0.618, 0.786};
   for(int f = 0; f < 5; f++) {
      LD_AddRaw(PP + fibLevels[f] * range, DIR_SELL, tf, prevTime, 0);
      LD_AddRaw(PP - fibLevels[f] * range, DIR_BUY,  tf, prevTime, 0);
   }

   // ── Camarilla Pivots (H1–D1 only) ───────────────────────────
   if(tf == PERIOD_H1 || tf == PERIOD_H4 || tf == PERIOD_D1) {
      double camR4 = prevClose + range * 1.1 / 2.0;
      double camR3 = prevClose + range * 1.1 / 4.0;
      double camS3 = prevClose - range * 1.1 / 4.0;
      double camS4 = prevClose - range * 1.1 / 2.0;
      LD_AddRaw(camR4, DIR_SELL, tf, prevTime, 0);
      LD_AddRaw(camR3, DIR_SELL, tf, prevTime, 0);
      LD_AddRaw(camS3, DIR_BUY,  tf, prevTime, 0);
      LD_AddRaw(camS4, DIR_BUY,  tf, prevTime, 0);
   }
}

//════════════════════════════════════════════════════════════════════
//  FULL SCAN — runs on all enabled timeframes
//════════════════════════════════════════════════════════════════════

void LD_RunFullScan() {
   g_LD_RawCount = 0;
   ZeroMemory(g_LD_RawLevels);

   // Swing-based scan per enabled TF
   if(ScanM15) { LD_ScanTF(PERIOD_M15, 200); LD_AddPivots(PERIOD_M15); }
   if(ScanM30) { LD_ScanTF(PERIOD_M30, 200); LD_AddPivots(PERIOD_M30); }
   if(ScanH1)  { LD_ScanTF(PERIOD_H1,  300); LD_AddPivots(PERIOD_H1);  }
   if(ScanH4)  { LD_ScanTF(PERIOD_H4,  200); LD_AddPivots(PERIOD_H4);  }
   if(ScanD1)  { LD_ScanTF(PERIOD_D1,  100); LD_AddPivots(PERIOD_D1);  }

   // Cluster merge: collapse levels within 20-pip proximity
   LD_ClusterMerge();

   // Score every surviving raw level and publish to g_SRLevels[]
   double f6vol = LD_F6_VolumeScore();
   g_SRLevelCount = 0;

   for(int i = 0; i < g_LD_RawCount && g_SRLevelCount < SK_MAX_SR_LEVELS; i++) {
      if(g_LD_RawLevels[i].touchCount == 0) continue;                           // Merged tombstone
      if(g_LD_RawLevels[i].touchCount < (int)MinTouchesRequired) continue;     // MinTouchesRequired parameter gate (UT-03a)

      double f1 = LD_F1_TouchScore(g_LD_RawLevels[i].touchCount);
      double f2 = LD_F2_MTFScore(g_LD_RawLevels[i].tfBitmap);
      double f3 = LD_F3_AgeScore(g_LD_RawLevels[i].firstSeen);
      double f4 = LD_F4_DistanceScore(g_LD_RawLevels[i].price);
      double f5 = LD_F5_PatternScore(g_LD_RawLevels[i].price, g_LD_RawLevels[i].direction);
      double rawTotal = f1 + f2 + f3 + f4 + f5 + f6vol;
      double confidence = LD_NormaliseScore(rawTotal);

      // Filter by minimum LEVEL STRENGTH threshold (Part 6 §34.7: LevelStrengthMin, default 40).
      // This is SEPARATE from MinConfidenceThreshold (70) used by SignalGenerator for
      // signal generation. Levels with score 40–69% are tracked in the registry but
      // are not traded on — SignalGenerator applies its own confidence gate.
      if((int)confidence < LevelStrengthMin) continue;

      // Populate g_SRLevels entry
      int idx = g_SRLevelCount;
      g_SRLevels[idx].price            = NormalizeDouble(g_LD_RawLevels[i].price, _Digits);
      g_SRLevels[idx].direction        = (ENUM_SK_TRADE_DIR)g_LD_RawLevels[i].direction;
      g_SRLevels[idx].status           = LEVEL_CANDIDATE;
      g_SRLevels[idx].rawScore         = (int)rawTotal;
      g_SRLevels[idx].strength         = (int)confidence;
      g_SRLevels[idx].touchCount       = g_LD_RawLevels[i].touchCount;
      g_SRLevels[idx].mtfAlignment     = LD_CountTFBits(g_LD_RawLevels[i].tfBitmap);
      g_SRLevels[idx].breachCount      = 0;
      g_SRLevels[idx].lastTouchTime    = g_LD_RawLevels[i].lastTouched;
      g_SRLevels[idx].detectedTime     = g_LD_RawLevels[i].firstSeen;
      g_SRLevels[idx].avgRejectionPips = (g_LD_RawLevels[i].touchCount > 0)
                                          ? g_LD_RawLevels[i].totalRejectionPips / g_LD_RawLevels[i].touchCount : 0;
      g_SRLevels[idx].confidenceScore  = confidence;
      g_SRLevelCount++;
   }

   g_LD_LastScanTime = TimeCurrent();
   Log_Add(LOG_INFO, StringFormat(
      "🔍 [LD] Scan complete — %d raw → %d active levels | Scan: %s",
      g_LD_RawCount, g_SRLevelCount,
      TimeToString(g_LD_LastScanTime, TIME_DATE | TIME_SECONDS)));
}

//════════════════════════════════════════════════════════════════════
//  LEVEL INVALIDATION — track breach events
//  AUTH-10: uses pipSize for all distance calcs
//════════════════════════════════════════════════════════════════════

void LD_CheckInvalidation() {
   double bid  = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask  = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double pip  = g_PipSize;

   for(int i = 0; i < g_SRLevelCount; i++) {
      if(g_SRLevels[i].status == LEVEL_INVALID) continue;

      double lvlPrice = g_SRLevels[i].price;
      bool breached   = false;

      if(g_SRLevels[i].direction == DIR_BUY) {
         // Support breached when bid closes below level by >15 pips (strong candle logic)
         double closingBody = MathAbs(iClose(_Symbol, PERIOD_H1, 1) - iOpen(_Symbol, PERIOD_H1, 1));
         double candleRange = iHigh(_Symbol, PERIOD_H1, 1) - iLow(_Symbol, PERIOD_H1, 1);
         bool strongClose   = (candleRange > 0) && (closingBody / candleRange >= 0.7)
                              && ((lvlPrice - iClose(_Symbol, PERIOD_H1, 1)) / pip >= 15);
         breached = strongClose;
      } else {
         // Resistance breached when ask closes above level by >15 pips
         double closingBody = MathAbs(iClose(_Symbol, PERIOD_H1, 1) - iOpen(_Symbol, PERIOD_H1, 1));
         double candleRange = iHigh(_Symbol, PERIOD_H1, 1) - iLow(_Symbol, PERIOD_H1, 1);
         bool strongClose   = (candleRange > 0) && (closingBody / candleRange >= 0.7)
                              && ((iClose(_Symbol, PERIOD_H1, 1) - lvlPrice) / pip >= 15);
         breached = strongClose;
      }

      if(breached) {
         g_SRLevels[i].breachCount++;
         Log_Add(LOG_INFO, StringFormat(
            "⚠️ [LD] Level %.5f breached (%d/%d)", lvlPrice,
            g_SRLevels[i].breachCount, LD_INVALIDATION_BREACHES));

         if(g_SRLevels[i].breachCount >= LD_INVALIDATION_BREACHES) {
            // GAP-03 Step 1: Mark invalid
            g_SRLevels[i].status = LEVEL_INVALID;
            Log_Add(LOG_WARNING, StringFormat(
               "❌ [LD] Level %.5f INVALIDATED after %d breaches", lvlPrice, LD_INVALIDATION_BREACHES));
            // GAP-03 Step 3: Cancel all pending trees (no per-level ID in SK_PendingTree struct)
            PendingTrees_CancelAll("LEVEL_INVALIDATED");
            // GAP-03 Step 5: Notify via Telegram T20
            string dirStr = (g_SRLevels[i].direction == DIR_BUY) ? "BUY" : "SELL";
            string tgMsg  = StringFormat(
               "❌ LEVEL INVALID | %s\n%s @ %.5f | Breaches: %d",
               _Symbol, dirStr, lvlPrice, LD_INVALIDATION_BREACHES);
            TG_SendMessage(tgMsg, false);
         } else {
            g_SRLevels[i].status = LEVEL_WEAK;
         }
      }

      // Time-decay: 48h without test → reduce confidence by 20%
      double hoursSinceTouch = (double)(TimeCurrent() - g_SRLevels[i].lastTouchTime) / 3600.0;
      if(hoursSinceTouch > 48.0 && g_SRLevels[i].status != LEVEL_INVALID) {
         g_SRLevels[i].confidenceScore *= 0.80;
         if(g_SRLevels[i].confidenceScore < (double)g_P_MinConfidence) {
            g_SRLevels[i].status = LEVEL_WEAK;
         }
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  AUTO-UPDATE TRIGGER — event-based conditions (per tick)
//════════════════════════════════════════════════════════════════════

bool LD_ShouldAutoUpdate() {
   // Condition 1: Time-based — every 1 hour
   if((TimeCurrent() - g_LD_LastScanTime) >= 3600) return true;

   // Condition 2: Single candle > 1.5× ATR (significant move)
   if(g_CurrentATR > 0) {
      double lastCandleRange = iHigh(_Symbol, PERIOD_H1, 1) - iLow(_Symbol, PERIOD_H1, 1);
      if(lastCandleRange >= g_CurrentATR * 1.5) {
         Log_Add(LOG_INFO, "🔄 [LD] ATR spike detected — triggering level refresh");
         return true;
      }
   }

   // Condition 3: Volume spike > 200% of average
   double avgVol = 0;
   for(int i = 2; i <= 11; i++) avgVol += (double)iVolume(_Symbol, PERIOD_H1, i);
   avgVol /= 10.0;
   if(avgVol > 0 && (double)iVolume(_Symbol, PERIOD_H1, 1) > avgVol * 2.0) {
      Log_Add(LOG_INFO, "🔄 [LD] Volume spike (>200%) — triggering level refresh");
      return true;
   }

   return false;
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC INTERFACE
//════════════════════════════════════════════════════════════════════

// Call from OnInit()
void LevelDetector_Init() {
   Log_Add(LOG_INFO, "🔍 [LD] LevelDetector initialising...");
   LevelDetector_ForceRefresh();
}

// Force immediate full rescan
void LevelDetector_ForceRefresh() {
   Log_Add(LOG_INFO, "🔄 [LD] Force refresh triggered");
   LD_RunFullScan();
}

// Call every new bar (OnCalculate / OnTimer)
void LevelDetector_OnNewBar() {
   LD_CheckInvalidation();
   if(EnableAutoMode && LD_ShouldAutoUpdate())
      LD_RunFullScan();
}

// Call every tick for near-level proximity alerts
void LevelDetector_OnTick() {
   // Update lastTouchTime for levels price is currently testing
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double pip = g_PipSize;
   if(pip <= 0) return;
   for(int i = 0; i < g_SRLevelCount; i++) {
      if(g_SRLevels[i].status == LEVEL_INVALID) continue;
      double dist = MathAbs(bid - g_SRLevels[i].price) / pip;
      if(dist <= (double)g_P_BounceDistance) {
         g_SRLevels[i].status        = LEVEL_ACTIVE;
         g_SRLevels[i].lastTouchTime = TimeCurrent();
      } else if(g_SRLevels[i].status == LEVEL_ACTIVE) {
         g_SRLevels[i].status = LEVEL_ARMED;
      }
   }
}

// Get best support level (highest confidence ARMED/ACTIVE support)
bool LevelDetector_GetBestSupport(SK_SRLevel &outLevel) {
   double bestConf = -1;
   int    bestIdx  = -1;
   for(int i = 0; i < g_SRLevelCount; i++) {
      if(g_SRLevels[i].direction != DIR_BUY) continue;
      if(g_SRLevels[i].status == LEVEL_INVALID) continue;
      if(g_SRLevels[i].confidenceScore > bestConf) {
         bestConf = g_SRLevels[i].confidenceScore;
         bestIdx  = i;
      }
   }
   if(bestIdx < 0) return false;
   outLevel = g_SRLevels[bestIdx];
   return true;
}

// Get best resistance level (highest confidence ARMED/ACTIVE resistance)
bool LevelDetector_GetBestResistance(SK_SRLevel &outLevel) {
   double bestConf = -1;
   int    bestIdx  = -1;
   for(int i = 0; i < g_SRLevelCount; i++) {
      if(g_SRLevels[i].direction != DIR_SELL) continue;
      if(g_SRLevels[i].status == LEVEL_INVALID) continue;
      if(g_SRLevels[i].confidenceScore > bestConf) {
         bestConf = g_SRLevels[i].confidenceScore;
         bestIdx  = i;
      }
   }
   if(bestIdx < 0) return false;
   outLevel = g_SRLevels[bestIdx];
   return true;
}

// Compute full 6-factor confidence result for a specific level
SK_ConfidenceResult LevelDetector_GetConfidence(const SK_SRLevel &lvl) {
   SK_ConfidenceResult res;
   res.f1_touch    = LD_F1_TouchScore(lvl.touchCount);
   res.f2_mtf      = LD_F2_MTFScore(lvl.mtfAlignment);
   res.f3_age      = LD_F3_AgeScore(lvl.detectedTime);
   res.f4_distance = LD_F4_DistanceScore(lvl.price);
   res.f5_pattern  = LD_F5_PatternScore(lvl.price, (int)lvl.direction);
   res.f6_volume   = LD_F6_VolumeScore();
   res.totalScore  = LD_NormaliseScore(
      res.f1_touch + res.f2_mtf + res.f3_age +
      res.f4_distance + res.f5_pattern + res.f6_volume);
   return res;
}

// Count active (non-invalid) levels
int LevelDetector_ActiveCount() {
   int n = 0;
   for(int i = 0; i < g_SRLevelCount; i++)
      if(g_SRLevels[i].status != LEVEL_INVALID) n++;
   return n;
}

// Print level summary to log
void LevelDetector_PrintSummary() {
   Log_Add(LOG_INFO, StringFormat("📊 [LD] Active SR levels: %d total | Last scan: %s",
      g_SRLevelCount, TimeToString(g_LD_LastScanTime, TIME_DATE | TIME_MINUTES)));
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double pip = g_PipSize;
   for(int i = 0; i < g_SRLevelCount && i < 10; i++) {
      if(g_SRLevels[i].status == LEVEL_INVALID) continue;
      double dist = (pip > 0) ? MathAbs(bid - g_SRLevels[i].price) / pip : 0;
      string dir  = (g_SRLevels[i].direction == DIR_BUY) ? "SUP" : "RES";
      Log_Add(LOG_INFO, StringFormat(
         "  %s %.5f | Conf:%.0f%% | Touch:%d | MTF:%d | Dist:%.1fpips | %s",
         dir, g_SRLevels[i].price, g_SRLevels[i].confidenceScore,
         g_SRLevels[i].touchCount, g_SRLevels[i].mtfAlignment, dist,
         EnumToString(g_SRLevels[i].status)));
   }
}

#endif // SK_STOP_BOT_LEVELDETECTOR_MQH
