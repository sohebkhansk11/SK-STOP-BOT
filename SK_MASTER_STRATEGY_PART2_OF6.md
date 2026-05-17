# ████████████████████████████████████████████████████████████████████████
# SK STOP BOT — COMPLETE MASTER STRATEGY & DEVELOPMENT DOCUMENT
# PART 2 OF 6 — Confidence | Patterns | Level Detection | Safety Systems
# ████████████████████████████████████████████████████████████████████████

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 9 — CONFIDENCE SCORING SYSTEM (COMPLETE FORENSIC)      ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

9.1 SYSTEM OVERVIEW — TWO SEPARATE SCORING SYSTEMS
════════════════════════════════════════════════════

  SYSTEM 1: LevelRawScore (LevelDetector.mqh)
  ────────────────────────────────────────────
    Purpose: Rate the QUALITY of an S/R level itself
    Range:   0–100 points (code-authoritative)
             NOTE: Foundation Part 01 documented a "0–135" system —
             this is the OLDER conceptual specification. The MQL5 code
             implements a direct 0–100 scoring system. Do NOT apply
             any 135→100 conversion in code.
    Used by: LevelDetector when classifying S/R levels for the registry
    Output:  SK_SRLevel.rawScore, SK_SRLevel.strength

  SYSTEM 2: TradeConfidenceScore (ConfidenceScorer.mqh / SignalGenerator.mqh)
  ─────────────────────────────────────────────────────────────────────────────
    Purpose: Rate whether a SPECIFIC TRADE SETUP should be taken
    Range:   0–100 points (6-factor weighted sum)
    Used by: SignalGenerator before any order placement
    Output:  SK_ConfidenceResult struct → AdjustedConfidence

  These are DISTINCT systems. Do NOT conflate them.

9.2 S/R LEVEL QUALITY SCORING — CODE-AUTHORITATIVE (LevelDetector.mqh)
═════════════════════════════════════════════════════════════════════════

  Factor-by-factor breakdown (code constants confirmed Batch 1):

  ┌────┬───────────────────┬───────────────────────────────────────────────────────────────┐
  │ F# │ Factor Name       │ Scoring Rules                                                 │
  ├────┼───────────────────┼───────────────────────────────────────────────────────────────┤
  │ F1 │ Touch Count       │ LD_SCORE_TOUCH_MAX = 25 pts                                   │
  │    │ (Level Quality)   │ 1 touch = 5 pts | 2 = 10 | 3 = 15 | 4 = 20 | 5+ = 25        │
  │    │                   │ Max: 25 pts                                                    │
  ├────┼───────────────────┼───────────────────────────────────────────────────────────────┤
  │ F2 │ MTF Alignment     │ LD_SCORE_MTF_MAX = 20 pts                                     │
  │    │ (Multi-Timeframe) │ 1 TF confirms = 5 | 2 TF = 10 | 3 TF = 15 | 4 TF = 18 | 5=20│
  │    │                   │ TF weights: M15(+10), M30(+10), H1(+10), H4(+15), D1(+15)   │
  │    │                   │ Max: 20 pts                                                    │
  ├────┼───────────────────┼───────────────────────────────────────────────────────────────┤
  │ F3 │ Level Age         │ LD_SCORE_AGE_MAX = 15 pts                                     │
  │    │ (Recency)         │ < 1 day old = 5 pts (very fresh — not yet tested much)        │
  │    │                   │ 1–7 days = 10 pts (recent, well-tested)                       │
  │    │                   │ 7–30 days = 15 pts (PEAK: well-established)                   │
  │    │                   │ 30–48 days = 12 pts (slight decay but still strong)            │
  │    │                   │ > 48 days = 8 pts (time-decay, NOT zero — old levels valid)   │
  │    │                   │ Max: 15 pts                                                    │
  ├────┼───────────────────┼───────────────────────────────────────────────────────────────┤
  │ F4 │ Price Distance    │ LD_SCORE_DISTANCE_MAX = 15 pts                                │
  │    │ (From Current)    │ ≤ 10 pips from current price = 15 pts (very close)            │
  │    │                   │ ≤ 20 pips = 12 pts | ≤ 30 pips = 8 pts                        │
  │    │                   │ ≤ 50 pips = 4 pts  | > 50 pips = 0 pts (too far)             │
  │    │                   │ Max: 15 pts                                                    │
  ├────┼───────────────────┼───────────────────────────────────────────────────────────────┤
  │ F5 │ Pattern at Level  │ LD_SCORE_PATTERN_MAX = 15 pts                                 │
  │    │ (Candlestick)     │ Strong single (Hammer/Shooting Star): 15 pts                  │
  │    │                   │ Strong double (Engulfing): 10 pts                              │
  │    │                   │ Doji/weak pattern: 5 pts                                       │
  │    │                   │ No pattern detected: 0 pts                                     │
  │    │                   │ Max: 15 pts                                                    │
  ├────┼───────────────────┼───────────────────────────────────────────────────────────────┤
  │ F6 │ Volume            │ LD_SCORE_VOLUME_MAX = 10 pts                                   │
  │    │ (Confirmation)    │ >= VolumeThresholdPercent% (default 150%) = 10 pts (full)     │
  │    │                   │ >= 120% = 6 pts | < 120% = 0 pts                               │
  │    │                   │ Max: 10 pts                                                    │
  ├────┼───────────────────┼───────────────────────────────────────────────────────────────┤
  │    │ TOTAL             │ MAX POSSIBLE = 100 pts                                         │
  └────┴───────────────────┴───────────────────────────────────────────────────────────────┘

  Minimum quality gates:
    Monitoring threshold: rawScore >= 40 (below = candidate, not active)
    Trading threshold:    tradeable only if AdjustedConfidence >= MinConfidenceThreshold

9.3 LEVEL CLUSTER MERGE ALGORITHM
═══════════════════════════════════

  LD_CLUSTER_PIPS = 20 pips (proximity radius)

  When two levels are within 20 pips of each other:
    → They merge into one consolidated level
    Merged price: weighted average by touch count:
      price = (price1 × count1 + price2 × count2) / (count1 + count2)
    Merged TF bitmap: OR of both bitmaps (union)
    Merged touch count: count1 + count2

  LD_MAX_RAW_LEVELS = 100 (max levels before merge is forced)
  LD_MAX_SR_LEVELS  = 50  (max levels in active registry)
  LD_MAX_SWING_BARS = 500 (bars scanned for swing high/low)

9.4 TRADE CONFIDENCE SCORE — 6 FACTORS (ConfidenceScorer.mqh)
═══════════════════════════════════════════════════════════════

  Result struct (SK_ConfidenceResult):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  struct SK_ConfidenceResult {                                       │
  │     double totalScore; // 0–100 final                              │
  │     double f1_touch;   // F1 contribution                          │
  │     double f2_mtf;     // F2 contribution                          │
  │     double f3_age;     // F3 contribution                          │
  │     double f4_distance;// F4 contribution                          │
  │     double f5_pattern; // F5 contribution                          │
  │     double f6_volume;  // F6 contribution                          │
  │  };                                                                 │
  └─────────────────────────────────────────────────────────────────────┘

  Trade Decision Thresholds (code-confirmed):
    >= 75 pts: EXECUTE — high confidence (most reliable setups)
    60–74 pts: EXECUTE — acceptable confidence
    50–59 pts: HOLD   — wait for additional confirmation
    <  50 pts: REJECT — do not trade this setup

9.5 MULTI-TF WEIGHTING (Foundation + R&D Part 03)
═══════════════════════════════════════════════════

  TF weights in overall confluence scoring (R&D Part 03 authoritative):
    M15: 20% weight
    H1:  30% weight  (primary timeframe)
    H4:  35% weight  (highest — most reliable swing levels)
    D1:  15% weight

  Multi-TF Confluence Example (EURUSD level 1.1150 appearing on all TFs):
    M15: Level score 72 × 0.20 = 14.4 pts
    H1:  Level score 88 × 0.30 = 26.4 pts
    H4:  Level score 95 × 0.35 = 33.25 pts
    D1:  Level score 98 × 0.15 = 14.7 pts
    Total: 88.75/100 → Very high confluence

9.6 CONFIDENCE-BASED LOT SIZE IMPACT (Backtested Data)
═══════════════════════════════════════════════════════

  From R&D Part 03 — 6 months, 250 setups:
  ┌────────────┬──────────┬──────────┬──────────┬──────────┬──────────┐
  │ Threshold  │ Trades   │ Win Rate │ Net Profit│ Max DD   │ PF       │
  ├────────────┼──────────┼──────────┼──────────┼──────────┼──────────┤
  │ 50%        │   247    │  54.2%   │ +$1,247  │  18.5%   │  1.15    │
  │ 70% (DEF)  │   142    │  68.3%   │ +$2,856  │   8.2%   │  2.18 ✅│
  │ 85%        │    48    │  81.3%   │ +$1,623  │   3.1%   │  3.45    │
  └────────────┴──────────┴──────────┴──────────┴──────────┴──────────┘
  Default 70% is optimal balance: highest net profit + acceptable DD.

9.7 EXTENDED CONFIDENCE WITH ML AND AI
═══════════════════════════════════════

  Final formula:
    AdjustedConfidence = BaseConfidence + MLScore + ExternalAPIScore
    AdjustedConfidence clamped to [0, 100]
    Trade executes if: AdjustedConfidence >= MinConfidenceThreshold (default 70)

  MLScore range:           −30 to +30
  ExternalAPIScore range:  −20 to +20
  Combined max:            BaseConfidence + 50 (still capped at 100)

9.8 CONFLUENCE ZONE BONUS SCORING
═══════════════════════════════════

  When 3+ signals align at same S/R level simultaneously:
  ┌──────────────────────────────────────────────────────────────────────┐
  │  Item 1: Candlestick pattern at level — MANDATORY                   │
  │  Item 2: Volume spike > 150% — MANDATORY                            │
  │  Item 3: EMA alignment (H1 + H4 same direction)                     │
  │  Item 4: Round number proximity (within 5 pips)                     │
  │  Item 5: Fibonacci level proximity (within 10 pips)                 │
  │  Item 6: Pivot point proximity (PP, S1/R1, S2/R2, etc.)            │
  │  Item 7: Trendline touch at level                                   │
  │                                                                      │
  │  3–4 = MODERATE → +5 bonus pts to AdjustedConfidence               │
  │  5–6 = HIGH     → +10 bonus pts                                     │
  │  7   = MAXIMUM  → +10 bonus pts (same cap)                          │
  └──────────────────────────────────────────────────────────────────────┘

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 10 — PATTERN RECOGNITION (40 PATTERNS — COMPLETE)      ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

10.1 COMPLETE PATTERN LIBRARY (Response 2 + Foundation 08A — Authoritative)
═══════════════════════════════════════════════════════════════════════════

  BULLISH CANDLESTICK PATTERNS (11):
    01. Hammer
    02. Inverted Hammer
    03. Bullish Engulfing
    04. Bullish Harami
    05. Piercing Line
    06. Morning Star (triple candle)
    07. Three White Soldiers (triple candle)
    08. Three Inside Up (triple candle)
    09. Tweezer Bottom
    10. Bullish Marubozu
    11. Dragonfly Doji

  BEARISH CANDLESTICK PATTERNS (11):
    12. Shooting Star
    13. Hanging Man
    14. Bearish Engulfing
    15. Bearish Harami
    16. Dark Cloud Cover
    17. Evening Star (triple candle)
    18. Three Black Crows (triple candle)
    19. Three Inside Down (triple candle)
    20. Tweezer Top
    21. Bearish Marubozu
    22. Gravestone Doji

  NEUTRAL CANDLESTICK PATTERNS (4):
    23. Standard Doji
    24. Long-Legged Doji
    25. Spinning Top
    26. High Wave

  Total candlestick: 11 + 11 + 4 = 26 (AUTH-06 confirmed ✅)

  REVERSAL CHART PATTERNS (8):
    27. Head and Shoulders
    28. Inverse Head & Shoulders
    29. Double Top
    30. Double Bottom
    31. Triple Top
    32. Triple Bottom
    33. Rounding Top
    34. Rounding Bottom

  CONTINUATION CHART PATTERNS (6):
    35. Ascending Triangle
    36. Descending Triangle
    37. Symmetrical Triangle
    38. Rising Wedge (Bull Flag context)
    39. Falling Wedge (Bear Flag context)
    40. Flag and Pennant (combined)

  Total chart: 8 + 6 = 14 (AUTH-07 confirmed ✅)
  GRAND TOTAL: 26 + 14 = 40 patterns ✅

10.2 PATTERN CONFIDENCE SUB-SCORING (4-Factor System)
═══════════════════════════════════════════════════════

  From prepare_strategic_plan.md (Section A.8) and Response 2:

  ┌─────────────────────────────────────┬──────────────────────────────┐
  │ Factor                              │ Weight                       │
  ├─────────────────────────────────────┼──────────────────────────────┤
  │ Pattern quality/completion          │ 30%                          │
  │ Volume confirmation at pattern      │ 25%                          │
  │ Location relative to S/R level      │ 25%                          │
  │ Preceding trend strength            │ 20%                          │
  └─────────────────────────────────────┴──────────────────────────────┘

  Display confidence: raw_score × 0.93 (conservative display factor)
  Example: 93 raw → shown as 87% (from E5-042 template)

  Decision thresholds:
    >= 70%: Immediate action trigger (fire signal)
    50–69%: Require additional confirmation (volume or EMA)
    <  50%: Ignore completely (not reliable enough)

10.3 PATTERN INTEGRATION RULES
═══════════════════════════════

  Pattern at S/R level: boosts TradeConfidenceScore by 30–50%
  Bearish Engulfing at open long positions: trigger breakeven evaluation
  Head & Shoulders completion: INVALIDATE the S/R level used as neckline
  Marubozu candle (body > 80% of range): confirms breakout direction
  Strong reversal pattern (> 75% confidence) with open positions: early BE or partial close

10.4 HEAD & SHOULDERS — COMPLETE WORKING EXAMPLE
══════════════════════════════════════════════════

  From Template E5-042 worked example (authoritative):

  EURUSD H4 Head & Shoulders Detection:
    Left shoulder:  Peak at 1.1145 (lower)
    Head:           Peak at 1.1198 (MUST be highest point)
    Right shoulder: Peak at 1.1152 (symmetric = 87% symmetry)
    Neckline:       Connecting lows between formations
    Pattern confidence: 87/100

  Confirmation: Neckline break + candle close below neckline
  Measured target: Neckline − (Head − Neckline) = 1.1080 − 118 pips = 1.0962
  Invalidation: Right shoulder rises above head price (1.1198)

  Level interaction: Neckline acts as new S/R level after confirmation

10.5 CHART PATTERN BREAKOUT GATE — VOLUME REQUIREMENT
═══════════════════════════════════════════════════════

  From Section 10.1 analysis (Volume Break Predictor Rule):
    IF breakoutCandleVolume < 120% of 50-bar average:
      → Classify as "false breakout candidate"
      → DO NOT place Buy Stop or Sell Stop Tree
      → Log: "Tree placement skipped: volume insufficient"
    IF breakoutCandleVolume >= 150%:
      → Confirmed breakout → proceed with tree placement

  Historical validation: Both historical resistance breaks in Section 10.1
  analysis had volume < 100% average. Both reversed. Volume is critical gate.

10.6 BREAK CONFIRMATION — ALL 6 REQUIRED (E5-041 Template)
════════════════════════════════════════════════════════════

  A valid level break requires ALL 6 criteria simultaneously:
    1. Price CLOSED beyond level (not just wicked through) ✓
    2. Break size > 30 pips ✓
    3. Strong candle body > 70% of candle range ✓
    4. Volume spike > 200% of 50-bar average ✓
    5. Price stable for 10+ minutes (no immediate reversal) ✓
    6. Multiple timeframe confirmation (at least 2 higher TFs) ✓

  If any criterion fails → classify as PIERCE (not BREAK) → level remains valid

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 11 — AUTO MODE: LEVEL DETECTION ENGINE                  ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

11.1 MULTI-TIMEFRAME SCANNING PARAMETERS
══════════════════════════════════════════

  ┌─────────────┬────────────┬──────────────────────────────┬──────────────┐
  │ Timeframe   │ Bars       │ Approx History               │ Confluence   │
  ├─────────────┼────────────┼──────────────────────────────┼──────────────┤
  │ M15         │ 500 bars   │ ~5.2 trading days            │ +10 pts      │
  │ M30         │ 400 bars   │ ~8.3 trading days            │ +10 pts      │
  │ H1 (Primary)│ 300 bars   │ ~12.5 trading days           │ +10 pts      │
  │ H4          │ 200 bars   │ ~33 trading days             │ +15 pts      │
  │ D1          │ 100 bars   │ ~5 months                    │ +15 pts      │
  └─────────────┴────────────┴──────────────────────────────┴──────────────┘

  LD_MAX_SWING_BARS = 500 (max bars scanned for swing detection)
  Swing identification: significant highs/lows in each TF window

11.2 LEVEL REFRESH TRIGGERS (Any one is sufficient)
═════════════════════════════════════════════════════

  Time-based:      Every 60 minutes (UpdateFrequencyMinutes = 60)
                   NOTE: Original spec said 4 hours. Updated_Strategic_Plan.txt
                   corrected to 1 hour. 1 hour is authoritative.

  Volatility spike: Single candle > 1.5 × ATR(14) current
  Volume spike:    > 200% of 20-bar average (major liquidity event)
  Price break:     Cleanly breaks through current S/R band
  Manual command:  /force_update Telegram command or dashboard REFRESH button

11.3 LEVEL INVALIDATION — BOTH RULES APPLY (CONFLICT-06 Resolution)
══════════════════════════════════════════════════════════════════════

  RULE 1 — Immediate Invalidation (single strong event):
    Conditions (ALL must be met simultaneously):
      a. Price closes > 15 pips beyond the level
      b. Close candle body > 70% of total candle range
      c. Volume >= 150% of 50-bar average
    Action: Immediate permanent removal from registry + hedge evaluation

  RULE 2 — Incremental Invalidation (3-breach accumulation):
    LD_INVALIDATION_BREACHES = 3 (consecutive without meaningful bounce)
    Counter resets: if price returns inside level range between breaches
    On 3rd breach: permanent removal from registry

  BOTH rules run simultaneously. Whichever triggers first removes the level.

  Level Weakening (reduces confidence without removal):
    - Confidence drop > 10 pts from last period
    - Time since last test > 48 hours (time decay: −20% confidence)
    - Higher-TF breakdown: H4/D1 break immediately weakens lower-TF versions

11.4 LEVEL ROLE REVERSAL (Support ↔ Resistance)
══════════════════════════════════════════════════

  From E5-041 template:
    When SUPPORT breaks cleanly:
      Old support price becomes RESISTANCE
      Price approaching from below → expect rejection (SELL opportunity)
    When RESISTANCE breaks cleanly:
      Old resistance price becomes SUPPORT
      Price approaching from above → expect bounce (BUY opportunity)

  Template T28 (E4-032): Explains role reversal to user when /setresistance
  is set to a price that was previously support (or vice versa).

11.5 5-LEVEL TRENDLINE DETECTION ALGORITHM
════════════════════════════════════════════

  From Foundation Part 07B (Template 10.8) — Authoritative Algorithm:

  LEVEL 1 (20-bar) — Intraday Trendlines:
    Lookback: 20 bars
    Uniqueness criteria: Two trendlines are DUPLICATE if:
      → Both pass through same 2+ swing points AND
      → Current prices at bar 1 within 3 pips of each other
    Action: Keep higher-scoring, discard duplicate
    Recency bonus: 5 pts for each swing point within last 10 bars

  LEVEL 2 (30-bar) — Short-Term Trendlines:
    Lookback: 30 bars
    Recency bonus: 5 pts per touch at swing point index <= 10

  LEVEL 3 (50-bar) — Tertiary Trendlines:
    Lookback: 50 bars
    Volume confirmation bonus: +10 pts if avg_volume > 120% overall avg

  LEVEL 4 (70-bar) — Secondary Trendlines:
    Lookback: 70 bars
    Volume confirmation bonus: +10 pts if avg_volume > 120% at touch bars

  LEVEL 5 (100-bar) — Primary Trendlines (Maximum Scoring):
    Lookback: 100 bars
    Maximum theoretical score = 375 pts:
      BaseScore:          100 pts
      TouchBonus:         (Touches − 4) × 25 pts per additional touch
      RecencyBonus:       30 pts (if most recent touch ≤ last 15 bars)
      VolumeBonus:        15 pts (if avg volume at touches > 130%)
      TimeSpanBonus:      20 pts (if touches span > 70% of 100-bar period)
      ConfluenceBonus:    25 pts (if aligns with 70-bar line within 10 pips)
      HistoricalBonus:    20 pts (if this line existed in previous cycles)
      PsychologicalBonus: 15 pts (if near .00/.20/.50/.80 price levels)
      Total:              375 pts maximum

  Priority Score Caps per Level:
    Level 1 (100-bar): Max = 375 pts  (highest authority)
    Level 2 ( 70-bar): Max = 250 pts
    Level 3 ( 50-bar): Max = 150 pts
    Level 4 ( 30-bar): Max = 100 pts (estimated)
    Level 5 ( 20-bar): Max =  75 pts (estimated)

  Parallel Execution Controller — Deduplication:
    RemoveDuplicates(Trendlines[], tolerance = 8 pips):
      Compare current price of each trendline pair at CurrentBarIndex
      If within 8 pips → keep higher-scoring one
      Return: deduplicated, sorted by score

  Final Output:
    TOP 5 resistance trendlines + TOP 5 support trendlines
    Taken from ALL 5 lookback periods combined (not 3 per lookback)
    Sorted by priority score (highest first)

  Trendline touch confluence:
    Trendline touch at S/R level: +1 to confluence score

11.6 EMA SYSTEM (4 EMAs, 3 Cross Types)
════════════════════════════════════════

  EMAs: 9-period, 34-period, 50-period, 200-period

  Calculation timeframe: ALWAYS H1 regardless of chart timeframe
  (SignalGenerator.mqh confirmed — iMA handles on H1 period)

  Cross types:
    Fast cross:   EMA 9  × EMA 34  → primary entry signal
    Medium cross: EMA 34 × EMA 50  → trend confirmation
    Slow cross:   EMA 50 × EMA 200 → major trend (golden/death cross)

  Perfect bull alignment: EMA 9 > EMA 34 > EMA 50 > EMA 200
  Perfect bear alignment: EMA 9 < EMA 34 < EMA 50 < EMA 200

  Directional filter (strict):
    ONLY trade BUY when price > EMA 200 H1
    ONLY trade SELL when price < EMA 200 H1
    Counter-trend trades (vs EMA200): lot × 0.80 reduction

  TrendBooster activation (all 3 must be true):
    EMA 9 > EMA 34 on H1 AND H4 AND D1 (all aligned same direction)
    Trade direction MATCHES EMA alignment
    EnableTrendBooster = true (B2)
    Effect: finalLots = baseLot × TrendBoosterMultiplier (default 1.25)

  Trend Strength Formula (Response 2 unique):
    Trend Strength = (EMA9_position × 0.3) + (EMA34_position × 0.3)
                   + (Price_momentum × 0.2) + (Volume_confirmation × 0.2)

    Overall Bias = M15×0.10 + M30×0.15 + H1×0.25 + H4×0.30 + D1×0.20

11.7 FIBONACCI SYSTEM (5 Levels)
══════════════════════════════════

  Levels: 23.6%, 38.2%, 50.0%, 61.8%, 78.6%
  Auto-applied on recent significant swing moves
  Proximity to any Fibonacci level: +1 confluence score point
  Original spec: only 38.2%, 50%, 61.8% (3 levels)
  Updated_Strategic_Plan.txt adds 23.6% and 78.6% → 5 levels (authoritative)

11.8 PIVOT POINT SYSTEMS (3 Types — Template 10.9)
════════════════════════════════════════════════════

  Classical Pivot System:
    PP = (High + Low + Close) / 3
    R1 = 2 × PP − Low  |  S1 = 2 × PP − High
    R2 = PP + (R1 − S1) |  S2 = PP − (R1 − S1)
    R3 = High + 2×(PP − Low) | S3 = Low − 2×(High − PP)

  Fibonacci Pivot System:
    R1 = PP + (High − Low) × 0.382
    R2 = PP + (High − Low) × 0.618
    R3 = PP + (High − Low) × 1.000
    (S1/S2/S3 mirrors)

  Camarilla Pivot System:
    H4 = Close + (High − Low) × 1.1/2
    H3 = Close + (High − Low) × 1.1/4
    H2 = Close + (High − Low) × 1.1/6
    H1 = Close + (High − Low) × 1.1/12
    (L1/L2/L3/L4 mirrors)

  Proximity clustering: 15–20 pip tolerance for merging pivot with S/R level
  When pivot falls within clustering radius of S/R level → adds to confluence score

11.9 SESSION DEFINITIONS (Core.mqh — Code-Exact UTC Hours)
════════════════════════════════════════════════════════════

  ┌─────────────────────┬─────────────────────┬────────────────────────────┐
  │ Session             │ UTC Hours           │ Characteristics            │
  ├─────────────────────┼─────────────────────┼────────────────────────────┤
  │ SESSION_ASIAN       │ 00:00 – 09:00       │ Low liquidity, wide spread │
  │ SESSION_LONDON      │ 08:00 – 17:00       │ High liquidity, best conds │
  │ SESSION_NEW_YORK    │ 13:00 – 22:00       │ High liquidity             │
  │ SESSION_OVERLAP     │ 13:00 – 17:00       │ London+NY — HIGHEST liquid │
  │ SESSION_DEAD        │ 22:00 – 00:00       │ Very low liquidity, avoid  │
  └─────────────────────┴─────────────────────┴────────────────────────────┘

  Session performance (from Section 10.1 historical data):
    London Open (08:00-10:00): 91.7% bounce success rate for BUY entries
    NY Session (13:00-17:00):  100% rejection rate for resistance SELL (example)
    Asian Session:             Lower — default reason for confidence reduction

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 12 — SAFETY & PROTECTION SYSTEMS (COMPLETE)            ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

12.1 9-GATE ENTRY SAFETY CHECK (EntryEngine.mqh — Production Code)
════════════════════════════════════════════════════════════════════

  EE_SafetyGateCheck() runs before EVERY order placement. ALL 9 must pass.

  ┌──────┬────────────────────────────────────────────────────────────────┐
  │ Gate │ Condition                                                      │
  ├──────┼────────────────────────────────────────────────────────────────┤
  │  1   │ g_EmergencyMode = true OR g_State = S8_EMERGENCY → BLOCK      │
  │  2   │ Daily loss limit (USD or %) breached → BLOCK                  │
  │  3   │ Loss streak pause active (g_LossStreakPaused = true) → BLOCK   │
  │  4   │ g_FCTier >= FC_FREEZE (MarginLevel < 300%) → BLOCK            │
  │  5   │ gridLevel > g_P_MaxGridLevels → BLOCK                         │
  │  6   │ MaxDrawdownPercent breached → BLOCK                           │
  │  7   │ currentSpread in pips > g_P_MaxSpread → BLOCK                 │
  │  8   │ lot < broker_min_lot OR lot > MaxLotSize → BLOCK              │
  │  9   │ gridLevel >= 9 AND EnableHighRiskGridMode = false → BLOCK     │
  │      │ gridLevel >= 9 AND MarginLevel < 300% → BLOCK                 │
  └──────┴────────────────────────────────────────────────────────────────┘

12.2 8-PRIORITY SAFEGUARD LADDER (NEW — Perplexity Part7)
══════════════════════════════════════════════════════════

  This extends the A3-032 Force Close Prevention with a comprehensive
  8-level priority system for ALL safety conditions.

  PRIORITY 1 — HARD STOP (absolute, overrides everything)
  ─────────────────────────────────────────────────────────
    Triggers: /closeall Telegram, margin call warning, Equity L4 (7.5% DD)
    Action:   Close ALL positions, cancel ALL pending, EmergencyLock = true
    Override: Cannot be overridden by ANY other system
    Resume:   Manual /restart command ONLY
    State:    S8_EMERGENCY (permanent until manual restart)

  PRIORITY 2 — DAILY LOSS CIRCUIT BREAKER
  ──────────────────────────────────────────
    Trigger: totalDailyLoss >= MaxDailyLossPercent (default 5% of balance)
    Overrides: Adaptive lot boosts, regime expansion, streak booster — all suspended
    Action:   Block ALL new entries for rest of calendar day
    Note:     Does NOT close existing positions (positions stay, managed normally)
    Resume:   Automatic at DayResetHour (next calendar day), if AutoResumeDailyReset=true

  PRIORITY 3 — EQUITY PROTECTION (4 Levels)
  ────────────────────────────────────────────
    L1 (1.5% DD): Log only + dashboard amber warning — NO trading change
    L2 (3.0% DD): Block new GRID EXPANSION — L1 entries still allowed
    L3 (5.0% DD): Block ALL new entries + close marginal positions + Telegram CRITICAL
    L4 (7.5% DD): → Escalates to PRIORITY 1 (Hard Stop / Emergency)
    Resume:       Automatic when equity recovers above level threshold

  PRIORITY 4 — NEWS BLOCK
  ─────────────────────────
    Trigger: within NewsBlockMinBefore/After minutes of HIGH-impact event
    Action:  Block all new entries; cancel ALL pending tree orders
    Note:    Existing open positions: NOT affected (TPs/BEs still active)
    Resume:  Automatic when post-event window expires

  PRIORITY 5 — SPREAD GUARD
  ───────────────────────────
    Trigger: currentSpread >= MaxSpread × 2 (extreme spread = double limit)
    Action:  Block all new entries; widen existing TPs by spread amount
    Resume:  Automatic after 3 consecutive ticks with spread ≤ MaxSpread
             (3-tick confirmation prevents false resume during sustained spikes)

  PRIORITY 6 — LOSS STREAK PAUSE (G3.02)
  ─────────────────────────────────────────
    Trigger: g_ConsecLosses >= 5 consecutive losses
    Action:  Pause all new entries for 3600 seconds (1 hour) — CODE value
             Note: Specification says 1800s (30 min). Code wins: 3600s (1 hour).
    Resume:  Automatic after 3600s elapsed OR manual /resume command
    Daily reset at 00:00: clears streak counter and lifts any active pause

  PRIORITY 7 — SESSION FILTER (G3.09 — NEW)
  ────────────────────────────────────────────
    Tracks: wins, losses, netPnL per session (ASIA, LONDON, NEWYORK, OVERLAP)
    Block condition (ALL 3 must be true):
      session.losses >= SessionFilterMinTrades (default 5)
      AND session.netPnL < 0
      AND session.winRate < SessionFilterMinWinRate (default 40%)
    Action:  Block all new entries for duration of blocked session
    Resume:  Automatic at session boundary; /unsuppress {session} for manual
    Reset:   Daily at 00:00 server time (all session blocks cleared)

  PRIORITY 8 — STANDARD SAFETY CHECKS
  ──────────────────────────────────────
    Normal 9-gate processing: confidence threshold, lot size, grid level max
    These are the baseline checks — everything not covered by P1–P7

12.3 FORCE CLOSE PREVENTION / A3-032 (4-Tier State Machine)
════════════════════════════════════════════════════════════

  ┌──────────────────┬────────────────────────┬──────────────────────────────────────┐
  │ Tier             │ Trigger Condition       │ Action                               │
  ├──────────────────┼────────────────────────┼──────────────────────────────────────┤
  │ FC_WATCH         │ MarginLevel < 500%      │ Double monitoring frequency ONLY    │
  │                  │                         │ NO trading changes                   │
  ├──────────────────┼────────────────────────┼──────────────────────────────────────┤
  │ FC_FREEZE        │ MarginLevel < 300%      │ Block ALL new entries (Gate 4)       │
  │                  │ GE_MIN_MARGIN = 300%    │ Cancel ALL 4 pending tree types      │
  │                  │                         │ Existing positions: UNTOUCHED        │
  ├──────────────────┼────────────────────────┼──────────────────────────────────────┤
  │ FC_DERISK        │ MarginLevel < 200%      │ Close ONE worst-floating BUY pos     │
  │                  │ SS_DERISK_MARGIN = 200% │ Close ONE worst-floating SELL pos   │
  │                  │                         │ Max 2 closes per tick (1 per dir)   │
  │                  │                         │ Continues every tick while DERISK   │
  ├──────────────────┼────────────────────────┼──────────────────────────────────────┤
  │ FC_FORCE         │ MarginLevel < 120%      │ 30-second countdown timer starts    │
  │ (ALLOWED)        │ + DERISK active 30s+    │ Warning logged every 10s             │
  │                  │ + no improvement        │ At 30s: ForceCloseAll() executes     │
  │                  │                         │ + CancelAllPending() + S8_EMERGENCY  │
  └──────────────────┴────────────────────────┴──────────────────────────────────────┘

  CRITICAL RULE: DERISK → FORCE transition requires 30-second timer.
    SS_FC_FORCE_DELAY_SEC = 30 seconds (hard constant)
    Timer starts on FIRST tick where FC_FORCE condition is met
    NEVER evaluate FORCE conditions before 30 seconds have elapsed

  State upgrade (recovering margin):
    FORCE_ALLOWED → DERISK: When margin > 120% again
    DERISK → FREEZE: When margin > 200% again
    FREEZE → WATCH: When margin > 300% again
    WATCH → cleared: When margin > 500% again

  FC_FREEZE vs new entries:
    Blocking is done by EntryEngine Gate 4 — NOT by SafetySystems directly
    SafetySystems sets g_FCTier; EntryEngine reads it in every gate check

12.4 DAILY LOSS GUARD
═══════════════════════

  Calculation (tick-by-tick):
    totalDailyLoss = sum(realizedPnL today) + sum(floatingPnL all positions)
    BOTH realized AND floating counted together
    Checked on every tick

  Trigger:
    totalDailyLoss <= -DailyLossLimit (absolute $ amount, B3)
    OR
    totalDailyPnL% <= -DailyLossLimitPct (percentage of balance, B3)

  Action:
    Block ALL new entries
    Cancel ALL pending tree orders
    Existing positions: NOT force-closed (managed by BE/hedge normally)
    Sets g_DailyLimitHit = true

  Reset:
    Automatically at DayResetHour (server hour, B4) if AutoResumeDailyReset = true
    Manual: /resumetrading after next day

12.5 SPREAD MONITOR (3-Tick Confirmation)
═══════════════════════════════════════════

  Block condition: currentSpread > g_P_MaxSpread
  Block action:    g_SpreadBlocked = true → new entries blocked

  Resume requirement: 3 consecutive ticks with spread ≤ MaxSpread
    NOT just 1 tick — prevents false resume during sustained spike
    Counter g_SpreadNormTicks tracks consecutive normal-spread ticks

  TP adjustment during elevated spread:
    Add spread pips to TP for positions that were open during spike
    Prevents premature TP execution on artificially narrow fill prices

  Spread categorization:
    Normal:  ≤ MaxSpread (1-5 pips typical for majors)
    Elevated: MaxSpread to MaxSpread × 1.5
    Extreme: > MaxSpread × 2 (triggers PRIORITY 5 hardblock)

  SpreadCategory enum (B3 convenience preset):
    SPREAD_MAJOR  → MaxSpread = 5 pips  (EUR/USD, GBP/USD typical)
    SPREAD_MINOR  → MaxSpread = 10 pips (AUD/JPY, NZD/USD typical)
    SPREAD_EXOTIC → MaxSpread = 40 pips (exotic pairs)
    SPREAD_CUSTOM → MaxSpread = user-defined (0–50 pips)

12.6 CIRCUIT BREAKER (E026) — 5 TRIGGERS
══════════════════════════════════════════

  5 trigger conditions (any single one sufficient):
    T1: MaxDrawdownPercent breach (current equity vs peak equity)
    T2: DailyLossLimit breach (today's realized P&L)
    T3: g_ConsecLosses >= 5 (sets PRIORITY 6 pause; 10 may escalate to CB)
    T4: MarginLevel < SS_CB_MARGIN_COLLAPSE = 50.0% (extreme emergency)
    T5: Manual trigger (/emergency_stop Telegram OR dashboard button)

  IMPORTANT: T3 at 5 losses = 30-min pause (PRIORITY 6). The CIRCUIT BREAKER
  T3 trigger requires a HIGHER threshold — developer must confirm code value.
  Some code paths use 10 consecutive losses for CB T3. Grep code before implementing.

  Default behavior:
    g_SS_CB_KeepOpen = true → positions STAY OPEN when CB fires
    New entries blocked. Existing positions managed normally (TP/BE still active).

  Resume code:
    SS_CB_CODE_LEN = 6 characters (alphanumeric, no ambiguous 0/O/1/I)
    Code generated fresh each CB activation (pseudo-random)
    Sent via Telegram T26 template

  CB state persistence:
    Saved to: SK_STOP_BOT\circuit_breaker.json
    Fields: activated (bool), resumeCode (string), activationTime (datetime)
    Survives EA restart — CB remains active until proper resume command

12.7 MARGIN LEVEL MONITORING (Dashboard Critical Alerts)
══════════════════════════════════════════════════════════

  Margin level thresholds and dashboard colors:
    > 500%:  ✅ (green) — Safe, FC_WATCH not active
    200–500%: ⚠️ (yellow) — FC_WATCH active, monitor closely
    120–200%: 🚨 (red) — FC_FREEZE or FC_DERISK territory
    < 120%:  💀 (red flashing) — FC_FORCE countdown may start

  Panel 3 margin < 150%:
    Red flashing border (1-second intervals)
    Alert sound plays
    Telegram emergency template E1-002 sent
    Voice: "Warning: Margin level critical"

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 13 — ADAPTIVE LEARNING ENGINE (G3.01–G3.09 COMPLETE)   ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

13.1 MODULE CONSTANTS (AdaptiveLearning.mqh — All Code-Verified)
══════════════════════════════════════════════════════════════════

  AL_TRADE_HIST_MAX    = 200      Ring buffer: last 200 closed trades
  AL_OBS_DAYS          = 7        Observation window after each change
  AL_MIN_TRADES_SHARPE = 5        Min trades before Sharpe ratio is meaningful
  AL_SHARPE_MIN        = 0.80     Sharpe threshold required for lot scale-up
  AL_FBR_WINDOW_SEC    = 7200     2-hour window for false breakout detection
  AL_FBR_ADV_PIPS      = 10       Pips adverse within 2h = false breakout
  AL_CONF_FLOOR        = 60       Absolute minimum confidence threshold
  AL_CONF_CEIL         = 90       Absolute maximum confidence threshold
  AL_MAX_LOT_DRIFT     = 2.0      Max lot multiplier from baseline (2× cap)
  AL_MIN_LOT_DRIFT     = 0.5      Min lot multiplier from baseline (0.5× floor)

13.2 STATE FILE NAMING AND ISOLATION
═════════════════════════════════════

  Per-symbol files:
    Default: adaptive_state_{SYMBOL}.json
    EURUSD:  adaptive_state_EURUSD.json
    XAUUSD:  adaptive_state_XAUUSD.json
    Suffix stripping: "XAUUSD." → "XAUUSD_" (dots/hyphens → underscores)

  Global shared mode:
    If AdaptiveGlobalOverride = true: adaptive_state_GLOBAL.json
    Shares one adaptive state across ALL symbols

  Persistence folder: MQL5/Files/SK_STOP_BOT/

13.3 STATE FILE JSON SCHEMA (Complete All Fields)
══════════════════════════════════════════════════

  {
    "symbol": "EURUSD",
    "stateMachineState": "ADP_LEARNING",
    "currentLotSize": 0.050,
    "currentGridSpacing": 10,
    "currentTakeProfit": 10,
    "currentConfidence": 70,
    "baselineLotSize": 0.050,         // Original value — rollback target
    "baselineGridSpacing": 10,        // Original value
    "baselineTakeProfit": 10,         // Original value
    "baselineConfidence": 70,         // Original value
    "weeklyAdaptiveGridBase": 10,     // PF-based adjustment this week
    "effectiveGridSpacing": 10,       // Final effective spacing
    "adaptiveCooldownDaysTP": 0,      // G3.04 cooldown counter
    "lastCycleWinRate": 0.0,
    "lastReviewTime": 1737417600,
    "obsEndTime": 1738022400,         // Safeguard-01 window end
    "snapshot": {
      "snapshotTime": 1737417600,
      "preLotSize": 0.050,
      "preGrid": 10,
      "preTP": 10,
      "preConf": 70,
      "preWinRate": 72.5,
      "prePF": 1.85,
      "preTrades": 18,
      "reason": "G3.04 TP expansion: avgWinPips > TP * 1.5"
    }
  }

13.4 PERFORMANCE METRIC CALCULATIONS (All Formulas)
═════════════════════════════════════════════════════

  Win Rate:
    winRate = count(isWin=true) / count(all trades in window) × 100%
    Minimum required: AdaptiveMinTrades (default 10) trades

  Profit Factor:
    grossWins   = sum of all positive netPnL values in window
    grossLosses = sum of abs(all negative netPnL values)
    PF = grossWins / grossLosses
    If no losses: PF = 9.99 (cap). If no wins/trades: PF = 1.0 (neutral)

  Annualised Sharpe Ratio:
    Sample: last 30 closed trades (or fewer if < 30 available)
    avgR   = mean(netPnL values)
    stdDev = sqrt(sum(squared deviations from mean) / count)
    Sharpe = (avgR / stdDev) × sqrt(252)    [annualised]
    If stdDev = 0: Sharpe = 0.0 (no variance = perfect OR flat)
    Valid only if: count >= AL_MIN_TRADES_SHARPE = 5

  False Breakout Rate (FBR):
    A trade is classified as "false breakout" if BOTH conditions true:
      Closed within AL_FBR_WINDOW_SEC (7200s = 2 hours) of opening
      AND moved adversely by > AL_FBR_ADV_PIPS (10 pips) before closing
    FBR = (false_breakout_count / total_trades) × 100%
    Used by G3.06 to adjust confidence threshold

  Average Win Pips:
    avgWinPips = sum(abs(pips)) for winning trades only / winning trade count
    Used by G3.04 to determine TP adjustment direction

13.5 G3.01 — PERFORMANCE-BASED PARAMETER ADJUSTMENT
═════════════════════════════════════════════════════

  Cycle: Every 60 minutes (AdaptiveCycleMinutes from B7-EXT)
         PLUS on each OnInit() (review on startup)
  Minimum trades: AdaptiveMinTrades (default 10) required before any adjustment

  Rule A1 — Win Rate → MinConfidenceThreshold:
    winRate < 65%  → MinConf += 3  (raise threshold → more selective)
    winRate > 82%  → MinConf -= 2  (lower threshold → allow more signals)

  Rule A2 — Profit Factor → Lot Size:
    PF < 1.2 → lots × 0.90  (reduce risk — losing conditions)
    PF > 2.0 → lots × 1.05  (increase risk — strong winning conditions)
    Gate for scale-up: winRate >= 80% AND Sharpe >= AL_SHARPE_MIN (0.80)

  Rule A3 — False Breakout Rate:
    FBR > 20% → MinConf += min(5, AL_CONF_CEIL − MinConf)  (tighten)
    signalCount < 5 AND MinConf > 60 AND winRate >= 65% → MinConf -= 2 (relax)

  Sharpe wiring (EXEC-10 fix required — Sharpe was never wired in Merged-04):
    ADD: adaptiveReview.weekSharpe = Perf_GetSharpeRatio();
    Location: End of G3.01 weekly review function

13.6 G3.02 — WIN/LOSS STREAK DETECTION
════════════════════════════════════════

  Win streak (consecutive wins):
    >= +5:  streakBooster = 1.25 (lot × 1.25)
    >= +10: streakBooster = 1.15 (reduce caution on long streak)

  Loss streak (consecutive losses):
    <= -3: lots × 0.85 + Telegram T30 warning ("LOSS STREAK PAUSE")
    <= -5: pause all new entries for 3600 seconds (1 hour — code-verified)

  Streak counting edge cases:
    Breakeven exit:  Neither win nor loss → streak counter unchanged
    Same direction:  Only trades in SAME direction counted for streak
    Streak counter:  In-memory ONLY (g_ConsecWins, g_ConsecLosses)
                     Resets to 0 on daily reset at 00:00

13.7 G3.03 — EQUITY CURVE RISK SCALING (R² Based)
═══════════════════════════════════════════════════

  Data: 7-day equity curve with daily snapshots
  Linear regression: slope calculated on daily equity points

  Annualised Sharpe:
    Sharpe = (avgDailyReturn / stdDev(dailyReturns)) × sqrt(252)

  Risk scaling rules:
    R² > 0.85 AND slope > 0: riskScale = 1.10 (smooth uptrend → +10% lot)
    R² > 0.80 AND slope < 0: riskScale = 0.80 (downtrend → -20% lot + alert)
    R² < 0.50 (erratic):     riskScale = 0.90 (chaotic curve → -10%)
    Otherwise:               riskScale = 1.00 (no change)

  Application: adjustedLots = baseLots × riskScale × streakBooster

13.8 G3.04 — ADAPTIVE TAKE PROFIT (Code-Exact)
════════════════════════════════════════════════

  (See Section 4.3.3 for full MQL5 code)

  Summary:
    avgWinPips > TP × 1.5 → TP += 2 (cap at TP_ADAPTIVE_MAX = 30)
    avgWinPips < TP × 0.7 → TP -= 1 (floor at TP_ADAPTIVE_MIN = 8)
    Cooldown: one full review cycle between any TP changes (prevents flip-flop)

13.9 G3.05 — ADAPTIVE GRID SPACING (Code-Exact)
════════════════════════════════════════════════

  Weekly PF-based component:
    PF < 1.2 → weeklyGridBase += 2  (widen grid — too many adjacent losses)
    PF > 2.5 → weeklyGridBase -= 1  (tighten — performing excellently)
    Bounds: [GRID_ADAPTIVE_MIN=5, GRID_ADAPTIVE_MAX=20]

  ATR component:
    atrSuggested = (iATR(_Symbol, PERIOD_CURRENT, 14, 0) / g_PipSize) × ATRGridFactor_Adaptive
    ATRGridFactor_Adaptive = 0.40 (B7-EXT — different from B2 ATRGridFactor=0.50!)

  Final effective grid spacing:
    effectiveGrid = max(GRID_ADAPTIVE_MIN, min(GRID_ADAPTIVE_MAX, max(weeklyGridBase, atrSuggested)))
    Stored in: adaptive_state.effectiveGridSpacing + written to g_P_GridSpacing

  Important: B2 ATRGridFactor (live grid trigger spacing) ≠ B7-EXT ATRGridFactor_Adaptive
  These are two different parameters for two completely different purposes.

13.10 G3.06 — ADAPTIVE CONFIDENCE THRESHOLD (Code-Exact)
══════════════════════════════════════════════════════════

  G3.06-A: FBR too high → raise confidence:
    if falseBreakoutRate > 20%:
      MinConf += min(5, AL_CONF_CEIL − MinConf)

  G3.06-B: Too few signals AND win rate decent → lower confidence:
    if signalCount < 5 AND MinConf > 60 AND lastCycleWinRate >= 65%:
      MinConf -= 2

  FBR definition:
    Trade closed within 2h (7200s) of opening AND moved adversely >10 pips
    = false breakout → counted in FBR numerator

13.11 G3.07 — MARKET REGIME DETECTION (NEW — Perplexity Part7)
═══════════════════════════════════════════════════════════════

  Regime Classification:
    BREAKOUT:   ATR_14 > ATR_50 × 1.40 AND rangeSize > ATR_50 × 2.0
    RANGING:    ATR_14 < ATR_50 × 0.70
    TRENDING:   Neither BREAKOUT nor RANGING (baseline)
    VOLATILE:   ATR_14 > ATR_14_avg × 1.5 (separate from BREAKOUT)

  Parameter adjustments per regime:
    BREAKOUT:  GridSpacing +5, TakeProfit +5, MinConf +5
    RANGING:   GridSpacing -2 (min 5), TakeProfit -2 (min 6)
    TRENDING:  No parameter changes (baseline is appropriate)

  Telegram notification: Only on REGIME CHANGE (not every cycle)
  Dashboard: Regime badge on Panel P5 and P10

  Cross-feature (C-09): If Regime widens TP AND EnableDynamicTP=true:
    BOTH applied additively: Final TP = dynamicTP + regimeAdj (cap 30 pips)

13.12 G3.08 — ADAPTIVE BREAKEVEN TRIGGER (NEW — Perplexity Part7)
═══════════════════════════════════════════════════════════════════

  Risk state determines BE trigger aggressiveness:

  Risk INCREASING (tighten — protect faster):
    Condition: dailyLossPct > 2.5% OR currentDrawdownPct > 4.0%
    Action:    BreakevenReversalPct = max(BRT - 10%, 30%)

  Risk DECLINING (relax — allow more room):
    Condition: dailyLossPct < 1.0% AND currentDrawdownPct < 2.0%
    Action:    BreakevenReversalPct = min(BRT + 5%, 50%)

  This modifies g_P_BreakevenReversalPct (the effective cache value).
  The input parameter BreakevenReversalPct (B8) remains unchanged.

13.13 G3.09 — ADAPTIVE SESSION FILTER (NEW — Perplexity Part7)
═══════════════════════════════════════════════════════════════

  Per-session tracking (4 sessions: ASIA, LONDON, NEWYORK, OVERLAP):
    Fields: name, wins, losses, netPnL

  Block condition (ALL 3 must be true):
    session.losses >= SessionFilterMinTrades (default 5)
    AND session.netPnL < 0
    AND session.wins / session.losses < SessionFilterMinWinRate / 100 (default 40%)

  Action: Block ALL new entries for entire session duration
  Resume: Automatic at session boundary
  Manual: /unsuppress {session_name} Telegram command

  Daily reset at 00:00:
    ALL session counters cleared (wins, losses, netPnL = 0)
    ALL session blocks lifted regardless of performance

13.14 ADAPTIVE SAFEGUARDS (6 Rules — ALL Mandatory)
════════════════════════════════════════════════════

  Safeguard 1 — Observation Window:
    7-day (AL_OBS_DAYS) mandatory wait after EACH adaptive parameter change
    No further changes during observation period (g_AdpState = ADP_MONITORING)

  Safeguard 2 — Pre-Change Snapshot:
    ALL 6 parameters saved to SK_AdaptiveSnapshot before any change:
    {preLotSize, preGridSpacing, preTakeProfit, preConfidence, preBreakeven, preRiskScale}
    7-cycle rolling buffer (g_AdpHistory[7]) preserves last 7 snapshots

  Safeguard 3 — Automatic Rollback:
    Triggers if EITHER condition met:
      WinRate dropped by RevertWinRateDropPct (8.0%) from snapshot.preWinRate
      OR PF dropped below snapshot.prePF × RevertPFDropRatio (0.85)
    Action: Restore all 6 parameters from snapshot
    State: ADP_RESET (then back to ADP_LEARNING)
    Telegram: T47 with direction = "ROLLBACK"

  Safeguard 4 — Cumulative Drift Limits:
    LotSize: cannot exceed 2× original baseline (AL_MAX_LOT_DRIFT = 2.0)
    LotSize: cannot fall below 0.5× baseline (AL_MIN_LOT_DRIFT = 0.5)
    GridSpacing: capped at [GRID_ADAPTIVE_MIN, min(baseline×2, GRID_ADAPTIVE_MAX)]
    Confidence: capped at [AL_CONF_FLOOR=60, AL_CONF_CEIL=90]
    Applied AFTER every adaptive change — hard enforcement

  Safeguard 5 — Per-Symbol State:
    Each symbol has its own adaptive state file (no cross-symbol contamination)
    AdaptiveGlobalOverride = false default
    Setting true shares one state for all symbols (not recommended)

  Safeguard 6 — State Machine Enforcement:
    ADP_LEARNING → ADP_ADAPTING → ADP_MONITORING → ADP_RESET
    Cannot skip states. Cannot go ADP_LEARNING → ADP_MONITORING directly.

  Parameters NEVER rolled back (safety parameters — permanent):
    DailyLossLimit, MaxDrawdownPercent, MaxSpread, MaxLotSize

13.15 DAILY RESET 12-STEP SEQUENCE (Perplexity Part7)
══════════════════════════════════════════════════════

  Executes at DayResetHour (default 00:00 server time):

  Step 01: Lock all new entry signals during reset window
  Step 02: Close any grid positions with profit < GridSpacing remaining
           (avoids paying rollover on near-TP positions)
  Step 03: Record end-of-day equity value for equity curve data
  Step 04: Reset DailyLossAccumulator = 0 (g_DailyClosedPnL = 0)
  Step 05: Reset DailyTradeCount = 0 (g_TotalTodayTrades = 0)
  Step 06: Update session peak equity baseline for next day calculation
  Step 07: Run G3.01 adaptive learning cycle (special post-day extra review)
  Step 08: Generate daily_summary.html report (ExportEngine)
  Step 09: Create daily ZIP bundle (ExportEngine — 30-bundle rolling max)
  Step 10: Send /daily_summary Telegram if SendExportsToTelegram = true
  Step 11: Unlock new entry signals (reset signal block)
  Step 12: Run G3.06 session performance evaluation → clear all session blocks

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 14 — COMPLETE PARAMETER REGISTRY (104 Inputs)          ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

14.1 CATEGORY OVERVIEW
═══════════════════════

  ┌──────┬──────────────────────────┬────────┬────────────────────────────┐
  │ Cat  │ Name                     │ Count  │ Notes                      │
  ├──────┼──────────────────────────┼────────┼────────────────────────────┤
  │ B1   │ Manual Mode              │   12   │ Core trading params        │
  │ B2   │ Auto Mode                │   18   │ AI detection params        │
  │ B3   │ Safety & Risk            │    6   │ + BrokerCommission B3-006  │
  │ B4   │ Global Configuration     │   12   │ + EnableExtremeRiskGrid    │
  │ B5   │ Notifications            │   14   │ + Email sub-params         │
  │ B6   │ News Filter              │    6   │ Calendar + blocking        │
  │ B7   │ Adaptive Learning        │    8   │ Includes SemiAutoMode      │
  │ B7EXT│ Adaptive Tuning Bounds   │    9   │ G3 boundary parameters     │
  │ B8   │ Protection & Recovery    │   13   │ Hedge + NL + BE params     │
  │ B9   │ Export & Reporting       │    6   │ CSV + HTML + ZIP           │
  ├──────┼──────────────────────────┼────────┼────────────────────────────┤
  │      │ TOTAL                    │  104   │ + 14 g_P_* cache vars      │
  └──────┴──────────────────────────┴────────┴────────────────────────────┘

14.2 B1 — MANUAL MODE PARAMETERS (12)
════════════════════════════════════════

  MQL5 code-exact declarations from Parameters.mqh:

  input double   ManualSupport             = 0.0;    // [0=auto] Support level
  input double   ManualResistance          = 0.0;    // [0=auto] Resistance level
  input int      BounceDistance            = 30;     // [5–100 pips] Rejection pips
  input int      GridSpacing               = 10;     // [5–50 pips] Grid step size
  input int      MaxGridLevels             = 8;      // [1–20] Max grid legs
  input int      TakeProfit                = 10;     // [5–100 pips] TP per leg
  input double   LotSize                   = 0.05;   // [0.01–10.0] Fixed lots
  input ENUM_SK_LOT_METHOD LotSizingMethod = LOT_FIXED; // Method enum
  input double   RiskPercentage            = 1.5;    // [0.5–2.5%] Risk per trade
  input double   BalanceMultiplier         = 0.025;  // [0.01–0.05] Balance-based
  input double   MaxLotSize               = 2.0;    // [0.5–10.0] Hard cap
  input bool     VolumeConfirmation        = true;   // Volume filter on/off

  LotSizingMethod enum values:
    LOT_FIXED (0):        constant lot per position
    LOT_RISK_BASED (1):   Lot = (Balance × RiskPct) / (TakeProfit × PipValue)
    LOT_BALANCE (2):      Lot = Balance × BalanceMultiplier
    LOT_ATR_DYNAMIC (3):  ATR-based (see AIBASED/ATRBASED formulas below)

  Note: LOT_AI_BASED is the 5th method (from Merged-04 H.30):
    baseLots = BaseLotSizeAI × (AccountBalance/10000.0) × (ConfidenceScore/100.0 + 0.30)

  ATRBASED exact formula (Merged-04 H.30):
    normalATR = iATR(_Symbol, PERIOD_CURRENT, 14, 1)  // 14-period, 1 bar back
    currentATR = iATR(_Symbol, PERIOD_CURRENT, 14, 0) // current bar
    atrRatio = currentATR / normalATR
    baseLots = BaseLotSize × ATRLotMultiplier / atrRatio
    (Higher volatility = smaller lots automatically)

  Risk-based calculation example (from R&D Part 03):
    $10,000 account, 1.5% risk, entry 1.0984, support 1.0950
    Risk Amount = $10,000 × 0.015 = $150.00
    Stop Distance = 34 pips
    Pip Value (EURUSD 1 lot) = $10/pip
    Lot = $150 / (34 × $10) = 0.441 lots
    If SL hit: Loss = 34 × $10 × 0.44 = −$149.60 (≈1.5% ✓)

14.3 B2 — AUTO MODE PARAMETERS (18)
═════════════════════════════════════

  input bool   EnableAutoMode              = false;  // AI-driven detection master
  input ENUM_TIMEFRAMES AutoDetectionTF    = PERIOD_H1; // Primary analysis TF
  input int    MinConfidenceThreshold      = 70;     // [50–95] Min confidence
  input bool   MultiTimeframeAnalysis      = true;   // Use M15/M30/H1/H4/D1
  input bool   EnableAILotSizing          = true;   // Scale lot with confidence
  input bool   ScanM15                    = true;   // +10 pts MTF confluence
  input bool   ScanM30                    = true;   // +10 pts
  input bool   ScanH1                     = true;   // +10 pts (primary)
  input bool   ScanH4                     = true;   // +15 pts (higher weight)
  input bool   ScanD1                     = true;   // +15 pts (higher weight)
  input int    MinTouchesRequired         = 3;      // [2–10] Touches for valid level
  input bool   EnablePatternDetection     = true;   // 40-pattern detection
  input bool   EnableVolumeConfirmCheck   = true;   // Volume filter in auto mode
  input int    VolumeThresholdPercent     = 150;    // [100–300%] Volume spike
  input bool   EnableTrendBooster         = false;  // Lot multiplier on trend
  input double TrendBoosterMultiplier     = 1.25;   // [1.0–2.0] LOT SIZE ONLY
  input int    ATRPeriod                  = 14;     // [5–50] SINGLE DECLARATION
  input double ATRGridFactor              = 0.50;   // [0.2–1.0] ATR × factor

  ⚠️ ATRPeriod is declared ONCE here in B2.
     If it appears elsewhere in G.13 → EXEC-02 removes the duplicate.

  Canonical parameter names (EXEC-14 rename targets):
    ScanM15 (NOT ScanTimeframeM15)
    MinTouchesRequired (NOT MinTouchCount)
    MinConfidenceThreshold (NOT MinConfidence)
    ATRLotMultiplier (NOT ATRMultiplier)
    VolumeThresholdPercent (NOT VolumeThresholdPct)

14.4 B3 — SAFETY & RISK (6 Parameters)
════════════════════════════════════════

  input double   MaxDrawdownPercent        = 20.0;   // [5–50%] Max DD halt
  input double   DailyLossLimit            = 500.0;  // [50–10000] Daily $ limit
  input double   DailyLossLimitPct         = 5.0;    // [0–10%] % daily limit
  input int      MaxSpread                 = 5;      // [0–50 pips] Max spread
  input double   BrokerCommission          = 0.0;    // [0–50 $/lot] Round-trip
  input bool     EnableBelowSupportGrid    = false;  // Allow L5+ below support

  BrokerCommission ID = B3-006 (NOT B3-016 — old documentation error)
  BrokerCommission formula (round-trip already included — no ×2 needed):
    netPL = grossPL - (BrokerCommission × lotSize)
    minimumTpPips = CEIL(BrokerCommission / pipValuePerLot) + 2
  Must cascade to: all E2 Telegram templates, Dashboard Panel P4, DailyLossMonitor

  MaxSpread validator fix (EXEC-07):
    Old wrong validators: if(MaxSpread < 2 OR MaxSpread > 20) → reject
    Correct validators: if(MaxSpread < 0 OR MaxSpread > 50) → reject
    Two locations in Merged-04: lines 3745 and 8755

  SpreadCategory enum (convenience preset — add to B3 group):
    SPREAD_MAJOR  → MaxSpread = 5 pips
    SPREAD_MINOR  → MaxSpread = 10 pips
    SPREAD_EXOTIC → MaxSpread = 40 pips
    SPREAD_CUSTOM → MaxSpread = user-defined

14.5 B4 — GLOBAL CONFIGURATION (12 Parameters)
════════════════════════════════════════════════

  input int      MagicNumber               = 20260419; // Base magic number
  input int      MaxSlippage               = 3;        // [0–50 points]
  input string   TradeComment              = "SKBOT_v5"; // Max 31 chars
  input int      ServerTimezone            = 2;        // [-12 to +14]
  input bool     DaylightSavingAdjust      = true;     // DST auto-handling
  input ENUM_SK_LOG_LEVEL LogLevel         = LOG_INFO;  // Debug/Info/Warning/Error
  input bool     LogToFile                 = true;     // Write log to disk
  input int      BackupIntervalHours       = 24;       // [1–168h]
  input string   ExportPath               = "SK_STOP_BOT\\"; // Relative path
  input string   AutoProfileLoad          = "";        // Profile on startup
  input int      DayResetHour             = 0;        // [0–23] Server hour
  input bool     EnableHighRiskGridMode   = false;    // Unlock L9–L12

  MISSING from B4 (must be added — EXEC-11):
    input bool EnableExtremeRiskGridMode = false;    // Unlock L17–L20 (referenced in Section 4.2.3)

  MagicNumber offset system:
    Base (grid positions):        MagicNumber
    Hedge positions:              MagicNumber + 100
    Buy Stop Tree:                MagicNumber + 200
    Sell Stop Tree:               MagicNumber + 300
    Buy Limit Tree:               MagicNumber + 400
    Sell Limit Tree:              MagicNumber + 500

  Broker environment parameters (computed, NOT inputs):
    These are runtime-computed from MT5 functions at OnInit():
    g_PipSize      = (_Digits==5||_Digits==3) ? _Point*10 : _Point
    g_TickValue    = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE)
    g_ContractSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE)
    Do NOT make these input parameters — auto-detect from broker at startup.

14.6 B5 — NOTIFICATIONS (14 Parameters)
═════════════════════════════════════════

  input bool   EnableTelegram             = true;   // Master notification switch
  input string TelegramBotToken          = "";      // API token — NEVER LOG
  input string TelegramChatID            = "";      // Target chat/group ID
  input ENUM_SK_NOTIFICATION_LEVEL NotifyLevel = NOTIFY_IMPORTANT;
  input bool   EnableVoiceAlerts         = true;   // Windows SAPI voice
  input int    VoiceVolume               = 80;     // [0–100%]
  input int    VoiceSpeed                = 0;      // [-10 to +10]
  input bool   PushNotifications         = false;  // MT5 mobile push
  input bool   EmailAlerts               = false;  // Email notifications
  input bool   AlertOnTradeOpen          = true;
  input bool   AlertOnTPHit             = true;
  input bool   AlertOnSLHit             = true;
  input bool   AlertOnBreakeven         = true;
  input bool   AlertOnDailyLimit        = true;

  Additional email sub-parameters (add to implementation after B5-014):
    input string EmailSMTP    = "";      // SMTP host (e.g., smtp.gmail.com)
    input int    EmailPort    = 587;     // SMTP port (587=TLS, 465=SSL)
    input string EmailUser    = "";      // Email account username
    input string EmailPassword = "";    // NEVER LOG EVER — encrypted storage

  NotifyLevel enum:
    NOTIFY_ALL:       All events (trading + info + alerts)
    NOTIFY_IMPORTANT: Trade events + critical alerts only
    NOTIFY_CRITICAL:  Critical alerts only (emergencies)

14.7 B6 — NEWS FILTER (6 Parameters)
══════════════════════════════════════

  input bool   UseNewsFilter              = true;   // Enable calendar blocking
  input bool   BlockHighImpactNews        = true;   // Block HIGH impact events
  input bool   BlockMediumImpactNews      = false;  // Block MEDIUM impact
  input int    NewsBlockMinBefore         = 30;     // Block N minutes before
  input int    NewsBlockMinAfter          = 30;     // Block N minutes after
  input int    NewsRefreshIntervalMin     = 60;     // Calendar refresh frequency

  NOTE: This category replaced "External AI API" parameters from earlier specs.
  External AI parameters moved to code-side configuration (ExternalAI.mqh).
  News API chain: ForexFactory → Investing.com → TradingEconomics → cache

14.8 B7 — ADAPTIVE LEARNING (8 Parameters, includes SemiAutoMode)
═══════════════════════════════════════════════════════════════════

  input bool   EnableAdaptiveLearning     = true;   // G3.01–G3.09 master
  input bool   EnableStreakBooster        = true;   // Scale lot on win streak
  input bool   EnableLossStreakProtect    = true;   // Pause on -5 losses
  input int    AdaptiveReviewDays         = 7;      // Days per review window
  input double AdaptiveMaxLotAdjPct       = 10.0;   // Max lot change per cycle
  input int    AdaptiveMinTrades          = 10;     // Min trades before learning
  input bool   EnableRollback             = true;   // Auto-revert on regression
  input bool   SemiAutoMode               = false;  // Require user trade approval

14.9 B7-EXT — ADAPTIVE TUNING BOUNDS (9 Parameters)
═════════════════════════════════════════════════════

  input int    TP_ADAPTIVE_MIN            = 8;      // [5–20] G3.04 floor
  input int    TP_ADAPTIVE_MAX            = 30;     // [10–100] G3.04 ceiling
  input int    GRID_ADAPTIVE_MIN          = 5;      // [5–10] Min grid spacing
  input int    GRID_ADAPTIVE_MAX          = 20;     // [10–50] Max grid spacing
  input double ATRGridFactor_Adaptive     = 0.40;   // [0.10–1.00] G3.05 factor
  input bool   AdaptiveGlobalOverride     = false;  // Share state across symbols
  input bool   AutoResumeDailyReset       = true;   // Auto-resume daily CB
  input double RevertWinRateDropPct       = 8.0;    // [2–20] Rollback trigger %
  input double RevertPFDropRatio          = 0.85;   // [0.50–0.99] PF rollback

  ⚠️ ATRGridFactor (B2, GridEngine) = 0.50 for live grid spacing calculation
  ⚠️ ATRGridFactor_Adaptive (B7-EXT) = 0.40 for adaptive engine suggestions
  These are TWO DIFFERENT parameters for TWO DIFFERENT systems. Do not conflate.

14.10 B8 — PROTECTION & RECOVERY (13 Parameters)
══════════════════════════════════════════════════

  input bool   EnableBreakeven            = true;
  input int    BreakevenReversalPct       = 50;     // [30–80] G3.08 adjusts this
  input int    BreakevenBufferPips        = 2;      // [0–20]
  input bool   EnableHedge               = true;
  input int    HedgeBreakthroughPips      = 30;     // [10–100]
  input bool   EnableShadowHedge         = false;
  input bool   EnableMicroHedgeRecovery   = true;
  input int    MicroHedgeDivisor          = 3;      // [1–10] 1/N per micro-step
  input bool   EnableNoLossAutoBooking    = true;
  input double NoLossTriggerUSD           = 50.0;   // [10–5000]
  input int    NoLossReversalPercent      = 25;     // [5–80] ← CODE uses 50%!
  input int    NoLossPartialClosePercent  = 50;     // [10–100]
  input int    NoLossBufferPips           = 2;      // [0–20]

  CFC-01 Note: NoLossReversalPercent=25 (spec) vs SS_NOLOSS_LOCK_PCT=0.50 (code)
  Code wins → effective trigger at 50% reversal from peak (not 25%)

14.11 B9 — EXPORT & REPORTING (6 Parameters)
═════════════════════════════════════════════

  input bool   EnableTradeExport          = true;   // Generate trades CSV
  input bool   EnableDailySummary         = true;   // Daily HTML report
  input bool   EnableEquityCurveCSV       = true;   // Equity curve logging
  input bool   EnableWeeklyZip            = true;   // ZIP archive bundling
  input bool   SendExportsToTelegram      = false;  // Send reports to TG
  input int    EquitySampleSec            = 60;     // Equity sample interval

  Additional parameters (from Perplexity Part7 — add to B7 or separate):
    AdaptiveCycleMinutes = 60       EnableAdaptiveRollback = true
    RollbackObservationHours = 3    AdaptiveMaxConfAdjust = 10
    EnableRegimeDetection = true    EnableSessionFilter = true
    SessionFilterMinTrades = 5      SessionFilterMinWinRate = 40.0
    TrailingStopPips = 0            TrailingActivationPips = 15

14.12 EFFECTIVE PARAMETER CACHE — g_P_* VARIABLES (14 Runtime)
════════════════════════════════════════════════════════════════

  All strategy logic reads g_P_* NEVER raw input parameters.
  This architecture enables adaptive engine + patch system to override
  any parameter at runtime without recompilation.

  double g_P_LotSize;             // Working lot size (adaptive-adjusted)
  double g_P_DailyLossLimit;      // Working daily loss limit ($)
  double g_P_RiskScale;           // Equity curve risk multiplier (G3.03)
  double g_P_TrendBooster;        // Streak booster multiplier (G3.02)
  int    g_P_GridSpacing;         // Working grid spacing (pips)
  int    g_P_TakeProfit;          // Working TP per leg (pips)
  int    g_P_MaxGridLevels;       // Working max grid levels
  int    g_P_MinConfidence;       // Working confidence threshold
  int    g_P_BreakevenReversalPct;// Working BE reversal % (G3.08 modifies)
  int    g_P_MaxSpread;           // Working max spread (pips)
  int    g_P_BounceDistance;      // Working bounce distance (pips)
  int    g_P_NoLossReversalPercent; // Working NL trigger %
  int    g_P_NoLossPartialClosePct; // Working NL partial close %
  int    g_P_NoLossBufferPips;    // Working NL buffer pips

  Initialization: All g_P_* loaded from input params in OnInit()
  Override: AdaptiveLearning and PatchEngine can modify g_P_* at runtime

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 15 — PENDING ORDER TREES (ALL 4 COMPONENTS)            ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

15.1 COMPONENT REGISTRY
════════════════════════

  ┌──────┬────────────────────┬──────────┬────────────────────────┬──────────────┐
  │  ID  │ Name               │ Dir      │ MQL5 Order Type        │ Placement    │
  ├──────┼────────────────────┼──────────┼────────────────────────┼──────────────┤
  │ P001 │ Buy Stop Tree      │ BUY      │ ORDER_TYPE_BUY_STOP    │ Above price  │
  │ P002 │ Sell Stop Tree     │ SELL     │ ORDER_TYPE_SELL_STOP   │ Below price  │
  │ P003 │ Pending Order Mon. │ Internal │ Monitoring module      │ N/A          │
  │ P004 │ Dashboard Integ.   │ Internal │ Dashboard module       │ N/A          │
  │ P007 │ Buy Limit Tree     │ BUY      │ ORDER_TYPE_BUY_LIMIT   │ Below price  │
  │ P008 │ Sell Limit Tree    │ SELL     │ ORDER_TYPE_SELL_LIMIT  │ Above price  │
  └──────┴────────────────────┴──────────┴────────────────────────┴──────────────┘

  ⚠️ CRITICAL: P003 and P004 were originally proposed as limit trees in early docs.
  Forensic grep verification in Merged-01 found:
    Line 428: P003 = "Pending Order Monitoring System" (already occupied)
    Line 501: P004 = "Dashboard Integration for Pending Orders" (already occupied)
  Therefore Buy Limit = P007, Sell Limit = P008.
  EXEC-01 renames old COMPONENT-P003→P005, P004→P006 in Merged-01.

15.2 SK_PendingTree STRUCT (Core.mqh — Authoritative)
══════════════════════════════════════════════════════

  struct SK_PendingTree {
     ENUM_SK_PENDING_STATE state;   // IDLE/ACTIVE/PARTIAL_FILL/COMPLETE/CANCELLED
     ENUM_SK_TRADE_DIR     direction;
     int                   treeType; // 0=BuyStop 1=SellStop 2=BuyLimit 3=SellLimit
     ulong                 tickets[20]; // Up to 20 orders per tree (NOT just 8!)
     int                   levelCount;  // Orders placed
     int                   filledCount; // Orders filled (converted to positions)
     double                basePrice;   // Starting level
     double                spacing;     // Pips between levels
     datetime              placedTime;
     datetime              expiryTime;  // 0 = GTC (no expiry)
  };

  IMPORTANT: Up to 20 orders per tree (struct field confirmed from Core.mqh).
  Default config places 8 levels but tree capacity is 20.

15.3 PRICE PLACEMENT FORMULAS (PendingTrees.mqh — Code-Exact)
═══════════════════════════════════════════════════════════════

  Buy Stop Tree Level N (ascending above current price):
    orderPrice(N) = baseLevel + (N-1) × spacingPips × pipSize
    TP(N) = orderPrice(N) + tpPips × pipSize

  Sell Stop Tree Level N (descending below current price):
    orderPrice(N) = baseLevel - (N-1) × spacingPips × pipSize
    TP(N) = orderPrice(N) - tpPips × pipSize

  Buy Limit Tree Level N (descending into support):
    orderPrice(N) = baseLevel - (N-1) × spacingPips × pipSize
    TP(N) = orderPrice(N) + tpPips × pipSize

  Sell Limit Tree Level N (ascending into resistance):
    orderPrice(N) = baseLevel + (N-1) × spacingPips × pipSize
    TP(N) = orderPrice(N) - tpPips × pipSize

15.4 EXPIRY BEHAVIOR
═════════════════════

  Buy Stop / Sell Stop Trees:
    req.expiration = specific_datetime (24h from placement as default)
    Auto-cancels if not triggered within 24 hours

  Buy Limit / Sell Limit Trees:
    req.expiration = 0  (GTC — no expiry)
    Remain active indefinitely until filled or manually cancelled

15.5 BASE INVALIDATION TRIGGER
═══════════════════════════════

  Auto-cancel condition (PendingTrees.mqh code-confirmed):
    Price moves > 4× GridSpacing from base price
    Code uses 4× (some earlier specs said 3× — CODE WINS: 4×)

15.6 FILL DETECTION (Event E024)
═════════════════════════════════

  OnTradeTransaction() handler catches:
    DEAL_ENTRY_IN event for fills
    Matches deal symbol and magic number
    → increments tree.filledCount
    → calls EE_RegisterPosition() to convert to active GridPosition
    → All normal grid management inherited (TP, BE, hedge monitoring)

15.7 ORDER COMMENT CONVENTIONS (Exact)
═══════════════════════════════════════

  Buy Stop Level N:  "BUYSTOPL{N}"   e.g., BUYSTOPL1, BUYSTOPL8
  Sell Stop Level N: "SELLSTOPL{N}"  e.g., SELLSTOPL1, SELLSTOPL8
  Buy Limit Level N: "BUYLIMITL{N}"  e.g., BUYLIMITL1, BUYLIMITL8
  Sell Limit Level N:"SELLLIMITL{N}" e.g., SELLLIMITL1, SELLLIMITL8

15.8 AUTO-CANCEL TRIGGERS
══════════════════════════

  Any of these conditions triggers cancellation of ALL pending tree orders:
    EmergencyMode = true (S8_EMERGENCY state)
    DailyLossLimit hit (g_DailyLimitHit = true)
    News block PRIORITY 4 activated
    User sends /cancel_{direction}_{type}_tree command
    Software expiry time reached (BuyStop/SellStop 24h default)
    FC_FREEZE state reached (A3-032)

15.9 PLACE ORDER DIALOG — VALIDATION RULES (Dashboard Panel P8)
═════════════════════════════════════════════════════════════════

  BuyStop starting price:  MUST be > current Ask + MinDistance
  SellStop starting price: MUST be < current Bid - MinDistance
  Spacing range:           5 pips minimum to 50 pips maximum
  Levels range:            1–12 in dialog (parameter supports 1–20)
  Lots per level:          broker_min_lot ≤ lotSize ≤ MaxLotSize
  Margin check:            Free margin MUST cover ENTIRE tree before placing ANY order
                           Verify before ANY level is sent to broker

  Volume gate for Stop Trees (Volume Break Predictor Rule):
    Breakout candle volume < 120% → DO NOT PLACE tree
    Breakout candle volume >= 150% → proceed with placement
    Between 120–150% → optional, log warning

15.10 PENDING TREE WORKED EXAMPLE (E024 — XAUUSD Buy Stop Tree)
════════════════════════════════════════════════════════════════

  Resistance breakout at 4880.00 (close 4913.50, +33.50 above resistance):
    Volume confirmation: 185% of average ✅
    Volume break gate: 185% >= 150% ✅

  Buy Stop Tree placement (P001):
    Base level:     4913.50 + 5 pip buffer = 4918.50
    Grid spacing:   $10 per level (approximately 10 pip intervals)
    Levels placed:  8 orders

    ┌───────┬───────────┬──────────┐
    │ Level │ Price     │ TP       │
    ├───────┼───────────┼──────────┤
    │  L1   │ 4918.50   │ 4928.50  │
    │  L2   │ 4928.50   │ 4938.50  │
    │  L3   │ 4938.50   │ 4948.50  │
    │  L4   │ 4948.50   │ 4958.50  │
    │  L5   │ 4958.50   │ 4968.50  │
    │  L6   │ 4968.50   │ 4978.50  │
    │  L7   │ 4978.50   │ 4988.50  │
    │  L8   │ 4988.50   │ 4998.50  │
    └───────┴───────────┴──────────┘

  Expiry: 24 hours from placement
  Telegram: T21 "🌳 BUY STOP TREE | XAUUSD | Base: 4918.50 | Levels: 8"

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

END OF PART 2 — CONTINUES IN PART 3
Next: Dashboard Design (All 13 Panels Complete) | Telegram (70 Commands Full Spec) |
      All 51 Templates (Complete Content) | Voice Alert Engine | Infrastructure

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
