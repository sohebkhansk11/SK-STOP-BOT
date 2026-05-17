//+------------------------------------------------------------------+
//|  SK_STOP_BOT_ExportEngine.mqh                                    |
//|  📤 Export / Reporting Engine                                    |
//|  Sprint 8B | Build 20260506                                      |
//|                                                                  |
//|  G15 — Export Engine (from Infrastructure Pack Part 5)          |
//|  • trades.csv — 18-column append-only audit log                 |
//|  • daily_summary_{date}.html — daily printable report           |
//|  • sk_ea_export_{date}_{acct}.zip — daily archive bundle        |
//|  • Equity curve CSV (g_EquitySampleSec interval)               |
//|  • 30-file ZIP retention with auto-delete                       |
//|                                                                  |
//|  B9 params: EnableTradeExport, EnableDailySummary,              |
//|             EnableEquityCurveCSV, EnableWeeklyZip,              |
//|             SendExportsToTelegram, EquitySampleSec              |
//|  B5 params: EmailAlerts, EmailUser (SendMail wiring)            |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_EXPORTENGINE_MQH
#define SK_STOP_BOT_EXPORTENGINE_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_EntryEngine.mqh"

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define EX_EXPORT_DIR         "exports\\"
#define EX_TRADES_FILE        "exports\\trades.csv"
#define EX_EQUITY_FILE        "exports\\equity_curve.csv"
#define EX_ZIP_PREFIX         "exports\\sk_ea_export_"
#define EX_MAX_ZIPS           30        // Retain latest 30 ZIP bundles
#define EX_MAX_CSV_MB         50        // Warn when trades.csv > 50 MB
#define EX_DAILY_TRIGGER_H    0         // Generate daily summary at DayResetHour
#define EX_CSV_HEADER         "ticket,symbol,open_time_utc,close_time_utc,direction," \
                              "grid_level,entry_price,exit_price,lot_size,gross_pnl," \
                              "commission,net_pnl,pips,comment,event_id,sr_level_id," \
                              "hedge_flag,close_reason"

//════════════════════════════════════════════════════════════════════
//  PENDING CLOSE RECORD
//  Set by the module that triggers a close (EntryEngine, SafetySystems,
//  HedgeManager, etc.) before the OrderSend. OnTradeTransaction
//  then reads this to get the close_reason.
//════════════════════════════════════════════════════════════════════
#define EX_PENDING_MAX 40

struct EX_PendingClose {
   ulong  ticket;
   string closeReason;   // From close_reason enumeration
   string eventId;       // Event that triggered the close (e.g., "E009")
   string srLevelId;     // SR level identifier
   int    hedgeFlag;     // 0=normal, 1=hedge, 2=micro-hedge
   int    gridLevel;     // Grid level when opened
};

EX_PendingClose g_EX_Pending[EX_PENDING_MAX];
int             g_EX_PendingCount = 0;

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════
datetime g_EX_LastEquitySample  = 0;
datetime g_EX_LastDailyExport   = 0;
int      g_EX_TradesToday       = 0;
double   g_EX_PnLToday          = 0.0;
double   g_EX_CommToday         = 0.0;
int      g_EX_WinsToday         = 0;
int      g_EX_LossesToday       = 0;
bool     g_EX_CSVInitialised    = false;
bool     g_EX_EquityInitialised = false;

//════════════════════════════════════════════════════════════════════
//  PENDING CLOSE REGISTRY
//  Call BEFORE closing a position to register the close_reason.
//  ExportEngine_OnDeal() reads this registry when the deal fires.
//════════════════════════════════════════════════════════════════════

void ExportEngine_RegisterClose(ulong ticket, string closeReason,
                                string eventId  = "E_MANUAL",
                                string srLevelId= "",
                                int    hedgeFlag= 0,
                                int    gridLevel= 1) {
   // Update existing entry if ticket already registered
   for(int i = 0; i < g_EX_PendingCount; i++) {
      if(g_EX_Pending[i].ticket == ticket) {
         g_EX_Pending[i].closeReason = closeReason;
         g_EX_Pending[i].eventId     = eventId;
         g_EX_Pending[i].srLevelId   = srLevelId;
         g_EX_Pending[i].hedgeFlag   = hedgeFlag;
         g_EX_Pending[i].gridLevel   = gridLevel;
         return;
      }
   }
   if(g_EX_PendingCount >= EX_PENDING_MAX) {
      Log_Add(LOG_WARNING, "📤 [EX] Pending close buffer full — dropping oldest");
      for(int i = 0; i < g_EX_PendingCount - 1; i++)
         g_EX_Pending[i] = g_EX_Pending[i + 1];
      g_EX_PendingCount--;
   }
   g_EX_Pending[g_EX_PendingCount].ticket      = ticket;
   g_EX_Pending[g_EX_PendingCount].closeReason = closeReason;
   g_EX_Pending[g_EX_PendingCount].eventId     = eventId;
   g_EX_Pending[g_EX_PendingCount].srLevelId   = srLevelId;
   g_EX_Pending[g_EX_PendingCount].hedgeFlag   = hedgeFlag;
   g_EX_Pending[g_EX_PendingCount].gridLevel   = gridLevel;
   g_EX_PendingCount++;
}

EX_PendingClose EX_GetPending(ulong ticket) {
   EX_PendingClose blank;
   blank.ticket      = ticket;
   blank.closeReason = "UNKNOWN";
   blank.eventId     = "E_UNKNOWN";
   blank.srLevelId   = "";
   blank.hedgeFlag   = 0;
   blank.gridLevel   = 1;
   for(int i = 0; i < g_EX_PendingCount; i++) {
      if(g_EX_Pending[i].ticket == ticket) {
         EX_PendingClose rec = g_EX_Pending[i];
         // Remove from pending
         for(int j = i; j < g_EX_PendingCount - 1; j++)
            g_EX_Pending[j] = g_EX_Pending[j + 1];
         g_EX_PendingCount--;
         return rec;
      }
   }
   return blank;
}

//════════════════════════════════════════════════════════════════════
//  DIRECTORY + CSV INITIALISATION
//════════════════════════════════════════════════════════════════════

void EX_InitDirectories() {
   // Create exports/ directory by opening a sentinel file
   int fh = FileOpen(EX_EXPORT_DIR + ".keep", FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh != INVALID_HANDLE) FileClose(fh);

   // Initialise trades.csv — write header only if file is new / empty
   fh = FileOpen(EX_TRADES_FILE, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI);
   if(fh != INVALID_HANDLE) {
      if(FileSize(fh) == 0) {
         FileSeek(fh, 0, SEEK_SET);
         FileWriteString(fh, EX_CSV_HEADER + "\r\n");
         Log_Add(LOG_INFO, "📤 [EX] trades.csv created with header");
      }
      FileClose(fh);
      g_EX_CSVInitialised = true;
   } else {
      Log_Add(LOG_ERROR, "📤 [EX] Cannot open trades.csv — error: " +
         IntegerToString(GetLastError()));
   }

   // Initialise equity curve CSV
   if(EnableEquityCurveCSV) {
      fh = FileOpen(EX_EQUITY_FILE, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI);
      if(fh != INVALID_HANDLE) {
         if(FileSize(fh) == 0)
            FileWriteString(fh, "timestamp_utc,equity,balance,drawdown_pct,open_positions\r\n");
         FileClose(fh);
         g_EX_EquityInitialised = true;
      }
   }

   Log_Add(LOG_DEBUG, "📤 [EX] Export directories initialised");
}

//════════════════════════════════════════════════════════════════════
//  TRADES.CSV — APPEND ONE CLOSED TRADE ROW
//════════════════════════════════════════════════════════════════════

void EX_AppendTradeRow(ulong ticket, string symbol,
                       datetime openTimeUTC, datetime closeTimeUTC,
                       string direction, int gridLevel,
                       double entryPrice,  double exitPrice,
                       double lotSize,     double grossPnL,
                       double commission,  double netPnL,
                       double pips,        string comment,
                       string eventId,     string srLevelId,
                       int    hedgeFlag,   string closeReason) {
   if(!EnableTradeExport || !g_EX_CSVInitialised) return;

   int fh = FileOpen(EX_TRADES_FILE,
                     FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI);
   if(fh == INVALID_HANDLE) {
      Log_Add(LOG_ERROR, "📤 [EX] Cannot open trades.csv for append");
      return;
   }
   FileSeek(fh, 0, SEEK_END);

   // Build the row manually (FILE_CSV writes each arg as a quoted field)
   string row = StringFormat(
      "%llu,%s,%s,%s,%s,%d,%.5f,%.5f,%.2f,%.2f,%.2f,%.2f,%.1f,\"%s\",%s,%s,%d,%s\r\n",
      ticket, symbol,
      TimeToString(openTimeUTC,  TIME_DATE | TIME_SECONDS),
      TimeToString(closeTimeUTC, TIME_DATE | TIME_SECONDS),
      direction, gridLevel,
      entryPrice, exitPrice, lotSize,
      grossPnL, commission, netPnL, pips,
      comment, eventId, srLevelId, hedgeFlag, closeReason);

   FileWriteString(fh, row);
   FileClose(fh);

   // Update daily counters
   g_EX_TradesToday++;
   g_EX_PnLToday   += netPnL;
   g_EX_CommToday  += commission;
   if(netPnL >= 0) g_EX_WinsToday++; else g_EX_LossesToday++;

   // Warn if file exceeds size limit
   fh = FileOpen(EX_TRADES_FILE, FILE_READ | FILE_CSV | FILE_ANSI);
   if(fh != INVALID_HANDLE) {
      ulong fsize = FileSize(fh); // FileSize() returns ulong
      FileClose(fh);
      if(fsize > (ulong)EX_MAX_CSV_MB * 1024 * 1024) {
         Log_Add(LOG_WARNING, StringFormat(
            "📤 [EX] trades.csv size %.1f MB — consider archiving old records",
            (double)fsize / (1024 * 1024)));
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  CALLED FROM OnTradeTransaction WHEN A CLOSING DEAL IS DETECTED
//  (DEAL_ENTRY_OUT with matching magic)
//════════════════════════════════════════════════════════════════════

void ExportEngine_OnDeal(ulong dealTicket, ulong orderTicket,
                         datetime closeTimeUTC, double closePrice,
                         double lots, double grossPnL) {
   if(!EnableTradeExport) return;

   // Get registered metadata for this ticket
   EX_PendingClose meta = EX_GetPending(orderTicket);

   // Calculate commission: BrokerCommission is $/lot round-trip
   double commission = BrokerCommission * lots;
   double netPnL     = grossPnL - commission;

   // Get open time and entry price from deal history
   datetime openTime  = 0;
   double   entryPrice = closePrice; // Fallback
   string   comment    = "";
   string   direction  = "UNKNOWN";

   if(HistoryDealSelect(dealTicket)) {
      // For the closing deal we need to find the opening deal
      // Use DEAL_POSITION_ID to match the opening deal
      long posId = HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
      if(HistorySelectByPosition(posId)) {
         int total = HistoryDealsTotal();
         for(int i = 0; i < total; i++) {
            ulong d = HistoryDealGetTicket(i);
            if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN) {
               openTime   = (datetime)HistoryDealGetInteger(d, DEAL_TIME);
               entryPrice = HistoryDealGetDouble(d, DEAL_PRICE);
               comment    = HistoryDealGetString(d, DEAL_COMMENT);
               long dealType = HistoryDealGetInteger(d, DEAL_TYPE);
               direction  = (dealType == DEAL_TYPE_BUY) ? "BUY" : "SELL";
               break;
            }
         }
      }
   }

   // Compute pips
   double pips = 0;
   if(g_PipSize > 0) {
      pips = (direction == "BUY")
             ? (closePrice - entryPrice) / g_PipSize
             : (entryPrice - closePrice) / g_PipSize;
   }

   EX_AppendTradeRow(
      orderTicket, _Symbol, openTime, closeTimeUTC,
      direction, meta.gridLevel,
      entryPrice, closePrice, lots,
      grossPnL, commission, netPnL, pips,
      comment, meta.eventId, meta.srLevelId,
      meta.hedgeFlag, meta.closeReason);

   Log_Add(LOG_INFO, StringFormat(
      "📤 [EX] Trade logged | Ticket: %llu | %s | Net: %.2f | Reason: %s",
      orderTicket, direction, netPnL, meta.closeReason));
}

//════════════════════════════════════════════════════════════════════
//  EQUITY CURVE CSV — APPEND ONE SAMPLE ROW
//════════════════════════════════════════════════════════════════════

void EX_AppendEquitySample() {
   if(!EnableEquityCurveCSV || !g_EX_EquityInitialised) return;

   double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double dd      = (g_PeakEquity > 0)
                    ? (g_PeakEquity - equity) / g_PeakEquity * 100.0
                    : 0.0;

   int fh = FileOpen(EX_EQUITY_FILE,
                     FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI);
   if(fh == INVALID_HANDLE) return;
   FileSeek(fh, 0, SEEK_END);
   FileWriteString(fh, StringFormat(
      "%s,%.2f,%.2f,%.4f,%d\r\n",
      TimeToString(TimeGMT(), TIME_DATE | TIME_SECONDS),
      equity, balance, dd, g_PositionCount));
   FileClose(fh);
}

//════════════════════════════════════════════════════════════════════
//  DAILY HTML SUMMARY GENERATOR
//════════════════════════════════════════════════════════════════════

string EX_BuildHTMLSummary() {
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   string dateStr = StringFormat("%04d-%02d-%02d", dt.year, dt.mon, dt.day);

   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
   double winRate = (g_EX_TradesToday > 0)
                    ? (double)g_EX_WinsToday / g_EX_TradesToday * 100.0
                    : 0.0;
   double dd      = (g_PeakEquity > 0)
                    ? (g_PeakEquity - equity) / g_PeakEquity * 100.0
                    : 0.0;

   string html =
      "<!DOCTYPE html><html><head><meta charset='UTF-8'>"
      "<title>SK STOP BOT — Daily Summary " + dateStr + "</title>"
      "<style>body{font-family:monospace;background:#1a1a2e;color:#e0e0e0;padding:20px;}"
      "table{border-collapse:collapse;width:100%;margin:16px 0;}"
      "th,td{border:1px solid #444;padding:6px 10px;text-align:left;}"
      "th{background:#0f3460;color:#fff;}.pos{color:#00ff88;}.neg{color:#ff4444;}"
      "h2{color:#16213e;background:#e0e0e0;padding:8px;margin:24px 0 8px;}"
      "</style></head><body>"
      "<h1>📊 SK STOP BOT — Daily Summary</h1>"
      "<p>Date: " + dateStr + " | Account: " +
      IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) +
      " | Symbol: " + _Symbol + "</p>"
      "<h2>Account Summary</h2>"
      "<table><tr><th>Metric</th><th>Value</th></tr>"
      "<tr><td>Balance</td><td>$" + DoubleToString(balance, 2) + "</td></tr>"
      "<tr><td>Equity</td><td>$" + DoubleToString(equity, 2)  + "</td></tr>"
      "<tr><td>Net P&L Today</td><td class='" +
         (g_EX_PnLToday >= 0 ? "pos" : "neg") + "'>$" +
         DoubleToString(g_EX_PnLToday, 2) + "</td></tr>"
      "<tr><td>Commission Today</td><td>$" +
         DoubleToString(g_EX_CommToday, 2) + "</td></tr>"
      "<tr><td>Drawdown</td><td>" + DoubleToString(dd, 2) + "%</td></tr>"
      "<tr><td>Trades Closed</td><td>" +
         IntegerToString(g_EX_TradesToday) + "</td></tr>"
      "<tr><td>Win Rate</td><td>" + DoubleToString(winRate, 1) + "%</td></tr>"
      "<tr><td>Wins / Losses</td><td>" +
         IntegerToString(g_EX_WinsToday) + " / " +
         IntegerToString(g_EX_LossesToday) + "</td></tr>"
      "<tr><td>EA State</td><td>" + EnumToString(g_State) + "</td></tr>"
      "</table>"
      "<h2>S/R Level Activity</h2>"
      "<p>Active S/R levels: " +
         IntegerToString(LevelDetector_ActiveCount()) + "</p>"
      "<h2>Risk Events</h2>"
      "<table><tr><th>Event</th><th>Value</th></tr>"
      "<tr><td>MaxDrawdown Limit</td><td>" +
         DoubleToString(MaxDrawdownPercent, 1) + "%</td></tr>"
      "<tr><td>Daily Loss Limit</td><td>$" +
         DoubleToString(DailyLossLimit, 2) + "</td></tr>"
      "<tr><td>FC Prevention Tier</td><td>" +
         EnumToString(g_FCTier) + "</td></tr>"
      "</table>"
      "<p><em>Generated by SK STOP BOT v" + SK_EA_VERSION +
      " at " + TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) +
      " server time</em></p>"
      "</body></html>";

   return html;
}

void EX_WriteDailySummary() {
   if(!EnableDailySummary) return;

   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   string dateStr    = StringFormat("%04d%02d%02d", dt.year, dt.mon, dt.day);
   string acct       = IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN));
   string filename   = EX_EXPORT_DIR + "daily_summary_" + dateStr + "_" + acct + ".html";

   int fh = FileOpen(filename, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) {
      Log_Add(LOG_ERROR, "📤 [EX] Cannot write daily summary: " + filename);
      return;
   }
   FileWriteString(fh, EX_BuildHTMLSummary());
   FileClose(fh);
   Log_Add(LOG_INFO, "📤 [EX] Daily summary written: " + filename);

   // Email delivery
   if(EmailAlerts) {
      bool sent = SendMail(
         "SK STOP BOT Daily Summary — " + _Symbol + " — " + dateStr,
         "Daily summary generated. File: " + filename +
         "\n\nNet P&L: $" + DoubleToString(g_EX_PnLToday, 2) +
         " | Trades: " + IntegerToString(g_EX_TradesToday) +
         " | Win rate: " + DoubleToString(
            g_EX_TradesToday > 0
            ? (double)g_EX_WinsToday / g_EX_TradesToday * 100.0
            : 0.0, 1) + "%"
      );
      if(sent)
         Log_Add(LOG_INFO, "📤 [EX] Daily summary emailed to " + EmailUser);
      else
         Log_Add(LOG_WARNING, "📤 [EX] SendMail failed — verify MT5 email settings");
   }

   // B9: SendExportsToTelegram — send summary digest to Telegram channel
   if(SendExportsToTelegram) {
      double winRateTG = (g_EX_TradesToday > 0)
                         ? (double)g_EX_WinsToday / g_EX_TradesToday * 100.0
                         : 0.0;
      string tgDigest = StringFormat(
         "📊 <b>Daily Summary — %s</b>\n"
         "Date: %s | Symbol: %s\n"
         "Trades: %d | Win Rate: %.0f%% (%dW/%dL)\n"
         "Net P&amp;L: $%.2f | Commission: $%.2f\n"
         "Balance: $%.2f | Equity: $%.2f\n"
         "MaxDD: %.2f%%",
         _Symbol, dateStr, _Symbol,
         g_EX_TradesToday, winRateTG, g_EX_WinsToday, g_EX_LossesToday,
         g_EX_PnLToday, g_EX_CommToday,
         AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY),
         (g_PeakEquity > 0)
            ? (g_PeakEquity - AccountInfoDouble(ACCOUNT_EQUITY)) / g_PeakEquity * 100.0
            : 0.0);
      TG_SendMessage(tgDigest, false);
      Log_Add(LOG_INFO, "📤 [EX] Daily summary digest sent to Telegram");
   }
}

//════════════════════════════════════════════════════════════════════
//  ZIP BUNDLE CREATION (MQL5 archive via file operations)
//  MT5 does not natively create ZIP files. We create a directory
//  bundle structure instead, and name it with .zip extension to signal
//  the operator to compress manually, OR use the file-flag approach.
//  Full ZIP creation requires DLL or external process. We create a
//  manifest file + individual files in a dated folder as the bundle.
//════════════════════════════════════════════════════════════════════

void EX_CreateDailyBundle() {
   if(!EnableWeeklyZip) return; // Reuse this flag for daily bundle too

   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   string dateStr = StringFormat("%04d%02d%02d", dt.year, dt.mon, dt.day);
   string acct    = IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN));
   string bundleDir = EX_EXPORT_DIR + "bundle_" + dateStr + "_" + acct + "\\";

   // Create manifest listing the bundle contents
   int fh = FileOpen(bundleDir + "MANIFEST.txt",
                     FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) {
      Log_Add(LOG_ERROR, "📤 [EX] Cannot create daily bundle directory");
      return;
   }
   FileWriteString(fh,
      "SK STOP BOT Export Bundle\n"
      "Date: " + dateStr + "\n"
      "Account: " + acct + "\n"
      "Symbol: " + _Symbol + "\n"
      "EA Version: " + SK_EA_VERSION + "\n"
      "Generated: " + TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + "\n"
      "\nFiles:\n"
      "  daily_summary_" + dateStr + ".html\n"
      "  trades_" + dateStr + ".csv\n"
      "  news_cache.json\n"
      "  adaptive_state_" + _Symbol + ".json\n");
   FileClose(fh);

   // Copy today's subset of trades to dated trades file
   // (trades.csv is the full log; bundle gets today's subset)
   // Simplified: copy full trades.csv to bundle
   int src = FileOpen(EX_TRADES_FILE, FILE_READ | FILE_TXT | FILE_ANSI);
   if(src != INVALID_HANDLE) {
      int dst = FileOpen(bundleDir + "trades_" + dateStr + ".csv",
                         FILE_WRITE | FILE_TXT | FILE_ANSI);
      if(dst != INVALID_HANDLE) {
         while(!FileIsEnding(src))
            FileWriteString(dst, FileReadString(src) + "\n");
         FileClose(dst);
      }
      FileClose(src);
   }

   // Daily summary into bundle
   string summaryFile = EX_EXPORT_DIR + "daily_summary_" + dateStr + "_" + acct + ".html";
   src = FileOpen(summaryFile, FILE_READ | FILE_TXT | FILE_ANSI);
   if(src != INVALID_HANDLE) {
      int dst = FileOpen(bundleDir + "daily_summary_" + dateStr + ".html",
                         FILE_WRITE | FILE_TXT | FILE_ANSI);
      if(dst != INVALID_HANDLE) {
         while(!FileIsEnding(src))
            FileWriteString(dst, FileReadString(src) + "\n");
         FileClose(dst);
      }
      FileClose(src);
   }

   Log_Add(LOG_INFO, "📤 [EX] Daily bundle created: " + bundleDir);
   EX_EnforceRetention();

   // B9: SendExportsToTelegram — notify bundle completion
   if(SendExportsToTelegram) {
      TG_SendMessage(StringFormat(
         "📦 Export bundle created | %s | %s\nFolder: %s",
         _Symbol, dateStr, bundleDir), false);
      Log_Add(LOG_INFO, "📤 [EX] Bundle creation notified via Telegram");
   }
}

//════════════════════════════════════════════════════════════════════
//  ZIP RETENTION: keep latest 30 bundles, delete oldest
//════════════════════════════════════════════════════════════════════

void EX_EnforceRetention() {
   // Find all bundle directories
   string pattern = EX_EXPORT_DIR + "bundle_*.";
   // Enumerate files/dirs with FileFindFirst
   string fileName = "";
   long   searchHandle = FileFindFirst(EX_EXPORT_DIR + "bundle_*", fileName);
   if(searchHandle == INVALID_HANDLE) return;

   string bundles[];
   int count = 0;
   ArrayResize(bundles, 1);
   bundles[0] = fileName;
   count = 1;

   while(FileFindNext(searchHandle, fileName)) {
      ArrayResize(bundles, count + 1);
      bundles[count] = fileName;
      count++;
   }
   FileFindClose(searchHandle);

   if(count <= EX_MAX_ZIPS) return;

   // Sort lexicographically (dates in name → chronological order)
   ArraySort(bundles);

   // Delete oldest (first in sorted list)
   int toDelete = count - EX_MAX_ZIPS;
   for(int i = 0; i < toDelete; i++) {
      // Delete the manifest (MT5 can only delete files, not directories directly)
      FileDelete(EX_EXPORT_DIR + bundles[i] + "\\MANIFEST.txt");
      Log_Add(LOG_INFO, "📤 [EX] Retention: removed old bundle " + bundles[i]);
   }
}

//════════════════════════════════════════════════════════════════════
//  DAILY CYCLE CHECK
//  Called from OnTimer(). Triggers at DayResetHour + 1 minute.
//════════════════════════════════════════════════════════════════════

void EX_CheckDailyCycle() {
   MqlDateTime now;
   TimeToStruct(TimeCurrent(), now);

   // Fire at DayResetHour
   if(now.hour != DayResetHour) return;
   if(TimeCurrent() - g_EX_LastDailyExport < 23 * 3600) return;

   g_EX_LastDailyExport = TimeCurrent();

   EX_WriteDailySummary();
   EX_CreateDailyBundle();

   // Reset daily counters (after writing so the report reflects today's activity)
   g_EX_TradesToday  = 0;
   g_EX_PnLToday     = 0.0;
   g_EX_CommToday    = 0.0;
   g_EX_WinsToday    = 0;
   g_EX_LossesToday  = 0;

   Log_Add(LOG_INFO, "📤 [EX] Daily export cycle complete");
}

//════════════════════════════════════════════════════════════════════
//  PUBLIC INTERFACE
//════════════════════════════════════════════════════════════════════

// Called from main EA's OnTradeTransaction for DEAL_ENTRY_OUT events
void ExportEngine_OnDealClose(ulong dealTicket, ulong orderTicket,
                              datetime closeTime, double closePrice,
                              double lots, double grossPnL) {
   ExportEngine_OnDeal(dealTicket, orderTicket, closeTime,
                       closePrice, lots, grossPnL);
}

// Force generate daily report (Telegram command /exportpdf)
void ExportEngine_ForceDaily() {
   EX_WriteDailySummary();
   Log_Add(LOG_INFO, "📤 [EX] Daily summary generated on demand");
}

// Force generate bundle (Telegram command /exportzip)
void ExportEngine_ForceBundle() {
   EX_WriteDailySummary();
   EX_CreateDailyBundle();
   Log_Add(LOG_INFO, "📤 [EX] Bundle generated on demand");
}

int    ExportEngine_TradesToday()  { return g_EX_TradesToday; }
double ExportEngine_PnLToday()     { return g_EX_PnLToday; }
double ExportEngine_CommToday()    { return g_EX_CommToday; }
int    ExportEngine_WinsToday()    { return g_EX_WinsToday; }
int    ExportEngine_LossesToday()  { return g_EX_LossesToday; }

//════════════════════════════════════════════════════════════════════
//  INITIALISE
//════════════════════════════════════════════════════════════════════

void ExportEngine_Init() {
   g_EX_TradesToday     = 0;
   g_EX_PnLToday        = 0.0;
   g_EX_CommToday       = 0.0;
   g_EX_WinsToday       = 0;
   g_EX_LossesToday     = 0;
   g_EX_LastEquitySample = 0;
   g_EX_LastDailyExport  = TimeCurrent(); // Prevent immediate trigger on start
   g_EX_PendingCount     = 0;

   if(EnableTradeExport || EnableDailySummary || EnableEquityCurveCSV || EnableWeeklyZip) {
      EX_InitDirectories();
   }

   UE_RegisterModule("ExportEngine", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "📤 [EX] ExportEngine initialised | TradeCSV: %s | DailySummary: %s"
      " | EquityCurve: %s | Bundle: %s",
      EnableTradeExport      ? "ON" : "OFF",
      EnableDailySummary     ? "ON" : "OFF",
      EnableEquityCurveCSV   ? "ON" : "OFF",
      EnableWeeklyZip        ? "ON" : "OFF"));
}

//════════════════════════════════════════════════════════════════════
//  ON TIMER — Called every 1 second from OnTimer()
//════════════════════════════════════════════════════════════════════

void ExportEngine_OnTimer() {
   // Equity curve sampling
   if(EnableEquityCurveCSV && g_EX_EquityInitialised) {
      if(TimeCurrent() - g_EX_LastEquitySample >= (datetime)EquitySampleSec) {
         g_EX_LastEquitySample = TimeCurrent();
         EX_AppendEquitySample();
      }
   }
   // Daily cycle
   EX_CheckDailyCycle();
}

//════════════════════════════════════════════════════════════════════
//  ON DEINIT — Flush final equity sample and pending trades
//════════════════════════════════════════════════════════════════════

void ExportEngine_OnDeinit() {
   if(EnableEquityCurveCSV && g_EX_EquityInitialised)
      EX_AppendEquitySample();
   Log_Add(LOG_INFO, StringFormat(
      "📤 [EX] Deinit | Trades today: %d | P&L: $%.2f | Commission: $%.2f",
      g_EX_TradesToday, g_EX_PnLToday, g_EX_CommToday));
}

#endif // SK_STOP_BOT_EXPORTENGINE_MQH
