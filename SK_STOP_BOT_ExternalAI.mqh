//+------------------------------------------------------------------+
//|  SK_STOP_BOT_ExternalAI.mqh                                      |
//|  🌐 System 3 — External AI API Gateway                          |
//|  Sprint 10 | Build 20260506                                      |
//|                                                                  |
//|  Spec: SK_EA_PART11_AI_ENGINE.md Section 2                      |
//|  Providers: Anthropic Claude | OpenAI GPT-4o |                  |
//|             Google Gemini Flash | Ollama (local)                |
//|                                                                  |
//|  Output: Score modifier −20 to +20 → feeds into FinalConfidence |
//|  Cost controls: MaxAPICallsPerDay, MaxAPIBudgetUSD_Daily        |
//|  Failover chain: Primary → Secondary → Ollama → score=0         |
//|  FAILURE RULE: Any API failure → score=0, trading NEVER halts   |
//|  SECURITY: API keys NEVER logged, Telegrammed, or exported      |
//|                                                                  |
//|  AUTH-01: MT5 only | AUTH-05 (CRITICAL): API keys never logged  |
//|  AUTH-12: External AI failure NEVER halts trading               |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_EXTERNALAI_MQH
#define SK_STOP_BOT_EXTERNALAI_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"

//════════════════════════════════════════════════════════════════════
//  PARAMETERS
//  API keys must be configured via patch injection or B6 input block.
//  They are stored as module-level globals (not printed anywhere).
//════════════════════════════════════════════════════════════════════
// EnableExternalAI is declared as input in Parameters.mqh — do NOT redeclare here.
int    AIProviderPrimary         = 1;        // 1=Claude 2=GPT-4o 3=Gemini 4=Ollama
int    AIProviderSecondary       = 2;        // Fallback provider
string AnthropicAPIKey           = "";       // NEVER log this
string OpenAIAPIKey              = "";       // NEVER log this
string GeminiAPIKey              = "";       // NEVER log this
string OllamaEndpoint            = "http://localhost:11434/api/chat";
string OllamaModel               = "llama3.3";
int    MaxAPICallsPerDay         = 20;       // Hard cap on daily AI calls
double MaxAPIBudgetUSD_Daily     = 2.00;     // Hard daily $ spend cap
int    APICallCooldownMinutes    = 15;       // Min minutes between calls
bool   OnlyCallOnHighConfidence  = true;     // Only call if BaseConf >= 70
int    AIRequestTimeoutMS        = 8000;     // WebRequest timeout 8 seconds
int    AIMaxTokensResponse       = 500;      // Limit response size
string AIModel_Claude            = "claude-sonnet-4-6";
string AIModel_GPT4o             = "gpt-4o";
string AIModel_Gemini            = "gemini-2.0-flash";

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define AI_ENDPOINT_CLAUDE    "https://api.anthropic.com/v1/messages"
#define AI_ENDPOINT_GPT4O     "https://api.openai.com/v1/chat/completions"
#define AI_ENDPOINT_GEMINI_F  "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent"
#define AI_SCORE_MIN          -20.0
#define AI_SCORE_MAX          +20.0
#define AI_PERSIST_PREFIX     "SK_AI_"

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════
double   g_AI_LastScore           = 0.0;     // Most recent score modifier
string   g_AI_LastReasoning       = "";      // AI response reasoning text
string   g_AI_LastProvider        = "none";  // Which provider responded
datetime g_AI_LastCallTime        = 0;       // Timestamp of last API call
double   g_AI_BudgetUsedToday     = 0.0;     // Running daily $ spend
int      g_AI_CallsToday          = 0;       // Running daily call count
bool     g_AI_Available           = false;   // Last call succeeded
string   g_AI_StatusBadge         = "AI: Offline"; // For Dashboard Panel
// ── Sprint 12: direction-cached modifiers for AIEngine ───────────────────
// Updated by ExternalAI_GetScoreModifier() each time it's called.
// Allows AIEngine to read the last directional modifier without triggering
// a new API call. AUTH-12: both default to 0.0 (neutral, no halt on miss).
double   g_AI_LastBuyModifier     = 0.0;     // Last BUY score modifier (−20..+20 normalized to 0–100 delta)
double   g_AI_LastSellModifier    = 0.0;     // Last SELL score modifier

//════════════════════════════════════════════════════════════════════
//  JSON BUILDER HELPERS
//  MQL5 has no native JSON library. Build minimal payloads by string
//  concatenation. Key discipline: no API keys in any log/output.
//════════════════════════════════════════════════════════════════════

// JSON-escape a string (handle double-quotes and backslashes)
string AI_JSONEscape(string s) {
   string r = "";
   for(int i = 0; i < StringLen(s); i++) {
      ushort ch = StringGetCharacter(s, i);
      if(ch == '"')  r += "\\\"";
      else if(ch == '\\') r += "\\\\";
      else if(ch == '\n') r += "\\n";
      else if(ch == '\r') r += "\\r";
      else if(ch == '\t') r += "\\t";
      else r += ShortToString(ch);
   }
   return r;
}

// Safely extract a JSON string value by key (minimal parser)
string AI_JsonExtract(string json, string key) {
   string search = "\"" + key + "\"";
   int kPos = StringFind(json, search);
   if(kPos < 0) return "";
   int colon = StringFind(json, ":", kPos + StringLen(search));
   if(colon < 0) return "";
   int q1 = StringFind(json, "\"", colon + 1);
   if(q1 < 0) return "";
   int q2 = q1 + 1;
   while(q2 < StringLen(json)) {
      ushort c = StringGetCharacter(json, q2);
      if(c == '"' && StringGetCharacter(json, q2 - 1) != '\\') break;
      q2++;
   }
   return StringSubstr(json, q1 + 1, q2 - q1 - 1);
}

//════════════════════════════════════════════════════════════════════
//  MARKET BRIEFING PAYLOAD BUILDER
//  Constructs the structured market briefing sent to every provider.
//  Payload is capped at ~800 tokens to control API cost.
//════════════════════════════════════════════════════════════════════
string AI_BuildMarketBriefing(string direction, double price, double baseConf, double mlScore) {
   string sym     = _Symbol;
   double bid     = SymbolInfoDouble(sym, SYMBOL_BID);
   double ask     = SymbolInfoDouble(sym, SYMBOL_ASK);
   double spread  = (ask - bid) / g_PipSize;
   double atr     = (g_CurrentATR > 0) ? g_CurrentATR : 1.0;
   double atrPips = atr / g_PipSize;
   MqlDateTime dt; TimeToStruct(TimeGMT(), dt);

   string payload  = StringFormat("MARKET BRIEFING — %s — %04d-%02d-%02d %02d:%02d UTC\n\n",
      sym, dt.year, dt.mon, dt.day, dt.hour, dt.min);
   payload += StringFormat("PRICE: %.5f | Spread: %.1f pips | ATR(14): %.1f pips\n\n",
      bid, spread, atrPips);

   payload += StringFormat("ACTIVE SIGNAL:\n  Direction: %s\n  Level Price: %.5f\n",
      direction, price);
   payload += StringFormat("  Level Score: %.0f/100 | Touches: %d\n",
      g_ML_LevelNormScore, g_ML_LevelTouchCount);

   // Pattern context
   if(g_ML_PatternType >= 0) {
      payload += StringFormat("  Pattern: confidence %.0f%%\n",
         g_ML_PatternConfidence * 100.0);
   }

   // Volume
   payload += StringFormat("  Volume: %.0f%% of 50-bar avg\n\n",
      ML_VolumeRatio50(sym, PERIOD_H1) * 100.0);

   // Trend context
   string h1Bias = (ML_EMAAlignment(sym, PERIOD_H1) > 0) ? "Bullish" :
                   (ML_EMAAlignment(sym, PERIOD_H1) < 0) ? "Bearish" : "Neutral";
   string h4Bias = (ML_EMAAlignment(sym, PERIOD_H4) > 0) ? "Bullish" :
                   (ML_EMAAlignment(sym, PERIOD_H4) < 0) ? "Bearish" : "Neutral";
   payload += StringFormat("TREND CONTEXT:\n  H1 EMA: %s | H4 EMA: %s\n",
      h1Bias, h4Bias);
   payload += StringFormat("  RSI H1: %.0f | RSI H4: %.0f\n\n",
      ML_RSI(sym, PERIOD_H1, 14), ML_RSI(sym, PERIOD_H4, 14));

   payload += StringFormat("BASE CONFIDENCE: %.0f/100 | ML ADJUSTMENT: %+.1f\n\n",
      baseConf, mlScore);

   // News context
   if(g_NewsBlockActive) {
      payload += "NEWS: TRADING CURRENTLY BLOCKED (active news window)\n\n";
   } else {
      // Find next high-impact event
      for(int i = 0; i < g_NewsEventCount && i < ArraySize(g_NewsEvents); i++) {
         if(g_NewsEvents[i].impactLevel == 3 && g_NewsEvents[i].eventTime > TimeCurrent()) {
            int minsToEvent = (int)((g_NewsEvents[i].eventTime - TimeCurrent()) / 60);
            payload += StringFormat("NEWS: %s (%s) in %d min\n\n",
               AI_JSONEscape(g_NewsEvents[i].title),
               g_NewsEvents[i].currency, minsToEvent);
            break;
         }
      }
   }

   // Open positions summary
   payload += StringFormat("OPEN POSITIONS: %d | Direction: %s\n\n",
      g_PositionCount, direction);

   // Question to AI
   payload += StringFormat(
      "QUESTION: Should the EA proceed with %s entry near %.5f?\n"
      "Respond ONLY with:\nSCORE: [integer -20 to +20]\nREASONING: [max 2 sentences]",
      direction, price);

   return payload;
}

//════════════════════════════════════════════════════════════════════
//  SYSTEM PROMPT (common to all providers, enforces response format)
//════════════════════════════════════════════════════════════════════
string AI_GetSystemPrompt() {
   return
      "You are an expert forex and precious metals trading analyst reviewing live trade signals "
      "for an algorithmic trading system. Your job is to provide a rapid assessment of whether "
      "a proposed trade signal should proceed.\n\n"
      "CRITICAL RULES:\n"
      "1. Respond ONLY in this exact format — no other text:\n"
      "   SCORE: [integer from -20 to +20]\n"
      "   REASONING: [maximum 2 sentences]\n\n"
      "2. Score interpretation:\n"
      "   +20 to +11: Strong endorsement — high quality setup\n"
      "   +10 to +1:  Mild endorsement — proceed with normal sizing\n"
      "   0:          Neutral — base confidence determines entry\n"
      "   -1 to -10:  Mild concern — consider reduced sizing\n"
      "   -11 to -20: Strong concern — recommend not trading this setup\n\n"
      "3. Base your score on: SR level quality, pattern strength, volume confirmation, "
      "news proximity, trend alignment, risk/reward context\n\n"
      "4. You are purely advisory — the system will make the final decision "
      "independently of your score";
}

//════════════════════════════════════════════════════════════════════
//  RESPONSE PARSER
//  Extracts score (−20..+20) and reasoning from any provider response.
//  Returns 0.0 (neutral) if parsing fails — never halts trading.
//════════════════════════════════════════════════════════════════════
double AI_ParseResponse(string response) {
   g_AI_LastReasoning = "";

   int scorePos = StringFind(response, "SCORE:");
   if(scorePos < 0) {
      Log_Add(LOG_WARNING, "🌐 [AI] No SCORE: found in response — score=0");
      return 0.0;
   }

   string scoreSubstr = StringSubstr(response, scorePos + 6, 6);
   StringTrimLeft(scoreSubstr); StringTrimRight(scoreSubstr);
   // Take only the numeric portion (stop at first space or newline)
   string numStr = "";
   for(int i = 0; i < StringLen(scoreSubstr); i++) {
      ushort c = StringGetCharacter(scoreSubstr, i);
      if((c >= '0' && c <= '9') || c == '-' || c == '+') numStr += ShortToString(c);
      else if(numStr != "") break;
   }
   double score = 0.0;
   if(numStr != "") score = StringToDouble(numStr);
   score = MathMax(AI_SCORE_MIN, MathMin(AI_SCORE_MAX, score));

   // Extract reasoning
   int reasonPos = StringFind(response, "REASONING:");
   if(reasonPos >= 0) {
      string reasoning = StringSubstr(response, reasonPos + 10, 300);
      StringTrimLeft(reasoning); StringTrimRight(reasoning);
      g_AI_LastReasoning = reasoning;
      // Log reasoning (safe — no keys) but truncate at 200 chars for readability
      Log_Add(LOG_INFO, "🌐 [AI] OPINION: " +
              (StringLen(reasoning) > 200 ? StringSubstr(reasoning, 0, 200) + "..." : reasoning));
   }

   return score;
}

//════════════════════════════════════════════════════════════════════
//  BUDGET TRACKING
//  Persists daily spend via GlobalVariables (survives MT5 restart).
//  Costs per Section 2.7 of Part 11 spec.
//════════════════════════════════════════════════════════════════════
void AI_RecordAPICall(double tokensUsed, string provider) {
   double costUSD = 0.0;
   if(provider == "Claude")  costUSD = tokensUsed / 1000000.0 * 18.0;
   else if(provider == "GPT-4o") costUSD = tokensUsed / 1000000.0 * 20.0;
   else if(provider == "Gemini") costUSD = tokensUsed / 1000000.0 * 0.50;
   else                          costUSD = 0.0;   // Ollama = free

   g_AI_BudgetUsedToday += costUSD;
   g_AI_CallsToday++;
   g_AI_LastCallTime = TimeCurrent();

   // Persist to GlobalVariable keyed by today's date
   string dateKey = TimeToString(TimeCurrent(), TIME_DATE);
   GlobalVariableSet(AI_PERSIST_PREFIX + "Budget_" + dateKey, g_AI_BudgetUsedToday);
   GlobalVariableSet(AI_PERSIST_PREFIX + "Calls_"  + dateKey, (double)g_AI_CallsToday);

   Log_Add(LOG_INFO, StringFormat(
      "🌐 [AI] Call #%d via %s | Est. cost: $%.4f | Daily total: $%.4f / $%.2f",
      g_AI_CallsToday, provider, costUSD, g_AI_BudgetUsedToday, MaxAPIBudgetUSD_Daily));
}

void AI_DailyReset() {
   g_AI_BudgetUsedToday = 0.0;
   g_AI_CallsToday      = 0;
   Log_Add(LOG_INFO, "🌐 [AI] Daily API counters reset");
}

double AI_GetBudgetRemaining() {
   return MathMax(0.0, MaxAPIBudgetUSD_Daily - g_AI_BudgetUsedToday);
}

//════════════════════════════════════════════════════════════════════
//  CALL GUARD — All conditions must pass before any API request fires
//════════════════════════════════════════════════════════════════════
bool AI_ShouldCallAPI(double baseConf) {
   if(!EnableExternalAI) return false;
   if(g_AI_CallsToday >= MaxAPICallsPerDay) {
      Log_Add(LOG_DEBUG, "🌐 [AI] Daily call limit reached — score=0");
      return false;
   }
   if(g_AI_BudgetUsedToday >= MaxAPIBudgetUSD_Daily) {
      Log_Add(LOG_DEBUG, "🌐 [AI] Daily budget exhausted — score=0");
      return false;
   }
   long cooldownSec = (long)APICallCooldownMinutes * 60L;
   if(TimeCurrent() - g_AI_LastCallTime < (datetime)cooldownSec) {
      Log_Add(LOG_DEBUG, "🌐 [AI] Cooldown active — score=0");
      return false;
   }
   if(OnlyCallOnHighConfidence && baseConf < 70.0) {
      Log_Add(LOG_DEBUG, StringFormat(
         "🌐 [AI] Base confidence %.0f < 70 — skip API call (low quality setup)", baseConf));
      return false;
   }
   if(g_NewsBlockActive) {
      Log_Add(LOG_DEBUG, "🌐 [AI] News block active — no API call (would be wasted)");
      return false;
   }
   return true;
}

//════════════════════════════════════════════════════════════════════
//  PROVIDER-SPECIFIC CALL FUNCTIONS
//  Each returns the raw response string or "" on failure.
//  WebRequest headers and endpoints vary by provider.
//  SECURITY: API keys passed in headers/URL — NEVER in log entries.
//════════════════════════════════════════════════════════════════════

string AI_CallClaude(string userContent) {
   if(AnthropicAPIKey == "") {
      Log_Add(LOG_DEBUG, "🌐 [AI] Claude: no API key configured — skipping");
      return "";
   }

   // Build JSON body per Anthropic Messages API
   string systemEscaped = AI_JSONEscape(AI_GetSystemPrompt());
   string userEscaped   = AI_JSONEscape(userContent);
   string body = StringFormat(
      "{\"model\":\"%s\",\"max_tokens\":%d,"
      "\"system\":\"%s\","
      "\"messages\":[{\"role\":\"user\",\"content\":\"%s\"}]}",
      AIModel_Claude, AIMaxTokensResponse, systemEscaped, userEscaped);

   string headers =
      "Content-Type: application/json\r\n"
      "x-api-key: " + AnthropicAPIKey + "\r\n"
      "anthropic-version: 2023-06-01\r\n";

   char reqData[];
   StringToCharArray(body, reqData, 0, StringLen(body));

   char resData[];
   string resHeaders;
   int httpCode = WebRequest("POST", AI_ENDPOINT_CLAUDE, headers,
                             AIRequestTimeoutMS, reqData, resData, resHeaders);

   if(httpCode != 200) {
      Log_Add(LOG_WARNING, StringFormat(
         "🌐 [AI] Claude: HTTP %d — failover triggered", httpCode));
      return "";
   }

   string response = CharArrayToString(resData);
   // Extract text from Anthropic response: {"content":[{"type":"text","text":"..."}]}
   string text = AI_JsonExtract(response, "text");
   return text;
}

string AI_CallGPT4o(string userContent) {
   if(OpenAIAPIKey == "") {
      Log_Add(LOG_DEBUG, "🌐 [AI] GPT-4o: no API key configured — skipping");
      return "";
   }

   string systemEscaped = AI_JSONEscape(AI_GetSystemPrompt());
   string userEscaped   = AI_JSONEscape(userContent +
      "\nRemember to respond ONLY with SCORE and REASONING lines.");
   string body = StringFormat(
      "{\"model\":\"%s\","
      "\"messages\":["
      "{\"role\":\"system\",\"content\":\"%s\"},"
      "{\"role\":\"user\",\"content\":\"%s\"}"
      "],\"max_tokens\":%d}",
      AIModel_GPT4o, systemEscaped, userEscaped, AIMaxTokensResponse);

   string headers =
      "Content-Type: application/json\r\n"
      "Authorization: Bearer " + OpenAIAPIKey + "\r\n";

   char reqData[];
   StringToCharArray(body, reqData, 0, StringLen(body));

   char resData[];
   string resHeaders;
   int httpCode = WebRequest("POST", AI_ENDPOINT_GPT4O, headers,
                             AIRequestTimeoutMS, reqData, resData, resHeaders);

   if(httpCode != 200) {
      Log_Add(LOG_WARNING, StringFormat(
         "🌐 [AI] GPT-4o: HTTP %d — failover triggered", httpCode));
      return "";
   }

   string response = CharArrayToString(resData);
   // Extract from OpenAI: {"choices":[{"message":{"content":"..."}}]}
   string content = AI_JsonExtract(response, "content");
   return content;
}

string AI_CallGemini(string userContent) {
   if(GeminiAPIKey == "") {
      Log_Add(LOG_DEBUG, "🌐 [AI] Gemini: no API key configured — skipping");
      return "";
   }

   // Gemini Flash: combine system + user into single parts[] text
   string combined  = AI_JSONEscape(AI_GetSystemPrompt() + "\n\n" + userContent);
   string body = StringFormat(
      "{\"contents\":[{\"parts\":[{\"text\":\"%s\"}]}],"
      "\"generationConfig\":{\"maxOutputTokens\":%d}}",
      combined, AIMaxTokensResponse);

   string url     = string(AI_ENDPOINT_GEMINI_F) + "?key=" + GeminiAPIKey;
   string headers = "Content-Type: application/json\r\n";

   char reqData[];
   StringToCharArray(body, reqData, 0, StringLen(body));

   char resData[];
   string resHeaders;
   int httpCode = WebRequest("POST", url, headers,
                             AIRequestTimeoutMS, reqData, resData, resHeaders);

   if(httpCode != 200) {
      Log_Add(LOG_WARNING, StringFormat(
         "🌐 [AI] Gemini: HTTP %d — failover triggered", httpCode));
      return "";
   }

   string response = CharArrayToString(resData);
   // Extract from Gemini: {"candidates":[{"content":{"parts":[{"text":"..."}]}}]}
   string text = AI_JsonExtract(response, "text");
   return text;
}

string AI_CallOllama(string userContent) {
   if(OllamaEndpoint == "") return "";

   string systemEscaped = AI_JSONEscape(AI_GetSystemPrompt());
   string userEscaped   = AI_JSONEscape(userContent);
   string body = StringFormat(
      "{\"model\":\"%s\","
      "\"system\":\"%s\","
      "\"messages\":[{\"role\":\"user\",\"content\":\"%s\"}],"
      "\"stream\":false}",
      OllamaModel, systemEscaped, userEscaped);

   string headers = "Content-Type: application/json\r\n";
   char reqData[];
   StringToCharArray(body, reqData, 0, StringLen(body));

   char resData[];
   string resHeaders;
   int httpCode = WebRequest("POST", OllamaEndpoint, headers,
                             AIRequestTimeoutMS, reqData, resData, resHeaders);

   if(httpCode != 200) {
      Log_Add(LOG_WARNING, StringFormat(
         "🌐 [AI] Ollama: HTTP %d — all providers exhausted", httpCode));
      return "";
   }

   string response = CharArrayToString(resData);
   // Ollama /api/chat: {"message":{"content":"..."}}
   string content = AI_JsonExtract(response, "content");
   return content;
}

//════════════════════════════════════════════════════════════════════
//  FAILOVER ORCHESTRATOR
//  Attempts primary → secondary → Ollama → fallback score=0
//  Tracks which provider responded for diagnostics
//════════════════════════════════════════════════════════════════════
double AI_CallWithFailover(string direction, double price,
                           double baseConf, double mlScore) {
   string briefing = AI_BuildMarketBriefing(direction, price, baseConf, mlScore);

   // Provider IDs: 1=Claude 2=GPT-4o 3=Gemini 4=Ollama
   int tryOrder[3] = {AIProviderPrimary, AIProviderSecondary, 4};
   string providerNames[5] = {"", "Claude", "GPT-4o", "Gemini", "Ollama"};

   for(int attempt = 0; attempt < 3; attempt++) {
      int provider = tryOrder[attempt];
      if(provider < 1 || provider > 4) continue;
      // Skip duplicate provider if primary == secondary
      if(attempt == 1 && tryOrder[1] == tryOrder[0]) continue;

      string rawResponse = "";
      switch(provider) {
         case 1: rawResponse = AI_CallClaude(briefing);  break;
         case 2: rawResponse = AI_CallGPT4o(briefing);   break;
         case 3: rawResponse = AI_CallGemini(briefing);  break;
         case 4: rawResponse = AI_CallOllama(briefing);  break;
      }

      if(rawResponse != "") {
         double score = AI_ParseResponse(rawResponse);
         g_AI_LastScore    = score;
         g_AI_LastProvider = providerNames[provider];
         g_AI_Available    = true;
         g_AI_StatusBadge  = StringFormat("AI: %s %+.0f",
                                          providerNames[provider], score);
         AI_RecordAPICall(1500.0, providerNames[provider]); // Approx 1500 tokens
         Log_Add(LOG_INFO, StringFormat(
            "🌐 [AI] %s → Score %+.0f | Calls today: %d / %d",
            providerNames[provider], score, g_AI_CallsToday, MaxAPICallsPerDay));
         return score;
      }
   }

   // All providers exhausted — neutral fallback (AUTH-12)
   g_AI_LastScore    = 0.0;
   g_AI_LastProvider = "offline";
   g_AI_Available    = false;
   g_AI_StatusBadge  = "AI: Offline";
   Log_Add(LOG_WARNING,
      "🌐 [AI] All providers failed — score=0 (neutral). BaseConfidence used alone.");
   return 0.0;
}

//════════════════════════════════════════════════════════════════════
//  MAIN PUBLIC INTERFACE
//  Called by SignalGenerator before final entry gate
//════════════════════════════════════════════════════════════════════

// Returns score modifier −20..+20, or 0 if disabled / rate-limited / failed.
// Also caches the result in g_AI_LastBuyModifier / g_AI_LastSellModifier.
double ExternalAI_GetScoreModifier(string direction, double price,
                                   double baseConf, double mlScore) {
   if(!EnableExternalAI) return 0.0;
   if(!AI_ShouldCallAPI(baseConf)) return 0.0;
   double result = AI_CallWithFailover(direction, price, baseConf, mlScore);
   // Cache per direction for AIEngine_GetBuyModifier/GetSellModifier (Sprint 12)
   if(direction == "BUY")  g_AI_LastBuyModifier  = result;
   if(direction == "SELL") g_AI_LastSellModifier = result;
   return result;
}

// Query functions for Dashboard, Telegram, AnalysisEngine
double ExternalAI_GetLastScore()    { return g_AI_LastScore; }
string ExternalAI_GetLastProvider() { return g_AI_LastProvider; }
string ExternalAI_GetReasoning()    { return g_AI_LastReasoning; }
string ExternalAI_GetStatusBadge()  { return g_AI_StatusBadge; }
bool   ExternalAI_IsAvailable()     { return g_AI_Available; }
int    ExternalAI_GetCallsToday()   { return g_AI_CallsToday; }
double ExternalAI_GetBudgetUsed()   { return g_AI_BudgetUsedToday; }
double ExternalAI_GetBudgetLeft()   { return AI_GetBudgetRemaining(); }

// ── Sprint 12: AIEngine directional modifier getters ─────────────────────
// Returns the last cached External AI score modifier for a direction.
// These are safe to call at any time — return 0.0 (neutral) if no prior call.
// AUTH-12: ExternalAI failure → modifier=0.0, trading continues normally.
double ExternalAI_GetBuyModifier()  { return EnableExternalAI ? g_AI_LastBuyModifier  : 0.0; }
double ExternalAI_GetSellModifier() { return EnableExternalAI ? g_AI_LastSellModifier : 0.0; }

// Force a test call (Telegram /testaicall command)
double ExternalAI_ForceTestCall() {
   if(!EnableExternalAI) {
      Log_Add(LOG_INFO, "🌐 [AI] Test call skipped — EnableExternalAI=false");
      return 0.0;
   }
   Log_Add(LOG_INFO, "🌐 [AI] Manual test call initiated");
   return AI_CallWithFailover("BUY", SymbolInfoDouble(_Symbol, SYMBOL_BID),
                              65.0, 0.0);
}

//════════════════════════════════════════════════════════════════════
//  LIFECYCLE
//════════════════════════════════════════════════════════════════════

void ExternalAI_Init() {
   g_AI_LastScore        = 0.0;
   g_AI_LastReasoning    = "";
   g_AI_LastProvider     = "none";
   g_AI_LastCallTime     = 0;
   g_AI_Available        = false;
   g_AI_StatusBadge      = "AI: Offline";

   // Restore persisted daily counters (survives MT5 restart within same day)
   string dateKey = TimeToString(TimeCurrent(), TIME_DATE);
   double storedBudget = GlobalVariableGet(AI_PERSIST_PREFIX + "Budget_" + dateKey);
   double storedCalls  = GlobalVariableGet(AI_PERSIST_PREFIX + "Calls_"  + dateKey);
   g_AI_BudgetUsedToday = (storedBudget > 0) ? storedBudget : 0.0;
   g_AI_CallsToday      = (storedCalls  > 0) ? (int)storedCalls : 0;

   if(!EnableExternalAI) {
      Log_Add(LOG_INFO, "🌐 [AI] External AI Gateway disabled (EnableExternalAI=false)");
      UE_RegisterModule("ExternalAI", "1.0.0");
      return;
   }

   // Verify WebRequest access (attempt known-safe URL)
   // Note: actual API connectivity tested only on first real call
   bool hasClaude  = (AnthropicAPIKey  != "");
   bool hasGPT4o   = (OpenAIAPIKey     != "");
   bool hasGemini  = (GeminiAPIKey     != "");
   bool hasOllama  = (OllamaEndpoint   != "");
   int keyCount = (hasClaude?1:0) + (hasGPT4o?1:0) + (hasGemini?1:0) + (hasOllama?1:0);

   Log_Add(LOG_INFO, StringFormat(
      "🌐 [AI] Gateway ENABLED | Providers configured: %d"
      " | Daily budget: $%.2f | Max calls: %d | Budget used today: $%.4f",
      keyCount, MaxAPIBudgetUSD_Daily, MaxAPICallsPerDay, g_AI_BudgetUsedToday));

   if(keyCount == 0) {
      Log_Add(LOG_WARNING,
         "🌐 [AI] Gateway enabled but no API keys configured — all calls will return score=0");
   }

   // SECURITY AUDIT: confirm no key material reaches the log
   // Keys are stored in module-level globals and passed only via WebRequest headers/URL
   // They are NEVER written to: logs, Telegram, export CSV, dashboard, or GlobalVariables

   UE_RegisterModule("ExternalAI", "1.0.0");
   Log_Add(LOG_INFO, "🌐 [AI] External AI Gateway initialised ✅");
}

void ExternalAI_DailyReset() {
   AI_DailyReset();
}

// No OnTimer or Deinit needed — ExternalAI is purely request-driven
// (called synchronously from SignalGenerator when a signal fires)

#endif // SK_STOP_BOT_EXTERNALAI_MQH
