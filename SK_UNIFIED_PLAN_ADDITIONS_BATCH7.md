# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 7)
## Files read 100%: prepare_strategic_plan.md (6753L), R&D_PART-03-COMPLETE.txt (1300L), Dashboard_Conversion_Documentation.md (712L), PART-04-COMPLETION-PANELS-6-9.txt (810L), now_check_attached_parts.md (630L)

---

# SECTION A — ORIGINAL STRATEGY QUERY (prepare_strategic_plan.md) — UNIQUE ITEMS

This 6753-line file is the ORIGINAL Perplexity conversation that spawned the entire project. It evolved through 22+ conversation rounds. Key unique facts:

## A.1 Timeline Evolution (how it grew)
```
Original query: Strategy.txt (13 items listed)
First response: Phase 1-5, Weeks 1-13 timeline
After corrections: Weeks 1-15 (added trendline + EMA corrections)
After pattern addition: Weeks 1-17 (+4 weeks for patterns)
After equity/dashboard: Weeks 20-26 (final estimate)
After Phase G-H planning: 20-26 weeks, $15,000-$25,000 budget
Design prospectus: 12 weeks, $25,000-$35,000 budget
```
**Authoritative timeline from Claude AI gap closure documents: 10 weeks**

## A.2 Level Scoring — ORIGINAL SPECIFICATION (from first Perplexity response)
```
Touch Count:              30% weight
Multi-TF Confluence:      25% weight
Recent Reaction Strength: 25% weight
Volume Confirmation:      20% weight
Total:                   100%
```
Auto-update: Every **4 hours** (original spec) — later corrected to **1 hour** in Updated_Strategic_Plan.txt

## A.3 Original Phase Structure (8-phase, from the expansion request)
```
Phase A (i):  Foundation — complete features, bot indexing
Phase A (ii): Detailed strategy with every event example
Phase B:      Configuration (all parameters)
Phase C:      Dashboard design
Phase D:      Telegram commands (inbound+outbound)
Phase E:      Telegram templates, toggles, notification system
Phase F:      Advanced features (AI, news filter, safety, voice alerts)
Phase G:      Complete integration of all features
Phase H:      Flowcharts, wire diagrams, action/reaction paths
```

## A.4 Budget Figures
```
Early estimate: $15,000–$25,000 (20-24 weeks)
Later estimate: $25,000–$35,000 (12 weeks) [design prospectus]
```

## A.5 Feature Count Evolution
```
First response: 165+ features
After correction: 165+ (maintained)
After Phase A indexing: 372 features total confirmed
Final Phase A count: 372 features explicitly
```

## A.6 TP Modification Rule (unique to original strategy query, line 5)
> "Modify TP if opening price difference in faster movement of market"
> Rule: "If price moves 20+ pips in one candle, adjust pending grid TPs by 5-10 pips"

## A.7 Fibonacci Levels — ORIGINAL
Original specified: 38.2%, 50%, 61.8% only (3 levels)
Updated_Strategic_Plan.txt adds: 23.6% and 78.6% (5 levels total)
**Authoritative: 5 levels (23.6%, 38.2%, 50.0%, 61.8%, 78.6%)**

## A.8 Pattern Confidence Scoring Breakdown (unique full spec)
```
Pattern quality/completion:     30%
Volume confirmation at pattern: 25%
Location relative to S/R:       25%
Preceding trend strength:       20%
Total:                         100%
```
Thresholds: ≥70% → immediate action | 50-69% → need confirmation | <50% → ignore

## A.9 Chart Pattern Counts
- Single-candle patterns listed: 11
- Multi-candle patterns listed: 15 (NOTE: Foundation Part 08A says 26 total = 11+8+7)
- Chart patterns: 14 (8 reversal + 6 continuation)

## A.10 Budget Detail from Design Prospectus
| Component | Budget |
|---|---|
| Core EA Development | $12,000 |
| Dashboard UI/UX | $5,000 |
| WebSocket Server | $4,000 |
| Telegram Bot | $2,500 |
| AI/Pattern Engine | $4,500 |
| Testing & QA | $3,000 |
| Documentation | $2,000 |
| Contingency | $2,000 |
| **TOTAL** | **$35,000** |

---

# SECTION B — R&D PART 03 UNIQUE CONTENT (1300 lines — deeply detailed parameters)

## B.1 LotSizingMethod Enum — 3 Options (UNIQUE detail)

**Option 1: Fixed** — constant lot per position (no calculation)
**Option 2: Risk-Based** — `Lot = (Balance × RiskPct) / (StopDistance_pips × PipValue)`
**Option 3: Confidence-Based** — `Lot = BaseLot × (ConfidenceScore/100) × ConfidenceMultiplier`

Confidence-Based example at 85% confidence, multiplier 1.2:
`Lot = 0.20 × (85/100) × 1.2 = 0.204 lots`

## B.2 B2-002 AutoDetectionTimeframes — Weights Confirmed
```
M15: Weight 20% in confluence calculation
H1:  Weight 30%
H4:  Weight 35% (highest — most reliable swing levels)
D1:  Weight 15%
```
Multi-TF Confluence example (EURUSD 1.1150 appearing on all 4):
```
M15: 72 × 0.20 = 14.4
H1:  88 × 0.30 = 26.4
H4:  95 × 0.35 = 33.25
D1:  98 × 0.15 = 14.7
Total: 88.75/100
```

## B.3 B3-001 RiskPercentage — Full Calculation Example
```
$10,000 account, 1.5% risk, entry 1.0984, support 1.0950
Risk Amount = $10,000 × 0.015 = $150.00
Stop Distance = 34 pips
Pip Value (EURUSD 1 lot) = $10/pip
Lot = $150 / (34 × $10) = $150 / $340 = 0.441 lots
If SL hit: Loss = 34 × $10 × 0.44 = -$149.60 (≈1.5% ✓)
```

## B.4 B1-011 EnableShadowHedge — Quantified Savings
```
100 hedge scenarios tested:
Traditional real hedge cost per hedge: $14.40 spread + $5.20 avg swap = $19.60
Abandon rate (hedge never needed): 35%
Wasted cost with traditional: 35 × $19.60 = $686.00
Shadow hedge saves: $686.00 (35% savings)
```

## B.5 B1-012 EnableMicroHedge — Recovery Statistics
```
100 hedge scenarios:
  Micro Hedge Disabled:  Average locked loss -$387.50, recovery $0
  Micro Hedge Enabled:   Average micro recovery $142.60 (36.8%)
  Average final loss:    -$244.90 (improvement: $142.60 per hedge)
```

## B.6 B2-003 MinimumConfidenceScore — Backtested Impact (6 months, 250 setups)
```
50% threshold: 247 trades, 54.2% win rate, +$1,247, DD 18.5%, PF 1.15
70% threshold: 142 trades, 68.3% win rate, +$2,856, DD 8.2%, PF 2.18 ← DEFAULT
85% threshold:  48 trades, 81.3% win rate, +$1,623, DD 3.1%, PF 3.45
```

## B.7 Dashboard Panel Summary (from R&D Part 03 — 9 panels listed)
```
Panel 1: World Clock & Session Indicator (280×120px)
Panel 2: Performance Metrics Dashboard (350×160px)
Panel 3: Active Positions & Exposure (320×200px)
Panels 4-9: Account Info, Mode Controls, Market Levels, Activity Log, Pending Orders, Quick Actions
```
**IMPORTANT:** R&D Part 03 mentions 9 panels. Foundation 04 says 9 panels. Design Prospectus confirms 9 panels with THESE exact pixel dimensions from Perplexity spec:
```
World Clock EA Title:    300×180px
Performance Metrics:     320×280px
Trading Positions:       420×340px
Account Information:     300×210px
Mode Controls:           280×240px
Market Levels:           280×200px
Activity Log:            740×160px
Pending Orders:          280×160px
Quick Actions Bar:       740×52px
```

## B.8 Telegram /close_all — 2-Step Confirmation (30-second timeout)
```
User: /close_all
Bot: Shows confirmation with position list + floating P&L + "Expires in 30 seconds"
User: /confirm_closeall (within 30 seconds)
Bot: Executes closures, shows summary
If no reply: "CLOSE ALL — EXPIRED" response
```

## B.9 Total Summary Statistics from R&D Part 03 (final page)
```
Features Documented: 372 (Phase A)
Parameters Documented: 59 (Phase B)
Dashboard Elements: 85+ components
Telegram Commands: 76 commands
Notification Templates: 34 templates
Phases Covered: 8 (A through H)
Placeholders: ZERO ✅
```

---

# SECTION C — DASHBOARD CONVERSION DOCUMENTATION UNIQUE ITEMS

## C.1 Glassmorphism CSS Variables (exact values)
```css
--bg-primary: linear-gradient(135deg, #0f172a 0%, #1e293b 50%, #0f172a 100%)
--glass-bg: rgba(26, 35, 50, 0.85)
--glass-border: rgba(255, 255, 255, 0.1)
--glass-shadow: 0 8px 32px rgba(0, 0, 0, 0.4)
--success: #10B981
--danger: #EF4444
--warning: #F59E0B
--info: #3B82F6
--purple: #A855F7
--orange: #F97316
```

## C.2 Typography — Full Specification
```
Primary Font:   Inter (sans-serif) — modern, readable
Monospace Font: Roboto Mono — numbers, prices, timestamps
Weights: 400 (regular), 500 (medium), 600 (semibold), 700 (bold)
Primary text:   #FFFFFF
Secondary text: #E2E8F0
Tertiary text:  #94A3B8
Muted text:     #64748B
```

## C.3 Responsive Design — 3 Breakpoints
```
Desktop  (>1920px):    Full 12-column grid, 380px panels
Laptop   (1366-1920px): Scale to 340px panels
Tablet   (768-1366px):  Stack vertically, full-width panels
Mobile   (<768px):      Single column, simplified views, 2x2 button grid
```

## C.4 Dashboard Grid System
```css
.dashboard-grid {
  display: grid;
  grid-template-columns: repeat(12, 1fr);
  gap: 20px;
}
```

## C.5 Z-Index Layers (dashboard layering system)
```
Level 1 (Base):  Dashboard background
Level 2 (100):   Panels
Level 3 (200):   Panel headers
Level 4 (300):   Modals, tooltips
Level 5 (400):   Dropdowns
Level 6 (500):   Notifications
```

## C.6 HTML File Structure
```
SR_Grid_Trading_Dashboard_Glassmorphism.html
HTML:        ~600 lines
CSS:         ~800 lines
JavaScript:  ~80 lines
TOTAL:       ~1,480 lines
Created:     January 18, 2026
```

---

# SECTION D — PANEL 6-9 PIXEL-PERFECT SPECIFICATIONS (PART-04-COMPLETION)

## D.1 Panel 6 — Market Levels (380×420px) — Complete Details
- Live indicator: 🟢 pulsing at 0.5s intervals
- Price display: "Inter Bold", 32px, #FFFFFF
- Price position bar: ◉ marker + S3─S2─S1─◉─R1─R2─R3 visual
- Position zones: 0-33% = LOWER RANGE (green) | 34-66% = MID (yellow) | 67-100% = UPPER (orange)
- Strength badge thresholds: 90%+ = 🔥 VERY STRONG | 75-89% = 💪 STRONG | 60-74% = 🎯 ACTIVE | <60% = ⚠️ WEAK
- Hover tooltip: Touch count, last test time, confluence factors (delay 500ms)
- Strength bar fill: `Gradient (#EF4444 → #DC2626)` for resistance, `(#10B981 → #059669)` for support

## D.2 Panel 7 — Activity Log (100%×180px) — Complete Details
- Max entries: 50 (auto-purge oldest)
- Pause button: Stops auto-scroll; ▶ auto-resume after 30s inactivity
- Scrollbar: 6px width, track rgba(255,255,255,0.05), thumb rgba(255,255,255,0.2)
- Right-click context: Copy entry / Copy timestamp / Filter by type / Export
- Filter: All / Success / Warnings / Errors / Critical / Custom multi-select
- Critical events color: #A855F7 (purple) with ⚡ icon
- Alert events color: #F97316 (orange) with 🔔 icon
- Per-entry: Timestamp (Roboto Mono 12pt #94A3B8) + Icon + Message (Inter Medium 13px) + Details (Inter 11px #64748B)
- Message max: 60 chars before "..." truncation

## D.3 Panel 8 — Pending Orders (380×360px) — Complete Details
- Distance color: Gray if >50 pips | Yellow if 20-50 pips | Green if <20 pips
- Status icons: ⏳ Pending (gray) | ⚡ Ready (yellow, price nearby <20 pips) | ✅ Filled (green, auto-removes after 3s)
- Order filled animation: Flash green → changes to ✅ → removes after 3s → Activity Log entry
- Empty state: Shows educational text + [Place Buy Stop Tree] [Place Sell Stop Tree] buttons
- Place Order dialog validation:
  - BuyStop: starting price > Current Ask + spread (MUST)
  - SellStop: starting price < Current Bid - spread (MUST)
  - Spacing: 5-50 pips | Levels: 1-12 max | Margin: verify full tree margin before placing any

## D.4 Panel 9 — Quick Actions & Toggles (420×280px) — Complete Details

**8 Action buttons (4+4 grid, 96×68px each):**
```
CLOSE ALL:     #10B981 → #059669  — confirmation REQUIRED
CLOSE PROFIT:  #3B82F6 → #2563EB — confirmation optional
CLOSE LOSS:    #EF4444 → #DC2626  — confirmation REQUIRED (shows loss amount)
BREAKEVEN ALL: #F59E0B → #D97706  — no confirmation
CLOSE BUY:     #8B5CF6 → #7C3AED — optional
CLOSE SELL:    #EC4899 → #DB2777  — optional
HEDGE NOW:     #6366F1 → #4F46E5  — confirmation REQUIRED
REFRESH LEVELS:#14B8A6 → #0D9488  — spin animation 360° on click
```

**9 Feature toggles (iOS-style, 48×24px):**
```
Toggle 1: 🎯 Auto Mode (ON confirmation required to switch TO auto)
Toggle 2: 🛡️ Shadow Hedge (OFF confirmation required)
Toggle 3: 💊 Micro Hedge
Toggle 4: ⚖️ Breakeven (OFF confirmation required — "Disable protection?")
Toggle 5: 📊 Dynamic TP
Toggle 6: 🌊 Trend Booster (ON confirmation required — higher risk)
Toggle 7: 🔊 Voice Alerts
Toggle 8: 📰 News Filter (OFF confirmation required)
Toggle 9: 📈 Equity Protection (OFF confirmation required)
```

**Toggle counter: [○ 5/9]:**
- 0-3: Red | 4-6: Yellow | 7-9: Green

---

# SECTION E — DESIGN PROSPECTUS UNIQUE ITEMS (372 features confirmed)

## E.1 Dual-Control Architecture Summary
```
MT5 Native Dashboard:   9 glassmorphism panels, tick-by-tick updates
WebSocket Layer:        Port 8765, JSON protocol, binary tick stream
WebSocket clients:      Browser dashboard, Mobile app, Discord relay
WebSocket throttle:     Ticks 100ms | Positions on change + 1s heartbeat | Account 5s
Data compression:       Binary encoding = 60% size reduction for tick data
Heartbeat:              30-second ping/pong
Auto-reconnect:         Exponential backoff implemented
```

## E.2 WebSocket Message Protocol (JSON structures confirmed)
```json
Tick: {"type":"TICK","symbol":"EURUSD","bid":1.09845,"ask":1.09865,"timestamp":1705603200000,"spread":2.0}
Position: {"type":"POSITION_UPDATE","ticket":12345678,"symbol":"EURUSD","direction":"BUY","volume":0.24,
           "entry_price":1.0984,"current_price":1.0992,"tp":1.0994,"sl":0.0,"profit_pips":8,
           "profit_usd":19.20,"duration_seconds":1380,"grid_level":1,"status":"OPEN"}
Command: {"type":"COMMAND","action":"CLOSE_POSITION","params":{"ticket":12345678},
          "auth_token":"user_api_key","timestamp":1705603200000}
```

## E.3 System Requirements (confirmed)
```
MT5:            Build 3650+, Windows 10/11 or Wine, 4GB RAM min, 8GB recommended, 1 Mbps+
WebSocket server: Node.js 18+ or Python 3.10+, 2GB RAM, SSL certificate, cloud hosting recommended
MT5 storage:    SQLite for trade history, JSON for config profiles, binary logs for performance
Cloud (optional): PostgreSQL centralized, Redis real-time cache, S3/CloudStorage backups
```

## E.4 Security Specifications
```
WebSocket: API key authentication, JWT session tokens, IP whitelisting option, rate limit 100 req/min
MT5: Magic number validation, license key validation, account number whitelisting, encrypted params
```

---

*Batch 7 complete. All 5 files read 100%.*
*Running total files fully read: 34 of 147.*
*Files remaining: 113*
