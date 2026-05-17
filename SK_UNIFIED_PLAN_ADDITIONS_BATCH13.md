# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 13)
## Files read 100%: PART05A (640L), PART05B (548L), PART06A (519L), PART06B (510L), GAP_CLOSURE_PART8_CONFLICT_REGISTER (269L)

---

# SECTION A — G3.04–G3.06 ADAPTIVE LEARNING (PART05A)

## A.1 Sharpe Ratio Wiring Fix (NEW-03 Resolution)
```mql5
// Add to end of AdaptiveReview_RunWeeklyCycle():
double dailyReturns[];
int returnCount = PerformanceStore_GetDailyReturns(dailyReturns, 30);
if(returnCount >= 5) {
    double avgReturn = 0.0, stdDev = 0.0;
    for(int i = 0; i < returnCount; i++) avgReturn += dailyReturns[i];
    avgReturn /= returnCount;
    for(int i = 0; i < returnCount; i++)
        stdDev += MathPow(dailyReturns[i] - avgReturn, 2);
    stdDev = MathSqrt(stdDev / returnCount);
    review.weekSharpe = (stdDev > 0) ? (avgReturn / stdDev) * MathSqrt(252) : 0.0;
}
// Gate: only allow lot scale-up if Sharpe >= 0.80
if(review.weekSharpe < 0.80 && review.adjustedLotSize > review.currentLotSize)
    review.adjustedLotSize = review.currentLotSize;  // Block scale-up in poor Sharpe
```

## A.2 G3.04 Adaptive Take Profit

**RULE G3.04-A — TP TOO TIGHT**: `avgWinPips > TakeProfit × 1.5`
→ Expand: `TakeProfit = MIN(TakeProfit + 2, TP_ADAPTIVE_MAX)` (max 30 pips)

**RULE G3.04-B — TP TOO WIDE**: `avgWinPips < TakeProfit × 0.7`
→ Tighten: `TakeProfit = MAX(TakeProfit - 1, TP_ADAPTIVE_MIN)` (min 8 pips)

Bounds: TP_ADAPTIVE_MIN=8, TP_ADAPTIVE_MAX=30 (never drift beyond)
Cooldown: one full review cycle must pass before another G3.04 fires

Interaction with EnableDynamicTP: G3.04 adjusts BASE TakeProfit. ATR widens on top (never below base floor).

New parameters: `TP_ADAPTIVE_MIN` (int, 8, Cat13-008), `TP_ADAPTIVE_MAX` (int, 30, Cat13-009)

## A.3 G3.05 Adaptive Grid Spacing

Two components:
1. **Weekly Static** (extends G3.01 Rule A2): PF-based adjustment, clamped to [GRID_ADAPTIVE_MIN=5, GRID_ADAPTIVE_MAX=20]
2. **Real-Time ATR Overlay** (when ToggleAdaptiveGrid=true): Per bar close

**Reconciliation Formula:**
```
ATR-suggested spacing = atrPips × ATRGridFactor (default 0.40)
clampedATRSpacing = CLAMP(ROUND(atrSuggested), GRID_ADAPTIVE_MIN, GRID_ADAPTIVE_MAX)
effectiveGridSpacing = MAX(weeklyAdaptiveGridBase, clampedATRSpacing)
```

KEY: ATR can widen grid beyond static base but NEVER tighten below it.
effectiveGridSpacing is runtime-only — user's GridSpacing parameter is NEVER overwritten.

All grid expansion uses `effectiveGridSpacing` not raw `GridSpacing`.

New parameters: `GRID_ADAPTIVE_MIN` (int, 5, Cat13-010), `GRID_ADAPTIVE_MAX` (int, 20, Cat13-011), `ATRGridFactor` (double, 0.40, Cat13-012)

## A.4 G3.06 Adaptive Confidence Threshold

**RULE G3.06-A — RAISE** (false breakout rate > 20%):
`delta = MIN(5, 90 - MinConfidenceThreshold)` → raise by delta

**RULE G3.06-B — LOWER** (signal count < 5 AND lastCycleWinRate >= 65%):
`delta = MIN(2, MinConfidenceThreshold - 60)` → lower by delta

**RULE G3.06-C — STABLE** (FBR ≤ 10% AND signals ≥ 8): No adjustment

Bounds: Floor=60, Ceiling=90, Max change per cycle=±5

False Breakout Rate definition: trade where price moved ≥10 pips OPPOSITE direction within 2 hours of entry.

## A.5 6 Adaptive Safeguards

| Safeguard | Description |
|---|---|
| SG-01 | 7-day observation window after ANY parameter change (no further changes until window ends) |
| SG-02 | Rollback snapshot: capture ALL 4 params (lot, grid, TP, confidence) before change in `AdaptiveSnapshot` struct |
| SG-03 | Auto-revert on deterioration: if postWinRate < preWinRate - 8% OR postPF < prePF × 0.85 → revert all params to snapshot |
| SG-04 | Max drift: LotSize never exceeds 2× baseline, never below 0.5×; GridSpacing never exceeds 2× baseline; TP bounded by TP_ADAPTIVE_MIN/MAX; Confidence bounded 60-90 |
| SG-05 | Per-symbol isolation: `adaptive_state_EURUSD.json` separate from `adaptive_state_GBPUSD.json`; `AdaptiveGlobalOverride=false` by default |
| SG-06 | 4-state machine: LEARNING→ADAPTING→MONITORING→RESET with defined transitions and 7-day durations |

## A.6 Adaptive State JSON Schema (adaptive_state_{SYMBOL}.json — 25 fields)
```json
{
  "symbol": "EURUSD",
  "stateMachineState": "MONITORING",
  "currentLotSize": 0.264, "currentGridSpacing": 12,
  "effectiveGridSpacing": 13, "currentTakeProfit": 12,
  "currentConfidenceThreshold": 72,
  "baselineLotSize": 0.24, "baselineGridSpacing": 10,
  "baselineTakeProfit": 10, "baselineConfidence": 70,
  "weeklyAdaptiveGridBase": 12, "adaptiveCooldownDaysTP": 6,
  "lastReviewTime": "2026-01-20T00:00:00Z",
  "observationEndTime": "2026-01-27T00:00:00Z",
  "lastAdjustmentReason": "...", "sharpe30Trade": 1.42,
  "currentWinStreak": 4, "currentLossStreak": 0,
  "falseBreakoutRateLastWeek": 8.2, "signalCountLastWeek": 11,
  "snapshot": { "preLotSize": 0.24, "preGridSpacing": 10, ... },
  "equityCurveHistory": [10000, 10120, ...], "peakEquity": 10420
}
```

## A.7 9 New Parameters for G.13 Category 13
```
Cat13-008: TP_ADAPTIVE_MIN (int, 8, 5-20 pips)
Cat13-009: TP_ADAPTIVE_MAX (int, 30, 10-100 pips)
Cat13-010: GRID_ADAPTIVE_MIN (int, 5, 5-10 pips)
Cat13-011: GRID_ADAPTIVE_MAX (int, 20, 10-50 pips)
Cat13-012: ATRGridFactor (double, 0.40, 0.10-1.00)
Cat13-013: AdaptiveGlobalOverride (bool, false)
Cat13-014: AutoResumeDailyReset (bool, true) — new, for EVENT-026
Cat13-015: RevertWinRateDropThreshold (double, 8.0, 2.0-20.0%)
Cat13-016: RevertPFDropThreshold (double, 0.85, 0.50-0.99)
```

---

# SECTION B — GRID LEVELS 9-20 + ATR DYNAMIC (PART05B)

## B.1 Complete Behavior Matrix (All 20 Levels)

| Levels | Range | Margin Gate | Lot Scale | BE% | Hedge Thr | Special Gate |
|---|---|---|---|---|---|---|
| L1-L8 | Standard | None | 1.00× | 50% | Standard | None |
| L9-L12 | Advanced | 300%+ | 1.10-1.40× | 50% | ×0.80 | None (margin only) |
| L13-L16 | High Risk | 500%+ | 1.75-2.20× | 35% | ×0.60 | EnableHighRiskGridMode=true |
| L17-L20 | Extreme | 800%+ | MaxLotSize | 30% | 15 pip hard | EnableExtremeRiskGridMode + 60s Telegram confirm |

## B.2 Lot Escalation Formulas
```
L9–L12:  lotSizeL(N) = LotSize × (1.00 + (N-8) × 0.10)  → 1.10×, 1.20×, 1.30×, 1.40×
L13–L16: lotSizeL(N) = LotSize × (1.00 + (N-8) × 0.15)  → 1.75×, 1.90×, 2.05×, 2.20×
L17–L20: lotSizeL(N) = MaxLotSize (cap only, no escalation)
All levels: cap = MIN(calculatedLot, MaxLotSize)
```

## B.3 Level Permission Gates (L9–L12)
```
Gate 1: MaxGridLevels >= 9
Gate 2: AccountInfoDouble(ACCOUNT_MARGIN_LEVEL) >= 300.0%
Gate 3: No active A3-032 FREEZE or DERISK state
Gate 4: DailyLossPercent <= DailyLossLimit × 0.70
Gate 5: EmergencyState == false
```

L13–L16 adds: EnableHighRiskGridMode=true, margin>=500%, no active hedge recovery, daily loss ≤50%
L17–L20 adds: EnableExtremeRiskGridMode=true, margin>=800%, 60-second Telegram confirm required

## B.4 ATR Dynamic Grid Integration

effectiveGridSpacing frozen at session open:
```mql5
// At L1 open — capture and freeze:
gridSession.effectiveSpacingAtOpen = effectiveGridSpacing;
gridSession.wasATRSpacingActive    = ToggleAdaptiveGrid;
gridSession.atrAtSessionOpen       = currentATR14 / pipSize;
```

All L2-L20 trigger prices use frozen `effectiveSpacingAtOpen`, NOT current effectiveGridSpacing.
This prevents grid levels from shifting during a session if ATR changes mid-session.

High-volatility example (ATR=45 pips):
- ATR-suggested spacing = 45.0 × 0.40 = 18.0 pips
- effectiveGridSpacing = MAX(10, 18) = 18 pips (frozen at L1 open)
- L2 trigger: 1.0984 - (1 × 18 × 0.0001) = 1.0966 (wider than 10-pip: 1.0974)

## B.5 New GridSession Struct Fields
```mql5
int    effectiveSpacingAtOpen;    // Effective grid spacing frozen at session open
bool   wasATRSpacingActive;       // Toggle state when session opened
double atrAtSessionOpen;          // ATR value in pips at session open
bool   highRiskGridActive;        // True when any L9+ position open
bool   extremeRiskGridActive;     // True when any L17+ position open
int    highestLevelReached;       // Max level triggered this session (1-20)
datetime level9FirstTime;         // When L9 first triggered
bool   level9TelegramConfirmed;   // 60-second confirm received (L17+)
```

## B.6 Events 005–011 Trigger Change
```
BEFORE: IF Bid <= (entry_L{N-1} - GridSpacing × pipSize)
AFTER:  IF Bid <= (entry_L{N-1} - effectiveSpacingAtOpen × pipSize)
```
Both BUY and SELL directions updated. All 7 events use frozen spacing.

## B.7 New Parameters
```
EnableHighRiskGridMode    (bool, false, G.13 Cat 4) — Enables L13-L16
EnableExtremeRiskGridMode (bool, false, G.13 Cat 4) — Enables L17-L20
ATRGridFactor             (double, 0.40, G.13 Cat 7) — [also in Cat13-012]
```

## B.8 OnInit Validation Additions
```mql5
if(EnableExtremeRiskGridMode && !EnableHighRiskGridMode)
    return INIT_PARAMETERS_INCORRECT;
if(MaxGridLevels > 16 && !EnableHighRiskGridMode)
    return INIT_PARAMETERS_INCORRECT;
```

---

# SECTION C — ACCEPTANCE GATE (42 ITEMS) — PART06A

## C.1 Gate Summary

| Gate | Focus | Items |
|---|---|---|
| A — Compile Blockers | ATRPeriod×1, EnableDynamicTP×1, BreakthroughThreshold renamed, VolumeThresholdPct renamed, MicroHedgeRecovThreshold×1, No MQL4 constants, No ArrowColor, ENUM_TIMEFRAMES, High-risk params | 9 |
| B — Runtime Blockers | pipSize global, directional breakeven, BounceDistance gates, MqlTradeRequest pattern, Magic collision, 87 placeholders replaced, BounceDistance min 5 pips | 7 |
| C — Parameter Completeness | B2-006–018, B3-001/004/005/006, B4-002–012, B5-009–014, BrokerCommission cascade, MaxSpread 0-50, MinTouchesRequired only, HighRisk params | 8 |
| D — Component/Event | P007, P008, A3-031, A3-032, EVENT-026 6 triggers, EVENT-027 4 branches, SELL mirror | 7 |
| E — Architecture/Safety | No 5-layer, Section 7 exists, Score normalization bridge, TrendBooster lot-only, Adaptive state machine, Grid level gates | 6 |
| F — Documentation | Events walkthroughs min 6, Events 005-011 use effectiveSpacingAtOpen, G3.04-06 + safeguards, Grid 9-20 table, S16+S17 written | 5 |
| **TOTAL** | | **42** |

**CODING BEGINS ONLY WHEN ALL 42 ARE TICKED.**

## C.2 12-Week Build Plan Summary

| Week | Focus |
|---|---|
| 1 | Foundation: main file, all params, OnInit, structs, logger, persistence |
| 2 | Data Layer: LevelDetector (135pt), ATR/EMA, 26 patterns, ConfidenceScorer (6-factor) |
| 3 | Signal Engine: BUY/SELL detection, NEWS filter, SpreadMonitor, full EVENT-001 + EVENT-003 |
| 4 | Grid Engine L1-L8, BreakevenEngine (directional), A3-031, A3-032, all 4 pending trees |
| 5 | Hedge/Recovery: HedgeManager, Shadow/Micro hedge, EVENT-026/027, DailyLossGuard |
| 6 | Dashboard (13+1 panels) + Telegram (70 cmd + 51 templates) + Voice + WebSocket + Analysis Engine templates |
| 7 | Phase F complete: all 7 templates, F.3 Decision Tree, auto-trigger, Export/Performance |
| 8 | Infrastructure: News Calendar API, Adaptive G3.01-G3.06 complete, Backup system |
| 9 | ML Engine: ML-06/07 in-EA, ONNX loader ready, training data export |
| 10 | QA: all unit tests, integration tests, regression, stress tests |
| 11 | Backtesting: EURUSD 2023-2024, GBPUSD, hedge stats, Auto vs Manual |
| 12 | VPS staging (5 days demo), go-live checklist |

Total: ~60 working days + 24 buffer

---

# SECTION D — S16 QA + S17 DEPLOYMENT (PART06B)

## D.1 Unit Test Matrices (Selected Critical Tests)

**pipSize Module (5 tests):**
- UT-PIP-01: _Digits=5 → pipSize=0.0001
- UT-PIP-02: _Digits=3 (USDJPY) → pipSize=0.01
- UT-PIP-05: GridSpacing=10, pipSize=0.0001 → gridDistance=0.0010

**BreakevenEngine (4 tests):**
- UT-BE-01: BUY 1.0984, rises to 1.0995 (peak), falls to 1.0989 (50% reversal) → TRIGGERS
- UT-BE-02: BUY 1.0984, falls immediately → DOES NOT trigger
- UT-BE-03: SELL 1.1118, falls to 1.1100 (peak), rises to 1.1109 (50% reversal) → TRIGGERS
- UT-BE-04: SELL 1.1118, rises immediately → DOES NOT trigger

**BounceDistance Gate (5 tests):**
- UT-BOUN-02: BUY with bid BELOW support → BLOCKED
- UT-BOUN-04: SELL with bid ABOVE resistance → BLOCKED
- UT-BOUN-05: BounceDistance=3 → OnInit returns INIT_PARAMETERS_INCORRECT

**BrokerCommission (4 tests):**
- UT-COMM-01: Gross=$24, Commission=$7, Lot=0.24 → netPL = 24.00 - (7.00×0.24) = +$22.32
- UT-COMM-04: Telegram E2.01 shows both Gross and Net fields

## D.2 15 Integration Tests
```
INT-001: Full EVENT-001 12 steps  INT-002: Full EVENT-003 12 steps
INT-003: Grid L1-L8 BUY          INT-004: Breakeven on L1
INT-005: Hedge activation BUY    INT-006: A3-031 No-Loss Booking
INT-007: A3-032 FREEZE           INT-008: EVENT-026 daily loss trigger
INT-009: EVENT-027 APPROVE       INT-010: EVENT-027 TIMEOUT
INT-011: P007 Buy Limit fill     INT-012: Magic number collision
INT-013: Adaptive learning cycle INT-014: News filter block
INT-015: Restart recovery
```

## D.3 Acceptance Thresholds (ALL required — no exceptions)
```
Unit tests:              42/42 (100%)
Integration tests:       15/15 (100%)
Regression suites:       5/5
Stress tests:            7/7 (100%)
Demo run:                Minimum 5 trading days
Demo crashes:            0
MQL4 grep:               0 lines
Placeholder grep:        0 lines (*.mq5)
Duplicate input grep:    0 lines
Gate items ticked:       42/42
```

## D.4 S17 Critical WebRequest URLs (Must Add in MT5 Options)
```
https://api.anthropic.com                  (External AI — Claude)
https://api.openai.com                     (External AI — GPT)
https://generativelanguage.googleapis.com  (Gemini)
http://localhost:11434                     (Ollama local)
https://nfs.faireconomy.media              (ForexFactory news)
https://www.investing.com                  (Investing.com fallback)
https://newsapi.org, https://alphavantage.co, https://finnhub.io  (optional)
```

## D.5 4-Level Rollback Plan
```
Level 1: /emergency           → halt new entries, positions continue
Level 2: /closeall            → close all EA positions at market
Level 3: Drag EA off chart    → EA stops completely
Level 4: Restore previous .ex5 → recompile from backup .mq5
```

## D.6 Post-Deployment Monitoring Thresholds
| Metric | Green | Yellow Alert | Red Alert |
|---|---|---|---|
| Daily P/L | Positive | -1% to -3% | < -3% |
| Weekly drawdown | < 5% | 5-10% | > 10% |
| Win rate (weekly) | ≥ 60% | 50-60% | < 50% |
| Hedge activations/week | 0-2 | 3-5 | > 5 |
| Circuit breaker triggers | 0 | 1/week | > 1/week |
| News cache freshness | < 15 min | 15-60 min | > 60 min |
| VPS CPU average | < 30% | 30-60% | > 60% |

## D.7 Developer Day-1 — 5 Critical Concepts
1. **pipSize is not _Point** — always use `(_Digits==5||_Digits==3) ? _Point*10 : _Point`
2. **Two scoring systems** — 135-pt LevelRawScore chains into 100-pt ConfidenceScore (sequential not parallel)
3. **BUY and SELL are perfect mirrors** — build one, mirror the other, never share direction logic
4. **Adaptive is a state machine** — LEARNING→ADAPTING→MONITORING→RESET, snapshot before every change
5. **Read conflict register first** — Section 7.1 has 23 resolved conflicts; check before coding any module

## D.8 17 MQL5 Source Files to Create
```
SRGRID_EA_V3.mq5 (main) | SRGRID_Structs.mqh | SRGRID_Logger.mqh
SRGRID_DataLayer.mqh | SRGRID_SignalEngine.mqh | SRGRID_GridEngine.mqh
SRGRID_PendingOrders.mqh | SRGRID_HedgeSystem.mqh | SRGRID_Dashboard.mqh
SRGRID_TelegramBot.mqh | SRGRID_Voice.mqh | SRGRID_WebSocket.mqh
SRGRID_AnalysisEngine.mqh | SRGRID_Infrastructure.mqh | SRGRID_Adaptive.mqh
SRGRID_MLEngine.mqh | SRGRID_ExternalAI.mqh
```

---

# SECTION E — CONFLICT REGISTER PART 8 (269L — Complete Register)

## E.1 10 Retirement Sections Summary

| Section | Covers | Items |
|---|---|---|
| R1 | Platform/Language retirements | 15 (OP_BUY, ArrowColor, MT4, MQL4 syntax) |
| R2 | Architecture retirements | 7 (5-layer → 8-layer) |
| R3 | Parameter name retirements | 13 (BreakthroughThreshold, VolumeThresholdPct, MinTouchCount, P003/P004 identities, etc.) |
| R4 | Count retirements | 13 (9 panels→13, 64 cmd→70, 25 patterns→26, etc.) |
| R5 | Formula retirements | 7 (GridSpacing×_Point, breakeven formulas, 135→100 bridge) |
| R6 | Structural retirements | 17 (Section 7 absent, SELL walkthrough, Grid 9-20, ATR events, etc.) |
| R7 | Ellipsis expansions needed | 5 (lines 1083, 1849, 4131, 6116, 26428 in Part 07A/07B) |
| R8 | 87 placeholder expansions | All {UPPERCASE} in Part 07A — developer must grep and build table |
| R9 | V1 scope retirements | 9 (A10-002, A10-003, Claude API, Demo Mode 4, SAPI non-Windows) |
| R10 | Final certification | All 8 Gap Closure parts complete, 27 events covered |

## E.2 Key Formula Retirements (R5 — Most Coding-Critical)

| R-ID | Retired | Canonical |
|---|---|---|
| R5-001 | `GridSpacing * _Point` | `GridSpacing * pipSize` |
| R5-002 | `GridSpacing × Point` (prose) | `GridSpacing × pipSize` |
| R5-003 | BUY breakeven: `(bid - entry) >= (entry - avgEntry) * ReversalPct / 100` | Peak-tracking: trigger when bid reverses from peakFavorablePrice by ReversalPct% |
| R5-004 | SELL breakeven: triggers on FALL | SELL breakeven triggers on RISE (from lowest bid) |
| R5-005 | `level_score / 100 * MinConfidenceThreshold` | Two separate systems: 135→100 normalization → Factor 1 (25%) |
| R5-006 | TrendBoosterMultiplier applied to TP | TrendBoosterMultiplier affects LOT SIZE ONLY |
| R5-007 | BrokerCommission absent from P&L | `netPL = grossPL - (BrokerCommission * lotSize * 2)` |

## E.3 Key Count Retirements (R4)
```
9 or 10 dashboard panels → 13 panels (AUTH-03)
64 or 76 Telegram commands → 70 commands (AUTH-04)
30+ Telegram templates → 51 templates (AUTH-05)
25 candlestick patterns → 26 patterns (AUTH-06)
4 Fibonacci levels → 5 levels (AUTH-07)
8 or 18 or 30 max grid levels → 20 max (AUTH-02)
```

## E.4 Gap Closure 8-Part Series — Final Completion Status
```
Part 1: Final Authority Rules + Bug Fixes     ✅ COMPLETE
Part 2: Missing Parameters B2/B3/B4/B5        ✅ COMPLETE
Part 3: Section 7 Bot Indexing                ✅ COMPLETE
Part 4: Events 026-027 + P007/P008 + A3-031/A3-032 ✅ COMPLETE
Part 5: Infrastructure (Calendar/WebSocket/Export) ✅ COMPLETE
Part 6: Adaptive G3.04-G3.06 + Safeguards    ✅ COMPLETE
Part 7: S15 Roadmap + S16 QA + S17 Deployment ✅ COMPLETE
Part 8: Superseded Conflict Register          ✅ COMPLETE

Total conflicts resolved: 75
All 27 events covered: ✅
V1 documentation: COMPLETE
```

## E.5 V1 Scope Retirements (R9 — Do NOT Code These)
```
R9-001: Neural Network A10-002 (no model/training)
R9-002: ML Directional Probability A10-003 (same)
R9-003: AI-powered lot sizing beyond rule-based
R9-004: Anthropic Claude API integration (deferred to V2)
R9-005: OpenAI/Gemini/Ollama integration (deferred to V2)
R9-006: Phase H Flowcharts (post-V1 documentation)
R9-007: Chart Drawing full object lifecycle spec (V1.5)
R9-008: Demo/Paper Trading Mode 4 (V1.5)
R9-009: Voice on non-Windows platforms (constraint)
```

---

*Batch 13 complete. Total files fully read: 64 of 147 (5 files this batch).*
*Remaining: 83 files.*
*Next priority: Claud AI Part 5C remaining files (Infrastructure Pack, Events E016-E025, Template 10.2), then Part 9A/9B/9C/10/11 files.*
