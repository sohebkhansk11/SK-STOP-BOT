# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 10)
## Files read 100%: Response3 (836L), Response3-Cont (868L), Response4 (1091L), Response5 (962L), Response5-Cont (725L), Response6 (1055L)
## NOTE: 6 files read in this batch (merged from Part 07 response series)

---

# SECTION A — ALL 7 TEMPLATES COMPLETE STATUS

| Template | Name | Words | Gen Time | Trigger |
|---|---|---|---|---|
| T1 | Detailed Analysis | 800-1200 | 3.2s | /analysis, every 4h auto |
| T2 | Quick Analysis | 250-350 | 0.82s | /quick, every 1h auto |
| T3 | Support Deep Analysis | 500-600 | 2.84s | /analyze support {price} |
| T4 | Resistance Deep Analysis | 500-600 | 2.91s | /analyze resistance {price} |
| T5 | Pattern Alert | 150-200 | 0.68s | auto on pattern ≥70% |
| T6 | Entry Comparison (BUY vs SELL) | 400-500 | 1.42s | /compare, /entry |
| T7 | Risk Assessment | 400-500 | 1.68s | /risk, auto if loss >3% |

---

# SECTION B — TEMPLATE ARCHITECTURE UNIQUE FINDINGS

## B.1 Report ID Format (AUTHORITATIVE)
```
ANLYS-{YYYYMMDD}-{HHMMSS}-{SYMBOL}-{TF}-{TYPE}
TYPE values: DETAILED / QUICK / SUPPORT / RESISTANCE / PATTERN / COMPARE / RISK
Example: ANLYS-20260118-143042-EURUSD-H1-DETAILED
         SUPPORT-DEEP-20260118-143042-1.09500
         RISK-20260118-143042-PORTFOLIO
         PATTERN-20260118-140000-H1-BULLENG
         ENTRY-COMPARE-20260118-143042-EURUSD
```

## B.2 Touch Type Classification (UNIQUE — T3/T4 only)
```
PRECISE:   price within ±5 pips of level   → 100% bounce/rejection rate
NEAR MISS: price within 5-20 pips of level → 100% success rate
PIERCE:    price exceeded by up to 30 pips  → 100% success rate
BREAK:     price exceeded by >30 pips       → 0% success rate (always fails)

KEY INSIGHT: Only BREAKs fail. PRECISE, NEAR MISS, and PIERCE all succeed equally.
```

## B.3 Multi-TF Weighted Strength Formula
```
Weighted = (M15 × 0.10) + (M30 × 0.15) + (H1 × 0.25) + (H4 × 0.30) + (D1 × 0.20)
Example:   (85×0.10)+(88×0.15)+(91×0.25)+(89×0.30)+(87×0.20) = 88.55/100
```

## B.4 Confluence Normalization Formula
```
Raw score = base + all bonuses (e.g., 91+25+20+20+15+10 = 181)
Normalized: MIN(100, Base + (90 × 0.67)) → capped → quality-weighted
Result: 97/100 for 181 raw score
```

## B.5 Critical Volume Rule for Resistance (UNIQUE — Both breaks had low volume)
```
Both breaks occurred when volume was BELOW 100% of average:
  Touch 3 break: 92% volume → BREAK
  Touch 7 break: 94% volume → BREAK

All successful rejections: volume was 128-168% of average

ABSOLUTE RULE: If volume at resistance touch < 120% → DO NOT enter SELL
```

## B.6 Session Success Rates (AUTHORITATIVE from historical data)
```
Support (1.09500):
  London Open 08:00-12:00 GMT: 91.7% (11/12) ← BEST
  NY Session 13:00-22:00 GMT:  85.7% (6/7)
  Late NY 22:00-00:00 GMT:     77.8% (7/9)
  Asian 00:00-08:00 GMT:       50.0% (2/4) ← AVOID

Resistance (1.11500):
  NY Session 13:00-22:00 GMT:  100% (3/3) ← BEST
  London Session 08:00-13:00:  66.7% (4/6, both breaks here)
  Asian: No data — avoid
```

## B.7 Pattern Time Sensitivity Decay
```
Entry within 15 minutes: 82% success
Entry 15-60 minutes:     74% success
Entry 1-4 hours:         68% success
Entry after 4 hours:     52% (signal expired)
Confidence decay: -5% every 30 minutes
Expiration: 4 hours after pattern detected
```

## B.8 Template 6 — SELL Validation 4-Gate System
```
SELL is approved ONLY when ALL 4 gates pass:
  Gate 1: Price in resistance zone during NY session (13:00-22:00 GMT)
  Gate 2: Volume >150% of average at touch
  Gate 3: Bearish reversal pattern forms (Shooting Star, BE, Evening Star, etc.)
  Gate 4: No bullish news events in progress

If all 4 pass → SELL confidence increases to ~82% (vs 74% base)
```

## B.9 Template 7 — Portfolio Risk Score Formula (6 Factors)
```
Weighted Risk = (Position × 0.30) + (Margin × 0.20) + (Correlation × 0.20) +
                (Drawdown × 0.15) + (Time × 0.10) + (Concentration × 0.05)

Ranges:  0-30 = 🟢 LOW, 31-60 = 🟡 MODERATE, 61-100 = 🔴 HIGH
Grades:  95-100=A+, 90-94=A, 85-89=A-, 75-84=B, 60-74=C, <60=F
```

## B.10 Expected Value Formula (Per Template)
```
EV = Σ(Probability × Outcome) for each scenario

T3 (Support BUY): EV = 54.91 USD = 0.55% per trade
T4 (Resistance SELL): EV = 31.37 USD = 0.31% per trade
(Lower SELL EV due to 22% break rate vs 9% for support)
```

---

# SECTION C — PHASE G LAYER 1 ARCHITECTURE (Response 6)

## C.1 Component 1.1 — Market Data Feed Handler
```
Symbols: 28 currency pairs (majors, minors, exotics)
Timeframes: M1, M5, M15, M30, H1, H4, D1, W1, MN1 (9 total)
Update: tick-by-tick real-time
Sources: MT4/MT5 broker (primary) + TradingView webhook (validation)
Historical: 2 years tick data (M1), 10 years daily (D1)
Latency: <10 milliseconds broker to EA
Redundancy: dual feed validation
Health check: every 5 seconds
```

## C.2 Component 1.2 — Technical Indicator Engine
```
EMAs: periods 9, 21, 34, 50, 100, 200 (SMA + EMA variants)
Oscillators: RSI(14), Stochastic(14,3,3), MACD(12,26,9)
Volatility: ATR(14), Bollinger Bands(20,2)
Volume: Volume MA(50), Volume Ratio
Fibonacci: 23.6%, 38.2%, 50%, 61.8%, 78.6% (auto-calculated from swings)
Custom: Trend Strength (proprietary), SR Score (proprietary)
Speed: <50ms per timeframe, all 9 simultaneously
Cache: 1min (M1-M15), 5min (M30-H1), 15min (H4-MN1)
```

## C.3 Component 1.3 — SR Detection Module
```
Methods: Swing(100/70/50-bar) + Trendlines + Fibonacci + Round Numbers + Volume Clusters
Scoring: Touch count(25) + MTF(25) + Confluence(30) + Recency(10) + Volume(10) = 100pts
Tiers: ★★★★★ 90-100, ★★★★☆ 75-89, ★★★☆☆ 60-74, <60=not tracked
Max active: 10 support + 10 resistance per symbol
Update: every D1 candle + immediately on break
```

## C.4 Component 1.4 — Pattern Recognition AI (TensorFlow Lite)
```
Training: 50,000 historical pattern instances
Patterns: 26 candlestick + 14 chart = 40 total
Confidence: Pattern(40pts) + Volume(30pts) + Location(20pts) + MTF(10pts) = 100pts
Alert threshold: 70% minimum
Scan: every candle close on M15/M30/H1/H4/D1
Speed: <1 second per symbol per timeframe
```

## C.5 Layer 2 — Analysis & Decision Engine

### Component 2.1 — Multi-TF Trend Analyzer
```
Weights: M15:10%, M30:15%, H1:25%, H4:30%, D1:20%
Scale: 0-40=BEARISH, 41-59=NEUTRAL, 60-100=BULLISH
Update: every new H1 candle
```

### Component 2.2 — 12-Criterion Setup Validation Engine
```
Criterion 1:  Price at Key Level          20% — CRITICAL (reject if fails)
Criterion 2:  Bounce/Rejection 30 pips    18% — CRITICAL (wait if fails)
Criterion 3:  Candlestick Pattern 70%+    15% — reduce score -15 if fails
Criterion 4:  Volume ≥120% average        15% — REJECT if fails (break risk)
Criterion 5:  MTF Trend Alignment         10% — reduce lot 20% if fails
Criterion 6:  Spread ≤5.0 pips            8%  — wait to normalize
Criterion 7:  Time of Day (session)        5%  — reduce score -10 if Asian
Criterion 8:  No news within 60 min        5%  — REJECT if high news imminent
Criterion 9:  Daily Loss Limit <3%         3%  — HALT all trading if exceeded
Criterion 10: Correlation <0.70            2%  — reduce lot 30% if exceeded
Criterion 11: Currency concentration <60%  2%  — reduce lot 25% if exceeded
Criterion 12: Margin ≥200%                 2%  — REJECT if insufficient

PASS threshold: 70+ points required to execute
```

### Component 2.3 — Position Sizing Calculator
```
Formula: Lot = (Account_Balance × Risk%) / (ATR_pips × PipValue_per_lot)
Safety: multiply by 0.90 (10% buffer)
Grid: total ÷ 8 levels equally distributed

Risk levels:
  BUY at support (with trend): 1.50%
  SELL at resistance (counter): 1.25%
  Counter-trend: 1.00%
  Maximum: 2.00% (hard limit)

Adjustments applied:
  High correlation >0.70: -30% lot size
  Currency concentration >60%: -25% lot size
  Setup confidence <80: -20% lot size
  News within 2 hours: -50% lot size
```

### Component 2.4 — Risk Manager (9 Hard Limits)
```
1. Per-trade risk: max 2.00% (typical 1.25-1.50%)
2. Daily loss: max 3.00% (halt + alert at 2.00%)
3. Weekly loss: max 10.00% (halt for week at limit)
4. Max drawdown: 15.00% from peak (50% size reduction at 10%, halt at 15%)
5. Max open positions: 5 simultaneously
6. Max lot exposure: 10.00 lots total
7. Margin level minimum: 200% (warning at 300%, halt at 200%)
8. Currency concentration: max 60% per currency (warning at 50%)
9. Position correlation: max 0.70 between positions
```

## C.6 Layer 3 — Execution Engine Specs
```
Component 3.1 Order Execution:
  Steps: Pre-validation (<100ms) → Order placement (<300ms) → Confirm/log (<200ms)
  Total: avg 420ms, target <500ms, worst 850ms
  Slippage max: 3.0 pips (reject + retry max 3×)
  Error types handled: connection lost, insufficient margin, invalid price,
                       trade context busy, unknown error
```

---

# SECTION D — DATA METRICS REFERENCE TABLE

| Item | Value |
|---|---|
| Candles analyzed per T1 | 2,845 |
| Calculations per T1 | 1,247 |
| Candles analyzed per T3 | 2,845 |
| Calculations per T3 | 1,247 |
| Candles analyzed per T4 | 2,652 |
| Calculations per T4 | 1,189 |
| Calculations per T6 | 1,854 |
| Calculations per T7 | 2,245 |
| Support historical success rate | 90.9% (10/11 over 30 days) |
| Resistance historical success rate | 77.8% (7/9 over 30 days) |
| ML model training instances | 50,000 |
| Total symbols monitored | 28 currency pairs |
| Tick data history | 2 years (M1) |
| Daily data history | 10 years (D1) |
| Pattern alert threshold | 70% minimum confidence |
| Setup pass threshold | 70+ points from 12 criteria |
| Max open positions | 5 simultaneously |
| Max total lot exposure | 10.00 lots |
| Execution speed target | <500ms |

---

*Batch 10 complete. Total files fully read: 49 of 147 (6 files this batch).*
*Remaining: 98 files to read.*
*Next priority: CLAUDE AI gap closure docs (26 files), GAP Perplexity (25 files), MQL5 modules (9 unread), Verification files, Merged files.*
