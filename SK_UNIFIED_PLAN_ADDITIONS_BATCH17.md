# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 17)
## 10 FILES READ 100%: PART-5A(182L) PART-5B(360L) PART-5C(637L) SK_EA_Part5A(902L) SK_EA_Part5B(669L) SK_EA_Part5B..(987L) SK_EA_Part5C(731L) SK_EA_Part5D(480L) PART7-unicode(904L) SK_EA_Part7(973L)

---

# SECTION A — PERPLEXITY PART5 SERIES — SUPERSEDED EVENT NUMBERING

## A.1 PART-5A, PART-5B Documents — SUPERSEDED

PART-5A (182L) and PART-5B (360L) use an INCORRECT OLD event numbering:
- E009=Grid L6, E010=Grid L7, E011=Max Grid, E012=Single TP, E013=Cascade TP, E014=Portfolio Close, E015=Breakeven
- E016=Breakeven Exit, E017/E018=Hedge, E019=Shadow Hedge, E020=Micro Hedge, E021=Daily Loss, E022=Spread, E023=Spread Normal

These documents are **SUPERSEDED** by Claude AI canonical 27-event system (AUTH-09). No unique coding content captured — all covered in Claude AI Part9A/9B/9C.

## A.2 SK_EA_Part5C (E016-E022) — Alternative Events SUPERSEDED

SK_EA_Part5C covers events with DIFFERENT definitions vs Claude AI:
- Perplexity E016 = Unusual Spread Detection (Claude AI = SELL Active Monitoring)
- Perplexity E017 = Pattern Confluence Detection
- Perplexity E018 = News Filter Event
- Perplexity E019 = Trend Booster Event
- Perplexity E020 = Progressive Lot Scaling
- Perplexity E021 = Session Management Filter
- Perplexity E022 = Daily Reset & Session Close

**Status:** Superseded by Claude AI canonical numbering. Key UNIQUE CONCEPTS captured below.

---

# SECTION B — UNIQUE EVENTS FROM PERPLEXITY PART5 — NOT IN CLAUDE AI 27

## B.1 TRAILING STOP EVENT (Perplexity E024 in SK_EA_Part5D)

**Status:** COMPLETELY ABSENT from Claude AI 27-event catalog. This is an 8th safety/exit mechanism.

### Trailing Stop Parameters (NEW)
```
TrailingStopPips       (int, units) — Distance to trail SL behind favorable price
TrailingActivationPips (int, units) — Min profit before trailing begins
UseMicroHedge          (bool) — Enable partial close variant with trail
```

### Trailing Stop Logic (MQL5-ready)
```
Activation: position profit in pips >= TrailingActivationPips
Trail initialise: SL = currentBid - TrailingStopPips × g_pipSize (BUY)
                       or currentBid + TrailingStopPips × g_pipSize (SELL)

On every favorable tick:
  newSL = currentBid - TrailingStopPips × g_pipSize  (BUY)
  IF newSL > position.sl: ModifyPosition(newSL)  // Only move SL in favorable direction

XAUUSD Example: BUY 0.40 lots @ 4780, trail=20 units, activation=15 units
  At 4798 (+18 > 15): trail starts → SL=4778
  At 4805: SL→4785 | At 4815: SL→4795 | At 4825: SL→4805 | At 4835: SL→4815
  Price reverses at 4840 → SL at 4820 hit → +$1,600 locked
  vs fixed TP at 4790 (+10) → only +$400
  Trail improvement: +$1,200 (+300%)
```

### Partial Close Variant (E024 - New Logic)
```
When trailing has moved far enough that remaining half can only close in profit:
  1. Close 50% of position at current market
  2. Tighten trail to 10 units on remaining 50%
  3. Squeeze maximum profit from remaining position

Example: At 4835, close 0.20 lots → +$1,100 realized
         Remaining 0.20 lots with 10-unit trail → if hit 4825: +$900
         Total: +$2,000 vs fixed TP +$400
```

### New Telegram Templates for Trailing Stop
```
T-TRAIL-001: "🎯 TRAILING STOP ACTIVE — {SYM} | Trail: {N} units | SL: {price} | Locked: +${profit}"
T-TRAIL-002: "🎯 TRAILING STOP HIT — {SYM} | Closed at {price} | Net: +${profit}"
T-TRAIL-003: "🎯 PARTIAL CLOSE + TRAIL TIGHTEN | Closed {lot} @ {price} = +${amt} | Remaining trail: {N}u"
```

## B.2 EMERGENCY EXIT EVENT (Perplexity E025 in SK_EA_Part5D)

Similar to Claude AI EVENT-026 Circuit Breaker but with specific implementation details:

### Emergency Exit Execution Sequence (New Details)
```
Step 1: Receive /closeall from Telegram — validate ChatID immediately
Step 2: Set EmergencyMode=true → blocks ALL new orders
Step 3: Cancel all pending orders FIRST (before closing positions)
Step 4: Close all open positions at market — MARKET ORDER per position
Step 5: Retry logic: up to 3 retries, 2-second gap between
  If all retries fail: log ERR_CLOSE_FAILED + send CRITICAL Telegram → trader close manually
Step 6: Freeze EA: AutoMode→OFF, NewEntriesAllowed→FALSE, PendingAllowed→FALSE, EmergencyLock→TRUE
Step 7: Resume ONLY via manual /restart or Dashboard RESTART button (NOT automatic)

Completion benchmark: 4 positions closed in 4 seconds (XAUUSD example)
```

## B.3 AUTO S/R LEVEL UPDATE EVENT (Perplexity E023 in SK_EA_Part5D)

Not directly in Claude AI 27 events (related to E019 Auto Mode Level Detected but distinct).

### Trigger Conditions (New Details)
```
Trigger A: Hourly (UpdateFrequencyMinutes = 60, configurable)
Trigger B: Event-based — fires immediately when ANY of:
  - Single candle moves > 1.5× ATR (volatility spike)
  - Volume spike above 200% of 20-bar average
  - Price breaks cleanly beyond current S/R band

Action sequence:
  1. Re-run full multi-TF S/R detection engine (M15 → D1)
  2. Compare new levels with stored levels
  3. Confirm stronger levels (score improved)
  4. Downgrade weaker levels (score deteriorated)
  5. Add genuinely new levels
  6. Remove cleanly broken levels
  7. Flag any active grid tied to a now-broken level for review
  8. If AutoProfileLoad enabled: auto-adjust grid parameters
```

---

# SECTION C — UNIQUE EVENTS FROM SK_EA_Part5C — FEATURE SPECS

## C.1 Pattern Confluence Detection (Perplexity E017)

A pattern confluence event fires when MULTIPLE confirmation signals align at the SAME SR level simultaneously. This is distinct from single-pattern detection.

### Confluence Scoring (NEW — not in Claude AI)
```
Confluence triggers when 3+ of these signals align at same SR level:
  1. Candlestick pattern (Hammer, Engulfing, etc.) at level — mandatory
  2. Volume spike > 150% of 50-bar average — mandatory
  3. EMA alignment (H1 + H4 same direction)
  4. Round number proximity (within 5 pips)
  5. Fibonacci level proximity (within 10 pips of 38.2/61.8)
  6. Pivot point proximity (PP, S1, S2, R1, R2)
  7. Trendline touch (S/R trendline)

Score: 1 point each. 3+ = MODERATE confluence. 5+ = HIGH confluence. 7 = MAXIMUM confluence.
High confluence → bonus to ConfidenceScore: +10 for HIGH, +5 for MODERATE.
```

## C.2 Trend Booster Lot Scaling (Perplexity E019)

### Trend Booster Application Rules (New Details)
```
EnableTrendBooster = true (toggle)
TrendBoosterMultiplier (default 1.25) — applies to LOT SIZE ONLY

Activation conditions:
  1. EMA alignment: H1 + H4 + D1 all aligned same direction (3/3)
  2. Trade direction MATCHES EMA alignment (WITH the trend)
  3. MinConfidenceThreshold passed normally

Final lot = BaseLot × TrendBoosterMultiplier (capped at MaxLotSize)
Counter-trend trades (against EMA): lot × 0.80 (counter-trend reduction)

Example: BaseLot=0.30, TBM=1.25, EMAs all bearish:
  WITH trend SELL: 0.30 × 1.25 = 0.375 lots (capped at MaxLotSize)
  AGAINST trend BUY: 0.30 × 0.80 = 0.24 lots
```

## C.3 Progressive Lot Scaling (Perplexity E020) — Grid-Level Based

### Per-Level Lot Escalation (New Details)
```
LotScalingMode = LINEAR (or FLAT or MARTINGALE)
LotScalingStep (double) = increment per level in LINEAR mode

LINEAR example: InitialLot=0.05, Step=0.01:
  L1: 0.05 | L2: 0.06 | L3: 0.07 | L4: 0.08 ... L8: 0.12

MARTINGALE example: InitialLot=0.05, Multiplier=1.5:
  L1: 0.05 | L2: 0.075 | L3: 0.113 | L4: 0.169 ... (dangerous)

All capped at MaxLotSize. Applied per-grid-level, not per-basket.
```

## C.4 Daily Reset & Session Close (Perplexity E022)

### Daily Reset Sequence (New Details)
```
Trigger: DayResetHour (default 00:00 server time) — fires via OnTimer

Actions in order:
  1. Lock all new entries during reset
  2. Close any grid positions with < GridSpacing profit remaining (avoid rollover cost)
  3. Record end-of-day equity for equity curve
  4. Reset DailyLossAccumulator = 0
  5. Reset DailyTradeCount = 0
  6. Update session peak equity baseline
  7. Run G3.01 adaptive learning cycle (extra post-day cycle)
  8. Generate daily_summary PDF / HTML
  9. Create daily ZIP export
  10. Send /daily_summary Telegram (if enabled)
  11. Unlock new entries
  12. Run G3.06 session performance evaluation

DayResetHour = 0 (server midnight), configurable
```

---

# SECTION D — ADAPTIVE LEARNING FULL SPEC (SK_EA_Part7)

## D.1 AdaptiveState Struct (Complete — NEW MQL5 Code)

```mql5
struct AdaptiveState {
    // Performance (computed fresh each cycle)
    int    tradeCount;       // Closed trades in last AdaptiveLookbackDays
    double winRate;          // Win% (0-100)
    double profitFactor;     // GrossProfit / ABS(GrossLoss)
    double avgWinPips;       // Average winning trade in pips
    double avgLossPips;      // Average losing trade in pips
    int    currentStreak;    // +N = N wins, -N = N losses (consecutive)
    
    // Equity curve (7-day regression)
    double equitySlope;      // Linear regression slope
    double equityRSquared;   // R² of 7-day equity regression (0-1)
    bool   equityCurveUp;    // slope > 0
    
    // Applied adjustment factors
    double riskScale;        // 0.80-1.10 lot multiplier
    double streakBooster;    // 1.00-1.25 applied on win streaks
    int    confidenceAdj;    // +/- points added to MinConfidenceThreshold
    
    datetime lastCycleTime;
    int      cyclesSinceReset;
};
AdaptiveState g_Adaptive;
```

## D.2 G3.01 — Performance-Based Adjustments (Full Logic)

**Cycle:** Every 60 min (AdaptiveCycleMinutes) + OnInit | Min 20 trades required

### Win Rate → MinConfidenceThreshold
```
winRate < 65.0 AND MinConf < 85: MinConf += 3
winRate > 82.0 AND MinConf > 65: MinConf -= 2
```

### Profit Factor → Lot Size
```
PF < 1.2 AND LotSize > BrokerMinLot×2: LotSize × 0.90 (10% cut)
PF > 2.0 AND LotSize < MaxSafetyLot×0.80: LotSize × 1.05 (5% increase)
```

### Avg Win Pips → TakeProfit
```
avgWinPips > TakeProfit × 1.5: TakeProfit = MIN(TP+2, 30) — expand
avgWinPips < TakeProfit × 0.70 AND TP > 8: TakeProfit = MAX(TP-1, 8) — contract
```

**XAUUSD Example:**
- 68 trades, winRate=61.8%, PF=1.09, avgWin=12.4 pips
- Action: MinConf 70%→73%, LotSize 0.30→0.27, TP unchanged (12.4 < 15 threshold)

## D.3 G3.02 — Win/Loss Streak Detection (Full Logic)

### Win Streak Actions
```
streak >= +5:  streakBooster = 1.25 (25% lot boost if EnableTrendBooster=true)
streak >= +10: streakBooster = 1.15 (reduce caution after long streak)
```

### Loss Streak Actions
```
streak <= -3: LotSize × 0.85 (15% cut) + Telegram warning
streak <= -5: SignalEngine.PauseNewTrades("LOSS_STREAK_PAUSE", 1800) — 30-min pause!
              All pending orders cancelled for duration
              Resume: automatic after 1800 seconds OR /resume command

streak > -2: streakBooster reset to 1.00
```

## D.4 G3.03 — Equity Curve Risk Scaling (R² Based)

```
slope > 0 AND R² > 0.85: riskScale = 1.10 (smooth uptrend → +10% risk)
slope < 0 AND R² > 0.80: riskScale = 0.80 (consistent downtrend → -20% risk) + Telegram alert
R² < 0.50 (erratic):     riskScale = 0.90 (erratic equity → -10% conservative)

Combined lot calculation:
adjustedLots = LotSize × riskScale × streakBooster
adjustedLots = MathMax(BrokerMinLot, MathMin(adjustedLots, MaxSafetyLot))
```

**XAUUSD Example:** 7-day equity $19,200→$20,820, slope positive, R²=0.91
→ riskScale=1.10. Combined: 0.27 × 1.10 × 1.00 = 0.297 → 0.30 lots (restores G3.01 cut)

## D.5 G3.04 PERPLEXITY = Market Regime Detection (CONFLICT WITH CLAUDE AI)

**CONFLICT:** Perplexity G3.04 = Regime Detection. Claude AI G3.04 = Adaptive TP.

**Resolution:** Claude AI G3.04 wins (AUTH-09). Perplexity regime detection is a VALID ADDITIONAL feature, should be labeled G3.07 to avoid collision.

### G3.07 Market Regime Detection (New Feature ID)
```
BREAKOUT regime: ATR_14 > ATR_50 × 1.40 AND rangeSize > ATR_50 × 2.0
  → GridSpacing += 5, TakeProfit += 5, MinConf += 5

RANGING regime: ATR_14 < ATR_50 × 0.70
  → GridSpacing = MAX(GridSpacing-2, 5), TakeProfit = MAX(TP-2, 6)

TRENDING regime: baseline → no parameter changes

Telegram sent ONLY on regime CHANGE (not every cycle)
Dashboard: regime badge on Panel P10
```

## D.6 G3.05 PERPLEXITY = Adaptive Breakeven Trigger (CONFLICT WITH CLAUDE AI)

**CONFLICT:** Perplexity G3.05 = Adaptive Breakeven. Claude AI G3.05 = Adaptive Grid Spacing.

**Resolution:** Claude AI G3.05 wins. Perplexity adaptive breakeven → G3.08.

### G3.08 Adaptive Breakeven Trigger (New Feature ID)
```
dailyLossPct > 2.5% OR drawdownPct > 4.0%:
  BreakevenReversalPercent = MAX(BRP - 10, 30)  ← tighten when risk rising

dailyLossPct < 1.0% AND drawdownPct < 2.0% AND BRP < 50:
  BreakevenReversalPercent = MIN(BRP + 5, 50)   ← gradually relax when safe
```

## D.7 G3.06 PERPLEXITY = Adaptive Session Filter (CONFLICT WITH CLAUDE AI)

**CONFLICT:** Perplexity G3.06 = Session Filter. Claude AI G3.06 = Adaptive Confidence Threshold.

**Resolution:** Claude AI G3.06 wins. Perplexity session filter → G3.09.

### G3.09 Adaptive Session Filter (New Feature ID)
```
Tracks per-session performance: SessionPerformance {name, wins, losses, netPnL}
4 sessions: ASIA, LONDON, NEWYORK, OVERLAP

Hourly evaluation:
  IF session.losses >= SessionFilterMinTrades(5)
     AND session.netPnL < 0
     AND session.wins / session.losses < SessionFilterMinWinRate/100(0.40):
    sessionBlocked[session] = TRUE
    Telegram: "⏸ SESSION SUPPRESSED — {session} | Win rate < 40% | All entries blocked"

/unsuppress {session} command to override manually
Daily reset at 00:00 server time resets session stats
```

---

# SECTION E — SAFEGUARD OVERRIDE SYSTEM (NEW — Perplexity Part7)

## E.1 8-Priority Safeguard Ladder (COMPLETE — New vs Claude AI)

Claude AI had A3-032 tiers (WATCH/FREEZE/DERISK/FORCE). Perplexity Part7 has a DIFFERENT more comprehensive 8-priority system:

```
PRIORITY 1 — HARD STOP (ABSOLUTE — cannot be overridden by anything)
  Trigger: /closeall, margin call warning, equity protection L4
  Action: Close ALL, cancel ALL pending, lock EA
  Resume: Manual /restart ONLY

PRIORITY 2 — DAILY LOSS CIRCUIT BREAKER
  Trigger: Daily loss >= MaxDailyLossPercent (5%)
  Action: Close all positions, freeze entries for rest of day
  Overrides: Adaptive boosts, regime expansion, streak booster
  Resume: Automatic at DayResetHour

PRIORITY 3 — EQUITY PROTECTION (L2/L3)
  Trigger: Daily loss 3-4.5%, drawdown 7.5-10%
  Action: Reduce lots, close marginal positions, block new entries at L3
  Overrides: Streak booster, regime widening, trend booster
  Resume: Auto when equity recovers

PRIORITY 4 — NEWS BLOCK
  Trigger: Within NewsBlockMinutesBefore/After of HIGH-impact event
  Action: Block new entries, cancel pending orders
  Resume: Auto after post-event window expires

PRIORITY 5 — SPREAD GUARD
  Trigger: currentSpread >= MaxSpread × 2 (EXTREME)
  Action: Block new entries, widen existing TPs
  Resume: Auto when spread falls below MaxSpread

PRIORITY 6 — LOSS STREAK PAUSE (G3.02)
  Trigger: currentStreak <= -5
  Action: Pause new entries for 30 minutes (1800 seconds)
  Resume: Auto after 1800s OR /resume

PRIORITY 7 — SESSION FILTER (G3.09)
  Trigger: Current session blocked by adaptive session filter
  Action: Suppress new entries during blocked session
  Resume: Auto at session end; manual /unsuppress

PRIORITY 8 — STANDARD SAFETY CHECKS
  Normal: slot sizing, confidence threshold, grid level max
  All other signals below threshold
```

## E.2 MQL5 Safeguard Check Function (Complete)

```mql5
bool SafeguardSystem_CheckAllowNewEntry() {
    // P1: Hard stop
    if(g_EmergencyLock) return false;
    
    // P2: Daily loss circuit breaker
    double dailyLossPct = (g_DayStartBalance - AccountInfoDouble(ACCOUNT_EQUITY))
                          / g_DayStartBalance * 100.0;
    if(dailyLossPct >= MaxDailyLossPercent) return false;
    
    // P3: Equity protection L3
    if(g_EquityProtectionLevel >= 3) return false;
    
    // P4: News block
    if(g_NewsBlockActive) return false;
    
    // P5: Spread guard
    double spread = (Ask - Bid) / g_pipSize;
    if(spread >= MaxSpread * 2) return false;
    
    // P6: Loss streak pause
    if(TimeCurrent() < g_LossStreakPauseUntil) return false;
    
    // P7: Session filter
    if(g_SessionBlocked[GetCurrentSession()]) return false;
    
    return true;  // All safeguards cleared
}
```

## E.3 10 Cross-Feature Conflict Resolution Rules (C-01 to C-10)

| ID | Feature A | Feature B | Winner | Rule |
|---|---|---|---|---|
| C-01 | Equity Protection (block) | Grid continuation | Equity Protection | At L2+, no new grid entries regardless |
| C-02 | Hedge activation (open SELL) | News block (P4) | News Block | Hedge waits; re-evaluates after block lifts |
| C-03 | Trailing stop (move SL up) | Shadow hedge (virtual SELL) | Trailing Stop | Shadow hedge abandons if SL trails past virtual entry |
| C-04 | Adaptive lot reduction (G3.01) | Trend booster (1.25×) | Apply BOTH in sequence | adjustedLot = baseLot × riskScale × streakBooster |
| C-05 | Breakeven trigger (close at BE) | No-loss auto-booking (partial close) | No-loss fires FIRST | Partial close locks profit; BE applied to remaining |
| C-06 | Equity protection L4 (close all) | Micro hedge (gradual close) | Equity P4 | Hard-close overrides micro-close schedule |
| C-07 | Session filter block (G3.09) | High-confidence confluence (>90%) | Session filter | Even 100% confidence does NOT override session block |
| C-08 | News block (cancel pending) | BuyStop/SellStop tree | News block | All pending tree orders cancelled; re-placed after block |
| C-09 | Regime change (widen TP) | Dynamic TP (EnableDynamicTP=true) | BOTH applied additively | Final TP = dynamicTP + regimeAdj (cap 30 units) |
| C-10 | Loss streak pause (G3.02, -5) | Daily reset at 00:00 | Daily reset clears streak | New day resets loss streak counter; pause lifts at 00:00 |

---

# SECTION F — ROLLBACK ARCHITECTURE (NEW — Perplexity Part7)

## F.1 7-Snapshot Rolling Buffer

```mql5
struct ParameterSnapshot {
    int      MinConfidenceThreshold;
    double   LotSize;
    int      TakeProfit;
    int      GridSpacingPips;
    int      BreakevenReversalPercent;
    double   riskScale;
    datetime snapshotTime;
    double   winRateAtSnapshot;
    double   profitFactorAtSnapshot;
};

ParameterSnapshot snapshots[7];  // 7-cycle rolling buffer
int snapshotHead = 0;

// Parameters that CAN rollback (G3 only):
// MinConfidenceThreshold, LotSize, TakeProfit, GridSpacingPips, 
// BreakevenReversalPercent, riskScale

// Parameters that CANNOT rollback (safety — NEVER):
// DailyLossLimit, MaxDrawdownPercent, MaxSpread, MaxLotSize
```

## F.2 Rollback Trigger Condition

```
After each G3 cycle, wait RollbackObservationHours (default 3h) then compare:
  compareIdx = snapshot 3 cycles back (3h ago)
  
  Rollback triggers if BOTH:
    currentWinRate < ref.winRateAtSnapshot - 5.0  (win rate dropped >5%)
    AND
    currentPF < ref.profitFactorAtSnapshot - 0.15 (PF dropped >0.15)

On rollback: restore all 6 parameters to snapshot values
Telegram: "🔄 ADAPTIVE ROLLBACK — XAUUSD | Restored to [time]"
```

---

# SECTION G — 9-STATE EA FINITE STATE MACHINE (NEW — Perplexity Part7)

## G.1 9 States

| ID | Name | Description |
|---|---|---|
| S0 | INIT | EA loading; OnInit checks running |
| S1 | IDLE | Running, levels set, no active signals/positions |
| S2 | SIGNAL_DETECTED | Confluence threshold met; awaiting entry confirmation |
| S3 | ACTIVE_TRADING | One or more grid positions open |
| S4 | HEDGE_ACTIVE | Hedge or shadow hedge running alongside positions |
| S5 | RECOVERY | Micro-hedge recovery in progress |
| S6 | SAFETY_RESTRICTED | Equity protection L2+, spread block, news block, loss streak |
| S7 | PAUSED | Manually paused by trader |
| S8 | EMERGENCY | Hard stop; all positions closed; EA locked |

## G.2 Valid State Transitions (Matrix)

```
S0 → S1 (OnInit complete)
S1 → S2 (S/R touch + confluence met)
S1 → S6 (safety condition triggered)
S1 → S7 (/pause command)
S2 → S3 (entry order filled)
S2 → S1 (signal expired / confidence dropped)
S3 → S1 (all grid positions closed at TP/BE)
S3 → S4 (breakout detected — hedge activated)
S3 → S6 (safety triggered during trading)
S3 → S7 (/pause during active trading)
S4 → S5 (hedge fully closed, BUY loss remains)
S4 → S3 (hedge re-opened or shadow upgraded)
S4 → S1 (full recovery — all positions closed)
S5 → S3 (recovery incomplete; price re-enters zone)
S5 → S1 (breakeven / full recovery achieved)
S6 → S1 (safety condition resolved — auto or /resume)
S6 → S7 (/pause while restricted)
S7 → S1 (/resume)
ANY → S8 (P1 emergency: /closeall, margin call, equity L4)
S8 → S1 (/restart — manual only)
```

## G.3 State Persistence via GlobalVariables

```mql5
// Save on every state change AND every G3 cycle:
void StateMachine_SaveState() {
    GlobalVariableSet("SR_EA_State",          g_State);
    GlobalVariableSet("SR_EA_MinConf",        MinConfidenceThreshold);
    GlobalVariableSet("SR_EA_LotSize",        LotSize);
    GlobalVariableSet("SR_EA_TakeProfit",     TakeProfit);
    GlobalVariableSet("SR_EA_GridSpacing",    GridSpacingPips);
    GlobalVariableSet("SR_EA_RiskScale",      g_Adaptive.riskScale);
    GlobalVariableSet("SR_EA_StreakBooster",  g_Adaptive.streakBooster);
    GlobalVariableSet("SR_EA_CurrentStreak",  g_Adaptive.currentStreak);
    GlobalVariableSet("SR_EA_DayStartBalance",g_DayStartBalance);
    GlobalVariableSet("SR_EA_EmergencyLock",  g_EmergencyLock ? 1.0 : 0.0);
}
// Load on OnInit() to restore state after VPS reboot
```

---

# SECTION H — NEW PARAMETERS FROM PERPLEXITY PART7

## H.1 Adaptive Learning Parameters (14 new — G.13 Cat 13 additions)

```mql5
input bool   EnableAdaptiveLearning     = true;   // Enable G3.01-G3.09 engine
input int    AdaptiveCycleMinutes       = 60;      // How often adaptive engine runs (minutes)
input int    AdaptiveMinTrades          = 20;      // Min closed trades to enable learning
input int    AdaptiveLookbackDays       = 30;      // Past days to analyze
input double AdaptiveMaxLotAdjustPct    = 30.0;    // Max lot change per cycle (%)
input int    AdaptiveMaxConfAdjust      = 10;      // Max confidence threshold change per cycle
input bool   EnableAdaptiveRollback     = true;    // Enable auto rollback on regression
input int    RollbackObservationHours   = 3;       // Hours to observe before rollback check
input bool   EnableRegimeDetection      = true;    // Enable G3.07 market regime detection
input bool   EnableSessionFilter        = true;    // Enable G3.09 session performance filter
input int    SessionFilterMinTrades     = 5;       // Min trades per session before blocking
input double SessionFilterMinWinRate    = 40.0;    // Min win rate before session blocked (%)
input int    TrailingStopPips           = 0;       // Trailing stop distance (0=disabled)
input int    TrailingActivationPips     = 15;      // Min profit before trailing starts
```

---

*Batch 17 complete. Total files fully read: 88 of 147 (10 files this batch).*
*Remaining: 59 files.*
*KEY DISCOVERIES: Trailing Stop (E024 in Perplexity) is completely absent from Claude AI 27-event catalog — new feature. 9-state EA FSM is new. 8-priority Safeguard ladder is new. G3 G3.07/08/09 = Regime/Breakeven/Session adaptive features (Perplexity adds 3 G3 sub-modules). Rollback architecture with 7-snapshot buffer + MQL5 code is new.*
*Next: Remaining Perplexity Part8 files (roadmap, QA, deployment, conflicts) + MQL5 source files.*
