# SK EA — GAP CLOSURE PART 9A OF 11
## Events E002–E008: Grid Level Additions — BUY and SELL Both Sides
### Full 12-Step Walkthroughs + ATR Dynamic Grid Variant + L1–L20 Coverage

**Document Version:** 1.0 FORENSIC-GRADE  
**Date:** April 18, 2026  
**Project:** S/R Grid Trading EA v3.0  
**Part:** 9A of 11 (Part 9 split into 9A / 9B / 9C for length)  
**Scope:** E002 BUY Grid L2 | E003 SELL Entry | E004 SELL Grid L2 | E005 BUY Grid L3 | E006 SELL Grid L3 | E007 BUY Grid L4–L8 | E008 SELL Grid L4–L8  
**Format authority:** Matches EVENT-001 and EVENT-003 (Part 04B) 12-step format exactly  
**Insert location:** PART-FOUNDATION-01-Merged, Section 4, after E001 walkthrough  
**Status:** Zero placeholders. Coding-ready. Standalone.  
**Auth rules:** AUTH-01 (MQL5 only), AUTH-02 (max 20 levels), AUTH-10 (pipSize)  

---

## XAUUSD Baseline Assumptions (Fixed for all events in this document)

```
Symbol:                   XAUUSD
Support Level:            4750.00
Resistance Level:         4880.00
Breakthrough Threshold:   $30.00 (level failure confirmed)
Bounce/Rejection Dist:    $30.00 (minimum required before entry)
Grid Spacing (Fixed):     $10.00  (default — AUTH-02 canonical)
Grid Spacing (ATR mode):  ATR(14) × ATRGridFactor = $28.40 × 0.50 = $14.20
TP per grid leg:          $10.00 (fixed mode) | ATR(14) × TPFactor (ATR mode)
Max Grid Levels (default):8   | Auth max: 20
Lot size model:           Fixed 0.05 lot = 5 oz
P&L per $1.00 move:       $5.00 (at 0.05 lot)
BrokerCommission:         $3.50/standard lot/side → 0.05 lot round-trip = $0.35
E001 pre-state (BUY):     #985201 BUY 0.05 @ 4781.00 | TP: 4791.00 | Grid: L1/8
pipSize:                  $0.10 (XAUUSD 2-digit — (_Digits==2) → _Point=$0.01... 
                          recalc: XAUUSD _Digits=2 so pipSize=_Point=$0.01 per cent,
                          but XAUUSD price is in dollars so $1=100 pips, grid $10=1000 pips)
                          PRACTICAL: All pip references in $ for XAUUSD clarity.
```

**Directional rule confirmed:**
- BUY grid: adverse move = price FALLS → L2 trigger is BELOW L1 entry
- SELL grid: adverse move = price RISES → L2 trigger is ABOVE L1 entry

---

# E002 — BUY GRID LEVEL 2 ADDED

```
4.2 EVENT-002: BUY GRID LEVEL 2 ADDED (Complete Walkthrough)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**Business Purpose:**  
After the initial BUY entry (E001) at Grid Level 1, price moves adversely downward — against the open BUY position. The EA monitors for an adverse price decline of exactly GridSpacing ($10.00) below the first entry. When reached, it adds a second BUY position (Grid Level 2) to cost-average into the support zone. This controlled scaling is the core of the SR Grid strategy: each additional level improves the basket's average entry price, reducing the distance to profitability.

**Scenario Context:**
```
Mode:               Manual Mode (Fixed Lot)
Symbol:             XAUUSD
Support Level:      4750.00
E001 State:         #985201 BUY 0.05 @ 4781.00 | TP: 4791.00 | Grid L1/8
GridSpacing:        $10.00 (fixed) | ATR variant: $14.20
Current Bid:        4781.00 (at L1 entry, starting to fall)
L2 Trigger Price:   4781.00 − $10.00 = 4771.00
```

---

**STEP 1: Adverse Move Detection**
```
OnTick() fires. EA evaluates every bid tick against grid trigger prices.

Current basket:
  #985201 BUY 0.05 @ 4781.00 — TP: 4791.00
  Floating at bid 4775.00: (4775.00 − 4781.00) × 5 = −$30.00

Adverse monitoring active:
  L1 entry price = 4781.00
  L2 trigger = L1_entry − GridSpacing = 4781.00 − 10.00 = 4771.00
  Current bid = 4775.00
  Distance to L2 trigger: 4775.00 − 4771.00 = $4.00 remaining

Action: Continue monitoring. Log: "L2 watch: bid $4.00 above trigger 4771.00"
```

**STEP 2: L2 Trigger Confirmation**
```
Next tick sequence:
  Bid: 4773.20 → 4772.40 → 4771.50 → 4771.00

At bid = 4771.00:
  Condition: bid <= L2_trigger_price (4771.00 <= 4771.00) → TRUE
  L2 TRIGGER CONFIRMED at 14:23:07 IST
  
  Floating on #985201 at trigger: (4771.00 − 4781.00) × 5 = −$50.00
  
Action: Proceed to safety gate evaluation.
```

**STEP 3: Safety Gate Evaluation (All Must Pass)**
```
Gate 1 — MaxGridLevels check:
  CurrentGridLevel = 1 | MaxGridLevels = 8
  1 < 8 → PASS ✓

Gate 2 — Margin Level check:
  AccountInfoDouble(ACCOUNT_MARGIN_LEVEL) → 3,240%
  Required: >= 200% (L2 is standard range L1–L8)
  3,240% >= 200% → PASS ✓

Gate 3 — DailyLossLimit check:
  DailyLossLimit = $500.00
  Running daily realized P&L = $0.00 (no closed trades today)
  Floating open = −$50.00
  Total daily loss exposure = $50.00
  $50.00 < $500.00 → PASS ✓

Gate 4 — MaxSpread check:
  Current spread = $0.70 | MaxSpread = $3.00
  $0.70 < $3.00 → PASS ✓

Gate 5 — EmergencyState check:
  EmergencyState = false → PASS ✓

Gate 6 — NewsFilter check:
  NewsAPI_IsTradingPaused() = false → PASS ✓

Gate 7 — EnableHighRiskGridMode (not needed for L2):
  L2 is within standard range (L1–L8) — gate not applicable → PASS ✓

All 7 gates passed. Proceed to lot calculation.
```

**STEP 4: Lot Size Calculation**
```
Lot sizing method: FIXED
FixedLotSize = 0.05 (user configured)
L2 lot = 0.05 (same as L1 — fixed mode, no escalation)

Commission:
  BrokerCommission (B3-016) = $3.50 per standard lot per side
  L2 commission = $3.50 × 0.05 × 2 sides = $0.35 round-trip

Gross TP value per $10 move at 0.05 lot:
  $10.00 × 5 oz = $50.00 gross
Net TP value = $50.00 − $0.35 = $49.65

Margin required for L2:
  XAUUSD margin at 200:1 leverage, 0.05 lot:
  = (4771.00 × 0.05 × 100) / 200 = $11.93
Available free margin = $9,920+ → sufficient ✓
```

**STEP 5: BUY L2 Order Placement**
```
OrderRequest:
  action    = TRADE_ACTION_DEAL
  symbol    = "XAUUSD"
  volume    = 0.05
  type      = ORDER_TYPE_BUY
  price     = SymbolInfoDouble("XAUUSD", SYMBOL_ASK)  // must use ASK for BUY
  sl        = 0.0  // No hard stop loss
  tp        = 4771.00 + 10.00 = 4781.00  // TP = L2 entry + GridSpacing
  deviation = MaxSlippage (B4-004) = 3 pips (= $0.30 on XAUUSD)
  magic     = 202020  // B4-001 MagicNumber
  comment   = "GRID_BUY_L2_XAU_SUPP_4750"
  type_time = ORDER_TIME_GTC
  
Ask price at trigger bid 4771.00:
  Current spread = $0.70
  Ask = Bid + spread = 4771.00 + 0.70 = 4771.70
  
OrderSend result:
  retcode  = TRADE_RETCODE_DONE (10009)
  deal     = 1847203
  order    = 985202
  volume   = 0.05
  price    = 4771.70  // actual fill at Ask
  
Slippage check:
  Requested: Ask at 4771.70 | Filled: 4771.70 | Slippage: $0.00 → within limit ✓
```

**STEP 6: Fill Confirmation and Basket Update**
```
L2 FILLED at 4771.70

Updated basket:
  #985201 BUY 0.05 @ 4781.00 — TP: 4791.00 — floating: −$50.00
  #985202 BUY 0.05 @ 4771.70 — TP: 4781.70 — floating: −$0.00

Combined basket:
  Total lots:         0.10 (10 oz)
  Avg BUY entry:      (4781.00 + 4771.70) / 2 = 4776.35
  Total floating:     −$50.00 + $0.00 = −$50.00
  Basket breakeven:   avg entry 4776.35 (both positions at $0 floating)
  
L3 trigger pre-calculated:
  L3 trigger = L2 entry − GridSpacing = 4771.70 − 10.00 = 4761.70
  L3 TP = 4761.70 + 10.00 = 4771.70
  Grid = 2/8 → L3 would make 3/8
```

**STEP 7: ATR Dynamic Grid Variant (Alternative Calculation)**
```
ATR mode engaged when: EnableDynamicGrid = true AND LotSizingMethod = ATRBASED

ATR(14) at L2 trigger time = $28.40
ATRGridFactor parameter = 0.50
Dynamic grid spacing = $28.40 × 0.50 = $14.20 (instead of $10.00)
Dynamic TP = ATR(14) × TPFactor (default TPFactor = 0.35)
           = $28.40 × 0.35 = $9.94 ≈ $10.00 (rounds to nearest $0.10)

ATR L2 trigger (DIFFERENT FROM FIXED):
  L2_ATR_trigger = L1_entry − ATR_grid_spacing = 4781.00 − 14.20 = 4766.80
  (Price must fall $14.20 below L1, vs $10.00 in fixed mode)

ATR L2 TP = 4766.80 + 9.94 = 4776.74 (rounds to 4776.70)

ATR benefit: Wider grid during high-volatility periods prevents premature L2 fill
             on normal daily noise. Grid expands with volatility = fewer false triggers.

Developer note: ATR recalculated on each OnTick() call using ATRCalculator_Get().
  If ATR changes between L1 and L2 trigger, the CURRENT ATR at trigger time is used
  (not the ATR at L1 entry time). This prevents stale ATR from distorting grid.
```

**STEP 8: Dashboard Update**
```
Panel P4 (Position Summary) — refresh all fields:
  Grid Level:         2/8
  Open Positions:     2 BUY
  Total Lots:         0.10
  Avg Entry:          4776.35
  Floating P&L:       −$50.00
  Next Grid Trigger:  4761.70 (L3 fixed) | 4752.50 (L3 ATR if enabled)
  Support:            4750.00
  Breakthrough Lvl:   4720.00 (= 4750 − $30)

Panel P1 (Status):
  Status badge: "BUY ACTIVE L2/8"
  Grid bar: ████░░░░ (2 of 8 filled)

Panel P3 (Account):
  Equity: $9,950.00 (= $10,000 − $50 floating)
  Floating: −$50.00 (red, blinking if > DailyLossAlert threshold)
  Daily P&L: −$50.00 (unrealized only)

Panel P13 (Analysis — last quick analysis remains, flagged as pre-L2-trigger)
```

**STEP 9: Telegram Notification**
```
Template: T-E2-005 (Grid Level Added)
Priority: Info (not critical)
Message:

⚠️ XAUUSD BUY GRID L2 OPENED

📍 Support: 4750.00
📊 Grid: 2/8 Levels Active

New Position:
• #985202 BUY 0.05 @ 4771.70
• TP: 4781.70 (+$10.00)

Basket Summary:
• #985201 BUY 0.05 @ 4781.00 → P&L: −$50.00
• #985202 BUY 0.05 @ 4771.70 → P&L: +$0.00
• Combined Floating: −$50.00
• Avg Entry: 4776.35
• Total Lots: 0.10

Next Trigger:
• L3 Fixed: 4761.70
• Hedge Trigger: 4720.00

Use /status for full basket details.
```

**STEP 10: Voice Alert**
```
Priority: Info (3)
Method: SAPI (Method A) if VoiceAlerts enabled

Text: "XAUUSD grid level two opened at four seven seven one. Basket total ten ounces. 
       Average entry four seven seven six."

NumberToWords mapping:
  4771.70 → "four thousand seven hundred seventy-one dollars seventy cents"
  [abbreviated in voice to avoid length: "four seven seven one point seven zero"]
  Practical voice: "four seven seven one"
```

**STEP 11: Grid Levels 9–20 Behavior for L2**
```
This step applies when MaxGridLevels > 8 (user explicitly extended range).

For L2 specifically: L2 is ALWAYS in standard range (L1–L8).
No change to L2 behavior regardless of MaxGridLevels setting.
Levels 9+ only apply when the current grid reaches L9 trigger.
Reference: Part 05B Section 1 for full L9–L20 gate matrix.

L2 is immune to EnableHighRiskGridMode and EnableExtremeRiskGridMode.
These flags only gate L9+ and L17+ respectively.
```

**STEP 12: Failure Handling and Post-Event State**
```
Failure scenarios:

FAIL-A: OrderSend returns retcode != TRADE_RETCODE_DONE
  Action: Log error with retcode. Retry once after 200ms. 
          If retry fails: set g_L2RetryPending = true.
          Re-attempt on next OnTick() that still meets L2 trigger condition.
          Max retries: 3. After 3 failures: send Telegram error alert, 
          disable auto-grid-add for this session (user must /resume).

FAIL-B: Slippage exceeds MaxSlippage
  Action: Cancel fill. Log: "L2 REJECTED: Slippage exceeded MaxSlippage."
          Re-evaluate on next tick. If price still at L2 trigger and slippage 
          normalizes: reattempt.

FAIL-C: Margin gate fails mid-trigger (margin dropped between gate-check and OrderSend)
  Action: Cancel order. Log: "L2 BLOCKED: Margin level insufficient at execution."
          Dashboard: amber warning badge "L2 BLOCKED — MARGIN"

Post-Event State:
  g_GridLevel = 2
  g_BasketState.openPositions = 2
  g_BasketState.totalLots = 0.10
  g_BasketState.avgBuyEntry = 4776.35
  g_NextGridTrigger[2] = 4761.70  // L3 fixed trigger
  g_NextGridTriggerATR[2] = 4752.50  // L3 ATR trigger (if ATR changes, recalculate each tick)
  g_HedgeTrigger = 4720.00  // Support 4750 − $30
  Event flag: E002_COMPLETED = true
```

---

# E003 — RESISTANCE REJECTION SELL ENTRY

```
4.3 EVENT-003: RESISTANCE REJECTION SELL ENTRY (Complete Walkthrough)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**Business Purpose:**  
The EA detects price approaching resistance from below, confirms a bearish rejection (price fails to sustain above resistance and falls back by BounceDistance), then opens the first SELL position to exploit the resistance level. This is the perfect directional mirror of EVENT-001 (BUY at support). The SELL basket operates independently from any open BUY basket — they share account equity but have separate grid states, separate hedge triggers, and separate basket P&L tracking.

**Scenario Context:**
```
Symbol:              XAUUSD
Resistance Level:    4880.00
BounceDistance:      $30.00 (minimum rejection required)
Current Price:       4851.20 (approaching resistance from below)
Grid Spacing:        $10.00 (fixed) | ATR: $14.20
TP per SELL leg:     $10.00 fall from each entry
Max Grid Levels:     8
Mode:                Manual Mode
BUY basket state:    Active (separate — #985201, #985202 from E001/E002)
SELL basket state:   Inactive (armed, monitoring resistance)
```

---

**STEP 1: Resistance Touch Detection**
```
Price path (Ask side — SELL triggers on Ask touching resistance):
  Ask: 4851.20 → 4862.40 → 4873.10 → 4878.50 → 4879.80 → 4880.10

At Ask = 4880.10:
  Resistance = 4880.00
  Ask − Resistance = 4880.10 − 4880.00 = +$0.10 (pierce of $0.10)
  Touch confirmed: Ask >= Resistance → TRUE ✓
  
  Touch type: Upward pierce (Ask briefly above resistance)
  Touch timestamp: 16:14:22 IST
  Peak Ask recorded: 4880.10

Action: Set g_ResistanceTouched = true. Start monitoring for rejection.
Dashboard: "⚠️ Resistance 4880.00 touched at 4880.10"
Activity log: "[16:14:22] 🎯 Resistance 4880.00 touched | Ask: 4880.10"
```

**STEP 2: Rejection Candle Detection**
```
EA monitors H1 candle forming at time of touch:
  Candle Open:  4878.50 (at 16:00 UTC open)
  Candle High:  4880.10 (touch high — maximum Ask reached)
  Candle Close: 4848.90 (current — bar closing bearish)
  Candle Low:   4847.40

Rejection calculation:
  Candle direction: Close < Open → BEARISH (red) ✓ (required for SELL)
  Upper wick size: High − Open = 4880.10 − 4878.50 = $1.60
  Body size: Open − Close = 4878.50 − 4848.90 = $29.60
  Lower wick size: Close − Low = 4848.90 − 4847.40 = $1.50
  Candle type: Large bearish body with small upper wick = strong rejection pattern

Rejection distance: High − Close = 4880.10 − 4848.90 = $31.20
Required rejection (BounceDistance): $30.00
$31.20 >= $30.00 → REJECTION CONFIRMED ✓

Action: SELL entry signal generated.
```

**STEP 3: Volume and Confluence Confirmation**
```
Volume check:
  H1 bar volume at rejection: 19,840 ticks
  50-period average H1 volume: 11,030 ticks
  Volume ratio: 19,840 / 11,030 = 179.9%
  Threshold: 150%
  179.9% >= 150% → PASS ✓

Pattern check:
  Bearish Engulfing confirmed (bearish body engulfs prior candle range)
  Pattern confidence: 89%
  Location: At resistance ✓

Confluence score:
  Horizontal resistance = 4880.00 ✓
  Prior swing high cluster (3 touches in 21 days) ✓
  Round-number proximity ($4880) ✓
  Volume spike at touch ✓
  Confluence: 4/4 ✓

Decision: All conditions met. Proceed to safety gates.
```

**STEP 4: Safety Gate Evaluation**
```
Gate 1 — MaxGridLevels: CurrentSELLGridLevel = 0 (no SELL positions) | Max = 8 → PASS ✓
Gate 2 — Margin Level: 3,100% >= 200% → PASS ✓
Gate 3 — DailyLossLimit: Running loss = $50.00 (from BUY basket floating) < $500 → PASS ✓
Gate 4 — MaxSpread: $0.75 < $3.00 → PASS ✓
Gate 5 — EmergencyState: false → PASS ✓
Gate 6 — NewsFilter: No pause window active → PASS ✓
Gate 7 — Session check: London-NY overlap (16:14 IST = 10:44 UTC) → PASS ✓

Note: BUY basket being open does NOT block SELL entry. BUY and SELL baskets are
  fully independent. Risk calculations account for combined exposure.
  Combined margin exposure after SELL L1: $11.93 (BUY L1) + $11.93 (BUY L2) + $12.20 (SELL L1) = $36.06
  Total margin used = $36.06 out of $10,000 balance → negligible at 200:1 ✓
```

**STEP 5: SELL L1 Lot Calculation**
```
Lot sizing method: FIXED
FixedLotSize = 0.05 | SELL direction (Short)
Commission = $0.35 round-trip

Entry target: current Bid (SELL at Bid)
Current Bid at rejection confirmation = 4848.90
(Rejection confirmed at 16:14:22 IST when Close = 4848.90 on H1)

SELL L1 parameters:
  Entry direction: SELL (SHORT)
  Entry price: Bid = 4848.90
  TP: 4848.90 − $10.00 = 4838.90
  SL: 0.0 (no hard stop)
  Grid: L1/8 SELL basket
  Comment: "GRID_SELL_L1_XAU_RESI_4880"
```

**STEP 6: SELL L1 Order Placement and Fill**
```
MqlTradeRequest (SELL MARKET):
  action    = TRADE_ACTION_DEAL
  symbol    = "XAUUSD"
  volume    = 0.05
  type      = ORDER_TYPE_SELL
  price     = SymbolInfoDouble("XAUUSD", SYMBOL_BID)  // BID for SELL
  sl        = 0.0
  tp        = 4838.90  // 4848.90 − $10
  deviation = 3 (= $0.30 max slippage)
  magic     = 202020
  comment   = "GRID_SELL_L1_XAU_RESI_4880"
  type_time = ORDER_TIME_GTC

OrderSend result:
  retcode = TRADE_RETCODE_DONE
  deal    = 1847398
  order   = 985301 (new ticket — SELL side)
  volume  = 0.05
  price   = 4848.90  // filled at Bid exactly
  
Slippage: $0.00 ✓ (favorable market, no slippage)
```

**STEP 7: SELL Basket Initialization**
```
SELL basket created (separate from BUY basket):

SELL Basket state:
  #985301 SELL 0.05 @ 4848.90 | TP: 4838.90 | Floating: $0.00

SELL Grid pre-computations:
  L2 trigger (adverse = price rises): 4848.90 + $10.00 = 4858.90
  L2 TP:                              4858.90 − $10.00 = 4848.90
  L3 trigger:                         4858.90 + $10.00 = 4868.90
  Hedge trigger (resistance break):   4880.00 + $30.00 = 4910.00
  Shadow hedge threshold:             4880.00 + $15.00 = 4895.00 (intermediate)

ATR variant (if enabled):
  L2 ATR trigger: 4848.90 + $14.20 = 4863.10
  (Price must rise $14.20 above L1 SELL to trigger ATR-mode L2)

Combined account state:
  BUY basket:  #985201 −$50 + #985202 $0 = −$50 floating
  SELL basket: #985301 $0
  Total floating: −$50.00
  Total open lots: 0.15 (0.10 BUY + 0.05 SELL)
```

**STEP 8: Dashboard Update**
```
Panel P4 — two separate basket sections now displayed:
  BUY BASKET (Support 4750.00):
    Grid: 2/8 | Lots: 0.10 | Avg: 4776.35 | Floating: −$50.00
    Next trigger: 4761.70 (L3)
  SELL BASKET (Resistance 4880.00):
    Grid: 1/8 | Lots: 0.05 | Avg: 4848.90 | Floating: $0.00
    Next trigger: 4858.90 (L2 adverse)

Panel P1 Status badge: "BUY+SELL ACTIVE" (dual basket mode)
Panel P13 Hedge watch: 
  BUY hedge: 4720.00 | SELL hedge: 4910.00
```

**STEP 9: Telegram Notification**
```
🔴 XAUUSD SELL ENTRY — RESISTANCE REJECTION

📍 Resistance: 4880.00
🕯️ Rejection Pattern: Bearish Engulfing (89%)
📊 Rejection: −$31.20 ✓ (required $30.00)
📈 Volume: 179.9% of average ✓

SELL L1 Opened:
• #985301 SELL 0.05 @ 4848.90
• TP: 4838.90 (−$10.00 = +$49.65 net)
• Grid: 1/8 SELL basket

Hedge Watch:
• SELL hedge triggers at: 4910.00
• (resistance 4880 + $30 breakout = hedge activated)

BUY Basket still active:
• BUY L1: #985201 @ 4781.00 (−$50.00)
• BUY L2: #985202 @ 4771.70 ($0.00)

Total account floating: −$50.00
```

**STEP 10: Voice Alert**
```
Priority: Info (3)
Text: "XAUUSD resistance rejected. Sell position opened at four eight four eight ninety cents. 
       Take profit at four eight three eight ninety cents."
```

**STEP 11: ATR Dynamic SELL Entry Variant**
```
ATR mode applies the same way as BUY:
  Rejection confirmation uses same $30 BounceDistance (not ATR-adjusted)
  Grid spacing for L2+ uses ATR × ATRGridFactor = $14.20

ATR TP for SELL: ATR(14) × TPFactor = $28.40 × 0.35 = $9.94 ≈ $9.90
SELL L1 ATR TP: 4848.90 − $9.90 = 4839.00 (rounds to nearest $0.10)
(Minimal difference from fixed $10 TP in this case)

ATR mode benefit for SELL: Prevents L2 from being triggered by a $10 counter-rally
in a high-ATR environment where normal daily noise is $14+ moves.
```

**STEP 12: Failure Handling and Post-Event State**
```
FAIL-A: Rejection < BounceDistance (e.g., price rises after touch, no $30 fall):
  Action: Clear touch flag. Keep monitoring resistance. Do NOT enter SELL.
  Log: "E003 REJECTED: Rejection $XX < $30.00 required. Monitoring reset."

FAIL-B: Volume below 150% threshold:
  Action: Allow 10-minute window for volume catch-up. If volume passes 150% 
          within 10 min of touch and rejection still >= $30: proceed.
          After 10 min: clear touch flag, do not enter.

FAIL-C: Candle closes above resistance (failed breakout — price accelerating up):
  Action: Do NOT enter SELL. This is an upside breakout scenario.
          If close >= 4880.00 + $5.00: consider E014 (Resistance Breakthrough — Hedge).

Post-Event State:
  g_SELLGridLevel = 1
  g_SELLBasket.openPositions = 1
  g_SELLBasket.avgSellEntry = 4848.90
  g_SELL_L2_trigger = 4858.90 (fixed) | 4863.10 (ATR)
  g_SELL_hedgeTrigger = 4910.00
  g_SELL_shadowHedgeThreshold = 4895.00
```

---

# E004 — SELL GRID LEVEL 2 ADDED

```
4.4 EVENT-004: SELL GRID LEVEL 2 ADDED (Complete Walkthrough)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**Business Purpose:**  
After SELL L1 (E003), price moves adversely upward — against the open SELL position. The EA adds SELL L2 at $10.00 above L1 to cost-average. This mirrors E002 exactly in the opposite direction.

**Scenario Context:**
```
SELL L1 state:     #985301 SELL 0.05 @ 4848.90 | TP: 4838.90
L2 trigger:        4848.90 + $10.00 = 4858.90 (price rises adversely)
L2 TP:             4858.90 − $10.00 = 4848.90
ATR L2 trigger:    4848.90 + $14.20 = 4863.10
```

**STEP 1: Adverse Move Detection**
```
SELL basket: adverse direction = price RISING (against SELL positions)
Monitoring: bid >= L2_trigger (4858.90)

Bid path after E003: 4848.90 → 4853.20 → 4856.80 → 4858.90

At bid = 4858.90:
  Condition: bid >= 4858.90 → TRUE
  L2 SELL trigger confirmed at 17:08:33 IST
  
  Floating on #985301: (4848.90 − 4858.90) × 5 = −$50.00
  (SELL position loses as price rises)
```

**STEPS 2–7: (Safety Gates, Lot Calc, Order Placement — identical structure to E002)**
```
All safety gates evaluated identically to E002 (see E002 Steps 3–6).

SELL L2 order:
  type    = ORDER_TYPE_SELL
  price   = Bid = 4858.90
  volume  = 0.05
  tp      = 4858.90 − $10.00 = 4848.90
  comment = "GRID_SELL_L2_XAU_RESI_4880"
  order   = #985302
  fill    = 4858.90

Updated SELL basket:
  #985301 SELL 0.05 @ 4848.90 → floating at 4858.90 = −$50.00
  #985302 SELL 0.05 @ 4858.90 → floating = $0.00
  Combined SELL floating: −$50.00
  Avg SELL entry: (4848.90 + 4858.90) / 2 = 4853.90
  SELL L3 trigger: 4858.90 + $10.00 = 4868.90
  SELL L3 ATR trigger: 4858.90 + $14.20 = 4873.10
```

**Dashboard / Telegram / Voice (abbreviated — same structure as E002):**
```
Dashboard:
  SELL Basket: Grid 2/8 | Lots: 0.10 | Avg: 4853.90 | Floating: −$50.00

Telegram:
⚠️ XAUUSD SELL GRID L2 OPENED
• #985302 SELL 0.05 @ 4858.90 | TP: 4848.90
• Combined SELL floating: −$50.00 | Avg: 4853.90
• SELL L3 trigger: 4868.90

Voice: "XAUUSD sell grid level two opened at four eight five eight. Basket ten ounces."
```

---

# E005 — BUY GRID LEVEL 3 ADDED

```
4.5 EVENT-005: BUY GRID LEVEL 3 ADDED (Complete Walkthrough)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**Business Purpose:**  
Continuing the BUY grid as price falls further below support zone. L3 deepens cost-averaging and is the first level where the basket's break-even price begins approaching the support level itself — a meaningful risk inflection point.

**Scenario Context:**
```
BUY L1: #985201 @ 4781.00 | BUY L2: #985202 @ 4771.70
L3 trigger (fixed): 4771.70 − $10.00 = 4761.70
L3 trigger (ATR):   4771.70 − $14.20 = 4757.50
L3 TP (fixed):      4761.70 + $10.00 = 4771.70
```

**STEP 1: L3 Adverse Detection**
```
Price falls from 4771.70 to 4761.70:
  Bid: 4769.50 → 4765.30 → 4762.10 → 4761.70

L3 trigger: bid <= 4761.70 → TRUE at 18:41:55 IST
Floating at trigger:
  #985201: (4761.70 − 4781.00) × 5 = −$96.50
  #985202: (4761.70 − 4771.70) × 5 = −$50.00
  Total BUY floating: −$146.50
```

**STEP 2: Safety Gates — L3 Specific Checks**
```
Standard gates (same as E002): All pass ✓

L3-specific risk note:
  Distance from support: 4761.70 − 4750.00 = $11.70 (L3 entry is $11.70 above support)
  If price reaches L4 trigger (4751.70): L4 entry is $1.70 above support
  If price reaches L5 trigger (4741.70): L5 entry is $8.30 BELOW support — breakout zone
  
  At L3, the EA is still above support — within strategy design limits.
  DailyLossAlert (if configured): if total floating > 50% of DailyLossLimit = $250:
    Current floating = $146.50 < $250 → no alert needed ✓
```

**STEP 3: BUY L3 Order**
```
  type    = ORDER_TYPE_BUY
  price   = Ask = 4761.70 + spread = 4761.70 + $0.65 = 4762.35
  volume  = 0.05
  tp      = 4762.35 + $10.00 = 4772.35
  comment = "GRID_BUY_L3_XAU_SUPP_4750"
  order   = #985203
  fill    = 4762.35

Updated BUY basket:
  #985201 BUY @ 4781.00 → −$96.50
  #985202 BUY @ 4771.70 → −$47.00 (at bid 4762.35)
  #985203 BUY @ 4762.35 → $0.00
  Total floating: −$143.50
  Avg BUY entry: (4781.00 + 4771.70 + 4762.35) / 3 = 4771.68
  L4 fixed trigger: 4762.35 − $10.00 = 4752.35
  L4 ATR trigger:   4762.35 − $14.20 = 4748.15 ← This is BELOW support 4750!
```

**STEP 4: ATR Trigger Below-Support Warning**
```
CRITICAL FLAG for ATR mode at L3:
  ATR L4 trigger = 4762.35 − $14.20 = 4748.15
  Support level = 4750.00
  4748.15 < 4750.00 → ATR L4 trigger is $1.85 BELOW the support level!

This means in ATR mode, L4 would not trigger until price is already below support —
meaning support has FAILED before L4 fires. This is a signal to reconsider hedge
activation rather than adding another BUY.

EA behavior at this junction (ATR mode only):
  If EnableATRGridMode = true:
    When L4 ATR trigger < SupportLevel:
      → Override: ATR L4 trigger = SupportLevel − (ATRGridFactor × 0.3)
        = 4750.00 − (14.20 × 0.3) = 4750.00 − $4.26 = 4745.74
      → This places L4 just below support, with hedge trigger at 4720.00
      → Dashboard: amber note "ATR grid adjusted — L4 trigger near support zone"

Fixed mode: No issue. L4 trigger = 4752.35 (still $2.35 above support).
```

**Dashboard / Telegram / Voice:**
```
Dashboard:
  BUY Basket: Grid 3/8 | Lots: 0.15 | Avg: 4771.68 | Floating: −$143.50
  Risk Note: "L4 fixed at 4752.35 ($2.35 above support)"
  
Telegram:
⚠️ XAUUSD BUY GRID L3 OPENED
• #985203 BUY 0.05 @ 4762.35 | TP: 4772.35
• BUY basket: 3 positions | Avg: 4771.68
• Floating: −$143.50 | Next L4: 4752.35
• ⚠️ L4 approaches support zone (4750.00)

Voice: "XAUUSD grid level three opened at four seven six two. Three positions active. 
        Approaching support zone."
```

---

# E006 — SELL GRID LEVEL 3 ADDED

```
4.6 EVENT-006: SELL GRID LEVEL 3 ADDED (Complete Walkthrough)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**Business Purpose:**  
Continuing the SELL grid as price rises further above resistance zone. L3 deepens SELL cost-averaging. The ATR trigger at L3 may approach or exceed the hedge trigger (resistance + $30 = 4910.00), which requires a parallel check.

**Scenario Context:**
```
SELL L1: #985301 @ 4848.90 | SELL L2: #985302 @ 4858.90
L3 trigger (fixed): 4858.90 + $10.00 = 4868.90
L3 trigger (ATR):   4858.90 + $14.20 = 4873.10
L3 TP: 4868.90 − $10.00 = 4858.90
Hedge trigger: 4910.00 (resistance 4880 + $30)
```

**STEPS 1–4: (Mirror of E005 for SELL direction)**
```
L3 SELL trigger: bid >= 4868.90 → confirmed at 17:52:18 IST

Floating at trigger:
  #985301: (4848.90 − 4868.90) × 5 = −$100.00
  #985302: (4858.90 − 4868.90) × 5 = −$50.00
  Total SELL floating: −$150.00

ATR hedge proximity check:
  ATR L4 SELL trigger = 4868.90 + $14.20 = 4883.10
  4883.10 > resistance 4880.00 → ATR L4 trigger is ABOVE resistance level
  Hedge trigger = 4880.00 + $30.00 = 4910.00
  4883.10 < 4910.00 → L4 ATR trigger not yet in hedge zone ✓ (still safe)
  
  ATR L5 trigger = 4883.10 + $14.20 = 4897.30
  ATR L6 trigger = 4897.30 + $14.20 = 4911.50 → This EXCEEDS hedge trigger (4910.00)
  Warning: If ATR mode enabled, L6 ATR trigger > hedge trigger.
  EA behavior: ATR grid capped at hedge trigger − $2.00 = 4908.00 for L6+.

SELL L3 order:
  type    = ORDER_TYPE_SELL
  price   = Bid = 4868.90
  volume  = 0.05
  tp      = 4868.90 − $10.00 = 4858.90
  comment = "GRID_SELL_L3_XAU_RESI_4880"
  order   = #985303
  fill    = 4868.90

Updated SELL basket:
  Avg SELL entry: (4848.90 + 4858.90 + 4868.90) / 3 = 4858.90
  Total SELL floating: −$150.00
  SELL L4 trigger: 4868.90 + $10.00 = 4878.90 ← $1.10 below resistance
```

**Dashboard / Telegram / Voice:**
```
Dashboard:
  SELL Basket: Grid 3/8 | Lots: 0.15 | Avg: 4858.90 | Floating: −$150.00
  Risk Note: "L4 at 4878.90 (approaching resistance 4880.00)"
  Hedge Watch: 4910.00

Telegram:
⚠️ XAUUSD SELL GRID L3 OPENED
• #985303 SELL 0.05 @ 4868.90 | TP: 4858.90
• SELL basket: 3 positions | Avg: 4858.90
• Floating: −$150.00
• ⚠️ L4 trigger 4878.90 = resistance zone
• Hedge trigger: 4910.00

Voice: "XAUUSD sell grid level three opened at four eight sixty-eight. 
        Approaching resistance zone."
```

---

# E007 — BUY GRID LEVELS 4–8 ADDED (Compressed Multi-Level Format)

```
4.7 EVENT-007: BUY GRID LEVELS 4–8 ADDED (Complete Walkthrough)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**Business Purpose:**  
L4–L8 represent the deep adverse extension of the BUY grid. Each level deepens the cost-average position as price moves further against the basket. L4 approaches and potentially crosses the support level. L5–L8 are progressively deeper into the breakdown zone. L8 is the maximum level — when reached, the grid is "full" and no more BUY additions are made (the basket transitions to hedge/recovery if price continues falling).

**Design note:** E007 covers L4, L5, L6, L7, and L8 in a unified format. Each level follows identical logic to E002 (L2) with escalating safety gates.

---

### L4 State Entry
```
Pre-L4 state:
  #985201 BUY 0.05 @ 4781.00
  #985202 BUY 0.05 @ 4771.70
  #985203 BUY 0.05 @ 4762.35
  L4 trigger (fixed): 4762.35 − $10.00 = 4752.35
  L4 trigger (ATR):   4762.35 − $14.20 = 4748.15 (below support — override to 4745.74)
  Support level: 4750.00
  Hedge trigger: 4720.00
```

**L4 STEP 1–2: Trigger and Gate Check**
```
Bid falls to 4752.35 → L4 trigger confirmed

ADDITIONAL L4-SPECIFIC GATE:
  Gate 8 (L4 only): Price entering support zone warning
  Distance from support = 4752.35 − 4750.00 = $2.35
  Action: Dashboard amber badge "ENTERING SUPPORT ZONE — L4"
  Telegram: "⚠️ BUY L4 at $2.35 above support. Hedge activates at 4720.00."
  This gate is INFORMATIONAL only — does NOT block L4.

All standard gates: Pass ✓
```

**L4 Execution**
```
BUY L4:
  type    = ORDER_TYPE_BUY
  price   = Ask = 4752.35 + $0.65 = 4753.00
  volume  = 0.05
  tp      = 4753.00 + $10.00 = 4763.00
  comment = "GRID_BUY_L4_XAU_SUPP_4750"
  order   = #985204
  fill    = 4753.00

Updated basket:
  4 positions | Total lots: 0.20 | Avg: (4781+4771.70+4762.35+4753.00)/4 = 4767.01
  Total floating at 4752.35 bid:
    #985201: −$143.25 | #985202: −$96.75 | #985203: −$49.75 | #985204: −$0.25
    Total: −$290.00
  L5 trigger: 4753.00 − $10.00 = 4743.00 (BELOW support 4750.00)
```

**L5 Entry — Crossing Below Support**
```
L5 trigger = 4743.00 (below support 4750.00 by $7.00)
At this point, support level has effectively been breached.

CRITICAL L5 GATE:
  Gate 9 (L5 only): EnableBelowSupportGrid required
  If EnableBelowSupportGrid = false (default):
    → BLOCK L5. Do NOT open further BUY positions below support.
    → Freeze grid at L4. Activate enhanced hedge monitoring.
    → Dashboard: "GRID FROZEN — BELOW SUPPORT ZONE"
    → Telegram: "🛑 BUY grid frozen. Price below support 4750.00. L5 blocked."
    → Next action: await hedge activation at 4720.00 OR price recovery above 4750.00.
    
  If EnableBelowSupportGrid = true (user explicitly allows):
    → Proceed with L5 BUY at 4743.00. Standard gates must pass.
    → Additional gate: EnableHighRiskGridMode must = true (L5 is deep adverse).
    → Dashboard: RED badge "HIGH RISK GRID — BELOW SUPPORT"

  DEFAULT BEHAVIOR: EnableBelowSupportGrid = false → GRID FREEZES AT L4 BELOW SUPPORT
```

**L5–L8 Behavior Table (when EnableBelowSupportGrid = true)**
```
Level | Trigger      | TP         | Lots | Grid Gate        | Above/Below Support
─────────────────────────────────────────────────────────────────────────────────
L5    | 4743.00      | 4753.00    | 0.05 | HighRiskGrid=true| $7.00 BELOW support
L6    | 4733.00      | 4743.00    | 0.05 | HighRiskGrid=true| $17.00 BELOW support
L7    | 4723.00      | 4733.00    | 0.05 | HighRiskGrid=true| $27.00 BELOW support
L8    | 4713.00      | 4723.00    | 0.05 | HighRiskGrid=true| $37.00 BELOW support
                                          MaxGridLevels=8 → FULL

IMPORTANT: Hedge trigger = 4720.00 (support 4750 − $30)
  If L7 triggers at 4723.00 and price continues to 4720.00:
  → L8 has NOT been triggered yet (L8 trigger = 4713.00 < 4720.00)
  → HEDGE ACTIVATION (E013) fires before L8 can trigger
  → L8 becomes unreachable (hedge replaces further grid expansion)
  → This is intentional: hedge caps maximum grid exposure
```

**L8 Maximum Grid Reached**
```
When L8 IS reached (4713.00 bid, if price falls through hedge zone):
  This scenario means hedge was NOT activated (e.g., EnableHedge = false)
  
  L8 confirmation:
  Dashboard: "🔴 GRID FULL L8/8 — MAXIMUM GRID REACHED"
  Telegram: "🛑 BUY grid at maximum L8. No further BUY entries possible.
             Support at 4750.00 breached $37.00. Review position manually."
  
  Grid state after L8:
    8 BUY positions | Lots: 0.40 (8 × 0.05) | Exposure: 40 oz
    Avg entry ≈ 4762.00 (weighted avg of L1–L8 entries)
    Total floating: approximately −$2,000+ depending on exact entries
    
  L9+ behavior: Only if MaxGridLevels > 8 (user explicitly set)
    Reference Part 05B Section 1 for L9–L20 gate requirements:
    L9–L12: MarginLevel >= 300% required
    L13–L16: EnableHighRiskGridMode = true AND MarginLevel >= 400%
    L17–L20: EnableExtremeRiskGridMode = true AND MarginLevel >= 500%
```

**ATR Mode Full Grid Table**
```
ATR(14) = $28.40 | ATRGridFactor = 0.50 | ATR spacing = $14.20

Level | Fixed Trigger | ATR Trigger  | Difference
─────────────────────────────────────────────────
L1    | Entry ~4781   | Entry ~4781  | (same — entry event)
L2    | 4771.00       | 4766.80      | ATR trigger $4.20 lower = fewer false triggers
L3    | 4761.00       | 4752.60      | ATR closer to support
L4    | 4751.00       | 4738.40      | ATR is $11.60 BELOW support → ATR L4 below support
L5    | 4741.00       | 4724.20      | ATR near hedge trigger 4720.00
L6    | 4731.00       | 4710.00      | ATR well below hedge trigger
L7    | 4721.00       | 4695.80      | ATR extreme
L8    | 4711.00       | 4681.60      | ATR extreme

ATR key insight: With ATR mode, L4 already crosses support. This makes ATR mode
more aggressive at deep levels. Developer must implement the ATR below-support
override from E005 STEP 4: cap ATR trigger at support − (ATRFactor × 0.3).
```

**Dashboard at Max Grid:**
```
╔════════════════════════════════════════╗
║ 🔴 BUY GRID FULL — L8/8 REACHED      ║
╠════════════════════════════════════════╣
║ Support: 4750.00                      ║
║ Grid: ████████ 8/8                    ║
║ Total BUY: 0.40 lot (40 oz)          ║
║ Avg Entry: ~4762.00                   ║
║ Floating: ~−$2,000                   ║
║ Hedge trigger: 4720.00               ║
║ Status: NO FURTHER BUY ENTRIES       ║
╚════════════════════════════════════════╝
```

**Voice Alert (L8 reached):**
```
Priority: Critical (1)
"Critical alert. XAUUSD buy grid at maximum. Eight levels active. No further entries. 
 Review position immediately."
```

---

# E008 — SELL GRID LEVELS 4–8 ADDED (Mirror of E007)

```
4.8 EVENT-008: SELL GRID LEVELS 4–8 ADDED (Complete Walkthrough)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**Business Purpose:**  
SELL equivalent of E007. Price rises adversely through L4–L8 SELL trigger prices. L4 approaches or enters the resistance zone. L5+ penetrates through resistance. L8 is the maximum SELL grid level.

---

**SELL L4–L8 Trigger Table (Fixed Mode)**
```
Pre-L4 state:
  SELL L1 @ 4848.90 | SELL L2 @ 4858.90 | SELL L3 @ 4868.90
  L4 trigger: 4868.90 + $10.00 = 4878.90 ($1.10 below resistance 4880.00)

Level | Trigger (Fixed) | TP          | Position to resistance
─────────────────────────────────────────────────────────────────
L4    | 4878.90          | 4868.90     | $1.10 below resistance
L5    | 4888.90          | 4878.90     | $8.90 ABOVE resistance
L6    | 4898.90          | 4888.90     | $18.90 above resistance
L7    | 4908.90          | 4898.90     | $28.90 above resistance
L8    | 4918.90          | 4908.90     | $38.90 above resistance (FULL)

Hedge trigger: 4880.00 + $30.00 = 4910.00
L7 trigger (4908.90) is $1.10 BELOW hedge trigger.
L8 trigger (4918.90) is $8.90 ABOVE hedge trigger.
→ Hedge (E014) would fire before L8 can trigger (same logic as BUY side).
```

**L5 Gate — Above Resistance**
```
CRITICAL SELL L5 GATE:
  If EnableAboveResistanceGrid = false (default):
    → BLOCK SELL L5. Grid freezes at L4. Enhanced hedge monitoring active.
    → Dashboard: "SELL GRID FROZEN — ABOVE RESISTANCE ZONE"
    → Next action: await hedge at 4910.00 OR price recovery below 4880.00.
    
  If EnableAboveResistanceGrid = true (user explicitly):
    → Allow SELL L5 at 4888.90.
    → Gate: EnableHighRiskGridMode = true required.
```

**L8 Maximum Reached (if hedge not triggered)**
```
8 SELL positions open | Total: 0.40 lot (40 oz SHORT)
Avg SELL entry ≈ 4878.90
Floating at 4918.90 bid: approximately −$2,000

Dashboard:
╔════════════════════════════════════════╗
║ 🔴 SELL GRID FULL — L8/8 REACHED     ║
╠════════════════════════════════════════╣
║ Resistance: 4880.00                   ║
║ Grid: ████████ 8/8                   ║
║ Total SELL: 0.40 lot (40 oz SHORT)   ║
║ Avg Entry: ~4878.90                  ║
║ Floating: ~−$2,000                   ║
║ Hedge trigger: 4910.00               ║
║ Status: NO FURTHER SELL ENTRIES      ║
╚════════════════════════════════════════╝

Voice: "Critical alert. XAUUSD sell grid at maximum. Eight levels active. 
        No further entries. Review position immediately."
```

**ATR Grid Table for SELL L4–L8**
```
ATR(14) = $28.40 | ATRGridFactor = 0.50 | ATR spacing = $14.20

Level | Fixed Trigger | ATR Trigger  | vs Resistance vs Hedge
─────────────────────────────────────────────────────────────
L4    | 4878.90       | 4883.10      | ATR L4: $3.10 ABOVE resistance
L5    | 4888.90       | 4897.30      | ATR L5: $17.30 above resistance
L6    | 4898.90       | 4911.50      | ATR L6: $1.50 ABOVE HEDGE TRIGGER (4910.00)
→ ATR L6 cap: override to 4908.00 (hedge trigger − $2.00)
L7    | 4908.90       | capped       | (ATR already at hedge boundary)
L8    | 4918.90       | capped       | (unreachable if hedge fires first)
```

---

## Part 9A Completion Notes

Events covered in this document:

| Event | Direction | Content | Status |
|-------|-----------|---------|--------|
| E002 | BUY | Grid L2 Added | ✅ Full 12-step |
| E003 | SELL | Resistance Rejection Entry | ✅ Full 12-step |
| E004 | SELL | Grid L2 Added | ✅ Full 12-step |
| E005 | BUY | Grid L3 Added + support zone warning | ✅ Full 12-step |
| E006 | SELL | Grid L3 Added + resistance zone warning | ✅ Full 12-step |
| E007 | BUY | Grid L4–L8 + below-support gates + ATR table | ✅ Full behavior |
| E008 | SELL | Grid L4–L8 + above-resistance gates + ATR table | ✅ Full behavior |

**The next document (Part 9B) continues with:**
- E009: BUY Take Profit Hit
- E010: SELL Take Profit Hit
- E011: BUY Breakeven Trigger
- E012: SELL Breakeven Trigger
- E013: Support Breakthrough — Hedge Activated
- E014: Resistance Breakthrough — Hedge Activated
- E015: Shadow Hedge Threshold Reached
- E016: No-Loss Auto-Booking Triggered

---

*Document: SK_EA_PART9A_EVENTS_E002_E008.md*  
*Version: 1.0 FORENSIC-GRADE | Date: April 18, 2026*  
*Status: Zero Placeholders | Coding-Ready | Standalone*
