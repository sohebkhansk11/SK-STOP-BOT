# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 14)
## Files read 100%: Infrastructure Pack (1037L), Part5C Events E016-E020 (866L), Part5D Events E021-E025 (785L), Template 10.2 + Voice Alert (561L)

---

# SECTION A — INFRASTRUCTURE PACK (G14+G15+G16 — ALL CLOSED)

## A.1 Economic Calendar API — 3 Endpoints (Priority Order)

| Priority | Source | URL | Method | Refresh |
|---|---|---|---|---|
| 1 Primary | ForexFactory | `https://nfs.faireconomy.media/ff_calendar_thisweek.json` | GET | 30 min |
| 2 Fallback 1 | Investing.com | `https://www.investing.com/economic-calendar/Service/getCalendarFilteredData` | POST | 60 min |
| 3 Fallback 2 | TradingEconomics | `https://economic-calendar.tradingeconomics.com/calendar` | GET | 60 min |
| 4 Offline | `news_cache.json` | Cached | N/A | Last fetch |

**OnInit auto-check:** HEAD request to primary URL verifies WebRequest is whitelisted. If returns -1 → log error + set `g_NewsAPIAvailable=false` + send Telegram warning.

## A.2 news_cache.json Schema (12 fields per event)
```json
{
  "eventId": "FF-20260418-USD-001",
  "eventTimeUTC": "2026-04-18T12:30:00Z",
  "currency": "USD",
  "title": "Initial Jobless Claims",
  "impact": "High",
  "forecast": "215K",  "previous": "211K",  "actual": null,
  "pauseWindowStart": "2026-04-18T12:00:00Z",
  "pauseWindowEnd": "2026-04-18T13:00:00Z",
  "sourceProvider": "ForexFactory",
  "lastRefreshUTC": "2026-04-18T10:15:00Z"
}
```
File: `MQL5/Files/news_cache.json` — UTF-8, max 512KB — overwritten on each refresh

## A.3 Currency Filter Algorithm
- **Forex pairs**: base currency (chars 0-2) + quote currency (chars 3-5)
- **XAUUSD/XAU***: maps to USD (gold is USD-priced)
- **XAGUSD**: maps to USD
- Unknown symbol: uses account currency as fallback

`NewsAPI_IsTradingPaused()`: called FIRST in `OnTick()` before any signal evaluation.

## A.4 Failure Behavior Table

| Condition | Action | Trading Effect |
|---|---|---|
| All live APIs fail, cache < 4 hours old | Use cache | No effect |
| All live APIs fail, cache 4-24 hours old | Use cache + warning | Trade normally + alert |
| All live APIs fail, cache > 24 hours old | Disable filter + alert | Trade without news filter |
| URL not whitelisted | Log error + disable filter | Trade without filter |
| Event time > 2 hours past | Skip from consideration | No active pause window |

## A.5 Integration Points
```
OnInit():    CheckWebRequestAccess() → LoadCache() → Refresh()
OnTimer():   if(elapsed >= 1800 seconds) NewsAPI_Refresh()
OnTick():    if(NewsAPI_IsTradingPaused()) return;  ← FIRST gate
EntryEngine: IsTradingPaused() must return false to permit any entry
```

## A.6 WebSocket Server Specs

Port: 8765 (input `WSServerPort`, default 8765, range 1024-65535)
Binding: 127.0.0.1 (localhost) by default — `WSAllowExternalConnections` (bool, false) expands to 0.0.0.0
Max clients: 10 (configurable `WSMaxClients`)
Message queue per client: 500 (older messages dropped)

**Authentication flow (6 steps):**
1. Client connects via TCP
2. Server sends `{"type":"auth_required"}`
3. Client sends `{"type":"auth","key":"[api_key]"}`
4. Server computes FNV-1a 64-bit hash, compares to stored hash in GlobalVariable
5. Match → `auth_success` + `clientId` | No match → `auth_failed` + close after 3s
6. Empty key + localhost: pass without auth | Empty key + external: reject

**5 Channels (subscribe/unsubscribe):**
- `ticks`: every price tick (bid/ask/spread) — opt-in only (high frequency)
- `events`: full EVENT-001 through EVENT-027 payloads — default subscribed
- `alerts`: safety alerts (spread block, daily loss, circuit breaker) — default subscribed
- `positions`: position open/close/modify — explicit subscribe
- `summary`: rolling 15-min basket summary — explicit subscribe

**Reconnect backoff (client-side):** 1s → 2s → 4s → 8s → 16s → 32s → 60s (capped) ×3 then UNREACHABLE

**Heartbeat:** 30-second interval, must respond within 10 seconds or connection closed.

**Session restore:** If client reconnects within 1 hour with same clientId (stored in GlobalVariable), previous subscriptions restored automatically.

## A.7 trades.csv — 18 Columns (Complete)
```
ticket, symbol, open_time_utc, close_time_utc, direction, grid_level,
entry_price, exit_price, lot_size, gross_pnl, commission, net_pnl,
pips, comment, event_id, sr_level_id, hedge_flag, close_reason
```

Encoding: UTF-8 no BOM | Delimiter: comma | CRLF line endings
Mode: APPEND-ONLY (never delete or rotate) | Grows indefinitely

## A.8 close_reason Enumeration (13 values)
```
TP, BE, HEDGE_RECOVERY, MANUAL, CIRCUIT_BREAKER, DAILY_LOSS,
EMERGENCY, NO_LOSS_BOOKING, TRAILING, SPREAD_CLOSE,
EXPIRY, CANCELLED, SESSION_END
```

## A.9 daily_summary HTML — 5 Pages
```
Page 1: Account Summary Header (balance, equity, net P&L, win rate, trades closed)
Page 2: Trade Table (all trades closed today with all 18 fields)
Page 3: Level Activity (SR levels fired, outcome, strength score)
Page 4: Risk Events Log (spread blocks, daily loss, hedge events)
Page 5: Adaptive Learning Snapshot (Sharpe, tier, grid, win rate 7d)
```
Note: "PDF" = HTML printable report (MQL5 cannot natively produce PDF)
File: `exports/daily_summary_{YYYYMMDD}_{account}.html`
Retention: 90 calendar days (auto-delete on timer)

## A.10 Export ZIP Bundle
```
sk_ea_export_{YYYYMMDD}_{account}.zip
├── trades_{date}.csv        (today's subset only)
├── daily_summary_{date}.html
├── news_cache_{date}.json   (midnight snapshot)
└── adaptive_state_{date}.json  (learning state snapshot)
```
Retention: 30 ZIP files (30 days auto-purge via `Export_EnforceRetention()`)

## A.11 Export Triggers
```
Server midnight:        Generate HTML, create ZIP, enforce retention
Position close:         Immediately append row to trades.csv
/exportcsv command:     Email or report file path
/exportpdf command:     Generate today's HTML
/exportzip command:     Generate bundle on demand
EVENT-026 trigger:      Flush all trades + emergency snapshot
```

## A.12 Email Security Rule
`EmailPassword` (B5-014) MUST NEVER appear in: logs, Telegram, export files, GlobalVariables.
EA uses MT5's built-in `SendMail()` which reads from MT5's encrypted settings store. Password is NOT stored in any MQL5 variable.

---

# SECTION B — EVENTS E016–E025 XAUUSD (SELL LIFECYCLE + SAFETY)

## B.1 XAUUSD SELL-Side Working Parameters
```
Working resistance: 4880.00
Rejection threshold: $30.00 below touch = entry confirmation
Hedge trigger: $30.00 ABOVE resistance = 4910.00
Grid spacing: $10.00
TP per leg: $10.00 decline from entry
Commission: $3.50/lot/side (round-trip 0.05 lot = $0.35)
Net TP value per level: $50.00 gross − $0.35 = $49.65 net
```

## B.2 SELL-Side Grid Direction Rule
SELL grid expands UPWARD (adverse): each new level adds at +$10 above previous entry.
Example from E018: L1 entry 4849.50, L2 triggered at 4859.50, L3 at 4869.50...

## B.3 E016 — Resistance Touch (EVENT-003 XAUUSD)
- Touch at 4880.20 (0.20 pierce above resistance)
- Rejection: 4880.20 → 4849.80 = $30.40 ✓
- Pattern: Shooting Star H1 (87% confidence)
- Volume: 192.7% of average (21,640 ticks vs avg 11,230) ✓
- Entry: SELL 0.05 @ 4849.50 (bid with $0.30 favorable slippage)
- TP: 4839.50 (-$10.00)
- Hedge armed at: 4910.00

## B.4 E018 — SELL Grid L2 Triggered (EVENT-005 SELL direction)
- Trigger: price rises adversely to 4859.50 (L1 entry + $10)
- Margin gate check at L2: 4104% margin → PASS ✓
- L2 fill: 4859.30 | TP: 4849.30
- Combined basket: avg entry 4854.40, total 0.10 lots, floating -$49.00
- L2 TP (4849.30) hits first → +$49.65; L1 TP (4839.50) hits second → +$49.65

## B.5 E019 — SELL TP Cascade (EVENT-012/013 SELL direction)
- Total cycle net: +$99.30 (2 positions × +$49.65)
- Grid resets to 0/8 after both TPs
- Resistance re-armed at 4880.00 (watching for next cycle)

## B.6 E020 — SELL Breakeven (3 positions — peak tracking)
3 SELL positions open: L1@4849.50, L2@4859.30, L3@4869.30
Peak basket profit at $290.50 (when bid reached 4840.00)
Reversal trigger: 50% × peak distance = $9.69 reversal → trigger at 4849.69
Action: Close L1 at 4849.70 (entry + $0.20 buffer) = -$1.35 (scratch)
Move L2/L3 SL to entry prices (no-loss protection)
Worst case total: -$2.05 vs unprotected -$309.50 → SAVED $307.45

## B.7 E021 — Daily Loss Limit (EVENT-021 XAUUSD)
Trigger calculation: realized -$387 + unrealized -$122 = -$509 ≥ -$500 limit
**CRITICAL DESIGN RULE**: Only blocks NEW entries. Existing positions NOT force-closed.
Actions: Block entries → cancel pending orders → set protection-only mode
Reset: Server midnight via OnTimer()

## B.8 E022 — Spread Block (EVENT-022 XAUUSD)
XAUUSD spread spike: $4.40 vs MaxSpread $3.00
Blocks every tick while spread > MaxSpread. Existing positions unaffected.
Alert debounce: only ONE Telegram alert per unique block episode (5-minute window).

## B.9 E023 — Spread Normalized (EVENT-023 XAUUSD)
Resume condition: 3 consecutive ticks below MaxSpread
After resume: calls `SignalGenerator.ForceEvaluation()` to re-check pending signals
Block duration in example: 8 minutes 12 seconds

## B.10 E024 — Buy Stop Tree (EVENT-024 XAUUSD)
Trigger: resistance 4880.00 broken (H1 close at 4913.50 > 4910.00)
Tree start: 4913.50 + $5.00 buffer = 4918.50
8 orders: L1 4918.50 → TP 4928.50 ... L8 4988.50 → TP 4998.50
Tags: `BUYSTOP_TREE_{1-8}_XAU_BREAK_4880`
Expiry: 24 hours | Max exposure: 0.40 lot if all 8 triggered

## B.11 E025 — Sell Stop Tree (EVENT-025 XAUUSD)
Trigger: support 4750.00 broken (H1 close at 4716.80 < 4720.00)
Tree start: 4716.80 - $5.00 buffer = 4711.80
8 orders: L1 4711.80 → TP 4701.80 ... L8 4641.80 → TP 4631.80
Expiry: 24 hours | Max exposure: 0.40 lot
Net realistic profit (3-4 levels): ~$140-$200

## B.12 ALL 27 EVENTS NOW COMPLETE ✅
```
EVENT-001:    Canonical BUY walkthrough (PART-FOUNDATION-01-Merged)
E002–E008:    BUY lifecycle XAUUSD (Part 5A)
E009–E015:    Shadow/Micro Hedge + Safety XAUUSD (Part 5B)
E016–E020:    SELL lifecycle XAUUSD (Part 5C — this batch)
E021–E025:    Safety + Stop Trees XAUUSD (Part 5D — this batch)
EVENT-026:    Circuit Breaker Emergency Stop (Part 03B)
EVENT-027:    Semi-Auto Confirmation Required (Part 03B)
```

---

# SECTION C — TEMPLATE 10.2 QUICK ANALYSIS

## C.1 Specifications
- Length: 250-350 words
- Generation time: 0.82 seconds
- Delivery: Telegram + Dashboard Panel P13 + WebSocket channel `events`
- Voice: 2-sentence summary via VoiceAlertEngine

## C.2 6 Trigger Types
```
1. Automatic schedule: 00:00/04:00/08:00/12:00/16:00/20:00 UTC (6×/day)
2. Telegram /quick or /analysis (no depth flag)
3. Pattern detected ≥75% confidence at active SR level (max 1 per 15 min)
4. ATR spike > 150% of 14-period average (max 1 per 30 min)
5. Post-spread-block resume (EVENT-023)
6. 5 minutes after high-impact news window closes
Deduplication: if two triggers fire within 3 minutes → send only one (except manual /quick)
```

## C.3 Bias Score Formula (deterministic)
```
EMA H1:  Bullish=+2, Bearish=-2, Neutral=0
EMA H4:  Bullish=+3, Bearish=-3, Neutral=0
EMA D1:  Bullish=+1, Bearish=-1, Neutral=0
Pattern at SR (bearish=-3, bullish=+3)
Price within 50 pips of resistance: -1
Price within 50 pips of support: +1

Score ≥ +4 = BULLISH 🟢
Score +1 to +3 = CAUTIOUS BULLISH 🟡
Score 0 = NEUTRAL 🟡
Score -1 to -3 = CAUTIOUS BEARISH 🟡
Score ≤ -4 = BEARISH 🔴
Override: news pause/daily loss/circuit breaker → AVOID ⛔
```

## C.4 Template Variables (27 substitutions)
All {PLACEHOLDER} variables mapped to exact MQL5 calls. Key examples:
- `{VOLATILITY_STATE}` → `AnalysisEngine_GetVolatilityState()` returns LOW/NORMAL/ELEVATED/HIGH
- `{RESISTANCE_PROXIMITY}` → `"← NEAR"` if distance ≤ 50 pips, else blank
- `{NEWS_FILTER_STATUS}` → `"PAUSE WINDOW ACTIVE"` or `"Trading permitted"`
- `{BIAS_EMOJI}` → computed from deterministic score formula

---

# SECTION D — VOICE ALERT FULL MQL5 IMPLEMENTATION

## D.1 Three Methods (Priority Order)
```
Method A (Primary): Windows SAPI via Shell() PowerShell call
  → Full TTS, natural voice, NumberToWords() applied
  → Windows-only (MT5 on Windows)
  → Parameters: VoiceVolume (0-100, default 100), VoiceRate (-10 to +10, default 0)

Method B (Fallback): MT5 PlaySound() with pre-recorded WAV files
  → Static phrases in MQL5/Sounds/SK_EA/sk_evt_{001-015}.wav
  → All platforms

Method C (Always available): Visual only (dashboard blink + Telegram with 🔊 prefix)
```

## D.2 SAPI PowerShell Implementation
```mql5
#import "shell32.dll"
int ShellExecuteA(int hwnd, string lpOperation, string lpFile,
                  string lpParameters, string lpDirectory, int nShowCmd);
#import

// Sanitize: remove ", ', $, % from text before constructing PS command
// ShellExecute cmd.exe with: PowerShell -WindowStyle Hidden -Command
// "Add-Type -AssemblyName System.Speech; $s = New-Object System.Speech.Synthesis.SpeechSynthesizer; $s.Volume=100; $s.Rate=0; $s.Speak('text')"
```

## D.3 Priority Queue (50 slots)
```
Priority 1 (Critical): Emergency, daily loss, hedge activation
Priority 2 (Warning): Spread block, breakeven, shadow hedge
Priority 3 (Info): TP hit, grid level, analysis ready

Deduplication: same eventNum within 30 seconds → suppress
Processing: OnTimer() every 3 seconds → speak one item (if not already speaking)
```

## D.4 NumberToWords() Implementation
Converts doubles to spoken English:
- 4881.00 → "four thousand eight hundred eighty-one dollars"
- 4781.50 → "four thousand seven hundred eighty-one dollars fifty cents"
Handles: negative, ones, tens, hundreds, thousands. Fallback to IntegerToString for >9999.

## D.5 Complete 27-Event Voice Mapping
```
EVENT-001 Info(3):     "{SYM} support touched. Buy position opened at {PRICE}." → SAPI
EVENT-002 Warning(2):  "{SYM} support failed. Buy to hedge transition." → SAPI
EVENT-003 Info(3):     "{SYM} resistance rejected. Sell position opened at {PRICE}." → SAPI
EVENT-005-011 Info(3): "{SYM} grid level {N} triggered." → WAV sk_evt_014
EVENT-012 Info(3):     "{SYM} take profit hit. {NET_PNL} net." → SAPI
EVENT-015 Warning(2):  "{SYM} breakeven protection activated." → WAV sk_evt_004
EVENT-017 Critical(1): "Critical alert. {SYM} support break. Hedge activated." → WAV sk_evt_005
EVENT-021 Critical(1): "Critical alert. Daily loss limit reached. Entries blocked." → WAV sk_evt_007
EVENT-022 Warning(2):  "Warning. {SYM} spread too high. Trading blocked." → WAV sk_evt_008
EVENT-026 Critical(1): "Emergency. Circuit breaker triggered. All trades halted." → WAV sk_evt_012
EVENT-027 Warning(2):  "{SYM} semi-auto suggestion ready. Confirmation required." → SAPI
```

## D.6 15 Required WAV Files (sk_evt_001 through sk_evt_015)
Location: `MQL5/Sounds/SK_EA/`
Critical: sk_evt_005=hedge, sk_evt_007=daily loss, sk_evt_012=circuit breaker

---

*Batch 14 complete. Total files fully read: 68 of 147 (4 files this batch).*
*Remaining: 79 files.*
*Gaps G14/G15/G16 now CLOSED. All 27 events COMPLETE.*
*Next: Part 9A/9B/9C (event walkthroughs E002-E025 EURUSD format), Part 10 (ML models), Part 11 (AI engine).*
