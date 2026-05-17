# ████████████████████████████████████████████████████████████████████████
# SK STOP BOT — COMPLETE MASTER STRATEGY & DEVELOPMENT DOCUMENT
# PART 3B OF 6 — CONTINUATION FROM BREAK POINT
# Resumes at: Section 18.5 E2-020 (Trailing Stop template)
# Then: E3 System Events | E4 Risk Mgmt | E5 Analysis | E6 Admin |
#        Voice Alert | Infrastructure | Export | WebSocket | Analysis Engine
# ████████████████████████████████████████████████████████████████████████

NOTE: Part 3 (Sections 16–18.5 up to E2-020) exists in the conversation
history from the previous session. This document continues PRECISELY from
the breaking point at E2-020 in Section 18.5.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║  [CONTINUED] SECTION 18 — ALL 51 TELEGRAM TEMPLATES                    ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

18.5 [CONTINUED] E2 TRADE EXECUTION TEMPLATES
═══════════════════════════════════════════════

  E2-020: Trailing Stop Activated
    Trigger:  Position profit >= TrailingActivationPips (default 15)
    Content:  Position ticket | Activation price | Trail distance pips |
              Current SL moved to | Minimum profit now locked |
              Trail gap (pips between current price and SL) |
              Partial close variant status (if applied)

  NOTE: E2-020 is absent from original 48-template plan (Part 06 file series).
  It was added by Claude AI Gap Closure Part 9B as part of the trailing stop
  system specification. Template short format code:
  T20 in Telegram.mqh short format maps to trailing stop notification.

18.6 E3 SYSTEM STATUS TEMPLATES (11 templates: T19/E3-021 through E3-028+)
═══════════════════════════════════════════════════════════════════════════

  E3-021 — DAILY SUMMARY (End of Day, sent 23:55 GMT):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  📊 DAILY TRADING SUMMARY — Tuesday, January 21, 2026              │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━                                        │
  │  💰 TODAY'S PERFORMANCE                                              │
  │  Total P&L:      +$287.40  ✅ (+2.87%)                              │
  │  Win Rate:        73.3%    ✅ (Target: >70%)                         │
  │  Profit Factor:   2.18     ✅ (Target: >1.5)                         │
  │  Total Trades:    15 (11W-4L)                                        │
  │  Avg Trade:       +19.16 min duration                               │
  │                                                                     │
  │  🏆 Best Hour: 14:00-15:00 GMT (+$89.40, 3/3 wins = 100%)          │
  │  ⚠️ Worst Hour: 09:00-10:00 GMT (-$24.00, 1/4 wins = 25%)          │
  │                                                                     │
  │  📈 GRID PERFORMANCE:                                               │
  │  Sequences:      8 total | 6 successful (75.0%)                     │
  │  Avg Depth:      3.2 levels | Max: L7                               │
  │  Deepest Session: BUY grid at 1.0924 (L7)                           │
  │  TP Cascade Events: 2 (E031 gap cascade fires)                      │
  │  Breakeven Saves:  3 (total $147.30 protected)                      │
  │                                                                     │
  │  🎯 PATTERN PERFORMANCE:                                            │
  │  Hammer:         87.5% (7/8) ✅                                     │
  │  Shooting Star:  66.7% (2/3) ⚠️                                     │
  │  Engulfing Bull: 100.0% (3/3) ✅                                    │
  │  H&S (chart):   100.0% (1/1) ✅                                     │
  │  Double Top:      66.7% (2/3) ⚠️                                    │
  │                                                                     │
  │  🏦 ACCOUNT STATUS:                                                 │
  │  Balance: $10,287.40 | Equity: $10,291.80                           │
  │  Max Drawdown Today: -1.42% | Daily Limit Used: 2.87%               │
  │                                                                     │
  │  📊 /daily_detail for full trade list                               │
  │  [23:55:00 GMT | SUMMARY COMPLETE]                                  │
  └─────────────────────────────────────────────────────────────────────┘

  E3-022 — NEW TRADING DAY STARTED (00:00 GMT):
    Content: Date | Previous day summary one-liner | Balance reset |
             S/R levels active today | Key news events for today |
             Session schedule (first London at HH:MM) | EA version

  E3-023 — WEEKLY SUMMARY (23:59 Sunday):
    Content: Week P&L | Total trades | Win rate | Profit Factor |
             Grid stats (24 sequences, 79.2% success, avg 3.2 levels deep) |
             Best/worst hour of week | Best/worst day of week |
             Support vs Resistance performance tracked separately:
               Support BUY:      75.0% win rate (6/8)
               Resistance SELL:  62.5% win rate (5/8) |
             Adaptive changes this week (G3.01–G3.09 adjustments logged) |
             Next week prep notes

  E3-024 — EA STARTED (Startup notification, T51 code-confirmed):
    Startup validation sequence shown (11 steps, each timestamped in ms):
      [+0ms]   Load parameters → OK
      [+12ms]  Validate account → OK (Balance: $10,247.13)
      [+45ms]  Connect Telegram → OK
      [+98ms]  Load trade history → 187 records loaded
      [+156ms] Calculate SR levels → 3 support, 2 resistance found
      [+223ms] Init 5-level trendlines → 47 trendlines detected
      [+312ms] Start pattern detection → 40 patterns armed
      [+389ms] Activate grid engine → Ready
      [+445ms] Enable hedge system → Ready (shadow mode)
      [+498ms] Load news calendar → 8 events this week
      [+547ms] Start dashboard → 13 panels rendered
      Total: ~2 seconds startup time
    System health check: all 21 features verified ✅
    CPU target: < 5%, Memory: < 200MB

  E3-025 — EA STOPPED (Shutdown):
    Content: Reason | Open positions at shutdown (list) |
             Session duration | Trades this session |
             Advisory: positions remain open (managed by broker alerts)

  E3-026 — EA PAUSED (monitoring continues):
    Content: Reason | What continues (monitoring/alerts) |
             What stopped (new entries) | Resume command

  E3-027 — MODE SWITCHED (Manual ↔ Auto):
    When switching to AUTO, lists all 6 active auto features:
      1. Multi-Timeframe SR Detection (M15/M30/H1/H4/D1)
      2. 5-Level Trendline Detection (20/30/50/70/100-bar)
      3. Pattern Recognition (26 candlestick + 14 chart = 40 total)
      4. AI Confidence Scoring (6-factor model 0–100%)
      5. Dynamic Lot Sizing (ATR-based with 1.5% risk per trade)
      6. Automatic Level Updates (every 60 minutes + event-based)
    Previous manual settings SAVED and restorable via /load_profile

  E3-028 — LEVELS UPDATED (after S/R rescan):
    Content: Previous vs new confidence per level |
             Touch count changes |
             Trendline confluence per level:
               Support 1.0950 aligned with:
                 - 100-bar trendline @ 1.0948 (−2 pips)
                 - 70-bar trendline @ 1.0952 (+2 pips)
                 - 50-bar trendline @ 1.0945 (−5 pips)
             Level weakening: "⚠️ Confidence dropped from 88% to 74%"
             New levels detected (if any)

18.7 E4 RISK MANAGEMENT TEMPLATES — COMPLETE (10 templates)
════════════════════════════════════════════════════════════

  E4-029 — RISK SETTINGS CHANGED (/set_risk):
    Shows risk calculation before/after:
      $10,435 × 1.0% = $104.35 / (14 pips × $10) = 0.16 lots (at 1.0%)
      $10,435 × 1.5% = $156.53 / (14 pips × $10) = 0.24 lots (at 1.5%)
    Daily capacity remaining | Exposure impact on open positions

  E4-030 — LOT SIZE CHANGED (/set_lot):
    Old vs new lot | Full grid (8L) exposure impact |
    Daily trading projections | Margin per position |
    Broker lot limit check (warns if exceeds broker max) |
    Cap enforcement note: "If Max Safety Lot reached, cap enforced silently"

  E4-031 — GRID SPACING CHANGED (/set_grid):
    Shows complete grid structure before/after |
    Market type suitability table:
      Tight spacing (10p): Better for ranging markets (50–80 pip range), low ATR < 15
      Wide spacing (15p):  Better for trending markets, smooth directional, ATR > 20
    Current ATR ratio check: New spacing should be 0.9–1.5× ATR for optimal
    Position frequency change | Avg entry price change

  E4-032 — SR LEVELS MANUALLY SET (/set_support or /set_resistance):
    Old AI-detected levels vs new manual levels |
    Role-reversal note (old support may become resistance after break) |
    7 best practices for manual level use |
    Validation commands: /analyze_support, /analyze_resistance, /compare_levels

  E4-033 — TAKE PROFIT CHANGED (/set_tp):
    CRITICAL INSIGHT from Part 06_04:
      When TP = Grid Spacing: Level N hits TP exactly when Level N+1 opens
      → "SYNCHRONIZED GRID" — cleanest management
      When TP > Grid Spacing: Level N TP beyond Level N+1 entry (rides momentum)
      When TP < Grid Spacing: Level N TP below Level N+1 entry (possible skip)
      RULE: TP should equal or exceed GridSpacing for clean operation
    Old TP → New TP | Pip impact on all open positions | Min commission-profitable TP

  E4-034 — HEDGE MODE TOGGLED (/toggle_hedge):
    Historical hedge analysis (last 30 days):
      Hedge activations: 8 total
      True breakouts: 3 — hedge was correct — Avg saved: $420 each = $1,260 total
      False breakouts: 5 — price reversed — Avg locked loss: $180 each = $900 cost
      Net benefit: $1,260 saved − $300 opportunity cost = +$960 ✅
    Shadow hedge toggle separate

  E4-035 — BREAKEVEN TRIGGER ADJUSTED (/set_breakeven):
    UNIQUE FORMULA (from Part 06_04):
      BE Trigger Price = SR_Level + (Bounce_Distance × BE_Percentage)
      At 50%: Trigger = Support + 30 = entry price (L1)
      At 60%: Trigger = Support + 36 = 6 pips above L1 entry
      At 70%: Trigger = Support + 42 = 12 pips above L1 entry
    Shows: current peak | new trigger price | funds protected at new level

  E4-036 — DAILY LOSS LIMIT CHANGED (/set_risk):
    Warning/critical/stop levels as percentages:
      Warning:  80% of limit used
      Critical: 95% of limit used
      Stop:     100% used (hard stop, trading ceases until next day)

  E4-037 — NO-LOSS BOOKING TRIGGERED (T16):
    Peak floating P&L | Reversal % that triggered | Positions closed |
    Lots locked | Runners remaining | SL level set on runners

  E4-038 — ADAPTIVE PARAMETER CHANGE (T47):
    Which parameter changed | Old value → New value | Reason (G3.0X rule) |
    Observation window start | Rollback snapshot saved

18.8 E5 MARKET CONDITIONS TEMPLATES — COMPLETE (9 templates)
═════════════════════════════════════════════════════════════

  E5-037 — HIGH VOLATILITY DETECTED (T37):
    Trigger: ATR > 1.5× 30-day average
    Auto-adjustments that fire immediately:
      Lot size: ATR-based sizing HALVES (0.24 → 0.12 at 2× ATR)
      TP:       Dynamic TP adds 50% (15 pips → 22 pips at 2× ATR)
      Grid:     NO automatic change (user must widen manually if needed)
      Spread:   If spread > MaxSpread → trading pauses automatically
    Historical ATR context | Recommendation

  E5-038 — NEWS EVENT UPCOMING (30-min pre-alert, T44):
    Pre-news action timeline:
      30 min before HIGH impact: New signals BLOCKED, grid expansion DISABLED,
        pending orders CANCELLED, existing positions: MONITORED
      15 min before: Final warning alert
      5 min before:  Spread begins widening, last clean exit window
      At news time:  Extreme volatility, execution difficult
      15 min after:  EA evaluates resuming
      30 min after:  Post-news analysis, resume if conditions met
    Historical insight: Closing before news historically better (+$380+$936 saved
      vs −$200 net from holding through, over 10 events each)

  E5-039 — MARKET RANGING DETECTED (T39):
    Ranging confirmation (all 4 must be met):
      1. ADX < 25 (no strong trend)
      2. ATR below 30-day average (low volatility = consolidation)
      3. Bollinger Bands squeezing (width < average width)
      4. All EMAs converged and flat (9, 34, 50, 200 all same level)
    CRITICAL NOTE: If EA levels are OUTSIDE the actual ranging range,
    EA generates ZERO signals while profitable range-trading exists.
    Template explicitly recommends updating SR levels to range boundaries.

  E5-040 — TREND DETECTED (T40, Bullish/Bearish):
    Multi-TF confirmation (5/5 required for "STRONG"):
      M15: EMA 9>34>50>200, ADX>25, Higher Highs & Lows
      M30: Same criteria
      H1:  Same criteria
      H4:  EMA 9>34>50, EMA200 below price
      D1:  EMA 9>34, EMA50>200 (golden cross)
    Lot size recommendation: 1.2–1.5× in strong trends
    Historical: +$1,268 profit from last 10 bullish trends (74.5% win rate)

  E5-041 — SUPPORT/RESISTANCE BROKEN (T41):
    Break validation (ALL 6 required):
      1. Close beyond level (not just wick)
      2. Break size > 30 pips
      3. Strong candle close (>70% body)
      4. Volume > 200% of 50-bar average
      5. No immediate reversal (stable 10+ min)
      6. Multiple TF confirmation
    Role reversal explanation:
      Old support → new resistance (SELL opportunities below)
      Old resistance → new support (BUY opportunities above)
    EA pending orders updated (old tree cancelled, new tree proposed)

  E5-042 — PATTERN DETECTED >80% CONFIDENCE (T42):
    Pattern confidence scoring shown:
      Quality/completion: 30% weight
      Volume confirmation: 25% weight
      S/R location: 25% weight
      Timeframe significance: 20% weight
    Raw score × 0.93 = displayed confidence (conservative factor)
    H&S example: 93 raw → shown as 87%
    Action recommendation per confidence:
      >= 70%: "🟢 TRADE NOW — High probability setup"
      50–69%: "🟡 WAIT — Monitor for confirmation"
      <  50%: "🔴 SKIP — Insufficient probability"

  E5-043 — TRENDLINE TOUCH ALERT:
    Which trendline (100-bar/70-bar etc.) | Priority score |
    Touch count update | Confluence with S/R level |
    Entry recommendation if applicable

  E5-044 — VOLUME SPIKE DETECTED:
    Current volume vs average | Potential implication (breakout vs reversal) |
    Active S/R levels nearby | News correlation check

  E5-045 — REGIME CHANGE (G3.07):
    Old regime → New regime | Parameter adjustments applied |
    Trading implications | Expected duration of regime

18.9 E6 ADMINISTRATION/ERROR TEMPLATES — COMPLETE (6 templates)
═══════════════════════════════════════════════════════════════

  E6-043 — ORDER EXECUTION FAILED (T50):
    Error code reference (complete):
      ERR_133: Trade disabled by broker (maintenance) → Wait/contact
      ERR_134: Not enough margin → Close/cancel existing orders
      ERR_136: No prices (market closed) → Check hours/connection
      ERR_138: Requote → Price changed, retry with new price
      ERR_145: Modification denied → Cancel and recreate
    Auto-retry status (attempts 1/2/3 of EE_MAX_RETRY=3)
    Margin diagnostic:
      At 103% margin: Auto-close 1 worst position (EA protection)
      At 101.5%: Auto-close 2 positions
      At 100%: Broker margin call (broker force-closes, EA cannot prevent)

  E6-044 — CONNECTION LOST (T50 variant):
    Retry attempt N of 10 | Impact on open positions | Last known P&L |
    Auto-reconnect running | Estimated reconnect time

  E6-045 — CONNECTION RESTORED:
    Downtime duration | Positions verified (count matches) |
    Missed events during downtime | Resync complete

  E6-046 — INVALID PARAMETERS DETECTED:
    Validation rules (confirmed from Parameters.mqh):
      BounceDistance < 5 pips → REJECT
      MaxGridLevels < 1 or > 20 → REJECT
      TakeProfit < 5 pips → REJECT
      MagicNumber <= 0 → REJECT
      EnableAutoMode AND ManualSupport set → WARNING (not error)
      EnableTelegram AND empty token/chatID → WARNING (not error)
    Which parameter failed | Corrected value suggestion

  E6-047 — DATA SYNC ERROR:
    Position count mismatch (MT5 vs EA registry) |
    Resync action taken | Positions recovered or lost

  E6-048 — RECOVERY MODE ACTIVATED:
    Trigger: 5 errors in 5 minutes
    Exit conditions (ALL 3 must be met):
      Margin > 120% for 5 consecutive minutes
      Free margin > $500
      No errors for 10 minutes
    What recovery mode does: reduces lot size to minimum,
    disables new grid additions, monitors existing only

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 19 — VOICE ALERT ENGINE (COMPLETE SPEC)                ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

19.1 IMPLEMENTATION METHODS (Priority Order)
═════════════════════════════════════════════

  Method A — Windows SAPI (Primary):
    Implementation: Windows PowerShell ShellExecuteA (NO custom DLL required)
    Text sanitization before PS command: removes ", ', $, % characters
    PowerShell command: `powershell -Command "Add-Type -A System.Speech; ..."`
    Supported on: Windows MT5 installations only
    Latency: ~200ms (async — does NOT block EA)

  Method B — WAV File Playback (Fallback):
    Implementation: MT5 native PlaySound() function
    Files location: MQL5/Sounds/SK_EA/*.wav
    Pre-recorded files needed: one per major event type
    Fallback trigger: Method A unavailable (Linux/Mac MT5) or SAPI init fails

  Method C — Visual Only (Always Active):
    Dashboard Panel 13 activity log always shows voice events
    Telegram notification always fires regardless of voice availability
    No audio output — visual confirmation only

  Detection priority: Method A → if fail → Method B → if fail → Method C

19.2 VOICE QUEUE SYSTEM
═════════════════════════

  Queue size:     50 slots (ring buffer)
  Deduplication:  Same event within 30 seconds → suppressed (not queued again)
  Processing:     Bubble-sort by priority before each dequeue (highest first)
  On overflow:    Oldest lowest-priority items dropped

  Priority levels:
    P1 CRITICAL (1): Immediate, interrupts lower priority
      Events: Hedge activated, Circuit Breaker, Daily loss limit,
              Force Close imminent, Equity L4 emergency
    P2 WARNING (2):  Urgent, queued behind active critical
      Events: Breakeven activated, Spread extreme block,
              FC_DERISK state, A3-031 triggered, Shadow hedge convert
    P3 INFO (3):     Normal, queued in order received
      Events: Grid leg opened, TP hit, Level detected, Level invalidated,
              Analysis report ready, Pattern detected

19.3 NUMBERTWORDS() — COMPLETE MQL5 IMPLEMENTATION
════════════════════════════════════════════════════

  Converts prices/dollar amounts to natural speech:
    $4,781.00 → "four thousand seven hundred eighty-one dollars"
    $47.50    → "forty-seven dollars fifty cents"
    1.09845   → "one point zero nine eight four five"

  Function handles:
    Integer dollar amounts (whole numbers)
    Cent amounts (fractional dollars)
    Forex prices (decimal prices said digit by digit after decimal)
    Thousands separator removal (no "comma" in speech)

19.4 VOICE ALERT EVENT MAPPING (27 Events + System Events)
════════════════════════════════════════════════════════════

  ┌────────────────────────────────────────────────────────┬──────┬─────┐
  │ Event                                                  │ P    │ V   │
  ├────────────────────────────────────────────────────────┼──────┼─────┤
  │ E001: BUY L1 entry                                     │  P3  │ Yes │
  │ E002–E008: Grid level additions                        │  P3  │ Yes │
  │ E009–E010: Take Profit hit                             │  P3  │ Yes │
  │ E011–E012: Breakeven activated                         │  P2  │ Yes │
  │ E013–E014: Hedge activated (breakthrough)              │  P1  │ Yes │
  │ E015: Shadow hedge conversion                          │  P2  │ Yes │
  │ E016: No-Loss auto-booking                             │  P2  │ Yes │
  │ E017: Force Close Prevention (DERISK)                  │  P1  │ Yes │
  │ E018: Micro recovery step                              │  P3  │ Yes │
  │ E019: Auto level detected                              │  P3  │ Yes │
  │ E020: Level invalidated                                │  P3  │ Yes │
  │ E021–E022: Stop tree placed                            │  P3  │ Yes │
  │ E023–E025: Limit tree placed/filled                    │  P3  │ Yes │
  │ E026: Circuit Breaker EMERGENCY                        │  P1  │ Yes │
  │ E027: Semi-Auto approval needed                        │  P2  │ Yes │
  │ Margin < 150%                                          │  P1  │ Yes │
  │ Daily loss 80% used                                    │  P2  │ Yes │
  │ Daily loss 100% (limit hit)                            │  P1  │ Yes │
  │ Spread extreme (> MaxSpread × 2)                       │  P2  │ Yes │
  │ News block activated                                   │  P3  │ Yes │
  │ News block cleared                                     │  P3  │ Yes │
  │ Adaptive parameter change                              │  P3  │ Opt │
  │ EA startup                                             │  P3  │ Yes │
  └────────────────────────────────────────────────────────┴──────┴─────┘

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 20 — INFRASTRUCTURE (COMPLETE DETAILED SPEC)           ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

20.1 ECONOMIC CALENDAR API
═══════════════════════════

20.1.1 Endpoint Chain (Primary → Fallback)

  Primary:   ForexFactory JSON API
    URL:     https://nfs.faireconomy.media/ff_calendar_thisweek.json
    Format:  JSON array of weekly events
    Update:  Sunday 00:00 GMT (weekly refresh)
    Content: High/Medium/Low impact events for all currencies

  Fallback 1: Investing.com
    Method:  HTTP POST with JSON date body
    Format:  Different schema — EA normalizes to internal struct

  Fallback 2: TradingEconomics
    Method:  REST GET
    Format:  Different schema — EA normalizes

  Local Cache:
    File:    MQL5/Files/SK_STOP_BOT/news_cache.json
    Format:  Normalized 12-field schema per event

20.1.2 news_cache.json Schema (12 Fields Per Event)

  {
    "eventId":         "FF-20260418-USD-001",      // {source}-{YYYYMMDD}-{currency}-{seq}
    "eventTimeUTC":    1745000400,                  // Unix timestamp
    "currency":        "USD",
    "title":           "Non-Farm Payrolls",
    "impact":          3,                           // 3=High 2=Medium 1=Low
    "forecast":        "195K",
    "previous":        "187K",
    "actual":          "",                          // Empty until released
    "pauseWindowStart":1744997400,                  // -30 min
    "pauseWindowEnd":  1745003400,                  // +30 min
    "sourceProvider":  "ForexFactory",
    "lastRefreshUTC":  1744999200
  }

  eventId format: {source}-{YYYYMMDD}-{currency}-{seq}
  Used for deduplication across refreshes (same event = same ID)

20.1.3 MT5 WebRequest Setup (Mandatory)

  Required configuration:
    MT5 → Tools → Options → Expert Advisors → Allow WebRequest for listed URLs
    Add: https://nfs.faireconomy.media
    Add: https://api.investing.com (fallback)
    Add: https://api.tradingeconomics.com (fallback)
    Add: https://api.telegram.org (Telegram)

  MQL5 implementation pattern:
    Uses WebRequest() built-in function
    IMPORTANT: NewsCalendar.mqh uses TimeGMT() NOT TimeCurrent()
    This ensures correct timezone handling regardless of broker server TZ

  XAUUSD currency mapping:
    XAUUSD → filters for USD events (Gold affected by USD events)
    Custom mapping table in EA: XAU→USD, XAG→USD, etc.

20.1.4 Failure Behavior Table

  ┌───────────────────────────┬────────────────────────────────────────────┐
  │ Condition                 │ Action                                     │
  ├───────────────────────────┼────────────────────────────────────────────┤
  │ API down, cache < 4h old  │ Use cache — no disruption to trading       │
  │ API down, cache 4–24h old │ Use cache + dashboard staleness warning    │
  │ API down, cache > 24h old │ Disable news filter + Telegram alert       │
  │ All APIs down, no cache   │ Disable filter + voice "News filter offline"│
  │ g_NC_Available = false    │ NEVER blocks trading — filter disabled     │
  └───────────────────────────┴────────────────────────────────────────────┘

20.2 EXPORT ENGINE — COMPLETE SPEC
════════════════════════════════════

20.2.1 trades.csv — 23 Columns (Code-Authoritative)

  Column definitions with types and examples:

  ┌────┬──────────────────────┬──────────┬─────────────────────────────┐
  │ #  │ Column Name          │ Type     │ Example                     │
  ├────┼──────────────────────┼──────────┼─────────────────────────────┤
  │  1 │ ticket               │ uint64   │ 985201                      │
  │  2 │ symbol               │ string   │ EURUSD                      │
  │  3 │ direction            │ string   │ BUY                         │
  │  4 │ open_time            │ datetime │ 2026-01-18 10:32:44         │
  │  5 │ close_time           │ datetime │ 2026-01-18 10:51:18         │
  │  6 │ open_price           │ double   │ 1.09784                     │
  │  7 │ close_price          │ double   │ 1.09884                     │
  │  8 │ lots                 │ double   │ 0.24                        │
  │  9 │ gross_pnl            │ double   │ 24.00                       │
  │ 10 │ commission           │ double   │ 1.68                        │
  │ 11 │ net_pnl              │ double   │ 22.32                       │
  │ 12 │ pips_net             │ double   │ 10.0                        │
  │ 13 │ grid_level           │ int      │ 1                           │
  │ 14 │ event_id             │ string   │ EV_E001                     │
  │ 15 │ close_reason         │ string   │ TP                          │
  │ 16 │ confidence_score     │ double   │ 87.5                        │
  │ 17 │ spread_at_open       │ int      │ 2                           │
  │ 18 │ balance_after        │ double   │ 10272.32                    │
  │ 19 │ equity_after         │ double   │ 10278.45                    │
  │ 20 │ sr_level_id          │ string   │ SR_20260118_10950           │
  │ 21 │ pattern_code         │ string   │ BULLISH_ENGULFING           │
  │ 22 │ session_at_open      │ string   │ LONDON                      │
  │ 23 │ hedge_flag           │ int      │ 0                           │
  └────┴──────────────────────┴──────────┴─────────────────────────────┘

  close_reason values (13 canonical):
    TP, BE, HEDGE_RECOVERY, MANUAL, CIRCUIT_BREAKER, DAILY_LOSS,
    EMERGENCY, NO_LOSS_BOOKING, TRAILING, SPREAD_CLOSE,
    EXPIRY, CANCELLED, SESSION_END

  confidence_score field:
    Stores the AdjustedConfidence at time of trade entry
    Enables post-analysis: "Were high-confidence trades more profitable?"
    Unique insight not in original specification — added by MQL5 code

20.2.2 Additional Export Files

  equity_YYYYMMDD.csv:
    Fields: timestamp, balance, equity, floating_pnl, margin_level, open_positions
    Sampled every EquitySampleSec (default 60) seconds
    Used for equity curve rendering in reports

  sr_levels.csv (NEW — from Perplexity Batch 16):
    Fields: level_id, price, direction, raw_score, touch_count, mtf_alignment,
            detection_time, last_touch_time, breach_count, status
    Exported at each daily reset

  events_log.csv (NEW — from Perplexity Batch 16):
    Fields: timestamp, event_id, event_name, symbol, direction, details
    Continuous log of all 27 event types

  monthly_report.pdf (NEW — from Perplexity Batch 16):
    Generated on 1st of each month for previous month
    Comprehensive P&L analysis, equity curve, trade breakdown

20.2.3 HTML Daily Report — 5-Section Layout

  Section 1: Performance Overview
    P&L bar chart | Win rate gauge | Drawdown timeline |
    Key metrics table (PF, Sharpe, Win Rate, Max DD)

  Section 2: Trade Log
    Full trades.csv data rendered as sortable HTML table
    Color-coded: green (profit) | red (loss) | yellow (breakeven)

  Section 3: Grid Analysis
    Heatmap: grid level vs hour of day (shows which levels perform best when)
    Avg depth | Success rate per level | Best/worst sequence

  Section 4: Pattern Performance
    Per-pattern: count | win rate | avg profit | avg loss
    Session performance: per-session breakdown

  Section 5: Account Equity Curve
    Line chart: 7-day equity by hour
    Timeframe selector: 7D | 30D | 90D | All Time

20.2.4 ZIP Bundle Structure

  Bundle naming:  SK_EA_export_{YYYYMMDD}.zip
  Contents:       trades_YYYYMMDD.csv + equity_YYYYMMDD.csv + daily_summary.html
                  + sr_levels.csv + events_log.csv + adaptive_state_{SYMBOL}.json
  Retention:      30 ZIP bundles max (auto-purge oldest)
  Daily cycle:    Fires at DayResetHour + 1 (1 hour after statistical reset)

20.3 WEBSOCKET SERVER (v5.0 — File-Polling Mode)
══════════════════════════════════════════════════

  ⚠️ CRITICAL ARCHITECTURE NOTE:
    v5.0 WebSocket = FILE-POLLING ONLY (not a real TCP server)
    Real TCP server on port 8765 is FUTURE WORK
    WebSocket.mqh in current code writes JSON files for polling

  Polling files written every 30 seconds (via OnTimer dispatch):
    ws_tick.json:   Current Bid/Ask/Spread/ATR/session
    ws_events.json: Last 20 EA events (ring buffer)
    ws_queue.json:  Pending outbound messages

  Auth: FNV-1a hash algorithm
  Channel naming (ready for future TCP implementation):
    wspositions, wsperformance, wslevels, wshedge,
    wssystemstatus, wspendingorders, wsdailyreset, wsmarketconditions

  Future TCP Server (when implemented):
    Port: 8765
    Protocol: WebSocket (RFC 6455)
    Auth: SHA-256 key hashing with rotation
    6-state connection lifecycle: DISCONNECTED → CONNECTING → HANDSHAKE →
      CONNECTED → SUBSCRIBED → DISCONNECTING
    All 15 message types with full JSON schemas
    Heartbeat: 30-second ping/pong
    Reconnect: exponential backoff 1s→2s→4s→8s→16s→max 60s

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║         SECTION 21 — AI ANALYSIS ENGINE (PHASE F — COMPLETE)           ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

21.1 ENGINE OVERVIEW
═════════════════════

  Type:    Deterministic rule-based text generator. NOT neural network.
  Purpose: Generate human-readable market analysis from structured EA data
  Mode:    Non-blocking — all generation via OnTimer() state machine
           NEVER runs in OnTick() (would lag price processing)
  States:  10-state AE machine (AE_IDLE through AE_COMPLETE)
  Performance: 2,845 candles processed | 1,247 calculations per full analysis

21.2 OPERATING TRIGGERS (3 Modes)
═══════════════════════════════════

  MODE A — Scheduled (automatic):
    Schedule: Every 6 hours at UTC 00:00/04:00/08:00/12:00/16:00/20:00
    Output: Template 10.2 (Quick Analysis)
    Auto-sends to Telegram if EnableTelegram = true

  MODE B — Event-Driven (automatic):
    Triggers (any one fires an analysis):
      Pattern detected with confidence >= 70%     → Template 10.5
      ATR spike (> 1.5× 30-day average)           → Template 10.2
      News event completed (post-event analysis)   → Template 10.2
      Spread normalized after extreme block        → Template 10.2
      Regime change detected (G3.07)               → Template 10.2
    Auto-sends to Telegram

  MODE C — On-Demand (user-initiated):
    Telegram commands: /analyze /quick /support /resistance /risk /entry /cluster
    Dashboard: [ANALYZE NOW] button → modal with 3 choices
    Output: Selected template delivered to Telegram + cached in memory

21.3 GENERATION STATE MACHINE (10 States)
═══════════════════════════════════════════

  Chunked generation prevents any single timer call from blocking:

  AE_IDLE         → Waiting for trigger
  AE_COLLECT_DATA → Gather all market data (tick by tick across timer calls)
  AE_CALC_SR      → Calculate SR levels (chunked — one level per call)
  AE_CALC_TREND   → Calculate EMA + MTF trend (per timeframe)
  AE_CALC_PATTERN → Pattern detection (one pattern family per call)
  AE_CALC_VOLUME  → Volume analysis
  AE_CALC_PIVOT   → Pivot point calculations (3 methods)
  AE_ASSEMBLE     → Assemble template sections
  AE_SEND         → Send to Telegram (chunked if > 4096 chars)
  AE_COMPLETE     → Clean up, return to AE_IDLE

  Generation times:
    Template 10.1 (Detailed, ~1000 words): 3.2 seconds over ~6 timer calls
    Template 10.2 (Quick, ~300 words):     0.82 seconds (~2 timer calls)
    Template 10.3/10.4 (Deep SR):          2.84–2.91 seconds
    Template 10.5 (Pattern alert):         0.68 seconds (~1-2 calls)
    Templates 10.6/10.7:                   1.42–1.68 seconds

21.4 TEMPLATE 10.1 — DETAILED ANALYSIS REPORT
═══════════════════════════════════════════════

  Report ID: ANLYS-{YYYYMMDD}-{HHMMSS}-{SYMBOL}-{TF}-DETAILED
  Length:    800–1,200 words | 9 subsections

  10.1.1 MARKET SNAPSHOT
    {CURRENT_PRICE} | {CURRENT_SPREAD} (Normal/High/Very High/Extreme)
    {24H_RANGE} pips | {24H_CHANGE_PIPS} | {SESSION_NAME}
    {PRICE_POSITION_PCT}% of daily range | {DIRECTION} with {VELOCITY} pips/hour

  10.1.2 SUPPORT & RESISTANCE ANALYSIS
    Per level: {LEVEL_LABEL} | {LEVEL_PRICE} | {LEVEL_DISTANCE} pips |
    {LEVEL_STRENGTH}/100 | {TOUCH_COUNT} touches | {LAST_TEST} |
    {MTF_CONFIRMATION} | {CONFLUENCE_LIST} | {HISTORICAL_SUCCESS}% |
    {AI_ASSESSMENT} | {WEAKNESS_NOTE} (if confidence declining)

  10.1.3 TRENDLINE ANALYSIS (5-Level System)
    Per trendline: {TL_LABEL} | {TL_LOOKBACK} | {TL_TYPE} |
    {TL_CURRENT_PRICE} | {TL_DISTANCE} pips | {TL_SLOPE} |
    {TL_TOUCH_POINTS} | {TL_PRIORITY_SCORE}/{MAX_SCORE} |
    {TL_CONFIDENCE_PCT}% | {TL_LAST_TOUCH} | {TL_NESTED_LEVELS} |
    {TL_CONFLUENCE_ZONE} | {TL_VOLUME_CONF} | {TL_SIGNAL}

  10.1.4 MULTI-TIMEFRAME TREND
    Per TF (M15/M30/H1/H4/D1):
    {TF_TREND} | {TF_STRENGTH}% | {TF_EMA_ALIGNMENT} |
    EMA values: 9/34/50/200 | {TF_CROSSOVER} (N bars ago) | {TF_MOMENTUM}
    Overall trend summary with weighted formula:
    Weighted = M15×0.10 + M30×0.15 + H1×0.25 + H4×0.30 + D1×0.20

  10.1.5 VOLATILITY ANALYSIS
    ATR(14) current vs 30-day avg | {ATR_CLASSIFICATION} |
    {ATR_PERCENTILE}th percentile | 7-day ATR range |
    RSI(14): value / zone / divergence check |
    MACD(12,26,9): line / signal / histogram / crossover |
    Stochastic(14,3,3): %K / %D / status

  10.1.6 PATTERN RECOGNITION
    Per pattern found:
    {PATTERN_RANK} | {PATTERN_NAME} | {PATTERN_EMOJI} | {PATTERN_TF} |
    {PATTERN_BAR_AGO} | {PATTERN_LOCATION} | {PATTERN_DETAILS} |
    {PATTERN_CONFIDENCE}/100 | {PATTERN_WIN_RATE}% | {PATTERN_SIGNAL}

  10.1.7 TRADING RECOMMENDATION
    {OVERALL_BIAS} with {BIAS_CONFIDENCE}%
    Primary setup box: {SETUP1_NAME} | {SETUP1_ENTRY} | {SETUP1_TP} |
    {SETUP1_GRID} | {SETUP1_LOTS} | {SETUP1_RR} | {SETUP1_PROBABILITY}% |
    {SETUP1_CONFIDENCE}/100 | {SETUP1_RATIONALE} (6-point list) |
    {SETUP1_TRIGGER_WINDOW} | Auto/Semi-Auto mode execution note

  10.1.8 UPCOMING NEWS EVENTS
    Per event (up to 3):
    {EVENT_TIME} (in X minutes) | {EVENT_PRIORITY} | {EVENT_COUNTRY} |
    {EVENT_NAME} | Forecast: {FORECAST} vs Previous: {PREVIOUS} |
    {EVENT_EXPECTED_MOVE} pips | {EVENT_EA_ACTION} | {EVENT_SPREAD_WARNING}

  10.1.9 CONFLUENCE CLUSTER ANALYSIS
    Top 3 resistance + top 3 support clusters:
    {CLUSTER_RANGE} | {CLUSTER_CENTER} | {CLUSTER_SCORE}/100 |
    {CLUSTER_DISTANCE} pips | {CLUSTER_WIDTH} pips |
    {CLUSTER_SOURCES} (pivot/TL/Fib/SR level list)
    Pivot system data: Classical PP/R1-3/S1-3 | Fibonacci | Camarilla

21.5 TEMPLATE 10.7 — RISK ASSESSMENT (11 Subsections)
═══════════════════════════════════════════════════════

  NOTE: 11 subsections (NOT 9 as earlier docs stated — Part 07B authoritative)

  10.7.1  Account Overview & Exposure
  10.7.2  Open Positions Risk Analysis
  10.7.3  Pending Orders Risk Analysis
  10.7.4  Currency Concentration Risk
  10.7.5  Correlation Risk Matrix
  10.7.6  Margin Risk Assessment
  10.7.7  Drawdown Analysis (Current + Historical)
  10.7.8  Portfolio Health Grade (letter A–F)
  10.7.9  Recommended Actions (Immediate timeline)
  10.7.10 Actionable Recommendations (Short + Medium term)
  10.7.11 Monitoring & Alerts (ongoing watch conditions)

  Portfolio Risk Score Formula (6 factors):
    Weighted Risk = (Position × 0.30) + (Margin × 0.20) + (Correlation × 0.20)
                  + (Drawdown × 0.15) + (Time × 0.10) + (Concentration × 0.05)
    Ranges: 0–30=🟢 LOW | 31–60=🟡 MODERATE | 61–100=🔴 HIGH
    Grades: 95–100=A+ | 90–94=A | 85–89=A− | 75–84=B | 60–74=C | <60=F

21.6 TEMPLATE 10.8 — 5-LEVEL TRENDLINE ALGORITHM (UNIQUE)
════════════════════════════════════════════════════════════

  This template was ABSENT from all earlier documentation.
  Discovered in Foundation Part 07B (Section 10.8).
  Provides dedicated deep-dive into trendline detection system:

  10.8.1 20-Bar Intraday Trendline Detection
  10.8.2 30-Bar Short-Term Trendline Detection
  10.8.3 50-Bar Tertiary Trendline Detection
  10.8.4 70-Bar Secondary Trendline Detection
  10.8.5 100-Bar Primary Trendline Detection
  10.8.6 Parallel Execution & Weighted Scoring
  10.8.7 Nested Level Identification
  10.8.8 Trendline Touch Signal Generation
  10.8.9 Integration with SR Grid Trading System

21.7 TEMPLATE 10.9 — PIVOT POINT SYSTEM (CORRECTION)
═══════════════════════════════════════════════════════

  CLARIFICATION (from Verification Report 1 + Part 07B):
  Section 10.9 = PIVOT POINT SYSTEM (not Manual Decision Tree!)
  The Manual Entry Decision Tree = F.3 (separate numbering system)

  10.9.1 Classical Pivot Point System
  10.9.2 Fibonacci Pivot Point System
  10.9.3 Camarilla Pivot Point System
  10.9.4 Proximity Clustering Algorithm (15–20 pip tolerance)

21.8 F.3 MANUAL ENTRY DECISION TREE (8-Step Scoring)
══════════════════════════════════════════════════════

  Purpose: Pre-trade validation for manual entries (Semi-Auto or Manual Mode)
  Threshold: Score >= 68 = APPROVE (Grade C+) | < 68 = REJECT

  8-Step Scoring (100 points total):

  ┌──────┬────────────────────────────────────┬────────────────────────────┐
  │ Step │ Criterion                          │ Points                     │
  ├──────┼────────────────────────────────────┼────────────────────────────┤
  │   1  │ Price proximity to S/R level       │ 0–20 pts                   │
  │   2  │ Level strength (raw score)         │ 0–20 pts                   │
  │   3  │ Volume confirmation                │ 0–10 pts                   │
  │   4  │ RSI alignment                      │ 0–10 pts                   │
  │   5  │ Pattern confirmation               │ 0–15 pts                   │
  │   6  │ Trend alignment (EMA)              │ 0–10 pts                   │
  │   7  │ Session quality                    │ 0–5 pts                    │
  │   8  │ Risk gate check                    │ 0–10 pts                   │
  ├──────┼────────────────────────────────────┼────────────────────────────┤
  │      │ TOTAL                              │ 0–100 pts                  │
  └──────┴────────────────────────────────────┴────────────────────────────┘

  Grade thresholds:
    A (90–100): Elite setup — execute immediately
    B (80–89):  Strong setup — execute with standard lot
    C (68–79):  Acceptable — execute with reduced lot (−20%)
    D (50–67):  Marginal — wait for improvement
    F (<50):    Reject — do not trade

  Latency requirement: < 1 second for complete validation
  Output: Grade + total score + per-step breakdown shown in dashboard Panel 11

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

END OF PART 3B — CONTINUES IN PART 4
Next: ML Intelligence Engine (All 7 Models Full Spec) |
      External AI API Gateway | Update Engine | MQL5 Structs Complete |
      9-State FSM Deep Dive | Cross-Feature Conflict Table

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
