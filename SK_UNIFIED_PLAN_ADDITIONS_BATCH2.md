# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 2)
## New unique content from: Foundation Parts 01, 02, 03, 08A, 08B + Verification Report 1

---

# SECTION A — AUTHORITATIVE CONFLICT RESOLUTIONS (From Part 08A Phase G)

These decisions from Part 08A are **final and override all prior documentation:**

| Conflict | Prior Versions Said | FINAL AUTHORITATIVE DECISION |
|---|---|---|
| Max grid levels | "30 in Core Plan" vs "20 in Foundation" | **20 levels maximum** (range 1–20, default 8). "30" was planning-phase estimate. Arrays sized for 20. |
| Dashboard toggles | "9 in Foundation" vs "12 in Core Plan" | **12 toggles implemented.** 9 documented + 3 additional: (10) Chart Drawing, (11) Position Correlation Tracker, (12) Adaptive Grid Spacing |
| Platform | "MT4+MT5" vs "MT5 only" | **MT5 primary using MQL5.** MT4 conversion available via `#ifdef __MQL4__` for core trading engine only. AI engine, WebSocket, Voice TTS are MT5-exclusive. |
| Candlestick pattern count | "25 vs 26" | **26 patterns:** 11 single-candle + 8 double-candle + 7 triple-candle |
| Fibonacci levels | "4 vs 5" | **5 levels:** 23.6%, 38.2%, 50.0%, 61.8%, 78.6% |
| Level invalidation | Two conflicting rules | **BOTH apply with priority:** (1) 30-pip clean close → immediate hedge activation (2) 3 consecutive strong-candle closes (body≥15pip + body_ratio≥70% + volume≥150%) → permanent level removal and rescan. 3-breach counter resets if price returns inside level between breaches. |

---

# SECTION B — 8-LAYER ARCHITECTURE WITH EXACT MODULE NAMES (From Part 08A)

This is the authoritative layer-to-module mapping:

```
LAYER 8 — PRESENTATION & COMMUNICATION
  DashboardEngine, TelegramBot, VoiceAlertEngine, WebSocketServer, ChartDrawingEngine

LAYER 7 — REPORTING & ANALYTICS
  AnalysisEngine (Templates 10.1–10.7), PerformanceTracker, HistoryManager,
  ExportEngine, DailySummaryGenerator

LAYER 6 — BUSINESS LOGIC: RECOVERY
  HedgeManager, ShadowHedgeTracker, MicroHedgeRecovery, BreakevenEngine,
  TrailingStopEngine, TimeBasedExitEngine

LAYER 5 — BUSINESS LOGIC: SAFETY
  EquityProtectionSystem, DailyLossGuard, SpreadMonitor, MarginLevelMonitor,
  CircuitBreakerSystem, EmergencyStopEngine, PositionCorrelationTracker

LAYER 4 — BUSINESS LOGIC: EXECUTION
  GridEngine, PendingOrderManager, LotSizingEngine, PositionManager,
  OrderRouter, MagicNumberRegistry

LAYER 3 — DECISION ENGINE
  SignalGenerator, ConfidenceScorer, PatternDetector, TrendAnalyzer,
  NewsEventFilter, ConfluentZoneDetector, ScenarioSimulator,
  AdaptiveLotCalculator, MarketRegimeDetector, VolatilityPredictor

LAYER 2 — DATA MANAGEMENT
  LevelDetector, TrendlineDetector, PivotCalculator, FibonacciEngine,
  VolumeAnalyzer, ATRCalculator, EMACalculator, EconomicCalendarFetcher,
  TickDataStore, BarDataCache

LAYER 1 — MT5 FOUNDATION
  TickProcessor (OnTick), BarProcessor (OnNewBar), InitializationManager (OnInit),
  DestroyManager (OnDeinit), TradeEventHandler (OnTradeTransaction),
  TimerManager (OnTimer — 500ms interval), PersistenceLayer (GlobalVariables + FileIO)
```

---

# SECTION C — LEVEL SCORING ALGORITHM (Foundation Part 01 Version)

Foundation Part 01 defines a **different, older** scoring system used for the raw 0–135 score before normalization. This explains where "135" came from in spec documents:

**Foundation Part 01 Level Scoring (Raw 0–135):**
```
Base Score = 0

Touch Count (max 50 pts):
  +10 points per touch
  Maximum: 50 points (at 5+ touches)

Multi-Timeframe Presence (max 60 pts):
  +10 pts: M15 confirms
  +10 pts: M30 confirms  
  +10 pts: H1 confirms
  +15 pts: H4 confirms  (higher weight for H4)
  +15 pts: D1 confirms  (higher weight for D1)
  Total if all 5 TF: 60 pts

Recency Bonus (10 pts):
  +10 pts if level tested within last 24 hours

Round Number Bonus (5 pts):
  +5 pts if level falls on round number (e.g., 1.1000, 1.1050)

TOTAL POSSIBLE: 50 + 60 + 10 + 5 = 125 pts
(Document states "135 total" — slight discrepancy in original spec)
Normalized to 0–100% confidence score
```

**Reconciliation:** The MQL5 code (LevelDetector.mqh) uses a **revised 100-point direct system** (not a 135→100 conversion). The Foundation Part 01 older algorithm is the conceptual origin; the code has the final implementation. Use code version for development.

---

# SECTION D — CONFLUENCE FACTOR WEIGHTS (Foundation Part 01 Specification)

Foundation Part 01 defines the 6-factor confluence scoring with slightly different weights than the code. **Code weights are authoritative for development.**

| Factor | Foundation Part 01 | Code (LevelDetector.mqh) |
|---|---|---|
| F1 S/R Level Strength | Max 25 pts | Max 25 pts ✓ |
| F2 Pattern Detection | Max 20 pts | Max 15 pts (F5) ⚠️ |
| F3 Volume Confirmation | Max 15 pts | Max 10 pts (F6) ⚠️ |
| F4 Trend Alignment | Max 15 pts | Max 20 pts (F2 MTF) ⚠️ |
| F5 Multi-TF Confluence | Max 15 pts | Max 15 pts ✓ (F4 distance) |
| F6 ATR Normality | Max 10 pts | Max 10 pts (similar) |
| Total | 100 pts | 100 pts |

**Volume scoring in Foundation Part 01 (F3):**
- >150% average: 15 pts (full)
- 125–150%: 10 pts  
- 100–125%: 5 pts  
- <100%: 0 pts

**Trend alignment in Foundation Part 01 (F4):**
- For BUY: price > EMA200 = +5, EMA9>34>50>200 = +10, EMA9 slope positive = +5 (20 possible, capped at 15)
- For SELL: same logic inverted, capped at 15

---

# SECTION E — 4 OPERATING MODES (Foundation Part 01)

Foundation Part 01 defines **4 modes** (not just 2):

**Mode 1: Manual Mode** — User sets support/resistance, EA executes trades  
**Mode 2: Automatic Mode** — AI detects S/R and trades autonomously  
**Mode 3: Semi-Auto Mode** — AI generates suggestions, user approves each  
**Mode 4: Demo/Simulation Mode** — Virtual paper trading (positions simulated, not real)

**Semi-Auto Mode (Mode 3) flow:**
- AI generates signal → Creates suggestion → Sends to Telegram + Dashboard
- User has `SemiAutoConfirmTimeoutSec` seconds to approve/reject
- Approve: `/approve [suggestion_id]` → Trade executes normally
- Reject: `/reject [suggestion_id]` → Signal discarded
- Skip: `/skip [suggestion_id]` → Skip without rejecting permanently
- Expired: After timeout → Signal auto-discarded (logged)

**Demo Mode (Mode 4) specifics:**
- Positions tracked in virtual arrays, not sent to broker
- All dashboard, Telegram, and voice alerts fire normally
- Performance metrics tracked separately (Demo Stats vs Live Stats)
- Switch with dashboard toggle or `/setdemo` / `/setlive` commands

---

# SECTION F — FOUNDATION PART 01 PARAMETER NUMBERING (Authoritative IDs)

Foundation Part 01 established the original parameter naming convention:

**Manual Mode (PARAMETER-M001 through M012):**
- M001: ManualSupport | M002: ManualResistance | M003: BounceDistance
- M004: GridSpacing | M005: MaxGridLevels | M006: TakeProfit
- M007: LotSize | M008: LotSizingMethod | M009: EnableBreakeven
- M010: BreakevenReversalPercent | M011: EnableHedge | M012: EnableShadowHedge

**Auto Mode (PARAMETER-A001 through A018):**
- A001: EnableAutoMode | A002–A006: ScanTimeframesM15/M30/H1/H4/D1
- A007: MinTouchesRequired | A008: MinConfidenceThreshold
- A009: EnablePatternDetection | A010: EnableVolumeConfirmation
- A011: VolumeThresholdPercent | A012: EnableTrendBooster
- A013: TrendBoosterMultiplier | A014: EnableAILotSizing
- A015: ATRPeriod | A016: ATRMultiplier | A017: RiskPercentPerTrade
- A018: MaxLotSize

---

# SECTION G — PENDING TREE COMPONENT SPECIFICATIONS (Foundation Part 01)

Foundation Part 01 establishes 4 pending tree components with explicit parameters:

**COMPONENT-P001: Buy Stop Tree**
Parameters: BuyStopTreeEnabled, BuyStopBaseLevel, BuyStopGridSpacing, BuyStopMaxLevels, BuyStopLotSize, BuyStopExpiration (0=GTC), BuyStopSlippage

**COMPONENT-P002: Sell Stop Tree**
Mirror of P001 with SELL direction

**COMPONENT-P003: Buy Limit Tree**
Parameters: BuyLimitTreeEnabled, BuyLimitBaseLevel, BuyLimitGridSpacing, BuyLimitMaxLevels, BuyLimitLotSize, BuyLimitSlippage (always GTC)

**COMPONENT-P004: Sell Limit Tree**
Mirror of P003 with SELL direction

**Level calculation formula (Foundation Part 01):**
```
BuyStop level N = BaseLevel + ((N-1) × GridSpacing × Point)  [above current price]
SellStop level N = BaseLevel - ((N-1) × GridSpacing × Point) [below current price]
BuyLimit level N = BaseLevel - ((N-1) × GridSpacing × Point) [below current price, fills on pullback]
SellLimit level N = BaseLevel + ((N-1) × GridSpacing × Point)[above current price, fills on rally]
```

Use Cases defined in Foundation Part 01:
1. Breakout Trading: Buy Stop tree above resistance for upward breakout
2. Breakdown Trading: Sell Stop tree below support for downward breakdown
3. Range Trading pullback: Buy Limit at support grid levels
4. Range Trading rally: Sell Limit at resistance grid levels
5. Grid Pre-Placement: Set entire grid structure before market moves

---

# SECTION H — 25-EVENT ORIGINAL CATALOG (Foundation Part 02)

Foundation Part 02 uses a different event numbering and naming than the later gap closure documents. This is the ORIGINAL 25-event plan:

| Event | Name |
|---|---|
| EVENT-001 | Support Touch with Bounce (Successful Entry) |
| EVENT-002 | Support Touch with Breakdown (Failed Setup) |
| EVENT-003 | Resistance Touch with Rejection (Successful Entry) |
| EVENT-004 | Resistance Touch with Breakout (Failed Setup) |
| EVENT-005 | Grid Level 2 Triggered (Second Position Entry) |
| EVENT-006 | Grid Level 3 Triggered (Third Position Entry) |
| EVENT-007 | Grid Level 4 Triggered (Fourth Position Entry) |
| EVENT-008 | Grid Level 5 Triggered (Fifth Position Entry) |
| EVENT-009 | Grid Level 6 Triggered (Sixth Position Entry) |
| EVENT-010 | Grid Level 7 Triggered (Seventh Position Entry) |
| EVENT-011 | Grid Level 8 Triggered (Maximum Grid Reached) |
| EVENT-012 | Take Profit Hit (Single Position Close) |
| EVENT-013 | Multiple Take Profits Hit (Cascade Closure) |
| EVENT-014 | Portfolio Close All (Manual Command) |
| EVENT-015 | Breakeven Protection Activated (50% Reversal) |
| EVENT-016 | Breakeven Exit (Position Closed at Zero) |
| EVENT-017 | Hedge Activation (Support Breakthrough) |
| EVENT-018 | Hedge Activation (Resistance Breakthrough) |
| EVENT-019 | Shadow Hedge Tracking Started |
| EVENT-020 | Micro Hedge Recovery Initiated |
| EVENT-021 | Daily Loss Limit Reached (Circuit Breaker) |
| EVENT-022 | Unusual Spread Detected (Trade Blocking) |
| EVENT-023 | Spread Normalized (Trading Resumed) |
| EVENT-024 | Buy Stop Tree Placed (NEW) |
| EVENT-025 | Sell Stop Tree Placed (NEW) |

---

# SECTION I — COMPLETE FLOWCHARTS REQUIRED (From Phase H, Foundation Part 08B)

The project requires **minimum 55 flowcharts/state diagrams**. Categories:

**Trading Flows (15+ diagrams):**  
E1–E10 (S/R bounce, grid L1–L8, TP hits, breakeven, breakout/hedge, shadow/micro recovery)  
Plus: Level update, manual intervention, daily summary generation, market regime change

**Safety & Risk Flows (10+ diagrams):**  
Equity smoothing, 4-level equity protection, 3-level floating warning, 4-level drawdown warning, unusual spread detection chain, daily loss lock, emergency stop event

**Dashboard/UX Flows (10+ diagrams):**  
Popup analysis overlay (DF-16), grid visualization ladder (DF-19), risk exposure meter (DF-21), semi-auto confirmation flow, demo/live switching, profile load/save

**Analysis Engine Flows (10+ diagrams):**  
Templates 10.1–10.7, Scenario Simulator, history modules

**Infrastructure Flows (10+ diagrams):**  
WebSocket session lifecycle, news API fetch/filter/cache, export/report generation, voice-alert queue, chart-object lifecycle

**Key confirmed flowcharts from Part 08B:**

**OnInit() sequence** (confirmed required):**  
TERMINAL_TRADE_ALLOWED check → SYMBOL_TRADE_MODE check → ValidateInputParameters → Indicators → Level Manager → Grid Session Manager → Hedge Engine (restore state from existing positions) → Pending Order Manager → Performance Tracker → Dashboard → Telegram → WebSocket → Voice → Level Load (auto or manual) → News Calendar → EventSetTimer(1) → Set state ACTIVE → Send startup notification

**OnTick() sequence** (confirmed order):  
UpdateFloatingPL → SpreadMonitor → EquityProtector → RetryManager → BreakevenEngine → HedgeEngine breakthrough check → ShadowHedge monitor → PendingOrder expirations → SignalEngine → GridEngine next-level check → Dashboard update

**Support bounce entry decision tree** (16-step branching):  
Price proximity → Touch detected → Rejection candle close → Bullish candle check → Bounce size ≥ RejectionMinPips → Volume check → TradingState = ACTIVE → Spread check → Daily loss check → AutoMode: ConfidenceScorer check → SemiAutoMode: user approval wait → DemoMode branch → LotSizingEngine → GridEngine_OpenPosition → MT5 order → Register + Notify

---

# SECTION J — ANALYSIS ENGINE STRUCTURE (From Verification Report 1)

The correct structure for the analysis template system (as identified by Verification Report 1):

```
SECTION 10: ANALYSIS ENGINE & DECISION SYSTEMS

Template 10.1 — Detailed Analysis Report
  10.1.1 Market Snapshot
  10.1.2 Support & Resistance Analysis
  10.1.3 Trendline Analysis (5-Level System)
  10.1.4 Trend Analysis (Multi-Timeframe)
  10.1.5 Volatility Analysis
  10.1.6 Pattern Recognition
  10.1.7 Trading Recommendation
  10.1.8 Upcoming Events & News
  10.1.9 Integrated S/R Analysis (Pivots + Trendlines + Confluence Clusters)

Template 10.2 — Quick Analysis Report [was MISSING from Foundation]
Template 10.3 — Pattern-Focused Report [was MISSING]
Template 10.4 — Trend Analysis Report [was MISSING]
Template 10.5 — Volatility Report [was MISSING]
Template 10.6 — Confluence Report [was MISSING]
Template 10.7 — Risk Assessment Report [was MISSING]

Section 10.9 — Manual Entry Decision Tree (SEPARATE from 10.1)
  10.9.1 BUY Tree Validation (8 Steps)
  10.9.2 SELL Tree Validation (8 Steps)
  10.9.3 Scoring System
  10.9.4 Dashboard Integration
  10.9.5 Telegram/Voice Alert Integration
```

**Key issue resolved:** Section 10.9 (Manual Decision Tree — 8-step entry validation) is **completely separate** from Template 10.1 (Detailed Analysis Report). Earlier documentation merged them incorrectly.

---

# SECTION K — PARAMETER GRID LEVEL EXAMPLE FROM FOUNDATION PART 03

**MaxGridLevels = 8, GridSpacing = 10 pips, Entry = 1.0984:**

```
Level 1: 1.0984 (initial BUY entry)
Level 2: 1.0974 (−10 pips from entry)
Level 3: 1.0964 (−20 pips)
Level 4: 1.0954 (−30 pips — approaching support 1.0950)
Level 5: 1.0944 (−40 pips — below support)
Level 6: 1.0934 (−50 pips)
Level 7: 1.0924 (−60 pips)
Level 8: 1.0914 (−70 pips — maximum)

Max portfolio (all 8 at 0.24 lots):
  Total exposure: 1.92 lots
  Margin required: ~$4,700 (at 1:100 leverage)
  Max floating loss if all 8 at deepest: −$672 (6.72% of $10,000)
  Recovery: All 8 TPs hit (10 pips each) = $192 profit
```

**BounceDistance geometry (from Foundation Part 03):**
```
Support Level: 1.0950 | BounceDistance: 30 pips
Valid touch range: 1.0920 to 1.0980 (Support ± 30 pips)

1.0952 → distance 2 pips < 30 pips → VALID ✓
1.0975 → distance 25 pips < 30 pips → VALID ✓  
1.0985 → distance 35 pips > 30 pips → INVALID ✗
```

---

# SECTION L — CROSS-FEATURE CONFLICT RESOLUTIONS (From Phase G Integration Map)

**Equity Protection vs Grid Expansion:**  
If equity protection Level 3 (>80% daily limit) fires while grid is expanding: FREEZE new grid levels. Grid freezes at current level. Resume when equity recovers below 70% of limit.

**Hedge vs Trailing Stop:**  
If trailing stop is active and hedge activates simultaneously: Trailing stop is SUSPENDED during hedge. Hedge takes priority. Trailing stop can resume after hedge closes.

**News Lock vs New Entries:**  
News lock BLOCKS all new entries including grid level additions. News lock does NOT close existing positions. News lock DOES cancel unfilled pending orders (trees). Existing open positions continue to be managed (TP/BE still active).

**Shadow Hedge vs Real Hedge (conversion rules):**  
Shadow converts to real when virtual profit ≥ HM_SHADOW_THRESHOLD ($50).  
OR when price continues adverse beyond 50 pips past shadow entry.  
OR when user sends `/convert_shadow` command.  
Shadow is abandoned (no conversion) when price recovers to BUY grid average entry → close BUYs at breakeven instead.

---

*Batch 2 complete. Files read: Foundation Part 01, Foundation Part 02, Foundation Part 03, Foundation Part 08A (Phase G), Foundation Part 08B (Phase H), Verification Report 1.*  
*Remaining unread: ~121 files.*  
*Next batch should read: Foundation Parts 04–07B (Dashboard, Telegram Templates, Advanced Features) + Verification Report 2.*
