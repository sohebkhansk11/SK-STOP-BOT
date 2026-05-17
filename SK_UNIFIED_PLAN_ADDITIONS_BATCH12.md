# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 12)
## Files read 100%: SK_EA_PART02B_CORRECTED_AI_ML_ARCHITECTURE.md (885L), SK_EA_PART03A_COMPONENTS_A3031_A3032.md (659L), SK_EA_PART03B_EVENTS_026_027.md (702L), SK_EA_PART04A_SECTION7_CODE_FIXES.md (644L), SK_EA_PART04B_SELL_SIDE_WALKTHROUGH.md (515L)

---

# SECTION A — CORRECTED AI/ML DUAL-BRAIN ARCHITECTURE (PART02B v2.0)

## A.1 Three Separate Independent Systems

```
System 1: AI Analysis Engine (Phase F — Already Defined in Part 03)
  → Reporting, analysis, trade validation, confidence scoring
  → Runs on 4-hour schedule + event triggers + manual commands
  → Provides: Analysis reports, 6-factor confidence score (0-100)
  → This is the EXISTING system from Phase F Part 03

System 2: ML Intelligence Engine (New — Python-trained ONNX models)
  → 7 models: 5 ONNX (Python-trained) + 2 in-EA statistical
  → Runs per bar + per tick (volatility) + daily (correlation) + weekly (calibration)
  → Provides: ML Score adjustment (-30 to +30), veto/override capability
  → Entirely INDEPENDENT from System 1

System 3: External AI API Gateway (Optional — B6 parameters)
  → Claude / GPT-4o / Gemini / Ollama local
  → Runs on-demand per signal
  → Provides: Pre-trade narrative veto/boost (-20 to +20)

INDEPENDENCE PRINCIPLE: Each system runs its own loop. None blocks the others.
If any fails/disabled: others continue without interruption.
```

## A.2 Final Score Computation (All 3 Systems)
```
Step 1: AI Analysis Engine → AIConfidenceScore (0-100) [existing]
Step 2: ML Engine processes:
  ML01_adj  = (PatternModel.predict() - 0.5) × 40.0        // -20 to +20
  ML02      = RegimeModel.classify()                         // Modifies params directly
  ML03      = TimingModel.evaluate()                         // ENTER/WAIT/SKIP
  ML04_adj  = (LevelModel.predict() - 0.5) × 20.0           // -10 to +10
  ML05      = VolatilityModel.forecast()                     // Modifies params directly
  ML_Total_Adj = ML01_adj + ML04_adj                         // Combined adjustment

Step 3: External AI API (if enabled):
  API_adj = ExternalAI.evaluateTrade(prompt)                 // -20 to +20

Step 4: Final score:
  FinalScore = AIConfidenceScore + (ML_Total_Adj × MLScoreWeight) + API_adj

Step 5: Decision gates:
  IF ML03_timing.skipSignal > 0.55:   BLOCK (ML-03 veto)
  IF ML_Total_Adj < MLVetoThreshold:  BLOCK (ML veto)
  IF APIResult.verdict == "BLOCK":    BLOCK (API veto)
  IF FinalScore >= MinConfidenceThreshold: EXECUTE
```

## A.3 ML Engine State Machine
```
States: ML_LOADING → ML_READY / ML_DEGRADED / ML_OFFLINE
        ML_READY → ML_RETRAINING (on /retrainml command)
        ML_DEGRADED → ML_READY (when missing models added, /reloadmodels)
```

## A.4 7 ML Models — Complete Specifications

### ML-01: Pattern Probability (LightGBM → ONNX)
- File: `models/pattern_prob_v{N}.onnx`
- Input: 12-feature vector [candle_body_pct, candle_wick_ratio, volume_ratio, sr_distance_pips, atr_ratio, trend_score, touch_count, mtf_alignment_count, time_since_last_touch, session_code, day_of_week, spread_ratio]
- Output: scalar 0.0-1.0 (win probability)
- Integration: `ML01_adj = (output - 0.5) × 40.0` → -20 to +20 pts
- MQL5: `OnnxSetInputShape(model, 0, {1, 12})`

### ML-02: Market Regime Classifier (Random Forest → ONNX)
- File: `models/regime_classifier_v{N}.onnx`
- Input: 8-feature vector [atr_normalized, ema_spread_pips, range_position, adx_value, bb_width, volume_trend, price_momentum, high_low_ratio]
- Output: Integer class (0=RANGING, 1=TRENDING, 2=BREAKOUT)
- INDEPENDENT ACTIONS by regime:
  - RANGING: GridSpacing × 0.80, MinConfidence +5, EnableTrendBooster=false, TP × 0.90
  - TRENDING: Standard, EnableTrendBooster=true, ATR grid enabled, MinConfidence -3
  - BREAKOUT: New entries BLOCKED 60 min, Hedge HIGH ALERT, TP × 0.50, cancel pending trees
- State stored in `adaptive_state.json` as `mlRegime`

### ML-03: Entry Timing Optimizer (LSTM → ONNX)
- File: `models/entry_timing_v{N}.onnx`
- Input: Last 20 bars × 8 features per bar (shape [1, 20, 8])
  Per bar: [open_normalized, high_normalized, low_normalized, close_normalized, volume_ratio, body_direction, wick_asymmetry, spread_norm]
- Output: 3-class probabilities (ENTER_NOW, WAIT_ONE_BAR, SKIP_SIGNAL)
- Gate: SKIP_SIGNAL > 0.55 → veto trade
- NOTE: LSTM inference is heavier — execute only on new BAR CLOSE, never on tick

### ML-04: SR Level Reliability (XGBoost → ONNX)
- File: `models/sr_reliability_v{N}.onnx`
- Input: 10-feature vector per level [touch_count, bounce_success_rate, avg_rejection_pips, timeframe_count, vol_at_touch_avg, fib_distance_pips, pivot_distance_pips, ema200_distance_pips, days_since_creation, last_touch_hours_ago]
- Output: 0.0-1.0 (predicted bounce probability)
- Replaces rule-based strength formula when model loaded:
  - If < 0.40: deactivate level
  - If > 0.75: mark PREMIUM (+20 bonus)

### ML-05: Volatility Forecast (GRU + EWMA → ONNX)
- File: `models/volatility_forecast_v{N}.onnx`
- DUAL LAYER: Layer 1 = in-EA EWMA (`σ²_t = 0.94 × σ²_{t-1} + 0.06 × r²_t`, updates every tick)
              Layer 2 = ONNX GRU (48 bars × 5 features, predicts next session)
- Output: 3-class (LOW/NORMAL/HIGH) + predicted ATR range
- INDEPENDENT ACTIONS:
  - HIGH: GridSpacing × 1.40, LotSize × 0.65, TP × 1.30, BounceDistance × 1.20
  - LOW: GridSpacing × 0.85, TP × 0.85, MinConfidence -3
  - NORMAL: No adjustment

### ML-06: Statistical Calibration (In-EA Platt Scaling — no ONNX needed)
- Detects systematic over/under-confidence in 6-factor scorer
- Runs weekly in G3.01 review cycle, using last 50+ closed trades
- Checks 4 confidence buckets (60-69, 70-79, 80-89, 90-100)
- If calibration error > 15% in any bucket: fits Platt scaling logistic correction
- Storage: `MQL5/Files/calibration_params_{symbol}.json`

### ML-07: Cross-Pair Correlation Guard (In-EA Pearson — no ONNX needed)
- Rolling 20-day log returns Pearson correlation
- Runs once per day at 00:00 server time
- Pairs monitored: EURUSD, GBPUSD, AUDUSD, NZDUSD, USDCHF, USDJPY, USDCAD, EURGBP, EURJPY, GBPJPY
- |r| > 0.85 same direction + both have open positions: BLOCK new entry on second pair
- 0.70 < |r| ≤ 0.85: reduce second pair lot 50%
- Storage: `MQL5/Files/correlation_matrix_{YYYYMMDD}.json`

## A.5 Python Training Pipeline (Separate External Project)
```
sk_ml_trainer/
├── data/        exporter.py, trade_history.csv, level_history.csv
├── models/      train_pattern.py, train_regime.py, train_timing.py,
│                train_sr_level.py, train_volatility.py
├── validate/    ab_test.py, calibration.py, backtest.py
├── deploy/      onnx_exporter.py, deploy.py
└── requirements.txt  (scikit-learn, lightgbm, xgboost, torch, onnx, onnxruntime)

Training command: python models/train_pattern.py --data data/training_export_20260415.csv --version 4
Output: models/pattern_prob_v4.onnx

Training data export from EA: /exporttraining → generates training_export_{YYYYMMDD}.csv
CSV columns: ticket, openTime, closeTime, symbol, direction, srLevelPrice, entryPrice,
  exitPrice, lotSize, pipResult, winLoss, confidenceScore, patternCode, volumeRatio,
  atrRatio, trendScore, sessionCode, dayOfWeek, touchCount, mtfCount, srStrength,
  regime_at_entry, spread_at_entry, news_window, closeReason
```

## A.6 Minimum Training Data Requirements
| Model | Minimum | Recommended |
|---|---|---|
| ML-01 Pattern | 50 trades | 100+ |
| ML-02 Regime | 500 bars | 1000+ |
| ML-03 Timing | 200 sequences | 500+ |
| ML-04 SR Level | 30 level outcomes | 100+ |
| ML-05 Volatility | 500 bars | 2000+ |

## A.7 B7 Parameters (18 total — expanded from Audit document)
IMPORTANT: Part 02B Corrected specifies 18 B7 parameters (B7-001 through B7-018) — 2 more than GAP-NEW-D (16 params). The authoritative expanded list adds:
- B7-017: MLFallbackMode (enum: ML_FALLBACK_SKIP/WARN/HALT, default SKIP)
- B7-018: MLLogLevel (enum: ML_LOG_DEBUG/INFO/WARN/SILENT, default INFO)

## A.8 New ML Telegram Commands (11 commands)
```
/mlstatus, /mlregime, /mlscores, /mlexporttraining, /mlreloadmodels,
/mlabtestresults, /mlcalibration, /mlcorrelation, /mldisable, /mlenable, /mlversion
```

## A.9 Implementation Roadmap (7 phases)
```
V1 (Now):  Phase F AI Analysis Engine + Rule-based confidence scoring
V2 (Next): ML-06 Calibration + ML-07 Correlation + EWMA baseline (need 50+ trades)
V3:        ML-04 SR Reliability + ML-02 Regime (highest ROI first, need 100+ trades)
V4:        ML-01 Pattern + ML-05 Volatility (need 200+ trades)
V5:        ML-03 Timing LSTM (need 500+ sequences)
V6:        Ollama local LLM (free External AI)
V7:        External AI API paid tier (Claude/GPT)
```

---

# SECTION B — COMPONENT-P007/P008 SPECS (PART03A)

## B.1 Component Numbering Resolution (FINAL)

```
P001: Buy Stop Tree Placement System      (line 233, EXISTING)
P002: Sell Stop Tree Placement System     (line 340, EXISTING)
P003: Pending Order Monitoring System     (line 428, EXISTING ← DO NOT OVERWRITE)
P004: Dashboard Integration Pending Orders (line 501, EXISTING ← DO NOT OVERWRITE)
P005: Telegram Commands for Pending Orders (line 575, EXISTING)
P006: Telegram Templates for Pending Orders (line 690, EXISTING)
P007: Buy Limit Tree Placement System     (NEW — after P006)
P008: Sell Limit Tree Placement System    (NEW — after P007)
```
NOTE: No renumbering of P001-P006 is required. New trees use next available numbers.

## B.2 P007 Buy Limit Tree — Key Algorithm

Price formula (ladder descends from BaseLevel):
`OrderPrice[Level] = BaseLevel - ((Level - 1) × GridSpacing × pipSize)`

Example (BaseLevel=1.0950, GridSpacing=10, 8 levels):
L1=1.09500, L2=1.09400, L3=1.09300, L4=1.09200, L5=1.09100, L6=1.09000, L7=1.08900, L8=1.08800

TP formula: `TPPrice[Level] = OrderPrice[Level] + (TakeProfit × pipSize)` (TP ABOVE fill for BUY)

Validation requirements: BaseLevel < (Bid - broker stop distance), GridSpacing >= 5 pips

Fill detection: OnTradeTransaction() with TRADE_TRANSACTION_ORDER_DELETE → check ORDER_TYPE_BUY_LIMIT
Entry source tag: `entrySource = ENTRY_BUY_LIMIT_TREE`
Comment convention: "BUYLIMITL1" through "BUYLIMITL20"

Auto-cancel conditions (7 triggers):
- Circuit Breaker (EVENT-026), DailyLossLimit, MaxDrawdownPercent, SR level invalidated,
  /cancel_buy_limit_tree command, Dashboard cancel button, expiration timer

## B.3 P008 Sell Limit Tree — Key Algorithm

Price formula (ladder ascends from BaseLevel):
`OrderPrice[Level] = BaseLevel + ((Level - 1) × GridSpacing × pipSize)`

Example (BaseLevel=1.1150, GridSpacing=10, 8 levels):
L1=1.11500, L2=1.11600, L3=1.11700, L4=1.11800, L5=1.11900, L6=1.12000, L7=1.12100, L8=1.12200

TP formula: `TPPrice[Level] = OrderPrice[Level] - (TakeProfit × pipSize)` (TP BELOW fill for SELL)

Validation: BaseLevel > (Ask + broker stop distance)
Comment convention: "SELLLIMITL1" through "SELLLIMITL20"
Entry source: `entrySource = ENTRY_SELL_LIMIT_TREE`

## B.4 New Telegram Commands for Limit Trees (P-COMMANDS 011-014)
```
/place_buy_limit_tree [base_level]  — Place Buy Limit tree below current price
/place_sell_limit_tree [base_level] — Place Sell Limit tree above current price
/cancel_buy_limit_tree              — Cancel all unfilled Buy Limit orders
/cancel_sell_limit_tree             — Cancel all unfilled Sell Limit orders
```

## B.5 A3-031 No-Loss Auto-Booking — Algorithm

Trigger: `basketProfit >= NoLossTriggerCurrency` (armed) → then `reversalPercent >= NoLossReversalPercent`

Action sequence:
1. Partial close: Close `totalWinningLots × (NoLossPartialClosePercent/100)` at market (most profitable first)
2. Move remaining positions to `avgEntryPrice + NoLossBufferPips × pipSize` (BUY) or `avgEntryPrice - NoLossBufferPips × pipSize` (SELL)
3. Freeze grid expansion (NewGridEntriesAllowed = false)
4. Reset armed state (profitProtectionArmed = false, peakBasketProfit = 0)

5 new parameters:
- EnableNoLossAutoBooking (bool, default true)
- NoLossTriggerCurrency (double, default 50.00, range 10–10000)
- NoLossReversalPercent (int, default 25, range 5-80)
- NoLossPartialClosePercent (int, default 50, range 10-100)
- NoLossBufferPips (int, default 2, range 0-20)

## B.6 A3-032 Force Close Prevention — 4-Tier State Machine

WATCH: marginLevel < 500% OR mild spreadSpike → extra monitoring, no action change
FREEZE: marginLevel < 300% OR spread > MaxSpread × 2 OR 2+ consecutive slippage failures → block ALL new entries, cancel pending trees
DERISK: marginLevel < 200% OR velocity > 150% OR (spreadSpike AND margin < 300%) → partial close 25%, move breakeven, cancel pending, activate hedge if velocity > 200%
FORCE_CLOSE_ALLOWED: marginLevel < 120% AND DERISK active >30 seconds AND margin still declining AND no P&L recovery in 30s → close all at market

Transition rules: WATCH↔FREEZE↔DERISK↔FORCE, any state can return to lower tier when conditions improve

---

# SECTION C — EVENTS 026 AND 027 COMPLETE WALKTHROUGHS (PART03B)

## C.1 EVENT-026 Circuit Breaker Emergency Stop — Key Details

Scenario: EURUSD Auto Mode, Balance $10,000, Equity $8,150 (18.5% floating loss), Daily loss hits $500.00 limit

5 Alternative trigger conditions:
1. TRIGGER_DAILY_LOSS: currentDailyLoss >= DailyLossLimit ← this scenario
2. TRIGGER_DRAWDOWN: drawdownPercent >= MaxDrawdownPercent
3. TRIGGER_MARGIN_CRITICAL: marginLevel < 120%
4. TRIGGER_MANUAL_TELEGRAM: /emergency command
5. TRIGGER_MANUAL_DASHBOARD: Emergency Stop button
6. TRIGGER_REPEATED_ERRORS: 5 consecutive OrderSend failures in 1 minute

12-step sequence:
1. Trigger detection → EmergencyState=true, TriggerReason recorded
2. Block all new entries (TradingState.allowNewEntries=false, allowGridExpansion=false)
3. Cancel all pending orders (all 4 tree types: P001/P002/P007/P008)
4. Stop auto-level updates (scanning, signaling, pattern detection halted)
5. Evaluate EmergencyCloseMode:
   - KEEP_OPEN (default): Keep positions, managed recovery (TP/breakeven/hedge stay active)
   - CLOSE_ALL: Close positions at market (only for MaxDrawdown trigger)
6. Write persistence file: `emergency_state.json` with resumeCode
7. Dashboard full emergency overlay (pulsing red, EMERGENCY badge)
8. Telegram CRITICAL alert (full position list, actions taken, resume instructions)
9. Voice alert CRITICAL priority, repeats twice
10. Restricted monitoring loop (TP hits still execute, A3-031/A3-032 still active)
11. Daily reset auto-resume (if AutoResumeDailyReset=true, else manual required)
12. Resume via /resumetrading [code] or daily reset

Emergency persistence file: `MQL5/Files/SRGridReports/emergency_state.json`
Resume code format: "RESUME-{YYYYMMDD}-{HHMM}"

What CONTINUES during emergency: TickProcessor, P&L tracker, Telegram webhook, A3-032
What STOPS: LevelDetector scanning, EventEngine signals, PatternDetector, AutoAnalysis scheduler

## C.2 EVENT-027 Semi-Auto Confirmation Required — Key Details

Scenario: EURUSD Semi-Auto Mode, confidence 94/100 at support 1.0950

SemiAutoSuggestion struct:
```
suggestionId    = "SA-20260117-091500-EURUSD-BUY"
direction       = BUY
proposedEntry   = 1.0984
srLevel         = 1.0950
proposedTP      = 1.0994 (+10 pips)
proposedLots    = 0.24
confidenceScore = 94
expiresAt       = 09:17:00 UTC (+120 seconds)
status          = PENDING
```

12-step sequence:
1. Signal detection/qualification (identical to Auto Mode — full confidence scoring)
2. SuggestionStruct created with expiry timestamp
3. Execution frozen for THIS signal only (other symbols/events continue)
4. Dashboard overlay with countdown + APPROVE/REJECT/SKIP buttons
5. Telegram message with inline keyboard buttons (APPROVE/REJECT/SKIP/MUTE 1HR)
6. Countdown timer (T-30s: orange, T-10s: red + voice "10 seconds remaining")
7. Approval validation (not expired, price still near SR, safety gates clear, ChatID verified)
8. Order execution via normal MQL5 trade path (same code as Auto Mode)
9. Position registration with entrySource = ENTRY_SEMI_AUTO_APPROVED
10. Telegram confirmation + voice alert
11. Post-execution tracking (approval rate stats maintained)
12. 4 outcome branches: APPROVED / REJECTED (15-min suppress) / SKIPPED / TIMEOUT

Timeout default: 120 seconds
Voice countdown at T-10: "10 seconds remaining to approve"
Stats tracked: totalSuggestions, approvedCount, rejectedCount, skippedCount, timeoutCount

---

# SECTION D — SECTION 7 BOT INDEXING (PART04A)

## D.1 Section 7 is a NEW DOCUMENT (was absent from all 25 files)

Section 7 structure: 8 registries
- 7.1: Conflict Override Registry (23 conflicts resolved — CON-001 to CON-023)
- 7.2: Parameter Registry (all 103+ params with owner module and G.13 category)
- 7.3: Event Registry (all 27 events with walkthrough status)
- 7.4: Component Registry (all 8 components P001-P008)
- 7.5: Feature-to-Module Traceability Matrix
- 7.6: Panel-Command-Template Traceability Matrix (13 panels + 70 commands)
- 7.7: Runtime State Ownership Map (scoring normalization, TrendBooster scope)
- 7.8: Coding Priority Dependency Graph (11 phases, Days 1-70)

## D.2 23 Conflicts Registered (7.1 Conflict Override Registry)

Key conflicts beyond the 10 AUTH rules:
- CON-011: B3-004 = DailyLossLimitPercentage, B3-005 = MaxSpread
- CON-012/013: P003=Monitoring System, P004=Dashboard Integration, P007=Buy Limit, P008=Sell Limit
- CON-014-018: G.13 duplicate declarations (ATRPeriod, EnableDynamicTP, BreakthroughThreshold, VolumeThresholdPct, MicroHedgeRecoveryThreshold)
- CON-019: MinTouchesRequired canonical (not MinTouchCount)
- CON-020: EnableTrendBooster default = false (not true)
- CON-021: Score normalization: 135-pt raw → 100-pt normalized (bridge formula in 7.7)
- CON-022: TrendBoosterMultiplier = lot size ONLY (never TP/GridSpacing)
- CON-023: AUTH-09 version precedence confirmed

## D.3 Score Normalization Bridge Formula (7.7 — Resolves CON-021)
```
Step 1: LevelRawScore (0-135 points)
  Touch count: 0-60 pts | M15/M30/H1 present: +10 each | H4/D1 present: +15 each
  Tested last 24h: +10 | Round number: +5 | Total possible: 135 pts

Step 2: Normalize to 0-100:
  LevelStrengthNormalized = ROUND((LevelRawScore / 135.0) × 100)

Step 3: Level Gate:
  IF LevelStrengthNormalized >= LevelStrengthMinimum: TRADABLE
  ELSE: INACTIVE

Step 4: Factor-1 Contribution to Confidence Score (25 pts max):
  Factor1 = LevelStrengthNormalized × 0.25

Step 5: Full 6-Factor Confidence Score:
  TradeConfidenceScore = Factor1 + Factor2 + Factor3 + Factor4 + Factor5 + Factor6

SEQUENCE: LevelRawScore → gates tradability → feeds Factor-1 → gates execution
```

## D.4 Magic Number Formula (Multi-Instance Strategy)
```
MagicNumber = (EATypeCode × 100000) + (SymbolCode × 1000) + InstanceNumber

EATypeCode = 12 (fixed for this EA)
SymbolCode: EURUSD=10, GBPUSD=11, USDJPY=12, USDCHF=13, AUDUSD=14, NZDUSD=15,
            USDCAD=16, EURGBP=17, EURJPY=18, GBPJPY=19, Other=99
InstanceNumber: 1-999 (user-configured, default 1)

Example: EURUSD Instance 1 = 12×100000 + 10×1000 + 1 = 1,210,001

Startup collision detection: CheckMagicNumberCollision() in OnInit()
Checks all positions — if same MagicNumber exists on different symbol: INIT_PARAMETERS_INCORRECT
```

## D.5 Breakeven Implementation (Corrected — Peak-Tracking)
```mql5
// Add to GridPosition struct:
double peakFavorablePrice;  // Tracks highest Bid (BUY) or lowest Bid (SELL) since open

// BUY breakeven logic:
void UpdateBreakevenTracking(GridPosition &pos) {
    double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    if(pos.direction == 0) {  // BUY
        if(bid > pos.peakFavorablePrice) pos.peakFavorablePrice = bid;
        double peakGain    = pos.peakFavorablePrice - pos.entryPrice;
        double currentGain = bid - pos.entryPrice;
        if(peakGain > 0) {
            double reversalPct = (peakGain - currentGain) / peakGain * 100.0;
            if(reversalPct >= BreakevenReversalPercent)
                // Activate breakeven: set SL to entryPrice + BreakevenBuffer × pipSize
        }
    } else {  // SELL: mirror logic, peakFavorablePrice tracks lowest Bid
    }
}
```

## D.6 13 Dashboard Panels (7.6 — Authoritative List)
```
P01: Header (Clock, Symbol, Mode)
P02: Performance Metrics
P03: Trading Positions
P04: Account Information
P05: Mode & Controls
P06: Market Levels & Conditions
P07: Activity Log Feed
P08: Pending Orders
P09: Quick Actions & Toggles
P10: Market Conditions Analyzer
P11: Upcoming News Events
P12: Pattern Detection Alerts
P13: Equity Curve & Performance Graph
P14: AI & ML Intelligence Status (NEW — added in Part 02B)
```

NOTE: Confirmed 13 panels from auth rules + NEW Panel 14 (AI/ML) from Part 02B = 14 total panels documented. AUTH-03 says 13. Panel 14 is an extension documented in Part 02B.

## D.7 Coding Dependency Graph (11 Phases, Days 1-70)
- Phase 1 (Days 1-5): Structs, pipSize, magic number, logging, persistence
- Phase 2 (Days 6-8): B1-B7 parameters, G.13 deduplication, BrokerCommission cascade
- Phase 3 (Days 9-12): LevelDetector, ATR/EMA/Volume/Pattern, Pivot/Fibonacci/Trendline
- Phase 4 (Days 13-17): ConfidenceScorer, SignalGenerator, NewsFilter, SpreadMonitor
- Phase 5 (Days 18-25): GridEngine, BreakevenEngine, HedgeManager, ShadowHedge, MicroHedge, A3-031/A3-032
- Phase 6 (Days 26-28): All 4 pending trees (P001/P002/P007/P008 + P003 monitoring)
- Phase 7 (Days 29-35): Dashboard (13 panels), Telegram (70+51), Voice, WebSocket, Chart Drawing
- Phase 8 (Days 36-40): Analysis Engine (7 templates + F.3 Decision Tree)
- Phase 9 (Days 41-45): News Calendar, ExportEngine, PerformanceTracker, AdaptiveEngine G3.01-G3.06
- Phase 10 (Days 46-55): ONNX model loader, ML-06/ML-07 (in-EA), ML-04/ML-02/ML-01/ML-05 (ONNX)
- Phase 11 (Days 56-70): QA unit tests, integration tests, demo, live deployment

---

# SECTION E — SELL-SIDE MIRROR WALKTHROUGH (PART04B)

## E.1 EVENT-003 Key Details (Resistance Rejection — EURUSD Manual Mode)
- Resistance: 1.1150, Price rises from 1.1025 to touch 1.1148 (2 pips from resistance)
- 34-pip bearish rejection candle (open 1.1148, close 1.1118)
- Volume: 154% of average → PASS
- Entry: SELL at Bid = 1.1118 (SELL uses BID, not Ask)
- TP: 1.1108 (10 pips BELOW entry — opposite of BUY)
- MQL5: `request.price = SymbolInfoDouble(_Symbol, SYMBOL_BID)` + `request.tp = price - TakeProfit * pipSize`

## E.2 SELL-BUY Mirror Rules Table (Complete)

| Aspect | BUY (Support) | SELL (Resistance) |
|---|---|---|
| Entry price | Current ASK | Current BID |
| TP direction | ABOVE entry (+pips) | BELOW entry (-pips) |
| Grid expansion | BELOW entry (lower prices) | ABOVE entry (higher prices) |
| Grid formula | entry - (Level-1) × GridSpacing × pipSize | entry + (Level-1) × GridSpacing × pipSize |
| Rejection candle | Bullish (close > open) | Bearish (close < open) |
| Rejection measure | Close - Low | High - Close |
| Breakeven peak | Highest Bid since open | Lowest Bid since open |
| Breakeven trigger | Price reverses DOWN from peak | Price reverses UP from peak |
| Hedge trigger | Price breaks DOWN through support | Price breaks UP through resistance |
| Hedge type | SELL hedge (locks BUY loss) | BUY hedge (locks SELL loss) |
| P&L formula | (currentBid - entryPrice) / pipSize | (entryPrice - currentBid) / pipSize |
| Positive when | Price > entry (rising) | Price < entry (falling) |
| MQL5 type | ORDER_TYPE_BUY | ORDER_TYPE_SELL |
| Comment prefix | "GRID_BUY_L{n}" | "GRID_SELL_L{n}" |
| Dashboard color | Green 🟢 | Red 🔴 |

## E.3 SELL Grid Level 2 Trigger (Unique — opposite direction from BUY)
For SELL grid: Grid Level 2 = entryPrice + GridSpacing (ABOVE first entry)
If price rises to L2: opens second SELL position at higher price
Portfolio averages the SELL basis upward as price rises further into resistance
(When price then falls: both TPs hit in profit)

## E.4 Resistance Breakthrough Hedge (Mirror of Support)
- Breakthrough level = Resistance + HedgeBreakthroughThreshold pips (e.g., 1.1150 + 30 = 1.1180)
- Hedge action: Open BUY position = total SELL exposure (opposite of support breakdown which opens SELL hedge)

---

*Batch 12 complete. Total files fully read: 59 of 147 (5 files this batch).*
*Remaining: 88 files.*
*Next: SK_EA_PART05A through PART11 (infrastructure, grid L9-20, events, ML models, AI engine)*
