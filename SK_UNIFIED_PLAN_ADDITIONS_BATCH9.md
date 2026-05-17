# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 9)
## Files read 100%: Part06_04.md (1799L), Part06_05.md (997L), Part06_06.md (1478L), Part06_07.md (1347L), Part06_08.md (1311L)

---

# ALL 48 TELEGRAM TEMPLATES NOW FULLY READ — COMPLETE INDEX

## Template Categories Summary
```
E1 Critical (8):        E1-001 to E1-008  — All read in Part06_01
E2 Trade Execution (12): E2-009 to E2-020  — All read in Part06_01 + Part06_02
E3 System Status (8):    E3-021 to E3-028  — All read in Part06_02 + Part06_03
E4 Config Changes (8):   E4-029 to E4-036  — All read in Part06_03 + Part06_04
E5 Market Conditions (6): E5-037 to E5-042 — All read in Part06_04 + Part06_05 + Part06_06
E6 Error & Recovery (6): E6-043 to E6-048  — All read in Part06_06 + Part06_07 + Part06_08
```

---

# SECTION A — E4 TEMPLATES 030-036 (Part06_04 Unique Content)

## A.1 Template Trigger Conditions & Business Logic

**E4-030 Lot Size Changed** — Shows: old vs new lot, full grid (8L) exposure impact, daily trading projections, margin per position, broker limit checks, risk scenarios. Key: "If Max Safety Lot cap reached, cap is enforced silently."

**E4-031 Grid Spacing Changed** — Shows: complete grid structure before/after, position frequency change, average entry price change, total range change, market type suitability table:
```
Tight spacing (10p): Better for ranging markets (50-80 pip range), choppy action, low ATR <15
Wide spacing (15p): Better for trending markets, smooth directional moves, ATR >20
Current ATR ratio check: New spacing should be 0.9-1.5× ATR for optimal
```

**E4-032 SR Levels Manually Set** — Shows: old AI-detected levels vs new manual levels, role-reversal explanation (old support becomes resistance after break), all 7 best practices for manual level use, validation check commands (/analyze_support, /analyze_resistance, /compare_levels)

**E4-033 Take Profit Changed** — KEY INSIGHT UNIQUE TO THIS FILE:
```
When TP = Grid Spacing: Level N hits TP exactly when Level N+1 opens
→ Called "synchronized grid" — cleanest management
When TP > Grid Spacing: Level N TP is beyond Level N+1 entry (rides momentum)
When TP < Grid Spacing: Level N TP is below Level N+1 entry (possible skip)
Rule: TP should equal or exceed grid spacing for clean operation
```

**E4-034 Hedge Mode Toggled** — Shows historical hedge analysis:
```
Last 30 days: 8 hedge activations
True breakouts: 3 (hedge was correct) — Avg saved: $420 each = $1,260 total
False breakouts: 5 (price reversed) — Avg locked loss: $180 each = $900 total cost
Net benefit last month: $1,260 saved - $300 opportunity cost = $960 ✅
```

**E4-035 Breakeven Trigger Adjusted** — UNIQUE FORMULA:
```
BE Trigger Price = SR_Level + (Bounce_Distance × BE_Percentage)
Example: Support=1.0920, Bounce=1.0980 (60 pips), BE=60%
Trigger = 1.0920 + (60 × 0.60) = 1.0956

At 50%: Trigger = 1.0920 + 30 = 1.0950 (at Level 1 entry)
At 60%: Trigger = 1.0920 + 36 = 1.0956 (6 pips above Level 1 entry)
At 70%: Trigger = 1.0920 + 42 = 1.0962 (12 pips above Level 1 entry)
```

**E4-036 Daily Loss Limit Changed** — Shows warning/critical/stop levels as percentages:
```
Warning:  80% of limit used
Critical: 95% of limit used  
Stop:     100% of limit used (hard stop, trading ceases until next day)
```

---

# SECTION B — E5 TEMPLATES 037-042 (Part06_05 + Part06_06 Unique Content)

## B.1 Template E5-037 — High Volatility Detected (HIGH RISK IMPACT)

ATR multiplier threshold for triggering: 1.5× average (fires when current ATR > 1.5 × 30-day average)

**Auto-adjustments on volatility spike (UNIQUE — code-relevant):**
```
Lot size: ATR-based sizing automatically halves (0.24 → 0.12 at 2× ATR)
TP:       Dynamic TP adds 50% (15 pips → 22 pips at 2× ATR)
Grid:     NO automatic change (user must manually widen if needed)
Spread:   If spread > MaxSpread, trading pauses automatically
```

## B.2 Template E5-038 — News Event Upcoming (30-min pre-alert)

**Pre-news action timeline (AUTHORITATIVE):**
```
30 minutes before HIGH impact news:
  → New trade signals BLOCKED
  → Grid expansion DISABLED
  → Pending orders CANCELLED
  → Existing positions: MONITORED (TP/SL remain active)

15 minutes before: Final warning alert sent
5 minutes before: Spread begins widening, last clean exit window
At news time: Extreme volatility, wide spread, execution difficult
15 minutes after: Volatility reducing, EA evaluates resuming
30 minutes after: Post-news analysis, resume if conditions met
```

**Historical data insight from template:**
```
Closing before news (10 events): Average secured $38, avoided avg $156 loss → +$380 + $936 saved
Holding through news (10 events): 40% favorable (+$184 avg), 60% unfavorable (-$156 avg) → net -$200
Conclusion: Closing before news historically better for this user
```

## B.3 Template E5-039 — Market Ranging Detected

**Ranging confirmation criteria (all 4 must be met):**
```
1. ADX < 25 (no strong trend)
2. ATR below 30-day average (low volatility = consolidation)
3. Bollinger Bands squeezing (width < average width)
4. All EMAs converged and flat (9, 34, 50, 200 all at same level)
```

**CRITICAL INSIGHT:** If EA levels are outside the actual ranging range, EA generates ZERO signals while profitable range-trading opportunities exist. Template explicitly recommends updating SR levels to range boundaries.

## B.4 Template E5-040 — Trend Detected (Bullish/Bearish)

**Multi-TF trend confirmation (5 of 5 required for "STRONG"):**
```
M15: EMA 9>34>50>200, ADX>25, Higher Highs & Lows
M30: Same criteria
H1:  Same criteria  
H4:  EMA 9>34>50, EMA200 below price
D1:  EMA 9>34, EMA50>200 (golden cross)
```

**Trend-following lot size recommendation:**
```
In strong confirmed trends: Can use 1.2-1.5× normal lot size
Rationale: Trend trades historically have 74.5% win rate vs 68% overall
User historical data: +$1,268 profit from last 10 bullish trends
```

## B.5 Template E5-041 — Support/Resistance Broken

**Break confirmation checklist (ALL 6 required for "VALID BREAKOUT"):**
```
1. Price closed below/above level (not just wick) ✅
2. Break size > 30 pips ✅
3. Strong candle close (>70% body) ✅
4. Volume spike > 200% of average ✅
5. No immediate reversal (stable for 10+ min) ✅
6. Multiple timeframe confirmation ✅
```

**Role reversal rule:**
```
When SUPPORT breaks:
  Old support (1.0920) → Now becomes RESISTANCE
  Price approaching from below → Expect rejection (SELL opportunity)
  
When RESISTANCE breaks:
  Old resistance (1.1150) → Now becomes SUPPORT
  Price approaching from above → Expect bounce (BUY opportunity)
```

## B.6 Template E5-042 — Pattern Detected >80% Confidence

**Pattern confidence scoring (UNIQUE breakdown):**
```
Pattern Quality/completion:    30% weight → Score/30
Volume confirmation:           25% weight → Score/25
Location relative to S/R:      25% weight → Score/25
Timeframe (significance):      20% weight → Score/20
Total raw score:              /100 → Display = conservative × 0.93 (shown as 87% for 93 raw)
```

**H&S Pattern specifics (from worked example):**
```
Left shoulder: Lower peak (1.1145)
Head: Higher peak (1.1198) — MUST be highest
Right shoulder: Similar to left (1.1152) — symmetric at 87%
Neckline: Connecting lows between formations
Confirmation: Neckline break + close below
Measured target: Neckline − (Head − Neckline) = 1.1080 − 118 = 1.0962
Invalidation: Right shoulder rises above head price (1.1198)
```

---

# SECTION C — E6 TEMPLATES 043-048 (Part06_07 + Part06_08 Unique Content)

## C.1 Template E6-043 — Order Execution Failed (Error Codes)

**Complete broker error code reference (unique to this template):**
```
ERR_133: Trade disabled — Broker disabled trading (maintenance), wait/contact
ERR_134: Not enough margin — Insufficient free margin, close/cancel orders
ERR_136: No prices — Market closed or connection issue, check hours/connection
ERR_138: Requote — Price changed during order, retry with new price
ERR_145: Modification denied — Cannot modify order, cancel and recreate
```

**Margin calculation diagnostic (unique):**
```
EA cannot see broker's exact margin calculation method
Broker may use: Netting / Hedging / Free margin with buffer
Pending orders ALSO consume reserved margin — often missed!
Solution: Always check pending orders when margin errors occur
```

## C.2 Template E6-044 — Broker Connection Lost

**Reconnection retry schedule (AUTHORITATIVE):**
```
Attempts 1-3: Every 10 seconds
Attempts 4-6: Every 30 seconds
Attempts 7-10: Every 60 seconds
If all 10 fail: "Offline mode" → retry every 5 minutes indefinitely
```

**What continues vs stops during disconnect:**
```
CONTINUES (broker-side):  Take Profit execution, Stop Loss execution, Pending order triggers
STOPS (EA-side):          Breakeven protection, Grid expansion, Hedge triggers, Dashboard updates
```

## C.3 Template E6-045 — Connection Restored

**Post-reconnect sync sequence (AUTHORITATIVE — 8 steps):**
```
1. Connect to server
2. Authenticate account
3. Download account data
4. Sync position list
5. Update trade history
6. Recalculate balances
7. Resume price feeds
8. Reactivate EA systems
Duration: ~1.5 seconds total
```

## C.4 Template E6-046 — Invalid Parameters Detected

**THREE validation rules confirmed as blocking trading:**
```
Rule 1: Support MUST be below Resistance (Support > Resistance = BLOCK)
Rule 2: Take Profit should equal or exceed Grid Spacing (TP < Spacing significantly = WARNING)
Rule 3: Daily Loss Limit should be reasonable (< 0.5% of balance = WARNING)
```

**When invalid parameters detected: EA auto-pauses trading, existing positions continue to be managed normally.**

## C.5 Template E6-047 — Data Sync Error

**Sync algorithm (9 steps — authoritative):**
```
1. Query broker for open positions
2. Compare with EA database
3. Identify discrepancies
4. Query broker trade history for missing data
5. Update EA database
6. Recalculate all statistics
7. Refresh dashboard
8. Validate sync success
9. Log event for audit trail
```

**Auto-sync triggers:**
```
Position count mismatch (any deviation)
Balance discrepancy > $10
Equity calculation error
After ANY disconnect (even micro)
User manual sync request (/sync)
Scheduled every 15 minutes
Before critical operations
```

## C.6 Template E6-048 — Recovery Mode Activated

**Recovery mode trigger threshold:**
```
Normal: Maximum 2 errors per 10 minutes
Critical: 5 errors in 5 minutes → Recovery mode triggers
Your example: 5 errors in 2 min 47 sec → triggered
```

**Auto-exit conditions for recovery mode (ALL 5 must be met):**
```
1. Margin level > 120% for 5 consecutive minutes
2. Free margin > $500
3. No errors for 10 minutes
4. Connection stable for 15 minutes
5. All data synced successfully
```

**Recovery mode actions (in sequence):**
```
1. Pause new trading
2. Cancel pending orders (free reserved margin)
3. Verify connection stability
4. Sync account data (full)
5. Calculate true margin
6. Enhance monitoring (5-second intervals)
7. Enable emergency controls (auto-close at 103% margin)
8. Send alert
```

**Auto-close protection levels:**
```
At 103% margin: Auto-close 1 worst losing position (EA protection)
At 101.5% margin: Auto-close 2 positions (EA protection)
At 100% margin: Broker margin call (broker force-closes, EA cannot prevent)
```

---

# SECTION D — PHASE F WIREFRAME (Part06_08 unique content)

## D.1 Web Dashboard Layout Structure

The Phase F wireframe confirms a **WEB-BASED dashboard** (not MT5 native only) with these sections:

```
HEADER: Logo, User, Account#, Balance, Server, Connection status, Nav tabs
ROW 1 (2-column): Account Summary | Quick Stats
ROW 2 (full): Market Status & SR Levels (visual price ladder)
ROW 3 (full): Open Positions table with action buttons
ROW 4 (2-column): EA Controls | Current Settings
ROW 5 (full): Performance Chart (30-day equity curve, ASCII wireframe)
ROW 6 (full): Recent Alerts & Activity feed
FOOTER: Last Updated timestamp, Server Time
```

## D.2 Phase F Subsections (from file _08 outline)

```
F1: Dashboard Layout & Structure — Main wireframe, panels, responsive, themes
F2: Real-Time Data Displays — Live metrics, position table, performance charts, market widgets, news calendar
F3: Control Panels — Trading controls, settings management, manual trade execution, emergency controls, mode switching
F4: Charts & Visualizations — Equity curve, win rate, drawdown charts, profit distribution, performance heat maps
F5: Alert & Notification Center — Alert history, notification preferences, sound/voice settings, filtering, priority
F6: Reports & Analytics — Daily/weekly/monthly reports, trade journal, performance analytics, export, PDF generation
```

**NOTE:** Only F1 wireframe was shown in file _08. F2-F6 continue in Part 07 Response files.

---

# SECTION E — COMPLETE 48 TEMPLATE STATUS VERIFICATION

| # | Template | Category | Read in File |
|---|---|---|---|
| E1-001 | Daily Loss Limit Hit | Critical | Part06_01 ✅ |
| E1-002 | Margin Level Critical | Critical | Part06_01 ✅ |
| E1-003 | Emergency Stop | Critical | Part06_01 ✅ |
| E1-004 | Connection Lost | Critical | Part06_01 ✅ |
| E1-005 | Hedge Activated | Critical | Part06_01 ✅ |
| E1-006 | Max Grid Level | Critical | Part06_01 ✅ |
| E1-007 | Spread Alert | Critical | Part06_01 ✅ |
| E1-008 | Drawdown Warning | Critical | Part06_01 ✅ |
| E2-009 | BUY Position Opened | Trade | Part06_01 ✅ |
| E2-010 | SELL Position Opened | Trade | Part06_01 ✅ |
| E2-011 | Take Profit Hit | Trade | Part06_02 ✅ |
| E2-012 | Position Closed Loss | Trade | Part06_02 ✅ |
| E2-013 | Breakeven Activated | Trade | Part06_02 ✅ |
| E2-014 | Grid Level Triggered | Trade | Part06_02 ✅ |
| E2-015 | Pending Order Placed | Trade | Part06_02 ✅ |
| E2-016 | Pending Cancelled | Trade | Part06_02 ✅ |
| E2-017 | Partial Close | Trade | Part06_02 ✅ |
| E2-018 | TP Modified Dynamic | Trade | Part06_02 ✅ |
| E2-019 | Position Modified | Trade | Part06_02 ✅ |
| E2-020 | Trailing Stop | Trade | Part06_02 ✅ |
| E3-021 | Daily Summary | System | Part06_02 ✅ |
| E3-022 | New Day Started | System | Part06_03 ✅ |
| E3-023 | Weekly Summary | System | Part06_03 ✅ |
| E3-024 | EA Started | System | Part06_03 ✅ |
| E3-025 | EA Stopped | System | Part06_03 ✅ |
| E3-026 | EA Paused | System | Part06_03 ✅ |
| E3-027 | Mode Switched | System | Part06_03 ✅ |
| E3-028 | Levels Updated | System | Part06_03 ✅ |
| E4-029 | Risk Settings Changed | Config | Part06_03 ✅ |
| E4-030 | Lot Size Changed | Config | Part06_04 ✅ |
| E4-031 | Grid Spacing Changed | Config | Part06_04 ✅ |
| E4-032 | SR Levels Set | Config | Part06_04 ✅ |
| E4-033 | Take Profit Changed | Config | Part06_04 ✅ |
| E4-034 | Hedge Toggled | Config | Part06_04 ✅ |
| E4-035 | Breakeven Adjusted | Config | Part06_04 ✅ |
| E4-036 | Daily Limit Changed | Config | Part06_04 ✅ |
| E5-037 | High Volatility | Market | Part06_05 ✅ |
| E5-038 | News Upcoming | Market | Part06_05 ✅ |
| E5-039 | Market Ranging | Market | Part06_05 ✅ |
| E5-040 | Trend Detected | Market | Part06_06 ✅ |
| E5-041 | SR Broken | Market | Part06_06 ✅ |
| E5-042 | Pattern >80% | Market | Part06_06 ✅ |
| E6-043 | Order Failed | Error | Part06_06 ✅ |
| E6-044 | Connection Lost | Error | Part06_07 ✅ |
| E6-045 | Connection Restored | Error | Part06_07 ✅ |
| E6-046 | Invalid Parameters | Error | Part06_07 ✅ |
| E6-047 | Data Sync Error | Error | Part06_08 ✅ |
| E6-048 | Recovery Mode | Error | Part06_08 ✅ |

**ALL 48 TEMPLATES CONFIRMED 100% READ ✅**

---

*Batch 9 complete. Running total fully read: 44 of 147 files.*
*Next: Part 07 Response files (RESPONSE 3-6) containing Phase F-H content.*
