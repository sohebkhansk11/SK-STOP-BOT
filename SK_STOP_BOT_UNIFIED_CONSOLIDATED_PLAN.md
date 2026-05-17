# SK STOP BOT — UNIFIED CONSOLIDATED STRATEGY PLAN v5.0
## S/R Grid Trading Expert Advisor — Complete Single-Source Reference
### Synthesized from All 147 Documents Across Strategy.txt, 1.md, 2.md, 3.md, Core_Consolidated_Plan, Foundation Parts 01–08B, MQL5 Source Code, Gap Closure Parts, Verification Reports

---

## HOW THIS DOCUMENT IS ORGANIZED

Every document in the project says essentially the same things in different ways, at different levels of detail, with different examples. This plan extracts what is **unique** from each source and presents **common** content **once** with the richest version. Where documents conflict, the MQL5 source code (the most recent, actual build) is taken as the final authority.

---

# PART 1 — PROJECT IDENTITY & CORE CONCEPT

**Name:** SK Stop Scalper Bot / SK Stop Bot  
**EA Version:** v5.0 (current MQL5 build) | Strategy version v3.0 (documentation)  
**Platform:** MetaTrader 5 only (MQL5 — zero MQL4 syntax)  
**Strategy type:** Support/Resistance Bounce → Grid Expansion → Hedge/Recovery  
**Modes:** Manual Mode + Auto Mode (AI-enhanced)  
**Architecture:** 8-Layer (L0 Foundation → L7 Presentation)  
**Events:** 27 canonical trading events (E001–E027)  
**Instruments:** Designed primarily for forex pairs and XAUUSD (Gold)  
**Timeline:** 10–20 weeks for complete development  

**Core philosophy in one sentence (from Strategy.txt, line 1–2):**  
*When price touches a resistance level and rejects 30 pips, activate SELL grid. When price touches a support level and bounces 30 pips, activate BUY grid. Each grid leg is spaced 10 pips with a 10-pip TP per leg.*

---

# PART 2 — COMPLETE TRADING STRATEGY

## 2.1 Entry Logic

### Resistance Touch → SELL Grid Activation
1. Price rises and touches (or briefly pierces) a predefined resistance level
2. Wait for price to fall back **30 pips** below the highest touch point (bounce confirmation distance; configurable 20–100 pips)
3. Optionally confirm with: candlestick pattern (Shooting Star, Bearish Engulfing, etc.) + volume > 150% of average
4. Open **SELL market order** (first grid leg L1) at current market price
5. Set TP = entry − 10 pips (configurable)
6. No hard stop loss (protected by breakeven + hedge system)

### Support Touch → BUY Grid Activation
1. Price falls and touches (or briefly pierces) a predefined support level
2. Wait for price to rise back **30 pips** above the lowest touch point
3. Optionally confirm with: candlestick pattern (Hammer, Bullish Engulfing, etc.) + volume > 150%
4. Open **BUY market order** (first grid leg L1)
5. Set TP = entry + 10 pips
6. No hard stop loss

## 2.2 Grid Continuation (L2–L8/L20)

After the first position opens, if price continues moving **in the entry direction** (favorable), each subsequent 10-pip move triggers the next grid leg automatically:

- BUY L2 = opened when price rises 10 pips above L1 entry
- BUY L3 = 10 pips above L2 entry
- … up to L8 (default) or L20 (configurable maximum)
- Each leg gets its own TP = entry + 10 pips
- All legs use the same lot size (unless progressive scaling enabled)
- TP hits close each individual leg; others remain open

**Grid levels and gates:**

| Level Range | Entry Condition | Required Setting |
|---|---|---|
| L1–L8 | Standard — always allowed | None |
| L9–L12 | Margin level ≥ 300% + no safety blocks | EnableHighRiskGridMode = false (default) |
| L13–L16 | EnableHighRiskGridMode = true + MarginLevel ≥ 400% | Explicit opt-in |
| L17–L20 | EnableExtremeRiskGridMode = true + MarginLevel ≥ 500% | Explicit opt-in + dashboard warning |

**ATR Dynamic Grid Spacing** (unique to gap closure docs):  
When EnableDynamicGrid = true:  
`effectiveGridSpacing = ATR(14) × ATRGridFactor`  
Default ATRGridFactor = 0.50 → at ATR $28.40 on XAUUSD: 14.20 pip grid (wider than fixed 10)

## 2.3 Take Profit Management

### Static TP (default)
Each leg's TP = entry ± TakeProfit pips (default 10)

### Dynamic TP Adjustment (unique to Updated_Strategic_Plan and 2.md)
4-factor automatic TP adjustment:  
- Factor 1 (Volatility): ATR ratio low → TP × 0.8; normal → TP × 1.0; high → TP × 1.5; extreme → TP × 2.0  
- Factor 2 (Distance to next S/R): if next level is closer than TP, reduce TP to 70% of that distance  
- Factor 3 (Trend strength): strong aligned trend → TP × 1.3; counter-trend → TP × 0.8  
- Factor 4 (Session): London/NY overlap → × 1.0; Asian/night → × 0.7  
- Min TP: 5 pips. Max TP: 30 pips. Applied to every new position  

### Dynamic TP Modification During Fast Markets (unique to Strategy.txt)
If price moves 20+ pips in one candle, adjust pending grid TPs by 5–10 pips to prevent over-shooting

## 2.4 Breakeven Protection

**Trigger condition:** Price moves favorably (toward TP) then reverses back by BreakevenReversalPct% (default 50%) of the total journey from the S/R level to the peak.

**Formula:**  
- BUY: distance from support to peak = Peak − Support  
- Reversal % = (Peak − Current) / (Peak − Support) × 100  
- If ≥ 50% → trigger breakeven

**Action at trigger:**  
- Close all positions at current market price (breakeven exit)  
- OR set SL to weighted average entry + NoLossBufferPips (entry protection mode)  
- Dashboard shows: saved potential loss vs actual loss

**Example (from Core_Consolidated_Plan):**  
- Support 1.0950, Peak 1.1018 → distance 68 pips  
- 50% reversal trigger at 1.0984 (34 pips from peak)  
- Positions closed, potential loss of −$367 reduced to −$165

## 2.5 Hedge System (Breakout Protection)

**Trigger:** Price breaks **30 pips below support** (for BUY grid) or **30 pips above resistance** (for SELL grid), confirming a genuine breakout rather than a temporary violation.

**Three hedge modes:**

### Mode A — Standard Real Hedge
- Open opposite-direction position equal to total open exposure
- BUY grid → open SELL 0.48 lots (equal to total BUY lots)
- Net exposure = 0.00 (fully neutralized)
- Loss locked at the level when hedge was opened
- Tag: "HEDGE_BREAKOUT"
- Switch EA to MANUAL mode, alert user for new S/R levels

### Mode B — Shadow Hedge (virtual tracking; EnableShadowHedge = true)
- No real position opened
- Track virtual P&L: what the hedge WOULD earn
- Cost saved: spread + commission (≈$9.60 for 0.48 lots)
- Key advantage: if price recovers to original BUY entries → close BUYs at breakeven, abandon shadow → $0 loss vs −$249.60 with real hedge
- If price continues adversely → optionally convert shadow to real hedge when virtual profit exceeds threshold

### Mode C — Micro Hedge Recovery (EnableMicroHedgeRecovery = true)
- After hedge opened, divide hedge lot into MicroHedgeDivisor pieces (default 3–6 pieces of 0.08 lots each)
- Close each piece at progressively better prices as market moves
- Example: Close 0.08 @ 1.0925 (+$8), Close 0.08 @ 1.0915 (+$16), etc.
- Locks incremental profits, reduces total locked loss progressively
- Recovery tracks: Total locked profit vs remaining locked loss

**Hedge combined P&L insight (unique to Core_Consolidated_Plan):**  
With standard hedge, loss remains exactly the same regardless of where price goes next. Only micro-closure or shadow-abandonment changes the net result.

## 2.6 No-Loss Auto-Booking (A3-031)

When floating basket profit exceeds **NoLossTriggerUSD** ($50 default) and then reverses by **NoLossReversalPercent** (25% default) from the peak:
1. Close **NoLossPartialClosePercent** (50% default) of profitable positions at market
2. Move remaining positions' SL to weighted average entry + buffer pips
3. Freeze new grid expansion
4. Result: guaranteed minimum profit captured even if full reversal occurs

## 2.7 Manual Mode vs Auto Mode

### Manual Mode
User sets support/resistance levels explicitly via:  
- EA input parameters at start  
- Dashboard button + price entry  
- Telegram: `/set_support 1.0950` / `/set_resistance 1.1150`

Configurable settings:  
LotSize, TP distance, Stop Loss distance (0=disabled), GridSpacing, MaxGridLevels, ManualResistance, ManualSupport, ShadowHedge toggle, MicroHedge toggle, BreakevenTrigger%, RejectionPips

### Auto Mode (EnableAutoMode = true)
EA detects S/R levels automatically using 5-layer intelligence:

**Layer 1 — Multi-Timeframe S/R Detection:**  
- Timeframes: M15, M30, H1, H4, D1 simultaneously  
- Pivot types: Classical + Fibonacci + Camarilla on all TFs  
- Proximity clustering: zones within 15–20 pips merged into one level  
- 500 bars historical depth per TF  

**Layer 2 — Trendline Detection:**  
- 5 lookback periods: 20, 30, 50, 70, 100 bars  
- Weight: 100-bar (Primary) > 70-bar (Secondary) > 50-bar (Tertiary) > 30-bar > 20-bar  
- 5 levels tracked per direction per lookback = up to 25 trendline levels active  

**Layer 3 — Fibonacci:**  
- Auto-applied on recent swing moves  
- Levels: 23.6%, 38.2%, 50.0%, 61.8%, 78.6%  

**Layer 4 — EMA System:**  
- EMA 9, 34, 50, 200  
- Fast cross (9×34) = primary signal  
- Medium cross (34×50) = trend confirmation  
- Slow cross (50×200) = major trend  
- Only trade in direction of EMA 200 (directional filter)  

**Layer 5 — Level Scoring:**  
- Touch count (Historical weight 30%)  
- Multi-TF confluence (25%)  
- Recent price reaction strength (25%)  
- Volume confirmation (20%)  
- Levels scored 0–135 points, normalized to 0–100  
- Minimum threshold: 40/100 to be considered valid  
- Minimum confidence threshold for trading: 70/100 (configurable 50–95)  

**Level refresh triggers:**  
- Time-based: every 1 hour (Updated_Strategic_Plan) — not 4 hours  
- Event-based: single candle > 1.5× ATR; price breaks prior 10-candle high/low; volume spike > 200%; S/R breakout  
- Manual: /force_update command  

**Level invalidation:**  
- 3 consecutive breaches at same level  
- Strong candle close: closes > 15 pips through level with body > 70% of candle + volume > 150%  
- Higher-TF breakdown: if H4/D1 breaks a level, immediately invalidate lower-TF versions  
- Time decay: untested level for 48h loses 20% confidence score  

**Auto lot sizing formula:**  
`Lot = (AccountBalance × RiskPercent) / (ATR × PipValue × RiskMultiplier)`  
Capped by MaxLotSize (hard cap)  
Optional Trend Booster: if confidence > threshold, multiply lot by TrendBoosterMultiplier (applies to lot size ONLY — never TP or grid spacing)  

---

# PART 3 — CONFIDENCE SCORING SYSTEM (6-Factor)

All entries in both manual and auto mode are filtered through the 6-factor confidence scorer:

| Factor | Weight | Max Points | Measurement |
|---|---|---|---|
| 1. S/R Level Strength | 25% | 25 | Normalized level score / 4 |
| 2. Multi-TF Alignment | 15% | 15 | EMA direction match across H1/H4/D1 |
| 3. Pattern Quality | 20% | 20 | Candlestick/chart pattern confidence |
| 4. Volume Confirmation | 15% | 15 | Current vs 50-period average ratio |
| 5. ATR Normality | 10% | 10 | Current ATR vs 30-day average (0.8–1.2 = full pts) |
| 6. Session/Time Quality | 15% | 15 | London/NY overlap = full; Asian = partial |

**Total: 100 points**  
- ≥ 75: EXECUTE (high confidence)  
- 60–74: EXECUTE (acceptable)  
- 50–59: HOLD (wait for improvement)  
- < 50: REJECT  

**Trend Booster integration** (unique to 1.md):  
When confidence score is very high (typically > 80%), apply TrendBoosterMultiplier to lot size:  
`finalLots = MIN(baseLots × TrendBoosterMultiplier, MaxLotSize)`  
Example: base 0.20 lots × 1.2 confidence boost = 0.24 lots (capped at MaxLotSize)

---

# PART 4 — PATTERN RECOGNITION SYSTEM

## 4.1 Candlestick Patterns (26 total)

**Single-candle patterns (11):**  
Hammer, Shooting Star, Marubozu (Bull/Bear), Doji (Standard/Gravestone/Dragonfly), Spinning Top, High Wave, Pin Bar (Bull/Bear)

**Double-candle patterns (8):**  
Bullish Engulfing, Bearish Engulfing, Bullish Harami, Bearish Harami, Tweezer Top, Tweezer Bottom, Bullish Kicker, Bearish Kicker

**Triple-candle patterns (7):**  
Morning Star, Evening Star, Three White Soldiers, Three Black Crows, Three Inside Up, Three Inside Down, Abandoned Baby

**Pattern confidence scoring (4 factors):**
- Pattern quality/completion: 30%
- Volume confirmation at pattern: 25%
- Location relative to S/R level: 25%
- Preceding trend strength: 20%

**Action thresholds:**
- ≥ 70%: Immediate action / strong confirmation
- 50–69%: Require additional confirmation (volume or EMA)
- < 50%: Ignore

## 4.2 Chart Patterns (14 total)

**Reversal patterns (8):**  
Head & Shoulders, Inverse H&S, Double Top, Double Bottom, Triple Top, Triple Bottom, Rounding Top, Rounding Bottom

**Continuation patterns (6):**  
Ascending Triangle, Descending Triangle, Symmetrical Triangle, Bull Flag, Bear Flag, Pennant

**Integration rules:**
- Patterns at S/R levels boost confidence score by 30–50%
- Bearish engulfing at open long positions → trigger breakeven
- H&S completion → invalidate S/R level used as neckline
- Marubozu candle (> 80% body) → confirm breakout
- Strong reversal pattern (> 75%) with position open → early breakeven or partial close

---

# PART 5 — SAFETY & PROTECTION SYSTEMS

## 5.1 Equity Protection (4 levels)

| Level | Threshold | Action |
|---|---|---|
| 1 — Normal | 0–50% of daily limit used | No action, green display |
| 2 — Caution | 50–80% of limit used | Yellow alert + Telegram warning |
| 3 — Danger | 80–99% of limit used | Orange alert + voice: "Danger zone approaching" |
| 4 — HALT | 100%+ of limit | RED critical + trading stops + all pending cancelled |

## 5.2 Daily Loss Limit

- `DailyLossLimit` = $500 default (absolute dollar)
- `DailyLossLimitPct` = 5% of balance (percentage alternative)
- When BOTH are set, the **lower effective dollar amount** wins
- Trigger: sum of all realized losses + unrealized floating losses ≥ limit
- Action: block ALL new entries + cancel all pending orders  
- Existing positions: NOT force-closed (protected by BE/hedge)
- Reset: automatically at `DayResetHour` (default 00:00 server time)

## 5.3 Drawdown Monitor

- `MaxDrawdownPercent` = 20% default
- Formula: (PeakBalance − CurrentEquity) / PeakBalance × 100
- At breach: block all new signals + cancel pending + critical alert
- Existing positions: continue managed (not force-closed)
- Resume: manual `/resumetrading` command required

## 5.4 Floating Warning System (3 levels)

| Level | Condition | Action |
|---|---|---|
| Warning 1 | Floating loss > DailyLossLimit × 30% | Telegram warning |
| Warning 2 | Floating loss > DailyLossLimit × 50% | Telegram + voice alert |
| Warning 3 | Floating loss > DailyLossLimit × 80% | Critical alert + hedge recommendation |

## 5.5 Spread Monitor

- `MaxSpread` = 5 pips default (0–50 range, 0 = disabled)
- Monitor: every tick
- Block: if current spread > MaxSpread → block all new entries
- TP adjustment: automatically add spread pips to TP for fairness
- Breakeven tightening: at extreme spread, tighten BE trigger from 50% to 40%
- Resume: after 3 consecutive ticks with spread ≤ MaxSpread

**Spread categories (unique to Core_Consolidated_Plan):**
- Normal (1–3 pips): trade normally
- High (3–6 pips): adjust TP
- Very High (6–10 pips): block new trades
- Extreme (>10 pips): block all + voice alert

## 5.6 Force Close Prevention (A3-032) — 4-Tier State Machine

| Tier | Condition | Action |
|---|---|---|
| WATCH | MarginLevel < 500% | Double monitoring frequency only |
| FREEZE | MarginLevel < 300% OR spread spike | Block new entries + cancel all pending |
| DERISK | MarginLevel < 200% OR velocity > 150% | Partial close 25% of worst positions + SL to entry on profitable + cancel trees |
| FORCE_CLOSE | MarginLevel < 120% + DERISK active 30s + no improvement | Force close all (last resort) |

**Key rule:** State transitions require explicit deterioration. Improvement conditions trigger downgrade (DERISK → FREEZE → WATCH).

## 5.7 Margin Level Monitor

- < 500%: WATCH state activates
- < 300%: FREEZE state
- < 200%: DERISK state  
- < 150%: Strong warning
- < 120%: FORCE_CLOSE condition check begins

## 5.8 Circuit Breaker (EVENT-026)

6 trigger conditions (any one sufficient):
1. DailyLossLimit breached
2. MaxDrawdownPercent breached
3. MarginLevel < 120% (critical)
4. User sends `/emergency` command via Telegram
5. User clicks EMERGENCY STOP on dashboard
6. Repeated consecutive order errors (5+ failures)

On trigger: halt all trading, cancel all pending, write persistence file (survives EA restart), send critical Telegram, play critical voice alert. TP hits on existing positions still allowed.

Resume: `/resumetrading [code]` command (code set in EA parameters).

---

# PART 6 — COMPLETE PARAMETER REFERENCE (106 Parameters)

## Category B1 — Manual Mode (12 parameters)

| Parameter | Default | Range | Description |
|---|---|---|---|
| ManualSupport | 0.0 | Any price | Support level (0 = use auto-detected) |
| ManualResistance | 0.0 | Any price | Resistance level (0 = use auto-detected) |
| BounceDistance | 30 | 5–100 pips | Min pip rejection to confirm S/R bounce |
| GridSpacing | 10 | 5–50 pips | Distance between grid legs |
| MaxGridLevels | 8 | 1–20 | Maximum simultaneous grid positions |
| TakeProfit | 10 | 5–100 pips | TP per grid leg |
| LotSize | 0.05 | 0.01–10.0 | Fixed lot size |
| LotSizingMethod | LOT_FIXED | Fixed/ATR/Risk/Balance | Lot calculation method |
| RiskPercentage | 1.5 | 0.5–2.5% | Risk per trade (Risk method) |
| BalanceMultiplier | 0.025 | 0.01–0.05 | Lot multiplier of balance |
| MaxLotSize | 2.0 | 0.5–10.0 | Hard lot cap (all methods) |
| VolumeConfirmation | true | bool | Require >150% volume at S/R touch |

## Category B2 — Auto Mode (18 parameters)

| Parameter | Default | Range | Description |
|---|---|---|---|
| EnableAutoMode | false | bool | Enable AI-driven S/R detection |
| AutoDetectionTF | H1 | enum | Primary analysis timeframe |
| MinConfidenceThreshold | 70 | 50–95 | Min confidence to permit trade |
| MultiTimeframeAnalysis | true | bool | Use M15/M30/H1/H4/D1 simultaneously |
| EnableAILotSizing | true | bool | Scale lot with confidence score |
| ScanM15 | true | bool | Scan M15 for S/R |
| ScanM30 | true | bool | Scan M30 |
| ScanH1 | true | bool | Scan H1 |
| ScanH4 | true | bool | Scan H4 |
| ScanD1 | true | bool | Scan D1 |
| MinTouchesRequired | 3 | 2–10 | Min touches for valid S/R level |
| EnablePatternDetection | true | bool | Detect 26 candlestick patterns |
| EnableVolumeConfirmCheck | true | bool | Volume filter in auto mode |
| VolumeThresholdPct | 150 | 100–300% | Volume spike threshold |
| EnableTrendBooster | false | bool | Scale lot by confidence/trend |
| TrendBoosterMultiplier | 1.25 | 1.0–2.0 | Max lot multiplier (lot only) |
| ATRPeriod | 14 | 5–50 | ATR calculation period |
| ATRGridFactor | 0.50 | 0.2–1.0 | ATR × factor = dynamic grid spacing |

## Category B3 — Safety & Risk (6 parameters)

| Parameter | Default | Range | Description |
|---|---|---|---|
| MaxDrawdownPercent | 20.0 | 5–50% | Max account drawdown before halt |
| DailyLossLimit | 500.0 | 50–10000 | Absolute daily loss limit in $ |
| DailyLossLimitPct | 5.0 | 0–10% | Percentage-based daily limit (0=off) |
| MaxSpread | 5 | 0–50 pips | Spread threshold (0=off) |
| BrokerCommission | 0.0 | 0–50 $/lot | Round-trip commission included in P&L |
| EnableBelowSupportGrid | false | bool | Allow grid legs below support (L5+) |

## Category B4 — Global (12 parameters)

| Parameter | Default | Range | Description |
|---|---|---|---|
| MagicNumber | 20260419 | int | Unique EA identifier |
| MaxSlippage | 3 | 0–50 pts | Max slippage allowed |
| TradeComment | "SKBOT_v5" | string | Order comment (max 31 chars) |
| ServerTimezone | 2 | −12 to +14 | Server GMT offset |
| DaylightSavingAdjust | true | bool | Auto DST handling |
| LogLevel | LOG_INFO | enum | DEBUG/INFO/WARNING/ERROR |
| LogToFile | true | bool | Write log to disk |
| BackupIntervalHours | 24 | 1–168h | State backup frequency |
| ExportPath | "SK_STOP_BOT\" | string | Export folder |
| AutoProfileLoad | "" | string | Load profile on start |
| DayResetHour | 0 | 0–23 | Server hour for daily reset |
| EnableHighRiskGridMode | false | bool | Unlock L9–L12 grid levels |

## Category B5 — Notifications (14 parameters)

| Parameter | Default | Description |
|---|---|---|
| EnableTelegram | true | Telegram notifications master switch |
| TelegramBotToken | "" | Bot API token |
| TelegramChatID | "" | Target chat/channel ID |
| NotifyLevel | NOTIFY_IMPORTANT | Notification verbosity |
| EnableVoiceAlerts | true | Windows SAPI voice alerts |
| VoiceVolume | 80 | 0–100% volume |
| VoiceSpeed | 0 | −10 to +10 speed |
| PushNotifications | false | MT5 push notifications |
| EmailAlerts | false | Email on events |
| AlertOnTradeOpen | true | Alert when grid leg opens |
| AlertOnTPHit | true | Alert on TP |
| AlertOnSLHit | true | Alert on SL/hedge activation |
| AlertOnBreakeven | true | Alert on breakeven exit |
| AlertOnDailyLimit | true | Alert on daily limit hit |

## Category B6 — News Filter (6 parameters)

| Parameter | Default | Description |
|---|---|---|
| UseNewsFilter | true | Enable economic calendar blocking |
| BlockHighImpactNews | true | Block trades on HIGH impact events |
| BlockMediumImpactNews | false | Block MEDIUM impact events |
| NewsBlockMinBefore | 30 | Block N minutes before event |
| NewsBlockMinAfter | 30 | Block N minutes after event |
| NewsRefreshIntervalMin | 60 | Calendar data refresh frequency |

**News API sources (priority chain):**  
1. ForexFactory JSON (primary): `https://nfs.faireconomy.media/ff_calendar_thisweek.json`  
2. Investing.com (fallback 1)  
3. TradingEconomics (fallback 2)  
4. Local cache: `MQL5/Files/news_cache.json` (when all live sources fail)  
**MT5 setup required:** Add all 3 URLs to Tools → Options → Expert Advisors → Allow WebRequest

## Category B7 — Adaptive Learning (8 parameters)

| Parameter | Default | Description |
|---|---|---|
| EnableAdaptiveLearning | true | Weekly parameter auto-tuning |
| EnableStreakBooster | true | Scale lot up on win streak |
| EnableLossStreakProtect | true | Pause on −5 consecutive losses |
| AdaptiveReviewDays | 7 | Review window in days |
| AdaptiveMaxLotAdjPct | 10.0 | Max lot adjustment per review cycle |
| AdaptiveMinTrades | 10 | Min trades needed for valid review |
| EnableRollback | true | Auto-revert if performance degrades |
| SemiAutoMode | false | Require user approval for each trade |

## Category B7-EXT — Adaptive Bounds (9 parameters)

| Parameter | Default | Description |
|---|---|---|
| TP_ADAPTIVE_MIN | 8 pips | Floor for adaptive TP reduction |
| TP_ADAPTIVE_MAX | 30 pips | Ceiling for adaptive TP expansion |
| GRID_ADAPTIVE_MIN | 5 pips | Minimum adaptive grid spacing |
| GRID_ADAPTIVE_MAX | 20 pips | Maximum adaptive grid spacing |
| ATRGridFactor_Adaptive | 0.40 | ATR multiplier for adaptive grid |
| AdaptiveGlobalOverride | false | Share one state across all symbols |
| AutoResumeDailyReset | true | Auto-resume after daily CB at next day |
| RevertWinRateDropPct | 8.0% | Win rate drop that triggers rollback |
| RevertPFDropRatio | 0.85 | Profit factor drop ratio for rollback |

## Category B8 — Protection & Recovery (13 parameters)

| Parameter | Default | Description |
|---|---|---|
| EnableBreakeven | true | Breakeven protection system |
| BreakevenReversalPct | 50 | Reversal % to trigger BE (30–80) |
| BreakevenBufferPips | 2 | Buffer pips above entry after BE move |
| EnableHedge | true | Standard breakout hedge |
| HedgeBreakthroughPips | 30 | Distance past S/R to confirm breakout |
| EnableShadowHedge | false | Virtual hedge (no real position) |
| EnableMicroHedgeRecovery | true | Incremental hedge unwind |
| MicroHedgeDivisor | 3 | Steps to unwind (3–10 pieces) |
| EnableNoLossAutoBooking | true | Auto-book floating profit |
| NoLossTriggerUSD | 50.0 | Min floating profit before NL arms |
| NoLossReversalPercent | 25 | Peak-to-current reversal % trigger |
| NoLossPartialClosePercent | 50 | % of position closed at NL trigger |
| NoLossBufferPips | 2 | SL buffer pips after NL partial close |

## Category B9 — Export & Reporting (6 parameters)

| Parameter | Default | Description |
|---|---|---|
| EnableTradeExport | true | CSV trade log (trades.csv) |
| EnableDailySummary | true | Daily HTML performance report |
| EnableEquityCurveCSV | true | Equity curve data (60s samples) |
| EnableWeeklyZip | true | Weekly archive ZIP bundle |
| SendExportsToTelegram | false | Send report files to Telegram |
| EquitySampleSec | 60 | Equity curve sample interval |

---

# PART 7 — DASHBOARD DESIGN (13 Panels)

## Panel Descriptions

**Panel P1 — Status Badge**  
Mode (MANUAL/AUTO), EA state (ACTIVE/PAUSED/HEDGE/EMERGENCY), grid level (L2/8), session name

**Panel P2 — Account Information**  
Balance, Equity, Free Margin %, Used Margin, Margin Level %, Real-time equity curve mini-graph

**Panel P3 — Position Summary**  
Total positions, BUY count + lots, SELL count + lots, Floating P&L, Daily realized P&L, Avg entry (BUY), Avg entry (SELL), Pending orders count

**Panel P4 — Market Levels**  
Resistance price + distance from current, Support price + distance, Next grid trigger levels (BUY and SELL), Breakthrough levels (S + 30 / R − 30)

**Panel P5 — Market Conditions**  
Trend: BULLISH/BEARISH/RANGING, Volatility: LOW/MEDIUM/HIGH/EXTREME (ATR value), EMA status: 9×34 (BULL/BEAR cross), EMA 200 position, Volume: Normal/High/Extreme

**Panel P6 — Daily Statistics**  
Today's P&L, Total trades, Win rate, Best trade, Worst trade, Streak (current win/loss), Max drawdown today

**Panel P7 — Weekly/Monthly** (expandable via buttons)  
Week P&L, Week trades, Week win rate, Month P&L, Month trades

**Panel P8 — Pending Orders Tree Display**  
Active Buy Stop tree levels, Active Sell Stop tree levels, Active Buy Limit tree levels, Active Sell Limit tree levels, All with price and lot

**Panel P9 — Hedge Status**  
Hedge type (REAL/SHADOW/MICRO), Hedge entry, Hedge lots, Virtual P&L (shadow), Locked loss amount, Recovery progress (%)

**Panel P10 — News & Calendar**  
Next 3 high-impact events with countdown timers, Current block status, Last news event result

**Panel P11 — Analysis Mini-Panel**  
Overall bias (BULLISH/BEARISH/NEUTRAL), Confidence score (0–100), Last analysis time, [ANALYZE NOW] button

**Panel P12 — Feature Toggles** (visual switches)  
Grid Trading ON/OFF, Auto S/R ON/OFF, Hedging ON/OFF, Breakeven ON/OFF, Telegram ON/OFF, Voice ON/OFF, Volume Filter ON/OFF, Trend Filter ON/OFF, Dynamic TP ON/OFF, News Filter ON/OFF, No-Loss Booking ON/OFF, Shadow Hedge ON/OFF

**Panel P13 — Activity Log**  
Last 5–10 events in real-time scrolling log with timestamp, type (TRADE/ALERT/SYSTEM), and summary

## Dashboard Interaction Buttons (Quick Actions)

Row 1: [▶ START EA] [⏸ PAUSE EA] [⏹ STOP & CLOSE ALL]  
Row 2: [🔄 REFRESH LEVELS] [📊 WEEKLY STATS] [📈 MONTHLY STATS]  
Row 3: [⚙ SETTINGS] [🔔 NOTIFICATIONS] [📱 TELEGRAM TEST]  
Row 4: [🔀 MANUAL MODE] [🤖 AUTO MODE] [🔧 ADVANCED]  
Row 5: [🔍 ANALYZE NOW] [📉 HEDGE NOW] [🚨 EMERGENCY STOP]

## Design Theme (unique to 3.md + Core_Consolidated_Plan)

- Professional dark theme with gradient backgrounds
- Two theme options switchable in settings: Glassmorphism (glass panels over chart) vs Classic (solid dashboard)
- Movable widget (draggable over chart, position saved)
- Switchable panels via button tabs
- Smooth font anti-aliasing
- Color coding: 🟢 BUY/profit, 🔴 SELL/loss, 🟡 neutral/warning, ⚪ system info
- Animated world clock (real-time session timer)
- Grid visualization: price ladder showing all open positions as colored blocks

---

# PART 8 — TELEGRAM INTEGRATION (70 Commands + 51 Templates)

## Command Categories

### Trading Commands (12)
```
/start            — Start EA trading
/stop             — Pause EA (keeps positions open)
/close_all        — Close all positions immediately
/close_profit     — Close only profitable positions
/close_loss       — Close only losing positions
/close_buy        — Close all BUY positions
/close_sell       — Close all SELL positions
/close_hedge      — Close only hedge positions
/breakeven_all    — Move all SL to breakeven
/resume           — Resume after pause
/hedge_now        — Force hedge all open positions
/force_update     — Force S/R level refresh
```

### Configuration Commands (13)
```
/set_resistance [price]
/set_support [price]
/set_lot [size]
/set_tp [pips]
/set_sl [pips]
/set_grid [pips]
/set_max_levels [number]
/set_risk [percent]
/set_bounce [pips]
/mode_auto
/mode_manual
/set_confidence [percent]
/load_profile [name]
```

### Toggle Commands (9)
```
/toggle_grid
/toggle_hedge
/toggle_breakeven
/toggle_telegram
/toggle_voice
/toggle_trend_filter
/toggle_volume_filter
/toggle_dynamic_tp
/toggle_news_filter
```

### Analysis Commands (8) — unique to 3.md
```
/analyze              — Full detailed analysis (Template 10.1)
/analyze_quick        — Quick analysis (Template 10.2)
/analyze_support      — Support level deep-dive (Template 10.3)
/analyze_resistance   — Resistance deep-dive (Template 10.4)
/analyze_entry        — Best entry comparison (Template 10.6)
/analyze_risk         — Portfolio risk assessment (Template 10.7)
/analyze_patterns     — Detected patterns only (Template 10.5)
/analyze_compare      — Bull vs bear strength
```

### Information Commands (18)
```
/status           — Quick overview
/stats            — Detailed statistics
/stats_today
/stats_week
/stats_month
/positions        — All open positions
/levels           — Current S/R levels
/levels_detail    — Levels with scores
/settings         — Current EA settings
/account          — Account information
/risk             — Current risk exposure
/history          — Last 10 closed trades
/best_trade
/worst_trade
/alerts           — Notification settings
/pending          — Pending order trees
/hedge_status
/news             — Upcoming news events
```

### Alert Control Commands (5)
```
/notify_all_on
/notify_all_off
/notify_profit_only
/notify_critical_only
/notify_custom
```

### Voice Commands (7)
```
/voice_enable
/voice_disable
/voice_male
/voice_female
/voice_volume [0-100]
/voice_test
/voice_events
```

### Emergency Commands (3)
```
/emergency_stop       — Stop all + close all immediately
/disable_new_trades   — Block new positions, keep existing
/resumetrading [code] — Resume after circuit breaker
```

### Tree Commands (8) — unique to Gap Closure Parts
```
/place_buy_stop_tree [level]
/place_sell_stop_tree [level]
/place_buy_limit_tree [level]
/place_sell_limit_tree [level]
/cancel_buy_stop_tree
/cancel_sell_stop_tree
/cancel_buy_limit_tree
/cancel_sell_limit_tree
```

### Semi-Auto Commands (6) — unique to Gap Closure Parts
```
/approve [suggestion_id]
/reject [suggestion_id]
/skip [suggestion_id]
/semiautostats
/enable_semiauto
/disable_semiauto
```

## Message Templates (51 total — 7 primary categories)

### Template 10.1 — Detailed Analysis Report (800–1,200 words)
18 sections: Header, Executive Summary, Price Action, Support Analysis, Resistance Analysis, Trendline Analysis, MTF Trend, Candlestick Patterns, Volume, Volatility, Pivot Points, Fibonacci, News Context, Basket Status, Confidence Breakdown, ML Summary, Recommendation, External AI Opinion

### Template 10.2 — Quick Analysis (250–350 words)
7 trigger conditions; variables: price, spread, ATR, S/R levels + scores, EMA alignment per TF, pattern + confidence, volume, news, bias score, recommendation

### Template 10.3/10.4 — Support/Resistance Deep Analysis (500–600 words)
Complete touch inventory, strength score, timeframe confirmation, historical success rate, distance, status

### Template 10.5 — Pattern Alert (150–200 words)
Real-time: pattern type, TF, confidence, location, volume, signal direction, action recommendation

### Template 10.6 — Confluence Cluster Report (600–700 words)
16 sections including cluster zone, all aligned factors, bull case, bear case, entry criteria, invalidation

### Template 10.7 — Risk Assessment (400–500 words)
All open positions, exposure metrics, 5 risk categories, scenario analysis, actionable recommendations

### Key Notification Templates

**Position Opened:**
```
🎯 BUY STOP OPENED
Position: #3 (Grid Level 2)
Entry: 1.1050 | Lot: 0.15
TP: 1.1060 (+10 pips)
Current P&L: +$2.30
Time: 13:45:32 IST
```

**Take Profit Hit:**
```
✅ TAKE PROFIT HIT
Position: #5 SELL | Closed: 1.0980
Profit: +$18.50 💰
Duration: 25 minutes
📈 Today: +$127.50 (8W/2L)
```

**Hedge Activated:**
```
⚠️ HEDGE ACTIVATED
🚨 Breakout detected!
Resistance broken: 1.1120
Hedged Volume: 0.45 lots SELL
Original Positions: 3 BUY (Avg: 1.1085)
Combined Floating: -$67.50
EA switched to MANUAL mode
```

**Daily Summary:**
```
📊 DAILY SUMMARY
Trades: 24 | Wins: 18 ✅ | Losses: 6 ❌
Win Rate: 75% 🎯
Profit: +$342.50 💰
Best: +$45.20 | Worst: -$18.30
Max DD: 3.2% | Time: 8h 42m
```

---

# PART 9 — PENDING ORDER TREES (4 Components)

## P001 — Buy Stop Tree
- Placed ABOVE current price
- Triggers when price rises THROUGH the buy stop
- Use case: Resistance breakout upward (price closes $30 above resistance)
- 8 levels (default), $10 spacing, 24h GTC expiry
- TP = entry + GridSpacing pips per level
- Auto-cancelled by: DailyLossLimit hit, EmergencyStop, manual /cancel_buy_stop_tree, breakout failed (price returns below resistance)

## P002 — Sell Stop Tree
- Placed BELOW current price
- Triggers when price falls THROUGH the sell stop
- Use case: Support breakdown downward (price closes $30 below support)
- Mirror of P001

## P007 — Buy Limit Tree
- Placed BELOW current price
- Triggers when price FALLS to the buy limit (passive accumulation at support)
- Use case: Pullback to support when price is well above it
- GTC (no expiry unless manually cancelled)
- Each fill converts to a normal GridPosition with full BE/hedge protection
- Fill detected via OnTradeTransaction() handler

## P008 — Sell Limit Tree
- Placed ABOVE current price
- Triggers when price RISES to the sell limit (passive accumulation at resistance)
- Use case: Rally to resistance when price is well below it
- Mirror of P007

---

# PART 10 — ADAPTIVE LEARNING SYSTEM

## G3.01 — Performance-Based Parameter Adjustment
Weekly review (configurable AdaptiveReviewDays):
- If win rate improved: increase lot by up to AdaptiveMaxLotAdjPct
- If win rate dropped by > RevertWinRateDropPct: revert to pre-review values
- If Profit Factor dropped by > RevertPFDropRatio: revert

## G3.02 — Win/Loss Streak Detection
- Win streak: each +1 win on streak → scale lot up (EnableStreakBooster)
- Loss streak: −5 consecutive losses → pause trading (EnableLossStreakProtect)
- Streak resets to 0 on first trade in opposite direction

## G3.03 — Equity Curve Analysis
- Tracks balance/equity history with EquitySampleSec interval
- R-squared smoothness score (erratic equity → reduce risk)
- Rolling Sharpe ratio (weekSharpe → fed into G3.01 review)

## G3.04 — Adaptive Take Profit
- If avgWinPips > TP × 1.5: TP = min(TP + 2, TP_ADAPTIVE_MAX)
- If avgWinPips < TP × 0.7: TP = max(TP − 1, TP_ADAPTIVE_MIN)
- Min 1 full review cycle cooldown between TP changes

## G3.05 — Adaptive Grid Spacing
- Formula: `effectiveGrid = max(GRID_ADAPTIVE_MIN, min(GRID_ADAPTIVE_MAX, weeklyBase × atrFactor))`
- Manual base preserved; only runtime effective spacing modified

## G3.06 — Learning Data Persistence (adaptive_state.json)
```json
{
  "currentLotMultiplier": 1.0,
  "currentGridBase": 10,
  "currentTakeProfit": 10,
  "currentConfidenceThreshold": 70,
  "lastReviewTime": "...",
  "stateMachineState": "LEARNING",
  "snapshotPreviousValues": {...},
  "sharpe30Trade": 1.24,
  "currentWinStreak": 3,
  "currentLossStreak": 0
}
```

**4 adaptive states:** LEARNING → ADAPTING → MONITORING → RESET

**Safeguards:**
- 1-week observation window after any change (no new changes during)
- Auto-revert snapshot stored before every adjustment
- Max cumulative drift: LotSize ≤ 2× baseline; GridSpacing ≤ 2× baseline
- Per-symbol adaptive state (AdaptiveGlobalOverride = false by default)

---

# PART 11 — AI & ML INTELLIGENCE ENGINE

## System 1 — Built-In AI Analysis Engine (Phase F)
Rule-based, deterministic text generation system. Runs on 4-hour schedule + event triggers + on-demand commands. Produces Templates 10.1–10.9. Never executes trades. Provides ConfidenceScore (0–100).

**F.3 Manual Entry Decision Tree (8 steps):**  
Price proximity (20pts) + Level strength (20pts) + Volume (10pts) + RSI alignment (10pts) + Pattern (15pts) + Trend alignment (10pts) + Session (5pts) + Risk gate (10pts) = 100 pts  
≥ 68 = APPROVE | < 68 = REJECT

## System 2 — ML Intelligence Engine (7 Models, ONNX)
Optional, advisory only. ML score (−30 to +30) adjusts ConfidenceScore. EA works fully without ONNX files (score defaults to 0 = neutral).

| Model | Architecture | Purpose | Score Range |
|---|---|---|---|
| ML-01 | CNN + LightGBM | Pattern probability at S/R | −10 to +10 |
| ML-02 | Random Forest | Market regime classification | −15 to +15 (+ VETO) |
| ML-03 | LSTM | Entry timing optimizer | 0 to +8 (delay) |
| ML-04 | XGBoost | SR level reliability | −8 to +8 |
| ML-05 | GRU + EWMA | Volatility forecast → grid override | Direct grid parameter |
| ML-06 | Platt Scaling | Calibrate outputs of ML01/02/04 | (calibration only) |
| ML-07 | Pearson Correlation | Cross-pair correlation guard | VETO only |

**Final confidence formula:**  
`AdjustedConfidence = BaseConfidence + MLScore + ExternalAPIScore`  
Clamped to [0, 100]. Trade allowed if ≥ MinConfidenceThreshold.

## System 3 — External AI API Gateway (Optional)
Providers: Anthropic Claude / OpenAI GPT-4o / Google Gemini / Ollama (local)  
Provides advisory score: −20 to +20  
Hard cost limits: MaxAPICallsPerDay (20), MaxAPIBudgetUSD_Daily ($2.00)  
API failure NEVER halts trading (score = 0 = neutral, trading continues)

---

# PART 12 — VOICE ALERT SYSTEM

**Method A (primary):** Windows SAPI via PowerShell one-liner  
**Method B (fallback):** Pre-recorded WAV files in `MQL5/Sounds/SK_EA/`  
**Method C (always):** Visual-only alert on dashboard  

**Settings:** Volume (0–100%), Speed (−10 to +10), Male/Female voice toggle  
**Priority queue:** 50 items, sorted by priority (Critical → Warning → Info)  
**Deduplication:** Same event suppressed if repeated within 30 seconds  

**Voice event mapping:**
- Critical (Priority 1): Hedge activation, Circuit breaker, Daily loss limit, Force close
- Warning (Priority 2): Breakeven activated, Spread block, DERISK state, Shadow hedge, A3-031 trigger
- Info (Priority 3): Position opened, TP hit, Grid level trigger, Level detected, Analysis ready

**NumberToWords() function:** Converts prices/amounts to natural speech  
"$4,781.00" → "four thousand seven hundred eighty-one dollars"

---

# PART 13 — INFRASTRUCTURE

## Economic Calendar
- Primary: ForexFactory JSON API (refresh every 30–60 min)
- Fallback chain: Investing.com → TradingEconomics → local cache
- Cache: `MQL5/Files/news_cache.json` (12 fields per event including pause windows)
- MT5 Setup REQUIRED: Add all API URLs to Tools → Options → Expert Advisors → Allow WebRequest
- Failure behavior: If all sources fail + cache < 4h old: use cache (no disruption); > 24h old: disable filter + alert user

## WebSocket Server (port 8765)
- Channels: ticks, events, alerts, positions, summary (5 channels, individually subscribable)
- Auth: SHA-256 key hashing; optional (localhost connections unauthenticated by default)
- Reconnect: Exponential backoff (1s → 2s → 4s → max 60s, 10 attempts)
- Heartbeat: 30-second ping/pong

## Export Engine
**trades.csv** (18 columns): ticket, symbol, open_time_utc, close_time_utc, direction, grid_level, entry_price, exit_price, lot_size, gross_pnl, commission, net_pnl, pips, comment, event_id, sr_level_id, hedge_flag, close_reason  
**close_reason values:** TP, BE, HEDGE_RECOVERY, MANUAL, CIRCUIT_BREAKER, DAILY_LOSS, EMERGENCY, NO_LOSS_BOOKING, TRAILING, SPREAD_CLOSE, EXPIRY, CANCELLED, SESSION_END  
**Daily HTML report:** 5-section structure: Account summary, Trade table, Level activity, Risk events, Adaptive snapshot  
**ZIP bundle:** Monthly archive with trades CSV + daily HTML + news snapshot + adaptive state  
**Retention:** 30 most recent ZIPs; trades.csv permanent append-only (never deleted)

---

# PART 14 — 25 TRADING EVENTS (COMPLETE CATALOG)

| Event | Name | Trigger | Primary Action |
|---|---|---|---|
| E001 | Support Bounce BUY Entry | Support touched + 30-pip bounce | Open BUY L1, prepare grid |
| E002 | BUY Grid L2 Added | Price rises 10 pips from L1 | Open BUY L2 |
| E003 | Resistance Rejection SELL Entry | Resistance touched + 30-pip rejection | Open SELL L1 |
| E004 | SELL Grid L2 Added | Price rises 10 pips adversely from SELL L1 | Open SELL L2 |
| E005 | BUY Grid L3 Added | Price rises 10 pips from L2 | Open BUY L3 (note: entering support zone) |
| E006 | SELL Grid L3 Added | Price rises 10 pips from SELL L2 | Open SELL L3 (note: approaching resistance) |
| E007 | BUY Grid L4–L8 Added | Each +10 pips above previous | Grid continues; L5+ may need EnableBelowSupportGrid |
| E008 | SELL Grid L4–L8 Added | Each +10 pips above previous SELL | Grid continues; L5+ may need EnableAboveResistanceGrid |
| E009 | BUY Take Profit Hit | Bid reaches any BUY position's TP | Close that position, export to CSV |
| E010 | SELL Take Profit Hit | Ask reaches any SELL position's TP | Close that position, export to CSV |
| E011 | BUY Breakeven Trigger | Reversal ≥ BreakevenReversalPct% of journey | Close all or set SL to entry + buffer |
| E012 | SELL Breakeven Trigger | Mirror of E011 for SELL positions | Same |
| E013 | Support Breakthrough → Hedge | Bid closes 30 pips below support | Open SELL hedge = total BUY lots |
| E014 | Resistance Breakthrough → Hedge | Ask closes 30 pips above resistance | Open BUY hedge = total SELL lots |
| E015 | Shadow Hedge Threshold Reached | Same as E013/E014 (shadow mode) | Initialize virtual tracking |
| E016 | No-Loss Auto-Booking Triggered | Peak profit reverses NoLossReversalPercent% | Close 50% of profitable positions; move SL |
| E017 | Force Close Prevention Activated | A3-032 DERISK state | Partial close + SL protection |
| E018 | Micro Hedge Recovery Close | Price moves favorably after hedge | Close one micro-lot of hedge |
| E019 | Auto Mode Level Detected | LevelDetector finds qualifying S/R | Register level, arm monitoring |
| E020 | Auto Mode Level Invalidated | 3 breaches without bounce | Remove level from registry |
| E021 | Buy Stop Tree Placed | Resistance breakout (close > R+30) | Place 8 Buy Stop orders above current |
| E022 | Sell Stop Tree Placed | Support breakdown (close < S−30) | Place 8 Sell Stop orders below current |
| E023 | Buy Limit Tree Placed | User command or auto trigger | Place 8 Buy Limit orders below current price |
| E024 | Buy Limit Level Filled | Price falls to Buy Limit price | Convert pending to active GridPosition |
| E025 | Sell Limit Tree Placed | User command or auto trigger | Place 8 Sell Limit orders above current price |

*Events E026 (Circuit Breaker Emergency Stop) and E027 (Semi-Auto Confirmation Required) documented separately in Part 03B.*

---

# PART 15 — IMPLEMENTATION ROADMAP (10 Weeks)

| Week | Focus | Milestone |
|---|---|---|
| 1 | Foundation: params, structs, pipSize, logger, magic check, OnInit gates | EA compiles, attaches, loads all parameters |
| 2 | Level detection + signal generator + entry engine | First S/R level detected; first trade opened |
| 3 | Grid engine L1–L8 + ATR variant + pending trees P001/P002/P007/P008 | Complete grid system with all 4 tree types |
| 4 | Exit engine: TP, directional breakeven (BUY and SELL separate) | Full trade lifecycle open→close |
| 5 | Hedge: standard + shadow + micro recovery (E013–E015, E018) | All hedge modes operational |
| 6 | Safety: A3-031, A3-032, E026, E027, daily loss, spread, news filter | All protection systems active |
| 7 | Dashboard (13 panels) + Telegram (70 commands + 51 templates) | Complete interface |
| 8 | Infrastructure: news calendar, export engine, WebSocket, adaptive learning | Full system integration |
| 9 | Analysis engine (Phase F): Templates 10.1–10.9 + F.3 tree + voice alerts | AI analysis operational |
| 10 | ML/AI (optional): ONNX models, External API gateway, testing, deployment | Production-ready EA |

---

# PART 16 — UNIQUE DETAILS BY SOURCE (Items Not Covered Elsewhere)

### From Strategy.txt (original user query — most authoritative intent)
- TP modification: if opening price difference occurs in faster market movement, modify TP of pending positions in grid
- Manual mode configurable items explicitly listed: lot size, TP, shadow hedge mode, resistance level, support level, position opening grid spacing
- Auto mode: lot size from ATR-based risk multiplier BUT never exceed user-configured max safety lot

### From 1.md (first Perplexity response)
- Hedge exit target: close all hedge + original positions when combined profit = 2× average TP
- Progressive lot scaling: optional martingale/anti-martingale factors for grid levels
- Level scoring: touch count 30% + multi-TF confluence 25% + recent reaction strength 25% + volume 20% (this scoring breakdown is unique to 1.md)

### From 2.md (corrected specifications)
- Level update every **1 hour** (not 4 hours) + 4 event-based triggers
- Volume spike threshold for level invalidation: **200%** (not 150%)
- EMA system includes **EMA 9** (1.md was first to add this — unique correction)
- Strong candle closing criteria for invalidation: body > 70% of candle + >150% volume
- Higher-TF breakdown invalidates lower-TF levels immediately (multi-TF cascade invalidation)

### From 3.md (pattern and analysis additions)
- 7 professional analysis templates with detailed specifications (Templates 10.1–10.7)
- 8 specialized Telegram analysis commands (/analyze, /analyze_quick, etc.)
- Analysis engine: auto-notifications when confidence exceeds 85% threshold
- Dashboard ANALYZE NOW button → popup overlay with 3 action buttons (DETAILED / SEND TO TELEGRAM / CLOSE)
- Pattern boost to S/R confidence: 30–50% when pattern detected at key level
- Head & Shoulders completion → invalidate S/R level used as neckline

### From Core_Consolidated_Plan (main expanded plan)
- Shadow hedge cost savings quantified: $9.60 per 0.48 lots (spread saved)
- Shadow hedge opportunity: if price returns to avg BUY entry → close BUYs at breakeven, abandon shadow → $0 loss vs −$249.60 with real hedge (savings = 103.9%)
- Micro hedge lock table: specific price levels, closure sequence, cumulative locked profit
- Detailed account-based MaxGridLevel recommendations ($5k→5 levels, $10k→8, $25k→15)
- 50% BreakevenTrigger detailed analysis: saves 54.9% of potential loss vs holding to support

### From Updated_Strategic_Plan.txt
- Level update: 1 hour + 4 specific event triggers (not just 1 hour)
- 5 lookback trendline periods precisely: 20, 30, 50, 70, 100 bars (with full priority system)
- Fibonacci 23.6% level added (4 → 5 levels total)
- EMA: explicitly adds 9 and 34 to cross system (cross types: 9×34, 34×50, 50×200)
- Dashboard weekly/monthly stats via dedicated buttons (not always visible)
- Voice system: male/female, 0–100% volume, 0.75x–1.5x speed, priority-based queue

### From MQL5 Source Code (actual implementation — highest authority)
- EA version is **v5.0** (documentation says v3.0 — code wins)
- **106 parameters** across 9 categories (B1–B9 + B7-EXT)
- Category B9 adds EquityCurveCSV export (not in any specification document)
- `g_P_*` effective cache system: strategy always reads from cached values, not raw inputs (allows adaptive engine to override without touching input params)
- `EnableBelowSupportGrid` parameter exists in B3 (unique to code — no other doc has it)
- MagicNumber = 20260419 (date-based, unique)
- `EnableHighRiskGridMode` in B4 (not B3 as spec docs say — code wins)
- `AdaptiveGlobalOverride`: share one adaptive state across all symbols (unique to B7-EXT)
- `AutoResumeDailyReset`: daily loss circuit breaker auto-resets next day (unique)
- `RevertWinRateDropPct` and `RevertPFDropRatio`: specific rollback thresholds (unique)

---

# PART 17 — MASTER FEATURE COUNT

| Category | Count | Key Features |
|---|---|---|
| Market Analysis | 15 | MTF S/R, trendlines (5 periods), pivots, Fibonacci, EMA system, volume, ATR, 26 patterns, 14 chart patterns, confluence, scoring, update/invalidation, regime detection |
| Position Management | 12 | Grid BUY/SELL, tracking arrays, averaging, pending orders, position sizing, progressive scaling, lot limits, grid counter, correlation tracker |
| Entry & Exit | 14 | 30-pip rejection, S/R touch, pattern confirmation, volume, static TP, dynamic TP, breakeven, reversal detection, weighted avg BE, trailing stop, partial close, time-based exit, no-loss booking, force close prevention |
| Hedging | 11 | Standard hedge, shadow hedge, micro hedge recovery, position tagging, volume calculator, profit target, smart exit, monitoring panel, recovery tracker, shadow/real selector, micro-lot division |
| Safety | 15 | Equity smoothing, equity protection (4-level), floating warning (3-level), drawdown warning (4-level), no-loss booking, force close prevention, spread detection, spread adjustment, margin monitor, max grid enforcer, balance protector, risk limiter, emergency stop, circuit breaker, recovery mode |
| Analysis | 12 | Real-time engine, on-demand button, pattern confluence, S/R analysis, R analysis, entry analysis, risk assessment, scenario analysis, historical tracking, probability calculator, confidence scorer, history manager |
| Dashboard | 22 | Beautiful UI, smooth fonts, animated clock, account display, session timer, mode badge, daily stats, weekly/monthly buttons, position panel, market levels, conditions, 16 buttons, 12 toggles, activity log, mini analysis, popup overlay, chart integration, visual alerts, grid visualization, equity curve, risk meter, news indicator |
| Telegram | 15 | 70 commands (6 categories), position notifications, system alerts, market notifications, 7+ analysis templates, 15 notification toggles, voice (male/female), emergency commands, config commands, info commands, alert management, message history, parser, queue, rate limiting |
| AI & Advanced | 14+ | AI-powered level detection, ML pattern recognition, news filter, news impact analysis, trend booster, smart position sizing, adaptive grid, market regime, volatility prediction, auto-optimization, correlation detection, external AI API (Claude/GPT/Gemini/Ollama), shadow hedge, micro hedge |
| Configuration | 13 | Manual mode (12 params), auto mode (18 params), global (12), safety (6), notifications (14), news filter (6), adaptive learning (17), protection (13), export (6), B6-B9 categories, profile management, backup, color themes |

**Total documented features: 165+ distinct capabilities**

---

# PART 18 — CODING RULES (DO NOT VIOLATE)

1. **NEVER** use `_Point` directly in price calculations — always use `pipSize = (_Digits==5||_Digits==3) ? _Point*10 : _Point`
2. **NEVER** use MQL4 constants (OP_BUY, OrderSelect, OrderProfit, etc.)
3. **NEVER** apply TrendBoosterMultiplier to TP or grid spacing — lot size ONLY
4. **NEVER** force-close positions in FREEZE state — only block new entries
5. **NEVER** log or send EmailPassword or API keys anywhere
6. **NEVER** declare ATRPeriod or EnableDynamicTP more than once (compile error)
7. **NEVER** reference Component P003/P004 as the new limit trees — they are Monitoring System and Dashboard Integration; new trees = P007/P008
8. **NEVER** skip the 30-second DERISK wait before FORCE conditions
9. BUY entries always use Ask price | SELL entries always use Bid price
10. Always use `MinTouchesRequired` — never `MinTouchCount`
11. BrokerCommission ID = B3-006 (not B3-016 — documentation error in some event walkthroughs)
12. External AI API failure → score = 0 (neutral), trading continues
13. ML model file missing → score = 0 (neutral), trading continues
14. Strategy logic always reads from `g_P_*` effective cache, never directly from input parameters

---

*Document compiled from 147 source files including: Strategy.txt, Updated_Strategic_Plan.txt, 1.md, 2.md, 3.md, Core_Consolidated_Plan.txt (7,822 lines), PART-FOUNDATION-01 through 08B (all foundation parts), MQL5 source code (SK_STOP_BOT.mq5 + 18 .mqh modules), Gap Closure Parts 1–11 (Claude AI), Gap Closure Parts 5A–8C (Perplexity AI), all Verification Reports, Analysis_verification_1.md, Forensic Reports*

*Synthesis date: May 2026*
