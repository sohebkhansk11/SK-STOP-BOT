# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 3)
## Unique content from: Foundation Parts 04, 05, 06 + Verification Report 2

---

# SECTION A — DASHBOARD PIXEL-PERFECT SPECIFICATION (Foundation Part 04)

## A.1 Overall Dashboard Dimensions & Colors

```
Overall container:
  Width:         400 pixels
  Height:        650 pixels
  Position:      Top-right, 10px from chart edges
  Background:    Linear gradient #1a1f3a → #2d3557
  Border:        2px solid #4a5578
  Corner radius: 8px
  Shadow:        0px 4px 15px rgba(0,0,0,0.5)
  Opacity:       95% (semi-transparent — chart visible through)

Font stack: "Segoe UI Semibold" → "Inter" → "Arial Bold" (Glassmorphism panels)
            "Courier New" (monospace numbers in ASCII mode)
```

## A.2 Panel 1 — Header (60px height)

```
Background:     #2563eb → #1d4ed8 (blue gradient)
Border-bottom:  1px solid #60a5fa

Content:
  Left:  🌍 globe (360° rotation every 2s, smooth CSS) + "S/R GRID TRADING EA v3.0"
         Font: Arial Bold 14pt white
         Underline wave animation: left-to-right every 3s
  Right: 🕐 + time "15:32:45 UTC" (updates every 1s) + date "Jan 17, 2026"
         Font: Arial 11pt #e0e0e0
```

## A.3 Panel 2 — Mode Badge (45px height)

```
MANUAL MODE:
  Background: #f59e0b (amber/orange)
  Border:     2px solid #d97706
  Glow:       0 0 10px rgba(245,158,11,0.5)
  Icons:      🔧 + ⚙️
  Text:       "MANUAL MODE ACTIVE" + status line

AUTO MODE:
  Background: #10b981 (green)
  Border:     2px solid #059669
  Glow:       0 0 10px rgba(16,185,129,0.5)
  Icons:      🤖 + 🧠
  Text:       "AUTO MODE ACTIVE" + status line
  Animation:  Pulse (subtle brightness oscillation)

Trading status indicators (4 states):
  ✅ Trading Enabled (Green)
  ⏸️ Trading Paused (Yellow)
  🛑 Trading Stopped (Red)
  ⚠️ Waiting for Signal (Orange)
```

## A.4 Panel 3 — Account Overview (100px height)

```
Background: gradient #1e293b → #334155

Three-column Row 1:
  Balance:     #ffffff (white always)
  Equity:      #10b981 (green if > balance) / #ef4444 (red if < balance) / white (equal)
  Free Margin: #10b981 (>50%) / #f59e0b (20–50%) / #ef4444 (<20%)

Row 2:
  Floating P&L: #10b981 profit with glow pulse / #ef4444 loss with pulse / #94a3b8 zero
  Animation:    Odometer-style counter (digits roll 0.5s for changes)
  Margin Level: ✅ (>500%) / ⚠️ (200–500%) / 🚨 (<200%, flashing)

Row 3:
  Drawdown:        #10b981 (0–5%) / #f59e0b (5–10%) / #ef4444 (10–20%) / #dc2626 flashing (>20%)
  Max DD Today:    #94a3b8 gray (informational)

SPECIAL EFFECT — Margin < 150%:
  Red flashing border (1-second intervals)
  Alert sound plays
  Telegram emergency template sent
  Voice: "Warning: Margin level critical"
```

## A.5 Panel 4 — Active Positions (120px height, scrollable)

```
Summary stats (4 columns):
  Total positions (📊 white)
  🟢 BUY count (green #10b981)
  🔴 SELL count (red #ef4444)
  🔷 HEDGE count (blue #3b82f6)

Info row:
  Total Exposure (lots) | Avg Entry (weighted by lots) | Profit Target (sum TPs)

Avg Entry formula:
  = (sum of [entryPrice × lots] for all positions) / totalLots

Position list (scrollable container):
  Row height:   18px
  Background:   #0f172a (darker)
  Hover effect: #1e293b on mouseover

Per-position columns (widths):
  Ticket#:     75px | Courier New 10pt #94a3b8 | clickable → copy
  Direction:   40px | Arial Bold 10pt | BUY=#10b981 / SELL=#ef4444
  Lots:        70px | Arial 10pt #e0e0e0
  Entry:       95px | "Entry: 1.0984" | #60a5fa light blue
  TP:          85px | "TP: 1.0994" | #22c55e bright green
  P&L:         70px | Arial Bold 10pt | +green / -red / 0=gray | updates every tick

Scroll shown when >3 positions (text: "Scroll ↕️ for more")
Empty state: "🚫 No active positions — Waiting for trading signal..."
```

## A.6 Panel 5 — Market Levels (Manual Mode)

```
Current price with direction arrow + change
Spread: N pips ✅/⚠️/❌
Trend: Bullish↗️/Bearish↘️/Ranging↔️
Session: London/NY/Tokyo/Overlap/Dead
News status: 🟢 Clear / 🟡 Upcoming / 🔴 Active

Levels displayed:
  🔴 Resistance (top): distance in pips (positive)
  🟢 Support (bottom): distance in pips (negative)
```

## A.7 Panel 6 — Market Levels Glassmorphism (380×420px)

```
Background: #1a2332 → #2d3748 at 85% opacity
Border:     1px solid rgba(255,255,255,0.1)
Blur:       backdrop-filter: blur(12px)
Shadow:     0 8px 32px rgba(0,0,0,0.4)
Padding:    20px | Z-index: 100

Sections:
1. Current price (32px font) with ▲/▼ change indicator
   Live indicator: 🟢 pulsing at 0.5s intervals

2. Resistance levels (R1/R2/R3):
   Each row: Label | Price | Distance | Strength bar | Strength% | Badge
   Strength bar: filled gradient #EF4444→#DC2626 / empty rgba(255,255,255,0.1)
   Badges: 🔥 VERY STRONG (≥90%) / 💪 STRONG (75–89%) / 🎯 ACTIVE (60–74%) / ⚠️ WEAK (<60%)

3. Price position bar (full width):
   S3────S2────S1────◉────R1────R2────R3
   ◉ = current price marker
   Position %: 0–33% LOWER (green) / 34–66% MID (yellow) / 67–100% UPPER (orange)

4. Support levels (S1/S2/S3): mirror of resistance, green colours

5. Market conditions (3-card grid):
   Trend card: 📈/📉/━ + BULLISH/BEARISH/NEUTRAL + EMA confirmation
   Volatility: ⚡ + LOW/MEDIUM/HIGH/EXTREME + ATR value
   Volume: 📊 + BELOW/AVERAGE/ABOVE AVERAGE/SPIKE + percentage

6. Next grid levels:
   📍 Next BUY: X price (Y pips) — ⏳ Waiting / ⚡ Ready / ✅ Triggered
   📍 Next SELL: X price (Y pips)

Hover interactions:
  Level rows: tooltip with touch count, last test, confluence factors
  Price: click to copy
  Grid levels: quick order placement dialog
  Hover delay: 500ms before tooltip appears
```

## A.8 Panel 7 — Activity Log Feed (180px, full width)

```
Background: #1a2332 at 80% opacity | Max 50 entries (auto-purge oldest)
Header: 📜 ACTIVITY LOG | [●] Live | [⏸] Pause | [🗑] Clear
Overflow: auto-scroll (smooth)

Per-entry format:
  Timestamp (Roboto Mono 12pt #94a3b8) + Icon + Message line 1 + Message line 2 (details)
  Max message length: 60 chars before truncation with "..."

Event type icon → colour mapping:
  ✅ Success → #10b981 green
  ⚠️ Warning → #f59e0b yellow
  ❌ Error   → #ef4444 red
  📊 Info    → #3b82f6 blue
  🔔 Alert   → #f97316 orange
  ⚡ Critical → #a855f7 purple

Success events:   Position opened, TP hit, Grid triggered, Breakeven, Analysis done, Reconnected
Warning events:   Spread >5 pips, Margin <200%, Daily loss >80%, News upcoming 15min, Max grid
Error events:     Position close failed, Order rejected, Connection lost, Broker error
Info events:      EA started/stopped, Mode switch, Levels updated, Parameter changed
Alert events:     Pattern detected, Trendline touch, Volume spike >200%, Price near level
Critical events:  Hedge activated, Daily limit hit, Emergency stop, Margin call danger

Interactive features:
  Pause button: stops auto-scroll (30s auto-resume on inactivity)
  Click entry: expands to full details + action buttons (Retry, Dismiss)
  Right-click: copy / filter / export
  Filter dropdown: All / Success only / Warnings only / Errors only / Critical only / Multi-select
  Export: TXT or CSV with date range selector

Scrollbar: 6px width, track rgba(255,255,255,0.05), thumb rgba(255,255,255,0.2)
```

## A.9 Panel 8 — Pending Orders (360px height)

```
Shows all 4 tree types (BuyStop, SellStop, BuyLimit, SellLimit) when active.

Per tree section header:
  🟢 BUY STOP TREE / 🔴 SELL STOP TREE with [Place] [Cancel] buttons

Per tree summary card:
  Base level | Spacing | Levels active/max | Total lots | Range | Status | Expiry

Per order row (columns):
  Level (L1–L8) | Ticket# | Lots | Price | Status icon | [×] cancel button

Status icons:
  ⏳ Pending (gray)         — waiting, price far
  ⚡ Ready (yellow glow)    — price within 20 pips
  ✅ Filled (green)          — converted to position (auto-removes after 3s)

Distance indicator:
  >50 pips: gray | 20–50 pips: yellow | <20 pips: green (highlighted)

Order filled animation: flash green → changes to ✅ → removes after 3s → Activity Log entry

Empty state buttons: [🟢 Place Buy Stop Tree] [🔴 Place Sell Stop Tree]

Place Order Dialog (when [Place] button clicked):
  Input: Starting Price | Grid Spacing | Number of Levels (1–12) | Lot Size | Expiration
  Preview: Shows all N order levels before confirming
  Summary: Total Lots, Range, Margin required
  Buttons: [Cancel] [Place N Orders]

Validation:
  BuyStop: starting price > current price + spread
  SellStop: starting price < current price - spread
  Spacing: 5–50 pips
  Levels: 1–12 max
  Lot: broker min ≤ lot ≤ MaxLotSize
  Margin: verify sufficient free margin for full tree
```

## A.10 Panel 9 — Quick Actions & Feature Toggles

```
Section 1: 8 Quick Action Buttons (4+4 grid, 96×68px each):
  Row 1: [🟢 CLOSE ALL] [💰 CLOSE PROFIT] [📉 CLOSE LOSS] [⚖️ BREAKEVEN ALL]
  Row 2: [🔵 CLOSE BUY] [🔴 CLOSE SELL]  [🛡️ HEDGE NOW] [🔄 REFRESH LEVELS]

Button specifications:
  Border-radius: 10px | Transition: 200ms | Hover: scale(1.05) + brightness(1.2)
  Active: scale(0.95) + brightness(0.8) | Disabled: opacity 0.4

Button colours (gradient pairs):
  CLOSE ALL:        #10b981 → #059669 (green)
  CLOSE PROFIT:     #3b82f6 → #2563eb (blue)
  CLOSE LOSS:       #ef4444 → #dc2626 (red)
  BREAKEVEN ALL:    #f59e0b → #d97706 (amber)
  CLOSE BUY:        #8b5cf6 → #7c3aed (purple)
  CLOSE SELL:       #ec4899 → #db2777 (pink)
  HEDGE NOW:        #6366f1 → #4f46e5 (indigo)
  REFRESH LEVELS:   #14b8a6 → #0d9488 (teal)

Confirmations required:
  CLOSE ALL:   "Close ALL X positions?" (required)
  CLOSE LOSS:  "Realize loss of -$X?" (required, shows amount)
  HEDGE NOW:   "Activate hedge for current positions?" (required)
  Others: optional or no confirmation

Counts shown as badges on buttons:
  CLOSE PROFIT: count of profitable positions
  CLOSE LOSS:   count of losing positions
  CLOSE BUY:    count of BUY positions
  CLOSE SELL:   count of SELL positions

REFRESH LEVELS: Spin animation 360° on click

Section 2: Feature Toggles (9 toggles from Foundation, 12 confirmed in Phase G)

Confirmed 12 toggles (Phase G authoritative):
  Toggle 1:  Grid Trading ON/OFF
  Toggle 2:  Auto S/R Detection ON/OFF
  Toggle 3:  Hedging ON/OFF
  Toggle 4:  Breakeven ON/OFF
  Toggle 5:  Telegram Notifications ON/OFF
  Toggle 6:  Voice Alerts ON/OFF
  Toggle 7:  Volume Filter ON/OFF
  Toggle 8:  Trend Filter ON/OFF
  Toggle 9:  Dynamic TP ON/OFF
  Toggle 10: Chart Drawing ON/OFF           ← ADDITIONAL (Phase G)
  Toggle 11: Position Correlation ON/OFF    ← ADDITIONAL (Phase G)
  Toggle 12: Adaptive Grid Spacing ON/OFF  ← ADDITIONAL (Phase G)
```

---

# SECTION B — TELEGRAM COMMAND FULL SPEC (Foundation Part 05)

## B.1 Architecture

```
Bot configuration:
  Platform: Telegram Bot API
  Auth: Bot Token from @BotFather
  Polling: every 500ms for new messages
  Response: immediate reply to all commands
  Case: insensitive (/START = /start)
  Syntax: /command [parameter] [optional_parameter]
  Confirmation pattern: dangerous commands require /confirmclose or /confirmhedge reply

Total confirmed: 64 commands across 7 categories
```

## B.2 Category 1 — Trading Commands (12, T001–T012) — Full Syntax

```
T001: /close [ticket]          — Close specific position by ticket (confirmation optional)
T002: /closeall                — Close all positions (requires /confirmclose reply)
T003: /closeprofit             — Close only profitable positions
T004: /closeloss               — Close only losing positions (requires /confirmclose)
T005: /closebuy                — Close all BUY positions
T006: /closesell               — Close all SELL positions
T007: /breakevenall            — Move all SL to entry price
T008: /breakeven [ticket]      — Move specific position SL to entry
T009: /hedgenow                — Manually activate hedge (requires /confirmhedge)
T010: /modify [ticket] [tp] [sl] — Modify TP/SL (sl optional; use 0 for no change)
T011: /placebuystop            — Place Buy Stop tree with current config
T012: /placesellstop           — Place Sell Stop tree with current config
```

**Two-step confirmation pattern:**
```
User sends: /closeloss
Bot replies: "⚠ Confirm: Close all LOSING positions?
             Positions: N (losses)
             Total Loss: -$X.XX
             Reply /confirmclose to proceed or /cancel"
User sends: /confirmclose
Bot executes and confirms
```

## B.3 Category 2 — Configuration Commands (13, C001–C013)

```
C001: /setlot [size]           — Set lot size (0.01–10.0)
C002: /setgrid [spacing]       — Set grid spacing pips (5–50)
C003: /settp [pips]            — Set take profit pips (5–100)
C004: /setsl [pips]            — Set stop loss pips (0=disabled)
C005: /setmaxlevels [number]   — Set max grid levels (1–20)
C006: /setsupport [price]      — Set manual support level
C007: /setresistance [price]   — Set manual resistance level
C008: /setbounce [pips]        — Set bounce/rejection distance (10–100)
C009: /setrisk [percent]       — Set risk percentage per trade (0.5–5.0)
C010: /setmode [auto/manual]   — Switch trading mode
C011: /setconfidence [percent] — Set minimum confidence threshold (50–95)
C012: /loadprofile [name]      — Load saved configuration profile
C013: /saveprofile [name]      — Save current settings as named profile
```

## B.4 Categories 3–7 Summary

```
Category 3 — Toggle Commands (9):
  /toggle_grid /toggle_hedge /toggle_breakeven /toggle_telegram /toggle_voice
  /toggle_trend_filter /toggle_volume_filter /toggle_dynamic_tp /toggle_news_filter

Category 4 — Information Commands (18):
  /status /stats /stats_today /stats_week /stats_month /positions /levels /levels_detail
  /settings /account /risk /history /best_trade /worst_trade /alerts /pending /hedge_status /news

Category 5 — Alert Commands (5):
  /notify_all_on /notify_all_off /notify_profit_only /notify_critical_only /notify_custom

Category 6 — Emergency Commands (3):
  /emergency_stop — Stop all + close all (most dangerous — immediate execution)
  /disable_new_trades — Block new positions, keep existing open
  /resumetrading [code] — Resume after circuit breaker (6-char code required)

Category 7 — Analysis Commands (9):  [from earlier R&D, integrated here]
  /analyze /analyze_quick /analyze_support [price] /analyze_resistance [price]
  /analyze_entry /analyze_risk /analyze_patterns /analyze_compare
  + /validate [BUY/SELL] [price]   — F.3 8-step decision tree
```

---

# SECTION C — COMPLETE TELEGRAM TEMPLATES (Foundation Part 06)

## C.1 Template System Architecture

```
Total: 51 templates across 7 priority categories (E1–E7)
Format: Emoji-rich, structured, actionable
Length limit: 800 chars per template (Telegram API limit: 4,096)
```

## C.2 Category E1 — Critical Alerts (8 templates, IMMEDIATE priority)

### Template E1-001 — Daily Loss Limit Hit (exact content)
```
🚨 DAILY LOSS LIMIT REACHED

━━━━━━━━━━━━━━━━━━━━━━━━━━━
⛔ TRADING AUTOMATICALLY STOPPED

Current Status:
• Daily Loss: -$500.00
• Daily Limit: $500.00 (100% used)
• Remaining: $0.00

Account Impact:
• Account Balance: $9,500.00
• Today's Drawdown: -5.00%
• Trades Today: 14 (7W-7L)

🔒 Protection Actions Taken:
✅ All new signals blocked
✅ Monitoring continues
✅ Existing positions managed normally

📊 Loss Breakdown:
├─ Winning Trades: +$248.00 (7 trades)
├─ Losing Trades: -$748.00 (7 trades)
└─ Net Loss: -$500.00

⏰ Trading Resumes: Tomorrow 00:00 GMT

💡 Recommendations:
1️⃣ Review today's trades for patterns
2️⃣ Check hedge trigger settings
3️⃣ Consider reducing RiskPercentage
4️⃣ Rest and analyze calmly

🔓 Override: /resume_trading (use carefully)
📊 Full Report: /daily_summary
━━━━━━━━━━━━━━━━━━━━━━━━━━━
[{TIME} GMT | EA: PAUSED]
```

### Template E1-002 — Margin Level Critical (exact content)
```
🔴 MARGIN LEVEL CRITICAL WARNING

━━━━━━━━━━━━━━━━━━━━━━━━━━━
⚠️ APPROACHING MARGIN CALL

Current Margin Status:
• Margin Level: {MARGIN}% ⚠️
• Free Margin: ${FREE_MARGIN}
• Used Margin: ${USED_MARGIN}
• Equity: ${EQUITY}

Danger Thresholds:
🟢 Safe Zone: Above 200%
🟡 Warning: 150–200%
🟠 Danger: 120–150%
🔴 Critical: Below 120% ← YOU ARE HERE
⚫ Margin Call: Below 100%

Open Positions at Risk:
• BUY: {BUY_COUNT} positions ({BUY_LOTS} lots)
• SELL: {SELL_COUNT} positions ({SELL_LOTS} lots)
• Floating P/L: -{FLOATING}

🚨 Immediate Actions Required:
1️⃣ Close losing positions NOW
2️⃣ Reduce total exposure
3️⃣ Do NOT open new positions

EA Auto-Protection:
✅ New trades blocked
✅ Hedge system disabled
✅ Grid expansion stopped

Quick Commands:
• /close_loss  — Close all losing positions
• /close_all   — Close everything (safest)
• /positions   — View all open trades
━━━━━━━━━━━━━━━━━━━━━━━━━━━
[{TIME} GMT | URGENT ACTION NEEDED]
```

### Template E1-003 — Emergency Stop (exact structure)
```
🆘 EMERGENCY STOP ACTIVATED

System Status: LOCKED
🔴 Trading: BLOCKED
🔴 Monitoring: STOPPED
🔴 Signals: IGNORED
🔴 Grid System: DISABLED
🔴 Hedge System: DISABLED

Current Positions: {N} open
[Lists each open position with ticket, direction, entry, P&L]

Portfolio Status:
• Total Floating P/L: {TOTAL_PL}
• Total Exposure: {LOTS} lots
• Account Risk: {RISK}%

❓ What would you like to do?
Option 1: /close_all   — Realize {PL} profit/loss
Option 2: /keep_positions — Monitor manually
Option 3: /close_loss  — Smart reduction

⏸️ Resume: /resume_trading
📊 Detailed: /emergency_status
```

### Template E1-004 — Connection Lost (exact structure)
```
⚠️ CONNECTION TO SERVER LOST

🔌 EA OFFLINE - MONITORING DISABLED

Connection Status:
• Status: ❌ OFFLINE
• Retry Attempt: {N} of 10
• Retry interval: every 30 seconds

Impact: Cannot open/close positions, monitor prices, execute stops/TPs

Open Positions at Last Check:
• Last Known Floating P/L: {PL}
• ⚠️ Current status UNKNOWN

Auto-reconnect continues. Will notify when restored.
```

## C.3 Template Categories E2–E7 (summary)

```
E1 Critical (8 templates): Daily Loss, Margin Critical, Emergency Stop, Connection Lost,
                             Hedge Activated, Force Close, Spread Warning, Max Grid Reached

E2 Trading Events (9 templates): Position Opened, Take Profit Hit, Breakeven Exit,
                                   Grid Level Triggered, Stop Loss Hit, Hedge Recovery Started,
                                   Shadow Hedge Initiated, Micro Hedge Step, Portfolio Close

E3 System Events (7 templates): EA Started, EA Paused, EA Stopped, Mode Changed,
                                   Levels Updated, Daily Summary (EOD), Connection Restored

E4 Analysis Templates (7): Templates 10.1-10.7 delivered via /analyze commands

E5 Alert Events (6): Pattern Alert, Volatility Alert, News Event, Trend Change,
                      Confluent Zone, Volume Spike

E6 Configuration Events (7): Settings Changed, Profile Loaded, Parameter Updated,
                               Feature Toggle, Backup Created, Export Generated, Error Warning

E7 Performance Reports (7): Weekly Summary, Monthly Summary, Profit Milestone,
                              Drawdown Warning, Win Rate Update, Best Trade, Worst Trade
```

---

# SECTION D — MISSING COMPONENTS IDENTIFIED (Verification Report 2)

## D.1 Template Status After Verification

| Template | Length | Status |
|---|---|---|
| 10.1 Detailed Analysis | Full 9-subsection report | ✅ Complete |
| 10.2 Quick Analysis | 250–350 words, 7 subsections | ✅ Complete |
| 10.3 Support Deep Analysis | 500–600 words, 9 subsections | ✅ Complete |
| 10.4 Resistance Deep Analysis | mirror of 10.3 | ⚠️ Only referenced, NOT fully expanded |
| 10.5 Pattern Alert | 150–200 words, real-time | ✅ Complete |
| 10.6 Confluence Cluster Report | proposed 7 subsections | ❌ COMPLETELY MISSING |
| 10.7 Risk Assessment | 400–500 words, 9 subsections | ✅ Complete |

## D.2 Template 10.6 — Confluence Cluster Report (NEEDS CREATION)

Subsections (from Verification Report 2 recommendation):
```
10.6.1 Proximity Alert System
10.6.2 Resistance Clusters (Top 3)
10.6.3 Support Clusters (Top 3)
10.6.4 Cluster Scoring Breakdown
10.6.5 Source Attribution (Pivots/Trendlines/SR/Fibonacci)
10.6.6 Historical Cluster Performance
10.6.7 Priority Trading Zones
```

## D.3 Dashboard Configuration System — MISSING ENTIRELY (Needs Creation)

No EA parameters exist for dashboard mode selection. These must be added:

```cpp
// ENUM for dashboard rendering mode
enum ENUM_DASHBOARD_MODE {
   MODE_ASCII,         // MT5 text objects (always available)
   MODE_GLASSMORPHISM  // Modern UI (HTML/CSS-like via MT5 objects)
};

// Required new input parameters:
input ENUM_DASHBOARD_MODE DashboardMode = MODE_ASCII;    // Default ASCII (compatibility)
input bool UsePerPanelMode = false;                       // Per-panel mode override
input int  DashboardX = 20;                               // X position (pixels from left)
input int  DashboardY = 30;                               // Y position (pixels from top)
input double DashboardScale = 1.0;                        // Scale factor (0.8–1.5)

// ASCII-specific settings:
input color ASCII_HeaderColor = clrLime;
input color ASCII_TextColor = clrWhite;
input color ASCII_BuyColor = clrLimeGreen;
input color ASCII_SellColor = clrOrangeRed;
input color ASCII_BorderColor = clrGray;
input int   ASCII_FontSize = 9;
input string ASCII_FontName = "Courier New";

// Glassmorphism-specific settings:
input color  Glassmorphism_PrimaryColor = C'28,30,45';     // Dark blue-gray
input color  Glassmorphism_AccentColor = C'58,123,213';    // Blue accent
input int    Glassmorphism_BlurRadius = 12;                 // Blur (px)
input int    Glassmorphism_Transparency = 15;               // 0–100 (15% opacity)
input bool   Glassmorphism_Animations = true;               // Enable animations
input int    Glassmorphism_AnimationSpeed = 300;            // Duration (ms)

// Performance:
input int    DashboardUpdateIntervalMs = 500;               // Refresh rate
input bool   EnableDashboardCaching = true;                 // Cache unchanged panels
```

**Runtime switching:** User can toggle between ASCII and Glassmorphism via dashboard button or Telegram command without EA restart.

---

# SECTION E — FOUNDATION PART 04 UNIQUE: RESPONSE SPECIFICS

## E.1 Activity Log Sample Sequence (exact from Foundation Part 04)

```
05:45:32  ✅  Position opened: BUY 0.24 lots @ 1.0978
               Grid Level 1 • Confidence: 92% • Signal: Support bounce

05:44:18  📊  Support level updated: 1.0950 → Strength: 91% (+2%)
               Touches: 11 • Last test: 3 hours ago

05:42:05  🔔  Pattern detected: Hammer @ 1.0952 on H1 chart
               Confidence: 82% • Volume confirmed: 165% average

05:40:33  ⚠️  High spread detected: 8 pips (normal: 2 pips)
               Trading paused • Reason: News event volatility

05:38:21  ✅  Grid Level 2 triggered @ 1.0988
               Position opened: BUY 0.24 lots • Total: 2 positions

05:32:44  ✅  Take Profit hit: Position #78452 closed
               PL: +24.00 • Duration: 18 minutes • Win streak: 3

05:30:12  ❌  Connection lost to broker server
               Attempting reconnection (Retry 1 of 10)...

05:30:18  ✅  Connection restored
               All systems operational • Positions verified
```

## E.2 Pending Tree Dialog Validation Rules

```
BUY STOP tree: starting price MUST be > Current Ask + MinDistance
SELL STOP tree: starting price MUST be < Current Bid - MinDistance
Spacing: minimum 5 pips / maximum 50 pips
Levels: 1–12 maximum (dialog shows up to 12, parameter caps at 20)
Lots per level: broker_min_lot ≤ N ≤ MaxLotSize
Margin check: verify free margin covers ENTIRE tree before placing any order
```

---

# SECTION F — RECONCILIATION: COMMAND COUNT DISCREPANCY

Multiple documents claim different command counts:
- Strategy.txt: "11 two-way command Telegram to bot control" (original)
- Updated_Strategic_Plan.txt: "50+ commands"
- 3.md: "8 specialized analysis commands"
- Core_Consolidated_Plan.txt: "60+ commands"
- Foundation Part 05: "7 Categories, 64 Total Commands"
- Gap Closure Parts: "70 commands"

**Resolution:**
- Foundation Part 05 enumerates 64 commands explicitly
- Gap Closure Parts add 6 more (tree commands and semi-auto) = 70 total
- **CANONICAL: 70 commands across 7 categories** (as in the unified plan)
  Includes: 12 Trading + 13 Config + 9 Toggle + 18 Info + 5 Alert + 3 Emergency + 10 Advanced (Analysis + Tree + Semi-Auto)

---

*Batch 3 complete. Files read: Foundation Part 04 (Dashboard), Foundation Part 05 (Telegram Commands), Foundation Part 06 (Telegram Templates), Verification Report 2.*  
*Total files read so far: 25 of 139.*  
*Remaining: ~114 files including Foundation Parts 07A/07B, MQL5 modules (Telegram.mqh, Dashboard.mqh, ExitEngine.mqh, AdaptiveLearning.mqh), Perplexity gap closure docs, Command.txt, verification reports.*
