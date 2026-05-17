# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 16)
## Files read 100%: Perplexity GAP PART1 (733L), PART2 (989L), PART3 (607L), PART4 (680L), Part6_Infrastructure (741L)

---

# SECTION A — PERPLEXITY PART1 vs CLAUDE AI PART1 — UNIQUE DIFFERENCES

## A.1 ERR-006 Voice Alert — Different Implementation (CRITICAL CONFLICT)

Perplexity Part1 specifies SAPI via `SpeechSynthesis.dll` import:
```mql5
#import "SpeechSynthesis.dll"
    void SAPIInit(string voice, int volume, int rate);
    void SAPISpeak(string text, bool async);
    void SAPISetVolume(int volume);
    void SAPISetRate(int rate);
    void SAPIShutdown();
#import
```

Claude AI Part11 specifies SAPI via PowerShell Shell() call (no DLL needed):
`powershell -WindowStyle Hidden -Command "Add-Type -AssemblyName System.Speech; ..."`

**CONFLICT:** Two different SAPI implementations. DLL method requires SpeechSynthesis.dll to exist; PowerShell method requires shell32.dll import. Developer must choose ONE.

**Recommendation:** PowerShell method (Claude AI) is more universal — no external DLL dependency.

## A.2 NumberToWords — Different Implementation

Perplexity version (string replace):
```mql5
string FormatVoiceNumber(string text) {
    StringReplace(text, "0", " zero "); // etc.
}
```
(Simple but produces awkward speech for multi-digit numbers)

Claude AI version: Full `WholeNumberToWords()` and `NumberToWords()` recursion up to 9999
(Produces natural speech: "four thousand seven hundred eighty-one dollars")

**Canonical:** Claude AI NumberToWords() implementation is authoritative.

## A.3 EVENT-026/027 Naming — Perplexity vs CLAUDE AI

Perplexity Part1 ERR-012 names:
- EVENT-026 = "Grid Invalidation — 3-Breach Rule"
- EVENT-027 = "Emergency Circuit Breaker — Daily Loss Limit Hit"

Claude AI Part03B names (CONFIRMED AUTHORITATIVE per Part 11 final series):
- EVENT-026 = "Circuit Breaker Emergency Stop" (6 triggers including daily loss)
- EVENT-027 = "Semi-Auto Trade Approval and Executed"

**CONFLICT RESOLUTION:** Claude AI names are authoritative (AUTH-09: higher version wins).
Perplexity Part4 Section 4.1 also uses "Semi-Auto Trade Approval" for E026, showing later Perplexity docs align with Claude AI naming.

## A.4 Magic Number Formula — Different

Perplexity Part1 formula: `(EATypeCode × 100000) + (SymbolCode × 1000) + InstanceNumber`
Part1 ERR-019 formula: `EABASE(10000) + SymbolIndex(00-99)*100 + GridLevel(00-20)` per grid position

**Canonical:** Section 7.2.4 Parameter registry (Part3) specifies B4-001 MagicNumber with note "YYYY+MMDD format" as the user-configured base magic number. Grid-level specific sub-magic using formula is an implementation detail.

## A.5 Feature Count Confirmation

Perplexity Part1 ERR-010/011 confirms: **521 confirmed features** across A1-A13 (not 372 as in old merged files)

## A.6 DS-COLOR Design Tokens (NEW — Only in Perplexity Part1)

20 design tokens DS-COLOR-001 to DS-COLOR-020 (complete glassmorphism palette):
```
BG-Primary: #0D1117 | BG-Panel: #161B22 | BG-Glass: rgba(22,27,34,0.85)
BORDER-Glass: rgba(255,255,255,0.08) | TEXT-Primary: #E6EDF3
TEXT-Secondary: #8B949E | TEXT-Muted: #484F58
ACCENT-Green: #3FB950 | ACCENT-Red: #F85149 | ACCENT-Blue: #58A6FF
ACCENT-Orange: #D29922 | ACCENT-Purple: #BC8CFF | ACCENT-Cyan: #39D353
GRID-Line: #21262D | SHADOW-Glass: rgba(0,0,0,0.3)
HIGHLIGHT-Profit: #1C2B1F | HIGHLIGHT-Loss: #2D1B1B | HIGHLIGHT-Neutral: #1B1F2A
STATUS-Active: #3FB950 | STATUS-Paused: #D29922
```

## A.7 3-Breach Invalidation Action Protocol (NEW — Unique to Perplexity Part1)

6-step protocol with positions handling:
1. HALT new entries immediately
2. Evaluate open positions: profit=close now, breakeven_active=close, loss+hedge_active=transfer to HedgeManager, loss+no_hedge=wait for breakeven or daily loss
3. CANCEL all pending orders for this level
4. MARK level LEVEL_STATUS_INVALIDATED with timestamp + price
5. NOTIFY (Telegram E3-013, voice alert, dashboard P4 INVALIDATED badge)
6. REACTIVATION: re-evaluate after LevelExpiryHours (72h default) with fresh touch count

## A.8 Toggle 10/11/12 — Different from CLAUDE AI

Perplexity Part1 (ERR-020) Toggles:
- Toggle 10: EnableDynamicGridResize (bool, false) — ATR-based grid spacing in real time
- Toggle 11: EnableCrossSessionHedging (bool, false) — hedge carries over between sessions
- Toggle 12: EnableAdaptiveLotScaling (bool, true) — G3.01 performance-based lot adjustment

Perplexity Part3 (Section 7.5.4) Toggles — **DIFFERENT DEFINITIONS:**
- Toggle 10: /togglenoloss → No-Loss Auto-Booking (A3-031)
- Toggle 11: /toggleforceprev → Force Close Prevention (A3-032)
- Toggle 12: /toggleadaptive → Adaptive Learning Engine

**CONFLICT:** Two different toggle 10/11/12 definitions within Perplexity itself (Part1 ERR-020 vs Part3 7.5.4). Part3 7.5.4 is Section 7 which has explicit authority rule: "Section 7 wins if conflicts with earlier parts." Therefore Part3 7.5.4 definitions are authoritative.

---

# SECTION B — PERPLEXITY PART2 — NEW/UNIQUE PARAMETER DETAILS

## B.1 B2-017 Name Authority — Perplexity Uses MinTouchCount

Perplexity Part2 Section 5 DEDUP-01 confirms: `MinTouchesRequired` RETIRED → `MinTouchCount` canonical
This MATCHES Claude AI forensic report (NEW-04 in EXEC-14).
Both series agree: **MinTouchCount is the canonical parameter name.**

## B.2 Multi-TF Weights Formula (NEW — Part2)

The 5 TF weight parameters feed a scoring formula (not just +10/+15 per TF as in older spec):
```mql5
int tfScore = 0;
if(levelExistsOnM15) tfScore += (int)(MultiTFWeight_M15 * 135);  // 0.10 × 135 = 13.5 → 13
if(levelExistsOnM30) tfScore += (int)(MultiTFWeight_M30 * 135);  // 0.15 × 135 = 20
if(levelExistsOnH1)  tfScore += (int)(MultiTFWeight_H1  * 135);  // 0.25 × 135 = 33
if(levelExistsOnH4)  tfScore += (int)(MultiTFWeight_H4  * 135);  // 0.30 × 135 = 40
if(levelExistsOnD1)  tfScore += (int)(MultiTFWeight_D1  * 135);  // 0.20 × 135 = 27
// tfScore max = 133 pts (capped at 135)
```
Weights do NOT need to sum to 1.0; warn only if all near zero.

## B.3 B3-006 BrokerCommission Round-Trip Formula

Perplexity Part2 formula: `commPerTrade = BrokerCommission * position.volume` (one-sided only)
Claude AI formula: `netPL = grossPL - (BrokerCommission × lotSize × 2)` (round-trip ×2)

**CONFLICT:** Perplexity uses per-position single charge; Claude AI uses ×2 round-trip.
Clarification from Part2 EXAMPLE: "BrokerCommission = $7.00, 0.24 lots → Commission = $7.00 × 0.24 = $1.68" (one-sided)
This implies BrokerCommission is ALREADY the round-trip total (both sides combined).
**Canonical:** `commPerTrade = BrokerCommission × position.volume` (BrokerCommission = total round-trip cost per lot)

## B.4 Minimum TP Viability Formula (NEW — Perplexity Part2)
```mql5
double tickValuePerLot = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
double pipValuePerLot  = tickValuePerLot * (g_pipSize / _Point);
double minTPpips       = MathCeil(BrokerCommission / pipValuePerLot) + 2;
if(TakeProfit < minTPpips) return INIT_PARAMETERS_INCORRECT;
```
Example EURUSD: BrokerCommission=$7, pipValue=$10/lot → minTP=ceil(7/10)+2=3 pips.
At 10-pip TP: passes. At 3-pip TP: barely passes. At 2-pip TP: BLOCKED.

## B.5 B4-002 Name Conflict

Perplexity Part2: parameter name = `Symbol` (conflicts with MQL5 `Symbol()` function)
Part3 registry: parameter name = `EA_Symbol`
**Canonical:** `EA_Symbol` (avoids name conflict with MQL5 built-in)

---

# SECTION C — PERPLEXITY PART3 SECTION 7 — UNIQUE CONTENT vs CLAUDE AI PART4A

## C.1 26 Candlestick Patterns — Complete List (A5-001 to A5-026)

Perplexity Part3 provides the FULL enumeration (Claude AI only listed count=26):

Single-candle (11): Hammer, Inverted Hammer, Hanging Man, Shooting Star,
Doji, Long-Legged Doji, Dragonfly Doji, Gravestone Doji, Marubozu Bullish,
Marubozu Bearish, Spinning Top

Double-candle (8): Engulfing Bullish, Engulfing Bearish, Dark Cloud Cover,
Piercing Pattern, Harami Bullish, Harami Bearish, Tweezer Top, Tweezer Bottom

Triple-candle (7): Morning Star, Evening Star, Three White Soldiers,
Three Black Crows, Inside Bar (includes triple), Outside Bar, [A5-026 listed as Gravestone Doji in one list — confirm]

Note: A5 ID list from Part3: A5-001=Hammer, A5-004=Doji, A5-013=Inside Bar, A5-014=Outside Bar, A5-015=Dark Cloud Cover, A5-016=Piercing Pattern, A5-019=Inverted Hammer, A5-020=Hanging Man, A5-021=Marubozu Bullish, A5-022=Marubozu Bearish, A5-023=Spinning Top, A5-024=Long Legged Doji, A5-025=Dragonfly Doji, A5-026=Gravestone Doji

## C.2 Section 7 Component Registry — P003/P004 vs CLAUDE AI

Perplexity Part3 Section 7.4 Component Registry names:
- COMPONENT-P001 = Buy Stop Tree
- COMPONENT-P002 = Sell Stop Tree
- **COMPONENT-P003 = Buy Limit Tree** ← Perplexity assigns P003
- **COMPONENT-P004 = Sell Limit Tree** ← Perplexity assigns P004
- A3-031 = No-Loss Auto-Booking System
- A3-032 = Force Close Prevention Logic

Claude AI Part03A CONFIRMED:
- P003 = Pending Order Monitoring System (existing, line 428)
- P004 = Dashboard Integration for Pending Orders (existing, line 501)
- **P007 = Buy Limit Tree** ← Claude AI assigns P007
- **P008 = Sell Limit Tree** ← Claude AI assigns P008

**CRITICAL CONFLICT REMAINS UNRESOLVED.** Both series contemporaneous. Developer must verify against G.13 Merged-04 for canonical component numbers.

## C.3 Conflict Register Completeness

Perplexity Part3 has CON-001 to CON-020 (20 conflicts registered).
These align with Claude AI series CON-001 to CON-023 (23 conflicts) — Claude AI has 3 additional.

Additional conflicts in Claude AI (CON-021/022/023) not in Perplexity:
- CON-021: Score normalization bridge formula
- CON-022: TrendBoosterMultiplier = lot only
- CON-023: AUTH-09 version precedence confirmed

## C.4 Panel Heights (NEW — Only in Perplexity Part3)

| Panel | Name | Height |
|---|---|---|
| P1 | Header + Clock | 60px |
| P2 | Mode Badge | 45px |
| P3 | Account Overview | 100px |
| P4 | Position Summary | 120px |
| P5 | Market Levels | 110px |
| P6 | Market Conditions | 80px |
| P7 | Activity Log | 90px |
| P8 | Pending Orders | 100px |
| P9 | Quick Actions | 130px |
| P10 | Session/Conditions | 70px |
| P11 | News Events | 80px |
| P12 | Pattern Alerts | 70px |
| P13 | Equity Curve | 90px |

## C.5 Telegram Command Categories (70 total — Part3 7.5.3)

| Category | Name | Count | Range |
|---|---|---|---|
| CAT-1 | Trade Execution | 12 | T001-T012 |
| CAT-2 | Configuration | 13 | C001-C013 |
| CAT-3 | Toggle | 12 | G001-G012 |
| CAT-4 | Information | 11 | I001-I011 |
| CAT-5 | Emergency | 6 | X001-X006 |
| CAT-6 | Reporting | 8 | R001-R008 |
| CAT-7 | Admin | 8 | A001-A008 |
| **TOTAL** | | **70** | |

## C.6 Session Filter Parameters (NEW — A2 Category)

6 new session management parameters (not previously captured):
- `NoTradeStart` (time — no new trades before this hour)
- `NoTradeEnd` (time — no new trades after this hour)
- `AvoidMondayOpen` (bool — filter Monday open gap)
- `AvoidFridayClose` (bool — filter Friday close)
- `NewsFilterHighImpact` (bool — block high impact news)
- Session filters: Sydney, Tokyo, London, NY, Overlap detection

---

# SECTION D — PERPLEXITY PART4 — UNIQUE vs CLAUDE AI

## D.1 EVENT-026 Trigger Conditions (Perplexity = Semi-Auto)

Perplexity Part4 names EVENT-026 = "Semi-Auto Trade Approval" (matches Claude AI Part11)
Trigger requires: confidence >= MinConfidenceThreshold + 5 (margin above threshold)
Response window: 60 seconds (configurable)
Suggestion struct fields: Direction, EntryPrice, StopLoss, TakeProfit, GridPlan, ConfidenceSnapshot

## D.2 EVENT-027 = Adaptive Learning Adjustment (Perplexity)

Perplexity Part4 names EVENT-027 = "Adaptive Learning Adjustment Triggered"
This DIFFERS from Claude AI naming: Claude AI Part03B says EVENT-027 = "Semi-Auto Confirmation Required"

**CONFLICT:** EVENT-026 and EVENT-027 names are SWAPPED between:
- Perplexity Part4: E026=Semi-Auto Approval, E027=Adaptive Learning
- Claude AI Part03B: E026=Circuit Breaker, E027=Semi-Auto Confirmation

Both differ. FINAL AUTHORITY: Claude AI 11-part series (AUTH-09 higher version wins):
- EVENT-026 = Circuit Breaker Emergency Stop
- EVENT-027 = Semi-Auto Confirmation Required

Perplexity "Adaptive Learning Adjustment" is documented in G3.04-G3.06 specs but does NOT get its own event ID in the canonical 27-event registry.

## D.3 P003/P004 LotScalingMode (NEW — Perplexity Part4)

Perplexity Part4 specifies 3 lot scaling modes for Buy/Sell Limit Trees:
```
FLAT:       Lot[n] = InitialLotSize (same for all levels)
LINEAR:     Lot[n] = InitialLotSize + (n-1) × LotScalingValue
MARTINGALE: Lot[n] = InitialLotSize × (LotScalingValue)^(n-1)
```
All Lot[n] capped at MaxLotSize.

## D.4 A3-032 Tier Thresholds (Perplexity Part4 — Different from Claude AI Part03A)

Perplexity Part4 A3-032 thresholds:
- NORMAL: MarginLevel >= 500% + spread <= MaxSpread + daily loss <= 50% of limit
- WATCH: One metric mildly stressed (MarginLevel < 500% or spread spike 3+ min)
- FREEZE: Two metrics stressed (MarginLevel < 400%, DailyLoss > 75% of limit, or ATR spike > 1.5×)
- DERISK: Hard stress (MarginLevel < 300%, DailyLoss > 90%, spread > 1.5× MaxSpread)
- FORCE_CLOSE_ALLOWED: MarginLevel < 200% or broker margin call imminent

Claude AI Part03A thresholds (from E017 walkthrough):
- WATCH: marginLevel < 500%
- FREEZE: marginLevel < 300% or spread spike or consecutive slippage
- DERISK: marginLevel < 200% or velocity > 150%
- FORCE: marginLevel < 120% AND DERISK active > 30 seconds

**CONFLICT:** Significantly different percentage thresholds. Perplexity is more conservative (FREEZE at 400% vs Claude AI 300%). Developer must pick one consistent set.

## D.5 A3-032 WATCH Tier Action (Perplexity Part4)

In Perplexity Part4, WATCH does NOT block entries — it is monitoring only with yellow badge.
FREEZE is when new entries are blocked.

This matches Claude AI Part03A which also says WATCH = monitoring only, FREEZE = entries blocked.

---

# SECTION E — PERPLEXITY PART6 INFRASTRUCTURE — UNIQUE vs CLAUDE AI

## E.1 Primary News API Endpoint — Consistent

Both Perplexity and Claude AI use: `https://nfs.faireconomy.media/ff_calendar_thisweek.json`

Perplexity fallback: `https://www.fxstreet.com/economic-calendar/export?view=week` (iCal format — needs HTML parsing)
Claude AI fallbacks: Investing.com (POST/JSON) + TradingEconomics (GET/JSON)

**UNIQUE TO PERPLEXITY:** FXStreet as fallback (not mentioned in Claude AI series)

## E.2 NewsEvent Struct (Perplexity Part6 — Different from Claude AI)

Perplexity:
```mql5
struct NewsEvent {
    datetime eventTime;
    string title, currency;
    int impactLevel;  // 3=High, 2=Medium, 1=Low, 0=Holiday
    string forecast, previous;
    bool blockTriggered, postBlockActive;
};
NewsEvent NewsEvents[100];  // Max 100 events
```

Claude AI (12-field JSON schema): eventId, eventTimeUTC, currency, title, impact(string), forecast, previous, actual, pauseWindowStart, pauseWindowEnd, sourceProvider, lastRefreshUTC

**Key difference:** Perplexity uses MQL5 struct directly; Claude AI uses JSON file cache + struct.
Perplexity also has `blockTriggered` and `postBlockActive` as struct fields (MQL5-implementation-ready).

## E.3 News Filter Parameters (NEW — Only in Perplexity Part6)

```mql5
input bool   UseNewsFilter           = true;   // Enable economic calendar filter
input bool   BlockHighImpactNews     = true;   // Block HIGH-impact events
input bool   BlockMediumImpactNews   = false;  // Block MEDIUM-impact events
input int    NewsBlockMinutesBefore  = 30;     // Minutes to block BEFORE event
input int    NewsBlockMinutesAfter   = 30;     // Minutes to block AFTER event
input int    NewsRefreshIntervalMin  = 60;     // Calendar refresh frequency
```

These 6 parameters are UNIQUE to Perplexity — NOT in Claude AI B2/B4/B5 parameter lists!
They need to be added to the parameter registry.

## E.4 Export File Catalogue — Perplexity vs CLAUDE AI

Perplexity has MORE export file types:

| File | Claude AI | Perplexity |
|---|---|---|
| trades_log.csv | ✅ | ✅ (more columns: 23 vs 18) |
| daily_summary HTML/PDF | ✅ | ✅ |
| equity_curve.csv | ❌ | ✅ (NEW — per minute equity sampling) |
| sr_levels.csv | ❌ | ✅ (NEW — SR level performance) |
| events_log.csv | ❌ | ✅ (NEW — EA event log) |
| weekly_archive.zip | ✅ | ✅ (more files included) |
| monthly_report.pdf | ❌ | ✅ (NEW — includes P/L bar chart) |

## E.5 Trade CSV Schema — Perplexity (23 columns vs Claude AI 18)

**Perplexity adds 5 extra columns:**
- `spread_cost` (spread cost at entry — separate from commission)
- `event_tag` (which EA event triggered close, e.g., "E005_TP")
- `session` (session active at close: LONDON/NY/TOKYO)
- `confluence_score` (entry confidence 0-100)
- `sr_level` (the SR level price that triggered this grid)
- `balance_after` (account balance after this close)

## E.6 Post-Event Block Logic (NEW — Perplexity Part6)

Perplexity adds a POST-EVENT BLOCK (minutes AFTER event):
- Block remains active for `NewsBlockMinutesAfter` (default 30 min) AFTER the event fires
- Only unblocked when NO OTHER event is within its window
- `NoOtherEventBlockActive()` check prevents premature unblock if 2 events close together

## E.7 Monthly Report Content (NEW)

Monthly PDF includes:
- Monthly P/L, win rate, profit factor, max drawdown, Sharpe estimate
- Top 5 trades by profit and by loss
- SR level performance table (best/worst producing levels)
- Parameter changes log (adaptive learning)
- News filter statistics (blocks count, time blocked, P/L impact)
- Daily P/L bar chart (ASCII rendered in text PDF)

---

# SECTION F — NEW PARAMETERS FROM PERPLEXITY SERIES (NOT IN CLAUDE AI)

## F.1 Infrastructure Parameters (Perplexity Part6 — 9 NEW parameters)

```
UseNewsFilter           (bool, true)   — Enable economic calendar filter
BlockHighImpactNews     (bool, true)   — Block HIGH-impact news events
BlockMediumImpactNews   (bool, false)  — Block MEDIUM-impact news events
NewsBlockMinutesBefore  (int, 30)      — Minutes to block BEFORE event (5-120)
NewsBlockMinutesAfter   (int, 30)      — Minutes to block AFTER event (5-120)
NewsRefreshIntervalMin  (int, 60)      — Calendar refresh frequency in minutes
EnableEquityCurveCSV    (bool, true)   — Sample equity curve every N seconds
EnableWeeklyZip         (bool, true)   — Create weekly archive ZIP
EnableMonthlyReport     (bool, true)   — Generate monthly PDF report
ExportEquitySampleSec   (int, 60)      — Equity curve sample interval in seconds
SendExportToTelegram    (bool, false)  — Auto-send daily PDF via Telegram
SendWeeklyZipTelegram   (bool, false)  — Auto-send weekly ZIP via Telegram
```

## F.2 Session Management Parameters (Perplexity Part3 A2 — NEW)

```
NoTradeStart      (time/int)  — Hour (server time) before which no new trades
NoTradeEnd        (time/int)  — Hour (server time) after which no new trades
AvoidMondayOpen   (bool)      — Skip Monday open gap (first 2h)
AvoidFridayClose  (bool)      — Stop Friday afternoon trades (last 2h)
```

---

*Batch 16 complete. Total files fully read: 78 of 147 (5 files this batch).*
*Remaining: 69 files.*
*Next: Perplexity Parts 5A-5D (event walkthroughs), Part 7 (adaptive learning), Parts 8A/8B/8C/8_Roadmap, duplicate/alt versions.*
