# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 15)
## Files read 100%: Part9A (1131L), Part9B (976L), Part9C (1315L), Part10 (577L), Part11 (821L)

---

# SECTION A — EVENTS E002–E008 COMPLETE (PART9A)

## A.1 Key Unique Findings from Grid Level Additions

**XAUUSD pipSize note:** _Digits=2 for XAUUSD → pipSize = _Point = $0.01 per cent. Practical: all price distances expressed in dollars (e.g., $10 grid = 1000 cents = 1000 pips in raw terms). Documentation uses $ directly.

**BUY L2 Trigger (E002):** `bid <= L1_entry - GridSpacing` = 4781.00 - $10.00 = 4771.00
**SELL L2 Trigger (E004):** `bid >= L1_entry + GridSpacing` = 4848.90 + $10.00 = 4858.90

**7-Gate Safety Check (standard for all L2-L8):**
1. MaxGridLevels not exceeded
2. MarginLevel >= 200% (standard range L1-L8)
3. DailyLossLimit not breached
4. MaxSpread check passes
5. EmergencyState = false
6. NewsFilter not paused
7. EnableHighRiskGridMode gates (L9+ only)

**ATR Dynamic Grid at L2 (E002 Step 7):**
- ATR(14)=$28.40, ATRGridFactor=0.50 → ATR spacing = $14.20
- Fixed L2 trigger at 4771.00; ATR L2 trigger at 4766.80 (price must fall $4.20 further)
- IMPORTANT: ATR recalculated at TRIGGER TIME (not at L1 entry time)
- effectiveSpacingAtOpen frozen at session open, NOT recalculated mid-session

**Dual-Basket Independence (E003):** BUY and SELL baskets operate completely independently:
- Share account equity/margin, but separate grid states, separate hedge triggers, separate basket P&L
- Combined margin at L2 BUY + L1 SELL: only ~$36 total (negligible at 200:1)

**ATR L3 BUY Below-Support Warning (E005 Step 4):**
- ATR L4 trigger = L3_entry - $14.20 = 4762.35 - $14.20 = 4748.15 (below support 4750.00!)
- EA override: cap ATR trigger at support − (ATRFactor × 0.3) = 4750 - $4.26 = 4745.74
- Fixed mode: L4 = 4762.35 - $10 = 4752.35 (still $2.35 above support — safe)

**ATR L3 SELL Above-Resistance Warning (E006):**
- ATR L6 trigger = 4897.30 + $14.20 = 4911.50 → exceeds hedge trigger (4910.00)
- EA cap: ATR grid capped at hedge_trigger - $2.00 = 4908.00 for L6+

**Below-Support Grid Gate (E007):**
- `EnableBelowSupportGrid` (new parameter, default=false)
- Default: grid FREEZES at L4 when L5 trigger would be below support
- Dashboard: "GRID FROZEN — BELOW SUPPORT ZONE"
- If true + `EnableHighRiskGridMode=true`: allows L5-L8 below support

**Above-Resistance Grid Gate (E008):**
- `EnableAboveResistanceGrid` (new parameter, default=false)
- Default: SELL grid freezes at L4 when L5 trigger would be above resistance
- Mirror of EnableBelowSupportGrid

**L8 Max Grid Reached:** Hedge fires before L8 if enabled (hedge trigger < L8 trigger)
- BUY: hedge at 4720.00, L7 at 4723.00, L8 at 4713.00 → hedge fires before L8
- SELL: hedge at 4910.00, L7 at 4908.90 → hedge fires before L8

## A.2 New Parameters Identified in Part 9A
```
EnableBelowSupportGrid  (bool, default false, G.13 Cat 4)
EnableAboveResistanceGrid (bool, default false, G.13 Cat 4)
```

---

# SECTION B — EVENTS E009–E016 COMPLETE (PART9B)

## B.1 TP Hit Logic (E009/E010)

**BUY TP monitoring:** `if(Bid >= position.takeProfit) → CLOSE at market`
**SELL TP monitoring:** `if(Ask <= position.takeProfit) → CLOSE at market` (SELL closes by buying back at Ask)

**Gap cascade:** If price gaps through multiple TPs in one tick → ALL fill at post-gap price (can exceed $50 per position — FAVORABLE)

**trades.csv row format** (confirmed from E009):
```
ticket,symbol,open_time_utc,close_time_utc,direction,grid_level,entry_price,exit_price,lot_size,gross_pnl,commission,net_pnl,pips,comment,event_id,sr_level_id,hedge_flag,close_reason
```

## B.2 Breakeven Logic (E011/E012)

**BUY breakeven calculation:**
1. Track `peakFavorablePrice` (highest bid since position opened)
2. Calculate: `peakGain = peakFavorablePrice - avgEntry`
3. `reversalThreshold = peakGain × BreakevenReversalPercent / 100`
4. Trigger when: `peakFavorablePrice - currentBid >= reversalThreshold`

**SELL breakeven calculation (mirror):**
1. Track `peakFavorableAsk` (lowest ask since SELL opened)
2. Trigger when: `currentAsk - peakFavorableAsk >= reversalThreshold`

**Breakeven ACTION (NOT immediate close by default):**
- Set protective SL on most vulnerable position at: `entryPrice + NoLossBufferPips` (BUY) or `entryPrice - NoLossBufferPips` (SELL)
- Positions stay open as runners; SL protects from entry breach
- Closes at SL → near-zero net (+$0.65 per position after commission)
- `BreakevenReversalPercent` is NOT ATR-adjusted (fixed percentage always)

## B.3 Hedge Activation (E013/E014)

**BUY hedge trigger:** `bid <= SupportLevel - HedgeBreakthroughThreshold` (= 4750 - $30 = 4720.00)
**Confirmation gate:** H1 bar close below threshold (prevents single-tick false trigger)

**Hedge order:** SELL hedge = total open BUY lots (e.g., 0.15 lot → SELL 0.15 hedge)
- `comment = "HEDGE_XAU_SUPPORT_BREAK_4750"`
- Net exposure after hedge = 0.00 (fully neutralized)
- Locked loss = BUY basket floating at hedge activation

**Mode transitions on hedge activation:**
- GridEngine: FREEZE (no new BUY additions)
- EntryEngine: BLOCK (no new signals)
- BreakevenEngine: SUSPEND (existing SLs remain)
- HedgeManager: ACTIVE (owns basket management)
- SR Level watch: SUSPENDED

**SELL hedge trigger (E014):** `ask >= ResistanceLevel + HedgeBreakthroughThreshold` (= 4880 + $30 = 4910.00)
**SELL hedge opens:** BUY hedge = total open SELL lots

## B.4 Shadow Hedge (E015)

**When:** `EnableShadowHedge = true`
**Intermediate trigger:** `ShadowHedgeThreshold = Support - $15` (softer than breakthrough threshold)
**At trigger:** Open VIRTUAL hedge (no real order, no spread/commission)
**Conversion trigger:** Virtual hedge profit > `ShadowHedgeConversionThreshold` ($50 default)
**Conversion benefit:** Converts at better price than full breakthrough; saves spread cost

E015 example: Direct hedge at 4720.00 would lock -$775.25; Shadow converted at 4728.00 locks -$483.50 → saved $291.75

## B.5 No-Loss Auto-Booking (E016)

**Trigger:** Basket profit > NoLossTriggerCurrency ($50) AND reversal > NoLossReversalPercent (30%)
**Reversal calculation:** `30% × (peakBid - avgBuyEntry)` from E016

**Action sequence:**
1. Close most profitable positions: `67%` of winning volume (NoLossPartialClosePercent)
2. Set SL on remaining runner at entry + NoLossBufferPips
3. Reset armed state

**E016 result:** Booked $405.05 (2 positions closed), runner protected at entry
Worst case: +$405.70 net | Best case: +$454.70 (runner hits TP)

---

# SECTION C — EVENTS E017–E025 COMPLETE (PART9C)

## C.1 A3-032 Force Close Prevention Walkthrough (E017)

**6-input evaluation every OnTick():**
```
marginLevel = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL)
spreadSpike = (currentSpread > avgSpread20 × 2.5)
reversalVelocity = (priceDelta5bars / (5 × ATR14)) × 100
slippageDetected = (lastFillSlippage > 3 × pipSize)
hedgeActive flag
```

**State machine transitions in E017 example:**
- WATCH → FREEZE at 09:44:12 (margin 162.2% < 300%)
- FREEZE → DERISK at 09:44:27 (margin 156.2% < 200%)
  - Partial close: close #985201 (highest-loss BUY) → -$440.35 realized
  - Move hedge SL to breakeven: 4719.80
- DERISK→FORCE NOT triggered (margin not declining at 30-second check)
- Recovery: DERISK→FREEZE at 10:15:44 (margin back above 200%)
- FREEZE→WATCH at 15:22:10 (margin back above 300%)

**Voice alerts per tier:**
- WATCH→FREEZE: "Warning. Force close prevention freeze activated."
- FREEZE→DERISK: "Alert. Derisk mode active. Partial position closed."
- DERISK→FORCE: "Emergency. Force close executing." [if triggered]

## C.2 Micro Hedge Recovery (E018)

**Setup:** `MicroHedgeLotDivisor=3` → divides hedge into 3 equal close steps
**Step trigger:** every `MicroHedgeTriggerPips=$2.00` favorable move from hedge entry
**Delay:** `MicroHedgeActivationDelay=300s` (5 min wait after hedge before recovery starts)

**Per step:** Close 0.05 lot hedge + close 0.05 lot worst BUY (symmetrical reduction)
**Step triggers:** 4720 + $2 = 4722, 4724, 4726

**Total result:** -$787.15 vs direct close at -$775.25 (slightly worse due to spread, but allows partial escape if market recovers faster)

## C.3 Auto Mode Level Detection (E019)

**Scan trigger:** `AutoDetectionInterval=60 minutes`
**Cluster tolerance:** `ClusterTolerance = 0.3% of price` (at $4823 → $14.47 radius)

**5-component scoring (raw 0-135):**
- Touch count: 3 touches × 15 pts = 45 pts
- MTF alignment: confirmed on 3/4 TFs → 20 × (3/4) = 15 pts
- Pivot proximity: R1 at $4822.40 (near level) → 15 pts
- Volume spike: 195.8% at touch → 10 pts
- Age freshness: 17h < 24h → 15 pts
- Total: 100/135 → normalized 74/100 → above LevelStrengthMinimum=40 ✓

**Pre-confidence without pattern:** 63.82/100 (above MinConfidenceThreshold=60)
With pattern (when touch occurs): up to 88+

**ATR variant:** ClusterTolerance = ATR(14) × 0.30 = $8.52 (tighter than fixed 0.3%)

**MaxLevelsToTrack=20 default:** When full, evict weakest level to register new one

## C.4 Auto Mode Level Invalidation (E020)

**Breach definition:** Price bar closes more than `BounceDistance/2 = $15.00` beyond level without producing a $30 bounce first

**MaxLevelBreaches=3:** After 3 breaches → level INVALIDATED, removed from registry
**After invalidation:** Level not re-monitored until next auto scan re-detects it with fresh data

## C.5 Pending Tree Details (E021-E025)

**Buy Stop Tree (E021):**
- Auto trigger: H1 bar closes above `Resistance + $30 = 4910.00`
- Start: breakout_close + $5.00 buffer = 4913.50 + $5.00 = 4918.50
- 8 orders: 4918.50, 4928.50, ..., 4988.50 (ascending, $10 spacing)
- Type: `ORDER_TYPE_BUY_STOP` | Expiry: 24 hours (`ORDER_TIME_SPECIFIED`)
- Cancel on: price falls back below resistance, daily loss, margin FREEZE, user command

**Sell Stop Tree (E022):**
- Auto trigger: H1 bar closes below `Support - $30 = 4720.00`
- Start: breakdown_close - $5.00 buffer = 4716.80 - $5.00 = 4711.80
- 8 orders: 4711.80, 4701.80, ..., 4641.80 (descending, $10 spacing)
- Type: `ORDER_TYPE_SELL_STOP`

**Buy Limit Tree (E023):**
- Trigger: User `/place_buy_limit_tree 4750` OR auto after level detected
- Start: AT support level (4750.00), each level $10 BELOW
- Validation: `price >= BaseLevel + $2.00` (can't place when price already at level)
- 8 orders: 4750.00, 4740.00, ..., 4680.00 (descending, fills on FALL)
- Type: `ORDER_TYPE_BUY_LIMIT` | Expiry: GTC (no expiry)
- TP: $10 ABOVE each entry (expecting bounce)

**Buy Limit Fill Detection (E024):**
Fill via `OnTradeTransaction()`:
```mql5
if(trans.type == TRADE_TRANSACTION_ORDER_DELETE &&
   trans.order_state == ORDER_STATE_FILLED &&
   IsInBuyLimitArray(trans.order)) → create GridPosition with entrySource=ENTRY_BUY_LIMIT_TREE
```

**Sell Limit Tree (E025):**
- Trigger: `/place_sell_limit_tree 4880` — places ABOVE current price (passive short on rally)
- Start: AT resistance level (4880.00), each level $10 ABOVE
- Validation: `price <= BaseLevel - $2.00`
- 8 orders: 4880.00, 4890.00, ..., 4950.00 (ascending, fills on RISE)
- Type: `ORDER_TYPE_SELL_LIMIT` | TP: $10 BELOW each entry (expecting rejection)

---

# SECTION D — ML MODELS COMPLETE SPEC (PART10)

## D.1 7 Models Summary

| Model | Type | Input | Output | ML Score | ONNX |
|---|---|---|---|---|---|
| ML-01 Pattern Prob | CNN+LightGBM | 32 features | P_success 0-1 | -10 to +10 | Yes |
| ML-02 Regime | Random Forest | 20 features | 5-class + confidence | -15 to +15 + VETO | Yes |
| ML-03 Entry Timing | LSTM | 20 bars × 8 = 160 feat | 5-class timing | 0 to +8 | Yes |
| ML-04 Level Reliability | XGBoost | 18 features | P_reliable 0-1 | -8 to +8 | Yes |
| ML-05 Volatility | GRU+EWMA | 10 bars × 6 = 60 feat | Predicted ATR | Direct param override | Yes |
| ML-06 Calibration | Platt Scaling | Scalar | Calibrated prob | Adjusts ML01/02/04 | No (pure MQL5) |
| ML-07 Correlation Guard | Pearson | 30-day returns | Correlation matrix | VETO only | No (pure MQL5) |

## D.2 ML-01 Feature Vector (32 features)
10 candlestick + 10 context + 12 market state features
Key: f09 = pattern type one-hot (26 classes), f32 = price vs daily pivot

## D.3 ML-02 Market Regimes (5 Classes)
```
0: TRENDING_FAVORABLE    → +15 pts
1: RANGING_NORMAL        → +10 pts
2: TRENDING_ADVERSE      → -15 pts + VETO if confidence > 0.75
3: HIGH_VOLATILITY       → -10 pts
4: EXTREME_VOLATILITY    → -30 pts + VETO always
```

## D.4 ML-03 Timing Output → Wait Bars
```
P_now > 0.60:    Enter now    → +8 pts
P_wait1 highest: Wait 1 bar  → +4 pts (delay; re-evaluate after bar closes)
P_wait2:         Wait 2 bars → +2 pts
P_wait4 or P_wait8: Wait     → 0 pts
```
When delay: `g_ML03_WaitBars = N`, decrement each bar, re-evaluate at 0.

## D.5 ML-04 Feature Vector (18 features)
Level-centric: touch_count, bounce_success_rate, timeframe_count, pivot_proximity, round_number_proximity, prior_success_rate, competing_levels_count, breach_count, etc.

## D.6 ML-05 Direct Parameter Override (NOT via ML Score)
```mql5
double predictedATR = ML05_GetPredictedATR();  // e.g., $32.50
if(EnableDynamicGrid && EnableML05Override) {
    GridEngine.SetDynamicSpacing(predictedATR × ATRGridFactor);  // $32.50 × 0.50 = $16.25
    TPEngine.SetDynamicTP(predictedATR × TPFactor);              // $32.50 × 0.35 = $11.38
}
```

## D.7 ML Score Aggregation Formula
```mql5
rawScore = (ml01 × 0.30) + (ml02 × 0.25) + (ml03 × 0.15) + (ml04 × 0.30)

// ML-06 Platt calibration applied:
calibratedScore = sigmoid(PlattA × rawScore/30 + PlattB) × 60 - 30

// Clamp: [-30, +30]
// VETO from ML-02 or ML-07 → return -30.0
// ML-03 delay → return 0.0 (deferred)
```

## D.8 ML-07 Veto Logic
Adverse correlation: `|r| > 0.75` BETWEEN two open positions (same direction + strongly correlated OR opposite direction + strongly negative correlation)
Minimum exposure threshold: `MinCrossPairExposureToVeto = 0.10 lot`
Correlation calculation: weighted 30d (40%) + 7d (60%)

## D.9 ML Model Lifecycle
- Retraining triggers: monthly, accuracy < 55%, veto rate > 40%, major regime change
- Process: export trades.csv → Python retrain → validate (accuracy >60%, calibration R²>0.80) → copy ONNX to MT5 → restart EA
- ML-06: update Platt constants (6 scalars) in source code + recompile

---

# SECTION E — AI ENGINE COMPLETE SPEC (PART11)

## E.1 Three Operating Modes (Analysis Engine)
```
MODE A: Auto every 4h (00:00/04:00/08:00/12:00/16:00/20:00 UTC) → Template 10.2
MODE B: Event-driven (pattern detected, ATR spike, news completed, spread normalized) → 10.2 or 10.5
MODE C: On-demand (Telegram commands) → /analysis=10.1, /quick=10.2, /support=10.3, etc.
```

**Non-blocking:** State machine in OnTimer(), chunked across calls. Never in OnTick().

## E.2 Template 10.1 — 18-Section Structure
Complete 800-1200 word report covering:
- Header, Executive Summary, Current Price Action
- Support Analysis (up to 3 levels with full touch history)
- Resistance Analysis (mirror)
- Trendline Analysis (5-level TL system)
- Multi-TF Trend (M15/H1/H4/D1/Weekly)
- Candlestick Pattern Analysis
- Volume Analysis
- Volatility Analysis (ATR + Bollinger + ML-05 forecast)
- Pivot Points (PP/R1-R3/S1-S3 + alignment with SR levels)
- Fibonacci Analysis (5 levels + confluences)
- News + Fundamental Context
- Basket + Position Status
- Confidence Score Breakdown (6 factors shown individually)
- ML Intelligence Summary (if enabled)
- Trading Recommendation (with trigger + invalidation)
- External AI Opinion (if enabled)

## E.3 F.3 Decision Tree — 8 Steps (max 100 pts, threshold 68)
```
Step 1: Price Proximity to SR (20 pts max)
  Within BounceDistance: 20 | Within 2×: 10 | Beyond: 0

Step 2: Level Strength (20 pts max)
  Score ≥80: 20 | 60-79: 12 | 40-59: 6 | <40: 0

Step 3: Volume Confirmation (10 pts max)
  ≥150%: 10 | 100-149%: 5 | <100%: 0

Step 4: RSI Alignment (10 pts max)
  BUY: RSI<45=10, 45-55=5, >55=0
  SELL: RSI>55=10, 45-55=5, <45=0

Step 5: Pattern Confirmation (15 pts max)
  ≥80% confidence: 15 | 60-79%: 8 | None: 0

Step 6: Trend Alignment (10 pts max)
  3+ of 4 TFs aligned: 10 | 2/4: 5 | ≤1: 0

Step 7: Session Timing (5 pts max)
  London/NY/Overlap: 5 | Asian: 2 | Dead zone: 0

Step 8: Risk Gate (10 pts max)
  DailyLoss <50% used: 10 | <80%: 5 | >80%: 0

Grades: A=90-100 (APPROVE), B=80-89 (APPROVE), C=68-79 (APPROVE), D=50-67 (REJECT), F=0-49 (REJECT)
Response time: < 1 second
```

## E.4 Full Confidence Integration
```
BaseConfidence = ConfidenceScorer_6Factor()         // Rule-based 0-100
MLScore        = ML_ComputeAggregatedScore()         // -30 to +30
APIScore       = ExternalAI_GetScoreModifier()       // -20 to +20

FinalConfidence = clamp(BaseConfidence + MLScore + APIScore, 0, 100)

ENTRY if: FinalConfidence >= MinConfidenceThreshold (60)
       AND LevelScore_Normalized >= LevelStrengthMinimum (40)
       AND no ML veto (ML-02 or ML-07)
       AND NewsAPI_IsTradingPaused() == false
       AND EntryEngine.AllGatesPassed() == true
```

## E.5 External AI API Gateway

**4 Providers:**
```
1. Claude claude-sonnet-4-6 (Anthropic)
2. GPT-4o (OpenAI)
3. Gemini 2.0 Flash (Google)
4. Ollama local (any model, free, zero cost)
```

**Cost controls (hard limits):**
```
MaxAPICallsPerDay = 20
MaxAPIBudgetUSD_Daily = $2.00
APICallCooldownMinutes = 15 (per symbol)
OnlyCallOnHighConfidence = true (BaseConfidence >= 70 required)
```

**Budget tracking:** GlobalVariable-based, persisted daily. Rate: Claude ~$18/M tokens, GPT-4o ~$20/M, Gemini ~$0.50/M, Ollama $0.

**Payload:** Structured JSON briefing (symbol, price, SR level, pattern, volume, trend, confidence, ML score, news, positions). Max 800 tokens.

**Response format enforced by system prompt:**
```
SCORE: [integer -20 to +20]
REASONING: [max 2 sentences]
```

**Failover:** Primary → Secondary → Ollama local → Score=0 (neutral, continue trading)

**System prompt key rule:** "You are purely advisory — the system will make the final decision independently of your score"

---

# SECTION F — COMPLETE EVENT COVERAGE SUMMARY

## F.1 All 27 Events — Final Confirmation

| Event | Description | Source |
|---|---|---|
| EVENT-001 | Support Touch BUY (canonical) | PART-FOUNDATION-01-Merged |
| E002-E008 | Grid additions BUY+SELL L1-L20 | Part 9A (this batch) |
| E009-E016 | TP, Breakeven, Hedge, Shadow, No-Loss | Part 9B (this batch) |
| E017-E025 | Force Close, Micro Recovery, Auto Mode, Trees | Part 9C (this batch) |
| EVENT-026 | Circuit Breaker Emergency Stop | Part 03B |
| EVENT-027 | Semi-Auto Confirmation Required | Part 03B |

**All 27 events CONFIRMED 100% DOCUMENTED** per Part 9C closing notes.

## F.2 11-Part Gap Closure Series — Final Completion

| Part | Content | Status |
|---|---|---|
| 1 | Authority Rules + ERR fixes | ✅ |
| 2 | 103+ Parameters (B2/B3/B4/B5) | ✅ |
| 3 | Section 7 Bot Indexing | ✅ |
| 4 | Events 026-027 + P007/P008 + A3-031/A3-032 | ✅ |
| 5 | Infrastructure (Calendar/Export/WebSocket) | ✅ |
| 6 | Adaptive G3.04-G3.06 + Safeguards | ✅ |
| 7 | S15 Roadmap + S16 QA + S17 Deployment | ✅ |
| 8 | Superseded Conflict Register (75 conflicts) | ✅ |
| 9A | Events E002-E008 | ✅ |
| 9B | Events E009-E016 | ✅ |
| 9C | Events E017-E025 | ✅ |
| 10 | ML Models (7 models) | ✅ |
| **11** | **AI Engine (Phase F + External API)** | **✅** |

**THE COMPLETE SPECIFICATION IS DOCUMENTED. All 11 parts complete.**

---

*Batch 15 complete. Total files fully read: 73 of 147 (5 files this batch).*
*Remaining: 74 files.*
*The entire 11-part CLAUDE AI Gap Closure series is now 100% read.*
*Next: GAP Closure Perplexity files (25 files), MQL5 modules (9 files), Merged foundation files, Verification files, Old CLAUDE AI files.*
