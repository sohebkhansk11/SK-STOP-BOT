//+------------------------------------------------------------------+
//|  SK_STOP_BOT_NewsCalendar.mqh                                    |
//|  📰 Economic Calendar API — News Filter Engine                   |
//|  Sprint 8B | Build 20260506                                      |
//|                                                                  |
//|  G14 — Economic Calendar API (from Infrastructure Pack Part 5)  |
//|  Primary:  https://nfs.faireconomy.media/ff_calendar_thisweek.json |
//|  Fallback: investing.com → trading economics → stale cache       |
//|  Cache:    MQL5/Files/news_cache.json                            |
//|                                                                  |
//|  AUTH-01: MT5 only | AUTH-10: g_PipSize for pip calcs           |
//|  B6 params: UseNewsFilter, BlockHighImpactNews,                  |
//|             BlockMediumImpactNews, NewsBlockMinBefore/After,     |
//|             NewsRefreshIntervalMin                               |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_NEWSCALENDAR_MQH
#define SK_STOP_BOT_NEWSCALENDAR_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define NC_PRIMARY_URL     "https://nfs.faireconomy.media/ff_calendar_thisweek.json"
#define NC_FALLBACK1_URL   "https://www.investing.com/economic-calendar/Service/getCalendarFilteredData"
#define NC_FALLBACK2_URL   "https://economic-calendar.tradingeconomics.com/calendar"
#define NC_CACHE_FILE      "SK_STOP_BOT\\news_cache.json"   // Full path per GAP-06 spec
#define NC_TIMEOUT_MS      10000         // WebRequest timeout 10 seconds (GAP-06 spec)
#define NC_MAX_EVENTS      100           // Match SK_MAX_NEWS_EVENTS from Core
#define NC_STALE_WARN_H    4             // Warn when cache older than 4 hours
#define NC_STALE_DISABLE_H 24            // Disable filter when cache older than 24 hours
#define NC_HTTP_HEADERS    "Content-Type: application/json\r\nAccept: application/json\r\n"

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════

bool     g_NC_Available         = false;  // WebRequest connectivity confirmed
bool     g_NC_FilterActive      = false;  // true = filter blocking entries
string   g_NC_Source            = "";     // Last successful source name
string   g_NC_BlockReason       = "";     // Current block reason if paused
datetime g_NC_LastRefreshUTC    = 0;      // Timestamp of last successful refresh
datetime g_NC_CacheWrittenUTC   = 0;      // Timestamp of cache file write
int      g_NC_EventCount        = 0;      // Events in g_NewsEvents[]

//════════════════════════════════════════════════════════════════════
//  SIMPLE JSON EXTRACTION HELPERS
//  MQL5 has no built-in JSON parser. These extract values from
//  ForexFactory's predictable JSON format using string operations.
//════════════════════════════════════════════════════════════════════

// Extract string value for a given key from a JSON object fragment.
// Looks for pattern: "key":"value" or "key": "value"
string NC_JsonGetStr(string json, string key) {
   string searchKey = "\"" + key + "\"";
   int keyPos = StringFind(json, searchKey, 0);
   if(keyPos < 0) return "";

   // Find the colon after the key
   int colonPos = StringFind(json, ":", keyPos + StringLen(searchKey));
   if(colonPos < 0) return "";

   // Find the opening quote of the value
   int quoteStart = StringFind(json, "\"", colonPos + 1);
   if(quoteStart < 0) return "";

   // Find the closing quote (skip over escaped quotes)
   int quoteEnd = quoteStart + 1;
   while(quoteEnd < StringLen(json)) {
      if(StringGetCharacter(json, quoteEnd) == '"' &&
         StringGetCharacter(json, quoteEnd - 1) != '\\') break;
      quoteEnd++;
   }
   if(quoteEnd >= StringLen(json)) return "";

   return StringSubstr(json, quoteStart + 1, quoteEnd - quoteStart - 1);
}

// Extract null-check: returns true if value is null (not quoted)
bool NC_JsonIsNull(string json, string key) {
   string searchKey = "\"" + key + "\"";
   int keyPos = StringFind(json, searchKey, 0);
   if(keyPos < 0) return true;
   int colonPos = StringFind(json, ":", keyPos + StringLen(searchKey));
   if(colonPos < 0) return true;
   // Skip whitespace after colon
   int valueStart = colonPos + 1;
   while(valueStart < StringLen(json) &&
         (StringGetCharacter(json, valueStart) == ' ' ||
          StringGetCharacter(json, valueStart) == '\t')) valueStart++;
   // Check if next 4 chars are "null"
   return (StringSubstr(json, valueStart, 4) == "null");
}

// Split JSON array into individual object strings.
// Returns count of objects found.
int NC_SplitArray(string json, string &objects[]) {
   ArrayResize(objects, 0);
   int count = 0;
   int pos = StringFind(json, "{", 0);
   while(pos >= 0 && count < NC_MAX_EVENTS) {
      // Find matching closing brace (handle nesting)
      int depth = 0;
      int end = pos;
      while(end < StringLen(json)) {
         ushort ch = StringGetCharacter(json, end);
         if(ch == '{') depth++;
         else if(ch == '}') { depth--; if(depth == 0) break; }
         end++;
      }
      if(depth == 0 && end < StringLen(json)) {
         ArrayResize(objects, count + 1);
         objects[count] = StringSubstr(json, pos, end - pos + 1);
         count++;
         pos = StringFind(json, "{", end + 1);
      } else break;
   }
   return count;
}

// Parse ForexFactory ISO 8601 UTC datetime string to MQL5 datetime.
// Format: "2026-04-18T12:30:00Z" or "2026-04-18 12:30:00"
datetime NC_ParseDatetime(string dtStr) {
   if(StringLen(dtStr) < 16) return 0;
   // Replace 'T' with space for StringToTime compatibility
   StringReplace(dtStr, "T", " ");
   StringReplace(dtStr, "Z", "");
   return StringToTime(dtStr);
}

//════════════════════════════════════════════════════════════════════
//  CURRENCY RELEVANCE FILTER
//  Determines which currencies affect the active trading symbol.
//════════════════════════════════════════════════════════════════════

void NC_GetRelevantCurrencies(string &currencies[]) {
   // Strip broker suffixes
   string sym = _Symbol;
   StringReplace(sym, ".r", "");
   StringReplace(sym, ".R", "");
   StringReplace(sym, "_", "");
   StringReplace(sym, "-", "");
   StringToUpper(sym);

   // Gold (XAUUSD, GOLD)
   if(StringFind(sym, "XAU") >= 0 || StringFind(sym, "GOLD") >= 0) {
      ArrayResize(currencies, 2);
      currencies[0] = "USD"; currencies[1] = "XAU";
      return;
   }
   // Silver (XAGUSD)
   if(StringFind(sym, "XAG") >= 0 || StringFind(sym, "SILVER") >= 0) {
      ArrayResize(currencies, 1); currencies[0] = "USD";
      return;
   }
   // Oil (USOIL, XTIUSD)
   if(StringFind(sym, "OIL") >= 0 || StringFind(sym, "XTI") >= 0 ||
      StringFind(sym, "CRUDE") >= 0) {
      ArrayResize(currencies, 1); currencies[0] = "USD";
      return;
   }
   // Standard forex pair: take first 3 and last 3 chars
   if(StringLen(sym) >= 6) {
      ArrayResize(currencies, 2);
      currencies[0] = StringSubstr(sym, 0, 3);
      currencies[1] = StringSubstr(sym, 3, 3);
      return;
   }
   // Unknown — use account currency
   ArrayResize(currencies, 1);
   currencies[0] = AccountInfoString(ACCOUNT_CURRENCY);
}

bool NC_IsCurrencyRelevant(string eventCurrency) {
   string currencies[];
   NC_GetRelevantCurrencies(currencies);
   for(int i = 0; i < ArraySize(currencies); i++) {
      if(currencies[i] == eventCurrency) return true;
   }
   return false;
}

// String version — used during JSON parse (local variable, not struct field)
bool NC_IsImpactFiltered(string impact) {
   if(impact == "High"   && BlockHighImpactNews)   return true;
   if(impact == "Medium" && BlockMediumImpactNews) return true;
   return false;
}

// Int version — used when reading from SK_NewsEvent.impactLevel (3=High 2=Medium 1=Low)
bool NC_IsImpactFilteredInt(int impactLevel) {
   if(impactLevel == 3 && BlockHighImpactNews)   return true;
   if(impactLevel == 2 && BlockMediumImpactNews) return true;
   return false;
}

//════════════════════════════════════════════════════════════════════
//  CACHE FILE OPERATIONS
//════════════════════════════════════════════════════════════════════

void NC_WriteCache(string jsonContent) {
   int fh = FileOpen(NC_CACHE_FILE, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) {
      Log_Add(LOG_ERROR, "📰 [NC] Cannot write cache file: " + NC_CACHE_FILE);
      return;
   }
   FileWriteString(fh, jsonContent);
   FileClose(fh);
   g_NC_CacheWrittenUTC = TimeGMT();   // GAP-06: UTC timestamp via TimeGMT()
   Log_Add(LOG_DEBUG, "📰 [NC] Cache written: " +
      TimeToString(g_NC_CacheWrittenUTC, TIME_DATE | TIME_SECONDS));
}

string NC_ReadCache() {
   int fh = FileOpen(NC_CACHE_FILE, FILE_READ | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) return "";
   string content = "";
   while(!FileIsEnding(fh))
      content += FileReadString(fh);
   FileClose(fh);
   return content;
}

// Returns age of cache in hours (0 if no cache)
double NC_CacheAgeHours() {
   if(g_NC_CacheWrittenUTC == 0) return 9999;
   return (double)(TimeGMT() - g_NC_CacheWrittenUTC) / 3600.0;   // GAP-06: TimeGMT() for UTC comparison
}

//════════════════════════════════════════════════════════════════════
//  JSON PARSER FOR FOREXFACTORY FORMAT
//  FF format: [{"title":"...","date":"...","impact":"...","currency":"..."}, ...]
//════════════════════════════════════════════════════════════════════

bool NC_ParseAndStore(string jsonStr) {
   if(StringLen(jsonStr) < 10) return false;

   string objects[];
   int count = NC_SplitArray(jsonStr, objects);
   if(count == 0) {
      Log_Add(LOG_WARNING, "📰 [NC] Parse: no events found in JSON");
      return false;
   }

   g_NC_EventCount = 0;
   // g_NewsEvents is statically allocated — ArrayResize not needed; just reset the count

   for(int i = 0; i < count && g_NC_EventCount < NC_MAX_EVENTS; i++) {
      string obj = objects[i];

      // Extract fields — ForexFactory uses "date" for event time
      string evTime     = NC_JsonGetStr(obj, "date");
      string currency   = NC_JsonGetStr(obj, "country");  // FF uses "country" = currency
      if(currency == "") currency = NC_JsonGetStr(obj, "currency");
      string title      = NC_JsonGetStr(obj, "title");
      string impact     = NC_JsonGetStr(obj, "impact");
      string forecast   = NC_JsonGetStr(obj, "forecast");
      string previous   = NC_JsonGetStr(obj, "previous");
      string actual     = NC_JsonIsNull(obj, "actual") ? "" : NC_JsonGetStr(obj, "actual");

      // Normalise impact: "3" = High, "2" = Medium, "1" = Low (FF uses numbers)
      if(impact == "3") impact = "High";
      else if(impact == "2") impact = "Medium";
      else if(impact == "1" || impact == "") impact = "Low";
      // Investing.com / TradingEconomics already use "High"/"Medium"/"Low"

      // Skip events with no time or low impact when we'd filter anyway
      if(evTime == "" || title == "") continue;
      if(!NC_IsImpactFiltered(impact)) continue; // Skip events we won't block on

      datetime eventUTC = NC_ParseDatetime(evTime);
      if(eventUTC == 0) continue;

      // Skip events older than 2 hours — compare UTC to UTC
      if(TimeGMT() > eventUTC + 7200) continue;   // GAP-06: TimeGMT() for UTC event comparison

      // Compute pause window
      datetime pauseStart = eventUTC - (datetime)(NewsBlockMinBefore * 60);
      datetime pauseEnd   = eventUTC + (datetime)(NewsBlockMinAfter  * 60);

      // Map impact string to int (3=High, 2=Medium, 1=Low) for SK_NewsEvent.impactLevel
      int impactLevelInt = (impact == "High") ? 3 : (impact == "Medium") ? 2 : 1;

      // Store in Core's g_NewsEvents[] using the exact SK_NewsEvent fields:
      //   eventTime, title, currency, impactLevel(int), forecast, previous,
      //   blockTriggered, postBlockActive
      // Pause window is computed live in NewsCalendar_IsTradingPaused() to stay fresh.
      int idx = g_NC_EventCount;
      // g_NewsEvents is statically allocated — no ArrayResize needed; write directly to idx slot
      g_NewsEvents[idx].eventTime       = eventUTC;
      g_NewsEvents[idx].title           = title;
      g_NewsEvents[idx].currency        = currency;
      g_NewsEvents[idx].impactLevel     = impactLevelInt;
      g_NewsEvents[idx].forecast        = forecast;
      g_NewsEvents[idx].previous        = previous;
      g_NewsEvents[idx].blockTriggered  = false;
      g_NewsEvents[idx].postBlockActive = false;
      g_NC_EventCount++;
   }

   // Sync parsed count to Core.mqh global g_NewsEventCount.
   // g_NC_EventCount is the NewsCalendar internal counter; g_NewsEventCount is the
   // globally-shared counter read by AnalysisEngine, MLEngine, ExternalAI, Telegram,
   // Dashboard. Without this sync those modules always see g_NewsEventCount==0.
   g_NewsEventCount = g_NC_EventCount;

   Log_Add(LOG_INFO, StringFormat(
      "📰 [NC] Parsed %d relevant events (currency-filtered, impact-filtered)",
      g_NC_EventCount));
   return (g_NC_EventCount > 0 || count > 0); // count>0 = parse succeeded even if 0 relevant
}

//════════════════════════════════════════════════════════════════════
//  WEBREQUEST FETCH
//════════════════════════════════════════════════════════════════════

bool NC_FetchFromURL(string url, string method, string postData) {
   uchar requestData[], responseData[], responseHeaders[];
   string resHeaders = "";

   if(StringLen(postData) > 0)
      StringToCharArray(postData, requestData, 0, StringLen(postData));
   else
      ArrayResize(requestData, 0);

   int httpResult = WebRequest(
      method, url, NC_HTTP_HEADERS, "",
      NC_TIMEOUT_MS, requestData, ArraySize(requestData),
      responseData, resHeaders
   );

   if(httpResult == -1) {
      int err = GetLastError();
      string hint = (err == 4014)
         ? " [URL not whitelisted in Tools>Options>Expert Advisors]"
         : "";
      Log_Add(LOG_WARNING, StringFormat(
         "📰 [NC] WebRequest failed | URL: %s | Error: %d%s", url, err, hint));
      return false;
   }

   if(httpResult != 200) {
      Log_Add(LOG_WARNING, StringFormat(
         "📰 [NC] HTTP %d from %s", httpResult, url));
      return false;
   }

   string json = CharArrayToString(responseData, 0, ArraySize(responseData));
   if(!NC_ParseAndStore(json)) {
      Log_Add(LOG_ERROR, "📰 [NC] Parse failed for response from " + url);
      return false;
   }

   NC_WriteCache(json);
   g_NC_LastRefreshUTC = TimeGMT();    // GAP-06: record refresh time in UTC
   return true;
}

//════════════════════════════════════════════════════════════════════
//  INVESTINGPAYLOAD BUILDER (for Fallback 1)
//════════════════════════════════════════════════════════════════════
string NC_BuildInvestingPayload() {
   // Investing.com requires POST with date range
   string dateFrom = TimeToString(TimeGMT() - 86400,        TIME_DATE);   // GAP-06: TimeGMT() for UTC dates
   string dateTo   = TimeToString(TimeGMT() + 7 * 86400,    TIME_DATE);   // GAP-06: TimeGMT() for UTC dates
   return StringFormat(
      "{\"dateFrom\":\"%s\",\"dateTo\":\"%s\",\"importance[]\":[1,2,3]}",
      dateFrom, dateTo);
}

//════════════════════════════════════════════════════════════════════
//  REFRESH CHAIN: Primary → Fallback1 → Fallback2 → Cache
//════════════════════════════════════════════════════════════════════

bool NewsCalendar_Refresh() {
   if(!UseNewsFilter) return true;

   // Attempt 1: Primary (ForexFactory JSON)
   if(NC_FetchFromURL(NC_PRIMARY_URL, "GET", "")) {
      g_NC_Source = "ForexFactory";
      Log_Add(LOG_INFO, StringFormat(
         "📰 [NC] Refreshed from %s | Events: %d | Next: %ds",
         g_NC_Source, g_NC_EventCount, NewsRefreshIntervalMin * 60));
      return true;
   }

   // Attempt 2: Fallback 1 (Investing.com)
   Log_Add(LOG_WARNING, "📰 [NC] Primary failed — trying Investing.com");
   if(NC_FetchFromURL(NC_FALLBACK1_URL, "POST", NC_BuildInvestingPayload())) {
      g_NC_Source = "Investing.com";
      return true;
   }

   // Attempt 3: Fallback 2 (Trading Economics)
   Log_Add(LOG_WARNING, "📰 [NC] Fallback 1 failed — trying TradingEconomics");
   if(NC_FetchFromURL(NC_FALLBACK2_URL, "GET", "")) {
      g_NC_Source = "TradingEconomics";
      return true;
   }

   // All live sources failed — try cache
   Log_Add(LOG_ERROR, "📰 [NC] All live sources failed — loading cached data");
   string cached = NC_ReadCache();
   if(cached != "") {
      double ageH = NC_CacheAgeHours();
      if(NC_ParseAndStore(cached)) {
         g_NC_Source = "Cache (" + DoubleToString(ageH, 1) + "h old)";
         if(ageH >= (double)NC_STALE_DISABLE_H) {
            g_NC_Available = false;
            Log_Add(LOG_ERROR, StringFormat(
               "📰 [NC] Cache %.0fh old (> %dh limit) — news filter DISABLED",
               ageH, NC_STALE_DISABLE_H));
         } else if(ageH >= (double)NC_STALE_WARN_H) {
            Log_Add(LOG_WARNING, StringFormat(
               "📰 [NC] ⚠️ Cache %.0fh old — using stale data, filter still active",
               ageH));
         }
         return true;
      }
   }

   // Complete failure
   g_NC_Available = false;
   Log_Add(LOG_ERROR, "📰 [NC] No data available — news filter DISABLED");
   return false;
}

//════════════════════════════════════════════════════════════════════
//  CONNECTIVITY TEST
//════════════════════════════════════════════════════════════════════

bool NC_CheckWebRequestAccess() {
   uchar req[], res[], hdr[];
   string resHdr = "";
   ArrayResize(req, 0);

   int result = WebRequest(
      "HEAD", NC_PRIMARY_URL, NC_HTTP_HEADERS, "",
      NC_TIMEOUT_MS, req, 0, res, resHdr
   );

   if(result == -1) {
      int err = GetLastError();
      if(err == 4014) {
         Log_Add(LOG_ERROR,
            "📰 [NC] WebRequest BLOCKED — add these URLs to MT5:\n"
            "   Tools → Options → Expert Advisors → Allow WebRequest:\n"
            "   • https://nfs.faireconomy.media\n"
            "   • https://www.investing.com\n"
            "   • https://economic-calendar.tradingeconomics.com");
      } else {
         Log_Add(LOG_WARNING, StringFormat(
            "📰 [NC] WebRequest test failed (error %d) — news API may be unreachable", err));
      }
      return false;
   }
   return true;
}

//════════════════════════════════════════════════════════════════════
//  MAIN ENTRY GATE CHECK
//  Call from OnTick() BEFORE any signal evaluation.
//  Returns true = trading is PAUSED due to news window.
//════════════════════════════════════════════════════════════════════

bool NewsCalendar_IsTradingPaused() {
   if(!UseNewsFilter)         return false;
   if(!g_NC_Available)        return false; // If API failed, don't block trades
   if(g_NC_EventCount == 0)   return false;

   datetime currentUTC = TimeGMT();
   g_NC_BlockReason = "";

   for(int i = 0; i < g_NC_EventCount && i < ArraySize(g_NewsEvents); i++) {
      // Currency relevance — use existing string NC_IsCurrencyRelevant()
      if(!NC_IsCurrencyRelevant(g_NewsEvents[i].currency)) continue;
      // Impact filter — use int overload (SK_NewsEvent stores impactLevel as int)
      if(!NC_IsImpactFilteredInt(g_NewsEvents[i].impactLevel)) continue;

      // Compute pause window live (so it reflects current NewsBlockMinBefore/After)
      datetime pauseStart = g_NewsEvents[i].eventTime
                            - (datetime)(NewsBlockMinBefore * 60);
      datetime pauseEnd   = g_NewsEvents[i].eventTime
                            + (datetime)(NewsBlockMinAfter  * 60);

      if(currentUTC >= pauseStart && currentUTC <= pauseEnd) {
         g_NC_FilterActive = true;
         // Build human-readable impact string from int for the block reason message
         string impStr = (g_NewsEvents[i].impactLevel == 3) ? "HIGH" :
                         (g_NewsEvents[i].impactLevel == 2) ? "MEDIUM" : "LOW";
         g_NC_BlockReason = StringFormat(
            "%s (%s %s) — window ±%dm",
            g_NewsEvents[i].title,
            g_NewsEvents[i].currency,
            impStr,
            NewsBlockMinBefore);
         // Mark the event as having triggered a block (for export/analysis)
         g_NewsEvents[i].blockTriggered = true;
         return true;
      }
   }

   g_NC_FilterActive = false;
   return false;
}

//════════════════════════════════════════════════════════════════════
//  NEXT EVENT QUERY (for Dashboard/Analysis Engine)
//════════════════════════════════════════════════════════════════════

bool NewsCalendar_GetNextEvent(SK_NewsEvent &outEvent) {
   if(g_NC_EventCount == 0 || ArraySize(g_NewsEvents) == 0) return false;

   datetime now = TimeGMT();
   datetime soonest = 0;
   int soonestIdx = -1;

   for(int i = 0; i < g_NC_EventCount && i < ArraySize(g_NewsEvents); i++) {
      if(!NC_IsCurrencyRelevant(g_NewsEvents[i].currency)) continue;
      datetime evTime = g_NewsEvents[i].eventTime;    // correct field name (SK_NewsEvent)
      if(evTime < now) continue; // Past events
      if(soonestIdx < 0 || evTime < soonest) {
         soonest    = evTime;
         soonestIdx = i;
      }
   }

   if(soonestIdx < 0) return false;
   outEvent = g_NewsEvents[soonestIdx];
   return true;
}

string NewsCalendar_GetBlockReason()  { return g_NC_BlockReason; }
bool   NewsCalendar_IsAvailable()     { return g_NC_Available; }
string NewsCalendar_GetSource()       { return g_NC_Source; }
int    NewsCalendar_EventCount()      { return g_NC_EventCount; }
double NewsCalendar_CacheAgeHours()   { return NC_CacheAgeHours(); }

//════════════════════════════════════════════════════════════════════
//  INITIALISE — Called from OnInit() after EntryEngine
//════════════════════════════════════════════════════════════════════

void NewsCalendar_Init() {
   g_NC_EventCount  = 0;
   g_NewsEventCount = 0;     // Keep Core.mqh global in sync on reset
   g_NC_FilterActive = false;
   g_NC_BlockReason  = "";

   if(!UseNewsFilter) {
      Log_Add(LOG_INFO, "📰 [NC] News filter disabled (UseNewsFilter=false)");
      return;
   }

   // Connectivity test
   g_NC_Available = NC_CheckWebRequestAccess();

   // Try to load existing cache (fast start)
   string cached = NC_ReadCache();
   if(cached != "") {
      if(NC_ParseAndStore(cached)) {
         g_NC_CacheWrittenUTC = (datetime)FileGetInteger(NC_CACHE_FILE,
                                           FILE_MODIFY_DATE);
         Log_Add(LOG_INFO, StringFormat(
            "📰 [NC] Cache loaded: %d events | Age: %.1fh",
            g_NC_EventCount, NC_CacheAgeHours()));
      }
   }

   // Attempt live refresh
   NewsCalendar_Refresh();

   UE_RegisterModule("NewsCalendar", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "📰 [NC] NewsCalendar initialised | Available: %s | Events: %d | Source: %s",
      g_NC_Available ? "YES" : "NO", g_NC_EventCount,
      g_NC_Source == "" ? "none" : g_NC_Source));
}

//════════════════════════════════════════════════════════════════════
//  ON TIMER — Called from OnTimer() every 1 second
//  Refreshes calendar when NewsRefreshIntervalMin has elapsed.
//════════════════════════════════════════════════════════════════════

void NewsCalendar_OnTimer() {
   if(!UseNewsFilter) return;
   int refreshSec = NewsRefreshIntervalMin * 60;
   if(TimeGMT() - g_NC_LastRefreshUTC < (datetime)refreshSec) return;   // GAP-06: TimeGMT() for UTC refresh check
   NewsCalendar_Refresh();
}

#endif // SK_STOP_BOT_NEWSCALENDAR_MQH
