# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 11)
## Files read 100%: SK_EA_MASTER_FORENSIC_COMPLETION_REPORT.md (823L), SK_EA_COMPLETE_GAP_CLOSURE_CODING_BASELINE.md (241L), SK_EA_PRECODING_AUDIT_CLAUDE_CODE_MANIFEST.md (606L), SK_EA_PART02A_CORRECTIONS_ACCURACY_AUDIT.md (454L), SK_EA_PART02A_PARAMETER_COMPLETIONS.md (746L)

---

# SECTION A — MASTER FORENSIC REPORT (April 16, 2026) — UNIQUE CAPTURES

## A.1 Scope: 65 Total Issues (58 prior + 7 NEW)

| Category | Count | Details |
|---|---|---|
| Critical bugs (ERR-001–009) | 9 | All confirmed by direct grep |
| Major defects (ERR-010–022) | 13 | Verified against merged files |
| Parameter gaps (G01–G06, G13) | 38 params across 7 gaps | All confirmed absent |
| Event/Component gaps (G07–G12) | 6 | Including P003/P004 collision |
| Module/Section gaps (G14–G21) | 8 | Roadmap, QA, Deployment absent |
| Adaptive/ML gaps (G22–G23) | 2 | G3.04–G3.06 absent |
| Moderate/Minor (ERR-023–035) | 13 | Some cosmetic |
| NEW findings (NEW-01–07) | 7 | Not in any prior report |
| **TOTAL** | **65** | |

## A.2 7 New Findings (Not in Any Prior Report) — CRITICAL

### NEW-01 — COMPONENT-P003/P004 Naming Collision (CRITICAL BLOCKER)
Gap Closure Baseline instructed inserting Buy/Sell Limit Trees as COMPONENT-P003/P004.
Direct grep confirmation: COMPONENT-P003 (line 428) = "Pending Order Monitoring System" — ALREADY EXISTS.
COMPONENT-P004 (line 501) = "Dashboard Integration for Pending Orders" — ALREADY EXISTS.
**Resolution:** Renumber existing P003→P005, P004→P006. New trees: P007=Buy Limit, P008=Sell Limit.

### NEW-02 — Breakeven Formula Conflict (MAJOR)
Merged-04 line ~1246 formula and Gap Closure ERR-004 fix are two different algorithms. Cannot apply both.
**Resolution:** Gap Closure directional fix is authoritative. Remove Merged-04 conflicting formula.
Merged-04 formula can be retained ONLY for trailing breakeven context (post partial-close), not initial trigger.

### NEW-03 — Sharpe Ratio Wiring (MEDIUM)
Re-Analysis Report said Sharpe absent. Merged-04 line 9899 has: `sharpeRatio = (stdDev > 0) ? (avgReturn/stdDev) × MathSqrt(252) : 0`
Gap is WIRING not existence. `weekSharpe` field in AdaptiveReview struct never populated.
**Fix:** Add ONE line: `adaptiveReview.weekSharpe = Perf_GetSharpeRatio();` at end of G3.01 review.

### NEW-04 — MinTouchesRequired vs MinTouchCount Naming Split (MAJOR)
G.13 Merged-04 uses `MinTouchesRequired`. Gap Closure proposes `MinTouchCount` as B2-017.
**Canonical:** `MinTouchesRequired`. Grep-replace `MinTouchCount` everywhere.

### NEW-05 — ATRPeriod Declared Twice in G.13 (COMPILE ERROR)
Category 5 (Lot Sizing) and Category 7 (Indicator Integration) both have `input int ATRPeriod = 14`.
**Fix:** Keep ONE in Category 5. DELETE from Category 7.

### NEW-06 — EnableDynamicTP Declared Twice in G.13 (COMPILE ERROR)
Category 4 and Category 7 both declare `input bool EnableDynamicTP`.
**Fix:** Keep Category 4 declaration. DELETE from Category 7.

### NEW-07 — BreakthroughThreshold vs HedgeBreakthroughThreshold (MAJOR)
Both names appear in G.13 Category 6 targeting same hedge trigger distance.
**Canonical:** `HedgeBreakthroughThreshold`. Remove bare `BreakthroughThreshold`.

## A.3 8 Blockers (Must Clear Before Any MQL5 Coding)

| Blocker | Issue | Fix Document |
|---|---|---|
| BLOCKER-01 | 38 missing B-series parameters | Part 02A parameter completions |
| BLOCKER-02 | 87 uppercase placeholders in Part 07A | ERR-001 mapping table in Gap Closure Baseline |
| BLOCKER-03 | P003/P004 naming collision (NEW-01) | Part 03A assigns P007/P008 |
| BLOCKER-04 | 3 duplicate inputs (ATRPeriod, EnableDynamicTP, HedgeBreakthroughThreshold) | Part 8 conflict register |
| BLOCKER-05 | B3-004 double-label bug | Part 02A B3 section |
| BLOCKER-06 | BrokerCommission absent from P&L formulas | B3-006 cascade update |
| BLOCKER-07 | All MQL4 syntax not replaced | ERR-009 table |
| BLOCKER-08 | Breakeven formula conflict (NEW-02) | Part 8 R5-003/R5-004 |

## A.4 Coding Readiness Progression

| Stage | Readiness |
|---|---|
| Current merged files (no action) | ~42% |
| After Gap Closure Baseline applied | ~78% |
| After Priority 1+2 actions complete | ~91% |
| Full production (all 65 issues closed) | 100% |

## A.5 Grid Levels 9–20 Behavior Table (NEW — from Forensic Report G21)

| Level Range | Permission Gate | Lot Rule | Breakeven | Hedge Sensitivity | Default |
|---|---|---|---|---|---|
| 1–8 | Always allowed | Normal | Standard | Standard | Enabled |
| 9–12 | Margin >300% AND no safety blocks | +10% per level | Tighter | Elevated | Enabled |
| 13–16 | HighRiskMode=true AND no active hedge recovery | +15% per level | Aggressive | High | Disabled |
| 17–20 | Explicit opt-in + warning + dashboard critical state | +20% per level | Maximum | Critical | Disabled |

## A.6 Adaptive Learning Full Status (G22)

| Sub-Item | Completeness | Missing |
|---|---|---|
| G3.01 Performance-Based Adjustment | ~95% | Sharpe calc wiring to struct |
| G3.02 Win/Loss Streak Detection | ~90% | Breakeven exit edge case; persistence |
| G3.03 Equity Curve Analysis | ~90% | R-squared smoothness; erratic threshold |
| G3.04 Safeguard Override System | 0% | Complete spec needed (Part 05A has it) |
| G3.05 Adaptive Reset Mechanism | 0% | Complete spec needed |
| G3.06 Learning Data Persistence | 0% | `adaptive_state.json` spec needed |

### adaptive_state.json fields (G3.06):
```
pair, currentLotMultiplier, currentGridBase, currentTakeProfit,
currentConfidenceThreshold, lastReviewTime, stateMachineState,
snapshotPreviousValues, observationEndTime, lastAdjustmentReason,
sharpe30Trade, currentWinStreak, currentLossStreak
```

---

# SECTION B — GAP CLOSURE BASELINE — UNIQUE CODE CAPTURES

## B.1 Complete ERR-002 MQL5 OrderSend Template (Authoritative)
```mql5
MqlTradeRequest request = {};
MqlTradeResult  result  = {};
request.action    = TRADE_ACTION_DEAL;
request.symbol    = _Symbol;
request.volume    = Lots;
request.type      = ORDER_TYPE_BUY;
request.price     = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
request.sl        = 0.0;  // EA-managed, no hard SL
request.tp        = entryPrice + TakeProfit * _Point * 10;
request.deviation = MaxSlippage;
request.magic     = MagicNumber;
request.comment   = "GRIDBUYL" + IntegerToString(gridLevel);
OrderSend(request, result);
if(result.retcode != TRADE_RETCODE_DONE)
    Print("OrderSend failed: ", result.retcode, " ", result.comment);
```

## B.2 ERR-003 pipSize Formula (Authoritative)
```mql5
double pipSize = (_Digits == 5 || _Digits == 3) ? _Point * 10 : _Point;
double gridDistancePrice = GridSpacing * pipSize;
```

## B.3 ERR-004 Breakeven Directional Fix (Authoritative)
```mql5
bool ShouldActivateBreakeven(const GridPosition &pos) {
    double bid    = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double pipSize = (_Digits == 5 || _Digits == 3) ? _Point * 10 : _Point;
    double buffer  = BreakevenBuffer * pipSize;
    if(pos.direction == 0)  // BUY: price must RISE above entry + buffer
        return (bid >= pos.entryPrice + buffer && !pos.breakevenActive);
    else                    // SELL: price must FALL below entry - buffer
        return (bid <= pos.entryPrice - buffer && !pos.breakevenActive);
}
```

## B.4 ERR-005 Touch Zone Fix (Authoritative)
```mql5
bool isBuyTouch  = (bid <= level.price + BounceDistance * pipSize) && (bid >= level.price);
bool isSellTouch = (bid >= level.price - BounceDistance * pipSize) && (bid <= level.price);
// Minimum BounceDistance = 5 pips enforced in OnInit()
if(BounceDistance < 5) return INIT_PARAMETERS_INCORRECT;
```

## B.5 10 AUTH Rules (Authoritative)
```
AUTH-01: Platform = MT5/MQL5 ONLY
AUTH-02: Max Grid Levels = 20 (range 1-20, default 8)
AUTH-03: Dashboard Panels = 13
AUTH-04: Telegram Commands = 70
AUTH-05: Telegram Templates = 51 (E1-E7)
AUTH-06: Candlestick Patterns = 26 (11 single + 8 double + 7 triple)
AUTH-07: Fibonacci Levels = 5 (23.6, 38.2, 50.0, 61.8, 78.6)
AUTH-08: A10-002/A10-003 ML claims REMOVED from V1 scope (rule-based only)
AUTH-09: Higher version wins on same topic (Part 08A overrides Part 01)
AUTH-10: 1 pip = 10 × Point for 5-digit brokers (GridSpacing × 10 × Point)
```

---

# SECTION C — PRE-CODING AUDIT MANIFEST — UNIQUE CAPTURES

## C.1 Full Document Inventory (22 documents total)

### Group A — Foundation Files (developer holds originals)
```
PART-FOUNDATION-01_Merged_Part_1_2_3_.txt   4,348 lines, 187 KB
PART-FOUNDATION-02_Merged_Part_4_5_6_.txt   522 KB
PART-FOUNDATION-03_Merged_Part_7A_7B_.md    1.58 MB
PART-FOUNDATION-04_Merged_Part_8A_8B_.md    442 KB
```

### Group B — Gap Closure Parts (22 spec documents)
```
PART 1:  SK_EA_PART04A_SECTION7_CODE_FIXES.md          46,899 bytes — Auth rules, ERR-001–031
PART 2:  SK_EA_PART02A_PARAMETER_COMPLETIONS.md        46,476 bytes — All 38 missing parameters
         SK_EA_PART02A_CORRECTIONS_ACCURACY_AUDIT.md   24,166 bytes — Parameter corrections
PART 3:  SK_EA_PART04A (Section 7 Bot Indexing)        embedded — 8 registries (7.1–7.8)
PART 4:  SK_EA_PART03A_COMPONENTS_A3031_A3032.md       31,489 bytes — P007/P008, A3-031, A3-032
         SK_EA_PART03B_EVENTS_026_027.md               36,129 bytes — E026, E027 full walkthroughs
PART 5:  SK_EA_INFRASTRUCTURE_PACK_PART5.md            39,039 bytes — Calendar + Export + WebSocket
PART 6:  SK_EA_PART05A_ADAPTIVE_G304_G306_SAFEGUARDS   30,720 bytes — G3.04–G3.06 + safeguards
         SK_EA_PART05B_GRID_9_20_ATR_DYNAMIC.md        27,113 bytes — L9–L20 + ATR dynamic grid
PART 7:  SK_EA_PART06A_ACCEPTANCE_GATE_ROADMAP.md      35,723 bytes — 12-week roadmap + gates
         SK_EA_PART06B_QA_DEPLOYMENT_HANDOFF.md        26,535 bytes — QA + Deployment
PART 8:  SK_EA_GAP_CLOSURE_PART8_CONFLICT_REGISTER.md 23,248 bytes — 75 conflicts resolved
PART 9A: SK_EA_PART9A_EVENTS_E002_E008.md              42,802 bytes — Grid level additions
PART 9B: SK_EA_PART9B_EVENTS_E009_E016.md              36,496 bytes — TP, Breakeven, Hedge
PART 9C: SK_EA_PART9C_EVENTS_E017_E025.md              51,779 bytes — Force Close to Trees
PART 10: SK_EA_PART10_ML_MODELS.md                     25,556 bytes — ML-01 through ML-07
PART 11: SK_EA_PART11_AI_ENGINE.md                     32,206 bytes — Phase F + External API
SUPP:    SK_EA_TEMPLATE_10_2_AND_VOICE_ALERT.md        26,164 bytes — Template 10.2, Voice F2
CORR:    SK_EA_PART02B_CORRECTED_AI_ML_ARCHITECTURE.md 45,533 bytes — Corrected AI/ML dual-brain
```

### Group C — SUPERSEDED (Do NOT Use for Coding)
```
❌ SK_EA_PART5A_XAUUSD.md — wrong event format, superseded by Part 9A
❌ SK_EA_PART5B_XAUUSD.md — wrong event format, superseded by Part 9B
❌ SK_EA_PART02B_ADVANCED_AI_ML_SYSTEM.md — superseded by CORRECTED version
❌ SK_EA_GAP_CLOSURE_STRATEGY_PART1-4 — planning docs, superseded
```

## C.2 Final Verdict (May 05, 2026)
```
DOCUMENTATION: 58/65 original gaps FULLY DOCUMENTED
               4 new gaps discovered and documented
               7 items PENDING DEVELOPER EXECUTION (not doc gaps)
TOTAL DOCUMENTS: 22
TOTAL EVENTS: 27 (E001–E027)
TOTAL PARAMETERS: 103+ (B1–B7 complete)
TOTAL COMPONENTS: 8 (P001–P008)
BLOCKING: EXEC-01 through EXEC-14 must run (~2-4 hours grep-replace work)
```

## C.3 4 New Gaps Discovered in Audit (GAP-NEW-A through D)

### GAP-NEW-A — BrokerCommission Parameter ID Inconsistency
Event walkthroughs in Parts 9A/9B/9C reference "B3-016 BrokerCommission" but Part 02A defines it as B3-006.
**Canonical:** B3-006 (Part 02A is authoritative). ID error in event walkthroughs — code uses variable NAME not ID.

### GAP-NEW-B — B2-006 Canonical Name Conflict
Part 02A: "ScanTimeframeM15". Part 06A gates use: "ScanM15" in grep verification.
**Canonical SHORT names:** ScanM15, ScanM30, ScanH1, ScanH4, ScanD1 (matches acceptance gate greps).

### GAP-NEW-C — B6 External AI API Parameters Not in Formal Registry
```
B6-001: EnableExternalAI        bool    false
B6-002: AIProviderPrimary       int     1       (1=Claude, 2=GPT-4o, 3=Gemini, 4=Ollama)
B6-003: AIProviderSecondary     int     4       (Fallback; default: Ollama local)
B6-004: AnthropicAPIKey         string  ""      (encrypted)
B6-005: OpenAIAPIKey            string  ""      (encrypted)
B6-006: GeminiAPIKey            string  ""      (encrypted)
B6-007: OllamaEndpoint          string  "http://localhost:11434/api/chat"
B6-008: OllamaModel             string  "llama3.3"
B6-009: MaxAPICallsPerDay       int     20      (hard cap)
B6-010: MaxAPIBudgetUSD_Daily   double  2.00    (hard cap $)
B6-011: APICallCooldownMinutes  int     15      (min between calls same symbol)
B6-012: OnlyCallOnHighConf      bool    true    (only when BaseConfidence >= 70)
B6-013: AIModelName             string  "claude-sonnet-4-6"
SECURITY: B6-004/005/006 NEVER in logs/Telegram/exports
INSERT: G.13 Category 17 (after B5 notification parameters)
```

### GAP-NEW-D — ML Engine Parameters Not in Formal Registry
```
B7-001: EnableMLEngine          bool    false   (Master switch)
B7-002: EnableML01_Pattern      bool    true    (ML-01 on/off)
B7-003: EnableML02_Regime       bool    true    (ML-02 on/off)
B7-004: EnableML03_Timing       bool    true    (ML-03 on/off)
B7-005: EnableML04_LevelRel     bool    true    (ML-04 on/off)
B7-006: EnableML05_Volatility   bool    true    (ML-05 on/off)
B7-007: ML01_ModelPath          string  "models\\ml01_pattern_prob.onnx"
B7-008: ML02_ModelPath          string  "models\\ml02_regime.onnx"
B7-009: ML03_ModelPath          string  "models\\ml03_timing.onnx"
B7-010: ML04_ModelPath          string  "models\\ml04_level_reliability.onnx"
B7-011: ML05_ModelPath          string  "models\\ml05_volatility.onnx"
B7-012: ML_ScoreWeight          double  1.00    (0.0–2.0 multiplier on ML score)
B7-013: ML02_VetoEnabled        bool    true    (ML-02 can veto trades)
B7-014: ML07_VetoEnabled        bool    true    (ML-07 cross-pair veto)
B7-015: ML03_DelayEnabled       bool    true    (ML-03 can delay entries)
B7-016: ML_FallbackNeutral      bool    true    (missing model = score 0, not block)
KEY: If EnableMLEngine=false (default) → ML score = 0 for ALL models. EA works without ONNX files.
INSERT: G.13 Category 18 (after B6 AI parameters)
```

## C.4 16-Step Execution Checklist (EXEC-01 through EXEC-16)

### Compile-Error Fixes (Will Prevent Compilation)
```
EXEC-01: Rename COMPONENT-P003→P005, P004→P006 in Merged-01 (lines 428+, 501+)
         Verify: grep "COMPONENT-P003|COMPONENT-P004" → 0 results

EXEC-02: Remove duplicate ATRPeriod from Merged-04 G.13 Category 7
         Verify: grep -c "input int ATRPeriod" → exactly 1

EXEC-03: Remove duplicate EnableDynamicTP from Merged-04 G.13 Category 7
         Verify: grep -c "input bool EnableDynamicTP" → exactly 1

EXEC-04: Remove bare "BreakthroughThreshold" from G.13 Cat 6 — keep HedgeBreakthroughThreshold
         Verify: grep "BreakthroughThreshold" | grep -v "Hedge" → 0 results

EXEC-05: Replace all MQL4 syntax in all merged files:
         OP_BUY → ORDER_TYPE_BUY | OP_SELL → ORDER_TYPE_SELL
         OP_BUYSTOP → ORDER_TYPE_BUY_STOP | OP_SELLSTOP → ORDER_TYPE_SELL_STOP
         OP_BUYLIMIT → ORDER_TYPE_BUY_LIMIT | OP_SELLLIMIT → ORDER_TYPE_SELL_LIMIT
         OrderSelect( → PositionSelectByTicket(
         OrderProfit() → PositionGetDouble(POSITION_PROFIT)
         OrderLots() → PositionGetDouble(POSITION_VOLUME)
         OrderOpenPrice() → PositionGetDouble(POSITION_PRICE_OPEN)
         OrderMagicNumber() → PositionGetInteger(POSITION_MAGIC)
         ArrowColor: Blue → [REMOVE FIELD]
         Verify: grep -E "OP_BUY|OP_SELL|ArrowColor" → 0 results
```

### Runtime-Crash Fixes (Compile But Wrong Behavior)
```
EXEC-06: Fix B3-004 double-label in Merged-01; insert B3-006 BrokerCommission after B3-005
EXEC-07: Fix MaxSpread validators in Merged-04 lines 3745 + 8755: 20→50, 2→0
EXEC-08: Apply global pipSize fix — replace all "GridSpacing * _Point" with "GridSpacing * pipSize"
EXEC-09: Remove conflicting breakeven formula from Merged-04 ~line 1246; apply directional fix
EXEC-10: Wire Sharpe ratio — add: adaptiveReview.weekSharpe = Perf_GetSharpeRatio();
```

### Parameter Insertions (Undeclared Identifier Compile Errors)
```
EXEC-11: Insert all 38 missing B2/B3/B4/B5 parameters (use SHORT names: ScanM15, etc.)
EXEC-12: Insert B6 External AI parameters (B6-001 through B6-013)
EXEC-13: Insert B7 ML Engine parameters (B7-001 through B7-016)
```

### Naming / Analysis Engine
```
EXEC-14: Grep-replace MinTouchCount → MinTouchesRequired across ALL files
EXEC-15: Expand 5 ellipsis instances in Part 07A (lines 1083,1849,4131,6116) + Part 07B (26428)
         [Can defer until Week 10+ Analysis Engine coding]
EXEC-16: Replace all 87 {PLACEHOLDER} tokens in Part 07A with MQL5 identifiers
         [Can defer until Analysis Engine coding begins]
```

## C.5 14 "Do Not Do" Rules for Claude Code
```
1.  NEVER use _Point directly — always use pipSize
2.  NEVER use OP_BUY or MQL4 constants — always ORDER_TYPE_BUY etc.
3.  NEVER apply TrendBoosterMultiplier to TP or GridSpacing — LOT SIZE ONLY
4.  NEVER force-close positions in FREEZE state — only block new entries
5.  NEVER send EmailPassword or APIKeys to log/Telegram/export
6.  NEVER declare ATRPeriod or EnableDynamicTP more than once
7.  NEVER reference COMPONENT-P003/P004 as new limit trees — they are P007/P008
8.  NEVER skip the 5-second DERISK wait before evaluating FORCE conditions
9.  BUY entries always use Ask | SELL entries always use Bid
10. NEVER use MinTouchCount — always MinTouchesRequired
11. BrokerCommission = B3-006, not B3-016 (documentation error in event walkthroughs)
12. External AI API failure NEVER halts trading — score = 0, continue
13. ML model file missing NEVER halts trading — score = 0, continue
14. NEVER escalate A3-032 from DERISK to FORCE before 30-second timer elapses
```

---

# SECTION D — CORRECTIONS ACCURACY AUDIT — UNIQUE CAPTURES

## D.1 G.13 Compile Error Remediation Checklist (9 Fixes)

| Fix ID | Action | Location | Error Type |
|---|---|---|---|
| FIX-G13-01 | DELETE `input int ATRPeriod = 14` from Category 7 | G.13 Cat 7 | Duplicate (NEW-05) |
| FIX-G13-02 | DELETE `input bool EnableDynamicTP = false` from Category 7 | G.13 Cat 7 | Duplicate (NEW-06) |
| FIX-G13-03 | DELETE `input int BreakthroughThreshold = 30` from Category 6 | G.13 Cat 6 | Naming conflict (NEW-07) |
| FIX-G13-04 | DELETE `input int VolumeThresholdPct = 150` from Category 7 | G.13 Cat 7 | Duplicate diff name (ERROR-2A-06) |
| FIX-G13-05 | DELETE second `input double MicroHedgeRecoveryThreshold = 10.0` from Category 6 | G.13 Cat 6 | Duplicate same cat (ERROR-2A-07) |
| FIX-G13-06 | MOVE `EnableTrendBooster` from Category 7 → Category 3 | G.13 | Wrong category |
| FIX-G13-07 | MOVE `TrendBoosterMultiplier` from Category 7 → Category 3 | G.13 | Wrong category |
| FIX-G13-08 | RENAME B2-003 from `MinConfidence` → `MinConfidenceThreshold` | PART-01 | Name conflict (ERROR-2A-02) |
| FIX-G13-09 | GREP-REPLACE all `VolumeThresholdPct` → `VolumeThresholdPercent` everywhere | All files | Name conflict (ERROR-2A-06) |

## D.2 Additional Compile Errors Found in Audit (Not in Any Prior Report)

**ERROR-2A-06:** `VolumeThresholdPercent` (G.13 Cat 3) vs `VolumeThresholdPct` (G.13 Cat 7) — same param, two names. Compile error.
**ERROR-2A-07:** `MicroHedgeRecoveryThreshold` declared TWICE in G.13 Category 6. Compile error.

## D.3 Canonical Name Corrections Summary

| Wrong Name | Canonical Name | Location |
|---|---|---|
| MinTouchCount | MinTouchesRequired | Everywhere |
| MinConfidence | MinConfidenceThreshold | PART-01 B2-003 |
| ATRMultiplier | ATRLotMultiplier | G.13 Cat 5 |
| ScanTimeframeM15 | ScanM15 | G.13 Cat 3 |
| ScanTimeframeM30 | ScanM30 | G.13 Cat 3 |
| ScanTimeframeH1 | ScanH1 | G.13 Cat 3 |
| ScanTimeframeH4 | ScanH4 | G.13 Cat 3 |
| ScanTimeframeD1 | ScanD1 | G.13 Cat 3 |
| VolumeThresholdPct | VolumeThresholdPercent | G.13 Cat 3 |
| BreakthroughThreshold | HedgeBreakthroughThreshold | G.13 Cat 6 |
| B3-016 BrokerCommission | B3-006 BrokerCommission | All event walkthroughs |

---

# SECTION E — PARAMETER COMPLETIONS — UNIQUE CAPTURES

## E.1 Complete B3 Final Numbering (Authoritative)

| Final ID | Name | Type | Default | Range |
|---|---|---|---|---|
| B3-001 | MaxDrawdownPercent | double | 20.00 | 5.00–50.00% |
| B3-002 | MaxLotSize | double | 1.0 | 0.10–10.0 lots |
| B3-003 | DailyLossLimit | double | 500.00 | 50.0–10000.0 USD |
| B3-004 | DailyLossLimitPercentage | double | 0.00 | 0.00–10.00% |
| B3-005 | MaxSpread | int | 5 | 0–50 pips |
| B3-006 | BrokerCommission | double | 0.00 | 0.00–50.00 USD/lot RT |

## E.2 B3-004 DailyLossLimitPercentage — Dynamic Calculation Formula
```mql5
effectiveDailyLimit = (B3-004 == 0.0) ? B3-003
                    : (B3-003 == 0.0) ? (AccountBalance * B3-004 / 100.0)
                    : MathMin(B3-003, AccountBalance * B3-004 / 100.0);
```
If both non-zero: lower effective amount wins (more conservative).

## E.3 B3-006 BrokerCommission — Core Formulas
```
commissionPerTrade = BrokerCommission * LotSize
netPL = grossPL - commissionPerTrade
minimumViableTPPips = CEIL(commissionPerTrade / pipValuePerTrade) + 2
effectiveDailyLoss = (grossLoss + totalCommissionToday)
```

## E.4 B3-005 MaxSpread — SpreadCategory Enum (New)
```mql5
enum ENUM_SPREAD_CATEGORY {
    SPREAD_MAJOR  = 0,  // Default 5 pips  — EURUSD, GBPUSD, USDJPY
    SPREAD_MINOR  = 1,  // Default 10 pips — EURJPY, GBPJPY, AUDUSD
    SPREAD_EXOTIC = 2,  // Default 40 pips — USDMXN, USDZAR, USDTRY
    SPREAD_CUSTOM = 3   // User-defined 0–50 pips
};
input ENUM_SPREAD_CATEGORY SpreadCategory = SPREAD_MAJOR;
```

## E.5 LogLevel Enum (New — from B4-009)
```mql5
enum ENUM_LOG_LEVEL {
    LOG_DEBUG   = 0,  // All messages including tick-level
    LOG_INFO    = 1,  // Standard operational (DEFAULT)
    LOG_WARNING = 2,  // Warnings and errors only
    LOG_ERROR   = 3   // Errors only
};
```

## E.6 B5-014 EmailPassword Security Rules (Critical)
```
1. NEVER in any log file (mask as "****")
2. NEVER in any Telegram message or dashboard display
3. NEVER in trades.csv, config.json, stats.json, or backup files
4. Store in GlobalVariable at runtime — read once in OnInit, clear from local scope
5. Log as: Log_Add(LOG_INFO, "B5-014 EmailPassword: [MASKED]");
```

## E.7 B4-011 ExportPath — All File Types Generated
```
trades.csv            — cumulative trade log (append-only)
config.json           — exported parameter snapshot
stats.json            — performance statistics snapshot
adaptive_state.json   — adaptive learning persistence (G3.06)
news_cache.json       — economic calendar cache
srgrid_backup_*.json  — periodic backup snapshots (last 7 retained)
daily_summary_YYYYMMDD.pdf — daily performance report
```

## E.8 Volume Threshold Performance Reference (B2-014)
| Threshold | Win Rate | Trades/Month |
|---|---|---|
| 100% | 56% | ~182 |
| 125% | 61% | ~134 |
| 150% (DEFAULT) | 67% | ~98 |
| 175% | 72% | ~68 |
| 200% | 78% | ~41 |
*(Reference guidance — verify by backtesting on live data)*

---

# SECTION F — CODING SPRINT PLAN (Authoritative 10-Sprint Schedule)

| Sprint | Weeks | Content |
|---|---|---|
| 1 | 1–2 | Foundation: pipSize, B1-B7 params, MQL5 structs, OnInit validation, Logger, Magic number |
| 2 | 3–4 | Level Detection + Entry Engine (E001 end-to-end) |
| 3 | 5 | Grid Engine (L1-L8), ATR dynamic, P001/P002/P007/P008 trees, E021-E025 |
| 4 | 6 | Exit Engine: TPEngine + BreakevenEngine (directional) E009-E012 |
| 5 | 7 | Hedge: Standard + Shadow + Micro. E013-E015, E018 |
| 6 | 8 | Safety: A3-031, A3-032, E026, E027, Daily Loss Guard, Spread Monitor |
| 7 | 9 | Dashboard (13 panels) + Telegram (70 cmd + 51 templates) + WebSocket |
| 8 | 10 | Infrastructure: News Calendar, Export Engine, Adaptive Learning G3.01-G3.06 |
| 9 | 11 | Analysis Engine (after EXEC-15+16 complete — ellipsis + placeholder fix) |
| 10 | 12 | ML/AI (OPTIONAL — EA fully works without ONNX files) |

---

*Batch 11 complete. Total files fully read: 54 of 147 (5 files this batch).*
*Remaining: 93 files.*
*Next: Remaining CLAUDE AI/NEW files (16 more), GAP Closure Perplexity (25 files), MQL5 modules (9 files).*
