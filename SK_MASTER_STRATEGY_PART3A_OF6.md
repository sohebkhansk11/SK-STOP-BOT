# ████████████████████████████████████████████████████████████████████████
# SK STOP BOT — COMPLETE MASTER STRATEGY & DEVELOPMENT DOCUMENT
# PART 3A OF 6 — THE PREVIOUSLY MISSING PART
# COVERS: Section 16 (Dashboard — 13 Panels Complete Pixel-Perfect) |
#         Section 17 (Telegram — 70 Commands Full Spec & Response Formats) |
#         Section 18.1–18.4 (Templates Architecture | Short Formats | Critical Full Content)
#
# NOTE: Part 3B covers Sections 18.5–21 (continuation).
#       Read Part 3A THEN Part 3B for complete coverage of Sections 16–21.
# SOURCE: Dashboard.mqh(561L) | Telegram.mqh(918L) | PART-06 templates(9,000L)
#         Foundation Parts 04–06 | Response2 | Design Prospectus
# ████████████████████████████████████████████████████████████████████████

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 16 — DASHBOARD DESIGN (13 PANELS — COMPLETE PIXEL SPEC)     ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

16.1 DASHBOARD ARCHITECTURE
════════════════════════════

  AUTH-03 ABSOLUTE RULE: Dashboard panels = 13. Never 9, 10, or 12.

  Two rendering modes (switchable at runtime without EA restart):
    MODE_STANDARD:      MT5 text+rectangle objects — always available (all builds)
    MODE_GLASSMORPHISM: Modern glass-panel UI — MT5 build 2600+ required

  Commands to switch:
    /dbglass    → Glassmorphism mode (Telegram.mqh C.3 confirmed)
    /dbstandard → Standard ASCII mode

  Design constants (Dashboard.mqh — code-authoritative):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  DS_COL_BG_PANEL     = C'18,26,42'    // Dark navy — panel fill    │
  │  DS_COL_BG_GLASS     = C'28,40,65'    // Glass — slightly lighter  │
  │  DS_COL_PROFIT       = C'80,220,130'  // Profit green              │
  │  DS_COL_LOSS         = C'230,80,80'   // Loss red                  │
  │  DS_COL_STATUS_OK    = C'80,200,100'  // Green status              │
  │  DS_COL_STATUS_WARN  = C'240,190,60'  // Yellow warning            │
  │  DS_COL_STATUS_DANGER= C'240,120,40'  // Orange danger             │
  │  DS_COL_STATUS_CRIT  = C'230,60,60'   // Red critical              │
  │  DS_COL_HEDGE        = C'140,200,240'  // Blue hedge state         │
  │  DS_COL_NEUTRAL      = C'180,180,180'  // Gray neutral             │
  │  DS_COL_TEXT_DIM     = C'120,140,160'  // Dimmed text              │
  │  DS_COL_TITLE        = C'255,255,255'  // White titles             │
  └─────────────────────────────────────────────────────────────────────┘

  Layout constants (Dashboard.mqh — code-authoritative):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  #define DB_PANEL_WIDTH    280  // Pixels wide (confirmed in code)  │
  │  #define DB_TITLE_HEIGHT    20  // Title bar height                 │
  │  #define DB_LINE_HEIGHT     16  // Each data row                    │
  │  #define DB_PANEL_PADDING    6  // Internal vertical padding        │
  │  #define DB_PANEL_GAP        4  // Gap between stacked panels       │
  └─────────────────────────────────────────────────────────────────────┘

  Update throttle:
    g_DB_UpdateEvery = 3 (redraw every 3 ticks only — prevents chart lag)
    g_DB_UpdateTick increments each call; resets at 3

  Glassmorphism toggle:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  void Dashboard_SetGlassMode(bool on) {                             │
  │     g_DB_GlassMode = on;                                            │
  │     Dashboard_Destroy();  // Remove ALL existing chart objects      │
  │     Dashboard_Init(on);   // Recreate full panel set                │
  │  }                                                                  │
  │  // Keyboard shortcut: D key toggles (OnChartEvent)                 │
  └─────────────────────────────────────────────────────────────────────┘

  Margin level color thresholds (DB_MarginColor):
    >= 300%: DS_COL_STATUS_OK    (green — healthy)
    >= 200%: DS_COL_STATUS_WARN  (yellow — watch)
    >= 120%: DS_COL_STATUS_DANGER (orange — danger)
    <  120%: DS_COL_STATUS_CRIT  (red — critical)

16.2 ALL 13 PANELS — AUTHORITATIVE CONTENT TABLE
══════════════════════════════════════════════════

  ┌──────┬───────────────────────┬──────┬──────────────────────────────────────────────────┐
  │  ID  │ Panel Name            │ Rows │ Content                                          │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P01  │ EA STATUS             │   4  │ 9-state badge (S0–S8) | Session name | Spread    │
  │      │                       │      │ pips color-coded | Uptime HH:MM:SS               │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P02  │ MARKET REGIME         │   3  │ REGIME badge (BULL/BEAR/RANGING/VOLATILE) |      │
  │      │                       │      │ ATR current in pips | EMA 9/34/50/200 alignment  │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P03  │ BUY GRID              │   5  │ Active levels (N/MaxGrid) | Avg entry price |    │
  │      │                       │      │ Floating PnL $ (color-coded) | Total lots |      │
  │      │                       │      │ Deepest level reached | Spacing at open           │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P04  │ SELL GRID             │   5  │ Mirror of P03 for SELL direction                 │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P05  │ HEDGE STATUS          │   3  │ BUY grid hedge status (REAL/SHADOW/MICRO/NONE) | │
  │      │                       │      │ SELL grid hedge status | Total locked loss $      │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P06  │ NO-LOSS AUTO (A3-031) │   3  │ NL state (MONITORING/TRIGGERED/LOCKED/RESET) |  │
  │      │                       │      │ Peak floating PnL $ | Arm threshold $             │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P07  │ FC-PREVENTION (A3-032)│   2  │ FC tier badge (WATCH/FREEZE/DERISK/FORCE) |     │
  │      │                       │      │ Margin level % | Force timer countdown if active  │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P08  │ CIRCUIT BREAKER       │   3  │ CB status (ACTIVE/STANDBY) | Trigger reason |   │
  │      │                       │      │ Resume code (when active)                         │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P09  │ SEMI-AUTO             │   3  │ Pending suggestion: DIR @ PRICE | TP | Conf% |  │
  │      │                       │      │ Countdown timer to expiry | Status badge          │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P10  │ PENDING TREES         │   4  │ P001 Buy Stop status (N levels, base price) |   │
  │      │                       │      │ P002 Sell Stop | P007 Buy Limit | P008 Sell Limit │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P11  │ PERFORMANCE TODAY     │   5  │ Trades today | TP hits | SL hits |              │
  │      │                       │      │ Today PnL $ (color-coded) | Current drawdown %   │
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P12  │ ECONOMIC CALENDAR     │   3  │ Next high-impact event title | Time until (MM:SS)│
  │      │                       │      │ Impact level (HIGH/MEDIUM/LOW) + affected currency│
  ├──────┼───────────────────────┼──────┼──────────────────────────────────────────────────┤
  │ P13  │ ADAPTIVE LEARNING     │   3  │ G3 state (LEARNING/ADAPTING/MONITORING/RESET) | │
  │      │                       │      │ Latest Sharpe ratio | Next review countdown       │
  └──────┴───────────────────────┴──────┴──────────────────────────────────────────────────┘

16.3 PANEL STATE BADGES — ALL POSSIBLE VALUES
═════════════════════════════════════════════

  P01 EA State Badges:
    S0_INIT:           ⚙️ INITIALISING  (gray)
    S1_IDLE:           ✅ IDLE          (green)
    S2_SIGNAL_DETECT:  🔍 SCANNING      (blue pulse)
    S3_ACTIVE_TRADING: 📊 TRADING       (green pulse)
    S4_HEDGE_ACTIVE:   🛡️ HEDGED        (blue)
    S5_RECOVERY:       🔄 RECOVERING    (orange)
    S6_SAFETY_FREEZE:  🔒 FROZEN        (amber)
    S7_SAFETY_PAUSED:  ⏸️ PAUSED        (yellow)
    S8_EMERGENCY:      🚨 EMERGENCY     (red flashing)

  P02 Regime Badges:
    BULL_TREND:  🐂 BULL TREND    (dark green)
    BEAR_TREND:  🐻 BEAR TREND    (dark red)
    RANGING:     ↔️ RANGING       (neutral blue)
    VOLATILE:    ⚡ VOLATILE      (amber)

  P07 FC Tier Badges:
    FC_WATCH:    👁️ WATCHING      (yellow)
    FC_FREEZE:   🔒 FREEZE        (orange)
    FC_DERISK:   ⚠️ DERISK        (red)
    FC_FORCE:    💀 FORCE CLOSE   (dark red flashing)

  P08 CB Status Badges:
    STANDBY:     🟢 STANDBY       (green — normal)
    CB_ACTIVE:   🔴 CB ACTIVE     (red flashing — suspended)

16.4 PANEL P11 — DETAILED PERFORMANCE METRICS
═══════════════════════════════════════════════

  Line 1: Today's trades  [N won] / [M lost] / [K total]
  Line 2: TP hits  [green N] | SL hits [red M]
  Line 3: Today PnL  [$X.XX] — green if positive, red if negative
  Line 4: Current DD  [N.N%] — green (<3%), yellow (3-5%), red (>5%)
  Line 5: Win rate  [NN%] — calculated as wins / (wins + losses)

  Additional statistics on expand (click):
    Best trade today: +$XX.XX at HH:MM
    Worst trade today: -$XX.XX at HH:MM
    Average TP distance: NN pips
    Average win duration: HH:MM
    Commission paid today: $X.XX

16.5 PANEL QUICK ACTIONS — 8 BUTTONS (P09 area / quick strip)
═════════════════════════════════════════════════════════════

  ┌──────────────┬──────────────┬──────────────┬──────────────┐
  │ 🟢 CLOSE ALL │ 💰 CLOSE PRF │ 📉 CLOSE LSS │ ⚖️ BREAKEVEN │
  ├──────────────┼──────────────┼──────────────┼──────────────┤
  │ 🔵 CLOSE BUY │ 🔴 CLOSE SEL │ 🛡️ HEDGE NOW │ 🔄 REFRESH   │
  └──────────────┴──────────────┴──────────────┴──────────────┘

  CLOSE ALL: Requires /confirmclose within 30 seconds (shows P&L impact)
  CLOSE LOSS: Shows total loss to be realised before confirm
  HEDGE NOW: Requires /confirmhedge within 30 seconds
  Others: Execute immediately or with optional confirm

16.6 FEATURE TOGGLES — 12 (AUTH-03 confirmed via Section 7.5.4)
═════════════════════════════════════════════════════════════════

  ┌────┬──────────────────────────────────┬─────────────┬──────────────────────┐
  │ #  │ Feature                          │ Default     │ Toggle Command       │
  ├────┼──────────────────────────────────┼─────────────┼──────────────────────┤
  │  1 │ Grid Trading                     │ ON          │ /toggle_grid         │
  │  2 │ Auto S/R Detection               │ OFF         │ /toggle_autodetect   │
  │  3 │ Hedging                          │ ON          │ /toggle_hedge        │
  │  4 │ Breakeven Protection             │ ON          │ /toggle_breakeven    │
  │  5 │ Telegram Notifications           │ ON          │ /toggle_telegram     │
  │  6 │ Voice Alerts                     │ ON          │ /toggle_voice        │
  │  7 │ Volume Filter                    │ ON          │ /toggle_volume_filter│
  │  8 │ Trend Filter                     │ OFF         │ /toggle_trend_filter │
  │  9 │ Dynamic TP                       │ OFF         │ /toggle_dynamic_tp   │
  │ 10 │ No-Loss Auto-Booking (A3-031)    │ ON          │ /togglenoloss        │
  │ 11 │ Force Close Prevention (A3-032)  │ ON          │ /toggleforceprev     │
  │ 12 │ Adaptive Learning Engine         │ ON          │ /toggleadaptive      │
  └────┴──────────────────────────────────┴─────────────┴──────────────────────┘

  ON visual:  Green LED indicator + "ON" text
  OFF visual: Gray LED indicator + "OFF" text
  Toggle confirmation: T49 settings template sent on critical feature toggle

16.7 KEYBOARD SHORTCUTS (EnableKeyboardShortcuts = true)
═════════════════════════════════════════════════════════

  Ctrl+D:   Toggle dashboard visibility (show/hide all panels)
  Ctrl+M:   Cycle trading mode (Manual → Auto → SemiAuto → back)
  Ctrl+1 through Ctrl+9: Toggle individual panels visible/hidden
  D:        Toggle Glassmorphism / Standard mode
  R:        Force refresh all panels immediately
  P:        Pause / resume trading (same as /pause command)
  A:        Trigger on-demand analysis (queue T10.1 generation)
  Q:        Quick analysis (queue T10.2 generation)
  All via: OnChartEvent(id, dparam, sparam, lparam) CHARTEVENT_KEYDOWN

16.8 ANALYZE NOW BUTTON POPUP (Panel P13 area)
═══════════════════════════════════════════════

  Click [ANALYZE NOW]:
    Modal overlay appears (center of chart, semi-transparent dark BG)
    3 option buttons:
      [📊 DETAILED ANALYSIS] → AE_RequestAnalysis() → Template 10.1
      [📤 SEND TO TELEGRAM]  → TG_Send(g_AE_LastOutput) → last cached analysis
      [✖ CLOSE]              → dismiss popup, no action
    Auto-dismiss: 30 seconds if no user interaction
    Countdown: "Closes in N seconds" shown in bottom of popup

16.9 GLASSMORPHISM DESIGN SYSTEM (From Dashboard_Conversion_Documentation.md — 712L)
═══════════════════════════════════════════════════════════════════════════════════

  CSS variables (for web/HTML companion dashboard):
    --bg-primary:    linear-gradient(135deg, #0f172a 0%, #1e293b 50%, #0f172a 100%)
    --glass-bg:      rgba(26, 35, 50, 0.85)
    --glass-border:  rgba(255, 255, 255, 0.1)
    --glass-shadow:  0 8px 32px rgba(0, 0, 0, 0.4)
    --success:       #10B981    --danger: #EF4444
    --warning:       #F59E0B    --info:   #3B82F6

  Responsive layout (3 breakpoints):
    Desktop (> 1920px):   Full layout, 380px panels, 12-column grid
    Laptop (1366–1920px): Scale to 340px panels
    Tablet (768–1366px):  Stack vertically, full-width panels
    Mobile (< 768px):     Single column, 2×2 button grid

  Z-index layers:
    Z-1 (base):   Dashboard background
    Z-100:        Panels
    Z-200:        Panel headers
    Z-300:        Modals, tooltips, popups

  HTML file total: 1,480 lines (complete companion web dashboard)

16.10 ASCII BOX STYLES (5 Options — ENUM_BOX_STYLE)
═════════════════════════════════════════════════════

  BOX_STYLE_DOUBLE  (default): ╔═══╗  — highest readability
  BOX_STYLE_SINGLE:            ┌───┐  — space-efficient
  BOX_STYLE_ROUNDED:           ╭───╮  — modern look
  BOX_STYLE_THICK:             ┏━━━┓  — bold emphasis
  BOX_STYLE_MIXED:             ╔───╗  — double top/bottom, single sides

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 17 — TELEGRAM INTEGRATION (70 COMMANDS — COMPLETE SPEC)     ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

17.1 BOT ARCHITECTURE
══════════════════════

  Platform:    Telegram Bot API — POLLING mode (not webhook)
  API:         https://api.telegram.org/bot{TOKEN}/getUpdates
  Poll rate:   Every 10 seconds (g_TG_PollIntervalSec = 10)
  Timeout:     5,000ms per HTTP request (TG_TIMEOUT_MS)
  Parse mode:  HTML (supports <b>, <i>, <code> tags in messages)
  Method:      POST for all message sends
  Max length:  4,096 characters per message (Telegram API limit)
  MT5 setup:   Add https://api.telegram.org to Allowed WebRequest URLs

  Authentication:
    TelegramBotToken (B5-002): NEVER log, export, or Telegram
    TelegramChatID (B5-003): target group, channel, or individual chat
    Startup validation: TG_ValidateToken() in OnInit — INIT_FAILED if invalid

  Two-step confirmation (30-second timeout pattern):
    Step 1: Command arrives → EA sends confirmation with details
    Step 2: User sends confirmation command within 30 seconds
    No response: "EXPIRED — action cancelled" auto-reply
    Used for: /closeall, /closeloss, /hedgenow, /emergency_stop

17.2 COMPLETE 70-COMMAND BREAKDOWN (AUTH-04 — by CODE category)
═════════════════════════════════════════════════════════════════

  From Telegram.mqh C.3 (code-authoritative — 70 handlers confirmed):

  STATUS CATEGORY (C01–C10): 10 commands
  ─────────────────────────────────────────
  /status      → Full EA status report (mode, balance, positions, grid, P&L)
  /balance     → Account financials (balance, equity, margin level, free margin)
  /positions   → Per-position detail table (paginated at > 10 positions)
  /hedge       → Hedge status (type, entry, lots, virtualPnL, locked loss)
  /regime      → Current market regime with explanation
  /drawdown    → Current/peak/max drawdown with progress bar
  /performance → Multi-period stats (today/week/month/all)
  /help        → Command list with descriptions
  /news        → Next 3 events + block status
  /trees       → All 4 pending tree summaries
  /nlstatus    → No-Loss Auto-Booking state (arm, peak, trigger)

  GRID CATEGORY (C11–C20): 10 commands
  ──────────────────────────────────────
  /closeall         → Close ALL positions (requires /confirmclose within 30s)
  /closebuy         → Close all BUY grid positions
  /closesell        → Close all SELL grid positions
  /beall            → Move ALL position SLs to breakeven price
  /pause            → Pause all new entries (manual override)
  /resume           → Resume trading after manual pause
  /closeprofit      → Close only profitable positions
  /closeloss        → Close only losing positions (requires confirm + shows loss amount)
  /force_update     → Trigger immediate S/R level rescan
  /close_hedge      → Close active hedge position(s) only

  HEDGE CATEGORY (C21–C30): 10 commands
  ───────────────────────────────────────
  /hedgebuy         → Open BUY hedge against SELL grid (manual override)
  /hedgesell        → Open SELL hedge against BUY grid (manual override)
  /closehedgebuy    → Close BUY hedge only
  /closehedgesell   → Close SELL hedge only
  /shadowon         → Enable shadow hedge mode
  /shadowoff        → Disable shadow hedge mode
  /microon          → Enable micro hedge recovery
  /microoff         → Disable micro hedge recovery
  /convert_shadow   → Force convert shadow to real hedge immediately
  /hedgestatus      → Detailed hedge status report

  CB/FC CATEGORY (C31–C35): 5 commands
  ──────────────────────────────────────
  /cbstatus         → Circuit Breaker current state + trigger reason
  /cb_resume [code] → Resume after CB (6-char code required)
  /cb_manual        → Manually trigger Circuit Breaker (same as /emergency_stop)
  /fcstatus         → Force Close Prevention tier + margin + timer
  /nlreset          → Reset No-Loss Auto-Booking to MONITORING state

  SEMI-AUTO CATEGORY (C36–C40): 5 commands
  ──────────────────────────────────────────
  /approve [id]     → Approve semi-auto trade suggestion
  /reject [id]      → Reject suggestion (15-min level suppress)
  /skip [id]        → Skip suggestion (re-evaluates next tick)
  /semiautostats    → Semi-auto approval rate + history
  /mute_1h          → Suppress semi-auto suggestions for 1 hour

  CONFIG CATEGORY (C41–C60): 20 commands
  ────────────────────────────────────────
  /settp [pips]          → Set Take Profit pips
  /setspacing [pips]     → Set Grid Spacing pips
  /setlots [lots]        → Set base lot size
  /setbepct [percent]    → Set Breakeven Reversal %
  /setmaxlevels [N]      → Set MaxGridLevels (1–20)
  /confmin [score]       → Set MinConfidenceThreshold (50–95)
  /notifylevel [0-2]     → Set notification level (ALL/IMPORTANT/CRITICAL)
  /version               → Show EA version, build, uptime
  /shadowon /shadowoff   → Toggle shadow hedge (same as HEDGE category above)
  /dbglass               → Switch to Glassmorphism dashboard
  /dbstandard            → Switch to Standard ASCII dashboard
  /set_support [price]   → Set manual support level
  /set_resistance [price]→ Set manual resistance level
  /mode_auto             → Switch to AUTO detection mode
  /mode_manual           → Switch to MANUAL level mode
  /set_risk [percent]    → Set RiskPercentage
  /set_bounce [pips]     → Set BounceDistance pips
  /set_grid [pips]       → Same as /setspacing
  /load_profile [name]   → Load saved parameter profile
  /toggle_[feature]      → Toggle any of 12 features (10 commands mapped here)

  TREES CATEGORY (C61–C70): 10 commands
  ───────────────────────────────────────
  /tree_buy_stop [price]   → Place Buy Stop Tree (P001) at given base price
  /tree_sell_stop [price]  → Place Sell Stop Tree (P002)
  /tree_buy_limit [price]  → Place Buy Limit Tree (P007)
  /tree_sell_limit [price] → Place Sell Limit Tree (P008)
  /cancel_buy_stop         → Cancel all Buy Stop pending orders
  /cancel_sell_stop        → Cancel all Sell Stop pending orders
  /cancel_buy_limit        → Cancel all Buy Limit pending orders
  /cancel_sell_limit       → Cancel all Sell Limit pending orders
  /cancel_all_trees        → Cancel all 4 tree types simultaneously
  /tree_status             → Status of all 4 trees (levels, filled, expiry)

17.3 KEY COMMAND RESPONSE FORMATS (Full Detail)
════════════════════════════════════════════════

  /status — Full EA Status:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  🤖 SK STOP BOT v5.0.0 — MANUAL MODE                               │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━                               │
  │  ⏱️ Uptime: 04:23:17 | Session: LONDON                             │
  │                                                                     │
  │  💰 Account                                                          │
  │  ├─ Balance:    $10,000.00                                          │
  │  ├─ Equity:     $9,847.20 (-1.53%)                                  │
  │  ├─ Free Margin: $8,234.50 (83.7%)                                  │
  │  └─ Margin Level: 342%                                              │
  │                                                                     │
  │  📊 Active Positions                                                 │
  │  ├─ BUY: 2 positions (0.48 lots)                                    │
  │  ├─ Floating P&L: -$152.80                                          │
  │  ├─ Grid Level: 2/8                                                 │
  │  └─ Avg Entry: 1.0974                                               │
  │                                                                     │
  │  📐 Levels                                                           │
  │  ├─ Support: 1.0950 (-24 pips)                                      │
  │  └─ Resistance: 1.1050 (+76 pips)                                   │
  │                                                                     │
  │  ⚙️ Today: 7 trades (5W-2L) | PnL: +$93.40                        │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━                               │
  │  🟢 System: Healthy | ✅ Spread: 1.8p | ✅ API: Online             │
  └─────────────────────────────────────────────────────────────────────┘

  /positions — Per-position table:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  📊 ACTIVE POSITIONS (2)                                            │
  │  ━━━━━━━━━━━━━━━━━━━━━━                                            │
  │  🟢 BUY L1 | #985199                                               │
  │  Entry: 1.0984 | TP: 1.0994 | Lots: 0.24                          │
  │  Current: 1.0968 (-16p) | P&L: -$38.40                            │
  │  Duration: 01:23:45 | BE: Inactive                                  │
  │                                                                     │
  │  🟢 BUY L2 | #985215                                               │
  │  Entry: 1.0974 | TP: 1.0984 | Lots: 0.24                          │
  │  Current: 1.0968 (-6p) | P&L: -$14.40                             │
  │  Duration: 00:47:12 | BE: Inactive                                  │
  │                                                                     │
  │  📈 Basket Avg Entry: 1.0979 | Total: -$52.80                      │
  │  Next Grid @ 1.0964 (4 pips)                                       │
  └─────────────────────────────────────────────────────────────────────┘

  /config [auto] — Auto mode config:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  ⚙️ AUTO MODE CONFIGURATION                                          │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━                                         │
  │  MinConfidence:  70% | BounceDistance: 30p                          │
  │  GridSpacing:   10p  | TakeProfit:    10p                           │
  │  MaxGridLevels:  8   | Lots:         0.24                           │
  │                                                                     │
  │  Confidence Factor Weights:                                          │
  │  S/R Level:  25% | Patterns:  20%                                   │
  │  Volume:     15% | Trend:     15%                                   │
  │  MTF:        15% | ATR:       10%                                   │
  │                                                                     │
  │  Feature Toggles:                                                    │
  │  🟢 Grid | 🟢 Auto | 🟢 Hedge | 🟢 Breakeven                       │
  │  🟢 Telegram | 🟢 Voice | 🟢 Volume | 🔴 Trend                     │
  │  🔴 DynamicTP | 🟢 NL-Book | 🟢 FC-Prev | 🟢 Adaptive             │
  └─────────────────────────────────────────────────────────────────────┘

  /history [10] — Last 10 closed trades:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  📜 TRADE HISTORY (Last 10)                                         │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━                                         │
  │  ✅ #985050 BUY L1 | 0.24 @ 1.0920 → 1.0930 | +$24.00 | 45min   │
  │  ✅ #985022 BUY L1 | 0.24 @ 1.0905 → 1.0915 | +$24.00 | 1h12m   │
  │  ❌ #984987 SELL L2| 0.24 @ 1.1048 → 1.1038 | -$28.80 | 2h01m   │
  │  ✅ #984955 BUY L1 | 0.24 @ 1.0898 → 1.0908 | +$24.00 | 38min   │
  │  ... (6 more)                                                       │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━                                         │
  │  Summary: 8W 2L | PnL: +$163.20 | Win Rate: 80%                   │
  └─────────────────────────────────────────────────────────────────────┘

17.4 TWO-STEP CONFIRMATION SEQUENCE (30-second pattern)
════════════════════════════════════════════════════════

  User: /closeall
  Bot:
  ┌─────────────────────────────────────────────────────────────────────┐
  │  ⚠️ CLOSE ALL — CONFIRMATION REQUIRED                               │
  │                                                                     │
  │  Positions to close:                                                │
  │  • BUY L1 #985199 — Floating P&L: -$38.40                         │
  │  • BUY L2 #985215 — Floating P&L: -$14.40                         │
  │                                                                     │
  │  Total impact:   -$52.80 realized loss                              │
  │  Lots closed:    0.48 lots                                          │
  │                                                                     │
  │  Send /confirm_close within 30 seconds to execute.                  │
  │  Or ignore to cancel.                                               │
  │                                                                     │
  │  ⏳ Expires: 15:34:22                                               │
  └─────────────────────────────────────────────────────────────────────┘

  User: /confirm_close
  Bot: ✅ All 2 positions closed. Net: -$52.80

  Timeout (no reply):
  Bot: ⏰ CLOSE ALL — EXPIRED. Action cancelled.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
╔══════════════════════════════════════════════════════════════════════════╗
║    SECTION 18 — ALL 51 TELEGRAM TEMPLATES (PARTS 18.1–18.4)            ║
║    [Part 3B covers 18.5 onward — this file covers 18.1–18.4]           ║
╚══════════════════════════════════════════════════════════════════════════╝
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

18.1 TEMPLATE SYSTEM ARCHITECTURE
════════════════════════════════════

  Total: 51 templates (AUTH-05 — confirmed via Telegram.mqh 918L)
  Storage: g_TG_Templates[51] (0-indexed array)
  Fill function: TG_Fill(templateIdx, sym, dir, entry, tp, lots, conf, lvl, pnl)
  Missing param: leaves {placeholder} in message (benign — log warning)
  Parse mode: HTML (all sends)
  Max message length: 4,096 chars per Telegram API limit

  Template file indexing (code-exact — 0-indexed):
    Array index 0  = T01 (E001 BUY L1)
    Array index 49 = T50 (Error notification)
    Array index 50 = T51 (Startup notification)

  Variable placeholder system:
  ┌──────────┬────────────────────────────────────────────────────────┐
  │ Token    │ Maps to                                                │
  ├──────────┼────────────────────────────────────────────────────────┤
  │ {SYM}   │ _Symbol string                                         │
  │ {DIR}   │ "BUY" or "SELL" or contextual text                     │
  │ {ENTRY} │ Primary price or value (entry price, loss amount, etc.)│
  │ {TP}    │ Take profit or secondary value                         │
  │ {LOTS}  │ Lot size or tertiary value                             │
  │ {CONF}  │ Confidence score 0–100                                 │
  │ {L}     │ Grid level number 1–20                                 │
  │ {PNL}   │ P&L formatted with sign (e.g., "+$24.00" or "-$38.40")│
  └──────────┴────────────────────────────────────────────────────────┘

18.2 ALL 51 TEMPLATE SHORT FORMATS (Code-Authoritative — Telegram.mqh)
════════════════════════════════════════════════════════════════════════

  E1 CRITICAL (T01–T08 array indices 0–7):
  ┌──────┬─────────────┬────────────────────────────────────────────────────────────────┐
  │  T#  │ Event       │ Short Format                                                   │
  ├──────┼─────────────┼────────────────────────────────────────────────────────────────┤
  │  T01 │ E001 BUY L1 │ 📗 BUY L1 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Conf: {CONF}%  │
  │  T02 │ E002 BUY L2 │ 📗 BUY L2 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Grid+          │
  │  T03 │ E003 SELL L1│ 📕 SELL L1 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Conf: {CONF}% │
  │  T04 │ E004 SELL L2│ 📕 SELL L2 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Grid+         │
  │  T05 │ E005 BUY L3 │ 📗 BUY L3 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}                  │
  │  T06 │ E006 SELL L3│ 📕 SELL L3 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}                  │
  │  T07 │ E007 BUY L4+│ 📗 BUY L{L} | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}               │
  │  T08 │ E008 SEL L4+│ 📕 SELL L{L} | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}              │
  └──────┴─────────────┴────────────────────────────────────────────────────────────────┘

  E2 TRADE EXECUTION (T09–T18 array indices 8–17):
  ┌──────┬──────────────┬──────────────────────────────────────────────────────────────────┐
  │  T#  │ Event        │ Short Format                                                     │
  ├──────┼──────────────┼──────────────────────────────────────────────────────────────────┤
  │  T09 │ E009 BUY TP  │ 💰 BUY TP HIT | {SYM} L{L}\nEntry: {ENTRY} → TP: {TP}\nPnL: {PNL} | Lots: {LOTS}  │
  │  T10 │ E010 SELL TP │ 💰 SELL TP HIT | {SYM} L{L}\nEntry: {ENTRY} → TP: {TP}\nPnL: {PNL} | Lots: {LOTS} │
  │  T11 │ E011 BUY BE  │ 🛡️ BUY BREAKEVEN | {SYM} #L{L}\nPeak: {ENTRY} | SL moved to BE+{LOTS}             │
  │  T12 │ E012 SELL BE │ 🛡️ SELL BREAKEVEN | {SYM} #L{L}\nPeak: {ENTRY} | SL moved to BE-{LOTS}            │
  │  T13 │ E013 Hedge S │ ⚠️ HEDGE SELL | {SYM} BUY grid breakthrough\nBT: {ENTRY} | Lots: {LOTS}            │
  │  T14 │ E014 Hedge B │ ⚠️ HEDGE BUY | {SYM} SELL grid breakthrough\nBT: {ENTRY} | Lots: {LOTS}            │
  │  T15 │ E015 Shadow  │ 👻 SHADOW HEDGE | {SYM} virtual {DIR}\nAnchor: {ENTRY} | Lots: {LOTS}              │
  │  T16 │ E016 NL Book │ 💰 NO-LOSS BOOKING | {SYM}\nClosed: {LOTS} lots | {DIR} locked BE on runners       │
  │  T17 │ E017 FC Prev │ ⚠️ FC-PREVENTION | {SYM} → {DIR}\nMargin: {ENTRY}% | Action: {TP}                  │
  │  T18 │ E018 Micro   │ 🔁 MICRO RECOVERY | {SYM} step {L}/{LOTS}\n{DIR} hedge partial close               │
  └──────┴──────────────┴──────────────────────────────────────────────────────────────────┘

  E3 SYSTEM EVENTS (T19–T29 array indices 18–28):
  ┌──────┬──────────────────┬───────────────────────────────────────────────────────────────┐
  │  T19 │ E019 Auto Level  │ 🔍 AUTO LEVEL | {SYM}\n{DIR} @ {ENTRY} | Score: {CONF}/100       │
  │  T20 │ E020 Invalidated │ ❌ LEVEL INVALID | {SYM}\n{DIR} @ {ENTRY} | Breaches: {L}         │
  │  T21 │ E021 BuyStop     │ 🌳 BUY STOP TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | Spacing: {LOTS}p │
  │  T22 │ E022 SellStop    │ 🌳 SELL STOP TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | Spacing: {LOTS}p│
  │  T23 │ E023 BuyLimit    │ 🌳 BUY LIMIT TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | GTC      │
  │  T24 │ E024 LimitFill   │ ✅ LIMIT FILLED | {SYM} BUY\nPrice: {ENTRY} | Lots: {LOTS}         │
  │  T25 │ E025 SellLimit   │ 🌳 SELL LIMIT TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | GTC     │
  │  T26 │ E026 CB          │ 🚨 CIRCUIT BREAKER | {SYM}\nTrigger: {DIR}\nResume code: {ENTRY}\n/cb_resume {TP} │
  │  T27 │ E027 SemiAuto    │ 🤖 SEMI-AUTO | {SYM}\n{DIR} @ {ENTRY} | TP: {TP} | Lots: {LOTS} | Conf: {CONF}%\n/approve /reject /skip │
  │  T28 │ Daily Summary    │ 📊 DAILY SUMMARY | {SYM}\n{DIR}                                    │
  │  T29 │ Daily Loss       │ 🚫 DAILY LOSS LIMIT | {SYM}\nPnL: {PNL} | Limit: {ENTRY}            │
  └──────┴──────────────────┴───────────────────────────────────────────────────────────────┘

  E4 RISK MANAGEMENT (T30–T39 array indices 29–38):
  ┌──────┬──────────────────┬───────────────────────────────────────────────────────────────┐
  │  T30 │ Streak Pause     │ ⏸️ LOSS STREAK PAUSE | {SYM}\n{L} consecutive losses | 1h pause   │
  │  T31 │ Gap Cascade      │ ⚡ GAP CASCADE | {SYM}\n{L} positions TP-closed in one tick       │
  │  T32 │ CB Resumed       │ ✅ CB RESUMED | {SYM}\nTrading restarted by operator               │
  │  T33 │ Hedge Unwound    │ ✅ HEDGE UNWOUND | {SYM} {DIR}\nAll {L} micro-steps complete       │
  │  T34 │ Session Done     │ 🎯 SESSION COMPLETE | {SYM} {DIR}\nAll positions TP hit             │
  │  T35 │ Emergency        │ 🚨 EMERGENCY CLOSE | {SYM}\nReason: {DIR} | {L} positions closed   │
  │  T36 │ SA Approved      │ ✅ APPROVED | {SYM} {DIR} @ {ENTRY}                                │
  │  T37 │ SA Rejected      │ ❌ REJECTED | {SYM} {DIR} suggestion discarded                     │
  │  T38 │ SA Timeout       │ ⏰ TIMEOUT | {SYM} {DIR} suggestion expired                        │
  │  T39 │ Tree Cancelled   │ 🗑️ TREE CANCELLED | {SYM} {DIR}\nReason: {ENTRY}                   │
  └──────┴──────────────────┴───────────────────────────────────────────────────────────────┘

  E5 MARKET CONDITIONS (T40–T48 array indices 39–47):
  ┌──────┬──────────────────┬───────────────────────────────────────────────────────────────┐
  │  T40 │ Partial Fill     │ 🟡 PARTIAL FILL | {SYM} {DIR}\n{L}/{LOTS} levels filled @ {ENTRY} │
  │  T41 │ BUY High Risk    │ ⚠️ HIGH RISK L{L} | {SYM}\nBUY @ {ENTRY} | Margin: {CONF}%         │
  │  T42 │ SELL High Risk   │ ⚠️ HIGH RISK L{L} | {SYM}\nSELL @ {ENTRY} | Margin: {CONF}%        │
  │  T43 │ L17-20 Extreme   │ 🔴 EXTREME RISK L{L} | {SYM}\nReply /confirm_l{L} within 60s       │
  │  T44 │ News Block       │ 📰 NEWS BLOCK | {SYM}\nEvent: {DIR} in {ENTRY}min | Impact: {LOTS}  │
  │  T45 │ News Clear       │ ✅ NEWS CLEAR | {SYM}\nTrading resumed after {DIR}                   │
  │  T46 │ Drawdown Warn    │ ⚠️ DRAWDOWN | {SYM}\nCurrent: {CONF}% | Limit: {ENTRY}%              │
  │  T47 │ Adaptive Chg     │ 🔄 ADAPTIVE CHANGE | {SYM}\n{DIR}: {ENTRY} → {TP}                   │
  │  T48 │ BE All           │ 🛡️ BE ALL | {SYM}\nSL moved to entry+buffer on {L} positions         │
  └──────┴──────────────────┴───────────────────────────────────────────────────────────────┘

  E6 ADMINISTRATION (T49–T51 array indices 48–50):
  ┌──────┬──────────────────┬───────────────────────────────────────────────────────────────┐
  │  T49 │ Voice Confirm    │ 🔊 Voice: {DIR}                                                │
  │  T50 │ Error (index 49) │ ❌ ERROR | {SYM}\n{DIR}: {ENTRY}                               │
  │  T51 │ Startup (idx 50) │ 🚀 SK STOP BOT v{DIR} STARTED\n{SYM} | Magic: {ENTRY} | {LOTS}│
  └──────┴──────────────────┴───────────────────────────────────────────────────────────────┘

18.3 CRITICAL TEMPLATES — FULL CONTENT (E1 Category)
═════════════════════════════════════════════════════

  E1-001 — DAILY LOSS LIMIT HIT (Full 300+ word format):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  🚨 DAILY LOSS LIMIT REACHED                                        │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  ⛔ TRADING AUTOMATICALLY STOPPED                                    │
  │                                                                     │
  │  Current Status:                                                    │
  │  • Daily Loss:   -$500.00                                           │
  │  • Daily Limit:  $500.00 (100.0% used)                              │
  │  • Remaining:    $0.00                                              │
  │                                                                     │
  │  Account Impact:                                                    │
  │  • Account Balance:   $9,500.00                                     │
  │  • Today's Drawdown:  -5.00%                                        │
  │  • Trades Today:      14 (7W-7L)                                    │
  │                                                                     │
  │  🔒 Protection Actions Taken:                                       │
  │  ✅ All new signals blocked                                          │
  │  ✅ Pending orders cancelled                                         │
  │  ✅ Existing positions managed normally                              │
  │                                                                     │
  │  📊 Loss Breakdown:                                                 │
  │  ├─ Winning Trades:  +$248.00 (7 trades)                           │
  │  ├─ Losing Trades:  -$748.00 (7 trades)                            │
  │  └─ Net Loss:       -$500.00                                        │
  │                                                                     │
  │  ⏰ Trading Resumes: Tomorrow {RESET_HOUR}:00 server time           │
  │                                                                     │
  │  💡 Recommendations:                                                │
  │  1️⃣ Review today's trades for patterns                              │
  │  2️⃣ Check grid spacing vs volatility settings                       │
  │  3️⃣ Consider reducing RiskPercentage                               │
  │  4️⃣ Rest and analyse calmly — one bad day is normal               │
  │                                                                     │
  │  🔓 Override: /resume (use carefully)                               │
  │  📊 Full Report: /performance today                                 │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  [{TIMESTAMP} GMT | EA: DAILY_LIMIT_HIT]                           │
  └─────────────────────────────────────────────────────────────────────┘

  E1-002 — MARGIN LEVEL CRITICAL (Full format):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  🔴 MARGIN LEVEL CRITICAL WARNING                                   │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  ⚠️ APPROACHING MARGIN CALL                                         │
  │                                                                     │
  │  Current Margin Status:                                             │
  │  • Margin Level:  142.3% ⚠️                                         │
  │  • Free Margin:   $1,842                                            │
  │  • Used Margin:   $12,984                                           │
  │  • Equity:        $14,826                                           │
  │                                                                     │
  │  Danger Thresholds:                                                 │
  │  🟢 Safe Zone:    Above 300%                                         │
  │  🟡 Warning:      200–300%                                           │
  │  🟠 Danger:       120–200%    ← YOU ARE HERE                        │
  │  🔴 Critical:     Below 120%                                         │
  │  ⚫ Broker Call:   Below 100%                                         │
  │                                                                     │
  │  Open Positions:                                                     │
  │  • BUY: 5 positions (1.20 lots)                                     │
  │  • SELL: 3 positions (0.72 lots)                                    │
  │  • Floating P&L: -$2,847                                            │
  │                                                                     │
  │  🚨 Immediate Actions Required:                                     │
  │  1️⃣ Close losing positions NOW                                      │
  │  2️⃣ Reduce total exposure immediately                               │
  │  3️⃣ Do NOT open new positions                                       │
  │                                                                     │
  │  EA Auto-Protection Applied:                                        │
  │  ✅ New trades: BLOCKED (FC_FREEZE active)                          │
  │  ✅ Grid expansion: STOPPED                                          │
  │  ⚠️ FC_DERISK may activate at < 200%                               │
  │                                                                     │
  │  Quick Commands:                                                    │
  │  • /close_loss  — Close all losing positions                        │
  │  • /close_all   — Close everything (safest option)                  │
  │  • /positions   — View all open trades                              │
  │  • /fcstatus    — Check Force Close Prevention status               │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  [{TIMESTAMP} GMT | URGENT ACTION NEEDED]                          │
  └─────────────────────────────────────────────────────────────────────┘

  E1-003 — EMERGENCY STOP ACTIVATED (Full format):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  🆘 EMERGENCY STOP ACTIVATED                                        │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  Trigger: {TRIGGER_REASON}                                          │
  │                                                                     │
  │  System Status:                                                     │
  │  🔴 Trading:    BLOCKED                                             │
  │  🔴 Signals:    IGNORED                                             │
  │  🔴 Grid:       DISABLED                                            │
  │  🔴 Hedge:      DISABLED                                            │
  │  🟡 Monitoring: ACTIVE (TPs/BEs still execute)                      │
  │                                                                     │
  │  Current Positions: {POSITION_COUNT} open                           │
  │  {PER_POSITION_LIST}                                                │
  │                                                                     │
  │  Portfolio Status:                                                  │
  │  • Total Floating P&L: {TOTAL_PNL}                                  │
  │  • Total Exposure: {TOTAL_LOTS} lots                                │
  │  • Account Risk: {RISK_PCT}%                                        │
  │                                                                     │
  │  ❓ What would you like to do?                                      │
  │  Option 1: /close_all   — Realize {TOTAL_PNL} now                  │
  │  Option 2: Keep positions — Monitor manually                        │
  │  Option 3: /close_loss  — Smart loss reduction                      │
  │                                                                     │
  │  ⏸️ Resume trading: /cb_resume [resume_code]                        │
  │  Resume code:  {RESUME_CODE}                                        │
  │  📊 Details:   /cbstatus                                            │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  [{TIMESTAMP} GMT | STATE: S8_EMERGENCY]                           │
  └─────────────────────────────────────────────────────────────────────┘

  E1-005 — HEDGE ACTIVATED (Full format):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  ⚠️ HEDGE POSITION ACTIVATED                                        │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  Symbol: {SYMBOL} | Direction: SELL hedge against BUY grid          │
  │                                                                     │
  │  Hedge Details:                                                     │
  │  • Entry Price:    {HEDGE_ENTRY}                                    │
  │  • Hedge Lots:     {HEDGE_LOTS} (matches grid exposure)             │
  │  • Trigger Level:  {TRIGGER_PRICE} ({BREAKTHROUGH_PIPS}p break)    │
  │                                                                     │
  │  Open BUY Grid Positions:                                           │
  │  {GRID_POSITION_TABLE}                                              │
  │                                                                     │
  │  P&L Status:                                                        │
  │  • Locked Grid Loss:  -{LOCKED_LOSS} USD                           │
  │  • Net Exposure:      ~0.00 lots (fully hedged)                     │
  │                                                                     │
  │  Next Steps:                                                        │
  │  ├─ Set new S/R levels for direction                               │
  │  ├─ Micro recovery will activate if price improves                  │
  │  └─ Use /hedge for full status                                      │
  │                                                                     │
  │  Quick Controls:                                                    │
  │  /close_hedge — Close hedge position only                           │
  │  /closeall    — Close everything                                    │
  │  /hedge       — Detailed hedge status                               │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  [{TIMESTAMP} GMT | STATE: S4_HEDGE_ACTIVE]                        │
  └─────────────────────────────────────────────────────────────────────┘

18.4 E2 TRADE EXECUTION — COMPLETE TEMPLATE CONTENT
═════════════════════════════════════════════════════

  E2-009 — BUY POSITION OPENED (Full format):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  📗 BUY POSITION OPENED                                             │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  Symbol: {SYMBOL} | Grid Level: {LEVEL}/8                           │
  │                                                                     │
  │  Position Details:                                                  │
  │  • Entry Price:    {ENTRY_PRICE}                                    │
  │  • Take Profit:    {TP_PRICE} (+{TP_PIPS} pips)                    │
  │  • Lot Size:       {LOTS}                                           │
  │  • Ticket:         #{TICKET}                                        │
  │  • Magic:          {MAGIC}                                          │
  │                                                                     │
  │  AI Analysis:                                                       │
  │  • Confidence:     {CONFIDENCE}%                                    │
  │  • Pattern:        {PATTERN_NAME} ({PATTERN_CONF}%)                │
  │  • Volume:         {VOLUME_PCT}% of 50-bar avg                      │
  │  • EMA Trend:      {EMA_TREND}                                      │
  │                                                                     │
  │  Grid Structure:                                                    │
  │  ├─ L1: {L1_ENTRY} | TP: {L1_TP} — ACTIVE                         │
  │  ├─ L2: {L2_ENTRY} | TP: {L2_TP} — {L2_STATUS}                    │
  │  └─ Next level @ {NEXT_LEVEL_PRICE} ({NEXT_LEVEL_PIPS}p away)      │
  │                                                                     │
  │  Account Impact:                                                    │
  │  • New Exposure: {NEW_LOTS} lots total                              │
  │  • Free Margin:  {FREE_MARGIN}% remaining                           │
  │  • Margin Level: {MARGIN_LEVEL}%                                    │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  [{TIMESTAMP} GMT | L{LEVEL} of {MAX_LEVELS}]                      │
  └─────────────────────────────────────────────────────────────────────┘

  E2-011 — TAKE PROFIT HIT (Full format):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  💰 TAKE PROFIT HIT                                                 │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  Symbol: {SYMBOL} | Grid Level: {LEVEL}                             │
  │                                                                     │
  │  Trade Summary:                                                     │
  │  • Entry Price:   {ENTRY_PRICE}                                     │
  │  • Exit Price:    {TP_PRICE} (TP)                                   │
  │  • Pips Gained:   +{PIPS_GAINED} pips                              │
  │  • Gross P&L:     +${GROSS_PNL}                                     │
  │  • Commission:    -${COMMISSION}                                    │
  │  • Net P&L:       +${NET_PNL}                                       │
  │  • Duration:      {DURATION}                                        │
  │                                                                     │
  │  Grid Status After:                                                 │
  │  • Remaining: {REMAINING_POSITIONS} positions                       │
  │  • {NEXT_ACTION}                                                    │
  │                                                                     │
  │  Today's Performance:                                               │
  │  • TP Hits Today: {TP_COUNT} (${DAILY_TP_PNL})                     │
  │  • Daily PnL:     {DAILY_PNL}                                       │
  │  • Win Rate:      {WIN_RATE}%                                       │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  [{TIMESTAMP} GMT | #{TICKET}]                                      │
  └─────────────────────────────────────────────────────────────────────┘

  E2-013 — BREAKEVEN ACTIVATED (Full format):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  🛡️ BREAKEVEN PROTECTION ACTIVATED                                  │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  Symbol: {SYMBOL} | Position: #{TICKET}                             │
  │                                                                     │
  │  Breakeven Details:                                                 │
  │  • Entry Price:   {ENTRY}                                           │
  │  • Peak Price:    {PEAK_PRICE} ({PEAK_PIPS}p above entry)           │
  │  • Reversal:      {REVERSAL_PCT}% from peak (trigger: {TRIGGER_PCT}%)│
  │  • New SL:        {NEW_SL} (entry + {BUFFER}p buffer)               │
  │                                                                     │
  │  Protection Result:                                                 │
  │  • Minimum locked profit: +${MIN_PROFIT}                            │
  │  • Maximum possible loss: -${MAX_LOSS} (commission only)            │
  │                                                                     │
  │  Grid Status:                                                       │
  │  • Position can still reach TP at {TP}                             │
  │  • Other grid levels: {OTHER_LEVELS_STATUS}                         │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  [{TIMESTAMP} GMT | BE active]                                      │
  └─────────────────────────────────────────────────────────────────────┘

  E2-014 — GRID LEVEL TRIGGERED (Full format):
  ┌─────────────────────────────────────────────────────────────────────┐
  │  📊 GRID LEVEL {LEVEL} TRIGGERED                                    │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  New Position: {DIR} {LOTS} lots @ {ENTRY}                          │
  │  Take Profit: {TP} (+{TP_PIPS} pips)                                │
  │                                                                     │
  │  Full Basket Status:                                                │
  │  {BASKET_TABLE}                                                     │
  │                                                                     │
  │  Basket Analytics:                                                  │
  │  • Total Lots:    {TOTAL_LOTS}                                      │
  │  • Avg Entry:     {AVG_ENTRY}                                       │
  │  • Break-even:    {BREAKEVEN_PRICE} (all TPs needed)                │
  │  • Total Float:   {TOTAL_FLOAT}                                     │
  │  • Peak Float:    {PEAK_FLOAT}                                      │
  │                                                                     │
  │  Safety Status:                                                     │
  │  • Margin Level:  {MARGIN_LEVEL}% ({MARGIN_STATUS})                 │
  │  • Free Margin:   {FREE_MARGIN}                                     │
  │  • Levels Used:   {LEVELS}/{MAX_LEVELS}                             │
  │                                                                     │
  │  ⚠️ {SAFETY_MESSAGE}                                                │
  │  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ │
  │  [Grid expanding — Monitor closely]                                 │
  └─────────────────────────────────────────────────────────────────────┘

  ► Section 18.5 onwards (E2-020 Trailing Stop, E3, E4, E5, E6 templates,
    Voice Engine, Infrastructure, Analysis Engine) continues in PART 3B.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

END OF PART 3A
This file covers: Section 16 (Dashboard), Section 17 (Telegram Commands), Section 18.1–18.4 (Templates)
Continue reading PART 3B for: Sections 18.5–21 (remaining templates, Voice, Infrastructure, Analysis Engine)

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
