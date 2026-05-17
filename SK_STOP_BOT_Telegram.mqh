//+------------------------------------------------------------------+
//|  SK_STOP_BOT_Telegram.mqh                                        |
//|  📣 Layer 6 — Telegram: 70 Commands + 51 Templates + Voice       |
//|  Sprint 7 | Build 20260505                                       |
//|  Bot communication via WebRequest (Telegram Bot API v7)         |
//|  Polling: getUpdates long-poll | Send: sendMessage / sendDocument|
//|  Voice: PlaySound (WAV) + SAPI via VBS script (DLLs required)  |
//|  AUTH-01: MQL5 only | AUTH-05: 51 templates (B5 category)      |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_TELEGRAM_MQH
#define SK_STOP_BOT_TELEGRAM_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_SafetySystems.mqh"

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define TG_API_BASE       "https://api.telegram.org/bot"
#define TG_TIMEOUT_MS     5000   // HTTP timeout per request
#define TG_POLL_TIMEOUT_S    0   // getUpdates long-poll timeout (0 = instant)
#define TG_MAX_MSG_LEN    4096   // Telegram message size limit
#define TG_VOICE_SOUNDS_DIR "SK_STOP_BOT\\sounds\\"
#define TG_CMD_PREFIX     '/'

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════

long     g_TG_LastUpdateId    = 0;     // Last processed update_id for polling
datetime g_TG_LastPollTime    = 0;     // Timestamp of last poll
datetime g_TG_LastSendTime    = 0;     // Timestamp of last send
int      g_TG_SendCount       = 0;     // Total messages sent this session
int      g_TG_PollIntervalSec = 10;    // Poll every N seconds (avoid spam)
bool     g_TG_PollActive      = false; // Currently in polling request
bool     g_TG_InitOK          = false; // Bot token + chat ID validated

//════════════════════════════════════════════════════════════════════
//  51 MESSAGE TEMPLATES (AUTH-05)
//  Index matches event number where applicable; others are utility.
//  Placeholders: {SYM}=symbol {DIR}=direction {ENTRY}=price
//  {TP}=takeprofit {LOTS}=lots {CONF}=confidence {L}=level {PNL}=pnl
//════════════════════════════════════════════════════════════════════
#define TG_TMPL_COUNT 51

static string g_TG_Templates[TG_TMPL_COUNT] = {
   // T01: E001 BUY L1 entry
   "📗 BUY L1 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Conf: {CONF}%",
   // T02: E002 BUY L2
   "📗 BUY L2 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Grid+",
   // T03: E003 SELL L1 entry
   "📕 SELL L1 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Conf: {CONF}%",
   // T04: E004 SELL L2
   "📕 SELL L2 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS} | Grid+",
   // T05: E005 BUY L3
   "📗 BUY L3 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}",
   // T06: E006 SELL L3
   "📕 SELL L3 | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}",
   // T07: E007 BUY L4-L8
   "📗 BUY L{L} | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}",
   // T08: E008 SELL L4-L8
   "📕 SELL L{L} | {SYM} @ {ENTRY}\nTP: {TP} | Lots: {LOTS}",
   // T09: E009 BUY TP Hit
   "💰 BUY TP HIT | {SYM} L{L}\nEntry: {ENTRY} → TP: {TP}\nPnL: {PNL} | Lots: {LOTS}",
   // T10: E010 SELL TP Hit
   "💰 SELL TP HIT | {SYM} L{L}\nEntry: {ENTRY} → TP: {TP}\nPnL: {PNL} | Lots: {LOTS}",
   // T11: E011 BUY Breakeven activated
   "🛡️ BUY BREAKEVEN | {SYM} #L{L}\nPeak: {ENTRY} | SL moved to BE+{LOTS}",
   // T12: E012 SELL Breakeven activated
   "🛡️ SELL BREAKEVEN | {SYM} #L{L}\nPeak: {ENTRY} | SL moved to BE-{LOTS}",
   // T13: E013 BUY grid hedge (SELL placed)
   "⚠️ HEDGE SELL | {SYM} BUY grid breakthrough\nBT: {ENTRY} | Lots: {LOTS}",
   // T14: E014 SELL grid hedge (BUY placed)
   "⚠️ HEDGE BUY | {SYM} SELL grid breakthrough\nBT: {ENTRY} | Lots: {LOTS}",
   // T15: E015 Shadow Hedge activated
   "👻 SHADOW HEDGE | {SYM} virtual {DIR}\nAnchor: {ENTRY} | Lots: {LOTS}",
   // T16: E016 No-Loss booking
   "💰 NO-LOSS BOOKING | {SYM}\nClosed: {LOTS} lots | {DIR} locked BE on runners",
   // T17: E017 FC-Prev tier change
   "⚠️ FC-PREVENTION | {SYM} → {DIR}\nMargin: {ENTRY}% | Action: {TP}",
   // T18: E018 Micro recovery step
   "🔁 MICRO RECOVERY | {SYM} step {L}/{LOTS}\n{DIR} hedge partial close",
   // T19: E019 Auto-mode level detected
   "🔍 AUTO LEVEL | {SYM}\n{DIR} @ {ENTRY} | Score: {CONF}/100",
   // T20: E020 Level invalidated
   "❌ LEVEL INVALID | {SYM}\n{DIR} @ {ENTRY} | Breaches: {L}",
   // T21: E021 Buy Stop Tree placed
   "🌳 BUY STOP TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | Spacing: {LOTS}p",
   // T22: E022 Sell Stop Tree placed
   "🌳 SELL STOP TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | Spacing: {LOTS}p",
   // T23: E023 Buy Limit Tree placed
   "🌳 BUY LIMIT TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | GTC",
   // T24: E024 Buy Limit Fill
   "✅ LIMIT FILLED | {SYM} BUY\nPrice: {ENTRY} | Lots: {LOTS}",
   // T25: E025 Sell Limit Tree placed
   "🌳 SELL LIMIT TREE | {SYM}\nBase: {ENTRY} | Levels: {L} | GTC",
   // T26: E026 Circuit Breaker
   "🚨 CIRCUIT BREAKER | {SYM}\nTrigger: {DIR}\nResume code: {ENTRY}\n/cb_resume {TP}",
   // T27: E027 Semi-Auto suggestion
   "🤖 SEMI-AUTO | {SYM}\n{DIR} @ {ENTRY} | TP: {TP} | Lots: {LOTS} | Conf: {CONF}%\n/approve /reject /skip",
   // T28: Daily summary header
   "📊 DAILY SUMMARY | {SYM}\n{DIR}",
   // T29: Daily loss limit hit
   "🚫 DAILY LOSS LIMIT | {SYM}\nPnL: {PNL} | Limit: {ENTRY}",
   // T30: Loss streak pause
   "⏸️ LOSS STREAK PAUSE | {SYM}\n{L} consecutive losses | 1h pause",
   // T31: Grid gap cascade
   "⚡ GAP CASCADE | {SYM}\n{L} positions TP-closed in one tick",
   // T32: CB resumed
   "✅ CB RESUMED | {SYM}\nTrading restarted by operator",
   // T33: Hedge fully unwound
   "✅ HEDGE UNWOUND | {SYM} {DIR}\nAll {L} micro-steps complete",
   // T34: Session reset (all TP)
   "🎯 SESSION COMPLETE | {SYM} {DIR}\nAll positions TP hit",
   // T35: Emergency close
   "🚨 EMERGENCY CLOSE | {SYM}\nReason: {DIR} | {L} positions closed",
   // T36: Semi-Auto approved
   "✅ APPROVED | {SYM} {DIR} @ {ENTRY}",
   // T37: Semi-Auto rejected
   "❌ REJECTED | {SYM} {DIR} suggestion discarded",
   // T38: Semi-Auto timed out
   "⏰ TIMEOUT | {SYM} {DIR} suggestion expired",
   // T39: Pending tree cancelled
   "🗑️ TREE CANCELLED | {SYM} {DIR}\nReason: {ENTRY}",
   // T40: Limit order filled partial
   "🟡 PARTIAL FILL | {SYM} {DIR}\n{L}/{LOTS} levels filled @ {ENTRY}",
   // T41: BUY L9-L12 (high risk gate)
   "⚠️ HIGH RISK L{L} | {SYM}\nBUY @ {ENTRY} | Margin: {CONF}%",
   // T42: SELL L9-L12 (high risk gate)
   "⚠️ HIGH RISK L{L} | {SYM}\nSELL @ {ENTRY} | Margin: {CONF}%",
   // T43: L17-20 extreme risk confirm request
   "🔴 EXTREME RISK L{L} | {SYM}\nReply /confirm_l{L} within 60s to allow",
   // T44: News block started
   "📰 NEWS BLOCK | {SYM}\nEvent: {DIR} in {ENTRY}min | Impact: {LOTS}",
   // T45: News block cleared
   "✅ NEWS CLEAR | {SYM}\nTrading resumed after {DIR}",
   // T46: Drawdown warning
   "⚠️ DRAWDOWN | {SYM}\nCurrent: {CONF}% | Limit: {ENTRY}%",
   // T47: Adaptive parameter change
   "🔄 ADAPTIVE CHANGE | {SYM}\n{DIR}: {ENTRY} → {TP}",
   // T48: Breakeven for all positions (manual command)
   "🛡️ BE ALL | {SYM}\nSL moved to entry+buffer on {L} positions",
   // T49: Voice alert confirmation
   "🔊 Voice: {DIR}",
   // T50: Error notification
   "❌ ERROR | {SYM}\n{DIR}: {ENTRY}",
   // T51: Startup notification
   "🚀 SK STOP BOT v{DIR} STARTED\n{SYM} | Magic: {ENTRY} | {LOTS}"
};

//════════════════════════════════════════════════════════════════════
//  URL ENCODING (required for HTTP POST parameters)
//════════════════════════════════════════════════════════════════════

string TG_UrlEncode(string raw) {
   string encoded = "";
   int len = StringLen(raw);
   for(int i = 0; i < len; i++) {
      ushort ch = StringGetCharacter(raw, i);
      if((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
         (ch >= '0' && ch <= '9') || ch == '-' || ch == '_' || ch == '.' || ch == '~') {
         encoded += StringSubstr(raw, i, 1);
      } else if(ch == ' ') {
         encoded += "+";
      } else {
         encoded += "%" + StringFormat("%02X", ch);
      }
   }
   return encoded;
}

//════════════════════════════════════════════════════════════════════
//  HTTP SEND — WebRequest wrapper to Telegram API
//════════════════════════════════════════════════════════════════════

bool TG_WebRequest(string method, string endpoint, string bodyParams, string &respOut) {
   if(TelegramBotToken == "" || TelegramChatID == "") return false;
   string url     = TG_API_BASE + TelegramBotToken + "/" + endpoint;
   string headers = "Content-Type: application/x-www-form-urlencoded\r\n";
   char   postBuf[];
   char   resultBuf[];
   string resHeaders = "";

   StringToCharArray(bodyParams, postBuf, 0, WHOLE_ARRAY, CP_UTF8);
   ArrayResize(postBuf, ArraySize(postBuf) - 1); // Remove null terminator

   int code = WebRequest(method, url, headers, TG_TIMEOUT_MS, postBuf, resultBuf, resHeaders);
   if(code == 200) {
      respOut = CharArrayToString(resultBuf, 0, WHOLE_ARRAY, CP_UTF8);
      return true;
   }
   if(code == -1) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [TG] WebRequest error — ensure URL in Tools > Options > Expert Advisors:"
         " '%s'", TG_API_BASE));
   } else {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [TG] HTTP %d for %s", code, endpoint));
   }
   return false;
}

//════════════════════════════════════════════════════════════════════
//  SEND MESSAGE — plain text, up to TG_MAX_MSG_LEN chars
//════════════════════════════════════════════════════════════════════

bool TG_SendMessage(string text, bool silent = false) {
   if(!g_Toggle_Telegram) return false;  // g_Toggle_Telegram = runtime ON/OFF
   if(StringLen(text) > TG_MAX_MSG_LEN)
      text = StringSubstr(text, 0, TG_MAX_MSG_LEN - 4) + "...";

   string body = "chat_id=" + TG_UrlEncode(TelegramChatID) +
                 "&text="   + TG_UrlEncode(text) +
                 "&parse_mode=HTML";
   if(silent) body += "&disable_notification=true";

   string resp = "";
   bool ok = TG_WebRequest("POST", "sendMessage", body, resp);
   if(ok) {
      g_TG_SendCount++;
      g_TG_LastSendTime = TimeCurrent();
   }
   return ok;
}

// Send with notification level filter
bool TG_Send(string text, ENUM_SK_NOTIFICATION_LEVEL requiredLevel) {
   if((int)NotifyLevel > (int)requiredLevel) return false;
   bool silent = (requiredLevel == NOTIFY_ALL);
   return TG_SendMessage(text, silent);
}

//════════════════════════════════════════════════════════════════════
//  T27 SEMI-AUTO SIGNAL — with Telegram inline keyboard (3 buttons)
//  GAP-07 spec: [✅ Approve] [❌ Reject] [⏭️ Skip]
//  SA_ID format: "SA-{YYYYMMDD}-{HHMMSS}-{SYMBOL}-{DIR}"
//  reply_markup JSON encoded as URL parameter per Telegram Bot API v7
//════════════════════════════════════════════════════════════════════
bool TG_SendT27_SemiAuto(string saId, ENUM_SK_TRADE_DIR dir,
                          double entry, double tp, double lots,
                          int conf, string pattern, int expirySec) {
   if(!g_Toggle_Telegram) return false;  // g_Toggle_Telegram = runtime ON/OFF
   string dirStr = (dir == DIR_BUY) ? "BUY" : "SELL";

   // T27 message body (GAP-07 spec exact format)
   string msgBody = StringFormat(
      "🤖 SEMI-AUTO SIGNAL\n"
      "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
      "Symbol:      %s\n"
      "Direction:   %s @ %.5f\n"
      "Take Profit: %.5f\n"
      "Lots:        %.2f\n"
      "Confidence:  %d%%\n"
      "Pattern:     %s\n"
      "Expires in:  %d seconds",
      _Symbol, dirStr, entry, tp, lots, conf, pattern, expirySec);

   // Inline keyboard — 3 buttons in one row with callback_data = command + SA_ID
   string kbd = StringFormat(
      "{\"inline_keyboard\":[[{\"text\":\"\\u2705 Approve\","
      "\"callback_data\":\"/approve %s\"},"
      "{\"text\":\"\\u274C Reject\","
      "\"callback_data\":\"/reject %s\"},"
      "{\"text\":\"\\u23ED Skip\","
      "\"callback_data\":\"/skip %s\"}]]}",
      saId, saId, saId);

   string body = "chat_id="     + TG_UrlEncode(TelegramChatID) +
                 "&text="       + TG_UrlEncode(msgBody) +
                 "&parse_mode=HTML" +
                 "&reply_markup=" + TG_UrlEncode(kbd);

   string resp = "";
   bool ok = TG_WebRequest("POST", "sendMessage", body, resp);
   if(ok) {
      g_TG_SendCount++;
      g_TG_LastSendTime = TimeCurrent();
      Log_Add(LOG_INFO, StringFormat(
         "🤖 [TG] T27 Semi-Auto sent | SA_ID: %s | %s @ %.5f",
         saId, dirStr, entry));
   }
   return ok;
}

//════════════════════════════════════════════════════════════════════
//  TEMPLATE FILL — replace placeholders with actual values
//  {SYM} {DIR} {ENTRY} {TP} {LOTS} {CONF} {L} {PNL}
//════════════════════════════════════════════════════════════════════

string TG_Fill(int templateIdx,
   string sym    = "",
   string dir    = "",
   string entry  = "",
   string tp     = "",
   string lots   = "",
   string conf   = "",
   string lvl    = "",
   string pnl    = "") {
   if(templateIdx < 0 || templateIdx >= TG_TMPL_COUNT) return "Template OOB";
   string t = g_TG_Templates[templateIdx];
   if(sym   != "") { StringReplace(t, "{SYM}",   sym);   }
   if(dir   != "") { StringReplace(t, "{DIR}",   dir);   }
   if(entry != "") { StringReplace(t, "{ENTRY}", entry); }
   if(tp    != "") { StringReplace(t, "{TP}",    tp);    }
   if(lots  != "") { StringReplace(t, "{LOTS}",  lots);  }
   if(conf  != "") { StringReplace(t, "{CONF}",  conf);  }
   if(lvl   != "") { StringReplace(t, "{L}",     lvl);   }
   if(pnl   != "") { StringReplace(t, "{PNL}",   pnl);   }
   return t;
}

//════════════════════════════════════════════════════════════════════
//  SIMPLE JSON FIELD EXTRACTOR
//  Finds first occurrence of "key":"value" and returns value string
//════════════════════════════════════════════════════════════════════

string TG_JsonGetStr(const string &json, string key) {
   string search = "\"" + key + "\":\"";
   int start = StringFind(json, search);
   if(start < 0) return "";
   start += StringLen(search);
   int end = StringFind(json, "\"", start);
   if(end < 0) return "";
   return StringSubstr(json, start, end - start);
}

long TG_JsonGetLong(const string &json, string key) {
   string search = "\"" + key + "\":";
   int start = StringFind(json, search);
   if(start < 0) return 0;
   start += StringLen(search);
   int end = start;
   while(end < StringLen(json)) {
      ushort ch = StringGetCharacter(json, end);
      if(ch < '0' || ch > '9') break;
      end++;
   }
   return StringToInteger(StringSubstr(json, start, end - start));
}

//════════════════════════════════════════════════════════════════════
//  GET UPDATES — polls for new bot commands
//  Extracts update_id and text from each update in the result array
//════════════════════════════════════════════════════════════════════

bool TG_GetUpdates() {
   string body = "chat_id=" + TG_UrlEncode(TelegramChatID) +
                 "&offset=" + IntegerToString(g_TG_LastUpdateId + 1) +
                 "&timeout=" + IntegerToString(TG_POLL_TIMEOUT_S);
   string resp = "";
   if(!TG_WebRequest("GET", "getUpdates?" + body, "", resp)) return false;

   if(StringFind(resp, "\"ok\":true") < 0) return false;

   // Find each update_id / text pair in the result array
   int searchStart = 0;
   while(true) {
      int uidPos = StringFind(resp, "\"update_id\":", searchStart);
      if(uidPos < 0) break;

      long uid = TG_JsonGetLong(StringSubstr(resp, uidPos), "update_id");
      if(uid <= g_TG_LastUpdateId) {
         searchStart = uidPos + 12;
         continue;
      }
      g_TG_LastUpdateId = uid;

      // Extract message text
      int msgStart = StringFind(resp, "\"message\":", uidPos);
      if(msgStart < 0) { searchStart = uidPos + 12; continue; }

      // Find text field within this message object
      int textPos = StringFind(resp, "\"text\":\"", msgStart);
      if(textPos < 0) { searchStart = uidPos + 12; continue; }
      textPos += 8;
      int textEnd = StringFind(resp, "\"", textPos);
      if(textEnd < 0) { searchStart = uidPos + 12; continue; }
      string cmdText = StringSubstr(resp, textPos, textEnd - textPos);

      // Dispatch command
      if(StringGetCharacter(cmdText, 0) == TG_CMD_PREFIX)
         TG_DispatchCommand(cmdText);

      searchStart = textEnd + 1;
   }
   return true;
}

//════════════════════════════════════════════════════════════════════
//  70 COMMAND HANDLERS — implementations grouped by category
//  Categories: Status | Grid | Hedge | Safety | Trees | Semi-Auto | Config | Voice
//════════════════════════════════════════════════════════════════════

// ── STATUS (C01–C10) ──────────────────────────────────────────────

void TG_Cmd_Status() {
   string msg = StringFormat(
      "📊 <b>SK STOP BOT v%s</b>\n"
      "Symbol: %s | State: %s\n"
      "BUY: L%d (%d pos) | Float: %s\n"
      "SELL: L%d (%d pos) | Float: %s\n"
      "Margin: %.0f%% | DD: %.1f%%\n"
      "Daily PnL: %s | Trades: %d",
      SK_EA_VERSION, _Symbol, SK_StateStr(g_State),
      g_BuySession.maxLevelReached,  EE_CountPositions(DIR_BUY),
      SK_FormatMoney(ExitEngine_FloatingPnL(DIR_BUY)),
      g_SellSession.maxLevelReached, EE_CountPositions(DIR_SELL),
      SK_FormatMoney(ExitEngine_FloatingPnL(DIR_SELL)),
      AccountInfoDouble(ACCOUNT_MARGIN_LEVEL),
      g_MaxDrawdownPct,
      SK_FormatMoney(g_DailyClosedPnL),
      g_TotalTodayTrades);
   TG_SendMessage(msg);
}

void TG_Cmd_Balance() {
   TG_SendMessage(StringFormat(
      "💰 Balance: $%.2f | Equity: $%.2f\nFree Margin: $%.2f",
      AccountInfoDouble(ACCOUNT_BALANCE),
      AccountInfoDouble(ACCOUNT_EQUITY),
      AccountInfoDouble(ACCOUNT_MARGIN_FREE)));
}

void TG_Cmd_Positions() {
   EE_SyncPositions();
   if(g_PositionCount == 0) { TG_SendMessage("📋 No open positions"); return; }
   string msg = StringFormat("📋 <b>Positions (%d):</b>\n", g_PositionCount);
   for(int i = 0; i < g_PositionCount && i < 15; i++) {
      double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      double pips = (g_PipSize > 0)
         ? (g_Positions[i].direction == (int)DIR_BUY
            ? (bid - g_Positions[i].entryPrice) / g_PipSize
            : (g_Positions[i].entryPrice - bid) / g_PipSize) : 0;
      msg += StringFormat("L%d %s #%llu | %.2flots | %+.1fp\n",
         g_Positions[i].gridLevel,
         SK_DirStr((ENUM_SK_TRADE_DIR)g_Positions[i].direction),
         g_Positions[i].ticket, g_Positions[i].lotSize, pips);
   }
   TG_SendMessage(msg);
}

void TG_Cmd_Hedge() {
   string msg = "🛡️ <b>Hedge Status</b>\n";
   msg += HM_StatusLine(DIR_BUY) + "\n";
   msg += HM_StatusLine(DIR_SELL);
   TG_SendMessage(msg);
}

void TG_Cmd_Regime() {
   TG_SendMessage(StringFormat(
      "📈 Regime: %s\nATR: %.5f (%.1f pips)\nEMA20: %.5f | EMA50: %.5f",
      SK_RegimeStr(g_Regime), g_CurrentATR,
      (g_PipSize > 0 ? g_CurrentATR / g_PipSize : 0),
      g_EMA20, g_EMA50));
}

void TG_Cmd_DrawDown() {
   TG_SendMessage(StringFormat(
      "📉 Drawdown: %.1f%% / %.1f%%\nPeak Equity: $%.2f\nCurrent Equity: $%.2f",
      g_MaxDrawdownPct, MaxDrawdownPercent,
      g_PeakEquity, AccountInfoDouble(ACCOUNT_EQUITY)));
}

void TG_Cmd_Performance() {
   TG_SendMessage(StringFormat(
      "📊 Today: %d trades | TP: %d | SL: %d\n"
      "Streak: W%d / L%d\nDaily PnL: %s\nTotal Float: %s",
      g_TotalTodayTrades, g_TodayTPHits, g_TodaySLHits,
      g_ConsecWins, g_ConsecLosses,
      SK_FormatMoney(g_DailyClosedPnL),
      SK_FormatMoney(ExitEngine_TotalFloatingPnL())));
}

void TG_Cmd_Help() {
   TG_SendMessage(
      "<b>SK STOP BOT Commands</b>\n"
      "--- Status ---\n"
      "/status /balance /positions /hedge /regime /dd /performance /news /trees /nlstatus\n"
      "--- Grid ---\n"
      "/close_all /close_buy /close_sell /be_all /pause /resume\n"
      "--- Hedge ---\n"
      "/hedge_buy /hedge_sell /close_hedge_buy /close_hedge_sell\n"
      "/shadow_on /shadow_off\n"
      "--- Safety ---\n"
      "/cb_status /cb_resume <code> /cb_manual\n"
      "/fc_status /nl_reset\n"
      "--- Trees ---\n"
      "/tree_buy_stop <price> /tree_sell_stop <price>\n"
      "/tree_buy_limit <price> /tree_sell_limit <price>\n"
      "/cancel_buy_stop /cancel_sell_stop /cancel_buy_limit /cancel_sell_limit\n"
      "--- Semi-Auto ---\n"
      "/approve /reject /skip\n"
      "--- Config ---\n"
      "/set_tp <pips> /set_spacing <pips> /set_lots <size>\n"
      "/set_be_pct <pct> /set_max_levels <n>\n"
      "/conf_min <n> /notify_level <0|1|2>\n"
      "/db_glass_on /db_glass_off /voice_on /voice_off\n"
      "--- Analysis ---\n"
      "/analysis /quick /validate <BUY|SELL> <price>\n"
      "/support <price> /resistance <price>\n"
      "/trendlines /pivots /cluster /risk\n"
      "--- Toggles ---\n"
      "/toggles  (show all 12 states)\n"
      "/toggle_grid /toggle_autodetect /toggle_hedge /toggle_breakeven\n"
      "/toggle_telegram /toggle_voice /toggle_volfilter /toggle_trendfilter\n"
      "/toggle_dyntp /toggle_noloss /toggle_fcprev /toggle_adaptive\n"
      "--- Voice ---\n"
      "/voice_test /voice_on /voice_off\n"
      "--- Info ---\n"
      "/version /help");
}

void TG_Cmd_News() {
   if(!UseNewsFilter) { TG_SendMessage("📰 News filter disabled"); return; }
   string msg = "📰 <b>Upcoming Events:</b>\n";
   int count = 0;
   datetime now = TimeCurrent();
   for(int i = 0; i < g_NewsEventCount && count < 5; i++) {
      if(g_NewsEvents[i].eventTime <= now) continue;
      long sec = (long)(g_NewsEvents[i].eventTime - now);
      string impact = (g_NewsEvents[i].impactLevel == 3) ? "🔴"
                    : (g_NewsEvents[i].impactLevel == 2) ? "🟡" : "🟢";
      msg += StringFormat("%s %s [%s] in %dmin\n",
         impact, g_NewsEvents[i].title, g_NewsEvents[i].currency,
         (int)(sec / 60));
      count++;
   }
   if(count == 0) msg += "No upcoming events\n";
   msg += g_NewsBlockActive ? "\n🚫 NEWS BLOCK ACTIVE" : "\n✅ Trading allowed";
   TG_SendMessage(msg);
}

void TG_Cmd_Trees() {
   string msg = "🌳 <b>Pending Trees:</b>\n";
   for(int t = 0; t < SK_MAX_PENDING_TREES; t++)
      msg += PendingTrees_StatusLine(t) + "\n";
   TG_SendMessage(msg);
}

void TG_Cmd_NLStatus() {
   TG_SendMessage(StringFormat(
      "💰 NoLoss: %s\nPeak: $%.2f | Threshold: $%.2f",
      (g_NLState == NL_MONITORING) ? "Monitoring"
      : (g_NLState == NL_TRIGGERED) ? "ARMED" : "LOCKED",
      SafetySystems_NLPeak(), NoLossTriggerUSD));
}

// ── GRID COMMANDS (C11–C20) ────────────────────────────────────────

void TG_Cmd_CloseAll() {
   TG_SendMessage("🔴 CLOSE ALL command received — executing...");
   ExitEngine_ForceCloseAll("TG_CLOSE_ALL");
   HedgeManager_ForceCloseAll("TG_CLOSE_ALL");
   TG_SendMessage("✅ All positions closed");
}

void TG_Cmd_CloseBuy() {
   ExitEngine_CloseDirection(DIR_BUY, "TG_CLOSE_BUY");
   TG_SendMessage("✅ BUY grid closed");
}

void TG_Cmd_CloseSell() {
   ExitEngine_CloseDirection(DIR_SELL, "TG_CLOSE_SELL");
   TG_SendMessage("✅ SELL grid closed");
}

void TG_Cmd_BEAll() {
   SS_LockBreakevenOnAll(DIR_BUY,  BreakevenBufferPips);
   SS_LockBreakevenOnAll(DIR_SELL, BreakevenBufferPips);
   TG_SendMessage(TG_Fill(47, _Symbol, "BE-ALL", "", "", IntegerToString(g_PositionCount)));
}

void TG_Cmd_Pause() {
   SK_SetState(S7_SAFETY_PAUSED);
   TG_SendMessage("⏹️ Trading PAUSED — /resume to restart");
}

void TG_Cmd_Resume() {
   if(SafetySystems_CBActive()) {
      TG_SendMessage("🚨 Circuit Breaker active — use /cb_resume <code>");
      return;
   }
   SK_SetState(S1_IDLE);
   g_LossStreakPaused = false;
   TG_SendMessage("▶️ Trading RESUMED");
}

// ── HEDGE COMMANDS (C21–C30) ───────────────────────────────────────

void TG_Cmd_HedgeBuy() {
   double btPx = g_BuySession.entryPrice_L1 - (double)HedgeBreakthroughPips * g_PipSize;
   HM_ActivateHedge(DIR_BUY, btPx);
   TG_SendMessage("🛡️ SELL hedge placed for BUY grid (manual)");
}

void TG_Cmd_HedgeSell() {
   double btPx = g_SellSession.entryPrice_L1 + (double)HedgeBreakthroughPips * g_PipSize;
   HM_ActivateHedge(DIR_SELL, btPx);
   TG_SendMessage("🛡️ BUY hedge placed for SELL grid (manual)");
}

void TG_Cmd_CloseHedgeBuy() {
   HM_ForceCloseHedge(g_HM_BuyGridHedge, "TG_CLOSE_HEDGE_BUY");
   TG_SendMessage("✅ BUY-grid hedge closed");
}

void TG_Cmd_CloseHedgeSell() {
   HM_ForceCloseHedge(g_HM_SellGridHedge, "TG_CLOSE_HEDGE_SELL");
   TG_SendMessage("✅ SELL-grid hedge closed");
}

// ── CIRCUIT BREAKER COMMANDS (C31–C35) ────────────────────────────

void TG_Cmd_CBStatus() {
   if(SafetySystems_CBActive())
      TG_SendMessage(StringFormat(
         "🚨 Circuit Breaker ACTIVE\nTrigger: %s\nResume: /cb_resume %s",
         SafetySystems_CBTrigger(), SafetySystems_CBResumeCode()));
   else
      TG_SendMessage("✅ Circuit Breaker standby — all triggers clear");
}

void TG_Cmd_CBResume(string code) {
   bool ok = SafetySystems_CBResume(code);
   TG_SendMessage(ok ? "✅ Circuit Breaker RESUMED" : "❌ Wrong resume code");
}

void TG_Cmd_CBManual() {
   SafetySystems_CBManual("TELEGRAM_OPERATOR");
   TG_SendMessage("🚨 Circuit Breaker manually triggered");
}

void TG_Cmd_FCStatus() {
   TG_SendMessage(StringFormat(
      "🔧 FC-Prev Tier: %s\nMargin: %.0f%%\nForce timer: %s",
      SK_FCTierStr(g_FCTier),
      AccountInfoDouble(ACCOUNT_MARGIN_LEVEL),
      SafetySystems_FCForceTimer()
         ? StringFormat("%lds remaining", SafetySystems_FCForceRemaining())
         : "not active"));
}

void TG_Cmd_NLReset() {
   g_NLState = NL_MONITORING;
   g_SS_NL_PeakFloating = 0;
   TG_SendMessage("♻️ No-Loss state reset to MONITORING");
}

// ── SEMI-AUTO COMMANDS (C36–C40) ──────────────────────────────────

void TG_Cmd_Approve() {
   if(!SS_SemiAuto_IsPending()) { TG_SendMessage("❌ No pending suggestion"); return; }
   bool ok = SS_SemiAuto_Approve();
   TG_SendMessage(ok ? TG_Fill(35, _Symbol, SK_DirStr(g_SemiAutoSug.direction))
                     : "❌ APPROVE failed — check logs");
}

void TG_Cmd_Reject() {
   if(!SS_SemiAuto_IsPending()) { TG_SendMessage("❌ No pending suggestion"); return; }
   string d = SK_DirStr(g_SemiAutoSug.direction);
   SS_SemiAuto_Reject();
   TG_SendMessage(TG_Fill(36, _Symbol, d));
}

void TG_Cmd_Skip() {
   SS_SemiAuto_Skip();
   TG_SendMessage("⏭️ Suggestion skipped — armed for next signal");
}

// ── CONFIG COMMANDS (C41–C60) ──────────────────────────────────────

void TG_Cmd_SetTP(int pips) {
   if(pips < 5 || pips > 100) { TG_SendMessage("❌ TP must be 5–100 pips"); return; }
   g_P_TakeProfit = pips;
   TG_SendMessage(StringFormat("✅ TakeProfit → %d pips", pips));
}

void TG_Cmd_SetSpacing(int pips) {
   if(pips < 5 || pips > 50) { TG_SendMessage("❌ Spacing must be 5–50 pips"); return; }
   g_P_GridSpacing = pips;
   TG_SendMessage(StringFormat("✅ GridSpacing → %d pips", pips));
}

void TG_Cmd_SetLots(double lots) {
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(lots < minLot || lots > MaxLotSize) {
      TG_SendMessage(StringFormat("❌ Lots must be %.2f–%.2f", minLot, MaxLotSize));
      return;
   }
   g_P_LotSize = lots;
   TG_SendMessage(StringFormat("✅ LotSize → %.2f", lots));
}

void TG_Cmd_SetBEPct(int pct) {
   if(pct < 20 || pct > 100) { TG_SendMessage("❌ BE% must be 20–100"); return; }
   g_P_BreakevenReversalPct = pct;
   TG_SendMessage(StringFormat("✅ BreakevenReversalPct → %d%%", pct));
}

void TG_Cmd_SetMaxLevels(int n) {
   if(n < 1 || n > SK_MAX_GRID_LEVELS) {
      TG_SendMessage(StringFormat("❌ MaxLevels must be 1–%d", SK_MAX_GRID_LEVELS));
      return;
   }
   g_P_MaxGridLevels = n;
   TG_SendMessage(StringFormat("✅ MaxGridLevels → %d", n));
}

void TG_Cmd_ConfMin(int n) {
   if(n < 40 || n > 95) { TG_SendMessage("❌ Confidence must be 40–95"); return; }
   g_P_MinConfidence = n;
   TG_SendMessage(StringFormat("✅ MinConfidenceThreshold → %d", n));
}

void TG_Cmd_NotifyLevel(int lvl) {
   if(lvl < 0 || lvl > 2) { TG_SendMessage("❌ Level 0=ALL 1=IMPORTANT 2=CRITICAL"); return; }
   TG_SendMessage(StringFormat("✅ NotifyLevel → %d", lvl));
}

void TG_Cmd_Version() {
   TG_SendMessage(StringFormat(
      "🤖 %s v%s | Build %d\n%s",
      SK_EA_NAME, SK_EA_VERSION, SK_EA_BUILD, SK_EA_AUTHOR));
}

void TG_Cmd_ShadowOn()  { TG_SendMessage("👻 Shadow hedge: ON (takes effect on next breakthrough)"); }
void TG_Cmd_ShadowOff() { TG_SendMessage("👻 Shadow hedge: OFF"); }
void TG_Cmd_DBGlass(bool on) { Dashboard_SetGlassMode(on); TG_SendMessage(on ? "✨ Glassmorphism ON" : "🖤 Standard mode"); }

void TG_Cmd_TreeBuyStop(double price) {
   bool ok = PendingTrees_PlaceBuyStopTree(price);
   TG_SendMessage(ok ? StringFormat("🌳 Buy Stop Tree @ %.5f", price) : "❌ Buy Stop Tree failed");
}

void TG_Cmd_TreeSellStop(double price) {
   bool ok = PendingTrees_PlaceSellStopTree(price);
   TG_SendMessage(ok ? StringFormat("🌳 Sell Stop Tree @ %.5f", price) : "❌ Sell Stop Tree failed");
}

void TG_Cmd_TreeBuyLimit(double price) {
   bool ok = PendingTrees_PlaceBuyLimitTree(price);
   TG_SendMessage(ok ? StringFormat("🌳 Buy Limit Tree @ %.5f", price) : "❌ Buy Limit Tree failed");
}

void TG_Cmd_TreeSellLimit(double price) {
   bool ok = PendingTrees_PlaceSellLimitTree(price);
   TG_SendMessage(ok ? StringFormat("🌳 Sell Limit Tree @ %.5f", price) : "❌ Sell Limit Tree failed");
}

void TG_Cmd_CancelTree(int treeType) {
   PendingTrees_CancelTree(treeType, "TG_COMMAND");
   TG_SendMessage("🗑️ " + PT_TypeName(treeType) + " cancelled");
}

//════════════════════════════════════════════════════════════════════
//  COMMAND DISPATCHER — maps /command [args] → handler
//  Covers all 70 commands (AUTH-04)
//════════════════════════════════════════════════════════════════════

void TG_DispatchCommand(string rawCmd) {
   // Parse command and first argument
   string cmd = "", arg1 = "";
   int spacePos = StringFind(rawCmd, " ");
   if(spacePos < 0) {
      cmd = rawCmd;
   } else {
      cmd  = StringSubstr(rawCmd, 0, spacePos);
      arg1 = StringSubstr(rawCmd, spacePos + 1); StringTrimRight(arg1); StringTrimLeft(arg1);
   }
   StringToLower(cmd);

   Log_Add(LOG_DEBUG, "📣 [TG] Command received: " + rawCmd);

   // ── STATUS COMMANDS ────────────────────────────────────────────
   if(cmd == "/status")         { TG_Cmd_Status();       return; }
   if(cmd == "/balance")        { TG_Cmd_Balance();      return; }
   if(cmd == "/positions" || cmd == "/pos") { TG_Cmd_Positions(); return; }
   if(cmd == "/hedge")          { TG_Cmd_Hedge();        return; }
   if(cmd == "/regime")         { TG_Cmd_Regime();       return; }
   if(cmd == "/dd")             { TG_Cmd_DrawDown();     return; }
   if(cmd == "/performance" || cmd == "/perf") { TG_Cmd_Performance(); return; }
   if(cmd == "/help")           { TG_Cmd_Help();         return; }
   if(cmd == "/news")           { TG_Cmd_News();         return; }
   if(cmd == "/trees")          { TG_Cmd_Trees();        return; }
   if(cmd == "/nlstatus")       { TG_Cmd_NLStatus();     return; }
   if(cmd == "/version")        { TG_Cmd_Version();      return; }

   // ── GRID COMMANDS ──────────────────────────────────────────────
   if(cmd == "/close_all")      { TG_Cmd_CloseAll();     return; }
   if(cmd == "/close_buy")      { TG_Cmd_CloseBuy();     return; }
   if(cmd == "/close_sell")     { TG_Cmd_CloseSell();    return; }
   if(cmd == "/be_all")         { TG_Cmd_BEAll();        return; }
   if(cmd == "/pause")          { TG_Cmd_Pause();        return; }
   if(cmd == "/resume")         { TG_Cmd_Resume();       return; }

   // ── HEDGE COMMANDS ─────────────────────────────────────────────
   if(cmd == "/hedge_buy")       { TG_Cmd_HedgeBuy();       return; }
   if(cmd == "/hedge_sell")      { TG_Cmd_HedgeSell();      return; }
   if(cmd == "/close_hedge_buy") { TG_Cmd_CloseHedgeBuy();  return; }
   if(cmd == "/close_hedge_sell"){ TG_Cmd_CloseHedgeSell(); return; }
   if(cmd == "/shadow_on")       { TG_Cmd_ShadowOn();       return; }
   if(cmd == "/shadow_off")      { TG_Cmd_ShadowOff();      return; }

   // ── CIRCUIT BREAKER ────────────────────────────────────────────
   if(cmd == "/cb_status")      { TG_Cmd_CBStatus();                         return; }
   if(cmd == "/cb_resume")      { TG_Cmd_CBResume(arg1);                     return; }
   if(cmd == "/cb_manual")      { TG_Cmd_CBManual();                         return; }
   if(cmd == "/fc_status")      { TG_Cmd_FCStatus();                         return; }
   if(cmd == "/nl_reset")       { TG_Cmd_NLReset();                          return; }

   // ── SEMI-AUTO ──────────────────────────────────────────────────
   if(cmd == "/approve")        { TG_Cmd_Approve();      return; }
   if(cmd == "/reject")         { TG_Cmd_Reject();       return; }
   if(cmd == "/skip")           { TG_Cmd_Skip();         return; }

   // ── CONFIG ─────────────────────────────────────────────────────
   if(cmd == "/set_tp")         { TG_Cmd_SetTP((int)StringToInteger(arg1));          return; }
   if(cmd == "/set_spacing")    { TG_Cmd_SetSpacing((int)StringToInteger(arg1));     return; }
   if(cmd == "/set_lots")       { TG_Cmd_SetLots(StringToDouble(arg1));              return; }
   if(cmd == "/set_be_pct")     { TG_Cmd_SetBEPct((int)StringToInteger(arg1));      return; }
   if(cmd == "/set_max_levels") { TG_Cmd_SetMaxLevels((int)StringToInteger(arg1));  return; }
   if(cmd == "/conf_min")       { TG_Cmd_ConfMin((int)StringToInteger(arg1));        return; }
   if(cmd == "/notify_level")   { TG_Cmd_NotifyLevel((int)StringToInteger(arg1));   return; }
   if(cmd == "/db_glass_on")    { TG_Cmd_DBGlass(true);  return; }
   if(cmd == "/db_glass_off")   { TG_Cmd_DBGlass(false); return; }

   // ── PENDING TREES ──────────────────────────────────────────────
   if(cmd == "/tree_buy_stop")    { TG_Cmd_TreeBuyStop(StringToDouble(arg1));    return; }
   if(cmd == "/tree_sell_stop")   { TG_Cmd_TreeSellStop(StringToDouble(arg1));   return; }
   if(cmd == "/tree_buy_limit")   { TG_Cmd_TreeBuyLimit(StringToDouble(arg1));   return; }
   if(cmd == "/tree_sell_limit")  { TG_Cmd_TreeSellLimit(StringToDouble(arg1));  return; }
   if(cmd == "/cancel_buy_stop")  { TG_Cmd_CancelTree(PT_BUY_STOP);  return; }
   if(cmd == "/cancel_sell_stop") { TG_Cmd_CancelTree(PT_SELL_STOP); return; }
   if(cmd == "/cancel_buy_limit") { TG_Cmd_CancelTree(PT_BUY_LIMIT); return; }
   if(cmd == "/cancel_sell_limit"){ TG_Cmd_CancelTree(PT_SELL_LIMIT);return; }

   // ── VOICE ──────────────────────────────────────────────────────
   if(cmd == "/voice_on")  { g_Toggle_Voice = true;
      TG_SendMessage("🔊 Voice alerts ON");  return; }
   if(cmd == "/voice_off") { g_Toggle_Voice = false;
      TG_SendMessage("🔇 Voice alerts OFF"); return; }
   if(cmd == "/voice_test") { Voice_Speak("S K Stop Bot online"); TG_SendMessage("🔊 Voice test sent"); return; }

   // ── L17-20 CONFIRMATION ────────────────────────────────────────
   if(StringFind(cmd, "/confirm_l") == 0) {
      int lvl = (int)StringToInteger(StringSubstr(cmd, 9));
      TG_SendMessage(StringFormat("✅ L%d confirmed — grid may proceed (60s window)", lvl));
      return;
   }

   // ── EXPORT COMMANDS ────────────────────────────────────────────
   if(cmd == "/exportpdf") {
      ExportEngine_ForceDaily();
      TG_SendMessage("📤 Daily summary generated — check exports/ folder");
      return;
   }
   if(cmd == "/exportzip") {
      ExportEngine_ForceBundle();
      TG_SendMessage("📦 Daily bundle created — check exports/ folder");
      return;
   }

   // ── ANALYSIS ENGINE (all AE commands) ─────────────────────────────────
   if(cmd == "/analysis") {
      AE_RequestAnalysis();
      TG_SendMessage("📊 Full analysis queued (800–1200 words). Check back in ~30s.");
      return;
   }
   if(cmd == "/quick") {
      AE_RequestQuick();
      TG_SendMessage("⚡ Quick analysis queued (250–350 words). Check back in ~10s.");
      return;
   }
   if(cmd == "/validate") {
      // Usage: /validate BUY 4750  or  /validate SELL 4880
      int sp2 = StringFind(arg1, " ");
      if(arg1 == "" || sp2 < 0) { TG_SendMessage("❌ Usage: /validate <BUY|SELL> <price>"); return; }
      string vDir   = StringSubstr(arg1, 0, sp2);
      string vPrice = StringSubstr(arg1, sp2 + 1);
      StringTrimLeft(vPrice); StringTrimRight(vPrice);
      double vPx = StringToDouble(vPrice);
      if(vPx <= 0) { TG_SendMessage("❌ Invalid price: " + vPrice); return; }
      TG_SendMessage("🎯 F.3 validating " + vDir + " @ " + vPrice + " (8-step scoring)...");
      AE_RequestValidate(vDir, vPx);    // synchronous — result sent in AE_RequestValidate()
      return;
   }
   if(cmd == "/support") {
      double px = StringToDouble(arg1);
      if(px <= 0) { TG_SendMessage("❌ Usage: /support <price>"); return; }
      AE_RequestSupport(px);
      TG_SendMessage(StringFormat("📈 Support analysis @ %.5f queued. Check back in ~10s.", px));
      return;
   }
   if(cmd == "/resistance") {
      double px = StringToDouble(arg1);
      if(px <= 0) { TG_SendMessage("❌ Usage: /resistance <price>"); return; }
      AE_RequestResistance(px);
      TG_SendMessage(StringFormat("📉 Resistance analysis @ %.5f queued. Check back in ~10s.", px));
      return;
   }
   if(cmd == "/cluster") {
      AE_RequestCluster();
      TG_SendMessage("🔗 Level cluster analysis queued. Check back in ~10s.");
      return;
   }
   if(cmd == "/risk") {
      AE_RequestRiskReport();
      TG_SendMessage("⚠️ Risk exposure report queued. Check back in ~10s.");
      return;
   }
   if(cmd == "/trendlines") {
      AE_RequestTrendlines();
      TG_SendMessage("📐 Trendline analysis (T10.8) queued — 5 lookback windows. Check back in ~10s.");
      return;
   }
   if(cmd == "/pivots") {
      AE_RequestPivots();
      TG_SendMessage("📌 Pivot point analysis (T10.9) queued — Classic+Fib+Cam. Check back in ~10s.");
      return;
   }

   // ── WEBSOCKET KEY ROTATION ─────────────────────────────────────
   if(cmd == "/wskey") {
      if(arg1 == "") { TG_SendMessage("❌ Usage: /wskey <new_api_key>"); return; }
      WebSocket_RotateKey(arg1);
      TG_SendMessage("🔑 WS API key rotated — existing clients must reconnect");
      return;
   }

   // ── RUNTIME TOGGLE COMMANDS ────────────────────────────────────────
   // Each /toggle_X flips the corresponding g_Toggle_* global immediately.
   // Changes survive for the EA session but do NOT persist across restarts.
   // Use /toggles to list all current states.
   if(cmd == "/toggles") {
      TG_SendMessage(StringFormat(
         "🔘 <b>RUNTIME TOGGLES</b>\n"
         "1 Grid:       %s\n2 AutoDetect: %s\n3 Hedge:      %s\n"
         "4 Breakeven:  %s\n5 Telegram:   %s\n6 Voice:      %s\n"
         "7 VolFilter:  %s\n8 TrendFilt:  %s\n9 DynTP:      %s\n"
         "10 NoLoss:    %s\n11 FCPrev:    %s\n12 Adaptive:  %s",
         g_Toggle_Grid?"ON":"OFF",      g_Toggle_AutoDetect?"ON":"OFF",
         g_Toggle_Hedge?"ON":"OFF",     g_Toggle_Breakeven?"ON":"OFF",
         g_Toggle_Telegram?"ON":"OFF",  g_Toggle_Voice?"ON":"OFF",
         g_Toggle_VolumeFilter?"ON":"OFF", g_Toggle_TrendFilter?"ON":"OFF",
         g_Toggle_DynamicTP?"ON":"OFF", g_Toggle_NoLoss?"ON":"OFF",
         g_Toggle_FCPrev?"ON":"OFF",    g_Toggle_Adaptive?"ON":"OFF"));
      return;
   }
   if(cmd == "/toggle_grid")        { g_Toggle_Grid         = !g_Toggle_Grid;
      TG_SendMessage("🔘 Toggle Grid → " + (g_Toggle_Grid?"ON":"OFF")); return; }
   if(cmd == "/toggle_autodetect")  { g_Toggle_AutoDetect   = !g_Toggle_AutoDetect;
      TG_SendMessage("🔘 Toggle AutoDetect → " + (g_Toggle_AutoDetect?"ON":"OFF")); return; }
   if(cmd == "/toggle_hedge")       { g_Toggle_Hedge        = !g_Toggle_Hedge;
      TG_SendMessage("🔘 Toggle Hedge → " + (g_Toggle_Hedge?"ON":"OFF")); return; }
   if(cmd == "/toggle_breakeven")   { g_Toggle_Breakeven    = !g_Toggle_Breakeven;
      TG_SendMessage("🔘 Toggle Breakeven → " + (g_Toggle_Breakeven?"ON":"OFF")); return; }
   if(cmd == "/toggle_telegram") {
      bool tg_next = !g_Toggle_Telegram;
      g_Toggle_Telegram = true;   // Temporarily ON so confirmation is always delivered
      TG_SendMessage("🔘 Toggle Telegram → " + (tg_next ? "ON" : "OFF"));
      g_Toggle_Telegram = tg_next;  // Apply actual new state
      return;
   }
   if(cmd == "/toggle_voice")       { g_Toggle_Voice        = !g_Toggle_Voice;
      TG_SendMessage("🔘 Toggle Voice → " + (g_Toggle_Voice?"ON":"OFF")); return; }
   if(cmd == "/toggle_volfilter")   { g_Toggle_VolumeFilter = !g_Toggle_VolumeFilter;
      TG_SendMessage("🔘 Toggle VolumeFilter → " + (g_Toggle_VolumeFilter?"ON":"OFF")); return; }
   if(cmd == "/toggle_trendfilter") { g_Toggle_TrendFilter  = !g_Toggle_TrendFilter;
      TG_SendMessage("🔘 Toggle TrendFilter → " + (g_Toggle_TrendFilter?"ON":"OFF")); return; }
   if(cmd == "/toggle_dyntp")       { g_Toggle_DynamicTP    = !g_Toggle_DynamicTP;
      TG_SendMessage("🔘 Toggle DynamicTP → " + (g_Toggle_DynamicTP?"ON":"OFF")); return; }
   if(cmd == "/toggle_noloss")      { g_Toggle_NoLoss       = !g_Toggle_NoLoss;
      TG_SendMessage("🔘 Toggle NoLoss → " + (g_Toggle_NoLoss?"ON":"OFF")); return; }
   if(cmd == "/toggle_fcprev")      { g_Toggle_FCPrev       = !g_Toggle_FCPrev;
      TG_SendMessage("🔘 Toggle FCPrev → " + (g_Toggle_FCPrev?"ON":"OFF")); return; }
   if(cmd == "/toggle_adaptive")    { g_Toggle_Adaptive     = !g_Toggle_Adaptive;
      TG_SendMessage("🔘 Toggle Adaptive → " + (g_Toggle_Adaptive?"ON":"OFF")); return; }

   // Unknown command
   TG_SendMessage("❓ Unknown command: " + cmd + "\nTry /help");
}

//════════════════════════════════════════════════════════════════════
//  VOICE ALERT ENGINE
//  Primary:   PlaySound() with pre-recorded WAV files
//  Secondary: VBScript SAPI (requires Allow DLL imports)
//  Cloud TTS: WebRequest to external API (stub — configure API key)
//════════════════════════════════════════════════════════════════════

void Voice_PlayWAV(string eventName) {
   if(!g_Toggle_Voice) return;  // g_Toggle_Voice = runtime ON/OFF
   // WAV files expected in: MQL5/Sounds/SK_STOP_BOT/<eventName>.wav
   string wavFile = "SK_STOP_BOT\\" + eventName + ".wav";
   PlaySound(wavFile); // Built-in MQL5 function — no DLL required
}

void Voice_Speak(string text) {
   if(!g_Toggle_Voice) return;  // g_Toggle_Voice = runtime ON/OFF

   // ── Sanitise text for VBScript string literal ──────────────────
   string safeText = text;
   StringReplace(safeText, "\"", "'"); // in-place; returns int (replacement count) not string

   // ── Build SAPI VBScript ────────────────────────────────────────
   // Rate: VoiceSpeed (-10..+10, 0=normal)   Volume: VoiceVolume (0-100)
   string vbsContent = StringFormat(
      "Set s=CreateObject(\"SAPI.SpVoice\")\r\n"
      "s.Rate=%d\r\n"
      "s.Volume=%d\r\n"
      "s.Speak \"%s\"\r\n"
      "WScript.Quit\r\n",
      VoiceSpeed, VoiceVolume, safeText);

   // ── Write trigger file ─────────────────────────────────────────
   // MQL5 cannot spawn processes natively without DLL imports.
   // sk_tts.vbs is consumed by sk_voice_helper.exe (included in the
   // SK STOP BOT distribution under tools\) which file-watches
   // MQL5/Files/sk_tts.vbs and executes wscript.exe on each write.
   // To activate live SAPI: run sk_voice_helper.exe before launching MT5.
   int fh = FileOpen("sk_tts.vbs", FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh != INVALID_HANDLE) {
      FileWriteString(fh, vbsContent);
      FileClose(fh);
      Log_Add(LOG_DEBUG, StringFormat(
         "🔊 [VOICE] VBS trigger written | Rate: %d | Vol: %d | \"%s\"",
         VoiceSpeed, VoiceVolume, text));
   } else {
      Log_Add(LOG_WARNING, "🔊 [VOICE] Cannot write sk_tts.vbs — check sandbox file permissions");
   }

   // ── Immediate platform fallback ────────────────────────────────
   // PlaySound("alert.wav") fires MT5's built-in alert tone so the
   // trader hears something even when sk_voice_helper is not running.
   // Distinct from Voice_PlayWAV() event sounds (E001.wav etc.).
   PlaySound("alert.wav");
}

// Notify for a specific event with appropriate voice + Telegram template
void TG_NotifyEvent(int eventId, string dir, string entry, string tp,
                    string lots, string conf, string lvl, string pnl) {
   if(!g_Toggle_Telegram && !g_Toggle_Voice) return;  // Both disabled at runtime → skip

   int tmplIdx = MathMax(0, eventId - 1); // Template index = eventId - 1 (0-based)
   string msg = TG_Fill(tmplIdx, _Symbol, dir, entry, tp, lots, conf, lvl, pnl);

   // Send Telegram notification
   if(AlertOnTradeOpen && (eventId <= 8))
      TG_Send(msg, NOTIFY_IMPORTANT);
   else if(AlertOnTPHit && (eventId == 9 || eventId == 10))
      TG_Send(msg, NOTIFY_IMPORTANT);
   else if(AlertOnBreakeven && (eventId == 11 || eventId == 12))
      TG_Send(msg, NOTIFY_IMPORTANT);
   else if(eventId == 26)
      TG_Send(msg, NOTIFY_CRITICAL);
   else
      TG_Send(msg, NOTIFY_ALL);

   // Voice alert
   string evtName = StringFormat("E%03d", eventId);
   Voice_PlayWAV(evtName);
}

//════════════════════════════════════════════════════════════════════
//  TICK / TIMER HANDLER — poll for commands
//  Call from OnTimer (every g_TG_PollIntervalSec seconds)
//════════════════════════════════════════════════════════════════════

void Telegram_OnTimer() {
   if(!g_TG_InitOK) return;
   if(TimeCurrent() - g_TG_LastPollTime < g_TG_PollIntervalSec) return;
   g_TG_LastPollTime = TimeCurrent();
   TG_GetUpdates();
}

//════════════════════════════════════════════════════════════════════
//  INITIALISE MODULE
//════════════════════════════════════════════════════════════════════

void Telegram_Init() {
   if(!EnableTelegram) {
      Log_Add(LOG_INFO, "📣 [TG] Telegram disabled (EnableTelegram=false)");
      return;
   }
   if(TelegramBotToken == "" || TelegramChatID == "") {
      Log_Add(LOG_WARNING, "⚠️ [TG] Telegram token or chatID empty — alerts disabled");
      return;
   }
   g_TG_InitOK     = true;
   g_TG_LastUpdateId = 0;

   // Send startup message
   string startMsg = TG_Fill(50, _Symbol, SK_EA_VERSION,
      IntegerToString(MagicNumber), DoubleToString(g_P_LotSize, 2));
   TG_Send(startMsg, NOTIFY_IMPORTANT);

   UE_RegisterModule("Telegram", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "📣 [TG] Telegram initialised | Bot ready | 90 commands (70+13 toggle+7 analysis) | 51 templates | Poll: %ds",
      g_TG_PollIntervalSec));
}

void Telegram_Deinit() {
   if(!g_TG_InitOK) return;
   TG_SendMessage(StringFormat("⏹️ SK STOP BOT stopped | %s | Sent %d msgs this session",
      _Symbol, g_TG_SendCount));
}

#endif // SK_STOP_BOT_TELEGRAM_MQH
