# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 10)
## Files read 100%: Response3.md (836L), Response3_Continued.md (868L), Response4.md (1091L), Response5.md (962L), Response5_Continued.md (725L), Response6.md (1055L)

---

# SECTION A — ALL 7 ANALYSIS TEMPLATES CONFIRMED COMPLETE

## A.1 Template Index (All 7 fully documented)

| # | Template Name | Trigger | Length | Gen Time |
|---|---|---|---|---|
| T1 | Detailed Analysis Report | /analysis, 4-hourly auto | 800-1200 words | 3-5 sec |
| T2 | Quick Analysis | /analyze, 1-hourly auto, event | 250-350 words | 0.5-1 sec |
| T3 | Support Deep Analysis | /analyze_support [price] | 500-600 words | 2-3 sec |
| T4 | Resistance Deep Analysis | /analyze_resistance [price] | 500-600 words | 2-3 sec |
| T5 | Pattern Alert | Auto (candle close) | 150-200 words | <1 sec |
| T6 | Entry Analysis (BUY vs SELL) | /compare, auto mid-range | 400-500 words | 1-2 sec |
| T7 | Risk Assessment | /risk, 4-hourly, 3% float loss | 400-500 words | 1-2 sec |

---

# SECTION B — TEMPLATE 1 UNIQUE SPECIFICS (confirmed from Response 3)

## B.1 Report ID Format
```
Template 1: ANLYS-20260118-143042-EURUSD-H1-DETAILED
Template 2: QUICK-20260118-143042-EURUSD-H1
Template 3: SUPPORT-DEEP-20260118-143042-1.09500
Template 4: RESISTANCE-DEEP-20260118-143042-1.11500
Template 5: PATTERN-20260118-140000-H1-BULLENG
Template 6: ENTRY-COMPARE-20260118-143042-EURUSD
Template 7: RISK-20260118-143042-PORTFOLIO
```

## B.2 Template 1 Section 1.2 — SR Level Full Display Format
```
Level entry shows exactly:
- Price + distance + star rating (★★★★★)
- Strength score /100 + label
- Touch count
- Last test timing + result
- Multi-TF confirmation list
- Confluence factors (5 max, with specific confluence names + distances)
- Historical success % (last 20 tests)
- AI Assessment (one-line recommendation)
```

## B.3 Template 1 Section 1.3 — Trendline Output Format
```
Each trendline shows: [R1/R2/S1 etc.] ★ rating + lookback + type
  Current price | Slope | Touch count + bar references | Score/max
  Confidence% | Last touch | Nested levels | Confluence zone
  Volume confirmation | Historical persistence | Trading signal

Top 5 resistance + Top 5 support across all lookbacks (not 3+3)
Confluence alert triggered when multiple trendlines within 10-pip band
```

## B.4 Template 1 Section 1.4 — Trend Calculation Formula (EXACT)
```
Weighted Trend Score:
  M15(strength) × 0.10 + M30(strength) × 0.15 + H1(strength) × 0.25 + 
  H4(strength) × 0.30 + D1(strength) × 0.20 = Weighted Total

Normalized to 0-100 after volatility adjustment
H4 has highest weight (30%) because it's most important for trend
```

---

# SECTION C — TEMPLATE 3 UNIQUE SPECIFICS (Support Deep Analysis)

## C.1 11-Touch Log Structure (Complete)
Each touch documented with:
```
- Approach high / Low price reached / Resistance level / Overshoot-Undershoot
- Touch type: PRECISE (<5 pips) / NEAR MISS (above) / PIERCE (below) / BREAK
- Bounce confirmed time + duration to confirm
- Bounce target + size (in pips)
- Result: ✅ SUCCESSFUL or ❌ FAILED
- Volume at touch + 50-period average + ratio %
- Candlestick pattern with specific body/wick measurements
- Pattern confidence score
```

## C.2 Touch Type Statistics (From Template 3)
```
PRECISE touches (within 5 pips):  100% success rate
NEAR MISS touches (above level):   100% success rate
PIERCE touches (below level):      100% success rate
BREAK touches (significant):       0% success rate (always fails)

KEY RULE: Volume below 100% at touch = HIGH break risk
          Volume at 118-120%: success but weaker bounce
          Volume above 130%: strong success with larger bounce
```

## C.3 Time Window Performance (From Template 3)
```
London Open (08:00-12:00 GMT):  91.7% success, avg 48 pips, 3h 45min avg
NY Session  (13:00-22:00 GMT):  85.7% success, avg 45 pips, 4h 15min avg
Late NY     (20:00-00:00 GMT):  77.8% success, avg 38 pips, 5h 30min avg
Asian       (00:00-08:00 GMT):  50.0% success — AVOID (low liquidity)
```

## C.4 Confluence Scoring System (From Template 3)
```
Base strength:           Up to 91 points (from raw SR scoring)
100-Bar Trendline:       +25 points
EMA 200 (Daily):         +20 points
Fibonacci level:         +20 points
Previous week high/low:  +15 points
Round number:            +10 points
Total raw score:         Up to 181 points
Normalized cap at 97:    Final score 97/100 (Elite Tier)

Tier classification:
  Elite:   90-100 (top 5%)
  Strong:  75-89
  Good:    60-74
  Weak:    <60
```

## C.5 Trade Setup from Template 3 (Exact Lot Calculation)
```
ATR-based lot sizing (authoritative formula):
  Risk Amount = Balance × (RiskPct / 100)
  Raw Lots = Risk Amount / (ATR_pips × PipValue_per_lot)
  Safety Reduction: Raw Lots × 0.90 (10% buffer)
  Final: Round down to 2 decimal places
  Per grid level: Final Lots / 8

Example: $10,000 × 1.5% = $150 / (14 × $10) = 1.07 × 0.90 = 0.96 → 0.12/level
```

---

# SECTION D — TEMPLATE 4 UNIQUE SPECIFICS (Resistance Deep Analysis)

## D.1 Key Difference from Support: Higher Break Rate
```
Support historical break rate:    9.1%  (1 of 11)
Resistance historical break rate: 22.2% (2 of 9)

Break conditions for resistance:
- Volume BELOW average (95% or 92%) — key signal for impending break
- Strong bullish candle (Marubozu, Three White Soldiers)
- News catalyst driving USD strength
- Technical breakout pattern (ascending triangle apex)

CRITICAL RULE: If volume < 120% at resistance touch → DO NOT ENTER SELL
               Low volume means insufficient selling to hold resistance
```

## D.2 Session Preference Difference (Resistance vs Support)
```
Resistance SELL best:   NY Session (13:00-22:00 GMT) = 100% historical success
Resistance SELL worst:  London Session = 66.7% success (BOTH breaks occurred here)

Support BUY best:       London Open = 91.7% success
Support BUY worst:      Asian = 50% success

RULE: Trade resistance SELL during NY session only for best results
```

## D.3 Resistance Confluence Scoring
```
EMA 50 (H4) instead of EMA 200 (D1) for resistance
Fibonacci 61.8% instead of 38.2% for resistance
Previous month high instead of previous week low for resistance
All other factors same as support
```

---

# SECTION E — TEMPLATE 5 UNIQUE SPECIFICS (Pattern Alert)

## E.1 Pattern Confidence Score Decay Over Time
```
Signal decay per 30-minute interval:
  Entry within 15 min:   82% success rate (fresh signal)
  Entry 15-60 min:       74% success rate
  Entry 1-4 hours:       68% success rate
  Entry after 4 hours:   52% success rate (signal expired)

Pattern expiry: 4 hours from detection
Alert includes: Quick commands /execute /skip /details /chart
```

## E.2 Auto-Trade Threshold
```
Pattern confidence ≥ 70/100 → Auto-execute (EA trades automatically)
Pattern confidence 50-69 → Manual confirmation required (Semi-Auto mode)
Pattern confidence < 50 → Not shown (filtered out)
```

---

# SECTION F — TEMPLATE 6 UNIQUE SPECIFICS (BUY vs SELL Comparison)

## F.1 Complete Comparison Matrix (15 Criteria)
**BUY wins 12 of 15 criteria vs SELL:**

BUY advantages: Level strength, historical success, break risk, trend alignment, confidence score, win probability, expected value, R/R ratio, average move size, expected profit, risk level, recent pattern support

SELL advantages: Closer to entry (45 vs 95 pips), higher setup likelihood (55% vs 35%), faster reversal time (3h28 vs 4h42)

## F.2 SELL Entry Upgrade Conditions
```
SELL becomes preferred if ALL 4 met simultaneously:
1. Price reaches 1.11500 during NY session (13:00-22:00 GMT)
2. Volume at touch exceeds 150% of average
3. Bearish reversal pattern forms (confirmed)
4. No bullish news events driving price

If all 4 met: SELL confidence increases to ~82% (viable alternative)
```

---

# SECTION G — TEMPLATE 7 UNIQUE SPECIFICS (Risk Assessment)

## G.1 Portfolio Risk Scoring Formula (6 factors)
```
Position Risk (30%):       0-100 score (individual position health)
Margin Risk (20%):         0-100 score (margin level distance from danger)
Correlation Risk (20%):    0-100 score (cross-position correlation)
Drawdown Risk (15%):       0-100 score (drawdown vs daily limit)
Time Risk (10%):           0-100 score (position age)
Currency Concentration (5%): 0-100 score (single currency exposure)

Weighted total → Risk grade: 0-30 = LOW, 31-60 = MODERATE, 61-100 = HIGH
```

## G.2 Portfolio Health Grade Scale
```
A+: Exceptional (everything optimal)
A:  Excellent
A-: Very Good (minor areas to improve)
B+: Good
B:  Satisfactory
B-: Needs attention
C:  Caution
D:  High risk
F:  Critical
```

## G.3 Currency Concentration Limits
```
Warning threshold: >50% of total lots in single currency
Action threshold:  >60% → reduce new positions by 25%
Hard limit:        >70% → reject new correlated trades
Correlation limit: Pearson r > 0.70 → reduce lot by 30%

Max 5 simultaneous positions across all symbols
Max 10.00 lots total exposure
```

---

# SECTION H — PHASE G SYSTEM ARCHITECTURE (From Response 6)

## H.1 Layer 1: Data Acquisition & Processing (4 components)

**Component 1.1 Market Data Feed:**
```
Symbols: 28 currency pairs (majors, minors, exotics)
Timeframes: M1, M5, M15, M30, H1, H4, D1, W1, MN1 (9 timeframes)
Latency: <10ms broker to EA
Historical: 2 years tick data (M1) + 10 years daily (D1)
Redundancy: Dual feed validation (primary + secondary)
Health check: Connection every 5 seconds
```

**Component 1.2 Technical Indicator Engine:**
```
EMAs: 9, 21, 34, 50, 100, 200 periods
Oscillators: RSI(14), Stochastic(14,3,3), MACD(12,26,9)
Volatility: ATR(14), Bollinger Bands(20,2)
Volume: 50-period MA + ratio
Fibonacci: Auto (23.6%, 38.2%, 50%, 61.8%, 78.6%)
Custom: Trend Strength (proprietary), SR Score (proprietary)
Calc speed: <50ms per timeframe
Cache: 1min (M1-M15), 5min (M30-H1), 15min (H4-MN1)
```

**Component 1.3 SR Detection:**
```
Level scoring (5 factors, confirmed):
  Touch Count:        25 points max
  Multi-TF Confirm:   25 points max
  Confluence:         30 points max
  Recency:            10 points max
  Volume behavior:    10 points max
  TOTAL:              100 points max

Tier thresholds:
  90-100: ★★★★★ PRIMARY (Elite)
  75-89:  ★★★★☆ SECONDARY (Strong)
  60-74:  ★★★☆☆ TERTIARY (Good)
  <60:    Not tracked

Max 10 support + 10 resistance tracked per symbol
Daily refresh + immediate update on break
```

**Component 1.4 Pattern Recognition AI:**
```
Candlestick (26): 9 bullish reversal + 9 bearish reversal + 4 continuation + 4 indecision
Chart (14): 6 reversal + 7 continuation + 1 complex (Cup & Handle)

Pattern confidence scoring (4 factors):
  Completeness:    40 points (how well it matches ideal)
  Volume confirm:  30 points
  Location:        20 points (at SR or mid-range)
  Multi-TF:        10 points

Alert threshold: 70% minimum
Scan: Every candle close on M15, M30, H1, H4, D1
Processing: <1 second per symbol per timeframe
Engine: TensorFlow Lite (trained on 50,000 instances)
```

## H.2 Layer 2: Analysis & Decision Engine (4 components)

**Component 2.1 Multi-TF Trend Analyzer:**
```
Trend strength score (0-100 per timeframe):
  0-30:   Bearish
  31-45:  Weak bearish
  46-54:  Neutral/ranging
  55-70:  Weak bullish
  71-100: Bullish

Timeframe weights (sum to 100%):
  M15: 10% | M30: 15% | H1: 25% | H4: 30% | D1: 20%

Final classification:
  0-40:   BEARISH
  41-59:  NEUTRAL
  60-100: BULLISH

Update: Every H1 candle close
```

**Component 2.2 Setup Validation Engine (12 criteria):**
```
Priority criteria (with weights):
  C1  Price at key level:        20% — CRITICAL, must pass
  C2  30-pip bounce/rejection:   18% — CRITICAL, must pass
  C3  Candlestick pattern:       15% — important
  C4  Volume ≥ 120%:             15% — important
  C5  Multi-TF trend alignment:  10% — helpful
  C6  Spread ≤ 5 pips:           8% — execution
  C7  Time of day:               5% — context
  C8  No news within 60 min:     5% — risk
  C9  Daily loss limit:          3% — safety (HALT if exceeded)
  C10 Correlation < 0.70:        2% — risk
  C11 Currency concentration:    2% — diversification
  C12 Margin ≥ 150% required:    2% — safety

Total threshold: ≥ 70 points to execute
Processing: <500ms per validation
```

**Component 2.3 Position Sizing Calculator:**
```
BUY at Support:      1.50% account risk
SELL at Resistance:  1.25% account risk (reduced for counter-trend)
With trend:          1.50% account risk
Counter trend:       1.00% account risk
Maximum:             2.00% per trade (hard limit)

Formula: Raw Lots = (Balance × Risk%) / (ATR_pips × PipValue)
Safety buffer: × 0.90 (10% reduction)
Grid split: Total lots ÷ 8 levels

Adjustments:
  Correlation >0.70:  × 0.70 (reduce 30%)
  Currency >60%:      × 0.75 (reduce 25%)
  Confidence <80:     × 0.80 (reduce 20%)
  News within 2h:     × 0.50 (reduce 50%)
```

**Component 2.4 Risk Manager Module (9 hard limits):**
```
L1 Per-trade risk:    2.00% max (hard cap)
L2 Daily loss:        3.00% → HALT trading
L3 Weekly loss:       10.00% → HALT for week
L4 Max drawdown:      15.00% from peak → HALT (reduce at 10%)
L5 Max positions:     5 simultaneously
L6 Max lots:          10.00 total
L7 Margin minimum:    200% level
L8 Currency conc:     60% max single currency
L9 Correlation:       0.70 max Pearson r

Warning: 80-95% of limit
Critical: 95-100% of limit
Emergency: Breach → auto-close
```

## H.3 Layer 3: Execution & Trade Management

**Component 3.1 Order Execution Engine:**
```
Execution steps:
  1. Pre-validation (<100ms)
  2. Order placement (<300ms): Level 1 market + Levels 2-8 pending
  3. Confirmation & logging (<200ms)
  Total target: <500ms

Slippage max: 3.0 pips → reject and retry (3 attempts)
Error handling:
  Connection lost: Retry every 2s for 30s
  Insufficient margin: Reduce lot 25%, retry once
  Invalid price: Wait next tick, retry
  Trade context busy: Wait 200ms, retry (max 10 attempts)
```

---

# SECTION I — KEY UNIQUE FINDINGS FROM PART 07 FILES

| Finding | Source | Significance |
|---|---|---|
| Template 2 full 7-section spec with exact field widths | Response3_Continued | Complete template 2 confirmed |
| Template 3: 11 individual touch logs with every measurement | Response3_Continued + Response4 | Authoritative support analysis spec |
| Touch type rule: BREAK = 0% success, PRECISE = 100% | Response4 | Critical strategy rule |
| Volume < 100% = break risk indicator | Response4 | Entry filter rule |
| Template 4: Resistance 22% break vs support 9% | Response5 | Risk calibration difference |
| NY session = 100% success for SELL vs London = 67% | Response5 | Session selection rule |
| Template 5: 4-hour signal expiry, 5% decay per 30min | Response5_Continued | Time-sensitive entry rule |
| Template 6: BUY wins 12 of 15 criteria vs SELL | Response5_Continued | Strategy preference confirmed |
| Template 7: 6-factor portfolio risk score | Response6 | Risk monitoring formula |
| Phase G: Layer 1-3 architecture with 28 symbols, 9 TFs | Response6 | System scope |
| TensorFlow Lite for pattern recognition (50K training) | Response6 | AI implementation detail |
| 12-criterion validation scoring (with weights) | Response6 | Trade validation system |
| 9 hard risk limits (exact values and actions) | Response6 | Risk management spec |

---

*Batch 10 complete. 6 Part 07 files fully read.*
*Running total files fully read: 50 of 147. Remaining: 97 files.*
*Next priority: Claude AI gap closure files, Perplexity gap closure, remaining MQL5 modules.*
