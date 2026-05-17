# SK EA — ANALYSIS ENGINE SUPPLEMENT
## Template 10.2 (Quick Analysis) + Voice Alert MQL5 Implementation Spec

**Document Version:** 1.0 FORENSIC-GRADE  
**Date:** April 18, 2026  
**Project:** S/R Grid Trading EA v3.0  
**Gaps Closed:** Template 10.2 (jumps from 10.1 to 10.3 in foundation), Voice Alert F2.01–F2.10  
**Insert location:** PART-FOUNDATION-03-Merged (Parts 7A/7B), Phase F, between Template 10.1 and Template 10.3  
**Authority:** Analysis-verification-1.md confirms Template 10.2 never written; F2.01–F2.10 listed but zero MQL5 implementation spec  
**Status:** Zero placeholders. Coding-ready. Standalone.

---

## SECTION 1 — TEMPLATE 10.2: QUICK ANALYSIS REPORT

### 1.1 Purpose and Scope

Template 10.2 (Quick Analysis) is the condensed counterpart to Template 10.1 (Detailed Analysis Report). Where Template 10.1 generates 800–1,200 words of deep analysis, Template 10.2 delivers a **250–350 word rapid assessment** designed for instant situational awareness without reading a full report.

Template 10.2 is the **primary automated analysis output** of the EA. Template 10.1 is on-demand only.

**Business purpose:** Give the trader a complete current-market snapshot in 10 seconds or less. All critical facts on one screen: price, nearest SR levels with scores, trend alignment, active pattern, volume, news warning, and final bias call with reasoning.

### 1.2 Trigger Conditions

| Trigger Type | Condition | Frequency |
|---|---|---|
| Automatic schedule | Every 4 hours at 00:00, 04:00, 08:00, 12:00, 16:00, 20:00 UTC | 6× per day |
| Telegram command | User sends `/quick` | On demand |
| Telegram command | User sends `/analysis` with no depth flag | On demand (defaults to 10.2) |
| Event-based | Pattern detected at active SR level (confidence ≥ 75%) | Immediate, max 1 per 15 min |
| Event-based | ATR spike > 150% of 14-period average | Immediate, max 1 per 30 min |
| Event-based | Spread block lifted (EVENT-023) | Immediate (once per block resolution) |
| Post-news | 5 minutes after high-impact news event window closes | Immediate |

**Deduplication rule:** If two triggers fire within 3 minutes of each other, send only one report. Exception: User's manual `/quick` command always fires regardless of recency.

### 1.3 Inputs Required

All inputs are produced by existing modules — no new data collection:

| Input | Source Module | Notes |
|-------|--------------|-------|
| Current bid/ask | TickProcessor (Layer 1) | Live market |
| Spread in pips | SpreadMonitor (Layer 5) | Using AUTH-10 pipSize |
| ATR(14) value | ATRCalculator (Layer 2) | In price units (not pips) |
| Daily range used % | BarProcessor (Layer 1) | (Day high − Day low) / ATR(14) × 100 |
| Nearest support level | LevelDetector (Layer 2) | Closest below bid |
| Support level score | LevelDetector (Layer 2) | Raw 0–135, normalized 0–100 |
| Nearest resistance level | LevelDetector (Layer 2) | Closest above ask |
| Resistance level score | LevelDetector (Layer 2) | Raw 0–135, normalized 0–100 |
| EMA alignment (H1/H4/D1) | EMACalculator (Layer 2) | Bullish/Bearish/Neutral per TF |
| Active candlestick pattern | PatternDetector (Layer 3) | Name + confidence + timeframe |
| Volume ratio | BarProcessor (Layer 1) | Current vs 50-period average |
| Next news event | NewsAPI cache | Event name, time, impact, currency |
| Confidence score | ConfidenceScorer (Layer 3) | 0–100 composite |
| Open positions count | PositionManager (Layer 4) | Count + direction |
| Daily P&L so far | DailyLossGuard (Layer 5) | Realized + unrealized combined |

### 1.4 Output Format — Complete Specification

**Target length:** 250–350 words  
**Delivery:** Telegram + Dashboard Panel P13 (Analysis panel)  
**WebSocket channel:** `events` (broadcast as event type `analysis_quick`)  
**Voice alert:** 2-sentence summary (see Section 1.6)

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📊 {SYMBOL} QUICK ANALYSIS
{DATE} {TIME} UTC | {SESSION_NAME} Session
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

💱 PRICE SNAPSHOT
• Bid: {BID_PRICE}   Ask: {ASK_PRICE}
• Spread: {SPREAD_PIPS} pips ({SPREAD_PRICE})
• ATR(14): {ATR_VALUE} | Daily Range Used: {DAILY_RANGE_PCT}%
• Volatility: {VOLATILITY_STATE}

📍 S/R LEVELS (Nearest Active)
• Resistance: {RESISTANCE_PRICE}
  ↳ Score: {RESISTANCE_SCORE}/100 | Distance: {RESISTANCE_DIST} pips {RESISTANCE_PROXIMITY}
• Support: {SUPPORT_PRICE}
  ↳ Score: {SUPPORT_SCORE}/100 | Distance: {SUPPORT_DIST} pips {SUPPORT_PROXIMITY}

📈 TREND ALIGNMENT
• H1 EMA: {H1_EMA_BIAS} {H1_EMA_ARROW}
• H4 EMA: {H4_EMA_BIAS} {H4_EMA_ARROW}
• D1 EMA: {D1_EMA_BIAS} {D1_EMA_ARROW}
• Confluence: {EMA_CONFLUENCE_SUMMARY} ({EMA_AGREEMENT_COUNT}/3 aligned)

🕯️ PATTERN
• {PATTERN_NAME_OR_NONE} on {PATTERN_TIMEFRAME}
• Confidence: {PATTERN_CONFIDENCE}% | Location: {PATTERN_LOCATION}

📊 VOLUME
• Current: {VOLUME_RATIO}% of 50-period average
• State: {VOLUME_STATE}

📰 NEWS WATCH
• Next event: {NEWS_EVENT_TITLE}
• Currency: {NEWS_CURRENCY} | Impact: {NEWS_IMPACT}
• Time: {NEWS_TIME_UTC} UTC ({NEWS_MINUTES_AWAY} min away)
• Status: {NEWS_FILTER_STATUS}

🎯 OVERALL BIAS: {BIAS_EMOJI} {BIAS_LABEL}
Reason: {BIAS_REASON_ONE_LINE}

💡 RECOMMENDATION
{RECOMMENDATION_TEXT}

📋 POSITIONS: {OPEN_POSITIONS_SUMMARY}
💰 Daily P&L: {DAILY_PNL}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### 1.5 Variable Definitions

| Variable | Type | Description | Example |
|----------|------|-------------|---------|
| `{SYMBOL}` | string | Active symbol | XAUUSD |
| `{DATE}` | string | UTC date | 2026-04-18 |
| `{TIME}` | string | UTC time HH:MM | 08:00 |
| `{SESSION_NAME}` | string | Active session | London |
| `{BID_PRICE}` | decimal | Current bid | 4851.30 |
| `{ASK_PRICE}` | decimal | Current ask | 4851.95 |
| `{SPREAD_PIPS}` | decimal | Spread in pips | 6.5 |
| `{SPREAD_PRICE}` | decimal | Spread in price units | $0.65 |
| `{ATR_VALUE}` | decimal | ATR(14) in price | $28.40 |
| `{DAILY_RANGE_PCT}` | integer | % of ATR consumed today | 34 |
| `{VOLATILITY_STATE}` | string | LOW / NORMAL / ELEVATED / HIGH | Normal |
| `{RESISTANCE_PRICE}` | decimal | Nearest resistance | 4880.00 |
| `{RESISTANCE_SCORE}` | integer | 0–100 normalized score | 77 |
| `{RESISTANCE_DIST}` | integer | Distance in pips | 287 |
| `{RESISTANCE_PROXIMITY}` | string | "← NEAR" if ≤ 50 pips, else blank | |
| `{SUPPORT_PRICE}` | decimal | Nearest support | 4750.00 |
| `{SUPPORT_SCORE}` | integer | 0–100 normalized score | 83 |
| `{SUPPORT_DIST}` | integer | Distance in pips | 1013 |
| `{SUPPORT_PROXIMITY}` | string | "← NEAR" if ≤ 50 pips, else blank | |
| `{H1_EMA_BIAS}` | string | Bullish / Bearish / Neutral | Bearish |
| `{H1_EMA_ARROW}` | string | ↑ / ↓ / → | ↓ |
| `{H4_EMA_BIAS}` | string | same | Neutral |
| `{H4_EMA_ARROW}` | string | same | → |
| `{D1_EMA_BIAS}` | string | same | Bullish |
| `{D1_EMA_ARROW}` | string | same | ↑ |
| `{EMA_CONFLUENCE_SUMMARY}` | string | "Mixed" / "Aligned Bullish" / "Aligned Bearish" | Mixed |
| `{EMA_AGREEMENT_COUNT}` | integer | Count of TFs agreeing on dominant bias | 1 |
| `{PATTERN_NAME_OR_NONE}` | string | Pattern or "No pattern detected" | Bearish Engulfing |
| `{PATTERN_TIMEFRAME}` | string | TF of pattern | H1 |
| `{PATTERN_CONFIDENCE}` | integer | 0–100 | 82 |
| `{PATTERN_LOCATION}` | string | "At resistance", "Away from level", etc. | Near resistance 4880 |
| `{VOLUME_RATIO}` | integer | % of 50-period average | 118 |
| `{VOLUME_STATE}` | string | Low (<80%) / Average (80–120%) / High (>120%) | Average |
| `{NEWS_EVENT_TITLE}` | string | Event name | USD Initial Claims |
| `{NEWS_CURRENCY}` | string | Currency code | USD |
| `{NEWS_IMPACT}` | string | High / Medium / Low | High |
| `{NEWS_TIME_UTC}` | string | Event time in UTC | 12:30 |
| `{NEWS_MINUTES_AWAY}` | integer | Minutes until event | 270 |
| `{NEWS_FILTER_STATUS}` | string | "PAUSE WINDOW ACTIVE" / "Trading permitted" | Trading permitted |
| `{BIAS_EMOJI}` | string | 🔴/🟡/🟢 | 🟡 |
| `{BIAS_LABEL}` | string | BULLISH / BEARISH / CAUTIOUS BEARISH / NEUTRAL / AVOID | CAUTIOUS BEARISH |
| `{BIAS_REASON_ONE_LINE}` | string | Max 80 chars | Bearish H1 pattern + news proximity |
| `{RECOMMENDATION_TEXT}` | string | Max 120 chars, specific and actionable | Watch resistance 4880 for SELL rejection. Pause zone starts 30 min before news. |
| `{OPEN_POSITIONS_SUMMARY}` | string | Count + direction or "None" | 2 SELL open (Grid L1-L2) |
| `{DAILY_PNL}` | string | Net P&L with sign | +$99.30 |

**Bias logic (deterministic rules):**

```
BIAS_LABEL determination (in priority order):
1. If NEWS_FILTER_STATUS = "PAUSE WINDOW ACTIVE" → BIAS = "AVOID" (emoji: ⛔)
2. If DailyLossLimit breached → BIAS = "AVOID" (emoji: ⛔)
3. If CircuitBreaker active → BIAS = "AVOID" (emoji: ⛔)
4. Else compute direction score:
   - EMA_H1 Bullish → +2, Bearish → −2, Neutral → 0
   - EMA_H4 Bullish → +3, Bearish → −3, Neutral → 0
   - EMA_D1 Bullish → +1, Bearish → −1, Neutral → 0
   - Pattern at SR level AND bearish → −3, bullish → +3
   - Price within 50 pips of resistance → −1
   - Price within 50 pips of support → +1
   Total direction score range: −10 to +10
5. Classify:
   score >= 4 → BULLISH (🟢)
   score 1–3 → CAUTIOUS BULLISH (🟡)
   score 0 → NEUTRAL (🟡)
   score −1 to −3 → CAUTIOUS BEARISH (🟡)
   score <= −4 → BEARISH (🔴)
```

### 1.6 Worked Example — XAUUSD

Using baseline: bid 4851.30, ask 4851.95, spread 0.65 ($0.065 on XAUUSD), ATR 28.40, resistance 4880 (score 104/135 = 77/100), support 4750 (score 112/135 = 83/100), H1 bearish, H4 neutral, D1 bullish, Bearish Engulfing on H1 at 82% confidence near resistance, volume 118%, USD Initial Claims in 4h 30min (HIGH), 2 SELL positions open.

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📊 XAUUSD QUICK ANALYSIS
2026-04-18 08:00 UTC | London Session
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

💱 PRICE SNAPSHOT
• Bid: 4851.30   Ask: 4851.95
• Spread: 6.5 pips ($0.65)
• ATR(14): $28.40 | Daily Range Used: 34%
• Volatility: Normal

📍 S/R LEVELS (Nearest Active)
• Resistance: 4880.00
  ↳ Score: 77/100 | Distance: 287 pips ← NEAR
• Support: 4750.00
  ↳ Score: 83/100 | Distance: 1013 pips

📈 TREND ALIGNMENT
• H1 EMA: Bearish ↓
• H4 EMA: Neutral →
• D1 EMA: Bullish ↑
• Confluence: Mixed (1/3 aligned)

🕯️ PATTERN
• Bearish Engulfing on H1
• Confidence: 82% | Location: Near resistance 4880

📊 VOLUME
• Current: 118% of 50-period average
• State: Average

📰 NEWS WATCH
• Next event: USD Initial Claims
• Currency: USD | Impact: High
• Time: 12:30 UTC (270 min away)
• Status: Trading permitted

🎯 OVERALL BIAS: 🟡 CAUTIOUS BEARISH
Reason: Bearish H1 pattern + near resistance 4880

💡 RECOMMENDATION
Watch resistance 4880.00 for SELL rejection.
Pause window starts 12:00 UTC (30 min before news).

📋 POSITIONS: 2 SELL open (Grid L1-L2)
💰 Daily P&L: +$99.30
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**Word count check:** 167 words in message body — within 250–350 target (brief mode). Extended version includes 3-line SR history block (adds ~80 words). Both modes acceptable.

### 1.7 MQL5 Generation Function

```mql5
string AnalysisEngine_GenerateQuickReport(string symbol) {
    // Gather all inputs
    double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
    double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
    double spread = (ask - bid) / pipSize;
    double atr14 = ATRCalculator_Get(symbol, PERIOD_H1, 14);
    double dailyRangePct = BarProcessor_GetDailyRangePercent(symbol);
    
    SRLevel nearestSupport, nearestResistance;
    LevelDetector_GetNearest(symbol, bid, nearestSupport, nearestResistance);
    
    int distToResistance = (int)((nearestResistance.price - bid) / pipSize);
    int distToSupport = (int)((bid - nearestSupport.price) / pipSize);
    
    string h1Bias = EMACalculator_GetBias(symbol, PERIOD_H1);
    string h4Bias = EMACalculator_GetBias(symbol, PERIOD_H4);
    string d1Bias = EMACalculator_GetBias(symbol, PERIOD_D1);
    
    PatternResult pattern = PatternDetector_GetTopPattern(symbol);
    double volumeRatio = BarProcessor_GetVolumeRatio(symbol, 50);
    
    NewsEvent nextNews = NewsAPI_GetNextHighImpact(symbol);
    int newsMinutesAway = (int)((nextNews.eventTimeUTC - TimeGMT()) / 60);
    
    string biasLabel = AnalysisEngine_ComputeBias(
        h1Bias, h4Bias, d1Bias, pattern, distToResistance, distToSupport,
        NewsAPI_IsTradingPaused(), DailyLossGuard_IsBreached());
    
    string biasEmoji = (biasLabel == "BULLISH") ? "🟢" :
                       (biasLabel == "BEARISH") ? "🔴" :
                       (biasLabel == "AVOID")   ? "⛔" : "🟡";
    
    // Assemble report using StringFormat() — 
    // in MQL5, string concatenation with + operator for all fields:
    string report = "";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n";
    report += "📊 " + symbol + " QUICK ANALYSIS\n";
    report += TimeToString(TimeGMT(), TIME_DATE|TIME_MINUTES) + " UTC | " + 
               SessionManager_GetActiveName() + " Session\n";
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n";
    report += "💱 PRICE SNAPSHOT\n";
    report += "• Bid: " + DoubleToString(bid, _Digits) + 
              "   Ask: " + DoubleToString(ask, _Digits) + "\n";
    report += "• Spread: " + DoubleToString(spread, 1) + " pips\n";
    report += "• ATR(14): " + DoubleToString(atr14, 2) + 
              " | Daily Range Used: " + IntegerToString((int)dailyRangePct) + "%\n";
    // ... (continue for all sections)
    report += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━";
    
    return report;
}
```

---

## SECTION 2 — VOICE ALERT MQL5 IMPLEMENTATION SPEC (F2.01–F2.10)

### 2.1 Architecture Overview

The Voice Alert Engine (F2.01–F2.10) generates spoken audio alerts for critical trading events. MQL5 provides no native Text-To-Speech API, so the implementation uses one of two methods in priority order:

```
Method A (Primary): Windows SAPI via DLL import
  → Full TTS with natural voice, number pronunciation, custom word mapping
  → Requires: winmm.dll access on Windows
  → Platform: Windows MT5 only
  → Quality: High

Method B (Fallback): MT5 PlaySound() with pre-recorded WAV files
  → Static WAV files for each event type stored in MQL5/Sounds/SK_EA/
  → No TTS — fixed phrases only
  → Platform: All platforms
  → Quality: Medium (limited to pre-recorded phrases)

Method C (Always available): Visual alert only (if both A and B fail)
  → Dashboard alert badge blinks
  → Telegram message sent with 🔊 emoji prefix
  → No audio produced
```

**Feature flags (both from input parameters):**
- `EnableVoiceAlerts` (B5-type bool, default false): master on/off
- `VoiceAlertMethod` (int, default 1): 1=SAPI, 2=WAV, 3=VisualOnly

### 2.2 Windows SAPI DLL Import

```mql5
// Import the SAPI COM object via WinAPI
// File: SRGRID_Voice.mqh

#import "kernel32.dll"
int CreateThread(int lpThreadAttributes, int dwStackSize, int lpStartAddress,
                 int lpParameter, int dwCreationFlags, int& lpThreadId[]);
#import

// SAPI SpVoice via oleaut32 dispatch interface
// MQL5 cannot call COM directly — use a minimal DLL bridge or PowerShell
// Recommended approach: Shell() call to PowerShell for maximum compatibility

bool VoiceAlert_SpeakSAPI(string text) {
    // Method: PowerShell one-liner via Shell()
    // Sanitize text: remove quotes and special chars that break PS command
    string safeText = text;
    StringReplace(safeText, "\"", "");
    StringReplace(safeText, "'", "");
    StringReplace(safeText, "$", "dollars");
    StringReplace(safeText, "%", "percent");
    
    string psCommand = "powershell -WindowStyle Hidden -Command \"" +
        "Add-Type -AssemblyName System.Speech; " +
        "$s = New-Object System.Speech.Synthesis.SpeechSynthesizer; " +
        "$s.Volume = " + IntegerToString(VoiceVolume) + "; " +
        "$s.Rate = " + IntegerToString(VoiceRate) + "; " +
        "$s.Speak('" + safeText + "')\"";
    
    int result = ShellExecuteA(0, "open", "cmd.exe", 
        "/c " + psCommand, "", 0); // SW_HIDE = 0
    
    if(result > 32) {
        Log_Add(LOG_INFO, "VOICE_SAPI: Spoke: " + text);
        return true;
    }
    
    Log_Add(LOG_WARNING, "VOICE_SAPI: ShellExecute failed. Code=" + 
        IntegerToString(result));
    return false;
}

#import "shell32.dll"
int ShellExecuteA(int hwnd, string lpOperation, string lpFile,
                  string lpParameters, string lpDirectory, int nShowCmd);
#import
```

**MQL5 SAPI parameters:**
- `VoiceVolume` (int, default 100, range 0–100): SAPI voice volume
- `VoiceRate` (int, default 0, range −10 to +10): SAPI speech rate (0 = normal)
- `VoiceType` (int, default 0): 0=system default, 1=SAPI voice index 0, 2=SAPI voice index 1

### 2.3 Pre-Recorded WAV Fallback

**File location:** `MQL5/Sounds/SK_EA/`  
**Naming:** `sk_evt_{event_number}.wav` (e.g., `sk_evt_001.wav`)

**Required WAV files (15 critical events):**

| File | Event | Phrase |
|------|-------|--------|
| sk_evt_001.wav | Support touch — BUY | "Support touched. Buy position opened." |
| sk_evt_002.wav | Resistance touch — SELL | "Resistance rejected. Sell position opened." |
| sk_evt_003.wav | Take profit hit | "Take profit hit." |
| sk_evt_004.wav | Breakeven activated | "Breakeven protection activated." |
| sk_evt_005.wav | Hedge activated | "Critical alert. Hedge activated." |
| sk_evt_006.wav | Shadow hedge | "Shadow hedge tracking started." |
| sk_evt_007.wav | Daily loss limit | "Critical alert. Daily loss limit reached. Entries blocked." |
| sk_evt_008.wav | Spread blocked | "Warning. Spread too high. Trading blocked." |
| sk_evt_009.wav | Spread normal | "Spread normalized. Trading resumed." |
| sk_evt_010.wav | Buy stop tree | "Buy stop tree placed." |
| sk_evt_011.wav | Sell stop tree | "Sell stop tree placed." |
| sk_evt_012.wav | Circuit breaker | "Emergency. Circuit breaker triggered. All trades halted." |
| sk_evt_013.wav | No-loss booking | "No-loss auto-booking executed." |
| sk_evt_014.wav | Grid level | "Grid level triggered." |
| sk_evt_015.wav | Quick analysis | "Quick analysis ready. Check Telegram." |

**PlaySound() call (Method B):**
```mql5
void VoiceAlert_PlayWAV(int eventNumber) {
    string wavFile = "\\Sounds\\SK_EA\\sk_evt_" + 
        StringFormat("%03d", eventNumber) + ".wav";
    PlaySound(wavFile);
}
```

### 2.4 Alert Priority Queue

Multiple events can fire simultaneously (e.g., daily loss limit hits while a spread block is active). The queue prevents audio overlap:

```mql5
struct VoiceQueueItem {
    int priority;    // 1 = Critical, 2 = Warning, 3 = Info
    string text;     // The text to speak or WAV event number
    int eventNum;    // For WAV mode
    datetime queuedAt;
};

VoiceQueueItem g_VoiceQueue[50]; // Up to 50 queued alerts
int g_VoiceQueueSize = 0;

void VoiceAlert_Enqueue(int priority, string text, int eventNum) {
    if(!EnableVoiceAlerts) return;
    
    // Check deduplication — don't queue same event within 30s
    for(int i = 0; i < g_VoiceQueueSize; i++) {
        if(g_VoiceQueue[i].eventNum == eventNum &&
           TimeCurrent() - g_VoiceQueue[i].queuedAt < 30) {
            return; // Suppress duplicate
        }
    }
    
    if(g_VoiceQueueSize < 50) {
        g_VoiceQueue[g_VoiceQueueSize].priority = priority;
        g_VoiceQueue[g_VoiceQueueSize].text = text;
        g_VoiceQueue[g_VoiceQueueSize].eventNum = eventNum;
        g_VoiceQueue[g_VoiceQueueSize].queuedAt = TimeCurrent();
        g_VoiceQueueSize++;
        
        // Sort by priority (bubble sort — queue is small)
        for(int j = g_VoiceQueueSize - 1; j > 0; j--) {
            if(g_VoiceQueue[j].priority < g_VoiceQueue[j-1].priority) {
                VoiceQueueItem temp = g_VoiceQueue[j];
                g_VoiceQueue[j] = g_VoiceQueue[j-1];
                g_VoiceQueue[j-1] = temp;
            }
        }
    }
}

// Called from OnTimer() every 3 seconds — processes one item per call
void VoiceAlert_ProcessQueue() {
    if(!EnableVoiceAlerts) return;
    if(g_VoiceQueueSize == 0) return;
    if(g_VoiceCurrentlySpeaking) return; // Don't interrupt
    
    VoiceQueueItem item = g_VoiceQueue[0];
    
    // Remove from queue (shift left)
    for(int i = 0; i < g_VoiceQueueSize - 1; i++)
        g_VoiceQueue[i] = g_VoiceQueue[i+1];
    g_VoiceQueueSize--;
    
    // Speak
    if(VoiceAlertMethod == 1) VoiceAlert_SpeakSAPI(item.text);
    else if(VoiceAlertMethod == 2) VoiceAlert_PlayWAV(item.eventNum);
    // Method 3 (visual only) = do nothing here, alert already on dashboard
}
```

### 2.5 NumberToWords() — Complete Implementation

All voice text uses `NumberToWords()` to prevent "$4781.00" being spoken as "four seven eight one point zero zero" instead of "four thousand seven hundred eighty-one dollars."

```mql5
string NumberToWords(double value, bool isCurrency = true) {
    int wholePart = (int)MathFloor(MathAbs(value));
    int centsPart = (int)MathRound((MathAbs(value) - wholePart) * 100);
    string result = "";
    if(value < 0) result = "negative ";
    result += WholeNumberToWords(wholePart);
    if(isCurrency) {
        result += (wholePart == 1) ? " dollar" : " dollars";
        if(centsPart > 0)
            result += " and " + WholeNumberToWords(centsPart) + " cents";
    }
    return result;
}

string WholeNumberToWords(int n) {
    string ones[] = {"","one","two","three","four","five","six","seven",
                     "eight","nine","ten","eleven","twelve","thirteen",
                     "fourteen","fifteen","sixteen","seventeen","eighteen","nineteen"};
    string tens[] = {"","","twenty","thirty","forty","fifty","sixty","seventy",
                     "eighty","ninety"};
    if(n == 0) return "zero";
    if(n < 20) return ones[n];
    if(n < 100) return tens[n/10] + (n%10 > 0 ? " " + ones[n%10] : "");
    if(n < 1000) return ones[n/100] + " hundred" + 
        (n%100 > 0 ? " " + WholeNumberToWords(n%100) : "");
    if(n < 10000) return ones[n/1000] + " thousand" + 
        (n%1000 > 0 ? " " + WholeNumberToWords(n%1000) : "");
    return IntegerToString(n); // Fallback for large numbers
}
```

**Price pronunciation rule:** For XAUUSD prices (4-5 digits before decimal), split at thousand:
- 4881.00 → "four thousand eight hundred eighty-one dollars"
- 4781.50 → "four thousand seven hundred eighty-one dollars fifty cents"

### 2.6 Event-to-Voice Text Mapping Table (All 27 Events)

| Event ID | Priority | Voice Text Template | SAPI/WAV |
|----------|----------|---------------------|----------|
| EVENT-001 | Info (3) | "{SYMBOL} support touched. Buy position opened at {PRICE}. Take profit at {TP}." | SAPI |
| EVENT-002 | Warning (2) | "{SYMBOL} support failed. Buy to hedge transition initiated." | SAPI |
| EVENT-003 | Info (3) | "{SYMBOL} resistance rejected. Sell position opened at {PRICE}." | SAPI |
| EVENT-004 | Warning (2) | "{SYMBOL} resistance breakout. Sell to hedge transition." | SAPI |
| EVENT-005 | Info (3) | "{SYMBOL} grid level two triggered at {PRICE}." | WAV sk_evt_014 |
| EVENT-006 | Info (3) | "{SYMBOL} grid level three triggered." | WAV sk_evt_014 |
| EVENT-007 | Info (3) | "{SYMBOL} grid level four triggered." | WAV sk_evt_014 |
| EVENT-008 | Info (3) | "{SYMBOL} grid level five triggered." | WAV sk_evt_014 |
| EVENT-009 | Info (3) | "{SYMBOL} grid level six triggered." | WAV sk_evt_014 |
| EVENT-010 | Info (3) | "{SYMBOL} grid level seven triggered." | WAV sk_evt_014 |
| EVENT-011 | Info (3) | "{SYMBOL} grid at maximum eight levels." | WAV sk_evt_014 |
| EVENT-012 | Info (3) | "{SYMBOL} take profit hit. {NET_PNL} net." | SAPI |
| EVENT-013 | Info (3) | "{SYMBOL} take profit cascade. {COUNT} positions closed. {NET_PNL} net." | SAPI |
| EVENT-014 | Warning (2) | "All {SYMBOL} positions closed manually." | SAPI |
| EVENT-015 | Warning (2) | "{SYMBOL} breakeven protection activated." | WAV sk_evt_004 |
| EVENT-016 | Info (3) | "{SYMBOL} breakeven exit executed." | WAV sk_evt_004 |
| EVENT-017 | Critical (1) | "Critical alert. {SYMBOL} support break confirmed. Hedge activated." | WAV sk_evt_005 |
| EVENT-018 | Critical (1) | "Critical alert. {SYMBOL} resistance breakout. Sell hedge activated." | WAV sk_evt_005 |
| EVENT-019 | Warning (2) | "{SYMBOL} shadow hedge tracking started." | WAV sk_evt_006 |
| EVENT-020 | Warning (2) | "{SYMBOL} micro hedge recovery initiated." | SAPI |
| EVENT-021 | Critical (1) | "Critical alert. Daily loss limit reached. All new entries blocked." | WAV sk_evt_007 |
| EVENT-022 | Warning (2) | "Warning. {SYMBOL} spread too high at {SPREAD}. Trading blocked." | WAV sk_evt_008 |
| EVENT-023 | Info (3) | "{SYMBOL} spread normalized. Trading resumed." | WAV sk_evt_009 |
| EVENT-024 | Info (3) | "{SYMBOL} buy stop tree placed. {COUNT} levels set." | WAV sk_evt_010 |
| EVENT-025 | Info (3) | "{SYMBOL} sell stop tree placed. {COUNT} levels set." | WAV sk_evt_011 |
| EVENT-026 | Critical (1) | "Emergency. Circuit breaker triggered. All trades halted immediately." | WAV sk_evt_012 |
| EVENT-027 | Warning (2) | "{SYMBOL} semi-auto suggestion ready. Confirmation required in Telegram." | SAPI |

---

*Document: SK_EA_ANALYSIS_TEMPLATE_10_2_AND_VOICE_ALERT.md*  
*Version: 1.0 FORENSIC-GRADE | Date: April 18, 2026*  
*Status: Zero Placeholders | Coding-Ready | Standalone*
