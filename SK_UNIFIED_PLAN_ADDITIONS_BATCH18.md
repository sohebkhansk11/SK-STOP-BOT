# SK STOP BOT — UNIFIED PLAN ADDITIONS (Batch 18)
## 10 FILES READ 100%: SK_EA_Part8A_12WeekRoadmap(663L) SK_EA_Part8B_QA_Testing(575L) SK_EA_Part8C_MT5_Deployment(359L) SK_EA_Part8_Roadmap_QA_Deployment_Conflicts(466L) SK_EA_Part8_Roadmap_QA_Deployment_Superseded_Register(541L) PART-8A-Sprint(646L) PART-8B-QA(386L) PART-8C-Deployment(494L) Part_8B_QA_Testing(359L) SK_EA_Part8A_12Week_Roadmap(585L)

---

# SECTION A — DUPLICATE/ALTERNATE FILE STATUS

After reading all 10 Part8 files:

| File | Status |
|---|---|
| SK_EA_Part8A_12WeekRoadmap.md (663L) | CANONICAL — most detailed 12-week roadmap |
| SK_EA_Part8B_QA_Testing.md (575L) | CANONICAL — most detailed QA spec |
| SK_EA_Part8C_MT5_Deployment.md (359L) | CANONICAL — most detailed deployment |
| SK_EA_Part8A_12Week_Roadmap.md (585L) | ALTERNATE version — similar content |
| PART-8A-Implementation-Roadmap-12-Week-Sprint.md (646L) | ALTERNATE version |
| PART-8B-QA-Testing-Protocols.md (386L) | ALTERNATE version |
| PART-8C-MT5-Deployment-Operations.md (494L) | ALTERNATE version |
| Part_8B_QA_Testing_Protocols.md (359L) | DUPLICATE of PART-8B |
| SK_EA_Part8_Roadmap_QA_Deployment_Conflicts.md (466L) | CONFLICT REGISTER + combined roadmap |
| SK_EA_Part8_Roadmap_QA_Deployment_Superseded_Register.md (541L) | SUPERSEDED REGISTER + combined content |

All 10 files cover the same three topics. Unique content captured below from canonical versions.

---

# SECTION B — 12-WEEK ROADMAP DETAILS (SK_EA_Part8A — CANONICAL)

## B.1 14 MQL5 Source Files (Week 1 Structure)

```
SR_Grid_EA_v3/
├── Include/
│   ├── Defines.mqh        — all #define constants
│   ├── Structs.mqh        — all struct definitions (14 structs total)
│   ├── Enums.mqh          — EAState, LogLevel, TradeDirection, RegimeType, LotSizingMethod, AlertPriority, SessionType, OrderTreeType
│   └── GlobalState.mqh    — all global variable declarations
├── Modules/
│   ├── Logger.mqh
│   ├── PersistenceLayer.mqh
│   ├── TimerManager.mqh   — 500ms dispatch table routing
│   └── TradeEventHandler.mqh
└── SR_Grid_EA_v3.mq5      — main file
```

## B.2 14 Structs (Week 1 — Authoritative List)

```
SRLevel, TrendlineLevel, ClusterZone, PatternResult
GridPosition, HedgeSession, NewsEvent, AdaptiveState
ParameterSnapshot, SessionPerformance, EquityPoint
TradeRecord, SemiAutoSession, ExportRecord
```

## B.3 OnTimer 500ms Dispatch Table (Week 1)

```
Every 500ms:  Tick-based checks (spread monitor on every call)
Every 5s:     EquityProtection_Check(), DailyLossGuard_Check()
Every 10s:    TelegramBot_Poll() (getUpdates)
Every 60s:    NewsEngine_CheckActiveBlock()
Every 3600s:  AdaptiveLearningEngine_RunCycle()

Key principle: NEVER run expensive operations on every 500ms call —
use interval counters inside OnTimer dispatch.
```

## B.4 Week-by-Week Dependency Chain

```
Week 1: Foundation (Logger, Persistence, State, Timer, TradeEvent)
Week 2: Layer 2 (ATR, EMA, Volume, Fib, Pivot, LevelDetector, TrendlineDetector)
Week 3: Layer 3 (26 Patterns, ConfidenceScorer 6-factor, MarketRegimeDetector, SignalGenerator)
Week 4: Layer 4 (LotSizing 4 methods, OrderRouter+retry, GridEngine, 4 Pending Trees, PositionManager)
Week 5: Layer 5 (DailyLossGuard 3-level, EquityProtection 4-level, SpreadMonitor, MarginMonitor, EmergencyStop)
Week 6: Layer 6 (BreakevenEngine, HedgeManager, ShadowHedge, MicroRecovery, TrailingStop, TimeBasedExit)
Week 7: Layer 7 (7 Analysis Templates, PerformanceTracker, ExportEngine — CSV/TXT/ZIP, DailySummary)
Week 8: Layer 8A (Dashboard 13 panels — glassmorphism, all toggle buttons, state badge)
Week 9: Layer 8B (TelegramBot 70 commands, 51 templates, VoiceAlert engine)
Week 10: Integration (G3.01-G3.06, Rollback, FSM, Economic Calendar, WebSocket)
Week 11: QA (Unit, Integration, Backtesting Matrix, Stress Tests)
Week 12: Deployment (Demo → Live, VPS, monitoring)
```

## B.5 MagicNumber Registry (Week 4 — New Detail)

```
Base = MagicNumber sinput (user configured)
+0    = GRID positions
+100  = HEDGE positions
+200  = BUY STOP tree
+300  = SELL STOP tree
+400  = BUY LIMIT tree
+500  = SELL LIMIT tree

e.g., MagicNumber=20260117:
  Grid = 20260117
  Hedge = 20260217
  Buy Stop Tree = 20260317
```

## B.6 Equity Protection 4-Level System (Week 5 — New Spec)

**NEW — Not in Claude AI A3-032 or earlier specs:**

```
Level 0 (Normal): All operations permitted
Level 1 (1.5% DD): Log + dashboard warning → no trading change
Level 2 (3.0% DD): Block new grid EXPANSION only (can still open L1)
Level 3 (5.0% DD): Block ALL new entries + close marginal positions + Telegram
Level 4 (7.5% DD): Close ALL positions + Emergency Lock + voice "equity protection level 4 reached"
```

## B.7 Weekly and Integration Gate Summary (12 Gates)

| Gate | Week | Must Pass Before | Key Criterion |
|------|------|------------------|---------------|
| G1 | 1 | Week 2 | Compiles, logs, saves/loads state |
| G2 | 2 | Week 3 | LevelDetector finds 3-8 XAUUSD levels |
| G3 | 3 | Week 4 | 6-factor confidence scorer + signals at S/R |
| G4 | 4 | Week 5 | Grid opens→TP cycle on Strategy Tester |
| G5 | 5 | Week 6 | All P1-P7 safeguards block correctly |
| G6 | 6 | Week 7 | Full hedge cycle: open→micro-close→recovery |
| G7 | 7 | Week 8A | All 7 templates + CSV export working |
| G8A | 8 | Week 9 | Dashboard 13 panels, no overlap, all toggles |
| G9 | 9 | Week 10 | All 70+ commands respond, 51 templates fire |
| G10 | 10 | Week 11 | Demo 5-day test: 10+ signals, 0 crashes |
| G11 | 11 | Week 12 | Backtest targets met |
| G12 | 12 | Go-live | MT5 deployment checklist cleared |

---

# SECTION C — QA FRAMEWORK (SK_EA_Part8B — CANONICAL)

## C.1 4-Tier QA Architecture

```
TIER 1: Unit Tests        → TestHarness.mq5 (MT5 Script mode, <30s)
TIER 2: Integration Tests → IntegrationSuite.mq5 (Strategy Tester, 1-5 min)
TIER 3: Backtesting Matrix → BatchBacktest.cmd + MT5 Tester (1-12h per symbol)
TIER 4: Stress Tests      → StressTest.mq5 + live demo (48-72h)

Coverage target: 100% critical path, 80% all functions
Regression policy: Any previously-passing test that fails = BLOCKER
```

## C.2 27 Unit Tests (8 Groups)

| Group | Tests | Coverage |
|---|---|---|
| UT-01 ATR Calculator | 4 | ATRCalculator.mqh 100% |
| UT-02 EMA Calculator | 2 | EMACalculator.mqh 100% |
| UT-03 Level Detector | 4 | LevelDetector.mqh critical (MinTouchCount, NoDuplicates, LevelExpiry) |
| UT-04 Lot Sizing | 4 | LotSizingEngine.mqh 100% |
| UT-05 Confidence | 3 | ConfidenceScorer.mqh critical |
| UT-06 Grid Engine | 3 | GridEngine.mqh (MaxLevelsCap, MagicUnique, BreakevenApplied) |
| UT-07 Safeguard | 4 | SafeguardSystem.mqh 100% |
| UT-08 Adaptive | 3 | AdaptiveLearningEngine.mqh critical |
| **TOTAL** | **27** | All critical paths |

Pass requirement: **27/27 (100%)** before any merge to `main`.

## C.3 8 Integration Tests

| ID | Test | Key Assertion |
|---|---|---|
| IT-01 | Full BUY cycle: Support bounce → TP | L1 entry within 3 pips; TP exactly at entryPrice + TP × pipSize |
| IT-02 | Breakeven trigger (3-level grid, 50% reversal) | SL moved to entry on all 3 positions within 2 ticks |
| IT-03 | Hedge activation on breakthrough | SELL hedge = total BUY lots; STATE_HEDGE_ACTIVE reached |
| IT-04 | Daily Loss Guard L4 activation | Entry blocked at $500 loss; STATE_EMERGENCY reached |
| IT-05 | Shadow hedge vs real hedge decision | ShadowHedge_ShouldConvertToReal() correct based on saving vs cost |
| IT-06 | Adaptive engine — streak response | 3 losses → lot -15%; 5 losses → 30-min pause |
| IT-07 | Template 10.1 generation | Response >800 chars, all 10 sections present, no placeholder zeros |
| IT-08 | State machine — full 9-state cycle | All states reachable; invalid transitions blocked |

## C.4 Backtesting Matrix (8 Primary + 2 Secondary)

### Primary Runs (All Must Pass)

| Run | Period | TF | Mode | Min PF | Max DD | Min WinRate |
|---|---|---|---|---|---|---|
| BT-01 | 2020-2025 (5yr) | H1 | Manual | **1.40** | **15%** | 65% |
| BT-02 | 2020-2025 (5yr) | H1 | Auto | 1.40 | 15% | 62% |
| BT-03 | 2020-2025 (5yr) | H4 | Auto | 1.60 | 10% | 68% |
| BT-04 | 2020-2025 (5yr) | H1 | Conservative | 1.30 | 8% | 70% |
| BT-05 | 2020-2025 (5yr) | H1 | Aggressive | 1.70 | 18% | 60% |
| BT-06 | 2022-2023 (bear) | H1 | Auto | 1.30 | 15% | 60% |
| BT-07 | 2023-2024 (bull) | H1 | Auto | 1.60 | 10% | 68% |
| BT-08 | 2024-2025 (volatile) | H1 | Auto | 1.40 | 13% | 63% |

**Blockers: PF <1.40 OR MaxDD >15% OR Net Profit ≤0 → HARD FAIL, no go-live.**

### Secondary (Sanity Checks)
- BT-09: EURUSD 2022-2024 H1 → PF ≥1.2 (EA optimised for gold, lower target)
- BT-10: GBPUSD 2022-2024 H1 → PF ≥1.1 (sanity only)

### Parameter Sensitivity (BT-01 only)
Run BT-01 four more times, varying ONE parameter each:
- GridSpacing ±5 pips → PF change < ±0.2
- TakeProfit ±5 pips → PF change < ±0.15
- BounceDistance ±10 pips → PF change < ±0.20
- MinConfidence ±10 pts → PF change < ±0.25
If any causes PF drop >0.3 → EA is over-fitted → investigate.

## C.5 8 Stress Tests

| Test | Scenario | Pass Criterion |
|---|---|---|
| ST-01 | Extreme spread (80 pips vs 50 max) | New entry blocked within 1 tick; existing positions unaffected |
| ST-02 | Real high-impact news (NFP) | No trades in 35-min pre-event window (verified in MT5 log) |
| ST-03 | VPS network drop 60 seconds | EA operational within 2 min of reconnect; no orphaned positions |
| ST-04 | Overnight VPS restart | State restored within 30s; no position tracking loss |
| ST-05 | 200-trade endurance (7 days demo) | No crashes; daily summaries received; memory footprint stable |
| ST-06 | 20-level BUY grid + 300-pip adverse | Grid respects MaxGridLevels; hedge locks loss; equity >MaxDD floor |
| ST-07 | 200 Telegram messages in 10 seconds | No "429 Too Many Requests" crash; all delivered with acceptable delay |
| ST-08 | All P1-P7 safeguards simultaneously | Highest-priority (P2 daily loss) governs; log shows correct priority |

---

# SECTION D — MT5 DEPLOYMENT (SK_EA_Part8C — CANONICAL)

## D.1 VPS Requirements

| Component | Minimum | Recommended |
|---|---|---|
| OS | Windows Server 2019 | Windows Server 2022 |
| CPU | 2 vCPU @ 2.0 GHz | 4 vCPU @ 3.0 GHz |
| RAM | 4 GB | 8 GB |
| Storage | 60 GB SSD | 120 GB SSD |
| Network | 100 Mbps, <50ms to broker | 1 Gbps, <10ms |
| Uptime SLA | 99.5% | 99.9% |

## D.2 Recommended VPS Providers

| Provider | Plan | Latency IC Markets NY | Monthly |
|---|---|---|---|
| Contabo VPS S | 4 vCPU, 8GB, 200GB SSD | ~18ms | ~$6.50 |
| AWS Lightsail (us-east-1) | 2 vCPU, 4GB | ~8ms | ~$20 |
| Vultr New York | 4 vCPU, 8GB | ~12ms | ~$24 |
| Kamatera New York | 4 vCPU, 8GB | ~10ms | ~$22 |

## D.3 WebRequest URLs to Add in MT5 (Phase B-006)

```
https://api.telegram.org       (Telegram bot API — mandatory)
https://nfs.faireconomy.media  (ForexFactory news — mandatory)
https://api.openai.com         (External AI — optional)
```

## D.4 Demo → Live Transition Requirements

**ALL must be YES before going live:**
- 2+ weeks continuous demo without crash
- 30+ completed demo trades
- All 8 stress tests passed
- Demo win rate ≥60% over 30 trades
- Zero crashes in 2-week period
- Daily summaries received correctly every day
- Hedge system tested (≥1 hedge event resolved)
- 72-hour unattended operation confirmed

## D.5 Live vs Demo Starting Settings

| Parameter | Demo | Live Start | Live Full |
|---|---|---|---|
| LotSize | 0.24 | **0.10** | 0.24 |
| MaxLotSize | 1.00 | **0.20** | 0.50 |
| MaxGridLevels | 8 | **4** | 8 |
| MaxDrawdownPercent | 5.0% | **3.0%** | 5.0% |
| DailyLossLimitPercentage | 5.0% | **3.0%** | 5.0% |
| EnableAutoMode | true | **false (Manual first)** | true |

## D.6 Production Monitoring Thresholds

| Metric | Green | Yellow/Alert | Red/Intervene |
|---|---|---|---|
| Daily loss | <1.5% | 1.5-3% | >3% in one day |
| Weekly DD | <5% | 5-7% | >7% in one week |
| Consecutive losses | 0-4 | 5-6 | 7+ in a row |
| Telegram silent | <1h | 1-4h | >4h → RDP immediately |
| Margin level | >500% | 200-500% | <300% → manual review |

## D.7 15-Item Pre-Live Go/No-Go Matrix

```
1. Demo ≥14 days without crash              YES / NO
2. Demo ≥30 completed trades               YES / NO
3. Demo win rate ≥60%                      YES / NO
4. Demo profit factor ≥1.4                YES / NO
5. Demo max drawdown ≤10%                  YES / NO
6. All 27 unit tests pass                  YES / NO
7. All 8 integration tests pass            YES / NO
8. Backtest BT-01 PF ≥1.40               YES / NO
9. Telegram bot responding <2s             YES / NO
10. VPS uptime >99% last 30 days           YES / NO
11. Broker raw spread account active       YES / NO
12. MaxDrawdownPercent set to 3% (conservative) YES / NO
13. MaxLotSize set to 0.10 (conservative)  YES / NO
14. Emergency stop tested and working      YES / NO
15. Account balance ≥ recommended minimum  YES / NO

GO LIVE ONLY IF ALL 15 CHECKS = YES
```

## D.8 EA File Versioning Format

```
v[MAJOR].[MINOR].[PATCH]-[stage]

MAJOR: Breaking change (new architecture, incompatible parameters)
MINOR: New feature added
PATCH: Bug fix only
stage: alpha / beta / rc / release

Examples:
  v1.0.0-release   = Initial production
  v1.1.0-release   = Added 3 new Telegram commands
  v1.1.1-release   = Fixed ATR edge case
  v2.0.0-beta      = New AI engine architecture
```

---

# SECTION E — PERPLEXITY CONFLICT REGISTER (10 Conflicts C-01 to C-10)

**Note:** This is the PERPLEXITY series conflict register (different from Claude AI CON-001 to CON-023). Contains unique resolutions for Perplexity-specific conflicts.

| ID | Topic | Decision |
|---|---|---|
| C-01 | Max Grid Levels: 30 vs 8-20 | Range 1-20, default 8, max 20 (30-level retired) |
| C-02 | Toggle Count: 9 vs 12 | 12 toggles final (original 9 + Toggle 10 Chart Drawing, 11 Correlation Tracker, 12 Adaptive Grid) |
| C-03 | Platform: MT4+MT5 vs MT5 only | MT5/MQL5 primary; AI/WebSocket/TTS are MT5-only |
| C-04 | Candlestick count: 26 (11+15) vs 26 (11+8+7) | 26 patterns: 11 single, 8 double, 7 triple |
| C-05 | Fibonacci: 4 vs 5 levels | 5 levels: 23.6, 38.2, 50.0, 61.8, 78.6 |
| C-06 | Level Invalidation: 3-breach vs single breakthrough | BOTH apply: single clean breakthrough → hedge; 3 strong-breach → permanent invalidation |
| C-07 | MaxSpread range: 2-20 vs 50-100 for exotics | Range 0-50, default 5, 0=disabled |
| C-08 | Feature Count: 192 vs 372+ | "192" = planning artefact; canonical = full enumeration (300+) |
| C-09 | LotSizingMethod: ATRBased/AIBased present? | ATRBased AND AIBased are implemented options |
| C-10 | Events: 27 promised vs 25 delivered | **25 core events E001-E025 in Perplexity series** (vs Claude AI 27) |

**CRITICAL:** C-10 confirms Perplexity uses 25-event system (not 27). Claude AI canonical = 27 events. AUTH-09: Claude AI wins.

**Toggle definitions conflict — C-02:**
- Perplexity C-02: Toggle 10=Chart Drawing, 11=Correlation Tracker, 12=Adaptive Grid
- Perplexity Section 7.5.4: Toggle 10=No-Loss, 11=Force Close Prevention, 12=Adaptive Learning
- Claude AI canonical: Toggles not explicitly numbered 10/11/12
→ Developer must verify final toggle assignments against Claude AI authoritative docs.

---

# SECTION F — NEW CONTENT UNIQUE TO PERPLEXITY PART8 (NOT IN CLAUDE AI)

## F.1 OrderRouter Retry Logic (Week 4 — New Detail)

```mql5
// Retry on specific retcodes only:
if(result.retcode == TRADE_RETCODE_REQUOTE ||
   result.retcode == TRADE_RETCODE_PRICE_CHANGED) {
    // Wait 200ms then retry (up to 3 attempts)
    Sleep(200);
    OrderSend(request, result);
}
// All retcode → human-readable error string mapping required
// Error mapping table: TRADE_RETCODE_* → LOG_ERROR strings
```

## F.2 Time-Based Exit Engine (Week 6 — New Feature)

**COMPLETELY NEW — not in Claude AI 27 events or any prior spec:**

```
TimeBasedExitEngine.mqh:
  MaxPositionLifeHours (int, default 48) — close if position open longer than N hours
  SessionCloseHour (int) — close all positions at this server hour if SessionCloseEnabled=true
  SessionCloseEnabled (bool, default false)

Checks every OnTimer (60s): for each open position, if (TimeCurrent() - openTime) > MaxPositionLifeHours * 3600: close at market

close_reason in trades.csv: "TIME_EXPIRY" or "SESSION_CLOSE"
```

## F.3 PositionCorrelationTracker (Week 5 — New Feature)

Part of Toggle 11 in Perplexity C-02 framework (Correlation Tracker):

```
MaxCorrelatedExposure (double) — max total lots across correlated symbols
Monitored pairs: XAUUSD + XAGUSD (high correlation)

If XAUUSD and XAGUSD both have open BUY positions AND correlation > 0.85:
  Block new BUY entry on second symbol
  Telegram: "⚠️ Correlated exposure warning: XAUUSD + XAGUSD exceed MaxCorrelatedExposure"
```

## F.4 Budget / Cost Estimate (Week Overview — New)

```
Estimated total project budget: $25,000 – $35,000 USD
Platform: MetaTrader 5 (MQL5)
Primary deployment: XAUUSD (Gold Spot)
Total working days: 60 (12 weeks × 5 days)
Target: Fully tested, deployed live EA by end of Week 12
```

---

*Batch 18 complete. Total files fully read: 98 of 147 (10 files this batch).*
*Remaining: 49 files.*
*All Perplexity GAP Closure files now READ. Next: MQL5 source module files (9 unread), Merged Foundation files (4 large), Old CLAUDE AI files, Verification files.*
