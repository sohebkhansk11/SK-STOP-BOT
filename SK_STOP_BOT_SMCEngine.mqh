//+------------------------------------------------------------------+
//|  SK_STOP_BOT_SMCEngine.mqh                                       |
//|  📐 Layer 3 — Smart Money Concepts Engine                        |
//|  Sprint 11 — NEW FILE                                            |
//|                                                                  |
//|  Implements all 5 SMC structure types:                           |
//|    Order Blocks (OB) — bullish & bearish                         |
//|    Fair Value Gaps (FVG) — bullish & bearish                     |
//|    Break of Structure (BOS) — bullish & bearish                  |
//|    Change of Character (CHoCH) — bullish & bearish               |
//|    Liquidity Sweeps — of highs (bear) and lows (bull)            |
//|                                                                  |
//|  Output: SK_SMC_Context struct fed to SignalGenerator            |
//|  Confluence bonus values additive into AI/ML signal weight       |
//|                                                                  |
//|  AUTH-01: MQL5 only — zero MQL4 syntax                          |
//|  AUTH-10: pip calculations via g_PipSize (normalised per symbol) |
//|  PERF: All arrays are fixed-size; zero heap allocation           |
//|                                                                  |
//|  Entry points called by SK_STOP_BOT.mq5:                        |
//|    SMCEngine_Init()         — OnInit                             |
//|    SMCEngine_OnNewBar()     — full bar-level scan                |
//|    SMCEngine_OnTick()       — intra-tick sweep check             |
//|    SMCEngine_Deinit()       — OnDeinit                           |
//|    SMCEngine_PrintSummary() — 'S' hotkey output                  |
//|                                                                  |
//|  Public accessors for SignalGenerator:                           |
//|    SMCEngine_GetContext()                — value-copy of context  |
//|    SMCEngine_GetConfluenceBonus(dir)     — directional bonus      |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_SMCENGINE_MQH
#define SK_STOP_BOT_SMCENGINE_MQH

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define SMC_MAX_OB            12   // Order blocks tracked simultaneously
#define SMC_MAX_FVG           10   // Fair Value Gaps tracked
#define SMC_MAX_BOS            6   // BOS events retained
#define SMC_MAX_CHOCH          5   // CHoCH events retained
#define SMC_MAX_SWEEP          5   // Sweep events retained
#define SMC_BOS_STALE_BARS    10   // BOS / CHoCH auto-expire after N bars
#define SMC_SWEEP_STALE_BARS   8   // Sweep auto-expires after N bars
#define SMC_MIN_SPIKE_PIPS   0.5   // Minimum spike depth to qualify as sweep attempt

//════════════════════════════════════════════════════════════════════
//  STRUCTS
//════════════════════════════════════════════════════════════════════

//── Order Block ────────────────────────────────────────────────────
struct SK_SMC_OrderBlock {
   bool     active;           // slot in use
   bool     bullish;          // true = bullish OB, false = bearish OB
   double   obHigh;           // full candle high
   double   obLow;            // full candle low
   double   obBodyHigh;       // body top  (max(open,close))
   double   obBodyLow;        // body low  (min(open,close))
   double   bodyPct;          // body/range % at detection
   datetime formedTime;       // bar time of formation
   int      formedBar;        // bar index at detection (0 = current)
   bool     tested;           // price has entered OB zone at least once
   bool     invalidated;      // OB consumed — price closed through it
};

//── Fair Value Gap ─────────────────────────────────────────────────
struct SK_SMC_FVG {
   bool     active;           // slot in use
   bool     bullish;          // true = bullish FVG (gap up), false = bearish
   double   gapHigh;          // top edge of gap
   double   gapLow;           // bottom edge of gap
   double   gapPips;          // gap width in pips
   datetime formedTime;       // middle-candle bar time
   int      formedBar;
   bool     filling;          // price is currently inside the gap
   bool     filled;           // gap fully closed — slot can be recycled
};

//── Break of Structure ─────────────────────────────────────────────
struct SK_SMC_BOS {
   bool     active;
   bool     bullish;          // true = bullish BOS (broke swing high)
   double   brokenLevel;      // the swing level that was breached
   double   breakClosePrice;  // close of the bar that confirmed the break
   datetime eventTime;
   int      eventBar;
   bool     isCHoCH;          // this BOS is also a Change of Character
};

//── Change of Character ────────────────────────────────────────────
struct SK_SMC_CHoCH {
   bool     active;
   bool     bullish;          // true = bullish CHoCH (reversal to upside)
   double   brokenLevel;      // swing level broken contra-trend
   double   displacementPips; // pip displacement beyond broken level
   datetime eventTime;
   int      eventBar;
};

//── Liquidity Sweep ────────────────────────────────────────────────
struct SK_SMC_Sweep {
   bool     active;
   bool     bullish;          // true = swept lows → bullish reversal signal
   double   sweptLevel;       // the swing level wicked through
   double   spikeExtreme;     // lowest low (bull sweep) or highest high (bear)
   double   spikePips;        // pip distance beyond swept level
   datetime sweepTime;
   int      sweepBar;
   bool     confirmed;        // price recovered back through swept level
};

//── SMC Context — public output fed to SignalGenerator ─────────────
struct SK_SMC_Context {
   //── Order Block ─────────────────────────────────────────────────
   bool     inBullOBZone;           // bid inside a bullish OB zone right now
   bool     inBearOBZone;           // ask inside a bearish OB zone right now
   double   nearestBullOBHigh;      // zone edges of nearest valid bull OB
   double   nearestBullOBLow;
   double   nearestBearOBHigh;
   double   nearestBearOBLow;
   int      activeBullOBCount;
   int      activeBearOBCount;

   //── FVG ─────────────────────────────────────────────────────────
   bool     bullFVGPresent;         // at least one unfilled bullish FVG exists
   bool     bearFVGPresent;         // at least one unfilled bearish FVG exists
   bool     inBullFVG;              // price currently filling a bullish FVG
   bool     inBearFVG;              // price currently filling a bearish FVG
   int      activeBullFVGCount;
   int      activeBearFVGCount;

   //── BOS ─────────────────────────────────────────────────────────
   bool     recentBullBOS;          // bullish BOS within SMC_BOS_STALE_BARS
   bool     recentBearBOS;
   double   lastBOSLevel;
   datetime lastBOSTime;

   //── CHoCH ────────────────────────────────────────────────────────
   bool     recentBullCHoCH;
   bool     recentBearCHoCH;
   double   lastCHoCHLevel;
   double   lastCHoCHDisplacementPips;
   datetime lastCHoCHTime;

   //── Liquidity Sweep ──────────────────────────────────────────────
   bool     sweepDetected;
   bool     bullSweep;
   bool     bearSweep;
   datetime lastSweepTime;

   //── Aggregated confluence output ─────────────────────────────────
   double   bullConfluenceBonus;    // total bonus for BUY-direction signals
   double   bearConfluenceBonus;    // total bonus for SELL-direction signals
   bool     multiTFAligned;         // current TF and H1 SMC structures agree
   bool     obRequirementMet;       // SMC_RequireOBForEntry satisfied (or disabled)
   bool     fvgRequirementMet;      // SMC_RequireFVGFill satisfied (or disabled)
};

//════════════════════════════════════════════════════════════════════
//  MODULE GLOBALS
//════════════════════════════════════════════════════════════════════
SK_SMC_OrderBlock  g_SMC_OBs[SMC_MAX_OB];
SK_SMC_FVG         g_SMC_FVGs[SMC_MAX_FVG];
SK_SMC_BOS         g_SMC_BOS_Events[SMC_MAX_BOS];
SK_SMC_CHoCH       g_SMC_CHoCH_Events[SMC_MAX_CHOCH];
SK_SMC_Sweep       g_SMC_Sweeps[SMC_MAX_SWEEP];
SK_SMC_Context     g_SMC_Context;

int      g_SMC_OBCount          = 0;
int      g_SMC_FVGCount         = 0;
int      g_SMC_BOSCount         = 0;
int      g_SMC_CHoCHCount       = 0;
int      g_SMC_SweepCount       = 0;

datetime g_SMC_LastScanBarTime  = 0;  // guard: skip repeat scan same bar

// Swing level cache — refreshed on every new bar
double   g_SMC_LastSwingHigh    = 0.0;
double   g_SMC_LastSwingLow     = 0.0;
double   g_SMC_PriorSwingHigh   = 0.0;
double   g_SMC_PriorSwingLow    = 0.0;

// Trend direction derived from swing structure
bool     g_SMC_TrendBullish     = true; // true = HH+HL in progress

//════════════════════════════════════════════════════════════════════
//  INTERNAL FUNCTION FORWARD DECLARATIONS
//════════════════════════════════════════════════════════════════════
void   SMC_UpdateSwingLevels();
void   SMC_ScanOrderBlocks();
void   SMC_ScanFVGs();
void   SMC_ScanBOS();
void   SMC_ScanCHoCH();
void   SMC_MarkStaleBOS();
void   SMC_MarkStaleSweeps();
void   SMC_CheckTickSweep();
void   SMC_CheckOBZone();
void   SMC_CheckFVGZone();
void   SMC_ComputeConfluenceBonus();
void   SMC_CheckMultiTFAlignment();
void   SMC_UpdateContext();
int    SMC_FindFreeOBSlot();
int    SMC_FindFreeFVGSlot();
int    SMC_FindFreeBOSSlot();
int    SMC_FindFreeCHoCHSlot();
int    SMC_FindFreeSweepSlot();
bool   SMC_IsSwingHigh(int bar, int lookback);
bool   SMC_IsSwingLow(int bar, int lookback);
double SMC_BodyPct(double open, double high, double low, double close);

//════════════════════════════════════════════════════════════════════
//  PUBLIC — SMCEngine_Init
//  Called once in OnInit. Zeros all arrays, seeds defaults, then
//  runs the first full scan so context is populated before OnTick.
//════════════════════════════════════════════════════════════════════
void SMCEngine_Init() {
   ZeroMemory(g_SMC_OBs);
   ZeroMemory(g_SMC_FVGs);
   ZeroMemory(g_SMC_BOS_Events);
   ZeroMemory(g_SMC_CHoCH_Events);
   ZeroMemory(g_SMC_Sweeps);
   ZeroMemory(g_SMC_Context);

   g_SMC_OBCount         = 0;
   g_SMC_FVGCount        = 0;
   g_SMC_BOSCount        = 0;
   g_SMC_CHoCHCount      = 0;
   g_SMC_SweepCount      = 0;
   g_SMC_LastScanBarTime = 0;
   g_SMC_LastSwingHigh   = 0.0;
   g_SMC_LastSwingLow    = 0.0;
   g_SMC_PriorSwingHigh  = 0.0;
   g_SMC_PriorSwingLow   = 0.0;
   g_SMC_TrendBullish    = true;

   // Mandatory-entry requirements default to met when filter is disabled
   g_SMC_Context.obRequirementMet  = !SMC_RequireOBForEntry;
   g_SMC_Context.fvgRequirementMet = !SMC_RequireFVGFill;

   // Prime context with historical bar data available at init time
   SMCEngine_OnNewBar();

   Log_Add(LOG_INFO, StringFormat(
      "📐 [SMC] Init complete | OBs: %d | FVGs: %d | BOS: %d | CHoCH: %d | Trend: %s",
      g_SMC_OBCount, g_SMC_FVGCount, g_SMC_BOSCount, g_SMC_CHoCHCount,
      g_SMC_TrendBullish ? "BULL" : "BEAR"));
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — SMCEngine_OnNewBar
//  Full bar-level scan. Called from OnTick after SK_IsNewBar()=true.
//  OB, FVG, BOS, CHoCH operate on confirmed closed bars only.
//════════════════════════════════════════════════════════════════════
void SMCEngine_OnNewBar() {
   // Guard: iTime(bar=1) is the most recently closed bar's open time.
   // If we already processed that bar, skip.
   datetime closedBar = iTime(_Symbol, PERIOD_CURRENT, 1);
   if(closedBar == g_SMC_LastScanBarTime) return;
   g_SMC_LastScanBarTime = closedBar;

   // Step 1 — update swing levels and derived trend direction
   SMC_UpdateSwingLevels();

   // Step 2 — expire stale BOS / sweeps before adding new ones
   SMC_MarkStaleBOS();
   SMC_MarkStaleSweeps();

   // Step 3 — detect new structures (always runs OB + FVG; BOS/CHoCH gated)
   SMC_ScanOrderBlocks();
   SMC_ScanFVGs();
   if(EnableBOSDetection)   SMC_ScanBOS();
   if(EnableCHoCHDetection) SMC_ScanCHoCH();

   // Step 4 — update zone-proximity flags
   SMC_CheckOBZone();
   SMC_CheckFVGZone();

   // Step 5 — multi-TF alignment
   SMC_CheckMultiTFAlignment();

   // Step 6 — aggregate bonus and rebuild context struct
   SMC_ComputeConfluenceBonus();
   SMC_UpdateContext();
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — SMCEngine_OnTick
//  Intra-tick updates. Sweep detection requires tick-level data.
//  OB/FVG zone flags refreshed every tick for real-time confluence.
//════════════════════════════════════════════════════════════════════
void SMCEngine_OnTick() {
   if(!EnableLiquiditySweep) return;

   SMC_CheckTickSweep();   // may register a new sweep event
   SMC_CheckOBZone();      // keep zone flags live on every tick
   SMC_CheckFVGZone();
   SMC_ComputeConfluenceBonus();
   SMC_UpdateContext();
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — SMCEngine_Deinit
//════════════════════════════════════════════════════════════════════
void SMCEngine_Deinit() {
   ZeroMemory(g_SMC_OBs);
   ZeroMemory(g_SMC_FVGs);
   ZeroMemory(g_SMC_BOS_Events);
   ZeroMemory(g_SMC_CHoCH_Events);
   ZeroMemory(g_SMC_Sweeps);
   ZeroMemory(g_SMC_Context);
   Log_Add(LOG_INFO, "📐 [SMC] Deinit complete");
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — SMCEngine_GetContext
//  Returns a value-copy of g_SMC_Context for the SignalGenerator.
//  Deliberately returns by value — no reference aliases allowed.
//════════════════════════════════════════════════════════════════════
SK_SMC_Context SMCEngine_GetContext() {
   return g_SMC_Context;
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — SMCEngine_GetConfluenceBonus
//  Returns the directional bonus used by the Pure AI/ML pipeline.
//════════════════════════════════════════════════════════════════════
double SMCEngine_GetConfluenceBonus(ENUM_SK_TRADE_DIR dir) {
   if(dir == DIR_BUY)  return g_SMC_Context.bullConfluenceBonus;
   if(dir == DIR_SELL) return g_SMC_Context.bearConfluenceBonus;
   return 0.0;
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — SMCEngine_PrintSummary
//  Detailed log dump. Triggered by 'S' key in OnChartEvent.
//════════════════════════════════════════════════════════════════════
void SMCEngine_PrintSummary() {
   Log_Add(LOG_INFO, "══════════════════ SMC ENGINE SUMMARY ══════════════════════");

   //── Order Blocks ─────────────────────────────────────────────────
   Log_Add(LOG_INFO, StringFormat(
      "  📦 ORDER BLOCKS | Bull: %d | Bear: %d | In Bull Zone: %s | In Bear Zone: %s",
      g_SMC_Context.activeBullOBCount, g_SMC_Context.activeBearOBCount,
      g_SMC_Context.inBullOBZone ? "YES" : "no",
      g_SMC_Context.inBearOBZone ? "YES" : "no"));
   for(int i = 0; i < SMC_MAX_OB; i++) {
      if(!g_SMC_OBs[i].active) continue;
      Log_Add(LOG_INFO, StringFormat(
         "    OB[%d] %s | Zone: %.5f–%.5f | Body: %.1f%% | Tested: %s | %s",
         i,
         g_SMC_OBs[i].bullish ? "BULL" : "BEAR",
         g_SMC_OBs[i].obLow, g_SMC_OBs[i].obHigh,
         g_SMC_OBs[i].bodyPct,
         g_SMC_OBs[i].tested ? "yes" : "no",
         TimeToString(g_SMC_OBs[i].formedTime, TIME_DATE|TIME_MINUTES)));
   }

   //── Fair Value Gaps ───────────────────────────────────────────────
   Log_Add(LOG_INFO, StringFormat(
      "  📊 FAIR VALUE GAPS | Bull: %d | Bear: %d | In Bull FVG: %s | In Bear FVG: %s",
      g_SMC_Context.activeBullFVGCount, g_SMC_Context.activeBearFVGCount,
      g_SMC_Context.inBullFVG ? "YES" : "no",
      g_SMC_Context.inBearFVG ? "YES" : "no"));
   for(int i = 0; i < SMC_MAX_FVG; i++) {
      if(!g_SMC_FVGs[i].active || g_SMC_FVGs[i].filled) continue;
      Log_Add(LOG_INFO, StringFormat(
         "    FVG[%d] %s | Gap: %.5f–%.5f (%.1f pip) | Filling: %s | %s",
         i,
         g_SMC_FVGs[i].bullish ? "BULL" : "BEAR",
         g_SMC_FVGs[i].gapLow, g_SMC_FVGs[i].gapHigh,
         g_SMC_FVGs[i].gapPips,
         g_SMC_FVGs[i].filling ? "yes" : "no",
         TimeToString(g_SMC_FVGs[i].formedTime, TIME_DATE|TIME_MINUTES)));
   }

   //── BOS Events ───────────────────────────────────────────────────
   Log_Add(LOG_INFO, StringFormat(
      "  🔵 BOS | Recent Bull: %s | Recent Bear: %s | Last Level: %.5f",
      g_SMC_Context.recentBullBOS ? "YES" : "no",
      g_SMC_Context.recentBearBOS ? "YES" : "no",
      g_SMC_Context.lastBOSLevel));
   for(int i = 0; i < SMC_MAX_BOS; i++) {
      if(!g_SMC_BOS_Events[i].active) continue;
      Log_Add(LOG_INFO, StringFormat(
         "    BOS[%d] %s | Level: %.5f | Close: %.5f%s | %s",
         i,
         g_SMC_BOS_Events[i].bullish ? "BULL" : "BEAR",
         g_SMC_BOS_Events[i].brokenLevel,
         g_SMC_BOS_Events[i].breakClosePrice,
         g_SMC_BOS_Events[i].isCHoCH ? " [CHoCH]" : "",
         TimeToString(g_SMC_BOS_Events[i].eventTime, TIME_DATE|TIME_MINUTES)));
   }

   //── CHoCH Events ─────────────────────────────────────────────────
   Log_Add(LOG_INFO, StringFormat(
      "  🔴 CHoCH | Recent Bull: %s | Recent Bear: %s | Level: %.5f | Disp: %.1f pip",
      g_SMC_Context.recentBullCHoCH ? "YES" : "no",
      g_SMC_Context.recentBearCHoCH ? "YES" : "no",
      g_SMC_Context.lastCHoCHLevel,
      g_SMC_Context.lastCHoCHDisplacementPips));
   for(int i = 0; i < SMC_MAX_CHOCH; i++) {
      if(!g_SMC_CHoCH_Events[i].active) continue;
      Log_Add(LOG_INFO, StringFormat(
         "    CHoCH[%d] %s | Level: %.5f | Disp: %.1f pip | %s",
         i,
         g_SMC_CHoCH_Events[i].bullish ? "BULL" : "BEAR",
         g_SMC_CHoCH_Events[i].brokenLevel,
         g_SMC_CHoCH_Events[i].displacementPips,
         TimeToString(g_SMC_CHoCH_Events[i].eventTime, TIME_DATE|TIME_MINUTES)));
   }

   //── Sweeps ───────────────────────────────────────────────────────
   Log_Add(LOG_INFO, StringFormat(
      "  💧 SWEEPS | Detected: %s | Bull: %s | Bear: %s",
      g_SMC_Context.sweepDetected ? "YES" : "no",
      g_SMC_Context.bullSweep     ? "YES" : "no",
      g_SMC_Context.bearSweep     ? "YES" : "no"));
   for(int i = 0; i < SMC_MAX_SWEEP; i++) {
      if(!g_SMC_Sweeps[i].active) continue;
      Log_Add(LOG_INFO, StringFormat(
         "    Sweep[%d] %s | Level: %.5f | Spike: %.1f pip | Confirmed: %s | %s",
         i,
         g_SMC_Sweeps[i].bullish ? "BULL(lows)" : "BEAR(highs)",
         g_SMC_Sweeps[i].sweptLevel,
         g_SMC_Sweeps[i].spikePips,
         g_SMC_Sweeps[i].confirmed ? "yes" : "no",
         TimeToString(g_SMC_Sweeps[i].sweepTime, TIME_DATE|TIME_MINUTES)));
   }

   //── Bonus & Requirements ─────────────────────────────────────────
   Log_Add(LOG_INFO, StringFormat(
      "  ✅ BONUS | BUY: +%.1f | SELL: +%.1f | MultiTF: %s | Trend: %s",
      g_SMC_Context.bullConfluenceBonus,
      g_SMC_Context.bearConfluenceBonus,
      g_SMC_Context.multiTFAligned ? "aligned" : "diverged",
      g_SMC_TrendBullish ? "BULL" : "BEAR"));
   Log_Add(LOG_INFO, StringFormat(
      "  🔒 REQUIREMENTS | OB: %s | FVG: %s | SwingH: %.5f | SwingL: %.5f",
      g_SMC_Context.obRequirementMet  ? "MET" : "NOT MET",
      g_SMC_Context.fvgRequirementMet ? "MET" : "NOT MET",
      g_SMC_LastSwingHigh, g_SMC_LastSwingLow));
   Log_Add(LOG_INFO, "═════════════════════════════════════════════════════════════");
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_UpdateSwingLevels
//  Finds the most recent confirmed swing high and swing low from
//  closed bars. Swing is confirmed when N bars on each side are
//  all lower (for high) or higher (for low) than the pivot.
//  Derives g_SMC_TrendBullish from the HH/HL or LH/LL pattern.
//════════════════════════════════════════════════════════════════════
void SMC_UpdateSwingLevels() {
   int lookback  = SMC_BOSSwingLookback;
   int searchEnd = lookback * 4 + 2;     // how far back to search
   int totalBars = Bars(_Symbol, PERIOD_CURRENT);

   if(totalBars < searchEnd + 1) return;

   g_SMC_PriorSwingHigh = g_SMC_LastSwingHigh;
   g_SMC_PriorSwingLow  = g_SMC_LastSwingLow;

   // Search from bar (lookback+1) outward — bar 0 is still forming
   double newSwingHigh = 0.0;
   double newSwingLow  = DBL_MAX;

   for(int bar = lookback + 1; bar < searchEnd && bar < totalBars - lookback; bar++) {
      if(newSwingHigh <= 0.0 && SMC_IsSwingHigh(bar, lookback))
         newSwingHigh = iHigh(_Symbol, PERIOD_CURRENT, bar);
      if(newSwingLow >= DBL_MAX && SMC_IsSwingLow(bar, lookback))
         newSwingLow  = iLow(_Symbol, PERIOD_CURRENT, bar);
      if(newSwingHigh > 0.0 && newSwingLow < DBL_MAX) break;
   }

   if(newSwingHigh > 0.0) g_SMC_LastSwingHigh = newSwingHigh;
   if(newSwingLow  < DBL_MAX) g_SMC_LastSwingLow  = newSwingLow;

   // Derive trend direction from swing structure
   if(g_SMC_LastSwingHigh > 0 && g_SMC_PriorSwingHigh > 0 &&
      g_SMC_LastSwingLow  > 0 && g_SMC_PriorSwingLow  > 0) {
      bool higherHigh = g_SMC_LastSwingHigh > g_SMC_PriorSwingHigh;
      bool higherLow  = g_SMC_LastSwingLow  > g_SMC_PriorSwingLow;
      bool lowerHigh  = g_SMC_LastSwingHigh < g_SMC_PriorSwingHigh;
      bool lowerLow   = g_SMC_LastSwingLow  < g_SMC_PriorSwingLow;
      if(higherHigh && higherLow) g_SMC_TrendBullish = true;
      if(lowerHigh  && lowerLow)  g_SMC_TrendBullish = false;
      // Mixed (HH+LL or LH+HL) → ambiguous; hold previous trend call
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_ScanOrderBlocks
//
//  Bullish OB: a bearish candle (close < open) with strong body
//    (bodyPct >= SMC_OrderBlockMinBodyPct) whose high is immediately
//    broken to the upside within the next 1–3 bars (impulse close
//    above the OB candle's high). The OB zone = [low, high] of that
//    bearish candle. Price returning to this zone is a high-probability
//    long entry signal.
//
//  Bearish OB: a bullish candle immediately followed by a bearish
//    impulse closing below the OB candle's low.
//
//  Invalidation: a closed bar whose close penetrates the full range
//    of the OB in the opposite direction (not just the body).
//════════════════════════════════════════════════════════════════════
void SMC_ScanOrderBlocks() {
   int maxBar   = MathMin(SMC_OrderBlockLookback, Bars(_Symbol, PERIOD_CURRENT) - 5);
   if(maxBar < 3) return;

   double lastClose = iClose(_Symbol, PERIOD_CURRENT, 1);

   // Pass 1: invalidate existing OBs where price closed through the zone
   for(int i = 0; i < SMC_MAX_OB; i++) {
      if(!g_SMC_OBs[i].active || g_SMC_OBs[i].invalidated) continue;
      if(g_SMC_OBs[i].bullish) {
         // Bullish OB invalidated: last close BELOW the OB low
         if(lastClose < g_SMC_OBs[i].obLow) {
            g_SMC_OBs[i].invalidated = true;
            g_SMC_OBs[i].active      = false;
            Log_Add(LOG_INFO, StringFormat(
               "📦 [SMC] Bull OB invalidated | Zone: %.5f–%.5f | Close: %.5f",
               g_SMC_OBs[i].obLow, g_SMC_OBs[i].obHigh, lastClose));
         }
      } else {
         // Bearish OB invalidated: last close ABOVE the OB high
         if(lastClose > g_SMC_OBs[i].obHigh) {
            g_SMC_OBs[i].invalidated = true;
            g_SMC_OBs[i].active      = false;
            Log_Add(LOG_INFO, StringFormat(
               "📦 [SMC] Bear OB invalidated | Zone: %.5f–%.5f | Close: %.5f",
               g_SMC_OBs[i].obLow, g_SMC_OBs[i].obHigh, lastClose));
         }
      }
   }

   // Pass 2: scan for new OBs on closed bars [3 .. maxBar]
   // bar 1 = most recently closed; bar 2 is one older; etc.
   // We start at bar=3 so bars 1..3 are the impulse window.
   for(int bar = 3; bar <= maxBar; bar++) {
      double o = iOpen (_Symbol, PERIOD_CURRENT, bar);
      double h = iHigh (_Symbol, PERIOD_CURRENT, bar);
      double l = iLow  (_Symbol, PERIOD_CURRENT, bar);
      double c = iClose(_Symbol, PERIOD_CURRENT, bar);
      datetime t = iTime(_Symbol, PERIOD_CURRENT, bar);

      if(h <= l) continue; // zero-range bar

      double bPct = SMC_BodyPct(o, h, l, c);
      if(bPct < SMC_OrderBlockMinBodyPct) continue;

      // Deduplicate: skip if we already have an OB formed at this time
      bool dup = false;
      for(int k = 0; k < SMC_MAX_OB; k++) {
         if(g_SMC_OBs[k].active && g_SMC_OBs[k].formedTime == t) { dup = true; break; }
      }
      if(dup) continue;

      if(c < o) {
         // Bearish candle → candidate for BULLISH OB
         // Require impulse: at least one of the next 3 newer bars closes above this bar's high
         bool impulseUp = false;
         for(int j = 1; j <= 3 && bar - j >= 1; j++) {
            if(iClose(_Symbol, PERIOD_CURRENT, bar - j) > h) { impulseUp = true; break; }
         }
         if(impulseUp) {
            int slot = SMC_FindFreeOBSlot();
            if(slot >= 0) {
               g_SMC_OBs[slot].active      = true;
               g_SMC_OBs[slot].bullish     = true;
               g_SMC_OBs[slot].obHigh      = h;
               g_SMC_OBs[slot].obLow       = l;
               g_SMC_OBs[slot].obBodyHigh  = MathMax(o, c);
               g_SMC_OBs[slot].obBodyLow   = MathMin(o, c);
               g_SMC_OBs[slot].bodyPct     = bPct;
               g_SMC_OBs[slot].formedTime  = t;
               g_SMC_OBs[slot].formedBar   = bar;
               g_SMC_OBs[slot].tested      = false;
               g_SMC_OBs[slot].invalidated = false;
               g_SMC_OBCount++;
               Log_Add(LOG_INFO, StringFormat(
                  "📦 [SMC] New Bull OB | Zone: %.5f–%.5f | Body: %.1f%% | Bar %d | %s",
                  l, h, bPct, bar, TimeToString(t, TIME_DATE|TIME_MINUTES)));
            }
         }

      } else if(c > o) {
         // Bullish candle → candidate for BEARISH OB
         bool impulseDown = false;
         for(int j = 1; j <= 3 && bar - j >= 1; j++) {
            if(iClose(_Symbol, PERIOD_CURRENT, bar - j) < l) { impulseDown = true; break; }
         }
         if(impulseDown) {
            int slot = SMC_FindFreeOBSlot();
            if(slot >= 0) {
               g_SMC_OBs[slot].active      = true;
               g_SMC_OBs[slot].bullish     = false;
               g_SMC_OBs[slot].obHigh      = h;
               g_SMC_OBs[slot].obLow       = l;
               g_SMC_OBs[slot].obBodyHigh  = MathMax(o, c);
               g_SMC_OBs[slot].obBodyLow   = MathMin(o, c);
               g_SMC_OBs[slot].bodyPct     = bPct;
               g_SMC_OBs[slot].formedTime  = t;
               g_SMC_OBs[slot].formedBar   = bar;
               g_SMC_OBs[slot].tested      = false;
               g_SMC_OBs[slot].invalidated = false;
               g_SMC_OBCount++;
               Log_Add(LOG_INFO, StringFormat(
                  "📦 [SMC] New Bear OB | Zone: %.5f–%.5f | Body: %.1f%% | Bar %d | %s",
                  l, h, bPct, bar, TimeToString(t, TIME_DATE|TIME_MINUTES)));
            }
         }
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_ScanFVGs
//
//  3-candle Fair Value Gap pattern:
//    Bars referenced as: older[bar+1], middle[bar], newer[bar-1]
//
//  Bullish FVG:  newer.low > older.high   (gap between them, price went up)
//  Bearish FVG:  newer.high < older.low   (gap between them, price went down)
//    Gap must be >= SMC_FVGMinPips wide.
//
//  Fill: gap is considered filled when a subsequent bar closes back
//    through the gap's far edge. Once filled, slot is recycled.
//════════════════════════════════════════════════════════════════════
void SMC_ScanFVGs() {
   int maxBar   = MathMin(SMC_FVGLookback + 2, Bars(_Symbol, PERIOD_CURRENT) - 2);
   if(maxBar < 3) return;

   double lastClose = iClose(_Symbol, PERIOD_CURRENT, 1);

   // Pass 1: mark existing FVGs as filled
   for(int i = 0; i < SMC_MAX_FVG; i++) {
      if(!g_SMC_FVGs[i].active || g_SMC_FVGs[i].filled) continue;
      if(g_SMC_FVGs[i].bullish) {
         // Bullish FVG filled when price closes below the gap low
         if(lastClose < g_SMC_FVGs[i].gapLow) {
            g_SMC_FVGs[i].filled  = true;
            g_SMC_FVGs[i].filling = false;
            g_SMC_FVGs[i].active  = false;
         }
      } else {
         // Bearish FVG filled when price closes above the gap high
         if(lastClose > g_SMC_FVGs[i].gapHigh) {
            g_SMC_FVGs[i].filled  = true;
            g_SMC_FVGs[i].filling = false;
            g_SMC_FVGs[i].active  = false;
         }
      }
   }

   // Pass 2: detect new FVGs
   // bar = middle candle index. older = bar+1, newer = bar-1.
   for(int bar = 2; bar <= maxBar; bar++) {
      double olderHigh = iHigh(_Symbol, PERIOD_CURRENT, bar + 1);
      double olderLow  = iLow (_Symbol, PERIOD_CURRENT, bar + 1);
      double newerHigh = iHigh(_Symbol, PERIOD_CURRENT, bar - 1);
      double newerLow  = iLow (_Symbol, PERIOD_CURRENT, bar - 1);
      datetime t = iTime(_Symbol, PERIOD_CURRENT, bar);

      bool dup = false;
      for(int k = 0; k < SMC_MAX_FVG; k++) {
         if(g_SMC_FVGs[k].active && g_SMC_FVGs[k].formedTime == t) { dup = true; break; }
      }
      if(dup) continue;

      // Bullish FVG: newer bar's low is above older bar's high
      if(newerLow > olderHigh) {
         double gapSizePips = (newerLow - olderHigh) / g_PipSize;
         if(gapSizePips >= SMC_FVGMinPips) {
            int slot = SMC_FindFreeFVGSlot();
            if(slot >= 0) {
               g_SMC_FVGs[slot].active     = true;
               g_SMC_FVGs[slot].bullish    = true;
               g_SMC_FVGs[slot].gapHigh    = newerLow;   // top of the gap
               g_SMC_FVGs[slot].gapLow     = olderHigh;  // bottom of the gap
               g_SMC_FVGs[slot].gapPips    = gapSizePips;
               g_SMC_FVGs[slot].formedTime = t;
               g_SMC_FVGs[slot].formedBar  = bar;
               g_SMC_FVGs[slot].filling    = false;
               g_SMC_FVGs[slot].filled     = false;
               g_SMC_FVGCount++;
               Log_Add(LOG_INFO, StringFormat(
                  "📊 [SMC] New Bull FVG | Gap: %.5f–%.5f (%.1f pip) | %s",
                  olderHigh, newerLow, gapSizePips,
                  TimeToString(t, TIME_DATE|TIME_MINUTES)));
            }
         }
      }

      // Bearish FVG: newer bar's high is below older bar's low
      if(newerHigh < olderLow) {
         double gapSizePips = (olderLow - newerHigh) / g_PipSize;
         if(gapSizePips >= SMC_FVGMinPips) {
            int slot = SMC_FindFreeFVGSlot();
            if(slot >= 0) {
               g_SMC_FVGs[slot].active     = true;
               g_SMC_FVGs[slot].bullish    = false;
               g_SMC_FVGs[slot].gapHigh    = olderLow;   // top of the gap
               g_SMC_FVGs[slot].gapLow     = newerHigh;  // bottom of the gap
               g_SMC_FVGs[slot].gapPips    = gapSizePips;
               g_SMC_FVGs[slot].formedTime = t;
               g_SMC_FVGs[slot].formedBar  = bar;
               g_SMC_FVGs[slot].filling    = false;
               g_SMC_FVGs[slot].filled     = false;
               g_SMC_FVGCount++;
               Log_Add(LOG_INFO, StringFormat(
                  "📊 [SMC] New Bear FVG | Gap: %.5f–%.5f (%.1f pip) | %s",
                  newerHigh, olderLow, gapSizePips,
                  TimeToString(t, TIME_DATE|TIME_MINUTES)));
            }
         }
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_ScanBOS
//  A new BOS is confirmed when bar[1] (last closed bar) closes
//  beyond the cached swing high (bullish BOS) or swing low (bearish).
//  Deduplication: checks that the event time doesn't already exist.
//════════════════════════════════════════════════════════════════════
void SMC_ScanBOS() {
   if(g_SMC_LastSwingHigh <= 0.0 || g_SMC_LastSwingLow <= 0.0) return;

   double   lastClose = iClose(_Symbol, PERIOD_CURRENT, 1);
   datetime lastTime  = iTime (_Symbol, PERIOD_CURRENT, 1);

   // Deduplicate against existing active events
   for(int i = 0; i < SMC_MAX_BOS; i++) {
      if(g_SMC_BOS_Events[i].active && g_SMC_BOS_Events[i].eventTime == lastTime) return;
   }

   if(lastClose > g_SMC_LastSwingHigh) {
      // Bullish BOS
      int slot = SMC_FindFreeBOSSlot();
      if(slot >= 0) {
         g_SMC_BOS_Events[slot].active          = true;
         g_SMC_BOS_Events[slot].bullish         = true;
         g_SMC_BOS_Events[slot].brokenLevel     = g_SMC_LastSwingHigh;
         g_SMC_BOS_Events[slot].breakClosePrice = lastClose;
         g_SMC_BOS_Events[slot].eventTime       = lastTime;
         g_SMC_BOS_Events[slot].eventBar        = 1;
         g_SMC_BOS_Events[slot].isCHoCH         = false;
         g_SMC_BOSCount++;
         Log_Add(LOG_INFO, StringFormat(
            "🔵 [SMC] Bull BOS | Broke swing high: %.5f | Close: %.5f | %s",
            g_SMC_LastSwingHigh, lastClose,
            TimeToString(lastTime, TIME_DATE|TIME_MINUTES)));
      }

   } else if(lastClose < g_SMC_LastSwingLow) {
      // Bearish BOS
      int slot = SMC_FindFreeBOSSlot();
      if(slot >= 0) {
         g_SMC_BOS_Events[slot].active          = true;
         g_SMC_BOS_Events[slot].bullish         = false;
         g_SMC_BOS_Events[slot].brokenLevel     = g_SMC_LastSwingLow;
         g_SMC_BOS_Events[slot].breakClosePrice = lastClose;
         g_SMC_BOS_Events[slot].eventTime       = lastTime;
         g_SMC_BOS_Events[slot].eventBar        = 1;
         g_SMC_BOS_Events[slot].isCHoCH         = false;
         g_SMC_BOSCount++;
         Log_Add(LOG_INFO, StringFormat(
            "🔵 [SMC] Bear BOS | Broke swing low: %.5f | Close: %.5f | %s",
            g_SMC_LastSwingLow, lastClose,
            TimeToString(lastTime, TIME_DATE|TIME_MINUTES)));
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_ScanCHoCH
//  Iterates all active BOS events. A BOS that:
//    (a) goes contra to the current trend direction, AND
//    (b) has displacement >= SMC_CHoCHConfirmPips
//  is promoted to a Change of Character.
//  The BOS event is flagged isCHoCH=true to avoid double-processing.
//════════════════════════════════════════════════════════════════════
void SMC_ScanCHoCH() {
   for(int i = 0; i < SMC_MAX_BOS; i++) {
      if(!g_SMC_BOS_Events[i].active) continue;
      if(g_SMC_BOS_Events[i].isCHoCH)  continue; // already promoted

      // Contra-trend check
      bool contraTrend = (g_SMC_TrendBullish  && !g_SMC_BOS_Events[i].bullish) ||
                         (!g_SMC_TrendBullish &&  g_SMC_BOS_Events[i].bullish);
      if(!contraTrend) continue;

      // Displacement check
      double disp = MathAbs(g_SMC_BOS_Events[i].breakClosePrice -
                             g_SMC_BOS_Events[i].brokenLevel) / g_PipSize;
      if(disp < SMC_CHoCHConfirmPips) continue;

      // Promote
      g_SMC_BOS_Events[i].isCHoCH = true;

      int slot = SMC_FindFreeCHoCHSlot();
      if(slot >= 0) {
         g_SMC_CHoCH_Events[slot].active           = true;
         g_SMC_CHoCH_Events[slot].bullish          = g_SMC_BOS_Events[i].bullish;
         g_SMC_CHoCH_Events[slot].brokenLevel      = g_SMC_BOS_Events[i].brokenLevel;
         g_SMC_CHoCH_Events[slot].displacementPips = disp;
         g_SMC_CHoCH_Events[slot].eventTime        = g_SMC_BOS_Events[i].eventTime;
         g_SMC_CHoCH_Events[slot].eventBar         = g_SMC_BOS_Events[i].eventBar;
         g_SMC_CHoCHCount++;
         Log_Add(LOG_INFO, StringFormat(
            "🔴 [SMC] CHoCH %s | Level: %.5f | Disp: %.1f pip | %s",
            g_SMC_BOS_Events[i].bullish ? "BULL" : "BEAR",
            g_SMC_BOS_Events[i].brokenLevel, disp,
            TimeToString(g_SMC_BOS_Events[i].eventTime, TIME_DATE|TIME_MINUTES)));
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_MarkStaleBOS
//  Deactivates BOS and CHoCH events older than SMC_BOS_STALE_BARS.
//════════════════════════════════════════════════════════════════════
void SMC_MarkStaleBOS() {
   int    staleBars  = SMC_BOS_STALE_BARS + 1;
   int    totalBars  = Bars(_Symbol, PERIOD_CURRENT);
   if(totalBars < staleBars + 1) return;
   datetime cutoff = iTime(_Symbol, PERIOD_CURRENT, staleBars);

   for(int i = 0; i < SMC_MAX_BOS; i++) {
      if(g_SMC_BOS_Events[i].active && g_SMC_BOS_Events[i].eventTime < cutoff)
         g_SMC_BOS_Events[i].active = false;
   }
   for(int i = 0; i < SMC_MAX_CHOCH; i++) {
      if(g_SMC_CHoCH_Events[i].active && g_SMC_CHoCH_Events[i].eventTime < cutoff)
         g_SMC_CHoCH_Events[i].active = false;
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_MarkStaleSweeps
//════════════════════════════════════════════════════════════════════
void SMC_MarkStaleSweeps() {
   int totalBars = Bars(_Symbol, PERIOD_CURRENT);
   if(totalBars < SMC_SWEEP_STALE_BARS + 2) return;
   datetime cutoff = iTime(_Symbol, PERIOD_CURRENT, SMC_SWEEP_STALE_BARS + 1);
   for(int i = 0; i < SMC_MAX_SWEEP; i++) {
      if(g_SMC_Sweeps[i].active && g_SMC_Sweeps[i].sweepTime < cutoff)
         g_SMC_Sweeps[i].active = false;
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_CheckTickSweep
//  Tick-level liquidity sweep detection.
//
//  Sweep of LOWS (bullish reversal setup):
//    Current bar's low < g_SMC_LastSwingLow   (spiked below)
//    Spike depth <= SMC_SweepSpikeMaxPips
//    Current bid has already recovered BACK ABOVE the swept level
//    Interpretation: stop-hunt of sell-side liquidity → smart money
//    absorbed sellers → expect upside continuation.
//
//  Sweep of HIGHS (bearish reversal setup):
//    Current bar's high > g_SMC_LastSwingHigh  (spiked above)
//    Spike depth <= SMC_SweepSpikeMaxPips
//    Current ask has already recovered BACK BELOW the swept level
//    Interpretation: stop-hunt of buy-side liquidity → smart money
//    distributed longs → expect downside continuation.
//
//  One sweep event maximum per bar (deduplicated by bar open time).
//════════════════════════════════════════════════════════════════════
void SMC_CheckTickSweep() {
   if(g_SMC_LastSwingHigh <= 0.0 || g_SMC_LastSwingLow <= 0.0) return;

   double   askNow  = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double   bidNow  = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double   highNow = iHigh(_Symbol, PERIOD_CURRENT, 0);
   double   lowNow  = iLow (_Symbol, PERIOD_CURRENT, 0);
   datetime barOpen = iTime(_Symbol, PERIOD_CURRENT, 0);

   // Deduplicate: only one sweep event per bar
   for(int i = 0; i < SMC_MAX_SWEEP; i++) {
      if(g_SMC_Sweeps[i].active && g_SMC_Sweeps[i].sweepTime >= barOpen) return;
   }

   //── Sweep of lows (bull signal) ──────────────────────────────────
   if(lowNow < g_SMC_LastSwingLow) {
      double spikePips = (g_SMC_LastSwingLow - lowNow) / g_PipSize;
      if(spikePips >= SMC_MIN_SPIKE_PIPS && spikePips <= SMC_SweepSpikeMaxPips) {
         bool recovered = (bidNow >= g_SMC_LastSwingLow); // bid back above swept level
         if(recovered) {
            int slot = SMC_FindFreeSweepSlot();
            if(slot >= 0) {
               g_SMC_Sweeps[slot].active        = true;
               g_SMC_Sweeps[slot].bullish       = true;
               g_SMC_Sweeps[slot].sweptLevel    = g_SMC_LastSwingLow;
               g_SMC_Sweeps[slot].spikeExtreme  = lowNow;
               g_SMC_Sweeps[slot].spikePips     = spikePips;
               g_SMC_Sweeps[slot].sweepTime     = TimeCurrent();
               g_SMC_Sweeps[slot].sweepBar      = 0;
               g_SMC_Sweeps[slot].confirmed     = true;
               g_SMC_SweepCount++;
               Log_Add(LOG_INFO, StringFormat(
                  "💧 [SMC] Bull Sweep | Swept low: %.5f | Spike: %.1f pip | Bid now: %.5f",
                  g_SMC_LastSwingLow, spikePips, bidNow));
            }
         }
      }
   }

   //── Sweep of highs (bear signal) ─────────────────────────────────
   if(highNow > g_SMC_LastSwingHigh) {
      double spikePips = (highNow - g_SMC_LastSwingHigh) / g_PipSize;
      if(spikePips >= SMC_MIN_SPIKE_PIPS && spikePips <= SMC_SweepSpikeMaxPips) {
         bool recovered = (askNow <= g_SMC_LastSwingHigh); // ask back below swept level
         if(recovered) {
            int slot = SMC_FindFreeSweepSlot();
            if(slot >= 0) {
               g_SMC_Sweeps[slot].active        = true;
               g_SMC_Sweeps[slot].bullish       = false;
               g_SMC_Sweeps[slot].sweptLevel    = g_SMC_LastSwingHigh;
               g_SMC_Sweeps[slot].spikeExtreme  = highNow;
               g_SMC_Sweeps[slot].spikePips     = spikePips;
               g_SMC_Sweeps[slot].sweepTime     = TimeCurrent();
               g_SMC_Sweeps[slot].sweepBar      = 0;
               g_SMC_Sweeps[slot].confirmed     = true;
               g_SMC_SweepCount++;
               Log_Add(LOG_INFO, StringFormat(
                  "💧 [SMC] Bear Sweep | Swept high: %.5f | Spike: %.1f pip | Ask now: %.5f",
                  g_SMC_LastSwingHigh, spikePips, askNow));
            }
         }
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_CheckOBZone
//  Updates the tested flag and zone-entry state for all active OBs.
//  Bid used for bullish OB (looking for price pulling back into zone
//  from above). Ask used for bearish OB (price rallying up into zone).
//════════════════════════════════════════════════════════════════════
void SMC_CheckOBZone() {
   double askPrice = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bidPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   for(int i = 0; i < SMC_MAX_OB; i++) {
      if(!g_SMC_OBs[i].active) continue;
      if(g_SMC_OBs[i].bullish) {
         if(bidPrice >= g_SMC_OBs[i].obLow && bidPrice <= g_SMC_OBs[i].obHigh)
            g_SMC_OBs[i].tested = true;
      } else {
         if(askPrice >= g_SMC_OBs[i].obLow && askPrice <= g_SMC_OBs[i].obHigh)
            g_SMC_OBs[i].tested = true;
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_CheckFVGZone
//  Updates filling flag for all active, unfilled FVGs.
//  Bullish FVG fills when price pulls back DOWN into the gap (bid inside).
//  Bearish FVG fills when price rallies UP into the gap (ask inside).
//════════════════════════════════════════════════════════════════════
void SMC_CheckFVGZone() {
   double askPrice = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bidPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   for(int i = 0; i < SMC_MAX_FVG; i++) {
      if(!g_SMC_FVGs[i].active || g_SMC_FVGs[i].filled) continue;
      if(g_SMC_FVGs[i].bullish) {
         g_SMC_FVGs[i].filling = (bidPrice <= g_SMC_FVGs[i].gapHigh &&
                                   bidPrice >= g_SMC_FVGs[i].gapLow);
      } else {
         g_SMC_FVGs[i].filling = (askPrice >= g_SMC_FVGs[i].gapLow &&
                                   askPrice <= g_SMC_FVGs[i].gapHigh);
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_ComputeConfluenceBonus
//  Aggregates directional confluence bonuses from all active SMC
//  structures. Each type adds its configured bonus value when the
//  condition is met for that direction. Bonuses are strictly additive.
//  Multi-TF alignment bonus adds equally to both directions (it
//  is a quality multiplier, not a directional bias).
//════════════════════════════════════════════════════════════════════
void SMC_ComputeConfluenceBonus() {
   double bullBonus = 0.0;
   double bearBonus = 0.0;

   double askPrice = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bidPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   //── Order Block bonus ─────────────────────────────────────────────
   // Full bonus: price is inside the OB zone (tested)
   // Half bonus: price is within 5 pips of the OB edge (approaching)
   for(int i = 0; i < SMC_MAX_OB; i++) {
      if(!g_SMC_OBs[i].active) continue;
      if(g_SMC_OBs[i].bullish) {
         bool inZone      = (bidPrice >= g_SMC_OBs[i].obLow && bidPrice <= g_SMC_OBs[i].obHigh);
         bool approaching = (!inZone && bidPrice > g_SMC_OBs[i].obHigh &&
                              (bidPrice - g_SMC_OBs[i].obHigh) / g_PipSize <= 5.0);
         if(inZone || g_SMC_OBs[i].tested) bullBonus += SMC_OBConfluenceBonus;
         else if(approaching)              bullBonus += SMC_OBConfluenceBonus * 0.5;
      } else {
         bool inZone      = (askPrice >= g_SMC_OBs[i].obLow && askPrice <= g_SMC_OBs[i].obHigh);
         bool approaching = (!inZone && askPrice < g_SMC_OBs[i].obLow &&
                              (g_SMC_OBs[i].obLow - askPrice) / g_PipSize <= 5.0);
         if(inZone || g_SMC_OBs[i].tested) bearBonus += SMC_OBConfluenceBonus;
         else if(approaching)              bearBonus += SMC_OBConfluenceBonus * 0.5;
      }
   }

   //── FVG bonus ─────────────────────────────────────────────────────
   for(int i = 0; i < SMC_MAX_FVG; i++) {
      if(!g_SMC_FVGs[i].active || g_SMC_FVGs[i].filled) continue;
      if(g_SMC_FVGs[i].bullish && g_SMC_FVGs[i].filling) bullBonus += SMC_FVGConfluenceBonus;
      else if(!g_SMC_FVGs[i].bullish && g_SMC_FVGs[i].filling) bearBonus += SMC_FVGConfluenceBonus;
   }

   //── BOS bonus ─────────────────────────────────────────────────────
   for(int i = 0; i < SMC_MAX_BOS; i++) {
      if(!g_SMC_BOS_Events[i].active) continue;
      if(g_SMC_BOS_Events[i].bullish) bullBonus += SMC_BOSConfluenceBonus;
      else                             bearBonus += SMC_BOSConfluenceBonus;
   }

   //── CHoCH bonus ───────────────────────────────────────────────────
   for(int i = 0; i < SMC_MAX_CHOCH; i++) {
      if(!g_SMC_CHoCH_Events[i].active) continue;
      if(g_SMC_CHoCH_Events[i].bullish) bullBonus += SMC_CHoCHConfluenceBonus;
      else                               bearBonus += SMC_CHoCHConfluenceBonus;
   }

   //── Sweep bonus ───────────────────────────────────────────────────
   for(int i = 0; i < SMC_MAX_SWEEP; i++) {
      if(!g_SMC_Sweeps[i].active || !g_SMC_Sweeps[i].confirmed) continue;
      if(g_SMC_Sweeps[i].bullish) bullBonus += SMC_SweepConfluenceBonus;
      else                        bearBonus += SMC_SweepConfluenceBonus;
   }

   //── Multi-TF alignment bonus (symmetric) ─────────────────────────
   if(g_SMC_Context.multiTFAligned) {
      bullBonus += (double)SMC_MultiTFAlignBonus;
      bearBonus += (double)SMC_MultiTFAlignBonus;
   }

   g_SMC_Context.bullConfluenceBonus = bullBonus;
   g_SMC_Context.bearConfluenceBonus = bearBonus;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_CheckMultiTFAlignment
//  Checks whether H1 and the current chart TF share the same
//  structural bias (both bullish or both bearish).
//  Alignment is detected via simple H1 momentum: close[1] vs close[10].
//  Only meaningful when current TF < H1 — skipped otherwise.
//════════════════════════════════════════════════════════════════════
void SMC_CheckMultiTFAlignment() {
   g_SMC_Context.multiTFAligned = false;

   // If we are on H1 or higher, multi-TF alignment is not computed
   if(Period() >= PERIOD_H1) return;

   int h1TotalBars = Bars(_Symbol, PERIOD_H1);
   if(h1TotalBars < 12) return;

   double h1CloseRecent = iClose(_Symbol, PERIOD_H1, 1);
   double h1ClosePast   = iClose(_Symbol, PERIOD_H1, 10);
   bool   h1Bullish     = (h1CloseRecent > h1ClosePast);

   // Current TF bias from swing structure
   bool currBullish = g_SMC_TrendBullish;

   g_SMC_Context.multiTFAligned = (h1Bullish == currBullish);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_UpdateContext
//  Rebuilds all fields of g_SMC_Context from live array state.
//  Confluence bonus and multiTFAligned are already written by their
//  own functions before this is called; they are preserved here.
//════════════════════════════════════════════════════════════════════
void SMC_UpdateContext() {
   double askPrice = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bidPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   //── OB context fields ─────────────────────────────────────────────
   g_SMC_Context.inBullOBZone      = false;
   g_SMC_Context.inBearOBZone      = false;
   g_SMC_Context.nearestBullOBHigh = 0.0;
   g_SMC_Context.nearestBullOBLow  = 0.0;
   g_SMC_Context.nearestBearOBHigh = 0.0;
   g_SMC_Context.nearestBearOBLow  = 0.0;
   g_SMC_Context.activeBullOBCount = 0;
   g_SMC_Context.activeBearOBCount = 0;

   double nearestBullDist = DBL_MAX;
   double nearestBearDist = DBL_MAX;

   for(int i = 0; i < SMC_MAX_OB; i++) {
      if(!g_SMC_OBs[i].active) continue;
      double midZone = (g_SMC_OBs[i].obHigh + g_SMC_OBs[i].obLow) * 0.5;
      if(g_SMC_OBs[i].bullish) {
         g_SMC_Context.activeBullOBCount++;
         if(bidPrice >= g_SMC_OBs[i].obLow && bidPrice <= g_SMC_OBs[i].obHigh)
            g_SMC_Context.inBullOBZone = true;
         double dist = MathAbs(bidPrice - midZone);
         if(dist < nearestBullDist) {
            nearestBullDist = dist;
            g_SMC_Context.nearestBullOBHigh = g_SMC_OBs[i].obHigh;
            g_SMC_Context.nearestBullOBLow  = g_SMC_OBs[i].obLow;
         }
      } else {
         g_SMC_Context.activeBearOBCount++;
         if(askPrice >= g_SMC_OBs[i].obLow && askPrice <= g_SMC_OBs[i].obHigh)
            g_SMC_Context.inBearOBZone = true;
         double dist = MathAbs(askPrice - midZone);
         if(dist < nearestBearDist) {
            nearestBearDist = dist;
            g_SMC_Context.nearestBearOBHigh = g_SMC_OBs[i].obHigh;
            g_SMC_Context.nearestBearOBLow  = g_SMC_OBs[i].obLow;
         }
      }
   }

   //── FVG context fields ────────────────────────────────────────────
   g_SMC_Context.bullFVGPresent     = false;
   g_SMC_Context.bearFVGPresent     = false;
   g_SMC_Context.inBullFVG          = false;
   g_SMC_Context.inBearFVG          = false;
   g_SMC_Context.activeBullFVGCount = 0;
   g_SMC_Context.activeBearFVGCount = 0;

   for(int i = 0; i < SMC_MAX_FVG; i++) {
      if(!g_SMC_FVGs[i].active || g_SMC_FVGs[i].filled) continue;
      if(g_SMC_FVGs[i].bullish) {
         g_SMC_Context.activeBullFVGCount++;
         g_SMC_Context.bullFVGPresent = true;
         if(g_SMC_FVGs[i].filling) g_SMC_Context.inBullFVG = true;
      } else {
         g_SMC_Context.activeBearFVGCount++;
         g_SMC_Context.bearFVGPresent = true;
         if(g_SMC_FVGs[i].filling) g_SMC_Context.inBearFVG = true;
      }
   }

   //── BOS context fields ────────────────────────────────────────────
   g_SMC_Context.recentBullBOS = false;
   g_SMC_Context.recentBearBOS = false;
   g_SMC_Context.lastBOSLevel  = 0.0;
   g_SMC_Context.lastBOSTime   = 0;

   datetime latestBOSTime = 0;
   for(int i = 0; i < SMC_MAX_BOS; i++) {
      if(!g_SMC_BOS_Events[i].active) continue;
      if(g_SMC_BOS_Events[i].bullish) g_SMC_Context.recentBullBOS = true;
      else                             g_SMC_Context.recentBearBOS = true;
      if(g_SMC_BOS_Events[i].eventTime > latestBOSTime) {
         latestBOSTime              = g_SMC_BOS_Events[i].eventTime;
         g_SMC_Context.lastBOSLevel = g_SMC_BOS_Events[i].brokenLevel;
         g_SMC_Context.lastBOSTime  = g_SMC_BOS_Events[i].eventTime;
      }
   }

   //── CHoCH context fields ──────────────────────────────────────────
   g_SMC_Context.recentBullCHoCH           = false;
   g_SMC_Context.recentBearCHoCH           = false;
   g_SMC_Context.lastCHoCHLevel            = 0.0;
   g_SMC_Context.lastCHoCHDisplacementPips = 0.0;
   g_SMC_Context.lastCHoCHTime             = 0;

   datetime latestCHoCHTime = 0;
   for(int i = 0; i < SMC_MAX_CHOCH; i++) {
      if(!g_SMC_CHoCH_Events[i].active) continue;
      if(g_SMC_CHoCH_Events[i].bullish) g_SMC_Context.recentBullCHoCH = true;
      else                               g_SMC_Context.recentBearCHoCH = true;
      if(g_SMC_CHoCH_Events[i].eventTime > latestCHoCHTime) {
         latestCHoCHTime                          = g_SMC_CHoCH_Events[i].eventTime;
         g_SMC_Context.lastCHoCHLevel             = g_SMC_CHoCH_Events[i].brokenLevel;
         g_SMC_Context.lastCHoCHDisplacementPips  = g_SMC_CHoCH_Events[i].displacementPips;
         g_SMC_Context.lastCHoCHTime              = g_SMC_CHoCH_Events[i].eventTime;
      }
   }

   //── Sweep context fields ──────────────────────────────────────────
   g_SMC_Context.sweepDetected  = false;
   g_SMC_Context.bullSweep      = false;
   g_SMC_Context.bearSweep      = false;
   g_SMC_Context.lastSweepTime  = 0;

   datetime latestSweepTime = 0;
   for(int i = 0; i < SMC_MAX_SWEEP; i++) {
      if(!g_SMC_Sweeps[i].active || !g_SMC_Sweeps[i].confirmed) continue;
      g_SMC_Context.sweepDetected = true;
      if(g_SMC_Sweeps[i].bullish) g_SMC_Context.bullSweep = true;
      else                        g_SMC_Context.bearSweep  = true;
      if(g_SMC_Sweeps[i].sweepTime > latestSweepTime) {
         latestSweepTime                = g_SMC_Sweeps[i].sweepTime;
         g_SMC_Context.lastSweepTime    = g_SMC_Sweeps[i].sweepTime;
      }
   }

   //── Entry requirement gates ───────────────────────────────────────
   g_SMC_Context.obRequirementMet =
      (!SMC_RequireOBForEntry) ||
      (g_SMC_Context.inBullOBZone || g_SMC_Context.inBearOBZone);

   g_SMC_Context.fvgRequirementMet =
      (!SMC_RequireFVGFill) ||
      (g_SMC_Context.inBullFVG || g_SMC_Context.inBearFVG);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — Slot finders
//  All arrays are fixed-size. When full, the oldest entry is evicted
//  (FIFO). ZeroMemory on an array element is valid in MQL5 because
//  array subscripts are addressable lvalues (not ternary temporaries).
//════════════════════════════════════════════════════════════════════
int SMC_FindFreeOBSlot() {
   for(int i = 0; i < SMC_MAX_OB; i++)
      if(!g_SMC_OBs[i].active) return i;
   // All slots full — evict oldest by formedTime
   int      oldest  = 0;
   datetime oldestT = g_SMC_OBs[0].formedTime;
   for(int i = 1; i < SMC_MAX_OB; i++) {
      if(g_SMC_OBs[i].formedTime < oldestT) { oldest = i; oldestT = g_SMC_OBs[i].formedTime; }
   }
   ZeroMemory(g_SMC_OBs[oldest]);
   return oldest;
}

int SMC_FindFreeFVGSlot() {
   for(int i = 0; i < SMC_MAX_FVG; i++)
      if(!g_SMC_FVGs[i].active) return i;
   int      oldest  = 0;
   datetime oldestT = g_SMC_FVGs[0].formedTime;
   for(int i = 1; i < SMC_MAX_FVG; i++) {
      if(g_SMC_FVGs[i].formedTime < oldestT) { oldest = i; oldestT = g_SMC_FVGs[i].formedTime; }
   }
   ZeroMemory(g_SMC_FVGs[oldest]);
   return oldest;
}

int SMC_FindFreeBOSSlot() {
   for(int i = 0; i < SMC_MAX_BOS; i++)
      if(!g_SMC_BOS_Events[i].active) return i;
   int      oldest  = 0;
   datetime oldestT = g_SMC_BOS_Events[0].eventTime;
   for(int i = 1; i < SMC_MAX_BOS; i++) {
      if(g_SMC_BOS_Events[i].eventTime < oldestT) { oldest = i; oldestT = g_SMC_BOS_Events[i].eventTime; }
   }
   ZeroMemory(g_SMC_BOS_Events[oldest]);
   return oldest;
}

int SMC_FindFreeCHoCHSlot() {
   for(int i = 0; i < SMC_MAX_CHOCH; i++)
      if(!g_SMC_CHoCH_Events[i].active) return i;
   int      oldest  = 0;
   datetime oldestT = g_SMC_CHoCH_Events[0].eventTime;
   for(int i = 1; i < SMC_MAX_CHOCH; i++) {
      if(g_SMC_CHoCH_Events[i].eventTime < oldestT) { oldest = i; oldestT = g_SMC_CHoCH_Events[i].eventTime; }
   }
   ZeroMemory(g_SMC_CHoCH_Events[oldest]);
   return oldest;
}

int SMC_FindFreeSweepSlot() {
   for(int i = 0; i < SMC_MAX_SWEEP; i++)
      if(!g_SMC_Sweeps[i].active) return i;
   int      oldest  = 0;
   datetime oldestT = g_SMC_Sweeps[0].sweepTime;
   for(int i = 1; i < SMC_MAX_SWEEP; i++) {
      if(g_SMC_Sweeps[i].sweepTime < oldestT) { oldest = i; oldestT = g_SMC_Sweeps[i].sweepTime; }
   }
   ZeroMemory(g_SMC_Sweeps[oldest]);
   return oldest;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — Swing High / Low detection
//
//  A confirmed swing high at bar index 'bar':
//    iHigh(bar) is strictly greater than iHigh of every bar within
//    'lookback' bars on BOTH sides of the pivot.
//
//  A confirmed swing low at bar index 'bar':
//    iLow(bar) is strictly less than iLow of every bar within
//    'lookback' bars on BOTH sides.
//
//  Boundary check: if there are not enough bars on either side the
//  function returns false (pivot is unconfirmed).
//════════════════════════════════════════════════════════════════════
bool SMC_IsSwingHigh(int bar, int lookback) {
   double pivHigh = iHigh(_Symbol, PERIOD_CURRENT, bar);
   int    total   = Bars(_Symbol, PERIOD_CURRENT);
   for(int j = 1; j <= lookback; j++) {
      if(bar - j < 0 || bar + j >= total) return false;
      if(iHigh(_Symbol, PERIOD_CURRENT, bar - j) >= pivHigh) return false;
      if(iHigh(_Symbol, PERIOD_CURRENT, bar + j) >= pivHigh) return false;
   }
   return true;
}

bool SMC_IsSwingLow(int bar, int lookback) {
   double pivLow = iLow(_Symbol, PERIOD_CURRENT, bar);
   int    total  = Bars(_Symbol, PERIOD_CURRENT);
   for(int j = 1; j <= lookback; j++) {
      if(bar - j < 0 || bar + j >= total) return false;
      if(iLow(_Symbol, PERIOD_CURRENT, bar - j) <= pivLow) return false;
      if(iLow(_Symbol, PERIOD_CURRENT, bar + j) <= pivLow) return false;
   }
   return true;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC_BodyPct
//  Returns body size as a percentage of the full candle range.
//  Used to qualify Order Block candles (doji bodies are rejected).
//  Returns 0 if range is zero (degenerate bar).
//════════════════════════════════════════════════════════════════════
double SMC_BodyPct(double open, double high, double low, double close) {
   double range = high - low;
   if(range <= 0.0) return 0.0;
   return (MathAbs(close - open) / range) * 100.0;
}

#endif // SK_STOP_BOT_SMCENGINE_MQH
