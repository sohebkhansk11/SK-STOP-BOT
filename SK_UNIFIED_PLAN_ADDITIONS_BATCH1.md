# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 1 of Remaining Files)
## New unique content extracted from: Core.mqh, GridEngine.mqh, HedgeManager.mqh, SignalGenerator.mqh, LevelDetector.mqh, SafetySystems.mqh

**Status:** Supplement to SK_STOP_BOT_UNIFIED_CONSOLIDATED_PLAN.md  
**Batch:** MQL5 Source Code Modules (Files read: 5 of 131 remaining)  
**Authority:** MQL5 source code overrides all specification documents on any conflict.

---

# SECTION A — EXACT CONSTANTS FROM CODE (Not in Specification Documents)

```
SK_MAX_MODULES         = 32      — Max registered modules
SK_MAX_GRID_LEVELS     = 20      — Absolute ceiling (AUTH-02)
SK_MAX_SR_LEVELS       = 50      — Max tracked S/R levels in registry
SK_MAX_NEWS_EVENTS     = 100     — Max news events in memory
SK_MAX_HISTORY         = 500     — Max closed trade history records
SK_MAX_PENDING_TREES   = 4       — P001/P002/P007/P008

HM_HEDGE_MAGIC_OFFSET  = 100     — Hedge positions use MagicNumber + 100
HM_SHADOW_THRESHOLD    = $50.0   — USD virtual profit before shadow converts to real
HM_MICRO_STEP_COOLDOWN = 60s     — Minimum seconds between micro-recovery steps
HM_RETRY_MAX           = 3       — OrderSend retry attempts for hedge
HM_RETRY_DELAY_MS      = 500ms   — Delay between retry attempts

SS_FC_FORCE_DELAY_SEC  = 30s     — Countdown before FC_FORCE executes
SS_NOLOSS_LOCK_PCT     = 0.50    — No-Loss fires when PnL drops to 50% of peak
SS_SEMI_AUTO_EXPIRY    = 60s     — Semi-Auto suggestion timeout
SS_CB_MARGIN_COLLAPSE  = 50.0%   — Circuit Breaker T4 trigger (extreme margin)
SS_CB_CODE_LEN         = 6 chars — Resume code length
SS_DERISK_MARGIN       = 200.0%  — FC_DERISK trigger threshold

LD_MAX_SWING_BARS      = 500     — Bars scanned for swing high/low detection
LD_CLUSTER_PIPS        = 20 pips — Proximity radius for level clustering
LD_MAX_RAW_LEVELS      = 100     — Max raw levels before merge
LD_INVALIDATION_BREACHES = 3     — Consecutive breaches to invalidate level

GE_MIN_MARGIN_L9_12    = 300%    — Margin floor for L9–L12
GE_MIN_MARGIN_L13_16   = 300%    — Margin floor for L13–L16 (+ no active hedge recovery)
GE_MIN_MARGIN_L17_20   = 400%    — Margin floor for L17–L20

SG_COOLDOWN_SECONDS    = 60s     — Min time between same-direction signals
```

---

# SECTION B — CORRECT 6-FACTOR SCORING FORMULA (Code-Verified)

**Important correction:** Specification documents say "135-point raw" but code confirms total max = **100 points** (already normalized). No conversion needed.

| Factor | Code Constant | Exact Points | Point Scale |
|---|---|---|---|
| F1 Touch Count | LD_SCORE_TOUCH_MAX = 25 | 1 touch=5, 2=10, 3=15, 4=20, 5+=25 | Max 25 pts |
| F2 MTF Alignment | LD_SCORE_MTF_MAX = 20 | 1 TF=5, 2 TF=10, 3 TF=15, 4 TF=18, 5 TF=20 | Max 20 pts |
| F3 Level Age | LD_SCORE_AGE_MAX = 15 | <1d=5, 1-7d=10, 7-30d=15, 30-48d=12, >48d=8 | Max 15 pts |
| F4 Price Distance | LD_SCORE_DISTANCE_MAX = 15 | ≤10 pips=15, ≤20=12, ≤30=8, ≤50=4, >50=0 | Max 15 pts |
| F5 Pattern | LD_SCORE_PATTERN_MAX = 15 | Hammer/SS=15, Engulfing=10, None=0 | Max 15 pts |
| F6 Volume | LD_SCORE_VOLUME_MAX = 10 | ≥VolumeThresholdPct%=10, ≥120%=6, <120%=0 | Max 10 pts |
| **TOTAL** | | | **Max 100 pts** |

**F3 Age Note:** Levels 30–48 days old score 12 (not 15 — slight drop). Levels >48 days old score 8 (time-decay to 8, NOT to 0). Old levels retain partial validity.

**Cluster merge algorithm:** When two levels are within LD_CLUSTER_PIPS (20 pips), they merge. The merged price = weighted average by touch count: `price = (price1 × count1 + price2 × count2) / (count1 + count2)`. TF bitmaps OR'd together. Touch counts added.

---

# SECTION C — LOT SCALING PER GRID LEVEL (Unique to GridEngine.mqh)

This is **not in any specification document** — only in code:

```
L1–L8:  baseLot × 1.0 (no scaling — normal lot)
L9–L12: baseLot × (1.10)^(level-8)    [+10% per level above L8]
         L9:  ×1.10  | L10: ×1.21 | L11: ×1.33 | L12: ×1.46
L13–L16: baseLot × (1.10)^4 × (1.15)^(level-12)  [+15% per level above L12]
         L13: ×1.68 | L14: ×1.93 | L15: ×2.21 | L16: ×2.54
L17–L20: baseLot × (1.10)^4 × (1.15)^4 × (1.20)^(level-16)  [+20% per level above L16]
         L17: ×3.05 | L18: ×3.66 | L19: ×4.39 | L20: ×5.27
```

All scaled lots are clamped by `min(MaxLotSize, broker_max_lot)` and rounded to broker step.

**Grid trigger direction (confirmed from code):**
- BUY grid: adverse move = price **FALLS** → L2 triggered when `bid <= lastEntry - effectiveSpacing × pipSize`
- SELL grid: adverse move = price **RISES** → L2 triggered when `bid >= lastEntry + effectiveSpacing × pipSize`

**Grid spacing frozen at session open:** The `spacingAtOpen` field in `SK_GridSession` struct captures the effective spacing when L1 was placed. This value is stored for reference but each level recalculates spacing fresh at trigger time using `GE_CalcEffectiveSpacing()` with current ATR.

**L17+ sets SAFETY_FREEZE state:** When L17 or higher is entered, `SK_SetState(S6_SAFETY_FREEZE)` is called — dashboard shows critical state even though new entries proceed (gate is passed).

---

# SECTION D — HEDGE SYSTEM PRECISE MECHANICS (From HedgeManager.mqh)

**Hedge magic number:** `MagicNumber + 100` — hedge positions are isolated from grid positions. `EE_SyncPositions()` only syncs standard MagicNumber positions, so hedge orders never appear in `g_Positions[]` array.

**Hedge has NO broker TP:** `req.tp = 0.0` — Hedge positions have no take profit set at broker level. The HedgeManager controls all exit via micro-recovery or manual command. This is intentional — the micro-recovery system manages the exit precisely.

**Hedge lot calculation (exact):**  
`hedgeLots = sess.totalLots` (exactly matches total grid exposure)  
Constrained by: `min(MaxLotSize, broker_max_lot)`, then rounded down to broker lot step.

**Breakthrough detection uses L1 ENTRY PRICE, not the S/R level price:**
- BUY grid: `outBreakthroughPx = sess.entryPrice_L1 - breakDist` (distance from L1 entry, not from support level)
- SELL grid: `outBreakthroughPx = sess.entryPrice_L1 + breakDist`
- **Important:** If BounceDistance is 30 pips and HedgeBreakthroughPips is also 30, the hedge activates when price falls 30 pips below the first BUY entry, which is already 30 pips above support — meaning hedge fires when price returns to the original support level.

**Shadow hedge conversion:** Shadow converts to real when `virtualPnL >= HM_SHADOW_THRESHOLD ($50.0)`. The virtual P&L is tracked by updating `hstate.virtualPnL` each tick based on `(currentPrice - entryPrice) × lots × tickValue`.

**Micro recovery cooldown:** Between each micro-recovery step, minimum 60 seconds must elapse (`HM_MICRO_STEP_COOLDOWN`). This prevents rapid-fire partial closes that could exhaust the hedge before the price moves.

---

# SECTION E — SIGNAL GENERATOR PRECISE LOGIC (From SignalGenerator.mqh)

**Trend alignment exact formula (H1 EMA):**
```
BUY  aligned = (EMA9_H1 > EMA34_H1) AND (Bid > EMA200_H1)
SELL aligned = (EMA9_H1 < EMA34_H1) AND (Bid < EMA200_H1)
```
EMA is always calculated on **H1 timeframe** regardless of chart timeframe.  
If EMA calculation fails (INVALID_HANDLE) → returns `true` (neutral, don't block signal).

**Touch zone geometry (exact):**
```
BUY touch zone:  bid >= ManualSupport AND bid <= ManualSupport + (BounceDistance × pipSize)
                 (price must be AT or just ABOVE the support, within the bounce range)
SELL touch zone: bid <= ManualResistance AND bid >= ManualResistance - (BounceDistance × pipSize)
                 (price must be AT or just BELOW the resistance)
```

**Rejection measurement (lookback 5 bars on M15):**
```
BUY rejection  = (levelPrice - lowestLow_last5M15bars) / pipSize
SELL rejection = (highestHigh_last5M15bars - levelPrice) / pipSize
```
Volume confirmation checked on **M15** timeframe (50-bar average), not H1.

**AI confidence lot adjustment (exact formula):**
```
confFactor = 1.0 + ((confidenceScore - 70.0) / 100.0) × 0.3
confFactor = clamp(confFactor, 0.7, 1.3)
lotSize = lotSize × confFactor
```
At confidence 70: factor = 1.0 (no change)  
At confidence 100: factor = 1.30 (+30%)  
At confidence 50: factor = 0.94 (−6%)  
Applies only when `EnableAILotSizing = true AND confidenceScore >= 50`.

**Win streak booster (exact formula):**
```
if(g_ConsecWins >= 3 AND EnableStreakBooster)
   lotSize = lotSize × min(1.0 + (g_ConsecWins - 2) × 0.05, 1.25)
   At 3 wins: ×1.05 | 4 wins: ×1.10 | 5 wins: ×1.15 | 6+ wins: ×1.25 (capped)
```

**Manual levels get confidence 80:** When `ManualSupport > 0`, the EA assigns `confidenceScore = 80` to that level without calculating the 6-factor score. ManualResistance similarly.

**Signal cooldown:** After any signal fires (regardless of whether a trade was placed), a 60-second cooldown prevents the same direction from firing again. Different direction signals are not affected.

---

# SECTION F — SAFETY SYSTEMS PRECISE MECHANICS (From SafetySystems.mqh)

## A3-031 No-Loss Auto-Booking — 5-State Machine

```
NL_MONITORING   → totalPnL >= NoLossTriggerUSD → ARM
NL_TRIGGERED    → track peak, fire when PnL drops to peak × 0.50 → PARTIAL_CLOSE
NL_PARTIAL_CLOSE → close worst position + lock BE on all → LOCKED
NL_LOCKED       → PnL recovers above threshold → RE-ARM (back to TRIGGERED)
                  all positions gone → RESET
NL_RESET        → back to MONITORING
```

**Lock threshold:** `totalPnL <= g_SS_NL_PeakFloating × 0.50` (hardcoded 50% of peak)  
Note: The parameter `NoLossReversalPercent = 25` in B8 appears to be for a different trigger calculation — the code constant 0.50 controls the lock. Developer should verify wiring.

**"Worst position" close logic:** Compares `ExitEngine_FloatingPnL(DIR_BUY)` vs `ExitEngine_FloatingPnL(DIR_SELL)`. Closes the WORST direction's most-negative-floating position first.

## A3-032 Force Close Prevention — Behavior Per Tier

**FC_WATCH:** No action. Reset force timer if previously active.

**FC_FREEZE:** No action here — blocking of new entries is enforced by `EntryEngine Gate 4 (EE_SafetyGateCheck)`. Not by SafetySystems module directly.

**FC_DERISK (per-tick):** Closes **one** worst-floating BUY position if BUY is net negative, then **one** worst-floating SELL position if SELL is net negative. Maximum 2 closes per tick (one per direction). Continues every tick while in DERISK.

**FC_FORCE (30-second countdown):**  
Timer starts on first tick where FC_FORCE condition is met.  
Warning logged every 10 seconds: "FC_FORCE T-Xs".  
At 30s: executes `ExitEngine_ForceCloseAll()` + `HedgeManager_ForceCloseAll()` + `PendingTrees_CancelAll()` + sets `S8_EMERGENCY` state.

## Circuit Breaker — 5 Triggers (Code-Confirmed)

1. **T1:** MaxDrawdownPercent breach (peak to current equity)
2. **T2:** DailyLossLimit breach (realized PnL today)
3. **T3:** Loss streak ≥ 5 consecutive losses (`g_ConsecLosses`)
4. **T4:** Margin < 50% (extreme collapse — `SS_CB_MARGIN_COLLAPSE`)
5. **T5:** Manual trigger (external command via Telegram/dashboard)

**CB default behavior = KEEP_OPEN:** `g_SS_CB_KeepOpen = true` — positions stay open when CB fires. Only new entries blocked. Resume: `/resumetrading [6-char-code]`.

**CB persistence:** State saved to `"SK_STOP_BOT\circuit_breaker.json"` so it survives EA restart.

---

# SECTION G — EA STATE MACHINE (9 States, From Core.mqh)

```
S0_INIT           — Initializing (OnInit in progress)
S1_IDLE           — Ready, no active signal or positions
S2_SIGNAL_DETECT  — Level touched, scanning for confirmation
S3_ACTIVE_TRADING — Grid active (at least 1 position open)
S4_HEDGE_ACTIVE   — Hedge position running
S5_RECOVERY       — Micro hedge recovery in progress
S6_SAFETY_FREEZE  — Entry blocked (A3-032 FREEZE tier or L17+)
S7_SAFETY_PAUSED  — Session/news pause (no new trades)
S8_EMERGENCY      — Hard stop (Circuit Breaker active)
```

**State transitions relevant to coding:**
- `S8_EMERGENCY` is the terminal state — only `/resumetrading` command exits it
- `S6_SAFETY_FREEZE` automatically triggers when L17+ grid level is placed
- `S4_HEDGE_ACTIVE` persists until hedge fully closed (via micro-recovery or manual)
- `S5_RECOVERY` overlaps with `S4_HEDGE_ACTIVE` when micro recovery is running

---

# SECTION H — IMPORTANT CORRECTIONS VS SPECIFICATION DOCUMENTS

| Item | Spec Document Says | Code Confirms |
|---|---|---|
| Max raw score | "135 points" | 100 points (F1+F2+F3+F4+F5+F6 = 25+20+15+15+15+10 = 100) |
| Circuit Breaker triggers | "6 triggers" | 5 triggers (T1-T5) |
| CB default | Not specified | KEEP_OPEN = true (positions stay) |
| No-Loss lock threshold | "25% reversal" (B8 param) | Code uses 50% hardcoded constant |
| Hedge TP | Not specified | NO broker TP set on hedge orders |
| Hedge magic | Not specified | MagicNumber + 100 |
| Hedge breakthrough | "30 pips below support" | 30 pips below L1 ENTRY PRICE (different!) |
| L17+ grid | "block new entries" | Places position AND sets SAFETY_FREEZE state |
| Lot scaling L9-L20 | Not in any spec doc | +10%/+15%/+20% per level above range |
| Signal cooldown | Not documented | 60 seconds between same-direction signals |
| Volume check timeframe | Not specified | M15 bars (not H1) |
| EMA for trend | "H1/H4/D1 EMAs" | Only H1 EMA9/34/200 used in SG module |
| Manual level confidence | Not specified | Hardcoded to 80 |

---

# SECTION I — PENDING TREE STRUCT (SK_PendingTree, from Core.mqh)

```cpp
struct SK_PendingTree {
   ENUM_SK_PENDING_STATE state;      // IDLE/ACTIVE/PARTIAL_FILL/COMPLETE/CANCELLED
   ENUM_SK_TRADE_DIR     direction;
   int                   treeType;   // 0=BuyStop 1=SellStop 2=BuyLimit 3=SellLimit
   ulong                 tickets[20]; // Up to 20 orders per tree
   int                   levelCount;  // How many orders were placed
   int                   filledCount; // How many have been filled
   double                basePrice;   // Starting level
   double                spacing;     // Spacing between levels
   datetime              placedTime;  // When tree was placed
   datetime              expiryTime;  // 0 = GTC (no expiry)
};
```

**Key facts from struct:**
- Up to 20 orders per tree (not just 8 as default)
- expiry = 0 means GTC (BuyLimit/SellLimit trees are GTC by default)
- Buy/Sell Stop trees get a specific expiry time (24h from placement)
- State machine tracks partial fills separately from complete

---

# SECTION J — SESSION DEFINITIONS (Exact UTC Hours, from Core.mqh)

```
SESSION_ASIAN    = 00:00–09:00 UTC  (Low liquidity, wider spreads)
SESSION_LONDON   = 08:00–17:00 UTC  (High liquidity, best conditions)
SESSION_NEW_YORK = 13:00–22:00 UTC  (High liquidity)
SESSION_OVERLAP  = 13:00–17:00 UTC  (London+NY overlap — highest liquidity)
SESSION_DEAD     = 22:00–00:00 UTC  (Very low liquidity, avoid trading)
```

---

# SECTION K — ADAPTIVE SNAPSHOT STRUCT (What Gets Saved/Reverted)

```cpp
struct SK_AdaptiveSnapshot {
   datetime snapshotTime;
   double   preLotSize;
   int      preGridSpacing;
   int      preTakeProfit;
   int      preConfidenceThreshold;
   int      preBreakevenPercent;
   double   preRiskScale;
   double   weekWinRate;
   double   weekProfitFactor;
   int      weekTrades;
   string   changeReason;
};
```

When adaptive rollback triggers, EXACTLY these 6 parameters are reverted:
LotSize, GridSpacing, TakeProfit, ConfidenceThreshold, BreakevenPercent, RiskScale.

---

# SECTION L — TRADE RECORD STRUCT (What Goes in trades.csv)

```cpp
struct SK_TradeRecord {
   ulong    ticket;
   int      direction;
   double   openPrice;
   double   closePrice;
   double   lots;
   double   grossPnL;
   double   commission;
   double   netPnL;
   double   pips;
   datetime openTime;
   datetime closeTime;
   int      gridLevel;
   int      eventId;       // EV_E001 through EV_E027
   string   closeReason;   // "TP", "BE", "HEDGE_RECOVERY", etc.
   double   confluenceScore; // The score that led to the entry
};
```

**New field vs specification:** `confluenceScore` (the entry confidence) is stored in every trade record. This enables retrospective analysis: "Were high-confidence trades more profitable?" Not mentioned in any specification document.

---

*Batch 1 complete. Files read: Core.mqh, GridEngine.mqh, HedgeManager.mqh, SignalGenerator.mqh, SafetySystems.mqh.*  
*Remaining unread: 126 files (Foundation parts 01–08B, Verification reports, Gap Closure docs, remaining MQL5 modules, Perplexity gap closure parts).*  
*Next batch: Foundation parts (PART-FOUNDATION-01.txt through PART-FOUNDATION-04.txt) + Verification Report_1.md*
