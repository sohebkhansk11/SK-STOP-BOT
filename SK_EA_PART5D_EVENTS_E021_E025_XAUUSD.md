# SK EA — PART 5D: EVENTS E021–E025 DEEP WALKTHROUGHS (XAUUSD)
## Safety Events + Pending Order Trees: Daily Loss Limit, Spread Monitor, Buy/Sell Stop Trees

**Document Version:** 1.0 FORENSIC-GRADE  
**Date:** April 18, 2026  
**Project:** S/R Grid Trading EA v3.0  
**Section:** Part 5D — Events E021 through E025  
**Instrument Model:** XAUUSD  
**Format:** Corrected event format aligned to foundation event style (same as Parts 5A, 5B, 5C)  
**Status:** Zero placeholders. Standalone. Coding-ready.  
**Authority references:** AUTH-01 (MT5/MQL5), AUTH-02 (20 max levels), AUTH-10 (pipSize)  
**Canonical event IDs:** EVENT-021, EVENT-022, EVENT-023, EVENT-024, EVENT-025 (Section 7.3, Part 03 Gap Closure)  
**Dependency:** Requires Part 1 (AUTH rules), Part 2 (B-series parameters), Part 4 (Component P001/P002 for Stop Trees)

---

## Baseline Operating Assumptions

This part continues the XAUUSD event series. Events E021–E023 are safety/infrastructure events (direction-agnostic — they apply regardless of whether BUY or SELL basket is active). Events E024–E025 are pending order tree placement events.

### Instrument Assumptions
- Symbol: XAUUSD
- Working support: 4750.00 (BUY reference)
- Working resistance: 4880.00 (SELL reference)
- Breakthrough distance: $30.00
- Grid spacing: $10.00
- TP per leg: $10.00
- Max grid levels: 8 (AUTH-02)
- $1.00 XAUUSD move = $5.00 P&L for 0.05 lot (5 oz)

### Account Context for Safety Events
- Account balance: $10,000.00 (baseline for this example set)
- DailyLossLimit (B3-003): $500.00
- DailyLossLimitPercentage (B3-004): 5.00% of balance
- MaxDrawdownPercent (B3-001): 20.00%
- MaxSpread (B3-005): $3.00 (= 30 pips at $0.10/pip on gold)
- BrokerCommission (B3-016): $3.50 per standard lot per side

---

# E021 — DAILY LOSS LIMIT REACHED (CIRCUIT BREAKER ACTIVATION)

## Event Classification
| Field | Value |
|-------|-------|
| Canonical Event ID | EVENT-021 (Daily Loss Limit Reached) |
| XAUUSD Narrative ID | E021 |
| Direction | SAFETY HALT (all directions blocked) |
| Owner Module | DailyLossGuard → CircuitBreakerSystem |
| Alert Template | T-E5-001 (Daily loss halt) |
| Priority | CRITICAL — overrides all other signals |

## Trigger Condition
The sum of all realized losses plus all open unrealized floating losses for the current trading day (midnight to midnight server time) reaches or exceeds the configured DailyLossLimit ($500.00 absolute) OR DailyLossLimitPercentage (5% of balance = $500.00 on a $10,000 account).

## Theory
The Daily Loss Guard is a mandatory hard ceiling on daily drawdown. No strategy logic, no matter how high the confidence score or how attractive the SR level, may override a daily loss limit breach. The guard operates pre-execution — it evaluates BEFORE any order is sent and blocks new orders when the limit is hit.

**Critical design rule:** Existing open positions are NOT force-closed on daily loss trigger. The guard blocks NEW entries only. Existing positions continue to be managed by breakeven, hedge, and micro-hedge recovery logic. This distinction prevents the circuit breaker from converting floating losses into realized losses at the worst possible moment.

Force-close of existing positions is only permitted via the separate EVENT-026 (Circuit Breaker Emergency Stop) when BOTH daily loss AND MaxDrawdownPercent are simultaneously breached.

## Worked Example — XAUUSD

**Pre-Event State:**
```
Account balance: $10,000.00
DailyLossLimit: $500.00
DailyLossLimitPercentage: 5.00%

Running daily realized losses: −$387.00 (from earlier grid closures that went wrong)
Open positions:
  #987101 SELL 0.05 @ 4856.00 — floating at trigger: −$53.00
  #987102 SELL 0.05 @ 4866.00 — floating at trigger: −$103.00

Current bid at trigger moment: 4866.60
```

**Loss Calculation at Trigger Tick:**
```
Realized losses today = −$387.00
Unrealized (floating) losses:
  #987101 = (4856.00 − 4866.60) × 5 = −$10.60 × 5 = −$53.00
  #987102 = (4866.00 − 4866.60) × 5 = −$0.60 × 5 = −$3.00
Total unrealized = −$56.00

Total daily loss = −$387.00 + (−$56.00) = −$443.00

BUT: DailyLossGuard also includes REALIZED-ONLY check:
  Realized-only = −$387.00 (not yet breached)

Next adverse tick moves bid to 4869.00:
  #987101 floating = (4856.00 − 4869.00) × 5 = −$65.00
  #987102 floating = (4866.00 − 4869.00) × 5 = −$15.00
  Total unrealized = −$80.00
  Total daily loss = −$387.00 + (−$80.00) = −$467.00 (still below $500)

Further tick at 4873.20:
  #987101 floating = (4856.00 − 4873.20) × 5 = −$86.00
  #987102 floating = (4866.00 − 4873.20) × 5 = −$36.00
  Total unrealized = −$122.00
  Total daily loss = −$387.00 + (−$122.00) = −$509.00 ← BREACHES $500 LIMIT
  
TRIGGER FIRED at bid = 4873.20
```

## Step-by-Step Processing

### Step 1: Daily Loss Monitor Detects Breach
```
dailyLossTotal = Calc_DailyLossTotal(); // realized + unrealized
if(dailyLossTotal >= DailyLossLimit) → TRIGGER
dailyLossTotal = $509.00 >= $500.00 → CONFIRMED BREACH
Timestamp: 14:22:47 IST
```

### Step 2: Block All New Entry Signals
```
GlobalVariableSet("SK_DailyLossBlock", 1);
EntryEngine.SetEntryBlocked(true);
GridEngine.SetNewLevelsBlocked(true);
PendingOrderManager.CancelAllUnfilled(); // Cancel unfilled pending orders
```

### Step 3: Cancel All Pending Orders
```
For each pending order in pending tree (Buy Stops, Sell Stops, Buy Limits, Sell Limits):
  if(order.type == OP_BUYSTOP || OP_SELLSTOP || OP_BUYLIMIT || OP_SELLLIMIT)
    OrderDelete(order.ticket)
    Log: "Pending order #[ticket] cancelled — Daily loss limit triggered"
```

### Step 4: Keep Existing Open Positions Under Protection Logic
```
// Existing positions continue being managed — NOT force-closed
// Breakeven, hedge, trailing stop, micro-hedge remain active
// Only NEW entries are blocked
PositionManager.SetMode(PROTECTION_ONLY);
Log_Add(LOG_CRITICAL, "Daily loss limit breached. Entry blocked. Protection mode active.");
```

### Step 5: Dashboard Emergency State
```
DashboardEngine.SetEmergencyFlag("DAILY_LOSS_LIMIT");
Panel P1 status badge → "⛔ DAILY LIMIT HIT"
Panel P3 daily loss field → blink red
All entry signals → greyed out
```

### Step 6: Telegram Alert (Immediate)
```
TelegramBot.SendCritical(T-E5-001);
Message format (see below)
Priority = IMMEDIATE (not queued)
```

### Step 7: Voice Alert
```
VoiceAlertEngine.Speak("Critical alert. Daily loss limit reached. All new entries blocked.");
```

### Step 8: Log Entry
```
Log_Add(LOG_CRITICAL, "EVENT-021: Daily loss limit breached at " + 
  DoubleToString(dailyLossTotal, 2) + 
  " of limit " + DoubleToString(DailyLossLimit, 2));
Log_Add(LOG_CRITICAL, "Open positions kept. Entry engine BLOCKED. Protection mode active.");
```

### Step 9: Reset Check (Next Day)
```
TimerManager registers reset at server midnight:
  GlobalVariableSet("SK_DailyLossBlock", 0);
  EntryEngine.SetEntryBlocked(false);
  GridEngine.SetNewLevelsBlocked(false);
  DailyLossAccumulator.Reset();
  Log_Add(LOG_INFO, "Daily loss block reset at midnight server time.");
```

## Dashboard Output
```
╔════════════════════════════════════════════════════╗
║ ⛔ DAILY LOSS LIMIT REACHED - XAUUSD              ║
╠════════════════════════════════════════════════════╣
║ Daily Loss Limit: $500.00 (5.0% of balance)       ║
║ Realized Today: −$387.00                          ║
║ Open Floating: −$122.00                           ║
║ Total Daily Loss: −$509.00 ← LIMIT BREACHED       ║
║                                                   ║
║ Action Taken:                                     ║
║ ✓ All new entries BLOCKED                         ║
║ ✓ All pending orders cancelled                    ║
║ ✓ Existing positions → Protection mode            ║
║ ✗ Open positions NOT force-closed                 ║
║                                                   ║
║ Reset Time: Server midnight                       ║
║ Status: ⛔ ENTRY BLOCKED                          ║
╚════════════════════════════════════════════════════╝
```

## Telegram Output
```text
🚨 CRITICAL: XAUUSD DAILY LOSS LIMIT REACHED

Account: [Account Number]
Time: 14:22:47 IST

Daily Loss Summary:
• Limit: $500.00 (5.0% of $10,000)
• Realized Today: −$387.00
• Open Floating: −$122.00
• Total: −$509.00 ⚠️ BREACHED

Actions Executed:
✓ All new entries BLOCKED
✓ All pending orders cancelled
✓ Protection mode: ACTIVE
✗ Open positions: NOT force-closed

Open Positions Remaining:
• #987101 SELL 0.05 @ 4856.00 — floating −$86.00
• #987102 SELL 0.05 @ 4866.00 — floating −$36.00
• Status: Protected (breakeven + hedge active)

Reset: Server midnight
Emergency contact: Review open positions manually
```

## Voice Alert
"Critical alert. XAUUSD daily loss limit reached at five hundred nine dollars. All new entries blocked. Open positions protected."

---

# E022 — UNUSUAL SPREAD DETECTED (TRADING BLOCKED)

## Event Classification
| Field | Value |
|-------|-------|
| Canonical Event ID | EVENT-022 (Unusual Spread Detected) |
| XAUUSD Narrative ID | E022 |
| Direction | BLOCK (all pending new entries suspended) |
| Owner Module | SpreadMonitor |
| Alert Template | T-E5-003 (Spread block) |

## Trigger Condition
The current XAUUSD spread (Ask − Bid) exceeds `MaxSpread` (B3-005, default $3.00 = 30 pips on gold). Spreads typically spike during low-liquidity sessions, major news events, or market open gaps.

## Theory
Abnormal spreads destroy the mathematical edge of the grid strategy. For XAUUSD with a $10.00 TP, a $5.00 spread would consume 50% of the take profit immediately on entry. The spread monitor prevents entries during these conditions, protecting every trade from starting at an unacceptable cost basis.

**Spread monitor runs every tick** — it is one of the first checks in `OnTick()` before any signal evaluation. A spread breach sets a global block flag that prevents all new order submissions, pending order placements, and grid additions. It does NOT cancel existing open positions.

## Worked Example — XAUUSD

**Normal Spread Context:**
```
Normal XAUUSD spread at major brokers during London session: $0.30–$0.80 (3–8 pips)
Normal spread during NY session: $0.50–$1.00
MaxSpread configured: $3.00 (30 pips)
```

**Spread Spike Scenario:**
```
Trigger time: 20:01:05 IST (just after NY close, heading into Asian session gap)
Bid: 4867.40
Ask: 4871.80
Current spread: 4871.80 − 4867.40 = $4.40
MaxSpread: $3.00
Condition: $4.40 > $3.00 → SPREAD BLOCK TRIGGERED
```

## Step-by-Step Processing

### Step 1: Spread Calculation on Every Tick
```mql5
// In OnTick() — FIRST check before all other logic:
double currentSpread = SymbolInfoDouble(Symbol(), SYMBOL_ASK) - 
                       SymbolInfoDouble(Symbol(), SYMBOL_BID);
// Convert to pips using AUTH-10 pipSize:
double spreadPips = currentSpread / pipSize;
// MaxSpread parameter is in pips; compare after conversion:
double maxSpreadPrice = MaxSpread * pipSize; // $3.00 for XAUUSD

if(currentSpread > maxSpreadPrice) {
    SpreadMonitor.TriggerSpreadBlock(currentSpread, maxSpreadPrice);
}
```

### Step 2: Block All New Orders
```
GlobalVariableSet("SK_SpreadBlock", 1);
SpreadBlockActive = true;
EntryEngine.SetSpreadBlocked(true);
// No new grid additions, no new pending order placements
// Existing open positions: NOT closed, continue managed
```

### Step 3: Log the Block
```
Log_Add(LOG_WARNING, "SPREAD BLOCK: Current=" + DoubleToString(currentSpread, 2) + 
  " MaxAllowed=" + DoubleToString(maxSpreadPrice, 2) + 
  " at " + TimeToString(TimeCurrent()));
```

### Step 4: Dashboard Update
```
Panel P1 status → "⚠️ SPREAD TOO HIGH"
Spread field: blink amber
Current spread displayed: $4.40 (red)
Max allowed displayed: $3.00 (grey)
Entry signals: greyed out with "SPREAD BLOCK" overlay
```

### Step 5: Telegram Alert
```
TelegramBot.SendWarning(T-E5-003);
// One alert per unique spread block episode (not every tick)
// Debounce: only send alert if block was NOT active in previous 5 minutes
```

## Dashboard Output
```
╔════════════════════════════════════════════════════╗
║ ⚠️ SPREAD TOO HIGH - TRADING BLOCKED              ║
╠════════════════════════════════════════════════════╣
║ Symbol: XAUUSD                                    ║
║ Current Spread: $4.40 (44 pips) ← TOO HIGH        ║
║ Max Allowed: $3.00 (30 pips)                      ║
║ Time: 20:01:05 IST                                ║
║                                                   ║
║ Action:                                           ║
║ ✓ New entries BLOCKED                             ║
║ ✓ Grid additions BLOCKED                          ║
║ ✓ Existing positions: Protected (unchanged)       ║
║                                                   ║
║ Resolution: Wait for spread to normalize          ║
║ Monitor: Every tick                               ║
║ Status: ⚠️ SPREAD BLOCK ACTIVE                    ║
╚════════════════════════════════════════════════════╝
```

## Telegram Output
```text
⚠️ XAUUSD SPREAD ALERT — TRADING BLOCKED

Symbol: XAUUSD
Time: 20:01:05 IST

Spread Status:
• Current Spread: $4.40 (44 pips)
• Maximum Allowed: $3.00 (30 pips)
• Excess: +$1.40 above limit

Action:
✓ New entries blocked
✓ Grid expansion blocked
✓ Existing positions: active (unaffected)

Monitoring every tick for normalization.
Alert will update when spread normalizes.
```

## Voice Alert
"Warning. XAUUSD spread too high at four dollars forty. Trading blocked until spread normalizes."

---

# E023 — SPREAD NORMALIZED (TRADING RESUMED)

## Event Classification
| Field | Value |
|-------|-------|
| Canonical Event ID | EVENT-023 (Spread Normalized — Trading Resumed) |
| XAUUSD Narrative ID | E023 |
| Direction | RESUME (block lifted, normal operation restored) |
| Owner Module | SpreadMonitor |
| Alert Template | T-E5-004 (Spread normalized) |

## Trigger Condition
After a spread block (EVENT-022), the current spread falls back below MaxSpread on at least 3 consecutive ticks. The 3-tick confirmation prevents false resume signals on momentary spread dips during continued spike.

## Worked Example — XAUUSD

**Continuing from E022:**
```
Spread block started at 20:01:05 IST
Spread peaked at $5.20 (20:03 IST)
Spread begins declining as liquidity returns:
  20:08:00 — spread $3.80 (still above $3.00)
  20:09:15 — spread $2.90 ← BELOW MAX (tick 1)
  20:09:16 — spread $2.75 (tick 2)
  20:09:17 — spread $2.65 (tick 3) ← 3 consecutive ticks confirmed
  Resume condition met.
```

## Step-by-Step Processing

### Step 1: Spread Normalization Check
```mql5
// Every tick during spread block:
if(SpreadBlockActive) {
    double currentSpread = Ask - Bid;
    if(currentSpread <= maxSpreadPrice) {
        normalTickCount++;
    } else {
        normalTickCount = 0; // Reset counter if spread spikes again
    }
    if(normalTickCount >= 3) {
        SpreadMonitor.LiftSpreadBlock();
    }
}
```

### Step 2: Lift Block
```
GlobalVariableSet("SK_SpreadBlock", 0);
SpreadBlockActive = false;
EntryEngine.SetSpreadBlocked(false);
normalTickCount = 0;
```

### Step 3: Re-evaluate Pending Signals
```
// After block lifted, re-check if any entry signal was pending
// Re-evaluate current SR level state
// If price is still at a valid SR level and conditions met → may generate new signal
SignalGenerator.ForceEvaluation();
```

### Step 4: Log Resume
```
Log_Add(LOG_INFO, "SPREAD NORMALIZED: Block duration=" + 
  IntegerToString(blockDurationSeconds) + "s, Resume spread=" + 
  DoubleToString(currentSpread, 2));
```

### Step 5: Dashboard Update
```
Panel P1 status → restored to normal (ARMED or ACTIVE)
Spread field → green ($2.65)
"SPREAD BLOCK" overlay removed
```

## Dashboard Output
```
╔════════════════════════════════════════════════════╗
║ ✅ SPREAD NORMALIZED - TRADING RESUMED             ║
╠════════════════════════════════════════════════════╣
║ Symbol: XAUUSD                                    ║
║ Current Spread: $2.65 (26.5 pips) ✓              ║
║ Max Allowed: $3.00 (30 pips)                      ║
║ Block Duration: 8 min 12 sec                      ║
║                                                   ║
║ Action:                                           ║
║ ✓ Entry engine UNBLOCKED                         ║
║ ✓ Grid expansion UNBLOCKED                        ║
║ ✓ Signal evaluation RESUMED                       ║
║                                                   ║
║ Status: ✅ NORMAL OPERATION                        ║
╚════════════════════════════════════════════════════╝
```

## Telegram Output
```text
✅ XAUUSD SPREAD NORMALIZED — TRADING RESUMED

Symbol: XAUUSD
Time: 20:09:17 IST

Spread Recovery:
• Previous spike: $4.40 (max reached: $5.20)
• Current spread: $2.65 ✓
• Maximum allowed: $3.00 ✓
• Block duration: 8 minutes 12 seconds

System Status:
✓ Entry engine: ACTIVE
✓ Grid operations: ACTIVE
✓ Signal evaluation: RUNNING
✓ Normal operation: RESTORED
```

## Voice Alert
"XAUUSD spread normalized at two dollars sixty-five. Trading resumed."

---

# E024 — BUY STOP TREE PLACED (PENDING ORDER TREE — BREAKOUT)

## Event Classification
| Field | Value |
|-------|-------|
| Canonical Event ID | EVENT-024 (Buy Stop Tree Placed) |
| XAUUSD Narrative ID | E024 |
| Direction | BUY (pending — activates on breakout above support zone) |
| Owner Module | PendingOrderManager (COMPONENT-P001 — Buy Stop Tree) |
| Alert Template | T-P001 (Buy Stop Tree placed) |
| Component Reference | COMPONENT-P001 (defined in Part 03A Gap Closure) |

## Trigger Condition
The user or Auto Mode engine decides to place a Buy Stop tree when gold price approaches the support level FROM ABOVE and the EA expects a breakout **downward** is possible, or alternatively when price is breaking ABOVE resistance and the EA wants to ride the breakout momentum with staggered Buy Stop orders above the breakout level.

**Primary XAUUSD use case for Buy Stop tree:**
After resistance at 4880 is broken decisively (price closes above 4910 = 4880 + $30), the momentum system places a Buy Stop tree to capture the continuation breakout move upward.

## Worked Example — XAUUSD

**Scenario: Resistance Breakout — Price closes above 4910.00**
```
Resistance level: 4880.00
Breakout threshold: 4880.00 + $30.00 = 4910.00
Current close: H1 candle closes at 4913.50
Breakout confirmed: YES (close above 4910.00)

Buy Stop Tree — COMPONENT-P001 activates:
EnableBuyStopTree = true
BuyStopTreeStart = 4913.50 + $5.00 buffer = 4918.50 (first order above current)
BuyStopTreeSpacing = $10.00 (same as GridSpacing)
BuyStopTreeLevels = 8 (same as MaxGridLevels, but can be configured separately)
BuyStopTreeLotSize = 0.05 per level (FixedLotSize)
BuyStopTreeTP = $10.00 per order above each entry
BuyStopTreeExpiry = TimeAdd(current_time, 24×3600) (orders expire if not triggered in 24h)
```

**Buy Stop Tree Order Placement:**
```
Order 1 (L1): BUY STOP at 4918.50 — TP: 4928.50 — Lot: 0.05
Order 2 (L2): BUY STOP at 4928.50 — TP: 4938.50 — Lot: 0.05
Order 3 (L3): BUY STOP at 4938.50 — TP: 4948.50 — Lot: 0.05
Order 4 (L4): BUY STOP at 4948.50 — TP: 4958.50 — Lot: 0.05
Order 5 (L5): BUY STOP at 4958.50 — TP: 4968.50 — Lot: 0.05
Order 6 (L6): BUY STOP at 4968.50 — TP: 4978.50 — Lot: 0.05
Order 7 (L7): BUY STOP at 4978.50 — TP: 4988.50 — Lot: 0.05
Order 8 (L8): BUY STOP at 4988.50 — TP: 4998.50 — Lot: 0.05

Total orders placed: 8
Total pending lot exposure: 0.40 lot (if all 8 triggered)
Max potential position if all triggered: 40 oz
Expiry: 24 hours from placement time
```

**Margin Check Before Placement:**
```
Current balance: $10,000.00
Margin required for 0.40 lot XAUUSD at 200:1 leverage:
  Margin per 0.01 lot = 4913.50 / 200 × 0.01 = $2.457 per micro-lot
  Margin for 0.05 lot = $12.28 per level
  Total margin for all 8 levels if all triggered = $12.28 × 8 = $98.24
  Available margin (assuming no other positions) = ~$9,900 (free margin)
  Margin check: PASS ✓
```

**Component P001 State after placement:**
```
COMPONENT-P001 status: ACTIVE
Orders placed: 8
First trigger level: 4918.50
All orders tagged: BUYSTOP_TREE_[1-8]_XAU_BREAK_4880
Monitoring: Every tick checks if any order has been filled
Dashboard: Buy Stop Tree indicator shows 8 pending levels
```

## Dashboard Output
```
╔════════════════════════════════════════════════════╗
║ BUY STOP TREE PLACED - XAUUSD                     ║
╠════════════════════════════════════════════════════╣
║ Trigger: Resistance 4880 Breakout ✓               ║
║ Breakout Close: 4913.50                           ║
║ Tree Start: 4918.50                               ║
║ Tree Spacing: $10.00                              ║
║ Levels Placed: 8                                  ║
║                                                   ║
║ Buy Stop Orders:                                  ║
║ L1: 4918.50 → TP: 4928.50 (0.05 lot)            ║
║ L2: 4928.50 → TP: 4938.50 (0.05 lot)            ║
║ L3: 4938.50 → TP: 4948.50 (0.05 lot)            ║
║ L4: 4948.50 → TP: 4958.50 (0.05 lot)            ║
║ L5–L8: continuing at $10 intervals               ║
║                                                   ║
║ Expiry: 24 hours                                  ║
║ Total Pending: 0.40 lot if all triggered          ║
║ Status: PENDING ⏳                                 ║
╚════════════════════════════════════════════════════╝
```

## Telegram Output
```text
📈 XAUUSD BUY STOP TREE PLACED

Trigger: Resistance 4880.00 Breakout Confirmed
Breakout Close: 4913.50

Buy Stop Tree (8 Levels):
• L1: BUY STOP 4918.50 → TP 4928.50
• L2: BUY STOP 4928.50 → TP 4938.50
• L3: BUY STOP 4938.50 → TP 4948.50
• L4: BUY STOP 4948.50 → TP 4958.50
• L5: BUY STOP 4958.50 → TP 4968.50
• L6: BUY STOP 4968.50 → TP 4978.50
• L7: BUY STOP 4978.50 → TP 4988.50
• L8: BUY STOP 4988.50 → TP 4998.50

Config:
• Lot per level: 0.05
• Expiry: 24 hours
• Total max exposure: 0.40 lot

Use /canceltree to cancel all pending buy stops.
```

## Voice Alert
"XAUUSD buy stop tree placed. Eight levels set above four nine one eight. Resistance breakout mode active."

---

# E025 — SELL STOP TREE PLACED (PENDING ORDER TREE — BREAKDOWN)

## Event Classification
| Field | Value |
|-------|-------|
| Canonical Event ID | EVENT-025 (Sell Stop Tree Placed) |
| XAUUSD Narrative ID | E025 |
| Direction | SELL (pending — activates on breakdown below support zone) |
| Owner Module | PendingOrderManager (COMPONENT-P002 — Sell Stop Tree) |
| Alert Template | T-P002 (Sell Stop Tree placed) |
| Component Reference | COMPONENT-P002 (defined in Part 03A Gap Closure) |

## Trigger Condition
Support at 4750.00 is decisively broken (price closes below 4750 − $30 = 4720.00). The EA or user places a Sell Stop tree to capture the continuation breakdown move downward, staggering Sell Stop orders below the confirmed breakdown level.

## Worked Example — XAUUSD

**Scenario: Support Breakdown — Price closes below 4720.00**
```
Support level: 4750.00
Breakdown threshold: 4750.00 − $30.00 = 4720.00
Current close: H1 candle closes at 4716.80
Breakdown confirmed: YES (close below 4720.00)

Sell Stop Tree — COMPONENT-P002 activates:
EnableSellStopTree = true
SellStopTreeStart = 4716.80 − $5.00 buffer = 4711.80 (first order below current)
SellStopTreeSpacing = $10.00
SellStopTreeLevels = 8
SellStopTreeLotSize = 0.05 per level
SellStopTreeTP = $10.00 per order below each entry
SellStopTreeExpiry = 24 hours
```

**Sell Stop Tree Order Placement:**
```
Order 1 (L1): SELL STOP at 4711.80 — TP: 4701.80 — Lot: 0.05
Order 2 (L2): SELL STOP at 4701.80 — TP: 4691.80 — Lot: 0.05
Order 3 (L3): SELL STOP at 4691.80 — TP: 4681.80 — Lot: 0.05
Order 4 (L4): SELL STOP at 4681.80 — TP: 4671.80 — Lot: 0.05
Order 5 (L5): SELL STOP at 4671.80 — TP: 4661.80 — Lot: 0.05
Order 6 (L6): SELL STOP at 4661.80 — TP: 4651.80 — Lot: 0.05
Order 7 (L7): SELL STOP at 4651.80 — TP: 4641.80 — Lot: 0.05
Order 8 (L8): SELL STOP at 4641.80 — TP: 4631.80 — Lot: 0.05

Total orders placed: 8
Total pending lot exposure: 0.40 lot if all triggered
Expiry: 24 hours
```

**Key Difference from Buy Stop Tree:**
```
Buy Stop tree = breakout upward (price moves up through stops)
Sell Stop tree = breakdown downward (price moves down through stops)
Both trees use identical spacing and sizing logic — only direction differs.
Both trees are cancelled immediately if:
  (a) DailyLossLimit is hit (E021)
  (b) Spread block is active (E022)
  (c) User sends /canceltree command via Telegram
  (d) Expiry time reached without full trigger
```

**Partial Trigger Scenario:**
```
If price falls to 4711.80 → L1 triggered (SELL 0.05 at 4711.80)
If price falls to 4701.80 → L2 triggered (SELL 0.05 at 4701.80)
If price then reverses back above 4701.80:
  L3–L8 remain pending (not cancelled just because reversal occurred)
  They continue waiting for up to the 24-hour expiry
  Each L3–L8 fills only if price falls again to its trigger price
```

**Commission Consideration:**
```
Total commission if all 8 levels triggered:
  8 × 0.05 lot × $3.50 × 2 sides = $2.80 total commission
Total gross profit if all 8 hit TP:
  8 × $10.00 price × 5 oz = $400.00
Total net profit: $400.00 − $2.80 = $397.20 (if ALL 8 trigger and close at TP)
Realistic scenario: 3–4 levels trigger in a typical breakdown move
Net realistic profit: ~$140–$200
```

## Dashboard Output
```
╔════════════════════════════════════════════════════╗
║ SELL STOP TREE PLACED - XAUUSD                    ║
╠════════════════════════════════════════════════════╣
║ Trigger: Support 4750 Breakdown ✓                 ║
║ Breakdown Close: 4716.80                          ║
║ Tree Start: 4711.80                               ║
║ Tree Spacing: $10.00                              ║
║ Levels Placed: 8                                  ║
║                                                   ║
║ Sell Stop Orders:                                 ║
║ L1: 4711.80 → TP: 4701.80 (0.05 lot)            ║
║ L2: 4701.80 → TP: 4691.80 (0.05 lot)            ║
║ L3: 4691.80 → TP: 4681.80 (0.05 lot)            ║
║ L4: 4681.80 → TP: 4671.80 (0.05 lot)            ║
║ L5–L8: continuing at $10 intervals               ║
║                                                   ║
║ Expiry: 24 hours                                  ║
║ Total Pending: 0.40 lot if all triggered          ║
║ Status: PENDING ⏳                                 ║
╚════════════════════════════════════════════════════╝
```

## Telegram Output
```text
📉 XAUUSD SELL STOP TREE PLACED

Trigger: Support 4750.00 Breakdown Confirmed
Breakdown Close: 4716.80

Sell Stop Tree (8 Levels):
• L1: SELL STOP 4711.80 → TP 4701.80
• L2: SELL STOP 4701.80 → TP 4691.80
• L3: SELL STOP 4691.80 → TP 4681.80
• L4: SELL STOP 4681.80 → TP 4671.80
• L5: SELL STOP 4671.80 → TP 4661.80
• L6: SELL STOP 4661.80 → TP 4651.80
• L7: SELL STOP 4651.80 → TP 4641.80
• L8: SELL STOP 4641.80 → TP 4631.80

Config:
• Lot per level: 0.05
• Expiry: 24 hours
• Max exposure if all triggered: 0.40 lot

Use /canceltree to cancel all pending sell stops.
```

## Voice Alert
"XAUUSD sell stop tree placed. Eight levels set below four seven one one. Support breakdown mode active."

---

## Part 5D Completion Notes

This document completes the XAUUSD walkthrough for Events E021 through E025:

| Event | Canonical ID | Category | Content |
|-------|-------------|----------|---------|
| E021 | EVENT-021 | SAFETY | Daily Loss Limit Reached → Circuit Breaker + Entry Block |
| E022 | EVENT-022 | SAFETY | Unusual Spread Detected → Trading Blocked |
| E023 | EVENT-023 | RESUME | Spread Normalized → Normal Operation Restored |
| E024 | EVENT-024 | PENDING | Buy Stop Tree Placed (COMPONENT-P001 — Breakout momentum) |
| E025 | EVENT-025 | PENDING | Sell Stop Tree Placed (COMPONENT-P002 — Breakdown momentum) |

**Complete XAUUSD Event Coverage Summary (Parts 5A through 5D):**

| Part | Events | Coverage |
|------|--------|----------|
| 5A | E002–E008 | BUY entry → Grid L1 active → TP → Breakeven → Hedge |
| 5B | E009–E015 | Shadow Hedge → Micro Recovery → Equity protection → No-Loss booking |
| 5C | E016–E020 | SELL entry → SELL Grid L2 → SELL TP cascade → SELL Breakeven |
| 5D | E021–E025 | Daily loss limit → Spread block/resume → Stop trees placed |

**Remaining canonical events:** EVENT-026 (Circuit Breaker Emergency Stop) and EVENT-027 (Semi-Auto Confirmation Required) are **complete** in project file SK_EA_PART03B_EVENTS_026_027.md.

**EVENT-001 (Support Touch with Bounce) canonical walkthrough** is complete in PART-FOUNDATION-01-Merged.

The event walkthrough series is now **complete** across all 27 canonical events (E001 + E002–E025 in XAUUSD + E026–E027 in standard format).

---

*Document: SK_EA_PART5D_EVENTS_E021_E025_XAUUSD.md*  
*Version: 1.0 FORENSIC-GRADE | Date: April 18, 2026*  
*Status: Zero Placeholders | Coding-Ready | Standalone*
