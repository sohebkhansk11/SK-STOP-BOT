//+------------------------------------------------------------------+
//|  SK_STOP_BOT_ZMQPublisher.mqh                                    |
//|  🌐 Layer 7 — ZMQ PUB/SUB Bridge → FastAPI Web Dashboard        |
//|  Sprint 11 — NEW FILE                                            |
//|                                                                  |
//|  Architecture:                                                   |
//|    EA PUB(5555) ──▶ Python SUB ──▶ WebSocket ──▶ Browser        |
//|    Browser ──▶ REST ──▶ Python PUB(5556) ──▶ EA SUB             |
//|                                                                  |
//|  ZMQ DLL requirement:                                            |
//|    libzmq-v141-mt-4_3_5.dll  (ZeroMQ 4.3.x, MSVC 2017 x64)    |
//|    Place in:  <MT5 data folder>\MQL5\Libraries\                  |
//|    Source:    https://github.com/zeromq/libzmq/releases          |
//|                                                                  |
//|  Functions called by SK_STOP_BOT.mq5:                           |
//|    ZMQ_Init()           — OnInit   (after tester guard)         |
//|    ZMQ_OnTick()         — OnTick   (tick publish + cmd poll)    |
//|    ZMQ_OnTimer()        — OnTimer  (full state broadcast)       |
//|    ZMQ_Deinit()         — OnDeinit                              |
//|    ZMQ_PublishEvent()   — ad-hoc event publish from any module  |
//|    ZMQ_PublishLog()     — mirror log entries to dashboard        |
//|                                                                  |
//|  If the DLL fails to load: g_ZMQ_Ready=false, all calls are     |
//|  silently no-ops. EA continues trading normally. AUTH-12 style.  |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_ZMQPUBLISHER_MQH
#define SK_STOP_BOT_ZMQPUBLISHER_MQH

//════════════════════════════════════════════════════════════════════
//  ZMQ DLL IMPORTS
//  All pointer types map to ulong (8-byte on 64-bit Windows).
//  zmq_send / zmq_recv use uchar[] for raw byte buffers.
//  zmq_setsockopt uses uchar[] for option value (e.g., subscribe filter).
//════════════════════════════════════════════════════════════════════
#import "libzmq-v141-mt-4_3_5.dll"
   ulong zmq_ctx_new();
   int   zmq_ctx_destroy(ulong ctx);
   ulong zmq_socket(ulong ctx, int type);
   int   zmq_close(ulong socket);
   int   zmq_bind(ulong socket, string addr);
   int   zmq_connect(ulong socket, string addr);
   int   zmq_send(ulong socket, uchar &buf[], uint len, int flags);
   int   zmq_recv(ulong socket, uchar &buf[], uint len, int flags);
   int   zmq_setsockopt(ulong socket, int optName, uchar &optVal[], uint optLen);
#import

// Shell launch for WebDashboardAutoLaunch
#import "shell32.dll"
   int ShellExecuteW(int hwnd, string op, string file, string params, string dir, int show);
#import

//════════════════════════════════════════════════════════════════════
//  ZMQ CONSTANTS
//════════════════════════════════════════════════════════════════════
#define ZMQ_PUB          1     // Publisher socket type
#define ZMQ_SUB          2     // Subscriber socket type
#define ZMQ_NOBLOCK      1     // Non-blocking flag for recv
#define ZMQ_SUBSCRIBE    6     // setsockopt option: add subscription filter
#define ZMQ_RCVTIMEO    27     // setsockopt: receive timeout (ms)
#define ZMQ_SNDTIMEO    28     // setsockopt: send timeout (ms)
#define ZMQ_LINGER       17    // setsockopt: linger period on close (ms)

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════
bool     g_ZMQ_Ready        = false;   // true only if DLL loaded + sockets bound
ulong    g_ZMQ_Ctx          = 0;       // ZMQ context handle
ulong    g_ZMQ_PubSock      = 0;       // PUB socket (EA → Python)
ulong    g_ZMQ_SubSock      = 0;       // SUB socket (Python → EA)

// Interval gate: last tick publish timestamp
ulong    g_ZMQ_LastTickMs   = 0;
// Timer-period publish counters (used to spread timer load across calls)
int      g_ZMQ_TimerCycle   = 0;
// Message sequence counter for diagnostics
ulong    g_ZMQ_MsgCount     = 0;

//════════════════════════════════════════════════════════════════════
//  FORWARD DECLARATIONS
//════════════════════════════════════════════════════════════════════
void   ZMQ_Init();
void   ZMQ_OnTick();
void   ZMQ_OnTimer();
void   ZMQ_Deinit();
void   ZMQ_PublishEvent(const string msgType, const string jsonData);
void   ZMQ_PublishLog(const string level, const string msg);

// Internal
bool   ZMQ_BindPub(int port);
bool   ZMQ_ConnectSub(int port);
void   ZMQ_PollCommands();
void   ZMQ_DispatchCommand(const string raw);
void   ZMQ_PublishTick();
void   ZMQ_PublishPositions();
void   ZMQ_PublishGrid();
void   ZMQ_PublishSMCContext();
void   ZMQ_PublishAIML();
void   ZMQ_PublishSafety();
void   ZMQ_PublishHedge();
void   ZMQ_PublishDaily();
void   ZMQ_PublishHeartbeat();
void   ZMQ_PublishParams();
void   ZMQ_AutoLaunchDashboard();
string ZMQ_EscJson(const string s);
ulong  ZMQ_MillisSinceEpoch();
bool   ZMQ_SetSockOpt_Int(ulong sock, int opt, int val);
bool   ZMQ_SetSockOpt_Empty(ulong sock, int opt);
int    ZMQ_SendStr(ulong sock, const string payload);

//════════════════════════════════════════════════════════════════════
//  PUBLIC — ZMQ_Init
//  Called from OnInit AFTER g_IsTester guard. Creates ZMQ context,
//  binds the PUB socket, connects the SUB socket, subscribes to all
//  topics. Optionally launches the Python dashboard process.
//
//  FAILURE MODE: if DLL is missing or bind fails → g_ZMQ_Ready=false.
//  All subsequent calls to ZMQ_* functions silently no-op.
//  EA trading is unaffected. AUTH-12 pattern.
//════════════════════════════════════════════════════════════════════
void ZMQ_Init() {
   g_ZMQ_Ready = false;

   // Attempt to create ZMQ context — will throw if DLL absent
   g_ZMQ_Ctx = zmq_ctx_new();
   if(g_ZMQ_Ctx == 0) {
      Log_Add(LOG_WARNING,
         "⚠️ [ZMQ] zmq_ctx_new() returned 0 — libzmq DLL missing or load failed."
         " Dashboard disabled. Place libzmq-v141-mt-4_3_5.dll in MQL5\\Libraries\\");
      return;
   }

   // PUB socket — EA publishes, Python subscribes
   if(!ZMQ_BindPub(ZMQ_PublisherPort)) {
      zmq_ctx_destroy(g_ZMQ_Ctx);
      g_ZMQ_Ctx = 0;
      return;
   }

   // SUB socket — Python publishes commands, EA subscribes
   if(!ZMQ_ConnectSub(ZMQ_SubscriberPort)) {
      zmq_close(g_ZMQ_PubSock);
      zmq_ctx_destroy(g_ZMQ_Ctx);
      g_ZMQ_PubSock = 0;
      g_ZMQ_Ctx     = 0;
      return;
   }

   g_ZMQ_Ready     = true;
   g_ZMQ_MsgCount  = 0;
   g_ZMQ_TimerCycle = 0;

   Log_Add(LOG_INFO, StringFormat(
      "🌐 [ZMQ] Ready | PUB port: %d | SUB port: %d | Dashboard: http://localhost:%d",
      ZMQ_PublisherPort, ZMQ_SubscriberPort, WebDashboardPort));

   // Publish initial params snapshot so the dashboard sees the config immediately
   ZMQ_PublishParams();

   // Optional: auto-launch the Python dashboard process
   if(WebDashboardAutoLaunch)
      ZMQ_AutoLaunchDashboard();
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — ZMQ_OnTick
//  Called every tick from OnTick step 13.
//  Publishes tick data at the configured interval (ZMQ_PublishIntervalMs).
//  Polls the SUB socket for incoming commands every tick.
//════════════════════════════════════════════════════════════════════
void ZMQ_OnTick() {
   if(!g_ZMQ_Ready) return;

   // ── Command poll (every tick — low latency for controls) ─────────
   ZMQ_PollCommands();

   // ── Tick publish (interval-gated to avoid overwhelming) ───────────
   if(!ZMQ_PublishTicks) return;
   ulong nowMs = ZMQ_MillisSinceEpoch();
   if((nowMs - g_ZMQ_LastTickMs) < (ulong)ZMQ_PublishIntervalMs) return;
   g_ZMQ_LastTickMs = nowMs;
   ZMQ_PublishTick();
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — ZMQ_OnTimer
//  Called every 500ms from OnTimer.
//  Rotates through full-state packet types across timer cycles to
//  spread the JSON serialisation load. Each type is published at
//  most once per 2-4 seconds (4-8 timer cycles × 500ms).
//════════════════════════════════════════════════════════════════════
void ZMQ_OnTimer() {
   if(!g_ZMQ_Ready) return;

   g_ZMQ_TimerCycle++;

   // Heartbeat every cycle (1 Hz)
   ZMQ_PublishHeartbeat();

   // Positions — every cycle
   ZMQ_PublishPositions();

   // Grid — every 2nd cycle (every 1 s)
   if(ZMQ_StreamGrid && (g_ZMQ_TimerCycle % 2 == 0))
      ZMQ_PublishGrid();

   // SMC — every 4th cycle (every 2 s)
   if(ZMQ_PublishSMC && (g_ZMQ_TimerCycle % 4 == 0))
      ZMQ_PublishSMCContext();

   // AIML — every 4th cycle, offset by 2 (every 2 s, staggered)
   if(ZMQ_PublishAI && (g_ZMQ_TimerCycle % 4 == 2))
      ZMQ_PublishAIML();

   // Safety + Hedge — every 6th cycle (every 3 s)
   if(g_ZMQ_TimerCycle % 6 == 0) {
      ZMQ_PublishSafety();
      ZMQ_PublishHedge();
   }

   // Daily stats — every 10th cycle (every 5 s)
   if(g_ZMQ_TimerCycle % 10 == 0)
      ZMQ_PublishDaily();

   // Reset cycle counter to avoid ulong overflow at extreme uptimes
   if(g_ZMQ_TimerCycle >= 10000) g_ZMQ_TimerCycle = 0;
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — ZMQ_Deinit
//  Gracefully closes sockets and destroys ZMQ context.
//════════════════════════════════════════════════════════════════════
void ZMQ_Deinit() {
   if(!g_ZMQ_Ready && g_ZMQ_Ctx == 0) return;

   // Set linger=0 so sockets close immediately (no waiting for pending sends)
   if(g_ZMQ_PubSock != 0) { ZMQ_SetSockOpt_Int(g_ZMQ_PubSock, ZMQ_LINGER, 0); zmq_close(g_ZMQ_PubSock); g_ZMQ_PubSock = 0; }
   if(g_ZMQ_SubSock != 0) { ZMQ_SetSockOpt_Int(g_ZMQ_SubSock, ZMQ_LINGER, 0); zmq_close(g_ZMQ_SubSock); g_ZMQ_SubSock = 0; }
   if(g_ZMQ_Ctx     != 0) { zmq_ctx_destroy(g_ZMQ_Ctx); g_ZMQ_Ctx = 0; }

   g_ZMQ_Ready = false;
   Log_Add(LOG_INFO, StringFormat(
      "🌐 [ZMQ] Deinit complete | Total messages sent: %I64u", g_ZMQ_MsgCount));
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — ZMQ_PublishEvent
//  Generic publish: wraps jsonData in {"type":T,"data":D} envelope.
//  Called from any module via: ZMQ_PublishEvent("SIGNAL", "{ ... }");
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishEvent(const string msgType, const string jsonData) {
   if(!g_ZMQ_Ready) return;
   string envelope = StringFormat("{\"type\":\"%s\",\"data\":%s}", msgType, jsonData);
   ZMQ_SendStr(g_ZMQ_PubSock, envelope);
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — ZMQ_PublishLog
//  Mirrors an EA log entry to the dashboard log terminal.
//  Called from the Log module when ZMQ_PublishLog param is true.
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishLog(const string level, const string msg) {
   if(!g_ZMQ_Ready || !ZMQ_StreamLog) return;
   string ts  = TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS);
   string json = StringFormat(
      "{\"level\":\"%s\",\"message\":\"%s\",\"ts\":\"%s\"}",
      level, ZMQ_EscJson(msg), ts);
   ZMQ_PublishEvent("LOG", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — ZMQ_BindPub
//  Creates and binds the PUB socket. Sets send timeout to 50ms so
//  sends never block the EA when no subscriber is connected.
//════════════════════════════════════════════════════════════════════
bool ZMQ_BindPub(int port) {
   g_ZMQ_PubSock = zmq_socket(g_ZMQ_Ctx, ZMQ_PUB);
   if(g_ZMQ_PubSock == 0) {
      Log_Add(LOG_WARNING, "⚠️ [ZMQ] zmq_socket(PUB) failed");
      return false;
   }
   ZMQ_SetSockOpt_Int(g_ZMQ_PubSock, ZMQ_SNDTIMEO, 50);   // 50ms send timeout
   ZMQ_SetSockOpt_Int(g_ZMQ_PubSock, ZMQ_LINGER,   0);     // don't linger on close

   string addr = StringFormat("tcp://127.0.0.1:%d", port);
   if(zmq_bind(g_ZMQ_PubSock, addr) != 0) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [ZMQ] PUB bind failed on %s — port in use or permission denied", addr));
      zmq_close(g_ZMQ_PubSock);
      g_ZMQ_PubSock = 0;
      return false;
   }
   Log_Add(LOG_INFO, StringFormat("🌐 [ZMQ] PUB socket bound: %s", addr));
   return true;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — ZMQ_ConnectSub
//  Creates and connects the SUB socket to Python's PUB.
//  Subscribes to all topics (empty string filter).
//════════════════════════════════════════════════════════════════════
bool ZMQ_ConnectSub(int port) {
   g_ZMQ_SubSock = zmq_socket(g_ZMQ_Ctx, ZMQ_SUB);
   if(g_ZMQ_SubSock == 0) {
      Log_Add(LOG_WARNING, "⚠️ [ZMQ] zmq_socket(SUB) failed");
      return false;
   }
   ZMQ_SetSockOpt_Int(g_ZMQ_SubSock, ZMQ_RCVTIMEO, 0);    // non-blocking poll
   ZMQ_SetSockOpt_Int(g_ZMQ_SubSock, ZMQ_LINGER,   0);

   // Subscribe to all messages (empty filter string)
   ZMQ_SetSockOpt_Empty(g_ZMQ_SubSock, ZMQ_SUBSCRIBE);

   string addr = StringFormat("tcp://127.0.0.1:%d", port);
   if(zmq_connect(g_ZMQ_SubSock, addr) != 0) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [ZMQ] SUB connect failed to %s — Python dashboard not running?", addr));
      zmq_close(g_ZMQ_SubSock);
      g_ZMQ_SubSock = 0;
      return false;
   }
   Log_Add(LOG_INFO, StringFormat("🌐 [ZMQ] SUB socket connected: %s", addr));
   return true;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — ZMQ_PollCommands
//  Non-blocking poll of the SUB socket. Reads all queued messages,
//  dispatches each to ZMQ_DispatchCommand(). Typically called every
//  tick for low latency control response.
//════════════════════════════════════════════════════════════════════
void ZMQ_PollCommands() {
   if(g_ZMQ_SubSock == 0) return;
   uchar buf[4096];
   int   maxCmds = 10;   // process at most 10 commands per tick to stay responsive

   for(int i = 0; i < maxCmds; i++) {
      ArrayInitialize(buf, 0);
      int rcvd = zmq_recv(g_ZMQ_SubSock, buf, ArraySize(buf) - 1, ZMQ_NOBLOCK);
      if(rcvd <= 0) break;
      string raw = CharArrayToString(buf, 0, rcvd, CP_UTF8);
      ZMQ_DispatchCommand(raw);
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — ZMQ_DispatchCommand
//  Parses a JSON command string from the Python dashboard and
//  executes the corresponding EA action. Simple string-based parser
//  (no external JSON library required).
//
//  Supported actions:
//    CLOSE_ALL           → ExitEngine_ForceCloseAll
//    PAUSE_ENTRIES       → g_DailyLimitHit = pause
//    EMERGENCY_STOP      → g_EmergencyMode = true
//    SET_PARAM           → Params_SetRuntime(name, value)
//    SEMI_AUTO_APPROVE   → SafetySystems_ApproveSemiAuto(id)
//    SEMI_AUTO_REJECT    → SafetySystems_RejectSemiAuto(id)
//    SMC_PRINT_SUMMARY   → SMCEngine_PrintSummary()
//    REFRESH_LEVELS      → LevelDetector_ForceRefresh()
//    DAILY_RESET         → triggers daily reset flag
//════════════════════════════════════════════════════════════════════
void ZMQ_DispatchCommand(const string raw) {
   if(StringLen(raw) < 5) return;
   Log_Add(LOG_INFO, StringFormat("🌐 [ZMQ] CMD received: %s", raw));

   // Extract "action" field — simple substring search
   string action = "";
   int aPos = StringFind(raw, "\"action\"");
   if(aPos >= 0) {
      int q1 = StringFind(raw, "\"", aPos + 9);
      if(q1 >= 0) {
         int q2 = StringFind(raw, "\"", q1 + 1);
         if(q2 > q1) action = StringSubstr(raw, q1 + 1, q2 - q1 - 1);
      }
   }
   if(StringLen(action) == 0) {
      Log_Add(LOG_WARNING, "⚠️ [ZMQ] CMD missing 'action' field");
      return;
   }

   // ── Dispatch ───────────────────────────────────────────────────
   if(action == "CLOSE_ALL") {
      string reason = "DASHBOARD_REMOTE";
      ExitEngine_ForceCloseAll(reason);
      Log_Add(LOG_WARNING, "🌐 [ZMQ] CLOSE_ALL executed by dashboard");
   }
   else if(action == "PAUSE_ENTRIES") {
      // Extract "pause": true/false
      bool pause = (StringFind(raw, "\"pause\":true") >= 0);
      g_DailyLimitHit = pause;
      Log_Add(LOG_INFO, StringFormat(
         "🌐 [ZMQ] PAUSE_ENTRIES: %s", pause ? "PAUSED" : "RESUMED"));
   }
   else if(action == "EMERGENCY_STOP") {
      g_EmergencyMode = true;
      Log_Add(LOG_CRITICAL, "🌐 [ZMQ] EMERGENCY_STOP triggered by dashboard");
   }
   else if(action == "SET_PARAM") {
      // Extract "name" and "value" fields
      string pName = "", pValue = "";
      int nPos = StringFind(raw, "\"name\"");
      if(nPos >= 0) {
         int q1 = StringFind(raw, "\"", nPos + 7);
         if(q1 >= 0) { int q2 = StringFind(raw, "\"", q1+1); if(q2>q1) pName = StringSubstr(raw, q1+1, q2-q1-1); }
      }
      int vPos = StringFind(raw, "\"value\"");
      if(vPos >= 0) {
         int q1 = StringFind(raw, "\"", vPos + 8);
         if(q1 >= 0) { int q2 = StringFind(raw, "\"", q1+1); if(q2>q1) pValue = StringSubstr(raw, q1+1, q2-q1-1); }
      }
      if(StringLen(pName) > 0) {
         Log_Add(LOG_INFO, StringFormat(
            "🌐 [ZMQ] SET_PARAM: %s = %s (runtime param change — recompile required for input params)", pName, pValue));
         // Note: MQL5 input parameters cannot be changed at runtime via code.
         // Runtime-settable params (e.g., g_P_* cache) can be updated here.
         // Expand this block as additional runtime-settable fields are identified.
         if(pName == "MLSignalWeight")     { g_P_MLSignalWeight    = StringToDouble(pValue); Params_InitEffective_AIExt(); }
         else if(pName == "SMCSignalWeight")  { g_P_SMCSignalWeight   = StringToDouble(pValue); Params_InitEffective_AIExt(); }
         else if(pName == "TrendSignalWeight"){ g_P_TrendSignalWeight = StringToDouble(pValue); Params_InitEffective_AIExt(); }
         else if(pName == "MLVetoThreshold")  { g_P_MLVetoThreshold   = StringToDouble(pValue); }
         else if(pName == "MLConfirmThreshold"){ g_P_MLConfirmThreshold = StringToDouble(pValue); }
         else Log_Add(LOG_WARNING, StringFormat("⚠️ [ZMQ] SET_PARAM: '%s' is not a runtime-settable parameter", pName));
         ZMQ_PublishParams(); // echo updated params back to dashboard
      }
   }
   else if(action == "SEMI_AUTO_APPROVE") {
      int idPos = StringFind(raw, "\"suggestion_id\"");
      string sugId = "";
      if(idPos >= 0) {
         int q1 = StringFind(raw, "\"", idPos + 16);
         if(q1 >= 0) { int q2 = StringFind(raw, "\"", q1+1); if(q2>q1) sugId = StringSubstr(raw, q1+1, q2-q1-1); }
      }
      if(StringLen(sugId) > 0) {
         Log_Add(LOG_INFO, StringFormat("🌐 [ZMQ] SEMI_AUTO_APPROVE: %s", sugId));
         SafetySystems_ApproveSemiAuto(sugId);
      }
   }
   else if(action == "SEMI_AUTO_REJECT") {
      int idPos = StringFind(raw, "\"suggestion_id\"");
      string sugId = "";
      if(idPos >= 0) {
         int q1 = StringFind(raw, "\"", idPos + 16);
         if(q1 >= 0) { int q2 = StringFind(raw, "\"", q1+1); if(q2>q1) sugId = StringSubstr(raw, q1+1, q2-q1-1); }
      }
      if(StringLen(sugId) > 0) {
         Log_Add(LOG_INFO, StringFormat("🌐 [ZMQ] SEMI_AUTO_REJECT: %s", sugId));
         SafetySystems_RejectSemiAuto(sugId);
      }
   }
   else if(action == "SMC_PRINT_SUMMARY") {
      if(EnableSMCEngine) SMCEngine_PrintSummary();
   }
   else if(action == "REFRESH_LEVELS") {
      LevelDetector_ForceRefresh();
      Log_Add(LOG_INFO, "🌐 [ZMQ] REFRESH_LEVELS: LevelDetector force refresh");
   }
   else if(action == "DAILY_RESET") {
      g_LastDailyReset = 0; // forces SK_CheckDailyReset() to fire on next tick
      Log_Add(LOG_INFO, "🌐 [ZMQ] DAILY_RESET: scheduled for next tick");
   }
   else {
      Log_Add(LOG_WARNING, StringFormat("⚠️ [ZMQ] Unknown action: %s", action));
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — TICK PUBLISH
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishTick() {
   double bid      = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask      = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double balance  = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity   = AccountInfoDouble(ACCOUNT_EQUITY);
   double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   double floatPnL = equity - balance;
   double ddPct    = (balance > 0) ? MathAbs(MathMin(0, floatPnL)) / balance * 100.0 : 0.0;

   string json = StringFormat(
      "{"
        "\"bid\":%.5f,\"ask\":%.5f,\"pipSize\":%.5f,\"tickValue\":%.5f,"
        "\"balance\":%.2f,\"equity\":%.2f,\"freeMargin\":%.2f,"
        "\"floatingPnl\":%.2f,\"drawdownPct\":%.2f,"
        "\"posCount\":%d,\"atr\":%.5f,"
        "\"state\":\"%s\",\"regime\":\"%s\","
        "\"magic\":%d,\"symbol\":\"%s\",\"timeframe\":\"%s\","
        "\"newsBlock\":%s,\"spreadBlock\":%s,"
        "\"dailyLimitHit\":%s,\"lossStreakPaused\":%s,\"emergencyMode\":%s"
      "}",
      bid, ask, g_PipSize, g_TickValue,
      balance, equity, freeMargin,
      floatPnL, ddPct,
      g_PositionCount, g_CurrentATR,
      EnumToString(g_State), EnumToString(g_Regime),
      MagicNumber, _Symbol, EnumToString(Period()),
      g_NewsBlockActive ? "true" : "false",
      g_SpreadBlocked   ? "true" : "false",
      g_DailyLimitHit        ? "true" : "false",
      g_LossStreakPaused     ? "true" : "false",
      g_EmergencyMode        ? "true" : "false");

   ZMQ_PublishEvent("TICK", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — POSITIONS PUBLISH
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishPositions() {
   // Capture current prices once for the snapshot
   double curBid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double curAsk = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   string posArr = "[";
   for(int i = 0; i < g_PositionCount; i++) {
      if(i > 0) posArr += ",";
      bool   isBuy = (g_Positions[i].direction == DIR_BUY);
      string dir   = isBuy ? "BUY" : "SELL";
      // currentPrice: bid for BUY (close price), ask for SELL (close price)
      double curPrice = isBuy ? curBid : curAsk;
      posArr += StringFormat(
         "{\"ticket\":%I64d,\"type\":\"%s\",\"lots\":%.2f,"
          "\"entry\":%.5f,\"currentPrice\":%.5f,"
          "\"profit\":%.2f,\"sl\":%.5f,\"tp\":%.5f,"
          "\"gridLevel\":%d,\"openTime\":\"%s\"}",
         g_Positions[i].ticket, dir, g_Positions[i].lotSize,
         g_Positions[i].entryPrice, curPrice,
         g_Positions[i].floatingPL, g_Positions[i].stopLoss, g_Positions[i].takeProfit,
         g_Positions[i].gridLevel,
         TimeToString(g_Positions[i].openTime, TIME_DATE|TIME_MINUTES));
   }
   posArr += "]";
   ZMQ_PublishEvent("POSITIONS", StringFormat("{\"positions\":%s}", posArr));
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — GRID PUBLISH (BUY + SELL sessions)
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishGrid() {
   // BUY session
   string buyJson = StringFormat(
      "{\"activeCount\":%d,\"entryPriceL1\":%.5f,\"avgEntryPrice\":%.5f,"
       "\"totalLots\":%.2f,\"floatingPnl\":%.2f,\"hedgeActive\":%s}",
      g_BuySession.activeCount,
      g_BuySession.entryPrice_L1,
      g_BuySession.avgEntryPrice,
      g_BuySession.totalLots,
      g_BuySession.totalFloatingPL,
      g_BuySession.hedgeActive ? "true" : "false");
   ZMQ_PublishEvent("GRID_BUY", buyJson);

   // SELL session
   string sellJson = StringFormat(
      "{\"activeCount\":%d,\"entryPriceL1\":%.5f,\"avgEntryPrice\":%.5f,"
       "\"totalLots\":%.2f,\"floatingPnl\":%.2f,\"hedgeActive\":%s}",
      g_SellSession.activeCount,
      g_SellSession.entryPrice_L1,
      g_SellSession.avgEntryPrice,
      g_SellSession.totalLots,
      g_SellSession.totalFloatingPL,
      g_SellSession.hedgeActive ? "true" : "false");
   ZMQ_PublishEvent("GRID_SELL", sellJson);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SMC CONTEXT PUBLISH
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishSMCContext() {
   if(!EnableSMCEngine) return;
   SK_SMC_Context ctx = SMCEngine_GetContext();

   string json = StringFormat(
      "{"
        "\"context\":{"
          "\"inBullOBZone\":%s,\"inBearOBZone\":%s,"
          "\"activeBullOBCount\":%d,\"activeBearOBCount\":%d,"
          "\"nearestBullOBHigh\":%.5f,\"nearestBullOBLow\":%.5f,"
          "\"nearestBearOBHigh\":%.5f,\"nearestBearOBLow\":%.5f,"
          "\"bullFVGPresent\":%s,\"bearFVGPresent\":%s,"
          "\"inBullFVG\":%s,\"inBearFVG\":%s,"
          "\"activeBullFVGCount\":%d,\"activeBearFVGCount\":%d,"
          "\"recentBullBOS\":%s,\"recentBearBOS\":%s,"
          "\"lastBOSLevel\":%.5f,"
          "\"recentBullCHoCH\":%s,\"recentBearCHoCH\":%s,"
          "\"lastCHoCHLevel\":%.5f,\"lastCHoCHDisplacementPips\":%.1f,"
          "\"sweepDetected\":%s,\"bullSweep\":%s,\"bearSweep\":%s,"
          "\"bullConfluenceBonus\":%.1f,\"bearConfluenceBonus\":%.1f,"
          "\"multiTFAligned\":%s,"
          "\"obRequirementMet\":%s,\"fvgRequirementMet\":%s"
        "}"
      "}",
      ctx.inBullOBZone ? "true":"false", ctx.inBearOBZone ? "true":"false",
      ctx.activeBullOBCount, ctx.activeBearOBCount,
      ctx.nearestBullOBHigh, ctx.nearestBullOBLow,
      ctx.nearestBearOBHigh, ctx.nearestBearOBLow,
      ctx.bullFVGPresent ? "true":"false", ctx.bearFVGPresent ? "true":"false",
      ctx.inBullFVG ? "true":"false", ctx.inBearFVG ? "true":"false",
      ctx.activeBullFVGCount, ctx.activeBearFVGCount,
      ctx.recentBullBOS ? "true":"false", ctx.recentBearBOS ? "true":"false",
      ctx.lastBOSLevel,
      ctx.recentBullCHoCH ? "true":"false", ctx.recentBearCHoCH ? "true":"false",
      ctx.lastCHoCHLevel, ctx.lastCHoCHDisplacementPips,
      ctx.sweepDetected ? "true":"false",
      ctx.bullSweep ? "true":"false", ctx.bearSweep ? "true":"false",
      ctx.bullConfluenceBonus, ctx.bearConfluenceBonus,
      ctx.multiTFAligned ? "true":"false",
      ctx.obRequirementMet ? "true":"false", ctx.fvgRequirementMet ? "true":"false");

   ZMQ_PublishEvent("SMC", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — AI/ML STATE PUBLISH
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishAIML() {
   bool vetoActive  = EnableMLEngine && ML_IsVetoActive();
   bool delayActive = EnableMLEngine && ML03_IsDelayActive();

   string json = StringFormat(
      "{"
        "\"pureAI\":%s,"
        "\"mlWeight\":%.3f,\"smcWeight\":%.3f,\"trendWeight\":%.3f,"
        "\"vetoThreshold\":%.2f,\"confirmThreshold\":%.2f,"
        "\"mlEnabled\":%s,\"mlVetoActive\":%s,\"mlDelayActive\":%s,"
        "\"extEnabled\":%s,\"extProvider\":\"%s\","
        "\"extWeight\":%.2f,\"extCallsToday\":%d,"
        "\"riskScale\":%.3f,\"consecWins\":%d"
      "}",
      PureAIConfluenceMode ? "true" : "false",
      g_P_MLSignalWeight, g_P_SMCSignalWeight, g_P_TrendSignalWeight,
      g_P_MLVetoThreshold, g_P_MLConfirmThreshold,
      EnableMLEngine ? "true" : "false",
      vetoActive  ? "true" : "false",
      delayActive ? "true" : "false",
      (EnableExternalAI && !g_IsTester) ? "true" : "false",
      ZMQ_EscJson(ExternalAIProvider),
      ExternalAIScoreWeight,
      ExternalAI_GetCallsToday(),
      g_RiskScale,
      g_ConsecWins);

   ZMQ_PublishEvent("AIML", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — SAFETY SYSTEMS PUBLISH
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishSafety() {
   string json = StringFormat(
      "{"
        "\"nlActive\":%s,\"fcActive\":%s,\"cbActive\":%s,"
        "\"semiAuto\":%s,\"cbTripsToday\":%d"
      "}",
      SafetySystems_IsNLActive()   ? "true":"false",
      SafetySystems_IsFCActive()   ? "true":"false",
      SafetySystems_CBActive()     ? "true":"false",
      SafetySystems_IsSemiAutoPending() ? "true":"false",
      SafetySystems_CBTripsToday());

   ZMQ_PublishEvent("SAFETY", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — HEDGE MANAGER PUBLISH
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishHedge() {
   string json = StringFormat(
      "{"
        "\"buyHedgeActive\":%s,\"sellHedgeActive\":%s,"
        "\"shadowActive\":%s,\"recoveryStep\":%d,\"lockedLoss\":%.2f"
      "}",
      HedgeManager_IsHedgeActive(DIR_BUY)  ? "true":"false",
      HedgeManager_IsHedgeActive(DIR_SELL) ? "true":"false",
      HedgeManager_IsShadowActive()        ? "true":"false",
      HedgeManager_GetRecoveryStep(),
      HedgeManager_GetLockedLoss());

   ZMQ_PublishEvent("HEDGE", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — DAILY STATS PUBLISH
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishDaily() {
   int   total  = g_TotalTodayTrades;
   int   tp     = g_TodayTPHits;
   int   sl     = g_TodaySLHits;
   double wr    = (total > 0) ? ((double)tp / total * 100.0) : 0.0;

   string json = StringFormat(
      "{"
        "\"totalTrades\":%d,\"tpHits\":%d,\"slHits\":%d,"
        "\"winRate\":%.1f,\"grossPnl\":%.2f,\"commission\":%.2f,"
        "\"consecWins\":%d,\"consecLosses\":%d"
      "}",
      total, tp, sl, wr,
      ExportEngine_PnLToday(), ExportEngine_CommToday(),
      g_ConsecWins, g_ConsecLosses);

   ZMQ_PublishEvent("DAILY", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — HEARTBEAT PUBLISH
//  Sent every timer cycle so the Python watchdog knows the EA is live.
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishHeartbeat() {
   string json = StringFormat(
      "{\"ts\":\"%s\",\"seq\":%I64u,\"pos\":%d}",
      TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS),
      g_ZMQ_MsgCount,
      g_PositionCount);
   ZMQ_PublishEvent("HEARTBEAT", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — PARAMS PUBLISH
//  Sends current effective parameter cache to the dashboard.
//════════════════════════════════════════════════════════════════════
void ZMQ_PublishParams() {
   string json = StringFormat(
      "{"
        "\"MLSignalWeight\":%.3f,\"SMCSignalWeight\":%.3f,"
        "\"TrendSignalWeight\":%.3f,\"MLVetoThreshold\":%.2f,"
        "\"MLConfirmThreshold\":%.2f,\"MagicNumber\":%d,"
        "\"LotSize\":%.2f,\"TakeProfit\":%d,\"MaxGridLevels\":%d,"
        "\"EnableSMCEngine\":%s,\"EnableMLEngine\":%s,"
        "\"PureAIConfluenceMode\":%s,\"EnableWebDashboard\":%s,"
        "\"ZMQ_PublisherPort\":%d,\"ZMQ_SubscriberPort\":%d"
      "}",
      g_P_MLSignalWeight, g_P_SMCSignalWeight, g_P_TrendSignalWeight,
      g_P_MLVetoThreshold, g_P_MLConfirmThreshold,
      MagicNumber, LotSize, TakeProfit, MaxGridLevels,
      EnableSMCEngine ? "true":"false",
      EnableMLEngine  ? "true":"false",
      PureAIConfluenceMode ? "true":"false",
      EnableWebDashboard   ? "true":"false",
      ZMQ_PublisherPort, ZMQ_SubscriberPort);

   ZMQ_PublishEvent("PARAMS", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — ZMQ_AutoLaunchDashboard
//  Uses Windows ShellExecuteW to launch the Python dashboard process.
//  Only called when WebDashboardAutoLaunch = true and !g_IsTester.
//════════════════════════════════════════════════════════════════════
void ZMQ_AutoLaunchDashboard() {
   // Construct path to main.py relative to the MQL5 Files directory
   string filesDir  = TerminalInfoString(TERMINAL_DATA_PATH);
   string scriptDir = filesDir + "\\MQL5\\Files\\sk_dashboard";
   string scriptPath = scriptDir + "\\main.py";

   Log_Add(LOG_INFO, StringFormat(
      "🌐 [ZMQ] Auto-launching dashboard: %s %s", PythonExePath, scriptPath));

   int r = ShellExecuteW(0, "open", PythonExePath, scriptPath, scriptDir, 1);
   if(r <= 32) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [ZMQ] Dashboard launch failed (ShellExecuteW returned %d). "
         "Run manually: %s \"%s\"", r, PythonExePath, scriptPath));
   } else {
      Log_Add(LOG_INFO, StringFormat(
         "🌐 [ZMQ] Dashboard process launched | URL: http://localhost:%d", WebDashboardPort));
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — LOW-LEVEL HELPERS
//════════════════════════════════════════════════════════════════════

// Send a UTF-8 encoded string via the ZMQ PUB socket.
// Returns the number of bytes sent, or -1 on error.
int ZMQ_SendStr(ulong sock, const string payload) {
   if(sock == 0) return -1;
   uchar buf[];
   int len = StringToCharArray(payload, buf, 0, StringLen(payload), CP_UTF8);
   if(len <= 0) return -1;
   // Resize to actual byte count (StringToCharArray includes null terminator)
   ArrayResize(buf, len - 1);
   int sent = zmq_send(sock, buf, (uint)(len - 1), 0);
   if(sent > 0) g_ZMQ_MsgCount++;
   return sent;
}

// Set a ZMQ socket option whose value is a 4-byte integer.
bool ZMQ_SetSockOpt_Int(ulong sock, int opt, int val) {
   uchar optBuf[4];
   optBuf[0] = (uchar)(val & 0xFF);
   optBuf[1] = (uchar)((val >> 8)  & 0xFF);
   optBuf[2] = (uchar)((val >> 16) & 0xFF);
   optBuf[3] = (uchar)((val >> 24) & 0xFF);
   return zmq_setsockopt(sock, opt, optBuf, 4) == 0;
}

// Set a ZMQ socket option whose value is an empty byte array
// (used for ZMQ_SUBSCRIBE with empty filter = receive everything).
bool ZMQ_SetSockOpt_Empty(ulong sock, int opt) {
   uchar empty[1] = {0};
   return zmq_setsockopt(sock, opt, empty, 0) == 0;
}

// Milliseconds since Unix epoch — used for interval gating.
// Uses MQL5's TimeCurrent() (second precision) + GetTickCount() mod 1000.
ulong ZMQ_MillisSinceEpoch() {
   return (ulong)TimeCurrent() * 1000UL + (ulong)(GetTickCount() % 1000);
}

// Escape a string for safe JSON embedding.
// Replaces: \ → \\  |  " → \"  |  newline → \n  |  tab → \t
string ZMQ_EscJson(const string s) {
   string r = s;
   StringReplace(r, "\\", "\\\\");
   StringReplace(r, "\"", "\\\"");
   StringReplace(r, "\n", "\\n");
   StringReplace(r, "\r", "");
   StringReplace(r, "\t", "\\t");
   return r;
}

#endif // SK_STOP_BOT_ZMQPUBLISHER_MQH
