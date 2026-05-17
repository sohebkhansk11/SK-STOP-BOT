# ████████████████████████████████████████████████████████████████████████
# SK STOP BOT — COMPLETE MASTER STRATEGY & DEVELOPMENT DOCUMENT
# PART 4 OF 6 — ML Models Complete | External AI | Structs/Enums |
#               9-State FSM | Cross-Feature Conflicts | Pre-Coding Steps
# ████████████████████████████████████████████████████████████████████████

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 22 — ML INTELLIGENCE ENGINE (7 MODELS — FULL SPEC)     ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

22.1 ML ENGINE ARCHITECTURE (AUTH-08)
═══════════════════════════════════════

  AUTH-08 ABSOLUTE RULE: No ML model executes trades autonomously.
  ALL ML output feeds as an ADVISORY SCORE MODIFIER only.
  Final trade decision remains rule-based (confidence threshold gate).

  Integration flow:
    Market Data → Feature Extraction → [7 ML Models in parallel]
    → ML Score aggregation (−30 to +30)
    → AdjustedConfidence = BaseConfidence + MLScore + APIScore (capped 0–100)
    → Trade executes ONLY IF AdjustedConfidence >= MinConfidenceThreshold

  Veto system (separate from score):
    ML-02: Can VETO regardless of score (EXTREME_VOLATILITY or TRENDING_ADVERSE)
    ML-07: Can VETO if correlated pair already open in adverse direction

  Independence (all models isolated):
    If any model fails (ONNX missing, inference error, timeout):
      → That model's contribution = 0 (neutral)
      → All other models continue unaffected
      → Log: "ML-0X: Inference failed. Score=0. Trading continues."
      → Dashboard: amber badge "ML-0X offline"

  EA works 100% with EnableMLEngine = false (B7-001 default).

22.2 ML-01 — PATTERN PROBABILITY MODEL (CNN + LightGBM)
═════════════════════════════════════════════════════════

  Purpose:  Predict probability that detected candlestick pattern at SR level
            results in profitable bounce/rejection
  Output:   P_success (0.0–1.0) → contributes −10 to +10 to ML Score
  ONNX:     MQL5/Files/models/ml01_pattern_prob.onnx
  Latency:  < 50ms per inference

  32 Input Features (3 groups):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  CANDLESTICK (10 features):                                         │
  │  f01: candle_body_ratio       = (close−open)/(high−low)  [−1,+1]   │
  │  f02: upper_wick_ratio        = (high−max(O,C))/(high−low)         │
  │  f03: lower_wick_ratio        = (min(O,C)−low)/(high−low)          │
  │  f04: candle_direction        = sign(close−open)  [−1,0,+1]        │
  │  f05: candle_size_atr_ratio   = (high−low)/ATR(14)  [0–5]          │
  │  f06: gap_from_prev_close     = (open−prev_close)/ATR(14)           │
  │  f07: volume_ratio_50         = vol/avg_vol_50  [0–10]              │
  │  f08: volume_spike_flag       = 1 if vol_ratio > 1.5 else 0        │
  │  f09: pattern_type_encoded    = one-hot (26 pattern classes)        │
  │  f10: pattern_confidence_raw  = PatternDetector.GetConf()  [0–1]   │
  │                                                                     │
  │  CONTEXT (10 features):                                             │
  │  f11: level_normalized_score  = LevelScore/100  [0–1]              │
  │  f12: level_touch_count_norm  = min(TouchCount,10)/10               │
  │  f13: level_age_days          = HoursSinceLastTouch/720             │
  │  f14: level_type_flag         = +1 Support, −1 Resistance           │
  │  f15: price_distance_atr      = abs(Price−Level)/ATR(14)           │
  │  f16: confluence_score_norm   = ConfluenceCount/4  [0–1]           │
  │  f17: ema_alignment_h1        = +1 Bull, 0 Neutral, −1 Bear         │
  │  f18: ema_alignment_h4        = same                                │
  │  f19: ema_alignment_d1        = same                                │
  │  f20: session_encoding        = [London:1,NY:2,Tokyo:3,OL:4]/4      │
  │                                                                     │
  │  MARKET STATE (12 features):                                        │
  │  f21: atr14_normalized        = ATR(14)/price  [0.000–0.050]       │
  │  f22: atr14_vs_50day_avg      = ATR(14)/AvgATR(50)  [0.3–3.0]      │
  │  f23: rsi14_h1                = RSI(14,H1)/100                     │
  │  f24: rsi14_h4                = RSI(14,H4)/100                     │
  │  f25: spread_normalized       = Spread/ATR(14)                     │
  │  f26: news_flag_30min         = 1 if high-impact within 30min      │
  │  f27: daily_pnl_norm          = DailyPnL/AccountBalance            │
  │  f28: open_positions_norm     = OpenPositions/MaxGridLevels        │
  │  f29: equity_drawdown_norm    = (Balance−Equity)/Balance           │
  │  f30: day_of_week             = [0–4 Mon-Fri]/4                    │
  │  f31: hour_of_day_utc         = hour/23                            │
  │  f32: price_vs_pivot_norm     = (Price−DailyPivot)/ATR(14)         │
  └─────────────────────────────────────────────────────────────────────┘

  ONNX Output: float32[1,2] → [P_fail, P_success] (softmax, sums to 1.0)

  Score mapping:
    P_success >= 0.80: +10 | >= 0.65: +5 | >= 0.50: 0
    >= 0.35: −5 | < 0.35: −10

  Training requirements:
    Framework: Python (LightGBM + CNN in PyTorch)
    Data: Minimum 50,000 labeled trade setups
    Label: SUCCESS = price moved BounceDistance in expected direction within 4H
    Source: XAUUSD historical M1, 2018–2025
    Split: 70/15/15 chronological (no future leakage)
    ONNX: opset_version = 13
    Min accuracy: 62% on holdout test set
    Retrain trigger: live accuracy falls below 55% over rolling 3-month window

22.3 ML-02 — MARKET REGIME CLASSIFIER (Random Forest + VETO)
══════════════════════════════════════════════════════════════

  Purpose:  Classify market into 5 regimes, adjust trade aggressiveness + VETO
  Output:   Regime class + confidence → −15 to +15, plus veto capability
  ONNX:     MQL5/Files/models/ml02_regime.onnx
  Latency:  < 30ms per inference

  5 Regime Classes:
    Class 0 TRENDING_FAVORABLE:  price trending TOWARD SR level → best conditions
    Class 1 RANGING_NORMAL:      price ranging in zone → optimal SR strategy
    Class 2 TRENDING_ADVERSE:    price trending AWAY from SR → adverse for strategy
    Class 3 HIGH_VOLATILITY:     ATR > 150% of 50-day avg → wider spreads
    Class 4 EXTREME_VOLATILITY:  ATR > 250% of 50-day → VETO trigger

  VETO logic:
    EXTREME_VOLATILITY (class 4): Always veto, regardless of confidence
    TRENDING_ADVERSE (class 2): Veto if regime confidence > 75%

  Score mapping (per confidence):
    Class 0: +15 (high conf), +10 (med), +5 (low)
    Class 1: +10 (high), +5 (med), 0 (low)
    Class 2: −10 (high), −5 (med), 0 (low) + potential VETO
    Class 3: −5 (high), 0 (med), 0 (low) [score only, no veto]
    Class 4: Always VETO (no score contribution)

  20 Input features covering: ATR ratios, EMA slopes across TFs, RSI values,
    Bollinger Band width, volume trends, spread vs ATR, news count,
    day_of_week (cyclical encoding), hour_utc (sin/cos)

22.4 ML-03 — ENTRY TIMING OPTIMIZER (LSTM)
════════════════════════════════════════════

  Purpose:  Determine whether to enter NOW or wait N bars for better entry
  Output:   Timing recommendation → 0 to +8 timing bonus to ML Score
  ONNX:     MQL5/Files/models/ml03_timing.onnx
  Latency:  < 100ms per inference (LSTM is heavier than tree models)

  Input: 20-bar × 8-feature sequence = 160 total features
    Per bar: [open_change, high_change, low_change, close_change,
              volume_ratio, spread_norm, atr_ratio, session_flag]
    Input shape: float32[1, 20, 8]

  Output: float32[1, 5] → probabilities for 5 timing options:
    [0]: Enter now
    [1]: Wait 1 bar (better entry expected)
    [2]: Wait 2 bars
    [3]: Wait 4 bars
    [4]: Wait 8 bars

  Delay mechanism:
    If recommendation is NOT "enter now":
      g_ML03_WaitBars = recommended_wait_bars
      Countdown on each new bar close: g_ML03_WaitBars--
      At 0: Re-evaluate signal (still valid? → execute; expired? → cancel)
      If signal changes direction during wait → immediately cancel delay

  Score bonus:
    "Enter now" selected: +8 (confirming ideal entry moment)
    Wait 1–2 bars: +4 (entry still viable, slightly suboptimal timing)
    Wait 4–8 bars: 0 (entering now is suboptimal — delay recommended)

22.5 ML-04 — SR LEVEL RELIABILITY PREDICTOR (XGBoost)
═══════════════════════════════════════════════════════

  Purpose:  Predict probability that a detected SR level will produce a
            profitable bounce, based on level quality features
  Output:   P_reliable (0.0–1.0) → −8 to +8 to ML Score
  ONNX:     MQL5/Files/models/ml04_level_reliability.onnx
  Latency:  < 20ms per inference

  18 Input Features (level-centric):
    f01: touch_count_normalized   = min(TouchCount,10)/10
    f02: touch_quality_avg        = avg_volume_ratio_at_touches/2
    f03: level_age_hours_norm     = HoursSinceDetection/720
    f04: timeframe_count          = count_TFs_confirming/4
    f05: cluster_width_norm       = ClusterWidth/ATR(14)
    f06: pivot_proximity          = 1 if within 0.5×ATR of any pivot
    f07: round_number_proximity   = 1 if within $5.00 of round-$50 level
    f08: prior_success_rate       = HistoricalBounceRate at this zone
    f09: level_type               = +1 support, −1 resistance
    f10: atr_at_detection         = ATR(14) at detection / current ATR
    f11: market_regime_at_detect  = ML02 regime at detection time
    f12: days_since_last_success  = days since last successful bounce/30
    f13: ema_alignment_at_touch   = bullish/bearish EMA at touch time
    f14: volume_at_creation_norm  = creation_bar_vol/avg_50
    f15: price_distance_curr_atr  = abs(current_price−level)/ATR(14)
    f16: competing_levels_count   = count of other levels within 3×ATR/10
    f17: breach_count             = previous breaches/3
    f18: time_since_last_breach   = hours since last breach/720

  Score mapping:
    P_reliable >= 0.85: +8 | >= 0.70: +4 | >= 0.55: 0
    >= 0.40: −4 | < 0.40: −8

22.6 ML-05 — VOLATILITY FORECAST ENGINE (GRU + EWMA)
══════════════════════════════════════════════════════

  Purpose:  Predict next-bar ATR to DIRECTLY override grid spacing and TP
            (NOT a score contributor — side-effect parameter override)
  ONNX:     MQL5/Files/models/ml05_volatility.onnx
  Latency:  < 80ms per inference

  Input: 10 bars × 6 features = 60 features (float32[1, 10, 6])
    Per bar: realized_volatility, atr14_normalized, volume_ratio,
             spread_normalized, news_flag, rsi_gradient

  Output: float32[1,1] → Predicted_ATR_next_bar (in price units)

  Integration (DIRECT parameter override — bypasses ML Score):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  double predictedATR = ML05_GetPredictedATR();  // e.g., $32.50    │
  │                                                                     │
  │  if(EnableDynamicGrid && EnableML05Override) {                      │
  │    double dynGrid = predictedATR × ATRGridFactor;                   │
  │    // e.g., $32.50 × 0.50 = $16.25 grid spacing (vs fixed $10)    │
  │    GridEngine.SetDynamicSpacing(dynGrid);                           │
  │                                                                     │
  │    double dynTP = predictedATR × TPFactor;                         │
  │    // e.g., $32.50 × 0.35 = $11.38 TP (vs fixed $10)              │
  │    TPEngine.SetDynamicTP(dynTP);                                    │
  │  }                                                                  │
  │                                                                     │
  │  double atrRatio = predictedATR / g_AvgATR_50day;                  │
  │  if(atrRatio > 2.5) Dashboard.ShowAlert("ML-05: HIGH VOL PRED");   │
  └─────────────────────────────────────────────────────────────────────┘

22.7 ML-06 — STATISTICAL CALIBRATION LAYER (Platt Scaling — Pure MQL5)
═════════════════════════════════════════════════════════════════════════

  Purpose:  Calibrate raw ML-01/02/04 outputs so probabilities are accurate
            (neural networks and tree models are often overconfident)
  No ONNX file — pure MQL5 sigmoid calculation
  Latency:  < 1ms per call

  Full MQL5 implementation:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  // Fitted Platt A/B constants — update monthly after retraining    │
  │  const double ML06_PlattA_ML01 = -2.145;  // ML-01 slope           │
  │  const double ML06_PlattB_ML01 =  1.023;  // ML-01 bias            │
  │  const double ML06_PlattA_ML02 = -1.872;                           │
  │  const double ML06_PlattB_ML02 =  0.956;                           │
  │  const double ML06_PlattA_ML04 = -2.310;                           │
  │  const double ML06_PlattB_ML04 =  1.178;                           │
  │                                                                     │
  │  double ML06_CalibrateScore(double raw, double A, double B) {      │
  │     double logit = A × raw + B;                                     │
  │     return 1.0 / (1.0 + MathExp(-logit));  // sigmoid              │
  │  }                                                                  │
  │                                                                     │
  │  // Applied after ML-01/02/04:                                      │
  │  double ml01_raw = ML01_GetRawProbability();                        │
  │  double ml01_cal = ML06_CalibrateScore(ml01_raw,                   │
  │                    ML06_PlattA_ML01, ML06_PlattB_ML01);             │
  │  // Use ml01_cal for ML Score calculation (not ml01_raw)            │
  └─────────────────────────────────────────────────────────────────────┘

  Update procedure (monthly):
    Python fits new Platt A/B on last 90 days of live trade outcomes
    Developer manually updates the 3 constant pairs in MQL5 code
    Recompile EA — no ONNX update needed

22.8 ML-07 — CROSS-PAIR CORRELATION GUARD (Pearson Rolling — Pure MQL5)
═════════════════════════════════════════════════════════════════════════

  Purpose:  Prevent over-exposure when XAUUSD is correlated with another
            pair that already has a large open position
  No ONNX file — rolling Pearson calculation
  Latency:  < 5ms

  Correlation matrix (updated every H4 bar close):
    Pairs: EURUSD, GBPUSD, USDJPY, XAUUSD, USDCHF (10 combinations)
    g_CorrMatrix[] stores: pair1, pair2, corr_30d, corr_7d, lastUpdated

  Rolling Pearson MQL5 code:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  double ML07_ComputePearson(const double &s1[], const double &s2[],│
  │                              int period) {                          │
  │     double m1=0, m2=0;                                              │
  │     for(int i=0;i<period;i++){m1+=s1[i];m2+=s2[i];}               │
  │     m1/=period; m2/=period;                                         │
  │     double cov=0,v1=0,v2=0;                                        │
  │     for(int i=0;i<period;i++){                                      │
  │        cov+=(s1[i]-m1)*(s2[i]-m2);                                 │
  │        v1+=MathPow(s1[i]-m1,2);                                    │
  │        v2+=MathPow(s2[i]-m2,2);                                    │
  │     }                                                               │
  │     double denom=MathSqrt(v1*v2);                                  │
  │     return (denom>0) ? cov/denom : 0.0;                            │
  │  }                                                                  │
  └─────────────────────────────────────────────────────────────────────┘

  Weighted correlation (reactive to recent): corr = corr30d×0.4 + corr7d×0.6

  Veto trigger logic:
    If BUY signal on Symbol():
      corr < −0.75 AND other open position is BUY → adverse → check lots
      corr > +0.75 AND other open position is SELL → adverse → check lots
    If adversely correlated AND other position lots >= 0.10 → VETO

22.9 ML SCORE AGGREGATION
══════════════════════════

  ┌─────────────────────────────────────────────────────────────────────┐
  │  // Apply Platt calibration first:                                  │
  │  double ml01_cal = ML06_CalibrateScore(ml01_raw, A_ML01, B_ML01); │
  │  double ml02_cal = ML06_CalibrateScore(ml02_raw, A_ML02, B_ML02); │
  │  double ml04_cal = ML06_CalibrateScore(ml04_raw, A_ML04, B_ML04); │
  │                                                                     │
  │  // Weighted aggregation:                                           │
  │  MLScore = (ml01_cal × 0.30) +    // Pattern probability (30%)     │
  │             (ml02_cal × 0.25) +    // Market regime (25%)          │
  │             (ml04_cal × 0.30) +    // SR reliability (30%)         │
  │             ML03_timingBonus;      // Timing bonus (0–8 pts)        │
  │                                                                     │
  │  // Note: ML-05 does NOT contribute to MLScore (direct override)   │
  │  // Note: ML-07 is VETO only (no score contribution)               │
  │                                                                     │
  │  MLScore = MathMax(-30.0, MathMin(30.0, MLScore));  // clamp       │
  │                                                                     │
  │  // Final confidence:                                               │
  │  AdjustedConf = BaseConfidence + MLScore + ExternalAPIScore;       │
  │  AdjustedConf = MathMax(0, MathMin(100, AdjustedConf));            │
  └─────────────────────────────────────────────────────────────────────┘

22.10 ONNX FILE PATHS AND MANAGEMENT
═════════════════════════════════════

  All model files stored in: MQL5/Files/models/
    ml01_pattern_prob.onnx    (ML-01, updated when accuracy < 55%)
    ml02_regime.onnx          (ML-02, updated monthly or quarterly)
    ml03_timing.onnx          (ML-03, updated monthly)
    ml04_level_reliability.onnx (ML-04, updated monthly)
    ml05_volatility.onnx      (ML-05, updated monthly)

  Hot-swap procedure:
    1. Stop EA in demo mode (not live)
    2. Replace .onnx file in models/ folder
    3. Restart EA
    4. EA calls OnnxCreate() again in OnInit() → picks up new model
    5. Test on demo for 2h before applying to live

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 23 — EXTERNAL AI API GATEWAY (SYSTEM 3 — COMPLETE)    ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

23.1 OVERVIEW AND COST CONTROLS
═════════════════════════════════

  Hard cost controls (never exceeded):
    MaxAPICallsPerDay      = 20 (per B6-009 parameter)
    MaxTokensPerRequest    = 1500 (1000 prompt + 500 response)
    MaxAPIBudgetUSD_Daily  = $2.00 (per B6-010 parameter)
    APICallCooldownMinutes = 15 (per symbol, per B6-011 parameter)
    OnlyCallOnHighConfidence = true (BaseConfidence >= 70, per B6-012)

  Call trigger guard (all must be true):
    EnableExternalAI = true
    g_APICallsToday < MaxAPICallsPerDay
    g_APIBudgetUsedToday < MaxAPIBudgetUSD_Daily
    TimeCurrent() − g_LastAPICallTime > APICallCooldown × 60
    BaseConfidence >= 70 (if OnlyCallOnHighConfidence = true)
    NewsAPI_IsTradingPaused() = false (no point calling during news block)

23.2 PROVIDERS (4 — with exact configs from ExternalAI.mqh)
═════════════════════════════════════════════════════════════

  Provider 1 — Anthropic Claude (AIModel_Claude = "claude-sonnet-4-6"):
    Endpoint:  https://api.anthropic.com/v1/messages
    Auth:      x-api-key: {AnthropicAPIKey}
    JSON body: {"model":"claude-sonnet-4-6","max_tokens":500,
               "system":"{SYSTEM_PROMPT}","messages":[...]}
    Cost:      ~$3/M input + $15/M output tokens
    Strengths: Best nuanced analysis, risk assessment, edge cases

  Provider 2 — OpenAI GPT-4o (AIModel_OpenAI = "gpt-4o"):
    Endpoint:  https://api.openai.com/v1/chat/completions
    Auth:      Authorization: Bearer {OpenAIAPIKey}
    JSON body: {"model":"gpt-4o","messages":[{"role":"system",...},
               {"role":"user",...}],"max_tokens":500}
    Cost:      ~$5/M input + $15/M output tokens

  Provider 3 — Google Gemini Flash (AIModel_Gemini = "gemini-2.0-flash"):
    Endpoint:  https://generativelanguage.googleapis.com/v1beta/models/
               gemini-2.0-flash:generateContent?key={GeminiAPIKey}
    Auth:      URL parameter (no header auth)
    Format:    {"contents":[{"parts":[{"text":system+"\n\n"+user}]}]}
    Cost:      Very low (flash model)

  Provider 4 — Ollama (local — OllamaModel = "llama3.3"):
    Endpoint:  http://localhost:11434/api/chat (OllamaEndpoint)
    Auth:      None (local compute)
    Format:    {"model":"llama3.3","system":"...","messages":[...],"stream":false}
    Cost:      $0.00 (local GPU/CPU compute)
    Strengths: No API cost, complete privacy, works offline

23.3 FAILOVER CHAIN (ExternalAI_CallWithFailover)
═══════════════════════════════════════════════════

  Attempt 1: AIProviderPrimary (e.g., Claude)
    HTTP timeout threshold: 8 seconds (ExternalAI.mqh confirmed)
    On timeout/error → proceed to Attempt 2

  Attempt 2: AIProviderSecondary (e.g., GPT-4o or Gemini)
    Same timeout → proceed to Attempt 3

  Attempt 3: Ollama local (if configured and running)
    If not responding → proceed to Fallback

  Fallback: Score = 0.0 (neutral)
    Log: "AI API: All providers failed. Score=0. BaseConfidence used."
    Dashboard: gray badge "AI: Offline"
    Trading continues using BaseConfidence + MLScore only

23.4 CONTEXT PAYLOAD (What Goes to AI)
════════════════════════════════════════

  Example payload structure (< 800 tokens total):

  MARKET BRIEFING — XAUUSD — 2026-04-18 08:00 UTC

  PRICE: 4851.30 | Spread: $0.65 | ATR(14): $28.40

  ACTIVE SIGNAL:
    Direction: SELL
    Level: 4880.00 (Resistance)
    Level Score: 77/100 (3 touches, H1+H4+D1 confirmed)
    Rejection: $31.20 confirmed (threshold: $30.00)
    Pattern: Bearish Engulfing (89%) on H1
    Volume: 179.9% of 50-period average

  TREND CONTEXT:
    H1 EMA: Bearish | H4 EMA: Neutral | D1 EMA: Bullish
    RSI H1: 62 (approaching overbought) | RSI H4: 55 (neutral)

  CONFIDENCE SCORE: 74/100 (entry threshold: 60)
  ML ADJUSTMENT: +3 (ML-02: ranging regime)

  NEWS: USD Initial Claims in 4h 30m (HIGH impact)
  OPEN POSITIONS: 2 SELL open at L1 (−$50 floating)

  QUESTION: Should EA add SELL L2 at 4858.90?

  RESPONSE FORMAT REQUIRED:
  SCORE: [+20 to -20]
  REASONING: [max 2 sentences]

23.5 RESPONSE PARSING
══════════════════════

  Enforced format: "SCORE: +8\nREASONING: [2 sentences]"

  StringFind("SCORE:") → extract next 4 chars → StringToDouble → clamp [−20,+20]
  StringFind("REASONING:") → extract 200 chars → log + Dashboard

  Parse failure (unexpected format) → score = 0.0 (neutral, never blocks trade)

23.6 BUDGET TRACKING (GlobalVariables — Survives MT5 Restart)
══════════════════════════════════════════════════════════════

  Keys:
    SK_APIBudget_{YYYYMMDD}: daily spend in USD (double)
    SK_APICalls_{YYYYMMDD}: call count (double)
  Cost per token:
    Claude: $18/M avg | GPT-4o: $20/M avg | Gemini Flash: $0.50/M | Ollama: $0
  Daily reset at server midnight via ExternalAI_DailyReset()

23.7 SYSTEM PROMPT (Master — Provider-Specific Adjustments)
═════════════════════════════════════════════════════════════

  Base system prompt:
    "You are an expert forex and precious metals trading analyst reviewing
    live trade signals. Respond ONLY in this format:
    SCORE: [integer -20 to +20]
    REASONING: [maximum 2 sentences]
    Score guide: +20=strong endorsement | 0=neutral | -20=strong concern"

  Claude:   Uses system prompt as-is (Messages API separates system/user)
  GPT-4o:   Add "Remember to respond ONLY with SCORE and REASONING lines." to user
  Gemini:   Concatenate system + "\n\n" + user into single content field
  Ollama:   System field in /api/chat JSON body

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 24 — MQL5 STRUCTS, ENUMS & GLOBAL STATE (COMPLETE)    ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

24.1 ALL 13 ENUMS (Core.mqh — Code-Confirmed)
═══════════════════════════════════════════════

  ENUM_SK_LOT_METHOD:
    LOT_FIXED(0), LOT_RISK_BASED(1), LOT_BALANCE(2), LOT_ATR_DYNAMIC(3)

  ENUM_SK_TRADE_DIR:
    DIR_BUY(0), DIR_SELL(1), DIR_NONE(−1)

  ENUM_SK_MARKET_REGIME:
    REGIME_BULL_TREND(0), REGIME_BEAR_TREND(1), REGIME_RANGING(2), REGIME_VOLATILE(3)

  ENUM_SK_SESSION:
    SESSION_ASIAN(0), SESSION_LONDON(1), SESSION_NEW_YORK(2),
    SESSION_OVERLAP(3), SESSION_DEAD(4)

  ENUM_SK_STATE:
    S0_INIT(0), S1_IDLE(1), S2_SIGNAL_DETECT(2), S3_ACTIVE_TRADING(3),
    S4_HEDGE_ACTIVE(4), S5_RECOVERY(5), S6_SAFETY_FREEZE(6),
    S7_SAFETY_PAUSED(7), S8_EMERGENCY(8)

  ENUM_SK_FC_TIER:
    FC_WATCH(0), FC_FREEZE(1), FC_DERISK(2), FC_FORCE(3)

  ENUM_SK_NO_LOSS_STATE:
    NL_MONITORING(0), NL_TRIGGERED(1), NL_PARTIAL_CLOSE(2),
    NL_LOCKED(3), NL_RESET(4)

  ENUM_SK_LEVEL_STATUS:
    LEVEL_CANDIDATE(0), LEVEL_ARMED(1), LEVEL_WEAK(2),
    LEVEL_INVALID(3), LEVEL_ACTIVE(4)

  ENUM_SK_PENDING_STATE:
    PEND_IDLE(0), PEND_ACTIVE(1), PEND_PARTIAL_FILL(2),
    PEND_COMPLETE(3), PEND_CANCELLED(4)

  ENUM_SK_SEMI_AUTO_STATUS:
    SA_PENDING(0), SA_APPROVED(1), SA_REJECTED(2),
    SA_SKIPPED(3), SA_EXPIRED(4), SA_FAILED(5)

  ENUM_SK_LOG_LEVEL:
    LOG_DEBUG(0), LOG_INFO(1), LOG_WARNING(2), LOG_ERROR(3), LOG_CRITICAL(4)

  ENUM_SK_NOTIFICATION_LEVEL:
    NOTIFY_ALL(0), NOTIFY_IMPORTANT(1), NOTIFY_CRITICAL(2)

  ENUM_SK_ADAPTIVE_STATE:
    ADP_LEARNING(0), ADP_ADAPTING(1), ADP_MONITORING(2), ADP_RESET(3)

24.2 ALL 9 STRUCTS (Core.mqh — Complete Field Listings)
════════════════════════════════════════════════════════

  SK_GridPosition:
    ulong ticket; int direction; int gridLevel; double entryPrice;
    double takeProfit; double stopLoss; double lotSize; datetime openTime;
    double floatingPL; double peakFavorablePrice; bool breakevenActive;
    bool trailingActive; int entrySource; string comment;

  SK_SRLevel:
    double price; ENUM_SK_TRADE_DIR direction; ENUM_SK_LEVEL_STATUS status;
    int rawScore; int strength; int touchCount; int mtfAlignment;
    int breachCount; datetime lastTouchTime; datetime detectedTime;
    double avgRejectionPips; double confidenceScore;

  SK_ConfidenceResult:
    double totalScore; double f1_touch; double f2_mtf; double f3_age;
    double f4_distance; double f5_pattern; double f6_volume;

  SK_GridSession:
    ENUM_SK_TRADE_DIR direction; double entryPrice_L1; int activeCount;
    int maxLevelReached; double avgEntryPrice; double totalLots;
    double totalFloatingPL; double peakFloatingPL; bool hedgeActive;
    bool shadowHedgeActive; datetime sessionOpenTime;
    double atrAtOpen; int spacingAtOpen;   // ← frozen at L1 open

  SK_PendingTree:
    ENUM_SK_PENDING_STATE state; ENUM_SK_TRADE_DIR direction;
    int treeType;  // 0=BuyStop 1=SellStop 2=BuyLimit 3=SellLimit
    ulong tickets[20];  // Up to 20 orders per tree
    int levelCount; int filledCount; double basePrice;
    double spacing; datetime placedTime; datetime expiryTime;  // 0=GTC

  SK_NewsEvent:
    datetime eventTime; string title; string currency; int impactLevel;
    string forecast; string previous; bool blockTriggered; bool postBlockActive;

  SK_AdaptiveSnapshot:
    datetime snapshotTime; double preLotSize; int preGridSpacing;
    int preTakeProfit; int preConfidenceThreshold; int preBreakevenPercent;
    double preRiskScale; double weekWinRate; double weekProfitFactor;
    int weekTrades; string changeReason;

  SK_TradeRecord:
    ulong ticket; int direction; double openPrice; double closePrice;
    double lots; double grossPnL; double commission; double netPnL;
    double pips; datetime openTime; datetime closeTime; int gridLevel;
    int eventId; string closeReason; double confluenceScore;
    // Note: confluenceScore = entry AdjustedConfidence — enables post-trade AI analysis

  SK_SemiAutoSuggestion:
    string suggestionId; ENUM_SK_TRADE_DIR direction; double proposedEntry;
    double srLevel; double proposedTP; double proposedLots;
    int confidenceScore; string patternDetected;
    datetime generatedAt; datetime expiresAt; ENUM_SK_SEMI_AUTO_STATUS status;

24.3 ALL 38 GLOBAL RUNTIME VARIABLES (Core.mqh)
════════════════════════════════════════════════

  State machines (6):
    ENUM_SK_STATE g_State;
    ENUM_SK_FC_TIER g_FCTier;
    ENUM_SK_NO_LOSS_STATE g_NLState;
    ENUM_SK_ADAPTIVE_STATE g_AdpState;
    ENUM_SK_MARKET_REGIME g_Regime;
    ENUM_SK_SESSION g_Session;

  Boolean flags (5):
    bool g_EmergencyMode;
    bool g_NewsBlockActive;
    bool g_DailyLimitHit;
    bool g_SpreadBlocked;
    bool g_LossStreakPaused;

  Market data (12):
    double g_PipSize;           // Computed global — never raw _Point
    double g_TickValue;
    double g_ContractSize;
    double g_DailyOpenBalance;
    double g_DailyClosedPnL;
    double g_PeakEquity;
    double g_MaxDrawdownPct;
    double g_RiskScale;         // G3.03 equity curve multiplier
    double g_StreakBooster;     // G3.02 streak multiplier
    double g_CurrentATR;
    double g_EMA20;
    double g_EMA50;

  Trade tracking (5):
    int g_ConsecLosses;
    int g_ConsecWins;
    int g_TotalTodayTrades;
    int g_TodayTPHits;
    int g_TodaySLHits;

  Timestamps (4):
    datetime g_LossStreakPauseUntil;
    datetime g_LastAutoScanTime;
    datetime g_LastAdaptiveReview;
    datetime g_DayResetTime;

  Arrays (6):
    SK_GridSession g_BuySession;      // ONE buy session
    SK_GridSession g_SellSession;     // ONE sell session
    SK_SRLevel g_SRLevels[50];        // SK_MAX_SR_LEVELS = 50
    int g_SRLevelCount;
    SK_GridPosition g_Positions[44];  // SK_MAX_GRID_LEVELS×2+4 = 44
    int g_PositionCount;
    SK_PendingTree g_PendingTrees[4]; // SK_MAX_PENDING_TREES = 4
    SK_NewsEvent g_NewsEvents[100];   // SK_MAX_NEWS_EVENTS = 100
    int g_NewsEventCount;
    SK_TradeRecord g_History[500];    // SK_MAX_HISTORY = 500
    int g_HistoryCount;
    SK_AdaptiveSnapshot g_AdpHistory[7]; // 7-cycle rolling buffer
    int g_AdpHistCount;
    SK_SemiAutoSuggestion g_SemiAutoSug;  // ONE pending suggestion

24.4 BUILD IDENTITY CONSTANTS (Core.mqh)
══════════════════════════════════════════

  #define SK_EA_NAME            "SK STOP BOT"
  #define SK_EA_VERSION         "5.0.0"
  #define SK_EA_BUILD           20260419
  #define SK_MAX_MODULES        32
  #define SK_MAX_GRID_LEVELS    20      // AUTH-02
  #define SK_MAX_SR_LEVELS      50
  #define SK_MAX_NEWS_EVENTS    100
  #define SK_MAX_HISTORY        500
  #define SK_MAX_PENDING_TREES  4
  #define SK_PATCH_FOLDER       "SK_STOP_BOT\\patches\\"
  #define SK_DATA_FOLDER        "SK_STOP_BOT\\"

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 25 — 9-STATE EA FINITE STATE MACHINE (DEEP DIVE)       ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

25.1 COMPLETE STATE DEFINITIONS
═════════════════════════════════

  S0_INIT (0) — EA loading, OnInit() in progress
    Entry:  OnInit() called by MT5
    Active: Initializing all modules in 25-step sequence
    Exit:   OnInit() completes → S1_IDLE
    Blocked: ALL trading activity

  S1_IDLE (1) — Ready, no active signal or positions
    Entry:  OnInit() complete OR all positions closed OR daily reset
    Active: Monitoring market, updating SR levels, running scheduled analysis
    Exit:   S/R touch detected → S2_SIGNAL_DETECT
            Manual trade command → S3_ACTIVE_TRADING
    Blocked: None (fully operational, waiting for signal)

  S2_SIGNAL_DETECT (2) — Level touched, awaiting confirmation
    Entry:  Price enters touch zone (within BounceDistance of level)
    Active: Pattern detection, volume check, confidence scoring
    Exit:   All gates pass → S3_ACTIVE_TRADING (place L1)
            Gates fail → back to S1_IDLE
            SemiAutoMode: → await user approval before S3
    Blocked: None (just detecting, not yet in trade)

  S3_ACTIVE_TRADING (3) — Grid active, 1+ positions open
    Entry:  First position placed
    Active: Grid monitoring, BE tracking, NL auto-booking, signal for next level
    Exit:   All positions close profitably → S1_IDLE
            Breakthrough detected → S4_HEDGE_ACTIVE
            Margin drops → S6_SAFETY_FREEZE
    Blocked: New opposing direction signals (same direction grid still allowed)

  S4_HEDGE_ACTIVE (4) — Hedge position running alongside grid
    Entry:  Breakthrough threshold crossed (HedgeBreakthroughPips)
    Active: Shadow hedge tracking OR real hedge management, micro recovery monitoring
    Exit:   Micro recovery complete + all positions closed → S1_IDLE
            Recovery in progress → S5_RECOVERY
    Blocked: New grid signals (hedge system takes priority)

  S5_RECOVERY (5) — Micro-hedge recovery executing
    Entry:  MicroHedgeRecovery enabled AND hedge active AND price recovering
    Active: Step-by-step micro-close of hedge (60s cooldown between steps)
    Exit:   All micro-steps complete + all positions closed → S1_IDLE
    Blocked: New positions (recovery must complete first)

  S6_SAFETY_FREEZE (6) — Entry blocked by safety system
    Entry:  FC_FREEZE tier OR L17+ grid placed (auto-freeze) OR equity L2+
    Active: Existing positions still managed (TP/BE active)
    Exit:   Safety condition resolves (margin recovers) → S3_ACTIVE_TRADING
            Manual /resume command → S1_IDLE
    Blocked: ALL new entries

  S7_SAFETY_PAUSED (7) — Session/news pause
    Entry:  News block active OR session filter blocked OR /pause command
    Active: Full monitoring continues, Telegram/Dashboard active
    Exit:   News event ends → S1_IDLE or S3_ACTIVE_TRADING
    Blocked: New entries only (existing positions managed normally)

  S8_EMERGENCY (8) — Hard stop, all locked
    Entry:  ANY Priority 1 condition (circuit breaker, equity L4, /emergency_stop)
    Active: ALL operations stopped. Monitoring only.
    Exit:   ONLY via /resumetrading [code] (manual restart required)
    Blocked: EVERYTHING

25.2 STATE TRANSITION MATRIX
══════════════════════════════

  ┌────────────┬─────────────────────────────────────────────────────────┐
  │ From       │ Valid Transitions To                                     │
  ├────────────┼─────────────────────────────────────────────────────────┤
  │ S0_INIT    │ → S1_IDLE (OnInit complete)                             │
  │ S1_IDLE    │ → S2_SIGNAL (touch detected)                            │
  │            │ → S3_ACTIVE (manual command)                             │
  │            │ → S8_EMERGENCY (any P1 condition)                        │
  │ S2_SIGNAL  │ → S3_ACTIVE (gates pass + order placed)                 │
  │            │ → S1_IDLE (gates fail or signal expires)                 │
  │            │ → S8_EMERGENCY (any P1 condition)                        │
  │ S3_ACTIVE  │ → S4_HEDGE (breakthrough)                               │
  │            │ → S5_RECOVERY (micro recovery starts)                    │
  │            │ → S6_FREEZE (margin/equity gate)                         │
  │            │ → S7_PAUSED (news/session block)                         │
  │            │ → S1_IDLE (all positions closed)                         │
  │            │ → S8_EMERGENCY (any P1 condition)                        │
  │ S4_HEDGE   │ → S5_RECOVERY (micro recovery starts)                   │
  │            │ → S1_IDLE (hedge fully resolved)                         │
  │            │ → S8_EMERGENCY (any P1 condition)                        │
  │ S5_RECOVERY│ → S1_IDLE (recovery complete)                           │
  │            │ → S8_EMERGENCY (any P1 condition)                        │
  │ S6_FREEZE  │ → S3_ACTIVE (safety resolved, positions still open)     │
  │            │ → S1_IDLE (safety resolved, no open positions)           │
  │            │ → S8_EMERGENCY (any P1 condition)                        │
  │ S7_PAUSED  │ → S1_IDLE or S3_ACTIVE (pause condition ends)           │
  │            │ → S8_EMERGENCY (any P1 condition)                        │
  │ S8_EMERG   │ → S1_IDLE (/resumetrading [code] ONLY)                  │
  └────────────┴─────────────────────────────────────────────────────────┘

  ANY state → S8_EMERGENCY: Circuit Breaker, Equity L4, /emergency_stop

25.3 STATE PERSISTENCE
═══════════════════════

  All state saved to GlobalVariables on every change:
    GlobalVariableSet("SK_State", g_State)
    GlobalVariableSet("SK_FCTier", g_FCTier)
    GlobalVariableSet("SK_EmergencyMode", g_EmergencyMode)

  On VPS reboot / MT5 restart:
    OnInit() reads GlobalVariables
    If SK_EmergencyMode = true → stay in S8_EMERGENCY (prevents accidental resume)
    If SK_State = S3 (grid was active) → restore positions from MT5 scan

  SK_SetState() duplicate prevention:
    if(g_State == newState) return;  // No-op, prevents log spam
    Log_Add(LOG_INFO, "🔄 State: " + SK_StateStr(g_State) + " → " + SK_StateStr(newState));
    g_State = newState;

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 26 — CROSS-FEATURE CONFLICT RESOLUTION (10 RULES)     ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  When two features interact simultaneously, this table resolves priority:

  ┌──────┬────────────────────────┬───────────────────────┬──────────────┬─────────────────────────────────┐
  │  ID  │ Feature A              │ Feature B (Conflict)  │ Winner       │ Resolution Rule                 │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-01 │ Equity Protection L2+  │ Grid continuation     │ EQUITY PROT  │ At L2+, NO new grid entries     │
  │      │ (block expansion)      │ (wants more levels)   │              │ regardless of any signal        │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-02 │ Hedge activation       │ News block (P4)        │ NEWS BLOCK   │ Hedge waits; re-evaluates after │
  │      │ (open new position)    │ active                │              │ news window expires             │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-03 │ Trailing stop          │ Shadow hedge virtual   │ TRAILING     │ If trailing SL passes shadow    │
  │      │ (moving SL favorable)  │ tracking              │              │ entry → shadow abandoned        │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-04 │ Adaptive lot reduction │ Trend Booster (×1.25) │ APPLY BOTH   │ finalLots = baseLot × riskScale │
  │      │ (G3.01 riskScale)      │ multiplier            │              │             × streakBooster     │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-05 │ Breakeven trigger      │ No-Loss auto-booking  │ NO-LOSS FIRST│ NL partial close fires first;   │
  │      │ (close all at BE)      │ (partial close)        │              │ BE applied to remaining runners │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-06 │ Equity L4 (close all)  │ Micro hedge recovery   │ EQUITY L4    │ Hard emergency close overrides  │
  │      │ 7.5% drawdown          │ (gradual schedule)    │              │ the micro-close schedule        │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-07 │ Session filter block   │ High confidence > 90% │ SESSION FILT │ Even 100% confidence does NOT   │
  │      │ (G3.09 blocks session) │ signal                │              │ override session block (P7)     │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-08 │ News block (P4)        │ Buy Stop/Sell Stop     │ NEWS BLOCK   │ All tree orders cancelled at    │
  │      │ activated              │ pending trees          │              │ news block; re-placed after     │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-09 │ Regime change widens   │ EnableDynamicTP also  │ APPLY BOTH   │ Final TP = dynamicTP + regimeAdj│
  │      │ TP (G3.07)             │ active                │              │ (additive), capped at 30 pips   │
  ├──────┼────────────────────────┼───────────────────────┼──────────────┼─────────────────────────────────┤
  │ C-10 │ Loss streak pause      │ Daily reset at 00:00  │ DAILY RESET  │ Midnight resets streak counter  │
  │      │ (-5 losses, 1h pause)  │ clears counters       │              │ to 0; pause lifts automatically │
  └──────┴────────────────────────┴───────────────────────┴──────────────┴─────────────────────────────────┘

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 27 — PRE-CODING EXECUTION CHECKLIST (16 EXEC STEPS)   ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  ALL 16 steps must execute on foundation Merged files BEFORE writing
  any .mq5 code. Estimated time: 2–4 hours.

27.1 COMPILE-ERROR FIXES (EXEC-01 through EXEC-05)
════════════════════════════════════════════════════

  EXEC-01: Rename P003/P004 in Merged-01
    ┌──────────────────────────────────────────────────────────────────┐
    │  Before: Line 428: "COMPONENT-P003: Pending Order Monitoring"   │
    │          Line 501: "COMPONENT-P004: Dashboard Integration"       │
    │  After:  Line 428: "COMPONENT-P005: Pending Order Monitoring"   │
    │          Line 501: "COMPONENT-P006: Dashboard Integration"       │
    │  Verify: grep "COMPONENT-P003\|COMPONENT-P004" → 0 results      │
    │  New:    COMPONENT-P007 = Buy Limit Tree                         │
    │          COMPONENT-P008 = Sell Limit Tree                        │
    └──────────────────────────────────────────────────────────────────┘

  EXEC-02: Remove duplicate ATRPeriod from G.13 Category 7
    Keep: The declaration in Category 5 (Lot Sizing context)
    Remove: The duplicate in Category 7 (Indicator Integration)
    Verify: grep -c "input int ATRPeriod" → exactly 1 result

  EXEC-03: Remove duplicate EnableDynamicTP from G.13 Category 7
    Keep: The declaration in Category 4 (Exit Engine context)
    Remove: The duplicate in Category 7
    Verify: grep -c "input bool EnableDynamicTP" → exactly 1 result

  EXEC-04: Remove bare BreakthroughThreshold → keep HedgeBreakthroughThreshold
    Verify: grep "BreakthroughThreshold" | grep -v "Hedge" → 0 results

  EXEC-05: Remove ALL MQL4 syntax from all merged files
    ┌──────────────────────────────────────────────────────────────────┐
    │  Replace:  OP_BUY          →  ORDER_TYPE_BUY                    │
    │            OP_SELL         →  ORDER_TYPE_SELL                   │
    │            OP_BUYSTOP      →  ORDER_TYPE_BUY_STOP               │
    │            OP_SELLSTOP     →  ORDER_TYPE_SELL_STOP              │
    │            OP_BUYLIMIT     →  ORDER_TYPE_BUY_LIMIT              │
    │            OP_SELLLIMIT    →  ORDER_TYPE_SELL_LIMIT             │
    │            OrderSelect(    →  PositionSelectByTicket(            │
    │            OrderProfit()   →  PositionGetDouble(POSITION_PROFIT) │
    │            OrderLots()     →  PositionGetDouble(POSITION_VOLUME) │
    │            OrderOpenPrice()→  PositionGetDouble(POSITION_PRICE_OPEN)│
    │            OrderMagicNumber()→ PositionGetInteger(POSITION_MAGIC)│
    │            ArrowColor:     →  [DELETE this field entirely]       │
    │  Verify: grep -E "OP_BUY|OP_SELL|ArrowColor" → 0 results       │
    └──────────────────────────────────────────────────────────────────┘

27.2 RUNTIME-CRASH FIXES (EXEC-06 through EXEC-10)
════════════════════════════════════════════════════

  EXEC-06: Fix B3-004 double-label and insert BrokerCommission
    Problem: Merged-01 B3 section has B3-004 labeling two different params
    Fix:
      B3-004: DailyLossLimitPct (percentage-based daily limit — correct)
      B3-005: MaxSpread (move here)
      B3-006: INSERT BrokerCommission here (new, was missing)
    Verify: Count B3 params → exactly 6

  EXEC-07: Fix MaxSpread validator range (2 locations in Merged-04)
    Line 3745: if(MaxSpread < 2 || MaxSpread > 20) → if(MaxSpread < 0 || MaxSpread > 50)
    Line 8755: same fix
    Verify: grep "MaxSpread > 20" → 0 results

  EXEC-08: Apply global pipSize formula throughout all merged files
    ┌──────────────────────────────────────────────────────────────────┐
    │  Add to OnInit() FIRST (before any price calculations):          │
    │  double pipSize = (_Digits==5||_Digits==3) ? _Point*10 : _Point;│
    │                                                                  │
    │  Replace everywhere else:                                        │
    │  GridSpacing * _Point        →  GridSpacing * pipSize            │
    │  TakeProfit * _Point         →  TakeProfit * pipSize             │
    │  BounceDistance * _Point     →  BounceDistance * pipSize         │
    │  HedgeBreakthroughPips*_Point→  HedgeBreakthroughPips * pipSize  │
    │  Verify: grep "GridSpacing \* _Point" → 0 results               │
    └──────────────────────────────────────────────────────────────────┘

  EXEC-09: Remove conflicting breakeven formula from Merged-04 (~line 1246)
    Old formula: fires on FALL (wrong for BUY — directionally inverted)
    Keep: directional peak-tracking formula (ExitEngine.mqh pattern)
    Verify: old formula absent; peakFavorablePrice in GridPosition struct present

  EXEC-10: Wire Sharpe ratio calculation
    Problem: adaptiveReview.weekSharpe field declared but never populated
    Fix: Add ONE LINE at end of G3.01 review function:
      adaptiveReview.weekSharpe = Perf_GetSharpeRatio();
    Location: After all G3.01 metrics are collected, before applying changes
    Verify: grep "weekSharpe.*=.*Sharpe\|Perf_GetSharpe" → 1 result

27.3 PARAMETER INSERTIONS (EXEC-11 through EXEC-13)
═════════════════════════════════════════════════════

  EXEC-11: Insert all 38 missing parameters using CANONICAL SHORT NAMES
    B2 additions: ScanM15, ScanM30, ScanH1, ScanH4, ScanD1,
                  MinTouchesRequired, EnablePatternDetection,
                  EnableVolumeConfirmCheck, VolumeThresholdPercent,
                  EnableTrendBooster, TrendBoosterMultiplier
                  (ATRPeriod = cross-reference only, already exists)
    B3 additions: MaxDrawdownPercent (before B3-002), BrokerCommission (after B3-005)
    B4 additions: MagicNumber, MaxSlippage, TradeComment, ServerTimezone,
                  DaylightSavingAdjust, LogLevel, LogToFile, BackupIntervalHours,
                  ExportPath, AutoProfileLoad, DayResetHour, EnableHighRiskGridMode,
                  EnableExtremeRiskGridMode (NEW — needed for L17–L20)
    B5 additions: PushNotifications, EmailAlerts, AlertOnTradeOpen, AlertOnTPHit,
                  AlertOnSLHit, AlertOnBreakeven, AlertOnDailyLimit
    B7 additions: All 8 adaptive + SemiAutoMode params
    B8 additions: All 13 protection/recovery params
    B9 additions: All 6 export params

  EXEC-12: Insert B6 External AI parameters (B6-001 through B6-013 equivalent)
    EnableExternalAI, AIProviderPrimary, AIProviderSecondary,
    AnthropicAPIKey, OpenAIAPIKey, GeminiAPIKey, OllamaEndpoint,
    OllamaModel, MaxAPICallsPerDay, MaxAPIBudgetUSD_Daily,
    APICallCooldownMinutes, OnlyCallOnHighConfidence, AIModelName

  EXEC-13: Insert B7-EXT adaptive tuning bounds (9 params)
    TP_ADAPTIVE_MIN, TP_ADAPTIVE_MAX, GRID_ADAPTIVE_MIN, GRID_ADAPTIVE_MAX,
    ATRGridFactor_Adaptive, AdaptiveGlobalOverride, AutoResumeDailyReset,
    RevertWinRateDropPct, RevertPFDropRatio

27.4 NAMING CANONICALIZATION (EXEC-14)
════════════════════════════════════════

  Grep-replace throughout ALL merged files:
    MinTouchCount         → MinTouchesRequired
    ScanTimeframeM15      → ScanM15
    ScanTimeframeM30      → ScanM30
    ScanTimeframeH1       → ScanH1
    ScanTimeframeH4       → ScanH4
    ScanTimeframeD1       → ScanD1
    MinConfidence         → MinConfidenceThreshold
    ATRMultiplier         → ATRLotMultiplier
    VolumeThresholdPct    → VolumeThresholdPercent
    BreakthroughThreshold → HedgeBreakthroughThreshold (where Hedge context)

  Verify each: grep "[old name]" → 0 results

27.5 ANALYSIS ENGINE FIXES (EXEC-15 and EXEC-16 — Defer to Week 10)
═════════════════════════════════════════════════════════════════════

  These do NOT block trading modules — defer to Week 10 sprint.

  EXEC-15: Expand 5 ellipsis instances in Part 07A/07B
    Part 07A: lines 1083, 1849, 4131, 6116
    Part 07B: line 26428
    Verify: grep "\.\.\." PART-FOUNDATION-03*.md → 0 results

  EXEC-16: Replace all 87 {PLACEHOLDER} uppercase tokens in Part 07A
    Use ERR-001 mapping table from Gap Closure Baseline
    Template: {CURRENT_PRICE} → actual price var reference
    Verify: grep "{[A-Z_]{3,}}" PART-FOUNDATION-07A → 0 results

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 28 — UPDATE ENGINE (PATCH SYSTEM — UNIQUE v5.0)       ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

28.1 PURPOSE
═════════════

  Deploy parameter overrides WITHOUT recompiling EA
  Developer mandate (Command.txt): "future update engine facility by inject
  update or any bug fix, instead of complete full coding to overcome bug"

28.2 FILE FORMAT
════════════════

  Location: MQL5/Files/SK_STOP_BOT/patches/sk_ea_*_bNNNNNN.patch
  Naming:   Build number suffix (e.g., sk_ea_v5_b20260420.patch)
  Format:   KEY=VALUE per line, # for comments
  Example:
    # Emergency hotfix: tighten spread limit
    MaxSpread=3
    # Reduce lot size for volatile market
    LotSize=0.03
    # Increase confidence threshold
    MinConfidenceThreshold=75

28.3 DISCOVERY AND APPLICATION
════════════════════════════════

  UE_FindLatestPatch():
    Scans patches/ folder for all sk_ea_*.patch files
    Extracts build number from filename
    Returns path to highest build number (most recent patch)

  UE_LoadPatch():
    Reads KEY=VALUE pairs into g_PatchEntries[256] array
    Entries override g_P_* effective cache on startup

  Runtime reads (code-exact pattern):
    UE_GetPatchDouble("LotSize", LotSize)   → returns patched value or fallback
    UE_GetPatchInt("MaxSpread", MaxSpread)
    UE_GetPatchBool("EnableTrendBooster", EnableTrendBooster)

  Module tracking:
    UE_RegisterModule(name, version) → registers in g_Modules[SK_MAX_MODULES]
    UE_PrintRegistry() → logs all 20 modules with patch status on startup

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

END OF PART 4 — CONTINUES IN PART 5
Next: 12-Week Sprint Roadmap (Day-by-Day) | QA Framework (Complete) |
      Backtest Matrix (All 10 Runs) | MT5 Deployment | Historical Conflicts

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
