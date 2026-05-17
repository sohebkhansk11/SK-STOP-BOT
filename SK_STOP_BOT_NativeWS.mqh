//+------------------------------------------------------------------+
//|  SK_STOP_BOT_NativeWS.mqh                                        |
//|  🌐 Layer 7B — Native MQL5 WebSocket Server (Zero Python)        |
//|  Sprint 12 | Build 20260516                                       |
//|                                                                   |
//|  REPLACES:                                                        |
//|    SK_STOP_BOT_ZMQPublisher.mqh  (ZMQ PUB/SUB bridge)           |
//|    sk_dashboard/main.py           (Python FastAPI relay server)   |
//|                                                                   |
//|  Architecture (NEW — 100% standalone):                           |
//|    MT5 EA ──▶ ws2_32.dll TCP ──▶ WebSocket ──▶ Browser          |
//|    Browser ──▶ WS text frame ──▶ MT5 EA command dispatch         |
//|                                                                   |
//|  Requirements:                                                    |
//|    • ws2_32.dll  — Windows system DLL, always present            |
//|    • MT5 "Allow DLL imports" must be enabled in EA settings      |
//|    • No Python, no ZMQ, no external process, no install          |
//|                                                                   |
//|  Port:  NWS_ServerPort input param (default 8765)                |
//|  Max simultaneous browser tab connections: 4                     |
//|  Handshake: RFC 6455 compliant                                   |
//|    SHA-1  via MQL5 CryptEncode(CRYPT_HASH_SHA1)                 |
//|    Base64 via MQL5 CryptEncode(CRYPT_BASE64)                     |
//|  Frames: text frames (UTF-8 JSON), server sends unmasked,        |
//|    client sends masked (per RFC 6455 §5.3)                       |
//|                                                                   |
//|  Failure mode: if DLL bind fails → g_NWS_Ready=false             |
//|    All calls silently no-op. EA trading is unaffected.           |
//|    Log message explains failure. AUTH-12 pattern.                |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_NATIVEWS_MQH
#define SK_STOP_BOT_NATIVEWS_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"

//════════════════════════════════════════════════════════════════════
//  WINDOWS SOCKETS 2 IMPORTS  (ws2_32.dll)
//
//  Type mapping — Windows x64 LLP64 model ↔ MQL5:
//    SOCKET  (UINT_PTR, 8 bytes on x64)  → long  (MQL5 int64)
//    int     (4 bytes)                   → int   (MQL5 int32)
//    u_long  (4 bytes, Windows DWORD)    → uint  (MQL5 uint32)
//    u_short (2 bytes)                   → ushort
//    ioctlsocket cmd (Windows `long`, 4 bytes on LLP64) → uint (4 bytes)
//════════════════════════════════════════════════════════════════════
#import "ws2_32.dll"
   int    WSAStartup   (ushort wVersionRequired, uchar  &lpWSAData[]);
   int    WSACleanup   ();
   long   socket       (int af, int type, int protocol);
   int    bind         (long s, uchar &addr[],   int namelen);
   int    listen       (long s, int backlog);
   long   accept       (long s, uchar &addr[],   int &addrlen);
   int    recv         (long s, uchar &buf[],    int len, int flags);
   int    send         (long s, uchar &buf[],    int len, int flags);
   int    closesocket  (long s);
   int    ioctlsocket  (long s, uint cmd,        uint &argp);
   int    setsockopt   (long s, int level,       int optname, uchar &optval[], int optlen);
   int    WSAGetLastError();
   ushort htons        (ushort hostshort);
#import

// shell32.dll for optional browser auto-open
#import "shell32.dll"
   int ShellExecuteW(int hwnd, string op, string file, string params, string dir, int show);
#import

//════════════════════════════════════════════════════════════════════
//  WINSOCK CONSTANTS
//════════════════════════════════════════════════════════════════════
#define NWS_AF_INET          2
#define NWS_SOCK_STREAM      1
#define NWS_IPPROTO_TCP      6
#define NWS_SOMAXCONN        128
#define NWS_SOL_SOCKET       0xFFFF
#define NWS_SO_REUSEADDR     4
#define NWS_FIONBIO          ((uint)0x8004667E)  // non-blocking mode ioctl code
#define NWS_WSAEWOULDBLOCK   10035               // WSAGetLastError() when no data (non-block recv)
#define NWS_WSAECONNRESET    10054               // WSAGetLastError() when peer forcefully closed
#define NWS_INVALID_SOCKET   (-1L)               // socket()/accept() return this on failure
#define NWS_SOCKET_ERROR     (-1)                // bind/listen/send/recv error return value

//════════════════════════════════════════════════════════════════════
//  MODULE CONSTANTS
//════════════════════════════════════════════════════════════════════
#define NWS_MAX_CLIENTS      4                   // Max simultaneous browser tab connections
#define NWS_RECV_BUF         4096                // Per-recv() local buffer (commands < 512B)
#define NWS_WS_GUID          "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"  // RFC 6455 magic GUID

// Client handshake states (stored in g_NWS_State[])
#define NWS_STATE_EMPTY      0   // Slot unused
#define NWS_STATE_TCP        1   // TCP connected, awaiting HTTP Upgrade request
#define NWS_STATE_WS         2   // WebSocket handshake complete — data channel open

//════════════════════════════════════════════════════════════════════
//  MODULE STATE  (all zero-initialized at program start)
//════════════════════════════════════════════════════════════════════
bool     g_NWS_Ready       = false;
long     g_NWS_ServerSock  = NWS_INVALID_SOCKET;
ulong    g_NWS_MsgCount    = 0;
int      g_NWS_TimerCycle  = 0;
ulong    g_NWS_LastTickMs  = 0;

// Per-client parallel arrays (index 0..NWS_MAX_CLIENTS-1)
long     g_NWS_Sock    [NWS_MAX_CLIENTS];     // Socket handle
int      g_NWS_State   [NWS_MAX_CLIENTS];     // NWS_STATE_*
datetime g_NWS_ConnTime[NWS_MAX_CLIENTS];     // Connection timestamp

//════════════════════════════════════════════════════════════════════
//  FORWARD DECLARATIONS
//════════════════════════════════════════════════════════════════════
void   NWS_Init();
void   NWS_OnTick();
void   NWS_OnTimer();
void   NWS_Deinit();
void   NWS_PublishEvent(const string msgType, const string jsonData);
void   NWS_PublishLog(const string level, const string msg);

// Internal server management
bool   NWS_CreateServer(int port);
void   NWS_AcceptNew();
void   NWS_CloseClient(int idx);
void   NWS_PollClients();
void   NWS_DispatchCommand(int clientIdx, const string raw);

// Internal framing
bool   NWS_DoHandshake(int clientIdx);
void   NWS_Broadcast(const string text);
bool   NWS_SendFrame(int clientIdx, const string text);
int    NWS_DecodeFrame(const uchar &raw[], int rawLen, string &outText);
void   NWS_SendRaw(int clientIdx, const uchar &data[], int len);

// JSON helpers
string NWS_EscJson(const string s);
string NWS_ComputeAcceptKey(const string wsKey);
void   NWS_MakeSockAddr(uchar &addr[], ushort port);
ulong  NWS_MillisSinceEpoch();

// JSON payload builders (mirrors ZMQPublisher for dashboard compatibility)
void   NWS_PublishTick();
void   NWS_PublishPositions();
void   NWS_PublishGrid();
void   NWS_PublishSMCContext();
void   NWS_PublishAIML();
void   NWS_PublishSafety();
void   NWS_PublishHedge();
void   NWS_PublishDaily();
void   NWS_PublishHeartbeat();
void   NWS_PublishParams();
void   NWS_PublishSRLevels();

//════════════════════════════════════════════════════════════════════
//  PUBLIC — NWS_Init
//  Called from OnInit() after g_IsTester guard.
//  Creates the TCP server socket, binds to NWS_ServerPort, sets
//  non-blocking mode, begins listening. On failure: g_NWS_Ready=false,
//  EA continues trading normally (dashboard just unavailable).
//════════════════════════════════════════════════════════════════════
void NWS_Init() {
   g_NWS_Ready      = false;
   g_NWS_MsgCount   = 0;
   g_NWS_TimerCycle = 0;

   // Initialise all client slots to empty
   ArrayInitialize(g_NWS_State,    NWS_STATE_EMPTY);
   ArrayInitialize(g_NWS_ConnTime, 0);
   for(int i = 0; i < NWS_MAX_CLIENTS; i++)
      g_NWS_Sock[i] = NWS_INVALID_SOCKET;

   // Initialise Winsock 2.2
   uchar wsaData[408];   // WSADATA struct is 408 bytes on x64
   ArrayInitialize(wsaData, 0);
   if(WSAStartup(0x0202, wsaData) != 0) {
      Log_Add(LOG_WARNING,
         "⚠️ [NWS] WSAStartup failed — ws2_32.dll may not be importable. "
         "Dashboard disabled. Ensure 'Allow DLL imports' is enabled in EA settings.");
      return;
   }

   // Create server socket and begin listening
   if(!NWS_CreateServer(NWS_ServerPort)) {
      WSACleanup();
      return;
   }

   g_NWS_Ready = true;

   Log_Add(LOG_INFO, StringFormat(
      "🌐 [NWS] WebSocket server ready | ws://127.0.0.1:%d | Max clients: %d",
      NWS_ServerPort, NWS_MAX_CLIENTS));

   // Optional: auto-open the dashboard HTML in the default browser
   if(WebDashboardAutoLaunch && !g_IsTester)
      NWS_AutoOpenDashboard();
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — NWS_OnTick
//  Called every tick from OnTick(). Two jobs:
//  1. Accept any new TCP connection attempts.
//  2. Poll each connected client for incoming WebSocket frames
//     (commands from the dashboard). Interval-gated for performance.
//════════════════════════════════════════════════════════════════════
void NWS_OnTick() {
   if(!g_NWS_Ready) return;

   // Accept new TCP connections (non-blocking, instant)
   NWS_AcceptNew();

   // Poll client command frames (interval-gated: every NWS_PublishIntervalMs)
   ulong nowMs = NWS_MillisSinceEpoch();
   if((nowMs - g_NWS_LastTickMs) < (ulong)NWS_PublishIntervalMs) return;
   g_NWS_LastTickMs = nowMs;

   NWS_PollClients();

   // Tick-level data broadcast (bid/ask/equity snapshot)
   if(NWS_PublishTicks)
      NWS_PublishTick();
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — NWS_OnTimer
//  Called every 500ms from OnTimer().
//  Cycles through full-state packet types using the same rotation
//  schedule as the old ZMQPublisher so the dashboard JSON format
//  remains identical.
//════════════════════════════════════════════════════════════════════
void NWS_OnTimer() {
   if(!g_NWS_Ready) return;

   g_NWS_TimerCycle++;

   // ── Every cycle (500ms): heartbeat + positions + accept poll ────
   NWS_AcceptNew();
   NWS_PollClients();
   NWS_PublishHeartbeat();
   NWS_PublishPositions();

   // ── Every 2nd cycle (1s): grid sessions ─────────────────────────
   if(NWS_StreamGrid && (g_NWS_TimerCycle % 2 == 0))
      NWS_PublishGrid();

   // ── Every 4th cycle (2s): SMC context ───────────────────────────
   if(NWS_PublishSMC && (g_NWS_TimerCycle % 4 == 0))
      NWS_PublishSMCContext();

   // ── Every 4th cycle offset by 2 (2s, staggered): AI/ML ─────────
   if(NWS_PublishAI && (g_NWS_TimerCycle % 4 == 2))
      NWS_PublishAIML();

   // ── Every 6th cycle (3s): safety systems + hedge manager ────────
   if(g_NWS_TimerCycle % 6 == 0) {
      NWS_PublishSafety();
      NWS_PublishHedge();
   }

   // ── Every 8th cycle (4s): S/R level registry ────────────────────
   if(g_NWS_TimerCycle % 8 == 0)
      NWS_PublishSRLevels();

   // ── Every 10th cycle (5s): daily stats + params ─────────────────
   if(g_NWS_TimerCycle % 10 == 0) {
      NWS_PublishDaily();
      NWS_PublishParams();
   }

   // Prevent ulong overflow at extreme uptimes (>83 hours at 500ms cycle)
   if(g_NWS_TimerCycle >= 10000) g_NWS_TimerCycle = 0;
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — NWS_Deinit
//  Called from OnDeinit(). Closes all client sockets, closes the
//  server socket, calls WSACleanup. Safe to call even if NWS_Init
//  never succeeded (all checks are guarded).
//════════════════════════════════════════════════════════════════════
void NWS_Deinit() {
   // Close all connected clients first
   for(int i = 0; i < NWS_MAX_CLIENTS; i++) {
      if(g_NWS_State[i] != NWS_STATE_EMPTY && g_NWS_Sock[i] != NWS_INVALID_SOCKET) {
         // Send WebSocket close frame (opcode 0x08) if in WS state
         if(g_NWS_State[i] == NWS_STATE_WS) {
            uchar closeFrame[2] = {0x88, 0x00};  // FIN=1, opcode=8, len=0
            send(g_NWS_Sock[i], closeFrame, 2, 0);
         }
         closesocket(g_NWS_Sock[i]);
         g_NWS_Sock[i]  = NWS_INVALID_SOCKET;
         g_NWS_State[i] = NWS_STATE_EMPTY;
      }
   }

   // Close server socket
   if(g_NWS_ServerSock != NWS_INVALID_SOCKET) {
      closesocket(g_NWS_ServerSock);
      g_NWS_ServerSock = NWS_INVALID_SOCKET;
   }

   // Cleanup Winsock
   WSACleanup();
   g_NWS_Ready = false;

   Log_Add(LOG_INFO, StringFormat(
      "🌐 [NWS] Server shut down | Total frames sent: %I64u", g_NWS_MsgCount));
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — NWS_PublishEvent
//  Generic broadcast: wraps jsonData in {"type":T,"data":D} envelope.
//  Called by any module: NWS_PublishEvent("SIGNAL", "{...}");
//════════════════════════════════════════════════════════════════════
void NWS_PublishEvent(const string msgType, const string jsonData) {
   if(!g_NWS_Ready) return;
   string envelope = StringFormat("{\"type\":\"%s\",\"data\":%s}", msgType, jsonData);
   NWS_Broadcast(envelope);
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC — NWS_PublishLog
//  Mirrors an EA log entry to the dashboard live log tab.
//  Called from Log_Add() when NWS_StreamLog input is true.
//════════════════════════════════════════════════════════════════════
void NWS_PublishLog(const string level, const string msg) {
   if(!g_NWS_Ready || !NWS_StreamLog) return;
   string ts   = TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS);
   string json = StringFormat(
      "{\"level\":\"%s\",\"message\":\"%s\",\"ts\":\"%s\"}",
      level, NWS_EscJson(msg), ts);
   NWS_PublishEvent("LOG", json);
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — NWS_CreateServer
//  Creates TCP server socket, sets SO_REUSEADDR, binds to port,
//  sets the socket to non-blocking mode, calls listen().
//════════════════════════════════════════════════════════════════════
bool NWS_CreateServer(int port) {
   // Create TCP socket
   g_NWS_ServerSock = socket(NWS_AF_INET, NWS_SOCK_STREAM, NWS_IPPROTO_TCP);
   if(g_NWS_ServerSock == NWS_INVALID_SOCKET) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [NWS] socket() failed — WSA error: %d", WSAGetLastError()));
      return false;
   }

   // SO_REUSEADDR: allow quick restart if port was in TIME_WAIT state
   uchar reuse[4] = {1, 0, 0, 0};
   setsockopt(g_NWS_ServerSock, NWS_SOL_SOCKET, NWS_SO_REUSEADDR, reuse, 4);

   // Build sockaddr_in: AF_INET, port in network byte order, INADDR_ANY (0.0.0.0)
   uchar addr[16];
   NWS_MakeSockAddr(addr, (ushort)port);

   // Bind socket to port
   if(bind(g_NWS_ServerSock, addr, 16) != 0) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [NWS] bind() failed on port %d — WSA error: %d. "
         "Port may already be in use. Try a different NWS_ServerPort value.",
         port, WSAGetLastError()));
      closesocket(g_NWS_ServerSock);
      g_NWS_ServerSock = NWS_INVALID_SOCKET;
      return false;
   }

   // Set non-blocking mode on the server socket
   uint argp = 1;
   ioctlsocket(g_NWS_ServerSock, NWS_FIONBIO, argp);

   // Begin listening (backlog = 4 pending connections)
   if(listen(g_NWS_ServerSock, 4) != 0) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [NWS] listen() failed — WSA error: %d", WSAGetLastError()));
      closesocket(g_NWS_ServerSock);
      g_NWS_ServerSock = NWS_INVALID_SOCKET;
      return false;
   }

   Log_Add(LOG_INFO, StringFormat(
      "🌐 [NWS] Server socket listening on port %d", port));
   return true;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — NWS_AcceptNew
//  Non-blocking accept() loop. Accepts new TCP connections and
//  stores them in the first available EMPTY client slot.
//  Performs the WebSocket HTTP upgrade handshake immediately
//  (synchronous — safe on localhost, handshake is < 1ms).
//════════════════════════════════════════════════════════════════════
void NWS_AcceptNew() {
   if(g_NWS_ServerSock == NWS_INVALID_SOCKET) return;

   // Accept up to 4 new connections per call to avoid blocking
   for(int attempt = 0; attempt < 4; attempt++) {
      uchar clientAddr[16];
      int   addrLen = 16;
      long  newSock = accept(g_NWS_ServerSock, clientAddr, addrLen);
      if(newSock == NWS_INVALID_SOCKET) break;  // No more pending connections

      // Find a free client slot
      int freeSlot = -1;
      for(int i = 0; i < NWS_MAX_CLIENTS; i++) {
         if(g_NWS_State[i] == NWS_STATE_EMPTY) { freeSlot = i; break; }
      }
      if(freeSlot < 0) {
         // No free slot — reject connection
         Log_Add(LOG_WARNING,
            "⚠️ [NWS] Max clients reached — new connection rejected");
         closesocket(newSock);
         continue;
      }

      // Set client socket to non-blocking mode
      uint argp = 1;
      ioctlsocket(newSock, NWS_FIONBIO, argp);

      g_NWS_Sock    [freeSlot] = newSock;
      g_NWS_State   [freeSlot] = NWS_STATE_TCP;
      g_NWS_ConnTime[freeSlot] = TimeCurrent();

      Log_Add(LOG_INFO, StringFormat(
         "🌐 [NWS] TCP connection accepted → slot %d", freeSlot));

      // Perform WebSocket HTTP upgrade handshake
      if(!NWS_DoHandshake(freeSlot)) {
         Log_Add(LOG_WARNING, StringFormat(
            "⚠️ [NWS] Handshake failed on slot %d — closing", freeSlot));
         NWS_CloseClient(freeSlot);
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — NWS_DoHandshake
//  Reads the HTTP GET upgrade request, extracts Sec-WebSocket-Key,
//  computes the RFC 6455 accept key (SHA-1 + Base64), sends 101.
//  Returns true if handshake succeeded and client is now in WS state.
//════════════════════════════════════════════════════════════════════
bool NWS_DoHandshake(int idx) {
   long sock = g_NWS_Sock[idx];

   // Give the client 100ms to send its HTTP request (localhost is instant)
   // Try recv up to 5 times with small pause between (non-blocking socket)
   uchar  httpBuf[2048];
   int    totalRecv = 0;

   for(int retry = 0; retry < 5 && totalRecv == 0; retry++) {
      ArrayInitialize(httpBuf, 0);
      totalRecv = recv(sock, httpBuf, 2047, 0);
      if(totalRecv <= 0 && WSAGetLastError() == NWS_WSAEWOULDBLOCK) {
         Sleep(20);  // 20ms wait — safe on localhost
         totalRecv = 0;
      }
   }

   if(totalRecv <= 0) return false;

   // Convert to string for parsing
   string httpReq = CharArrayToString(httpBuf, 0, totalRecv, CP_ACP);

   // Verify it is a WebSocket upgrade request
   if(StringFind(httpReq, "Upgrade: websocket") < 0 &&
      StringFind(httpReq, "Upgrade: WebSocket") < 0) {
      // Might be a plain HTTP request for the dashboard page — serve it
      NWS_ServeHTTP(idx, httpReq);
      return false;  // Not a WS connection — slot will be freed after response
   }

   // Extract Sec-WebSocket-Key
   string wsKey = "";
   int    keyPos = StringFind(httpReq, "Sec-WebSocket-Key:");
   if(keyPos < 0) keyPos = StringFind(httpReq, "Sec-Websocket-Key:");
   if(keyPos >= 0) {
      int start = keyPos + 18;  // skip "Sec-WebSocket-Key:"
      // Skip whitespace
      while(start < StringLen(httpReq) && StringGetCharacter(httpReq, start) == ' ')
         start++;
      int end = start;
      while(end < StringLen(httpReq) &&
            StringGetCharacter(httpReq, end) != '\r' &&
            StringGetCharacter(httpReq, end) != '\n')
         end++;
      wsKey = StringSubstr(httpReq, start, end - start);
      // Trim any trailing whitespace
      StringTrimRight(wsKey);
   }

   if(StringLen(wsKey) == 0) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [NWS] Slot %d: Sec-WebSocket-Key not found in upgrade request", idx));
      return false;
   }

   // Compute accept key: SHA-1(key + GUID) → Base64
   string acceptKey = NWS_ComputeAcceptKey(wsKey);

   // Build HTTP 101 Switching Protocols response
   string response = "HTTP/1.1 101 Switching Protocols\r\n"
                     "Upgrade: websocket\r\n"
                     "Connection: Upgrade\r\n"
                     "Sec-WebSocket-Accept: " + acceptKey + "\r\n"
                     "\r\n";

   // Send response as raw bytes (no WS framing)
   uchar respBuf[];
   int   respLen = StringToCharArray(response, respBuf, 0, StringLen(response), CP_ACP);
   ArrayResize(respBuf, respLen - 1);   // Remove null terminator
   send(sock, respBuf, ArraySize(respBuf), 0);

   // Upgrade slot to WebSocket state
   g_NWS_State[idx] = NWS_STATE_WS;

   Log_Add(LOG_INFO, StringFormat(
      "🌐 [NWS] WebSocket handshake complete on slot %d | key: %s",
      idx, wsKey));

   // Send initial state snapshot to the newly connected client
   NWS_PublishParams();
   NWS_PublishHeartbeat();

   return true;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — NWS_ServeHTTP
//  Serves the dashboard HTML file for plain HTTP GET requests.
//  The browser can navigate to http://127.0.0.1:NWS_ServerPort/
//  and receive the dashboard HTML directly from the EA.
//  After sending, the connection is closed (HTTP/1.0 style).
//════════════════════════════════════════════════════════════════════
void NWS_ServeHTTP(int idx, const string req) {
   long sock = g_NWS_Sock[idx];

   // Only serve GET / requests
   if(StringFind(req, "GET /") < 0) {
      // 404
      string r404 = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
      uchar  b404[];
      int    n404 = StringToCharArray(r404, b404, 0, StringLen(r404), CP_ACP);
      ArrayResize(b404, n404 - 1);
      send(sock, b404, ArraySize(b404), 0);
      closesocket(sock);
      g_NWS_Sock[idx]  = NWS_INVALID_SOCKET;
      g_NWS_State[idx] = NWS_STATE_EMPTY;
      return;
   }

   // Locate the dashboard HTML file in MQL5/Files/sk_dashboard/
   string dataPath  = TerminalInfoString(TERMINAL_DATA_PATH);
   string htmlPath  = dataPath + "\\MQL5\\Files\\sk_dashboard\\index.html";
   int    fileHandle = FileOpen("sk_dashboard\\index.html",
                                FILE_READ|FILE_TXT|FILE_ANSI, ',', CP_ACP);
   if(fileHandle == INVALID_HANDLE) {
      // Dashboard HTML not found — serve a minimal redirect page
      string body = "<!DOCTYPE html><html><head>"
                    "<meta http-equiv='refresh' content='0;url=file://" + htmlPath + "'>"
                    "</head><body>"
                    "<p>Dashboard HTML not found in MQL5/Files/sk_dashboard/index.html</p>"
                    "<p>Copy the sk_dashboard folder to: " + dataPath + "\\MQL5\\Files\\</p>"
                    "</body></html>";
      string hdr = StringFormat(
         "HTTP/1.1 200 OK\r\nContent-Type: text/html\r\n"
         "Content-Length: %d\r\nConnection: close\r\n\r\n", StringLen(body));
      uchar hdrBuf[], bodyBuf[];
      int hn = StringToCharArray(hdr,  hdrBuf,  0, StringLen(hdr),  CP_ACP);
      int bn = StringToCharArray(body, bodyBuf, 0, StringLen(body), CP_ACP);
      ArrayResize(hdrBuf,  hn - 1);
      ArrayResize(bodyBuf, bn - 1);
      send(sock, hdrBuf,  ArraySize(hdrBuf),  0);
      send(sock, bodyBuf, ArraySize(bodyBuf), 0);
   } else {
      // Read entire HTML file and serve it
      string html    = "";
      while(!FileIsEnding(fileHandle))
         html += FileReadString(fileHandle) + "\n";
      FileClose(fileHandle);

      string hdr = StringFormat(
         "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\n"
         "Content-Length: %d\r\nConnection: close\r\n\r\n", StringLen(html));
      uchar hdrBuf[], bodyBuf[];
      int hn = StringToCharArray(hdr,  hdrBuf,  0, StringLen(hdr),  CP_ACP);
      int bn = StringToCharArray(html, bodyBuf, 0, StringLen(html), CP_ACP);
      ArrayResize(hdrBuf,  hn - 1);
      ArrayResize(bodyBuf, bn - 1);
      send(sock, hdrBuf,  ArraySize(hdrBuf),  0);
      send(sock, bodyBuf, ArraySize(bodyBuf), 0);
   }

   // Close connection after serving HTTP response
   closesocket(sock);
   g_NWS_Sock[idx]  = NWS_INVALID_SOCKET;
   g_NWS_State[idx] = NWS_STATE_EMPTY;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — NWS_CloseClient
//  Sends a WebSocket close frame if in WS state, then closes
//  the socket and returns the slot to EMPTY.
//════════════════════════════════════════════════════════════════════
void NWS_CloseClient(int idx) {
   if(g_NWS_State[idx] == NWS_STATE_EMPTY) return;
   if(g_NWS_Sock[idx] != NWS_INVALID_SOCKET) {
      if(g_NWS_State[idx] == NWS_STATE_WS) {
         uchar closeFrame[2] = {0x88, 0x00};  // FIN=1, opcode=8 (close), len=0
         send(g_NWS_Sock[idx], closeFrame, 2, 0);
      }
      closesocket(g_NWS_Sock[idx]);
      g_NWS_Sock[idx] = NWS_INVALID_SOCKET;
   }
   g_NWS_State[idx]    = NWS_STATE_EMPTY;
   g_NWS_ConnTime[idx] = 0;
   Log_Add(LOG_INFO, StringFormat("🌐 [NWS] Client slot %d closed", idx));
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — NWS_PollClients
//  Non-blocking recv() on all WS-state clients.
//  Decodes incoming WebSocket frames and dispatches command text.
//  Detects disconnected clients via WSAECONNRESET error.
//════════════════════════════════════════════════════════════════════
void NWS_PollClients() {
   for(int i = 0; i < NWS_MAX_CLIENTS; i++) {
      if(g_NWS_State[i] != NWS_STATE_WS) continue;

      uchar buf[NWS_RECV_BUF];
      ArrayInitialize(buf, 0);
      int n = recv(g_NWS_Sock[i], buf, NWS_RECV_BUF, 0);

      if(n == 0) {
         // Graceful disconnect
         Log_Add(LOG_INFO, StringFormat("🌐 [NWS] Slot %d graceful disconnect", i));
         NWS_CloseClient(i);
         continue;
      }
      if(n < 0) {
         int wsaErr = WSAGetLastError();
         if(wsaErr == NWS_WSAEWOULDBLOCK) continue;  // No data — normal for non-blocking
         // Real error (connection reset etc.)
         Log_Add(LOG_INFO, StringFormat(
            "🌐 [NWS] Slot %d recv error %d — closing", i, wsaErr));
         NWS_CloseClient(i);
         continue;
      }

      // Decode the WebSocket frame
      string cmdText = "";
      int    opcode  = NWS_DecodeFrame(buf, n, cmdText);

      if(opcode == 0x01 && StringLen(cmdText) > 0) {
         // Text frame — dispatch command
         NWS_DispatchCommand(i, cmdText);
      }
      else if(opcode == 0x09) {
         // Ping — reply with pong (same payload)
         // Build pong frame: FIN=1, opcode=0x0A, unmasked, len=0
         uchar pong[2] = {0x8A, 0x00};
         send(g_NWS_Sock[i], pong, 2, 0);
      }
      else if(opcode == 0x08) {
         // Close frame — acknowledge and close
         Log_Add(LOG_INFO, StringFormat("🌐 [NWS] Slot %d sent close frame", i));
         NWS_CloseClient(i);
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — NWS_DecodeFrame
//  Decodes a masked WebSocket frame received from a browser client.
//  RFC 6455 §5.2: frames from client are ALWAYS masked.
//  Returns the opcode (1=text, 8=close, 9=ping, -1=error).
//  outText is populated only for text frames (opcode 1).
//════════════════════════════════════════════════════════════════════
int NWS_DecodeFrame(const uchar &raw[], int rawLen, string &outText) {
   outText = "";
   if(rawLen < 2) return -1;

   int  opcode   = raw[0] & 0x0F;   // Lower 4 bits of byte 0
   bool masked   = ((raw[1] & 0x80) != 0);
   int  payLen7  = raw[1] & 0x7F;   // Lower 7 bits of byte 1

   int headerLen = 2;
   int payloadLen = 0;

   if(payLen7 <= 125) {
      payloadLen = payLen7;
   }
   else if(payLen7 == 126) {
      if(rawLen < 4) return -1;
      // Next 2 bytes are payload length in big-endian
      payloadLen = ((int)raw[2] << 8) | (int)raw[3];
      headerLen  = 4;
   }
   else {
      // payLen7 == 127: 8-byte length (we only support up to INT_MAX)
      if(rawLen < 10) return -1;
      payloadLen = (int)(((ulong)raw[2] << 56) | ((ulong)raw[3] << 48) |
                         ((ulong)raw[4] << 40) | ((ulong)raw[5] << 32) |
                         ((ulong)raw[6] << 24) | ((ulong)raw[7] << 16) |
                         ((ulong)raw[8] <<  8) | (ulong)raw[9]);
      headerLen  = 10;
   }

   // Mask key (4 bytes, present only if masked bit set)
   uchar maskKey[4] = {0, 0, 0, 0};
   if(masked) {
      if(rawLen < headerLen + 4) return -1;
      maskKey[0] = raw[headerLen];
      maskKey[1] = raw[headerLen + 1];
      maskKey[2] = raw[headerLen + 2];
      maskKey[3] = raw[headerLen + 3];
      headerLen += 4;
   }

   if(rawLen < headerLen + payloadLen) return -1;
   if(payloadLen <= 0) return opcode;

   // Unmask payload (XOR each byte with mask[i % 4])
   uchar payload[];
   ArrayResize(payload, payloadLen);
   for(int i = 0; i < payloadLen; i++) {
      if(masked)
         payload[i] = raw[headerLen + i] ^ maskKey[i % 4];
      else
         payload[i] = raw[headerLen + i];
   }

   // Convert to string for text frames
   if(opcode == 0x01)
      outText = CharArrayToString(payload, 0, payloadLen, CP_UTF8);

   return opcode;
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — NWS_Broadcast
//  Sends a UTF-8 text WebSocket frame to ALL clients in WS state.
//  Server→client frames are UNMASKED (per RFC 6455 §5.1).
//════════════════════════════════════════════════════════════════════
void NWS_Broadcast(const string text) {
   if(!g_NWS_Ready) return;

   // Convert text to UTF-8 byte array
   uchar payload[];
   int   payLen = StringToCharArray(text, payload, 0, StringLen(text), CP_UTF8);
   if(payLen <= 0) return;
   ArrayResize(payload, payLen - 1);   // Remove null terminator from StringToCharArray
   payLen = ArraySize(payload);

   // Build WebSocket text frame (FIN=1, opcode=1=text, unmasked)
   uchar frame[];
   int   frameLen = 0;

   if(payLen <= 125) {
      ArrayResize(frame, 2 + payLen);
      frame[0] = 0x81;            // FIN=1, opcode=1 (text)
      frame[1] = (uchar)payLen;   // MASK=0, 7-bit length
      frameLen = 2;
   }
   else if(payLen <= 65535) {
      ArrayResize(frame, 4 + payLen);
      frame[0] = 0x81;
      frame[1] = 126;                         // MASK=0, extended 16-bit length indicator
      frame[2] = (uchar)(payLen >> 8);        // Big-endian length MSB
      frame[3] = (uchar)(payLen & 0xFF);      // Big-endian length LSB
      frameLen = 4;
   }
   else {
      // 64-bit length (> 65535 bytes — very large JSON, unlikely but handled)
      ArrayResize(frame, 10 + payLen);
      frame[0] = 0x81;
      frame[1] = 127;
      for(int b = 0; b < 8; b++)
         frame[2 + b] = (uchar)((payLen >> ((7 - b) * 8)) & 0xFF);
      frameLen = 10;
   }

   // Copy payload into frame
   ArrayCopy(frame, payload, frameLen, 0, payLen);
   frameLen += payLen;

   // Send to all WS-ready clients
   int sentCount = 0;
   for(int i = 0; i < NWS_MAX_CLIENTS; i++) {
      if(g_NWS_State[i] != NWS_STATE_WS) continue;
      int result = send(g_NWS_Sock[i], frame, frameLen, 0);
      if(result <= 0) {
         int wsaErr = WSAGetLastError();
         if(wsaErr != NWS_WSAEWOULDBLOCK) {
            Log_Add(LOG_INFO, StringFormat(
               "🌐 [NWS] Slot %d send error %d — closing", i, wsaErr));
            NWS_CloseClient(i);
         }
      }
      else {
         sentCount++;
         g_NWS_MsgCount++;
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — NWS_DispatchCommand
//  Parses the JSON command text frame from a browser client and
//  executes the corresponding EA action.
//  Supports ALL commands from ZMQPublisher plus new dashboard actions.
//════════════════════════════════════════════════════════════════════
void NWS_DispatchCommand(int clientIdx, const string raw) {
   if(StringLen(raw) < 5) return;
   Log_Add(LOG_INFO, StringFormat("🌐 [NWS] CMD from slot %d: %s", clientIdx, raw));

   // Helper: extract quoted string field value by key name
   // e.g. NWS_ExtractStr(raw, "\"action\"") returns the string value after "action":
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
      Log_Add(LOG_WARNING, "⚠️ [NWS] CMD missing 'action' field");
      return;
   }

   // ── Core Trading Actions ────────────────────────────────────────
   if(action == "CLOSE_ALL") {
      ExitEngine_ForceCloseAll("DASHBOARD_REMOTE");
      Log_Add(LOG_WARNING, "🌐 [NWS] CLOSE_ALL executed by dashboard");
   }
   else if(action == "PAUSE_ENTRIES") {
      bool pause = (StringFind(raw, "\"pause\":true") >= 0);
      g_DailyLimitHit = pause;
      Log_Add(LOG_INFO, StringFormat("🌐 [NWS] PAUSE_ENTRIES: %s",
         pause ? "PAUSED" : "RESUMED"));
   }
   else if(action == "EMERGENCY_STOP") {
      g_EmergencyMode = true;
      Log_Add(LOG_CRITICAL, "🌐 [NWS] EMERGENCY_STOP triggered by dashboard");
   }
   else if(action == "RESUME_TRADING") {
      g_EmergencyMode    = false;
      g_DailyLimitHit    = false;
      g_LossStreakPaused = false;
      Log_Add(LOG_WARNING, "🌐 [NWS] RESUME_TRADING: all trading gates cleared");
   }

   // ── Parameter Updates ───────────────────────────────────────────
   else if(action == "SET_PARAM") {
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
         if     (pName == "MLSignalWeight")      { g_P_MLSignalWeight    = StringToDouble(pValue); Params_InitEffective_AIExt(); }
         else if(pName == "SMCSignalWeight")     { g_P_SMCSignalWeight   = StringToDouble(pValue); Params_InitEffective_AIExt(); }
         else if(pName == "TrendSignalWeight")   { g_P_TrendSignalWeight = StringToDouble(pValue); Params_InitEffective_AIExt(); }
         else if(pName == "MLVetoThreshold")     { g_P_MLVetoThreshold   = StringToDouble(pValue); }
         else if(pName == "MLConfirmThreshold")  { g_P_MLConfirmThreshold = StringToDouble(pValue); }
         else Log_Add(LOG_WARNING, StringFormat(
            "⚠️ [NWS] SET_PARAM: '%s' is not a runtime-settable parameter", pName));
         Log_Add(LOG_INFO, StringFormat("🌐 [NWS] SET_PARAM: %s = %s", pName, pValue));
         NWS_PublishParams();   // Echo updated params back to dashboard
      }
   }

   // ── Semi-Auto Approval ──────────────────────────────────────────
   else if(action == "SEMI_AUTO_APPROVE") {
      string sugId = "";
      int idPos = StringFind(raw, "\"suggestion_id\"");
      if(idPos >= 0) {
         int q1 = StringFind(raw, "\"", idPos + 16);
         if(q1 >= 0) { int q2 = StringFind(raw, "\"", q1+1); if(q2>q1) sugId = StringSubstr(raw, q1+1, q2-q1-1); }
      }
      if(StringLen(sugId) > 0) SafetySystems_ApproveSemiAuto(sugId);
   }
   else if(action == "SEMI_AUTO_REJECT") {
      string sugId = "";
      int idPos = StringFind(raw, "\"suggestion_id\"");
      if(idPos >= 0) {
         int q1 = StringFind(raw, "\"", idPos + 16);
         if(q1 >= 0) { int q2 = StringFind(raw, "\"", q1+1); if(q2>q1) sugId = StringSubstr(raw, q1+1, q2-q1-1); }
      }
      if(StringLen(sugId) > 0) SafetySystems_RejectSemiAuto(sugId);
   }

   // ── Analysis Triggers ───────────────────────────────────────────
   else if(action == "SMC_PRINT_SUMMARY") {
      if(EnableSMCEngine) {
         SMCEngine_PrintSummary();
         // Broadcast fresh SMC context after print
         NWS_PublishSMCContext();
      }
   }
   else if(action == "REFRESH_LEVELS") {
      LevelDetector_ForceRefresh();
      NWS_PublishSRLevels();   // Broadcast fresh levels to dashboard
      Log_Add(LOG_INFO, "🌐 [NWS] REFRESH_LEVELS: LevelDetector force refresh");
   }
   else if(action == "MANUAL_ANALYSIS") {
      // Manual Analysis Trigger: run full signal analysis cycle on demand
      // This triggers the AI/ML pipeline without waiting for the next tick
      Log_Add(LOG_INFO, "🌐 [NWS] MANUAL_ANALYSIS: triggering on-demand analysis");
      if(EnableMLEngine) {
         // ML analysis runs automatically on next tick call — set flag to force
         g_ForceMLAnalysis = true;
      }
      LevelDetector_ForceRefresh();
      NWS_PublishSRLevels();
      NWS_PublishAIML();
   }
   else if(action == "DAILY_RESET") {
      g_LastDailyReset = 0;
      Log_Add(LOG_INFO, "🌐 [NWS] DAILY_RESET: scheduled for next tick");
   }
   else if(action == "GET_STATE") {
      // Immediate full state push to requesting client
      NWS_PublishTick();
      NWS_PublishGrid();
      NWS_PublishPositions();
      NWS_PublishSMCContext();
      NWS_PublishAIML();
      NWS_PublishSafety();
      NWS_PublishHedge();
      NWS_PublishDaily();
      NWS_PublishParams();
      NWS_PublishSRLevels();
   }
   else {
      Log_Add(LOG_WARNING, StringFormat("⚠️ [NWS] Unknown action: '%s'", action));
   }
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — JSON PAYLOAD BUILDERS
//  Exact same JSON structure as ZMQPublisher for backward compat.
//  Only difference: NWS_PublishEvent() instead of ZMQ_PublishEvent()
//════════════════════════════════════════════════════════════════════

void NWS_PublishTick() {
   double bid       = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask       = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double balance   = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity    = AccountInfoDouble(ACCOUNT_EQUITY);
   double freeMgn   = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   double floatPnL  = equity - balance;
   double ddPct     = (balance > 0) ? MathAbs(MathMin(0.0, floatPnL)) / balance * 100.0 : 0.0;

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
      balance, equity, freeMgn,
      floatPnL, ddPct,
      g_PositionCount, g_CurrentATR,
      EnumToString(g_State), EnumToString(g_Regime),
      MagicNumber, _Symbol, EnumToString(Period()),
      g_NewsBlockActive     ? "true":"false",
      g_SpreadBlocked       ? "true":"false",
      g_DailyLimitHit       ? "true":"false",
      g_LossStreakPaused    ? "true":"false",
      g_EmergencyMode       ? "true":"false");

   NWS_PublishEvent("TICK", json);
}

//────────────────────────────────────────────────────────────────────
void NWS_PublishPositions() {
   double curBid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double curAsk = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   string posArr = "[";
   for(int i = 0; i < g_PositionCount; i++) {
      if(i > 0) posArr += ",";
      bool   isBuy   = (g_Positions[i].direction == DIR_BUY);
      double curPx   = isBuy ? curBid : curAsk;
      posArr += StringFormat(
         "{\"ticket\":%I64d,\"type\":\"%s\",\"lots\":%.2f,"
          "\"entry\":%.5f,\"currentPrice\":%.5f,"
          "\"profit\":%.2f,\"sl\":%.5f,\"tp\":%.5f,"
          "\"gridLevel\":%d,\"openTime\":\"%s\"}",
         g_Positions[i].ticket,
         isBuy ? "BUY" : "SELL",
         g_Positions[i].lotSize,
         g_Positions[i].entryPrice, curPx,
         g_Positions[i].floatingPL,
         g_Positions[i].stopLoss, g_Positions[i].takeProfit,
         g_Positions[i].gridLevel,
         TimeToString(g_Positions[i].openTime, TIME_DATE|TIME_MINUTES));
   }
   posArr += "]";
   NWS_PublishEvent("POSITIONS", StringFormat("{\"positions\":%s}", posArr));
}

//────────────────────────────────────────────────────────────────────
void NWS_PublishGrid() {
   string buyJson = StringFormat(
      "{\"activeCount\":%d,\"entryPriceL1\":%.5f,\"avgEntryPrice\":%.5f,"
       "\"totalLots\":%.2f,\"floatingPnl\":%.2f,\"hedgeActive\":%s}",
      g_BuySession.activeCount,
      g_BuySession.entryPrice_L1,
      g_BuySession.avgEntryPrice,
      g_BuySession.totalLots,
      g_BuySession.totalFloatingPL,
      g_BuySession.hedgeActive ? "true":"false");
   NWS_PublishEvent("GRID_BUY", buyJson);

   string sellJson = StringFormat(
      "{\"activeCount\":%d,\"entryPriceL1\":%.5f,\"avgEntryPrice\":%.5f,"
       "\"totalLots\":%.2f,\"floatingPnl\":%.2f,\"hedgeActive\":%s}",
      g_SellSession.activeCount,
      g_SellSession.entryPrice_L1,
      g_SellSession.avgEntryPrice,
      g_SellSession.totalLots,
      g_SellSession.totalFloatingPL,
      g_SellSession.hedgeActive ? "true":"false");
   NWS_PublishEvent("GRID_SELL", sellJson);
}

//────────────────────────────────────────────────────────────────────
void NWS_PublishSMCContext() {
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
      ctx.inBullOBZone  ? "true":"false",
      ctx.inBearOBZone  ? "true":"false",
      ctx.activeBullOBCount, ctx.activeBearOBCount,
      ctx.nearestBullOBHigh, ctx.nearestBullOBLow,
      ctx.nearestBearOBHigh, ctx.nearestBearOBLow,
      ctx.bullFVGPresent? "true":"false",
      ctx.bearFVGPresent? "true":"false",
      ctx.inBullFVG     ? "true":"false",
      ctx.inBearFVG     ? "true":"false",
      ctx.activeBullFVGCount, ctx.activeBearFVGCount,
      ctx.recentBullBOS ? "true":"false",
      ctx.recentBearBOS ? "true":"false",
      ctx.lastBOSLevel,
      ctx.recentBullCHoCH ? "true":"false",
      ctx.recentBearCHoCH ? "true":"false",
      ctx.lastCHoCHLevel, ctx.lastCHoCHDisplacementPips,
      ctx.sweepDetected ? "true":"false",
      ctx.bullSweep     ? "true":"false",
      ctx.bearSweep     ? "true":"false",
      ctx.bullConfluenceBonus, ctx.bearConfluenceBonus,
      ctx.multiTFAligned    ? "true":"false",
      ctx.obRequirementMet  ? "true":"false",
      ctx.fvgRequirementMet ? "true":"false");

   NWS_PublishEvent("SMC", json);
}

//────────────────────────────────────────────────────────────────────
void NWS_PublishAIML() {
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
      PureAIConfluenceMode ? "true":"false",
      g_P_MLSignalWeight, g_P_SMCSignalWeight, g_P_TrendSignalWeight,
      g_P_MLVetoThreshold, g_P_MLConfirmThreshold,
      EnableMLEngine        ? "true":"false",
      vetoActive            ? "true":"false",
      delayActive           ? "true":"false",
      (EnableExternalAI && !g_IsTester) ? "true":"false",
      NWS_EscJson(ExternalAIProvider),
      ExternalAIScoreWeight,
      ExternalAI_GetCallsToday(),
      g_RiskScale,
      g_ConsecWins);

   NWS_PublishEvent("AIML", json);
}

//────────────────────────────────────────────────────────────────────
void NWS_PublishSafety() {
   string json = StringFormat(
      "{"
        "\"nlActive\":%s,\"fcActive\":%s,\"cbActive\":%s,"
        "\"semiAuto\":%s,\"cbTripsToday\":%d"
      "}",
      SafetySystems_IsNLActive()        ? "true":"false",
      SafetySystems_IsFCActive()        ? "true":"false",
      SafetySystems_CBActive()          ? "true":"false",
      SafetySystems_IsSemiAutoPending() ? "true":"false",
      SafetySystems_CBTripsToday());

   NWS_PublishEvent("SAFETY", json);
}

//────────────────────────────────────────────────────────────────────
void NWS_PublishHedge() {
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

   NWS_PublishEvent("HEDGE", json);
}

//────────────────────────────────────────────────────────────────────
void NWS_PublishDaily() {
   int    total = g_TotalTodayTrades;
   double wr    = (total > 0) ? ((double)g_TodayTPHits / total * 100.0) : 0.0;

   string json = StringFormat(
      "{"
        "\"totalTrades\":%d,\"tpHits\":%d,\"slHits\":%d,"
        "\"winRate\":%.1f,\"grossPnl\":%.2f,\"commission\":%.2f,"
        "\"consecWins\":%d,\"consecLosses\":%d"
      "}",
      total, g_TodayTPHits, g_TodaySLHits, wr,
      ExportEngine_PnLToday(), ExportEngine_CommToday(),
      g_ConsecWins, g_ConsecLosses);

   NWS_PublishEvent("DAILY", json);
}

//────────────────────────────────────────────────────────────────────
void NWS_PublishHeartbeat() {
   string json = StringFormat(
      "{\"ts\":\"%s\",\"seq\":%I64u,\"pos\":%d,\"serverPort\":%d}",
      TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS),
      g_NWS_MsgCount,
      g_PositionCount,
      NWS_ServerPort);
   NWS_PublishEvent("HEARTBEAT", json);
}

//────────────────────────────────────────────────────────────────────
void NWS_PublishParams() {
   string json = StringFormat(
      "{"
        "\"MLSignalWeight\":%.3f,\"SMCSignalWeight\":%.3f,"
        "\"TrendSignalWeight\":%.3f,\"MLVetoThreshold\":%.2f,"
        "\"MLConfirmThreshold\":%.2f,\"MagicNumber\":%d,"
        "\"LotSize\":%.2f,\"TakeProfit\":%d,\"MaxGridLevels\":%d,"
        "\"EnableSMCEngine\":%s,\"EnableMLEngine\":%s,"
        "\"PureAIConfluenceMode\":%s,\"EnableWebDashboard\":%s,"
        "\"NWS_ServerPort\":%d,\"transport\":\"NativeWS\""
      "}",
      g_P_MLSignalWeight, g_P_SMCSignalWeight, g_P_TrendSignalWeight,
      g_P_MLVetoThreshold, g_P_MLConfirmThreshold,
      MagicNumber, LotSize, TakeProfit, MaxGridLevels,
      EnableSMCEngine       ? "true":"false",
      EnableMLEngine        ? "true":"false",
      PureAIConfluenceMode  ? "true":"false",
      EnableWebDashboard    ? "true":"false",
      NWS_ServerPort);

   NWS_PublishEvent("PARAMS", json);
}

//────────────────────────────────────────────────────────────────────
//  NWS_PublishSRLevels — NEW: publishes full S/R level registry
//  The dashboard S/R Analysis tab displays this data.
//────────────────────────────────────────────────────────────────────
void NWS_PublishSRLevels() {
   string arr = "[";
   for(int i = 0; i < g_SRLevelCount; i++) {
      if(g_SRLevels[i].status == LEVEL_INVALID) continue;
      if(i > 0 && StringLen(arr) > 1) arr += ",";
      string dir = (g_SRLevels[i].direction == DIR_BUY) ? "BUY" : "SELL";
      string st  = EnumToString(g_SRLevels[i].status);
      arr += StringFormat(
         "{\"price\":%.5f,\"dir\":\"%s\",\"strength\":%d,\"confidence\":%.1f,"
          "\"touches\":%d,\"mtf\":%d,\"status\":\"%s\","
          "\"lastTouch\":\"%s\",\"breaches\":%d}",
         g_SRLevels[i].price, dir,
         g_SRLevels[i].strength,
         g_SRLevels[i].confidenceScore,
         g_SRLevels[i].touchCount,
         g_SRLevels[i].mtfAlignment,
         st,
         TimeToString(g_SRLevels[i].lastTouchTime, TIME_DATE|TIME_MINUTES),
         g_SRLevels[i].breachCount);
   }
   arr += "]";
   NWS_PublishEvent("SR_LEVELS", StringFormat(
      "{\"count\":%d,\"levels\":%s}", g_SRLevelCount, arr));
}

//════════════════════════════════════════════════════════════════════
//  INTERNAL — CRYPTO / HANDSHAKE HELPERS
//════════════════════════════════════════════════════════════════════

// Compute RFC 6455 Sec-WebSocket-Accept value:
//   acceptKey = Base64(SHA-1(wsKey + NWS_WS_GUID))
string NWS_ComputeAcceptKey(const string wsKey) {
   string combined = wsKey + NWS_WS_GUID;

   // Step 1: convert combined string to byte array (ASCII, no null terminator)
   uchar  inData[];
   int    inLen = StringToCharArray(combined, inData, 0, StringLen(combined), CP_ACP);
   ArrayResize(inData, inLen - 1);   // Remove null terminator

   // Step 2: SHA-1 hash (returns 20-byte raw hash)
   uchar  shaHash[], dummy[];
   if(!CryptEncode(CRYPT_HASH_SHA1, inData, dummy, shaHash)) {
      Log_Add(LOG_WARNING, "⚠️ [NWS] CryptEncode(SHA1) failed");
      return "";
   }

   // Step 3: Base64-encode the 20-byte hash
   uchar  b64Out[];
   if(!CryptEncode(CRYPT_BASE64, shaHash, dummy, b64Out)) {
      Log_Add(LOG_WARNING, "⚠️ [NWS] CryptEncode(BASE64) failed");
      return "";
   }

   // Convert to string (b64Out is ASCII bytes without null terminator)
   return CharArrayToString(b64Out, 0, ArraySize(b64Out), CP_ACP);
}

//────────────────────────────────────────────────────────────────────
// Build a 16-byte sockaddr_in for bind():
//   bytes 0-1: sin_family = AF_INET (little-endian on x64) = 0x02, 0x00
//   bytes 2-3: sin_port in network byte order (big-endian)
//   bytes 4-7: sin_addr = 0x00000000 (INADDR_ANY = 0.0.0.0)
//   bytes 8-15: zero padding
void NWS_MakeSockAddr(uchar &addr[], ushort port) {
   ArrayResize(addr, 16);
   ArrayInitialize(addr, 0);
   addr[0] = 2;                      // sin_family low byte  (AF_INET = 2)
   addr[1] = 0;                      // sin_family high byte
   addr[2] = (uchar)(port >> 8);     // sin_port MSB (big-endian)
   addr[3] = (uchar)(port & 0xFF);   // sin_port LSB
   // addr[4..7] = 0x00000000 (INADDR_ANY) — already zeroed
}

//────────────────────────────────────────────────────────────────────
// Escape a string for safe JSON embedding.
string NWS_EscJson(const string s) {
   string r = s;
   StringReplace(r, "\\", "\\\\");
   StringReplace(r, "\"", "\\\"");
   StringReplace(r, "\n", "\\n");
   StringReplace(r, "\r", "");
   StringReplace(r, "\t", "\\t");
   return r;
}

//────────────────────────────────────────────────────────────────────
// Milliseconds since Unix epoch (second precision + tick count ms offset)
ulong NWS_MillisSinceEpoch() {
   return (ulong)TimeCurrent() * 1000UL + (ulong)(GetTickCount() % 1000);
}

//────────────────────────────────────────────────────────────────────
// Optional: auto-open the dashboard in the default browser
// Opens http://127.0.0.1:NWS_ServerPort/ using ShellExecuteW
void NWS_AutoOpenDashboard() {
   string url = StringFormat("http://127.0.0.1:%d/", NWS_ServerPort);
   Log_Add(LOG_INFO, StringFormat(
      "🌐 [NWS] Auto-opening dashboard: %s", url));
   ShellExecuteW(0, "open", url, "", "", 1);
}

#endif // SK_STOP_BOT_NATIVEWS_MQH
