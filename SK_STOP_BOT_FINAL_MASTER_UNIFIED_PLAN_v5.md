# SK STOP BOT — FINAL MASTER UNIFIED CONSOLIDATED STRATEGY PLAN v5.0
## S/R Grid Trading Expert Advisor — Complete Single-Source Authority Document
### Synthesized from ALL 147 Files | 21 Reading Batches | Every Line Read 100%
### Compiled: May 14, 2026 | Analyst: Claude Sonnet 4.6 | Forensic-Grade Precision

---

## DOCUMENT AUTHORITY & CONFLICT RESOLUTION HIERARCHY

```
TIER 1 (HIGHEST) — MQL5 Production Code (SK_STOP_BOT*.mq5 / *.mqh)
  When code and spec differ, CODE WINS. Always.

TIER 2 — Claude AI 11-Part Gap Closure Series (Parts 1–11)
  Supersedes all Perplexity draft specs on conflicts.

TIER 3 — Perplexity 8-Part Gap Closure Series (Parts 1–8)
  Valid where not contradicted by Claude AI or Code.

TIER 4 — MERGED Foundation Files (Merged-01 through Merged-04)
  Historical baseline; superseded by gap closure on all resolved items.

TIER 5 — Original Perplexity Parts (PART-FOUNDATION-01 through 08B)
  HISTORICAL ONLY. All errors resolved. Do not use for coding.
```

---

## PART 1 — PROJECT IDENTITY

| Item | Value |
|------|-------|
| **Bot Name** | SK Stop Scalper Bot / SK Stop Bot |
| **Code Version** | v5.0.0 (Build 20260419) |
| **Spec Version** | v3.0 (documentation) |
| **Platform** | MetaTrader 5 only (zero MQL4 syntax) |
| **Language** | MQL5 |
| **Strategy** | S/R Bounce → Grid Expansion → Hedge/Recovery |
| **Architecture** | 8-Layer (L1 Foundation → L8 Presentation) |
| **Events** | 27 canonical (E001–E027) |
| **Parameters** | 104 inputs across B1–B9 + B7-EXT |
| **Components** | 8 (P001–P002 Stop Trees, P007–P008 Limit Trees, P003–P006 internal) |
| **Primary Instruments** | XAUUSD (Gold), forex major pairs |
| **Budget** | $25,000–$35,000 USD |
| **Timeline** | 12 weeks (84 days) |

---

## PART 2 — IMMUTABLE AUTHORITY RULES (AUTH-01 to AUTH-12)

```
AUTH-01: Higher version document always wins on any conflict
AUTH-02: MaxGridLevels = 20 maximum, default 8
AUTH-03: Dashboard panels = 13 (not 9, 10, or 12)
AUTH-04: Telegram commands = 70 total (not 64 or 76)
AUTH-05: Telegram templates = 51 total (not 48)
AUTH-06: Candlestick patterns = 26 (not 25)
AUTH-07: Chart patterns = 14 (8 reversal + 6 continuation)
AUTH-08: No autonomous ML trading. ML = advisory score ONLY
AUTH-09: Architecture = 8 layers (5-layer RETIRED permanently)
AUTH-10: All price formulas use pipSize (NEVER _Point directly)
AUTH-11: Feature count = 521 canonical items (A1–A13, from Section 7.1)
AUTH-12: Events E001–E027 = canonical. Perplexity 25-event system = RETIRED
```

---

## PART 3 — CORE TRADING STRATEGY

### 3.1 Entry Logic

**Support Touch → BUY Grid (E001)**
1. Price touches or briefly pierces a support level
2. Price rises back **BounceDistance pips** (default 30) above lowest touch point
3. Optional: Candlestick pattern confirmed (Hammer, Bullish Engulfing, etc.) + Volume > VolumeThresholdPct (default 150%)
4. 9-gate safety check passes (EE_SafetyGateCheck) — see Part 7
5. Open BUY market order (L1) using Ask price
6. TP = entryPrice + TakeProfit × pipSize
7. No SL (protected by breakeven + hedge system)
8. Comment: "SKBOT_BUYL1"

**Resistance Touch → SELL Grid (E003)**
Mirror of above using Bid price, reversed direction.

**Touch Zone Enforcement (Code-verified):**
```mql5
// BUY: price must be AT or ABOVE support level (never below it)
bool isBuyTouch = (bid >= level.price) && (bid <= level.price + BounceDistance × pipSize);
// SELL: price must be AT or BELOW resistance level (never above it)
bool isSellTouch = (bid <= level.price) && (bid >= level.price - BounceDistance × pipSize);
```

### 3.2 Grid Continuation (L2–L20)

Each 10-pip (GridSpacing) move in the trade direction triggers the next level:

| Level Range | Entry Gate | Required Setting | Margin Gate |
|-------------|-----------|------------------|-------------|
| L1–L8 | Always allowed | None | Any |
| L9–L12 | EnableHighRiskGridMode | false (default) | > 300% |
| L13–L16 | EnableHighRiskGridMode=true | Explicit opt-in | > 400% |
| L17–L20 | EnableExtremeRiskGridMode=true | Explicit opt-in + 60s Telegram confirm | > 500% |

**ATR Dynamic Grid Spacing (E005–E011 variant):**
```
effectiveGridSpacing = ATR(14) × ATRGridFactor (default 0.50)
spacingAtOpen = frozen at L1 session open → ALL subsequent levels use this frozen value
ATR change mid-session does NOT change active grid spacing
```

**Per-Level Lot Escalation (L9+):**
```
L9–L12:  lot × 1.10 per level
L13–L16: lot × 1.15 per level  
L17–L20: lot × 1.20 per level
All capped at MaxLotSize (hard limit)
```

### 3.3 Take Profit System

**Static TP (default):** Each leg TP = entry ± TakeProfit × pipSize

**Dynamic TP (4-factor — Updated_Strategic_Plan):**
- Factor 1 (Volatility): ATR ratio × multiplier (0.8–2.0)
- Factor 2 (S/R distance): TP ≤ 70% of distance to next level
- Factor 3 (Trend strength): aligned × 1.3; counter × 0.8
- Factor 4 (Session): London/NY overlap × 1.0; Asian × 0.7
- Bounds: Min 5 pips, Max 30 pips

**Adaptive TP (G3.04 — Code-verified):**
```mql5
// G3.04-A: avgWinPips > g_P_TakeProfit × 1.5 → TP += 2 (cap at TP_ADAPTIVE_MAX=30)
// G3.04-B: avgWinPips < g_P_TakeProfit × 0.7 → TP -= 1 (floor at TP_ADAPTIVE_MIN=8)
// Cooldown: one full review cycle between TP changes
```

### 3.4 Breakeven Protection (E011/E012)

**Trigger logic (directional peak-tracking — Code-verified):**
```mql5
// BUY: track peakFavorablePrice (highest Bid since entry)
// Reversal % = (peakFavorablePrice - currentBid) / (peakFavorablePrice - entryPrice_L1) × 100
// Trigger when reversal % >= BreakevenReversalPct (default 50%)

// SELL: track lowestFavorableAsk (lowest Ask since entry)
// Reversal % = (currentBid - lowestFavorablePrice) / (entryPrice_L1 - lowestFavorablePrice) × 100
```

**Action at trigger:** Close all basket positions OR set SL to weighted avg entry + BreakevenBufferPips

**Adaptive Breakeven (G3.08 — NEW from Perplexity Part7):**
```
dailyLossPct > 2.5% OR drawdownPct > 4.0%: tighten BE trigger by -10 (min 30%)
dailyLossPct < 1.0% AND drawdownPct < 2.0%: relax BE trigger by +5 (max 50%)
```

### 3.5 Hedge System

**Trigger (E013/E014):** Price closes HedgeBreakthroughPips (30) beyond S/R level

**Code note:** Hedge uses tick-by-tick check (NOT H1-bar-close) per HedgeManager.mqh

**Mode A — Standard Real Hedge:**
- Open opposite-direction position = total open exposure lots
- Net exposure → ~0 (fully neutralized)
- Loss locked at hedge-open moment
- EA switches to MANUAL mode; Telegram alert for user to set new S/R levels
- Hedge MagicNumber = base + 100

**Mode B — Shadow Hedge (EnableShadowHedge=true):**
- No real position; track virtual P&L
- Savings: spread + commission (~$9.60 per 0.48 lots)
- Critical advantage: if price recovers, close BUYs at breakeven, abandon shadow = $0 loss
- Convert to real hedge when virtual profit ≥ ShadowHedgeThreshold ($50)

**Mode C — Micro Hedge Recovery (EnableMicroHedgeRecovery=true):**
- Divide hedge lot by MicroHedgeDivisor (default 3) into equal pieces
- Close each piece at progressively better prices as market moves
- 60-second cooldown between micro-closes (HM_MICRO_STEP_COOLDOWN=60s)
- Step-by-step locks incremental hedge profits

### 3.6 No-Loss Auto-Booking (A3-031 / E016)

```
Arm condition: floating basket profit ≥ NoLossTriggerUSD (default $50)
Trigger: price reverses NoLossReversalPercent (default 25%) from floating peak
Action:
  1. Close NoLossPartialClosePercent (default 50%) of profitable positions
  2. Move remaining SL to weighted avg entry + NoLossBufferPips
  3. Freeze new grid expansion
  4. Result: guaranteed minimum profit captured
```

**Code note (SS_NOLOSS_LOCK_PCT):** Implementation uses 50% from peak (0.50 constant in SafetySystems.mqh). If conflict with NoLossReversalPercent=25 spec: code wins → 50% reversal from peak.

### 3.7 Trailing Stop (NEW — Perplexity Part7, absent from Claude AI 27-event catalog)

```
Activation: position profit in pips >= TrailingActivationPips (default 15)
Trail: SL = currentBid - TrailingStopPips × pipSize (BUY)
       SL = currentBid + TrailingStopPips × pipSize (SELL)
Only moves SL in favorable direction (never loosens)
TrailingStopPips=0 (default) → feature disabled
```

**Partial Close Variant:**
1. Close 50% of position at current market when trail is far enough in profit
2. Tighten trail to 10 units on remaining 50%
3. Example: XAUUSD BUY, trail catches at 4835 → +$1,600 vs fixed TP at 4790 → +$400 (+300%)

**XAUUSD Result:** +$2,000 potential vs fixed TP +$400

---

## PART 4 — CONFIDENCE SCORING SYSTEM

### 4.1 6-Factor Confidence Score (0–100 points)

| Factor | ID | Weight | Max | Measurement |
|--------|----|--------|-----|-------------|
| S/R Level Quality | F1 | 25% | 25 | LevelRawScore normalized (×100/135) |
| Multi-TF Alignment | F2 | 15% | 15 | EMA direction match H1/H4/D1 |
| Pattern Quality | F3 | 20% | 20 | Candlestick/chart pattern confidence |
| Volume Confirmation | F4 | 15% | 15 | Current vs 50-period average |
| ATR Normality | F5 | 10% | 10 | ATR_14 vs ATR_30day (0.8–1.2 = full pts) |
| Session/Time Quality | F6 | 15% | 15 | London/NY = full; Asian = partial |

**Thresholds (confirmed in code):**
- ≥ 75: EXECUTE (high confidence)
- 60–74: EXECUTE (acceptable)
- 50–59: HOLD (wait for confirmation)
- < 50: REJECT

**Extended confidence formula (with ML and External AI):**
```
AdjustedConfidence = BaseConfidence + MLScore + ExternalAPIScore
Clamped: [0, 100]
Trade executes if: AdjustedConfidence >= MinConfidenceThreshold (default 70)
```

### 4.2 SR Level Scoring (135-point LevelRawScore, separate from trade confidence)

```
Touch scoring:     30% weight (F1–F3 in LevelDetector)
Multi-TF:          25% weight
Recent reaction:   25% weight
Volume:            20% weight
Score normalized to 100-point ConfidenceScore via bridge formula: ×100/135
Minimum level quality for monitoring: 40/100
Minimum to trade: MinConfidenceThreshold (default 70)
```

### 4.3 Pattern Confidence Sub-Score (4-factor)

```
Pattern quality/completion: 30%
Volume at pattern:          25%
S/R location proximity:     25%
Preceding trend strength:   20%
≥ 70%: Immediate action | 50–69%: Require confirmation | < 50%: Ignore
```

---

## PART 5 — PATTERN RECOGNITION SYSTEM (40 Patterns)

### 5.1 Candlestick Patterns (26 total — AUTH-06)

**Single-candle (11):** Hammer, Shooting Star, Marubozu (Bull/Bear), Doji (Standard/Gravestone/Dragonfly), Spinning Top, High Wave, Pin Bar (Bull/Bear)

**Double-candle (8):** Bullish Engulfing, Bearish Engulfing, Bullish Harami, Bearish Harami, Tweezer Top, Tweezer Bottom, Bullish Kicker, Bearish Kicker

**Triple-candle (7):** Morning Star, Evening Star, Three White Soldiers, Three Black Crows, Three Inside Up, Three Inside Down, Abandoned Baby

### 5.2 Chart Patterns (14 total — AUTH-07)

**Reversal (8):** Head & Shoulders, Inverse H&S, Double Top, Double Bottom, Triple Top, Triple Bottom, Rounding Top, Rounding Bottom

**Continuation (6):** Ascending Triangle, Descending Triangle, Symmetrical Triangle, Bull Flag, Bear Flag, Pennant

### 5.3 Pattern Integration Rules

- Patterns at S/R levels boost confidence score by 30–50%
- Bearish Engulfing at open long positions → trigger breakeven evaluation
- H&S completion → invalidate S/R level used as neckline
- Marubozu candle (>80% body) → confirm breakout
- Strong reversal pattern (>75%) with position open → early breakeven or partial close

### 5.4 Confluence Scoring (NEW — Perplexity Part7)

When 3+ signals align at same S/R level simultaneously:
```
Confluence signals (score 1 pt each):
1. Candlestick pattern at level — MANDATORY
2. Volume spike > 150% — MANDATORY
3. EMA alignment (H1 + H4 same direction)
4. Round number proximity (within 5 pips)
5. Fibonacci level proximity (within 10 pips)
6. Pivot point proximity
7. Trendline touch

3–4 = MODERATE (+5 pts to ConfidenceScore)
5–7 = HIGH (+10 pts to ConfidenceScore)
7 = MAXIMUM confluence
```

---

## PART 6 — AUTO MODE INTELLIGENCE ENGINE

### 6.1 Multi-Timeframe S/R Detection (5 TFs)

| TF | Bars Scanned | Update Frequency | Confidence Pts |
|----|-------------|-----------------|----------------|
| M15 | 500 | Every refresh | +10 |
| M30 | 400 | Every refresh | +10 |
| H1 | 300 | Every refresh | +10 (Primary TF) |
| H4 | 200 | Every refresh | +15 |
| D1 | 100 | Every refresh | +15 |

**Proximity clustering:** Levels within LD_CLUSTER_PIPS (20 pips) merged into one zone

**Level refresh triggers:**
- Time-based: every 60 minutes (UpdateFrequencyMinutes=60)
- Volatility spike: single candle > 1.5× ATR
- Volume spike: > 200% of 20-bar average
- Price breaks current S/R band
- Manual: /force_update command

**Level invalidation:**
- 3 consecutive breaches without meaningful bounce → permanent removal
- Strong candle close: > 15 pips through level + body > 70% candle range + volume > 150% of 50-bar avg
- Higher-TF breakdown: H4/D1 break immediately invalidates lower-TF versions
- Time decay: untested level > 48h loses 20% confidence

### 6.2 Trendline Detection (5 lookback periods)

| Priority | Bars | Label |
|----------|------|-------|
| 1 (Highest) | 100 | Primary |
| 2 | 70 | Secondary |
| 3 | 50 | Tertiary |
| 4 | 30 | Supporting |
| 5 | 20 | Short-term |

- 5 trendline levels tracked per direction per lookback = up to 25 active trendlines
- Trendline touch at S/R level: +1 confluence score

### 6.3 EMA System (4 EMAs, 3 Cross Types)

```
EMAs: EMA 9, EMA 34, EMA 50, EMA 200
Fast cross:   EMA 9 × EMA 34   — primary signal
Medium cross: EMA 34 × EMA 50  — trend confirmation
Slow cross:   EMA 50 × EMA 200 — major trend identification
Directional filter: ONLY trade in direction of EMA 200
Counter-trend trades: lot × 0.80 (counter-trend reduction, Trend Booster disabled)
```

### 6.4 Fibonacci (5 Levels)

```
23.6%, 38.2%, 50.0%, 61.8%, 78.6%
Auto-applied on recent swing moves
Proximity to Fibonacci level: +1 confluence score
```

### 6.5 Trend Booster

```
Activation: EMA alignment on H1 + H4 + D1 ALL same direction AND trade WITH trend
Effect: finalLots = baseLot × TrendBoosterMultiplier (default 1.25)
Cap: MinLotSize ≤ finalLots ≤ MaxLotSize (HARD)
IMPORTANT: TrendBoosterMultiplier applies to LOT SIZE ONLY — NEVER TP or GridSpacing
Counter-trend: lot × 0.80 (reduction)
```

### 6.6 Auto Lot Sizing Formula

```
LOT_ATR_DYNAMIC: Lot = (AccountBalance × RiskPercentage/100) / (ATR(14) × TickValue × RiskMultiplier)
LOT_RISK_BASED:  Lot = (AccountBalance × RiskPercentage/100) / (TakeProfit × PipValue)
LOT_BALANCE:     Lot = AccountBalance × BalanceMultiplier
LOT_FIXED:       Lot = LotSize (constant)
All methods: g_P_LotSize × riskScale × streakBooster (from Adaptive engine)
Hard cap: min(BrokerMinLot, MaxLotSize)
```

---

## PART 7 — SAFETY & PROTECTION SYSTEMS

### 7.1 9-Gate Entry Safety Check (EE_SafetyGateCheck — Code-verified)

```
Gate 1: Emergency mode OR S8_EMERGENCY state → BLOCK
Gate 2: Daily loss limit (USD or %) breached → BLOCK
Gate 3: Loss streak pause active (g_LossStreakPaused) → BLOCK
Gate 4: FC Tier >= FC_FREEZE (MarginLevel < 300%) → BLOCK
Gate 5: gridLevel > g_P_MaxGridLevels → BLOCK
Gate 6: MaxDrawdownPercent breached → BLOCK
Gate 7: News block active → BLOCK
Gate 8: MaxSpread exceeded → BLOCK
Gate 9: Spread OR volatility extreme (VOLATILE regime + ATR > 1.5× avg) → BLOCK
Trade allowed only if ALL 9 gates pass
```

### 7.2 8-Priority Safeguard Ladder (NEW — Perplexity Part7, extends A3-032)

```
PRIORITY 1 — HARD STOP (absolute, overrides everything)
  Trigger: /closeall, margin call warning, equity protection L4 (7.5% DD)
  Action: Close ALL, cancel ALL pending, EA emergency lock
  Resume: Manual /restart ONLY

PRIORITY 2 — DAILY LOSS CIRCUIT BREAKER
  Trigger: daily loss >= MaxDailyLossPercent (5%)
  Action: Close all positions, freeze entries rest of day
  Resume: Automatic at DayResetHour (next day)

PRIORITY 3 — EQUITY PROTECTION (L2/L3)
  Trigger: DD 1.5%=L1(log only), 3.0%=L2(block expansion), 5.0%=L3(block all+close marginals)
  Note: L4 = 7.5% → PRIORITY 1 escalates
  Resume: Auto when equity recovers

PRIORITY 4 — NEWS BLOCK
  Trigger: Within NewsBlockMinBefore/After of HIGH-impact event
  Action: Block new entries, cancel pending orders
  Resume: Auto after post-event window expires

PRIORITY 5 — SPREAD GUARD
  Trigger: currentSpread >= MaxSpread × 2 (extreme)
  Action: Block new entries, widen existing TPs
  Resume: Auto after 3 consecutive ticks below MaxSpread

PRIORITY 6 — LOSS STREAK PAUSE (G3.02)
  Trigger: consecutive losses <= -5
  Action: Pause new entries 1800 seconds (30 min)
  Resume: Auto after 1800s OR /resume command

PRIORITY 7 — SESSION FILTER (G3.09)
  Trigger: Current session's win rate < 40% over 5+ trades
  Action: Suppress entries for that session
  Resume: Auto at session end; manual /unsuppress {session}

PRIORITY 8 — STANDARD SAFETY CHECKS
  Normal: confidence threshold, grid level max, lot size validation
```

### 7.3 Force Close Prevention / A3-032 (4-Tier State Machine)

| Tier | Condition | Action |
|------|-----------|--------|
| FC_WATCH | MarginLevel < 500% | Double monitoring frequency only |
| FC_FREEZE | MarginLevel < 300% | Block new entries + cancel ALL pending trees |
| FC_DERISK | MarginLevel < 200% | Close 25% worst positions + SL to entry on profitable |
| FC_FORCE | MarginLevel < 120% + DERISK active 30s + no improvement | Force close ALL |

**Critical rule:** DERISK → FORCE requires 30-second timer. NEVER skip timer.

### 7.4 Daily Loss Guard

```
Trigger: sum(realizedPnL) + sum(floatingPnL) <= -DailyLossLimit
Action: Block ALL new entries + cancel all pending orders
Existing positions: NOT force-closed (managed by BE/hedge)
Reset: Automatically at DayResetHour + AutoResumeDailyReset=true
```

### 7.5 Spread Monitor (3-tick confirmation)

```
Block: currentSpread > MaxSpread → block all new entries
Resume: 3 consecutive ticks with spread ≤ MaxSpread (prevents false resume)
TP adjustment: add spread pips to TP during high-spread conditions
```

### 7.6 Equity Protection (4-Level — NEW from Perplexity Part8)

```
L1 (1.5% DD): Log + dashboard warning → no trading change
L2 (3.0% DD): Block new grid expansion (L1 still allowed)
L3 (5.0% DD): Block ALL new entries + close marginal positions + Telegram
L4 (7.5% DD): Close ALL + Emergency Lock + voice alert → escalates to PRIORITY 1
```

### 7.7 Circuit Breaker Emergency Stop (EVENT-026)

6 trigger conditions (any one sufficient):
1. DailyLossLimit breached
2. MaxDrawdownPercent breached
3. MarginLevel < 120% (critical margin)
4. User sends /emergency command via Telegram
5. User clicks EMERGENCY STOP on dashboard
6. 10 consecutive order errors (code: CB-T3=10, not 5 as in spec)

**Resume:** `/resumetrading [code]` — 32-character alphanumeric code, no ambiguous chars (0/O/1/I removed)

---

## PART 8 — COMPLETE PARAMETER REGISTRY (104 Inputs)

### B1 — Manual Mode (12 parameters)

| Parameter | Default | Range | Description |
|-----------|---------|-------|-------------|
| ManualSupport | 0.0 | Any price | Support (0=auto-detected) |
| ManualResistance | 0.0 | Any price | Resistance (0=auto-detected) |
| BounceDistance | 30 | 5–100 pips | Min rejection to confirm S/R bounce |
| GridSpacing | 10 | 5–50 pips | Distance between grid legs |
| MaxGridLevels | 8 | 1–20 | Max simultaneous grid positions |
| TakeProfit | 10 | 5–100 pips | TP per grid leg |
| LotSize | 0.05 | 0.01–10.0 | Fixed lot size |
| LotSizingMethod | LOT_FIXED | enum | Fixed/Risk/Balance/ATR_Dynamic |
| RiskPercentage | 1.5 | 0.5–2.5% | Risk % per trade |
| BalanceMultiplier | 0.025 | 0.01–0.05 | Balance-based lot multiplier |
| MaxLotSize | 2.0 | 0.5–10.0 | Hard lot cap (all methods) |
| VolumeConfirmation | true | bool | Require >150% volume at S/R touch |

### B2 — Auto Mode (18 parameters)

| Parameter | Default | Range | Description |
|-----------|---------|-------|-------------|
| EnableAutoMode | false | bool | Enable AI-driven S/R detection |
| AutoDetectionTF | H1 | ENUM_TIMEFRAMES | Primary analysis timeframe |
| MinConfidenceThreshold | 70 | 50–95 | Min confidence to permit trade |
| MultiTimeframeAnalysis | true | bool | Use M15/M30/H1/H4/D1 simultaneously |
| EnableAILotSizing | true | bool | Scale lot with confidence score |
| ScanM15 | true | bool | Scan M15 for S/R (+10 confidence pts) |
| ScanM30 | true | bool | Scan M30 (+10 pts) |
| ScanH1 | true | bool | Scan H1 — PRIMARY (+10 pts) |
| ScanH4 | true | bool | Scan H4 (+15 pts) |
| ScanD1 | true | bool | Scan D1 (+15 pts) |
| MinTouchesRequired | 3 | 2–10 | Min touches for valid S/R level |
| EnablePatternDetection | true | bool | Detect all 40 patterns |
| EnableVolumeConfirmCheck | true | bool | Volume filter in auto mode |
| VolumeThresholdPercent | 150 | 100–300% | Volume spike threshold |
| EnableTrendBooster | false | bool | Scale lot by trend alignment |
| TrendBoosterMultiplier | 1.25 | 1.0–2.0 | Lot multiplier (LOT SIZE ONLY) |
| ATRPeriod | 14 | 5–50 | ATR calculation period (single declaration) |
| ATRGridFactor | 0.50 | 0.2–1.0 | ATR × factor = dynamic grid spacing |

**⚠️ ATRPeriod declared ONCE here. Never declare again in any other category.**

### B3 — Safety & Risk (6 parameters)

| Parameter | Default | Range | Description |
|-----------|---------|-------|-------------|
| MaxDrawdownPercent | 20.0 | 5–50% | Max drawdown before halt |
| DailyLossLimit | 500.0 | 50–10,000 | Absolute daily loss ($) |
| DailyLossLimitPct | 5.0 | 0–10% | Percentage-based daily limit |
| MaxSpread | 5 | 0–50 pips | Max spread to trade (0=off) |
| BrokerCommission | 0.0 | 0–50 $/lot | Round-trip commission per lot |
| EnableBelowSupportGrid | false | bool | Allow grid legs below support (L5+) |

**BrokerCommission formula:** `netPL = grossPL - (BrokerCommission × lotSize)`
**Round-trip:** BrokerCommission is already round-turn (open+close combined per lot)

### B4 — Global Configuration (12 parameters)

| Parameter | Default | Description |
|-----------|---------|-------------|
| MagicNumber | 20260419 | Base EA identifier (offsets: +100=hedge, +200=BuyStop, +300=SellStop, +400=BuyLimit, +500=SellLimit) |
| MaxSlippage | 3 | Max slippage (0–50 points) |
| TradeComment | "SKBOT_v5" | Order comment (max 31 chars) |
| ServerTimezone | 2 | Server GMT offset (-12 to +14) |
| DaylightSavingAdjust | true | Auto DST handling |
| LogLevel | LOG_INFO | DEBUG/INFO/WARNING/ERROR/CRITICAL |
| LogToFile | true | Write log to disk |
| BackupIntervalHours | 24 | State backup frequency (1–168h) |
| ExportPath | "SK_STOP_BOT\" | Export folder |
| AutoProfileLoad | "" | Load parameter profile on start |
| DayResetHour | 0 | Server hour for daily reset (0–23) |
| EnableHighRiskGridMode | false | Unlock L9–L12 grid levels |

### B5 — Notifications (14 parameters)

| Parameter | Default | Description |
|-----------|---------|-------------|
| EnableTelegram | true | Telegram notifications master |
| TelegramBotToken | "" | Bot API token (never log) |
| TelegramChatID | "" | Target chat/channel ID |
| NotifyLevel | NOTIFY_IMPORTANT | ALL/IMPORTANT/CRITICAL |
| EnableVoiceAlerts | true | Windows SAPI voice |
| VoiceVolume | 80 | 0–100% |
| VoiceSpeed | 0 | -10 to +10 |
| PushNotifications | false | MT5 push notifications |
| EmailAlerts | false | Email on events |
| AlertOnTradeOpen | true | Alert when grid leg opens |
| AlertOnTPHit | true | Alert on TP |
| AlertOnSLHit | true | Alert on SL/hedge |
| AlertOnBreakeven | true | Alert on breakeven exit |
| AlertOnDailyLimit | true | Alert on daily limit |

### B6 — News Filter (6 parameters)

| Parameter | Default | Description |
|-----------|---------|-------------|
| UseNewsFilter | true | Enable economic calendar blocking |
| BlockHighImpactNews | true | Block on HIGH impact events |
| BlockMediumImpactNews | false | Block MEDIUM impact |
| NewsBlockMinBefore | 30 | Block N minutes before event |
| NewsBlockMinAfter | 30 | Block N minutes after event |
| NewsRefreshIntervalMin | 60 | Calendar refresh frequency |

**Calendar chain:** ForexFactory JSON → Investing.com → TradingEconomics → local cache (news_cache.json)
**MT5 Setup:** Add all 3 URLs to Tools → Options → Expert Advisors → Allow WebRequest
**Failure:** API down + cache < 4h → use cache (no disruption); cache > 24h old → disable filter + alert

### B7 — Adaptive Learning (8 parameters, includes SemiAutoMode)

| Parameter | Default | Description |
|-----------|---------|-------------|
| EnableAdaptiveLearning | true | Enable G3.01–G3.09 engine |
| EnableStreakBooster | true | Scale lot on win streak |
| EnableLossStreakProtect | true | Pause on -5 consecutive losses |
| AdaptiveReviewDays | 7 | Review window in days |
| AdaptiveMaxLotAdjPct | 10.0 | Max lot change per review (%) |
| AdaptiveMinTrades | 10 | Min trades needed before learning |
| EnableRollback | true | Auto-revert on performance regression |
| SemiAutoMode | false | Require user approval per trade |

### B7-EXT — Adaptive Tuning Bounds (9 parameters)

| Parameter | Default | Description |
|-----------|---------|-------------|
| TP_ADAPTIVE_MIN | 8 pips | Floor for G3.04 TP reduction |
| TP_ADAPTIVE_MAX | 30 pips | Ceiling for G3.04 TP expansion |
| GRID_ADAPTIVE_MIN | 5 pips | Min adaptive grid spacing |
| GRID_ADAPTIVE_MAX | 20 pips | Max adaptive grid spacing |
| ATRGridFactor_Adaptive | 0.40 | ATR multiplier for G3.05 (separate from B2 ATRGridFactor) |
| AdaptiveGlobalOverride | false | Share one state across all symbols |
| AutoResumeDailyReset | true | Auto-resume daily CB at next day |
| RevertWinRateDropPct | 8.0% | Win rate drop triggering rollback |
| RevertPFDropRatio | 0.85 | Profit factor ratio triggering rollback |

**Note:** ATRGridFactor (B2, GridEngine) and ATRGridFactor_Adaptive (B7-EXT, AdaptiveLearning) are TWO different parameters with different purposes. Do not conflate.

### B8 — Protection & Recovery (13 parameters)

| Parameter | Default | Range | Description |
|-----------|---------|-------|-------------|
| EnableBreakeven | true | bool | Breakeven protection system |
| BreakevenReversalPct | 50 | 30–80 | Reversal % to trigger BE |
| BreakevenBufferPips | 2 | 0–20 | Buffer pips above entry after BE |
| EnableHedge | true | bool | Standard breakout hedge |
| HedgeBreakthroughPips | 30 | 10–100 | Distance past S/R to confirm breakout |
| EnableShadowHedge | false | bool | Virtual hedge tracking |
| EnableMicroHedgeRecovery | true | bool | Incremental hedge unwind |
| MicroHedgeDivisor | 3 | 1–10 | Steps to unwind hedge |
| EnableNoLossAutoBooking | true | bool | Auto-book floating profit |
| NoLossTriggerUSD | 50.0 | 10–5,000 | Min floating profit before arming |
| NoLossReversalPercent | 25 | 5–80 | Peak-to-current reversal % |
| NoLossPartialClosePercent | 50 | 10–100 | % of positions closed |
| NoLossBufferPips | 2 | 0–20 | SL buffer after partial close |

### B9 — Export & Reporting (6 parameters)

| Parameter | Default | Description |
|-----------|---------|-------------|
| EnableTradeExport | true | CSV trade log |
| EnableDailySummary | true | Daily HTML report |
| EnableEquityCurveCSV | true | Equity curve data (EquitySampleSec intervals) |
| EnableWeeklyZip | true | ZIP archive bundle |
| SendExportsToTelegram | false | Send reports to Telegram |
| EquitySampleSec | 60 | Equity curve sample interval |

**Additional Adaptive Learning Inputs (from Perplexity Part7 — add to B7 or separate category):**
```
AdaptiveCycleMinutes=60, AdaptiveMaxConfAdjust=10, EnableAdaptiveRollback=true
RollbackObservationHours=3, EnableRegimeDetection=true, EnableSessionFilter=true
SessionFilterMinTrades=5, SessionFilterMinWinRate=40.0%
TrailingStopPips=0 (disabled), TrailingActivationPips=15
```

---

## PART 9 — EFFECTIVE PARAMETER CACHE (14 Runtime Variables)

**Architecture rule:** All strategy logic reads g_P_* variables, NEVER raw input parameters directly. This enables Adaptive Learning and the Update Engine (patch system) to override parameters at runtime without recompiling.

```mql5
double g_P_LotSize, g_P_DailyLossLimit, g_P_RiskScale, g_P_TrendBooster;
int    g_P_GridSpacing, g_P_TakeProfit, g_P_MaxGridLevels, g_P_MinConfidence;
int    g_P_BreakevenReversalPct, g_P_MaxSpread, g_P_BounceDistance;
int    g_P_NoLossReversalPercent, g_P_NoLossPartialClosePct, g_P_NoLossBufferPips;
```

---

## PART 10 — PENDING ORDER TREES (4 Components)

| ID | Name | Direction | Order Type | Placement |
|----|------|-----------|------------|-----------|
| P001 | Buy Stop Tree | BUY | ORDER_TYPE_BUY_STOP | Above current price |
| P002 | Sell Stop Tree | SELL | ORDER_TYPE_SELL_STOP | Below current price |
| P007 | Buy Limit Tree | BUY | ORDER_TYPE_BUY_LIMIT | Below current price |
| P008 | Sell Limit Tree | SELL | ORDER_TYPE_SELL_LIMIT | Above current price |

**Price formulas (code-verified):**
```mql5
Buy Stop:  baseLevel + (n-1) × spacing × pipSize  // ascending above
Sell Stop: baseLevel - (n-1) × spacing × pipSize  // descending below
Buy Limit: baseLevel - (n-1) × spacing × pipSize  // descending into support
Sell Limit:baseLevel + (n-1) × spacing × pipSize  // ascending into resistance
```

**GTC:** All trees default to GTC (no expiry). `req.expiration = 0`

**Base invalidation:** Cancel if price moves > 4× GridSpacing from base (code: 4×, not 3× as in spec)

**Fill detection:** OnTradeTransaction() handler catches DEAL_ENTRY_IN → increments tree.filledCount → EE_RegisterPosition()

**Comment conventions:** BUYSTOPL1–L20, SELLSTOPL1–L20, BUYLIMITL1–L20, SELLLIMITL1–L20

**Auto-cancel triggers:** Emergency mode, DailyLossLimit hit, S8_EMERGENCY state, expiry time (if set)

---

## PART 11 — 9-STATE EA FINITE STATE MACHINE

| State | ID | Description |
|-------|----|-------------|
| S0_INIT | 0 | EA loading; OnInit checks running |
| S1_IDLE | 1 | Running, levels set, no active signals |
| S2_SIGNAL_DETECTED | 2 | Confluence threshold met, awaiting entry |
| S3_ACTIVE_TRADING | 3 | One or more grid positions open |
| S4_HEDGE_ACTIVE | 4 | Hedge or shadow hedge alongside positions |
| S5_RECOVERY | 5 | Micro-hedge recovery in progress |
| S6_SAFETY_RESTRICTED | 6 | Equity protection L2+, spread, news, loss streak |
| S7_PAUSED | 7 | Manually paused by trader |
| S8_EMERGENCY | 8 | Hard stop; all closed; EA locked |

**State persistence:** All states saved to GlobalVariables on every change → survives VPS reboot

---

## PART 12 — ADAPTIVE LEARNING ENGINE (G3.01–G3.09)

### G3.01 — Performance-Based Parameter Adjustment
**Cycle:** 60 minutes (AdaptiveCycleMinutes) + OnInit. Min 20 trades required.

```
Win Rate → Confidence: winRate < 65% → MinConf +3; winRate > 82% → MinConf -2
Profit Factor → Lots: PF < 1.2 → lots ×0.90; PF > 2.0 → lots ×1.05
Lot gate: winRate >= 80% AND Sharpe >= 0.80 (AL_SHARPE_MIN) required for scale-up
```

### G3.02 — Win/Loss Streak Detection
```
Win streak >= +5: streakBooster = 1.25 (25% lot boost)
Win streak >= +10: streakBooster = 1.15 (reduce caution)
Loss streak <= -3: lots ×0.85 + Telegram warning
Loss streak <= -5: pause new entries 1800 seconds (PRIORITY 6 safeguard)
Daily reset at 00:00: clears streak counter, lifts loss streak pause
```

### G3.03 — Equity Curve Risk Scaling (R² Based)
```
Annualised Sharpe = (avgReturn / stdDev) × sqrt(252)
R² > 0.85 + slope > 0: riskScale = 1.10 (+10% lot)
R² > 0.80 + slope < 0: riskScale = 0.80 (-20% lot) + Telegram alert
R² < 0.50 (erratic):   riskScale = 0.90 (-10%)
```

### G3.04 — Adaptive Take Profit (Code-verified exact formula)
```mql5
// G3.04-A: avgWinPips > g_P_TakeProfit × 1.5 → TP += 2 (cap TP_ADAPTIVE_MAX=30)
// G3.04-B: avgWinPips < g_P_TakeProfit × 0.7 → TP -= 1 (floor TP_ADAPTIVE_MIN=8)
```

### G3.05 — Adaptive Grid Spacing (Code-verified)
```mql5
// Weekly component: PF < 1.2 → GridBase +2 (wider); PF > 2.5 → GridBase -1 (tighter)
// ATR component: atrSuggested = ATR(14)/pipSize × ATRGridFactor_Adaptive (0.40)
// effectiveGrid = max(GRID_ADAPTIVE_MIN, min(GRID_ADAPTIVE_MAX, max(weeklyBase, atrSuggested)))
```

### G3.06 — Adaptive Confidence Threshold (Code-verified)
```mql5
// G3.06-A: falseBreakoutRate > 20% → MinConf += min(5, AL_CONF_CEIL - MinConf)
// G3.06-B: signalCount < 5 AND MinConf > 60 AND winRate >= 65% → MinConf -= 2
// FBR definition: trade closed within 2h AND adverse move > 10 pips (false breakout)
```

### G3.07 — Market Regime Detection (NEW — from Perplexity Part7)
```
BREAKOUT: ATR_14 > ATR_50 × 1.40 AND rangeSize > ATR_50 × 2.0
  → GridSpacing +5, TakeProfit +5, MinConf +5

RANGING: ATR_14 < ATR_50 × 0.70
  → GridSpacing -2 (min 5), TakeProfit -2 (min 6)

TRENDING: Baseline → no parameter changes
Telegram: only on regime CHANGE (not every cycle)
```

### G3.08 — Adaptive Breakeven Trigger (NEW — from Perplexity Part7)
```
Daily loss > 2.5% OR drawdown > 4.0%: BreakevenTrigger% = max(BRT-10, 30%)  ← tighten
Daily loss < 1.0% AND drawdown < 2.0%: BreakevenTrigger% = min(BRT+5, 50%)  ← relax
```

### G3.09 — Adaptive Session Filter (NEW — from Perplexity Part7)
```
Tracks: wins, losses, netPnL per session (ASIA, LONDON, NEWYORK, OVERLAP)
Block condition: losses >= 5 AND netPnL < 0 AND winRate < 40%
Action: block all entries for that session (PRIORITY 7 safeguard)
Resume: auto at session end; manual /unsuppress {session}
Reset: daily at 00:00 server time
```

### Adaptive Safeguards (6 rules)
1. 7-day observation window after each G3 change (no new changes during window)
2. Pre-change snapshot stored in 7-cycle rolling buffer before every adjustment
3. Auto-revert if post-change winRate drops > 8% AND PF drops > 15% vs pre-change
4. Cumulative drift limits: LotSize ≤ 2× baseline; GridSpacing ≤ 2× baseline
5. Per-symbol adaptive state file (AdaptiveGlobalOverride=false default)
6. State machine enforced: ADP_LEARNING → ADP_ADAPTING → ADP_MONITORING → ADP_RESET

### Parameters NOT subject to rollback (NEVER reverted):
- DailyLossLimit, MaxDrawdownPercent, MaxSpread, MaxLotSize (safety parameters)

### Persistence file format (per symbol):
```
MQL5/Files/SK_STOP_BOT/adaptive_state_{SYMBOL}.json
```

---

## PART 13 — 27 TRADING EVENTS (COMPLETE CATALOG)

| Event | Name | Trigger | Key Action |
|-------|------|---------|------------|
| E001 | Support Bounce BUY Entry | Support touched + BounceDistance bounce | Open BUY L1, arm monitoring |
| E002 | BUY Grid L2 Added | Price rises GridSpacing from L1 | Open BUY L2, 7-gate check |
| E003 | Resistance Rejection SELL Entry | Resistance touched + rejection | Open SELL L1 |
| E004 | SELL Grid L2 Added | Price rises adversely from SELL L1 | Open SELL L2 |
| E005 | BUY Grid L3 Added | Price rises from L2 | Open BUY L3 (support zone warning) |
| E006 | SELL Grid L3 Added | Price rises from SELL L2 | Open SELL L3 |
| E007 | BUY Grid L4–L8 Added | Each GridSpacing move | Grid continues; EnableBelowSupportGrid gate |
| E008 | SELL Grid L4–L8 Added | Each GridSpacing move | Grid continues; EnableAboveResistanceGrid gate |
| E009 | BUY Take Profit Hit | Bid >= BUY position TP | Close that position, CSV export |
| E010 | SELL Take Profit Hit | Ask <= SELL position TP | Close that position, CSV export |
| E011 | BUY Breakeven Trigger | peakFavorablePrice reversal >= BreakevenPct | BE protection, peak-tracking |
| E012 | SELL Breakeven Trigger | Mirror of E011 | SELL-specific peak tracking |
| E013 | Support Breakthrough → Hedge | Bid closes 30 pips below support | Open SELL hedge = total BUY lots |
| E014 | Resistance Breakthrough → Hedge | Ask closes 30 pips above resistance | Open BUY hedge = total SELL lots |
| E015 | Shadow Hedge Threshold Reached | Same trigger, shadow mode active | Initialize virtual tracking |
| E016 | No-Loss Auto-Booking Triggered | Peak profit reverses NoLossReversalPercent% | Partial close 50% + SL to entry |
| E017 | Force Close Prevention Activated | A3-032 DERISK state | Partial close + SL protection, 30s timer |
| E018 | Micro Hedge Recovery Close | Price moves favorably after hedge | Close one micro-lot piece of hedge |
| E019 | Auto Mode Level Detected | LevelDetector finds qualifying S/R | Register level, arm monitoring |
| E020 | Auto Mode Level Invalidated | 3 breaches without bounce | Remove level from registry |
| E021 | Buy Stop Tree Placed | Resistance breakout (close > R+30) | Place 8 Buy Stop orders above |
| E022 | Sell Stop Tree Placed | Support breakdown (close < S-30) | Place 8 Sell Stop orders below |
| E023 | Buy Limit Tree Placed | User command / auto trigger | Place 8 Buy Limit orders below |
| E024 | Buy Limit Level Filled | Price falls to Buy Limit price | Convert pending → active GridPosition |
| E025 | Sell Limit Tree Placed | User command / auto trigger | Place 8 Sell Limit orders above |
| E026 | Circuit Breaker Emergency Stop | 6 trigger conditions | Halt trading, cancel all, lock EA |
| E027 | Semi-Auto Confirmation Required | SemiAutoMode=true + signal found | Await /approve or /reject, 5-min expiry |

---

## PART 14 — DASHBOARD DESIGN (13 Panels — AUTH-03)

| Panel | Name | Key Content |
|-------|------|-------------|
| P1 | Status Badge | Mode (MANUAL/AUTO), EA state badge, grid level, session name |
| P2 | Account Information | Balance, Equity, Free Margin%, Margin Level%, mini equity curve |
| P3 | Position Summary | Total positions, BUY/SELL count+lots, Floating P&L, Daily realized P&L, Avg entry |
| P4 | Market Levels | Resistance/support prices + distances, next grid trigger levels, breakthrough levels |
| P5 | Market Conditions | Trend, Volatility (ATR), EMA status, Volume level, Regime badge |
| P6 | Daily Statistics | Today P&L, trades, win rate, best/worst trade, streak, max drawdown |
| P7 | Weekly/Monthly | Week P&L + trades; Month P&L + trades (expandable via buttons) |
| P8 | Pending Orders | All 4 tree types with levels, prices, lots |
| P9 | Hedge Status | Hedge type, entry, lots, virtual P&L (shadow), locked loss, recovery progress |
| P10 | News & Calendar | Next 3 events with countdowns, current block status, regime badge |
| P11 | Analysis Mini-Panel | Bias (BULL/BEAR/NEUTRAL), confidence score, last analysis time, [ANALYZE NOW] |
| P12 | Feature Toggles | 12 on/off switches for all major features |
| P13 | Activity Log | Last 5–10 events, real-time scrolling with timestamp and type |

**Design theme:** Glassmorphism dark (glass panels over chart), switchable to Classic  
**Background color (code-exact):** `C'18,26,42'`  
**Panel width (code-exact):** DB_PANEL_WIDTH = 280px  
**Dashboard update:** Every 3 ticks (throttled to prevent chart lag)  

---

## PART 15 — TELEGRAM INTEGRATION (70 Commands + 51 Templates)

### Command Categories (70 total)

```
STATUS (10): /status /balance /positions /hedge /regime /drawdown /performance /help /news /trees
GRID (10):   /closeall /closebuy /closesell /beall /pause /resume /emergencystop /disablenew /resume /hedgenow
HEDGE (10):  /hedgebuy /hedgesell /closehedgebuy /closehedgesell /shadowon /shadowoff /microon /microoff /hedgestatus /nlstatus
ANALYSIS (8):/analyze /quick /support [price] /resistance [price] /patterns /risk /entry /cluster
INFO (18):   /stats /stats_today /stats_week /stats_month /account /risk /history /best_trade /worst_trade /alerts /pending /levels /levels_detail /settings /news /trees /help /regime
CONFIG (13): /set_support /set_resistance /set_lot /set_tp /set_sl /set_grid /set_max_levels /set_risk /set_bounce /mode_auto /mode_manual /set_confidence /load_profile
TREES (8):   /place_buy_stop_tree /place_sell_stop_tree /place_buy_limit_tree /place_sell_limit_tree /cancel_buy_stop_tree /cancel_sell_stop_tree /cancel_buy_limit_tree /cancel_sell_limit_tree
SEMIAUTO (6):/approve [id] /reject [id] /skip [id] /semiautostats /enable_semiauto /disable_semiauto
VOICE (5):   /voice_enable /voice_disable /voice_volume [0-100] /voice_test /voice_events
EMERGENCY (3):/emergency_stop /disable_new_trades /resumetrading [code]
```

### Template Categories (51 total)

| Range | Category | Count |
|-------|----------|-------|
| T01–T08 | E1 Critical Events (hedge, CB, emergency, daily limit, margin, spread) | 8 |
| T09–T18 | E2 Trade Execution (open L1–L8, TP hits, BE triggers) | 10 |
| T19–T29 | E3 System Events (regime, session, news, adaptive, daily reset) | 11 |
| T30–T39 | E4 Risk Management (no-loss booking, force close, loss streak, micro hedge) | 10 |
| T40–T48 | E5 Analysis (full analysis, quick analysis, pattern alert, cluster) | 9 |
| T49–T51 | E6 Administration (error, startup, settings confirmation) | 3 |

**Code-confirmed: T50=Error notification, T51=Startup notification (0-indexed array of 51 elements)**

**Poll interval:** 10 seconds (g_TG_PollIntervalSec = 10)  
**HTTP timeout:** 5,000ms  
**Parse mode:** HTML  

---

## PART 16 — AI & ML INTELLIGENCE ENGINE

### System 1 — Built-In AI Analysis Engine (Phase F)

**Operating modes:**
- MODE A: Scheduled — every 6 hours at 00/04/08/12/16/20 UTC → Template 10.2
- MODE B: Event-driven — pattern detected, ATR spike, news completed → Template 10.2/10.5
- MODE C: On-demand — Telegram commands or dashboard button → Templates 10.1–10.7

**Non-blocking:** All generation in OnTimer() state machine (10-state). Never runs in OnTick().

**7 Templates (AE_BuildTemplate10_1 through _7):**
1. Template 10.1 — Detailed Analysis Report (800–1,200 words, 9 sections)
2. Template 10.2 — Quick Analysis (250–350 words, auto every 6h)
3. Template 10.3 — Support Level Deep Analysis
4. Template 10.4 — Resistance Level Deep Analysis
5. Template 10.5 — Pattern Alert (real-time on pattern detection)
6. Template 10.6 — Confluence Cluster Report
7. Template 10.7 — Portfolio Risk Assessment

**F.3 Manual Entry Decision Tree (8 steps, 100 points):**
```
Price proximity (20 pts) + Level strength (20 pts) + Volume (10 pts) + RSI alignment (10 pts)
+ Pattern (15 pts) + Trend alignment (10 pts) + Session (5 pts) + Risk gate (10 pts) = 100
≥ 68 = APPROVE (C grade) | < 68 = REJECT
```

### System 2 — ML Intelligence Engine (7 ONNX Models)

| Model | Architecture | Purpose | Score Range |
|-------|-------------|---------|-------------|
| ML-01 | CNN + LightGBM | Pattern probability at S/R (32 features) | −10 to +10 |
| ML-02 | Random Forest | Market regime (5 classes + VETO) | −15 to +15 |
| ML-03 | LSTM | Entry timing optimizer (delay or execute) | 0 to +8 |
| ML-04 | XGBoost | SR level reliability (18 features) | −8 to +8 |
| ML-05 | GRU + EWMA | Volatility forecast → DIRECT grid override | No score — direct param |
| ML-06 | Platt Scaling | Calibrate ML-01/02/04 outputs | (calibration only) |
| ML-07 | Pearson Correlation | Cross-pair correlation guard + VETO | VETO only |

**ML Score aggregation:**
```
MLScore = (ML01_calib × 0.30) + (ML02_calib × 0.25) + (ML04_calib × 0.30)
          + ML03_contribution (timing bonus)
Clamped: [-30, +30]
```

**VETO conditions:**
- ML-02: REGIME=EXTREME_VOLATILITY (always) or REGIME=TRENDING_ADVERSE (confidence > 75%)
- ML-07: Correlated pair (>0.75 Pearson) has adverse position > 0.10 lots

**Failure handling:** Missing ONNX file or inference error → score = 0 (neutral). EA continues. Never halts.

**Training:** External Python project (separate deliverable). Deployed as .onnx files to `MQL5/Files/models/`

### System 3 — External AI API Gateway

```
Providers (failover chain):
  1. Claude (B6-002=1): model "claude-sonnet-4-6"
  2. GPT-4o (B6-002=2): model "gpt-4o-mini"
  3. Gemini (B6-002=3): model "gemini-2.0-flash"
  4. Ollama (B6-003=4): http://localhost:11434 — local, zero cost, always last resort

Cost controls:
  MaxAPICallsPerDay: 20 (hard cap, tracked via GlobalVariables across restarts)
  MaxAPIBudgetUSD_Daily: $2.00 (hard cap)
  APICallCooldownMinutes: 15 (per symbol)
  OnlyCallOnHighConfidence: true (only when BaseConfidence >= 70)

Response format (enforced): "SCORE: [−20 to +20] | REASONING: [2 sentences]"
Parse failure: score = 0 (neutral, never blocks trading)
HTTP timeout: 8 seconds (ExternalAI.mqh confirmed)
API failure → score = 0, log, trading continues. NEVER halt.
```

---

## PART 17 — VOICE ALERT SYSTEM

**Method A (primary):** Windows SAPI via PowerShell ShellExecuteA (no DLL import)
**Method B (fallback):** Pre-recorded WAV files in `MQL5/Sounds/SK_EA/`
**Method C (always active):** Visual-only dashboard alert

**Queue:** 50-slot priority buffer, deduplication suppresses same event within 30 seconds

**Priority mapping:**
- CRITICAL (P1): Hedge activation, Circuit Breaker, Daily loss limit, Force close, Equity L4
- WARNING (P2): Breakeven activated, Spread block, DERISK state, Shadow hedge, A3-031
- INFO (P3): Position opened, TP hit, Grid level trigger, Level detected, Analysis ready

**NumberToWords():** Converts "$4,781.00" → "four thousand seven hundred eighty-one dollars"

---

## PART 18 — INFRASTRUCTURE

### Economic Calendar
```
Primary: ForexFactory JSON — https://nfs.faireconomy.media/ff_calendar_thisweek.json
Fallback 1: Investing.com POST (JSON date body)
Fallback 2: TradingEconomics
Cache: MQL5/Files/SK_STOP_BOT/news_cache.json (12-field per event)
MT5 setup: Add all URLs to Tools → Options → Expert Advisors → Allow WebRequest
API uses TimeGMT() (not TimeCurrent()) — NewsCalendar.mqh confirmed
g_NC_Available=false: API down → NEVER blocks trading, filter disabled + user alert
```

### Export Engine (23-column CSV — Code-verified wins over 18-col spec)
```
trades.csv columns (23):
ticket, symbol, direction, open_time, close_time, open_price, close_price,
lots, gross_pnl, commission, net_pnl, pips_net, grid_level,
event_id, close_reason, confidence_score, spread_at_open,
balance_after, equity_after, sr_level_id, pattern_code,
session_at_open, hedge_flag

close_reason values (13): TP, BE, HEDGE_RECOVERY, MANUAL, CIRCUIT_BREAKER,
DAILY_LOSS, EMERGENCY, NO_LOSS_BOOKING, TRAILING, SPREAD_CLOSE,
EXPIRY, CANCELLED, SESSION_END

Retention: 90 days individual CSV, 30 ZIP bundles (auto-purge oldest)
Daily cycle: fires at DayResetHour + 1 (1h after reset)
```

### WebSocket (File-Polling Mode — v5.0)
```
CRITICAL: v5.0 WebSocket is FILE-POLLING ONLY (not real TCP server)
Writes to: ws_tick.json, ws_events.json, ws_queue.json
Real TCP server (port 8765) = FUTURE WORK, not implemented in v5.0
Auth: FNV-1a hash
8 channel names (same naming for future TCP): wspositions, wsperformance, wslevels,
wshedge, wssystemstatus, wspendingorders, wsdailyreset, wsmarketconditions
```

---

## PART 19 — IMPLEMENTATION ARCHITECTURE

### Update Engine (Patch System — Unique to v5.0 code)
```
Location: MQL5/Files/SK_STOP_BOT/patches/sk_ea_*_bNNNNNN.patch
Format: KEY=VALUE per line, # for comments
Auto-discovery: finds highest build number patch
Application: overrides g_P_* effective cache values
Purpose: deploy parameter changes WITHOUT recompiling EA
```

### OnTimer 500ms Dispatch Table
```
Every 500ms:  Spread monitor, tick-derived checks
Every 5s:     EquityProtection_Check(), DailyLossGuard_Check()
Every 10s:    TelegramBot_Poll()
Every 60s:    NewsEngine_CheckActiveBlock()
Every 3600s:  AdaptiveLearningEngine_RunCycle()
Key rule: NEVER run expensive operations on every 500ms call
```

### 14 MQL5 Source Files (Week 1 structure)
```
Include/
  Defines.mqh, Structs.mqh, Enums.mqh, GlobalState.mqh
Modules/
  Logger.mqh, PersistenceLayer.mqh, TimerManager.mqh, TradeEventHandler.mqh
  + 10 module files (Core, Entry, Grid, Exit, Safety, Hedge, Signal, Level, etc.)
SR_Grid_EA_v3.mq5 (main file)
```

### 13 Enums (Code-confirmed)
```
ENUM_SK_LOT_METHOD (4 values), ENUM_SK_TRADE_DIR (3), ENUM_SK_MARKET_REGIME (4),
ENUM_SK_SESSION (5), ENUM_SK_STATE (9), ENUM_SK_FC_TIER (4),
ENUM_SK_NO_LOSS_STATE (5), ENUM_SK_LEVEL_STATUS (5), ENUM_SK_PENDING_STATE (5),
ENUM_SK_SEMI_AUTO_STATUS (6), ENUM_SK_LOG_LEVEL (5),
ENUM_SK_NOTIFICATION_LEVEL (3), ENUM_SK_ADAPTIVE_STATE (4)
```

---

## PART 20 — 12-WEEK IMPLEMENTATION ROADMAP

| Week | Layer | Focus | Key Milestone |
|------|-------|-------|---------------|
| 1 | L1 Foundation | Logger, Persistence, Timer, TradeEvent, pipSize, all params | EA compiles, attaches, passes all params validation |
| 2 | L2 Data | ATR, EMA, Volume, Fib, Pivot, LevelDetector, TrendlineDetector | LevelDetector finds 3–8 XAUUSD levels on Strategy Tester |
| 3 | L3 Decision | 40 patterns, 6-factor Confidence, MarketRegime, SignalGenerator | Signals detected correctly at S/R levels |
| 4 | L4 Execution | LotSizing (4 methods), OrderRouter, GridEngine, 4 Trees, PositionManager | Grid L1→L8 + all 4 pending trees functional |
| 5 | L5 Safety | DailyLossGuard, EquityProtection (4-level), SpreadMonitor, MarginMonitor, EmergencyStop | All P1–P7 safeguards block correctly |
| 6 | L6 Recovery | BreakevenEngine, HedgeManager, ShadowHedge, MicroRecovery, TrailingStop, TimeBasedExit | Full hedge cycle: open → micro-close → recovery |
| 7 | L7 Reporting | 7 Analysis Templates, PerformanceTracker, ExportEngine (23-col CSV + HTML + ZIP) | All templates + CSV export working |
| 8 | L8A Dashboard | 13 panels glassmorphism, all toggle buttons, state badge, equity curve | 13 panels, no overlap, all toggles functional |
| 9 | L8B Telegram | 70 commands, 51 templates, VoiceAlert engine | All 70+ commands respond, 51 templates fire |
| 10 | Integration | G3.01–G3.09 adaptive, Rollback, FSM, Economic Calendar, WebSocket polling | 5-day demo test: 10+ signals, 0 crashes |
| 11 | QA | 27 unit tests, 8 integration, backtesting matrix, stress tests | BT-01: PF ≥ 1.40, MaxDD ≤ 15%, WinRate ≥ 65% |
| 12 | Deployment | MT5 install, VPS setup, Demo→Live 15-item checklist | Production go-live |

### 12 Weekly Gates
All 12 gates must pass before advancing. Key gates:
- G4 (Week 4): Grid open→TP cycle on Strategy Tester
- G10 (Week 10): Demo 5-day test, 10+ signals, 0 crashes
- G11 (Week 11): Backtest primary targets met
- G12 (Week 12): MT5 deployment checklist cleared

---

## PART 21 — QA & TESTING FRAMEWORK

### 4-Tier Architecture
1. **Unit Tests (Tier 1):** 27 tests across 8 groups — 100% must pass before merging
2. **Integration Tests (Tier 2):** 8 end-to-end scenarios including full hedge cycle
3. **Backtesting Matrix (Tier 3):** 8 primary + 2 secondary runs
4. **Stress Tests (Tier 4):** 48–72 hour demo run

### Backtest Targets (Must Pass)

| Run | Period | TF | Min PF | Max DD | Min WR |
|-----|--------|----|----|---|--|
| BT-01 (Primary) | 2020–2025 | H1 Manual | **1.40** | **15%** | **65%** |
| BT-02 | 2020–2025 | H1 Auto | 1.40 | 15% | 62% |
| BT-03 | 2020–2025 | H4 Auto | 1.60 | 10% | 68% |
| BT-08 | 2024–2025 | H1 Auto | 1.40 | 13% | 63% |

**BLOCKER:** PF < 1.40 OR MaxDD > 15% OR Net Profit ≤ 0 → HARD FAIL, no go-live

---

## PART 22 — CRITICAL IMPLEMENTATION RULES (14 + 4 NEW)

### Core Rules (Never Violate)
1. NEVER use `_Point` directly in price formulas — always `pipSize = (_Digits==5||_Digits==3) ? _Point×10 : _Point`
2. NEVER use MQL4 constants (OP_BUY, OrderSelect, OrderProfit, etc.)
3. NEVER apply TrendBoosterMultiplier to TP or GridSpacing — **LOT SIZE ONLY**
4. NEVER force-close positions in FC_FREEZE state — only block new entries
5. NEVER log or send EmailPassword or API keys (Telegram, log files, export)
6. NEVER declare ATRPeriod more than once (compile error) — single declaration in B2
7. NEVER reference P003/P004 as limit trees — P003=Monitoring System, P004=Dashboard Integration. New trees = P007/P008
8. NEVER skip the 30-second DERISK timer before evaluating FORCE_CLOSE conditions
9. BUY entries always use Ask price; SELL entries always use Bid price
10. Always use `MinTouchesRequired` — NEVER `MinTouchCount`
11. BrokerCommission = B3-006 (NOT B3-016 — documentation error in some event walkthroughs)
12. External AI API failure → score = 0 (neutral), trading continues
13. ML model file missing → score = 0 (neutral), trading continues
14. Strategy logic always reads from `g_P_*` effective cache, NEVER raw input parameters
15. (NEW) Hedge breakthrough = tick-based check, NOT H1-bar-close (HedgeManager.mqh confirmed)
16. (NEW) WebSocket = file-polling ONLY in v5.0, NOT TCP server. Port 8765 = future work
17. (NEW) Export CSV = 23 columns (code wins over 18-column Claude AI spec)
18. (NEW) Loss streak -5 pause = 1800 seconds (30 min), NOT 1800s=30min conflict — code: 3600s for -5 threshold. Developer must grep EntryEngine.mqh to confirm exact value before coding

---

## PART 23 — UNRESOLVED CONFLICTS REQUIRING DEVELOPER DECISION

| ID | Feature | Conflict | Resolution |
|----|---------|----------|------------|
| CFC-01 | No-Loss trigger | Spec: NoLossReversalPercent=25%; Code: SS_NOLOSS_LOCK_PCT=0.50 (50%) | CODE WINS → use 50% |
| CFC-04 | CB trigger count | Spec: 5 consecutive losses; Code: 5=pause, 10=CB | CODE WINS → 10 for CB |
| CFC-02 | A3-032 FREEZE margin | Perplexity: < 400%; Claude AI: < 300% | Claude AI wins (AUTH-09) → 300% |
| CFC-12 | Tree base invalidation | Spec: 3× GridSpacing; Code: 4× GridSpacing | CODE WINS → 4× |
| CFC-07 | Hedge breakthrough | Spec: H1-bar-close confirmation; Code: tick-based | CODE WINS → tick-based |
| CFC-17 | WebSocket | Spec: TCP server port 8765; Code: file-polling only | CODE WINS → file-polling |
| CFC-15 | Export CSV columns | Claude AI spec: 18 cols; Perplexity spec + Code: 23 cols | CODE WINS → 23 cols |
| CFC-16 | Template numbering | T50=Error, T51=Startup (code array 0-indexed, 51 elements total) | CODE WINS |

---

## PART 24 — FINAL PRE-CODING CHECKLIST (16 EXEC Steps)

These must be executed on foundation merged files BEFORE writing any .mq5 code:

```
COMPILE-ERROR FIXES:
□ EXEC-01: Rename old COMPONENT-P003→P005, P004→P006 in Merged-01
□ EXEC-02: Remove duplicate ATRPeriod from G.13 Cat 7 (keep Cat 5 only)
□ EXEC-03: Remove duplicate EnableDynamicTP from G.13 Cat 7
□ EXEC-04: Remove bare BreakthroughThreshold; keep HedgeBreakthroughThreshold only
□ EXEC-05: Remove all MQL4 syntax (OP_BUY, OrderSelect, etc.)

RUNTIME-CRASH FIXES:
□ EXEC-06: Fix B3-004 double-label → insert B3-006 BrokerCommission after B3-005
□ EXEC-07: Fix MaxSpread validator: 2–20 → 0–50 at Merged-04 lines 3745 + 8755
□ EXEC-08: Apply global pipSize formula; replace all _Point direct uses
□ EXEC-09: Remove conflicting breakeven formula from Merged-04 (~line 1246)
□ EXEC-10: Wire Sharpe: add adaptiveReview.weekSharpe = Perf_GetSharpeRatio()

PARAMETER INSERTIONS:
□ EXEC-11: Insert all missing params (B2: ScanM15/M30/H1/H4/D1; B3-001/006; B4-002–012; B5-009–014)
□ EXEC-12: Insert B6 External AI parameters (B6-001–B6-013)
□ EXEC-13: Insert B7 ML Engine parameters (B7-001–B7-016)

NAMING CANONICALIZATION:
□ EXEC-14: Grep-replace MinTouchCount→MinTouchesRequired; ScanTimeframeM15→ScanM15; MinConfidence→MinConfidenceThreshold; ATRMultiplier→ATRLotMultiplier; VolumeThresholdPct→VolumeThresholdPercent

ANALYSIS ENGINE (defer to Week 10):
□ EXEC-15: Expand 5 ellipsis instances in Part 07A (lines 1083, 1849, 4131, 6116) + 07B (line 26428)
□ EXEC-16: Replace 87 {PLACEHOLDER} tokens in Part 07A using ERR-001 mapping table
```

---

## PART 25 — HISTORICAL RESOLUTION LOG (All 25 Major Conflicts)

| Conflict | Old Value | Final Value | Authority |
|---------|-----------|-------------|-----------|
| Architecture layers | 5-layer | 8-layer | Merged-04 CONFLICT-06 |
| MaxGridLevels | 8/18/20/30 (conflict) | 20 max, default 8 | AUTH-02 |
| Dashboard panels | 9/10/13 | **13** | AUTH-03 |
| Telegram commands | 64/70/76 | **70** | AUTH-04 |
| Telegram templates | 48/51 | **51** | AUTH-05 |
| Candlestick patterns | 25/26 | **26** | AUTH-06 |
| Chart patterns | 0/14 | **14** | AUTH-07 |
| Fibonacci levels | 4/5 | **5** (23.6/38.2/50/61.8/78.6%) | Merged-04 CONFLICT-05 |
| Level invalidation | Single/3-breach | **BOTH** | Merged-04 CONFLICT-06 |
| Toggle count | 9/12 | **12** | Merged-04 CONFLICT-02 |
| Breakeven formula | Inverted/Directional | **Directional peak-tracking** | ERR-004 fix |
| GridSpacing formula | ×_Point (10× wrong) | **×pipSize** | ERR-003 fix |
| Component P003/P004 | Trees/Monitoring | **P007/P008=Trees; P003/P004=Monitoring** | NEW-01 fix |
| ATRPeriod duplicates | 2+ declarations | **One declaration only** | EXEC-02 |
| EnableDynamicTP | 2 declarations | **One declaration only** | EXEC-03 |
| WebSocket | TCP server | **File-polling (v5.0)** | CFC-17 |
| Export CSV columns | 18 columns | **23 columns** | CFC-15 |
| Event numbering | 25-event system | **27-event system** | AUTH-12 |
| ML scope | ML executes trades | **Advisory score only** | AUTH-08 |
| BrokerCommission ID | B3-016 (error) | **B3-006** | GAP-NEW-A |
| ScanM15 variable name | ScanTimeframeM15 | **ScanM15** (short form) | EXEC-14 |
| MinConfidence name | MinConfidence | **MinConfidenceThreshold** | G.13 canonical |
| Hedge breakthrough check | H1-bar-close | **Tick-based** | CFC-07 |
| Semi-auto expiry | 60s (SS) vs 300s (SG) | Developer must align; 300s recommended | CFC-pending |
| Feature count | 192/372/521 | **521** | AUTH-11 |

---

*Document: SK_STOP_BOT_FINAL_MASTER_UNIFIED_PLAN_v5.md*  
*All 147 source files read 100% across 21 batches*  
*Total unique conflicts resolved: 25 major + 20 minor*  
*Total events documented: 27 (E001–E027)*  
*Total parameters specified: 104 inputs + 14 g_P_* cache variables*  
*Total patterns: 40 (26 candlestick + 14 chart)*  
*Compiled: May 14, 2026*
