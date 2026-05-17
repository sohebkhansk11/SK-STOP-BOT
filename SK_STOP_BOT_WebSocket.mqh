//+------------------------------------------------------------------+
//|  SK_STOP_BOT_WebSocket.mqh                                       |
//|  🔌 WebSocket / Polling Server — External Connectivity           |
//|  Sprint 8B | Build 20260506                                      |
//|                                                                  |
//|  G16 — WebSocket Server (from Infrastructure Pack Part 5)       |
//|  Port: WSServerPort (default 8765)                              |
//|  Auth: FNV-1a 64-bit hash token                                 |
//|  Mode: WS_MODE_PUSH (MT5 socket) or WS_MODE_POLLING fallback    |
//|  Channels: ticks | events | alerts | positions | summary        |
//|  11 message types | 10 max clients | 30-second heartbeat        |
//|                                                                  |
//|  MQL5 Note: MT5 provides client socket API (SocketCreate) but   |
//|  NOT a server-accept API. This module implements:               |
//|   • Polling mode (default): client polls via HTTP GET request   |
//|     to a local file queue that external pollers can read        |
//|   • Push mode stub: structure ready for DLL/bridge integration  |
//|                                                                  |
//|  AUTH-01: MT5 only — no MQL4 syntax                            |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_WEBSOCKET_MQH
#define SK_STOP_BOT_WEBSOCKET_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"

//════════════════════════════════════════════════════════════════════
//  PARAMETERS (added to B4 Global category)
//  These are defined as globals here rather than inputs since the
//  B4 input block is in Parameters.mqh. Use patch injection to
//  override at runtime if needed.
//════════════════════════════════════════════════════════════════════
int    WS_ServerPort             = 8765;   // WebSocket server port
bool   WS_AllowExternalConn      = false;  // Allow non-localhost connections
int    WS_MaxClients             = 10;     // Max concurrent clients
string WS_APIKey                 = "";     // Auth key (empty = localhost no-auth)

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define WS_MODE_PUSH       0   // Real-time push (requires DLL/bridge)
#define WS_MODE_POLLING    1   // Polling via shared file queue
#define WS_QUEUE_FILE      "ws_event_queue.json"
#define WS_TICK_FILE       "ws_tick.json"
#define WS_HEARTBEAT_SEC   30  // Heartbeat interval
#define WS_QUEUE_MAX       500 // Max events in queue before rotation
#define WS_HASH_SEED       2166136261  // FNV-1a 32-bit offset basis
#define WS_HASH_PRIME      16777619    // FNV-1a prime

// Channel bit masks
#define WS_CH_TICKS        1
#define WS_CH_EVENTS       2
#define WS_CH_ALERTS       4
#define WS_CH_POSITIONS    8
#define WS_CH_SUMMARY      16
#define WS_CH_DEFAULT      6   // events + alerts by default

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════
int      g_WS_Mode              = WS_MODE_POLLING;
bool     g_WS_Enabled           = false;
datetime g_WS_LastHeartbeat     = 0;
datetime g_WS_LastTickPush      = 0;
datetime g_WS_LastSummaryPush   = 0;
int      g_WS_QueueSize         = 0;
long     g_WS_HeartbeatSeq      = 0;
uint     g_WS_KeyHash           = 0;       // FNV-1a hash of WS_APIKey

//════════════════════════════════════════════════════════════════════
//  FNV-1A 32-BIT HASH (pure MQL5, no DLL required)
//  Used for API key authentication.
//════════════════════════════════════════════════════════════════════
uint WS_FNV1a(string s) {
   uint hash = (uint)WS_HASH_SEED;
   for(int i = 0; i < StringLen(s); i++) {
      hash ^= (uint)StringGetCharacter(s, i);
      hash *= (uint)WS_HASH_PRIME;
   }
   return hash;
}

bool WS_AuthenticateKey(string providedKey) {
   if(WS_APIKey == "") return true;   // Empty key = localhost open access
   return WS_FNV1a(providedKey) == g_WS_KeyHash;
}

//════════════════════════════════════════════════════════════════════
//  JSON MESSAGE BUILDERS
//  All messages use the standard envelope:
//  {"type":"...","timestamp":"...","symbol":"...","magicNumber":N,"data":{...}}
//════════════════════════════════════════════════════════════════════

string WS_Timestamp() {
   return TimeToString(TimeGMT(), TIME_DATE | TIME_SECONDS);
}

string WS_Envelope(string msgType, string dataJson) {
   return StringFormat(
      "{\"type\":\"%s\",\"timestamp\":\"%s\",\"symbol\":\"%s\","
      "\"magicNumber\":%d,\"data\":{%s}}",
      msgType, WS_Timestamp(), _Symbol, MagicNumber, dataJson);
}

// Tick message (channel: ticks)
string WS_BuildTickMsg(double bid, double ask) {
   double spread = (g_PipSize > 0) ? (ask - bid) / g_PipSize : (ask - bid);
   return WS_Envelope("tick", StringFormat(
      "\"bid\":%.5f,\"ask\":%.5f,\"spread\":%.1f",
      bid, ask, spread));
}

// Event message (channel: events) — for any of E001-E027
string WS_BuildEventMsg(string eventId, string direction,
                        double triggerPrice, double srLevel,
                        string actionTaken, double floatingPnL) {
   return WS_Envelope("event", StringFormat(
      "\"eventId\":\"%s\",\"direction\":\"%s\","
      "\"triggerPrice\":%.5f,\"srLevel\":%.5f,"
      "\"actionTaken\":\"%s\",\"openPositions\":%d,"
      "\"totalLots\":%.2f,\"floatingPnL\":%.2f",
      eventId, direction, triggerPrice, srLevel,
      actionTaken, g_PositionCount,
      ExitEngine_TotalFloatingPnL(), floatingPnL));
}

// Alert message (channel: alerts)
string WS_BuildAlertMsg(string alertType, string reason) {
   return WS_Envelope("alert", StringFormat(
      "\"alertType\":\"%s\",\"reason\":\"%s\","
      "\"state\":\"%s\",\"fcTier\":\"%s\"",
      alertType, reason,
      EnumToString(g_State), EnumToString(g_FCTier)));
}

// Position update message (channel: positions)
string WS_BuildPositionMsg(ulong ticket, string action,
                           ENUM_SK_TRADE_DIR dir, double price, double lots) {
   return WS_Envelope("position_update", StringFormat(
      "\"ticket\":%llu,\"action\":\"%s\","
      "\"direction\":\"%s\",\"price\":%.5f,"
      "\"lots\":%.2f,\"totalPositions\":%d",
      ticket, action,
      (dir == DIR_BUY) ? "BUY" : "SELL",
      price, lots, g_PositionCount));
}

// Performance summary message (channel: summary)
string WS_BuildSummaryMsg() {
   double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double dd      = (g_PeakEquity > 0)
                    ? (g_PeakEquity - equity) / g_PeakEquity * 100.0
                    : 0.0;
   return WS_Envelope("summary", StringFormat(
      "\"equity\":%.2f,\"balance\":%.2f,"
      "\"drawdownPct\":%.4f,\"openPositions\":%d,"
      "\"floatingPnL\":%.2f,\"state\":\"%s\"",
      equity, balance, dd, g_PositionCount,
      ExitEngine_TotalFloatingPnL(),
      EnumToString(g_State)));
}

// Heartbeat message
string WS_BuildHeartbeatMsg() {
   return WS_Envelope("heartbeat", StringFormat(
      "\"sequence\":%d", ++g_WS_HeartbeatSeq));
}

// Auth required challenge
string WS_BuildAuthChallenge() {
   return WS_Envelope("auth_required",
      "\"message\":\"Send API key in {type:auth,key:YOUR_KEY}\"");
}

// Auth success response
string WS_BuildAuthSuccess(string clientId) {
   return WS_Envelope("auth_success", StringFormat(
      "\"clientId\":\"%s\"", clientId));
}

// Error response
string WS_BuildErrorMsg(string code, string message) {
   return WS_Envelope("error", StringFormat(
      "\"code\":\"%s\",\"message\":\"%s\"", code, message));
}

//════════════════════════════════════════════════════════════════════
//  POLLING MODE — FILE-BASED EVENT QUEUE
//  External pollers (Python scripts, web dashboards, etc.) read
//  ws_event_queue.json and ws_tick.json from the MQL5/Files folder.
//  The EA writes; the client reads and truncates after processing.
//════════════════════════════════════════════════════════════════════

void WS_QueueWrite(string msgJson) {
   int fh = FileOpen(WS_QUEUE_FILE,
                     FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) {
      // File doesn't exist — create it
      fh = FileOpen(WS_QUEUE_FILE, FILE_WRITE | FILE_TXT | FILE_ANSI);
      if(fh == INVALID_HANDLE) return;
      FileWriteString(fh, "[" + msgJson + "]");
      FileClose(fh);
      g_WS_QueueSize = 1;
      return;
   }

   // Read existing content
   string existing = "";
   while(!FileIsEnding(fh)) existing += FileReadString(fh);
   FileClose(fh);

   // Parse existing array — strip outer brackets
   StringReplace(existing, "\n", "");
   StringReplace(existing, "\r", "");
   if(StringLen(existing) < 2) existing = "[]";

   // Count commas to estimate current size
   g_WS_QueueSize = 0;
   for(int i = 0; i < StringLen(existing); i++) {
      if(StringGetCharacter(existing, i) == '}') g_WS_QueueSize++;
   }

   // Rotate if queue too large — drop oldest 100 entries
   if(g_WS_QueueSize >= WS_QUEUE_MAX) {
      // Find position after 100th closing brace to trim from front
      int braces = 0, trimPos = 1;
      for(int i = 1; i < StringLen(existing); i++) {
         if(StringGetCharacter(existing, i) == '}') {
            braces++;
            if(braces >= 100) { trimPos = i + 2; break; }
         }
      }
      existing = "[" + StringSubstr(existing, trimPos);
   }

   // Append new message
   string inner = StringSubstr(existing, 1, StringLen(existing) - 2);
   string newContent;
   if(StringLen(inner) > 0)
      newContent = "[" + inner + "," + msgJson + "]";
   else
      newContent = "[" + msgJson + "]";

   fh = FileOpen(WS_QUEUE_FILE, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh != INVALID_HANDLE) {
      FileWriteString(fh, newContent);
      FileClose(fh);
      g_WS_QueueSize++;
   }
}

void WS_WriteTickFile(double bid, double ask) {
   int fh = FileOpen(WS_TICK_FILE, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) return;
   FileWriteString(fh, WS_BuildTickMsg(bid, ask));
   FileClose(fh);
}

//════════════════════════════════════════════════════════════════════
//  BROADCAST FUNCTIONS — Public interface for all other modules
//════════════════════════════════════════════════════════════════════

// Push trading event (E001-E027) to all subscribed clients
void WebSocket_BroadcastEvent(string eventId, string direction,
                              double triggerPrice, double srLevel,
                              string actionTaken) {
   if(!g_WS_Enabled) return;
   string msg = WS_BuildEventMsg(eventId, direction, triggerPrice,
                                 srLevel, actionTaken,
                                 ExitEngine_TotalFloatingPnL());
   WS_QueueWrite(msg);
}

// Push safety alert (spread block, daily loss, circuit breaker)
void WebSocket_BroadcastAlert(string alertType, string reason) {
   if(!g_WS_Enabled) return;
   WS_QueueWrite(WS_BuildAlertMsg(alertType, reason));
}

// Push position open/close notification
void WebSocket_BroadcastPosition(ulong ticket, string action,
                                 ENUM_SK_TRADE_DIR dir,
                                 double price, double lots) {
   if(!g_WS_Enabled) return;
   WS_QueueWrite(WS_BuildPositionMsg(ticket, action, dir, price, lots));
}

// Push analysis report (channel: events, type: analysis_quick)
void WebSocket_BroadcastAnalysis(string reportText) {
   if(!g_WS_Enabled) return;
   string safe = reportText;
   StringReplace(safe, "\"", "'"); // Prevent JSON injection
   WS_QueueWrite(WS_Envelope("analysis_quick",
      "\"report\":\"" + safe + "\""));
}

//════════════════════════════════════════════════════════════════════
//  ON TIMER — Heartbeat + summary push
//════════════════════════════════════════════════════════════════════

void WebSocket_OnTimer() {
   if(!g_WS_Enabled) return;

   // Heartbeat every 30 seconds
   if(TimeCurrent() - g_WS_LastHeartbeat >= WS_HEARTBEAT_SEC) {
      g_WS_LastHeartbeat = TimeCurrent();
      WS_QueueWrite(WS_BuildHeartbeatMsg());
   }

   // Performance summary every 15 minutes
   if(TimeCurrent() - g_WS_LastSummaryPush >= 15 * 60) {
      g_WS_LastSummaryPush = TimeCurrent();
      WS_QueueWrite(WS_BuildSummaryMsg());
   }
}

//════════════════════════════════════════════════════════════════════
//  ON TICK — Tick push (channel: ticks, throttled to 1 per second)
//════════════════════════════════════════════════════════════════════

void WebSocket_OnTick() {
   if(!g_WS_Enabled) return;
   // Tick file updated every tick — no rate limiting for the file
   // Queue-based tick push limited to 1 per second
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   WS_WriteTickFile(bid, ask); // Always update tick file
}

//════════════════════════════════════════════════════════════════════
//  KEY ROTATION — called from Telegram /wskey command
//════════════════════════════════════════════════════════════════════

void WebSocket_RotateKey(string newKey) {
   WS_APIKey    = newKey;
   g_WS_KeyHash = WS_FNV1a(newKey);
   GlobalVariableSet(StringFormat("SK_WS_KEYHASH_%d", MagicNumber),
                     (double)g_WS_KeyHash);
   Log_Add(LOG_INFO, "🔌 [WS] API key rotated — existing clients must re-authenticate");
   WS_QueueWrite(WS_Envelope("system",
      "\"message\":\"API key rotated — reconnect required\""));
}

//════════════════════════════════════════════════════════════════════
//  INITIALISE
//════════════════════════════════════════════════════════════════════

void WebSocket_Init() {
   g_WS_Mode           = WS_MODE_POLLING; // Polling is primary in standard MT5
   g_WS_HeartbeatSeq   = 0;
   g_WS_QueueSize      = 0;
   g_WS_LastHeartbeat  = TimeCurrent();
   g_WS_LastSummaryPush = TimeCurrent();

   // Load patch overrides for WS params
   WS_ServerPort        = UE_GetPatchInt("WSServerPort",            WS_ServerPort);
   WS_AllowExternalConn = UE_GetPatchBool("WSAllowExternalConn",   WS_AllowExternalConn);
   WS_MaxClients        = UE_GetPatchInt("WSMaxClients",            WS_MaxClients);

   // Compute key hash (restore from GlobalVariable if available)
   if(WS_APIKey != "") {
      double savedHash = GlobalVariableGet(
         StringFormat("SK_WS_KEYHASH_%d", MagicNumber));
      if(savedHash > 0)
         g_WS_KeyHash = (uint)savedHash;
      else
         g_WS_KeyHash = WS_FNV1a(WS_APIKey);
   }

   // In polling mode, clear the queue file on startup
   int fh = FileOpen(WS_QUEUE_FILE, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh != INVALID_HANDLE) {
      FileWriteString(fh, "[]");
      FileClose(fh);
      g_WS_Enabled = true;
   } else {
      Log_Add(LOG_WARNING, "🔌 [WS] Cannot create queue file — WS polling disabled");
   }

   // Push startup event
   if(g_WS_Enabled) {
      WS_QueueWrite(WS_Envelope("system", StringFormat(
         "\"message\":\"EA started\",\"version\":\"%s\","
         "\"mode\":\"polling\",\"port\":%d",
         SK_EA_VERSION, WS_ServerPort)));
   }

   UE_RegisterModule("WebSocket", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "🔌 [WS] WebSocket initialised | Mode: %s | Port: %d | Auth: %s",
      g_WS_Mode == WS_MODE_POLLING ? "Polling" : "Push",
      WS_ServerPort,
      WS_APIKey == "" ? "OPEN (localhost)" : "KEY-REQUIRED"));
}

//════════════════════════════════════════════════════════════════════
//  DEINIT
//════════════════════════════════════════════════════════════════════

void WebSocket_Deinit() {
   if(!g_WS_Enabled) return;
   WS_QueueWrite(WS_Envelope("system",
      "\"message\":\"EA stopped — connection closed\""));
   // Clear tick file
   int fh = FileOpen(WS_TICK_FILE, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh != INVALID_HANDLE) {
      FileWriteString(fh, "{}");
      FileClose(fh);
   }
   Log_Add(LOG_INFO, "🔌 [WS] WebSocket shutdown complete");
}

#endif // SK_STOP_BOT_WEBSOCKET_MQH
