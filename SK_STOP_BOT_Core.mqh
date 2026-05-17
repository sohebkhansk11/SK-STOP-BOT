//+------------------------------------------------------------------+
//|  SK_STOP_BOT_Core.mqh                                            |
//|  🧠 Layer 0 — Enums · Structs · Constants · Update Engine        |
//|  SK STOP BOT  |  Strategy Foundation v5.0                        |
//|  ⚡ Future-proof: patch injection without full recompile          |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_CORE_MQH
#define SK_STOP_BOT_CORE_MQH

//════════════════════════════════════════════════════════════════════
//  VERSION REGISTRY  —  Update Engine seed values
//════════════════════════════════════════════════════════════════════
#define SK_EA_NAME            "SK STOP BOT"
#define SK_EA_VERSION         "5.0.0"
#define SK_EA_BUILD           20260419
#define SK_EA_AUTHOR          "SK Strategy Foundation"
#define SK_PATCH_FOLDER       "SK_STOP_BOT\\patches\\"
#define SK_DATA_FOLDER        "SK_STOP_BOT\\"
#define SK_MAX_MODULES        32
#define SK_MAX_GRID_LEVELS    20
#define SK_MAX_SR_LEVELS      50
#define SK_MAX_NEWS_EVENTS    100
#define SK_MAX_HISTORY        500
#define SK_MAX_PENDING_TREES  4

// Semi-Auto approval window — must be visible to SignalGenerator (included before SafetySystems)
#ifndef SS_SEMI_AUTO_EXPIRY_SEC
#define SS_SEMI_AUTO_EXPIRY_SEC  300   // Semi-Auto suggestion expires after 300s (5 min)
#endif

//════════════════════════════════════════════════════════════════════
//  ENUMS
//════════════════════════════════════════════════════════════════════

enum ENUM_SK_LOT_METHOD {
   LOT_FIXED        = 0,  // 📌 Fixed lot size
   LOT_RISK_BASED   = 1,  // 📊 Risk % of balance
   LOT_BALANCE      = 2,  // 💰 Balance multiplier
   LOT_ATR_DYNAMIC  = 3,  // 📈 ATR-scaled dynamic (higher ATR → smaller lots)
   LOT_AI_BASED     = 4   // 🤖 AI/Confidence-scaled (balanceFactor × confidenceRatio)
};

// Spread category presets — determines MaxSpread default for broker type
// Canonical: ENUM_SPREAD_CATEGORY (Doc4 L2-02, verified plan Doc6)
enum ENUM_SPREAD_CATEGORY {
   SPREAD_MAJOR   = 0,  // Major pairs (EUR/USD, GBP/USD) — Default MaxSpread = 5 pips
   SPREAD_MINOR   = 1,  // Minor pairs (AUD/JPY, NZD/USD) — Default MaxSpread = 10 pips
   SPREAD_EXOTIC  = 2,  // Exotic pairs — Default MaxSpread = 40 pips
   SPREAD_CUSTOM  = 3   // User-defined 0–50 pips (reads MaxSpread input directly)
};

enum ENUM_SK_TRADE_DIR {
   DIR_BUY  = 0,
   DIR_SELL = 1,
   DIR_NONE = -1
};

enum ENUM_SK_MARKET_REGIME {
   REGIME_BULL_TREND  = 0,  // 📈 EMA20 > EMA50 aligned up
   REGIME_BEAR_TREND  = 1,  // 📉 EMA20 < EMA50 aligned down
   REGIME_RANGING     = 2,  // ↔️ EMA within ±50 pips
   REGIME_VOLATILE    = 3   // ⚡ ATR > 150% of 30d avg
};

enum ENUM_SK_SESSION {
   SESSION_ASIAN    = 0,  // 🌏 00:00–09:00 UTC
   SESSION_LONDON   = 1,  // 🇬🇧 08:00–17:00 UTC
   SESSION_NEW_YORK = 2,  // 🗽 13:00–22:00 UTC
   SESSION_OVERLAP  = 3,  // ⚡ London-NY 13:00–17:00
   SESSION_DEAD     = 4   // 💤 22:00–00:00 UTC
};

enum ENUM_SK_STATE {
   S0_INIT           = 0,  // 🔄 Initialising
   S1_IDLE           = 1,  // ⏸️  Ready, no signal
   S2_SIGNAL_DETECT  = 2,  // 🔍 Signal scanning
   S3_ACTIVE_TRADING = 3,  // ✅ Grid active
   S4_HEDGE_ACTIVE   = 4,  // 🛡️ Hedge running
   S5_RECOVERY       = 5,  // 🔧 Micro recovery
   S6_SAFETY_FREEZE  = 6,  // 🟠 Entry blocked
   S7_SAFETY_PAUSED  = 7,  // ⏹️  Session/news pause
   S8_EMERGENCY      = 8   // 🚨 Hard stop
};

enum ENUM_SK_FC_TIER {
   FC_WATCH      = 0,  // 💛 Margin < 500% — double monitoring frequency (no entry block)
   FC_FREEZE     = 1,  // 🟠 Margin < 300% — block all new entries + cancel pending trees
   FC_DERISK     = 2,  // 🔴 Margin < 200% — close 25% worst positions + SL to entry
   FC_FORCE      = 3   // 🚨 Margin < 120% (+ 30s DERISK timer) — force-close ALL positions
};

enum ENUM_SK_NO_LOSS_STATE {
   NL_MONITORING    = 0,
   NL_TRIGGERED     = 1,
   NL_PARTIAL_CLOSE = 2,
   NL_LOCKED        = 3,
   NL_RESET         = 4
};

enum ENUM_SK_LEVEL_STATUS {
   LEVEL_CANDIDATE = 0,
   LEVEL_ARMED     = 1,
   LEVEL_WEAK      = 2,
   LEVEL_INVALID   = 3,
   LEVEL_ACTIVE    = 4
};

enum ENUM_SK_PENDING_STATE {
   PEND_IDLE          = 0,
   PEND_ACTIVE        = 1,
   PEND_PARTIAL_FILL  = 2,
   PEND_COMPLETE      = 3,
   PEND_CANCELLED     = 4
};

enum ENUM_SK_SEMI_AUTO_STATUS {
   SA_PENDING  = 0,
   SA_APPROVED = 1,
   SA_REJECTED = 2,
   SA_EXPIRED  = 3,
   SA_EXECUTED = 4,
   SA_FAILED   = 5
};

enum ENUM_SK_LOG_LEVEL {
   LOG_DEBUG   = 0,
   LOG_INFO    = 1,
   LOG_WARNING = 2,
   LOG_ERROR   = 3,
   LOG_CRITICAL= 4
};

enum ENUM_SK_NOTIFICATION_LEVEL {
   NOTIFY_ALL      = 0,  // Every event
   NOTIFY_IMPORTANT= 1,  // Entries, exits, limits
   NOTIFY_CRITICAL = 2   // Margin call, emergency
};

// Telegram notification group filter — granular control over which event groups
// fire Telegram messages. Separate from NotifyLevel (which filters by severity).
// Values are bitmask-friendly so multiple groups can be OR'd together.
enum ENUM_SK_TELEGRAM_FILTER {
   TG_FILTER_ALL         = 0,  // All events (no filter — default behaviour)
   TG_FILTER_ENTRIES     = 1,  // Grid entries only (E001–E004 open events)
   TG_FILTER_EXITS       = 2,  // Grid exits only (E005–E012 TP/SL/BE events)
   TG_FILTER_ENTRIES_EXITS = 3,  // Entries + Exits combined
   TG_FILTER_RISK        = 4,  // Risk events only (hedge, FC, CB, NL — E013–E019)
   TG_FILTER_SYSTEM      = 8,  // System status only (E3 daily/weekly/startup)
   TG_FILTER_AI          = 16, // AI/ML decisions and Semi-Auto suggestions only
   TG_FILTER_NONE        = 32  // Suppress all Telegram (silent mode)
};

enum ENUM_SK_SPREAD_CLASS {
   SPREAD_NORMAL    = 0,
   SPREAD_HIGH      = 1,
   SPREAD_VERY_HIGH = 2,
   SPREAD_EXTREME   = 3
};

enum ENUM_SK_ADAPTIVE_STATE {
   ADP_LEARNING   = 0,
   ADP_ADAPTING   = 1,
   ADP_MONITORING = 2,
   ADP_RESET      = 3
};

enum ENUM_SK_EVENT_ID {
   EV_NONE           = 0,
   EV_E001_BUY_L1    = 1,
   EV_E002_BUY_L2    = 2,
   EV_E003_SELL_L1   = 3,
   EV_E004_SELL_L2   = 4,
   EV_E005_BUY_L3    = 5,
   EV_E006_SELL_L3   = 6,
   EV_E007_BUY_L4_8  = 7,
   EV_E008_SELL_L4_8 = 8,
   EV_E009_BUY_TP    = 9,
   EV_E010_SELL_TP   = 10,
   EV_E011_BUY_BE    = 11,
   EV_E012_SELL_BE   = 12,
   EV_E013_HEDGE_BUY = 13,
   EV_E014_HEDGE_SELL= 14,
   EV_E015_SHADOW    = 15,
   EV_E016_NO_LOSS   = 16,
   EV_E017_FC_PREV   = 17,
   EV_E018_MICRO_REC = 18,
   EV_E019_AUTO_LVLD = 19,
   EV_E020_LEVEL_INV = 20,
   EV_E021_BUY_STOP  = 21,
   EV_E022_SELL_STOP = 22,
   EV_E023_BUY_LIMIT = 23,
   EV_E024_LIMIT_FILL= 24,
   EV_E025_SELL_LIMIT= 25,
   EV_E026_SEMI_AUTO = 26,
   EV_E027_ADAPTIVE  = 27
};

//════════════════════════════════════════════════════════════════════
//  STRUCTS
//════════════════════════════════════════════════════════════════════

struct SK_GridPosition {
   ulong    ticket;
   int      direction;           // ENUM_SK_TRADE_DIR
   int      gridLevel;           // 1–20
   double   entryPrice;
   double   takeProfit;
   double   stopLoss;
   double   lotSize;
   datetime openTime;
   double   floatingPL;
   double   peakFavorablePrice;  // Highest (BUY) / Lowest (SELL) since open
   bool     breakevenActive;
   bool     trailingActive;
   int      entrySource;         // EV_E001..EV_E008
   string   comment;
};

struct SK_SRLevel {
   double               price;
   ENUM_SK_TRADE_DIR    direction;       // BUY=support, SELL=resistance
   ENUM_SK_LEVEL_STATUS status;
   int                  rawScore;        // 0–135
   int                  strength;        // 0–100 normalised
   int                  touchCount;
   int                  mtfAlignment;    // TF count confirming (1–4)
   int                  breachCount;     // Invalidation counter (max 3)
   datetime             lastTouchTime;
   datetime             detectedTime;
   double               avgRejectionPips;
   double               confidenceScore; // 0–100 final
};

struct SK_ConfidenceResult {
   double totalScore;   // 0–100
   double f1_touch;     // 0–25
   double f2_mtf;       // 0–20
   double f3_age;       // 0–15
   double f4_distance;  // 0–15
   double f5_pattern;   // 0–15
   double f6_volume;    // 0–10
};

struct SK_GridSession {
   ENUM_SK_TRADE_DIR direction;
   double   entryPrice_L1;
   int      activeCount;
   int      maxLevelReached;
   double   avgEntryPrice;
   double   totalLots;
   double   totalFloatingPL;
   double   peakFloatingPL;
   bool     hedgeActive;
   bool     shadowHedgeActive;
   datetime sessionOpenTime;
   double   atrAtOpen;
   int      spacingAtOpen;      // Frozen at session open (pips)
};

struct SK_PendingTree {
   ENUM_SK_PENDING_STATE state;
   ENUM_SK_TRADE_DIR     direction;
   int                   treeType;     // 0=BuyStop 1=SellStop 2=BuyLimit 3=SellLimit
   ulong                 tickets[20];
   int                   levelCount;
   int                   filledCount;
   double                basePrice;
   double                spacing;
   datetime              placedTime;
   datetime              expiryTime;   // 0 = GTC
};

struct SK_NewsEvent {
   datetime eventTime;
   string   title;
   string   currency;
   int      impactLevel;   // 3=High 2=Medium 1=Low
   string   forecast;
   string   previous;
   bool     blockTriggered;
   bool     postBlockActive;
};

struct SK_AdaptiveSnapshot {
   datetime snapshotTime;
   double   preLotSize;
   int      preGridSpacing;
   int      preTakeProfit;
   int      preConfidenceThreshold;
   int      preBreakevenPercent;
   double   preRiskScale;
   double   weekWinRate;
   double   weekProfitFactor;
   int      weekTrades;
   string   changeReason;
};

struct SK_TradeRecord {
   ulong    ticket;
   int      direction;
   double   openPrice;
   double   closePrice;
   double   lots;
   double   grossPnL;
   double   commission;
   double   netPnL;
   double   pips;
   datetime openTime;
   datetime closeTime;
   int      gridLevel;
   int      eventId;
   string   closeReason;
   double   confluenceScore;
};

struct SK_SemiAutoSuggestion {
   string                suggestionId;
   ENUM_SK_TRADE_DIR     direction;
   double                proposedEntry;
   double                srLevel;
   double                proposedTP;
   double                proposedLots;
   int                   confidenceScore;
   string                patternDetected;
   datetime              generatedAt;
   datetime              expiresAt;
   ENUM_SK_SEMI_AUTO_STATUS status;
};

//════════════════════════════════════════════════════════════════════
//  UPDATE ENGINE  —  Patch Injection System
//  📁 Place .patch files in: MQL5/Files/SK_STOP_BOT/patches/
//  🔧 Format: KEY=VALUE per line, # for comments
//  ✅ Applied at startup; no recompile needed for parameter fixes
//════════════════════════════════════════════════════════════════════

struct SK_ModuleRecord {
   string name;
   string version;
   bool   enabled;
   bool   patchApplied;
   string patchVersion;
};

struct SK_PatchEntry {
   string key;
   string value;
};

SK_ModuleRecord g_Modules[SK_MAX_MODULES];
int             g_ModuleCount = 0;

SK_PatchEntry   g_PatchEntries[256];
int             g_PatchCount  = 0;
bool            g_PatchLoaded = false;
string          g_PatchFile   = "";

//— Register a module in the registry
void UE_RegisterModule(string name, string version, bool enabled = true) {
   if(g_ModuleCount >= SK_MAX_MODULES) return;
   g_Modules[g_ModuleCount].name         = name;
   g_Modules[g_ModuleCount].version      = version;
   g_Modules[g_ModuleCount].enabled      = enabled;
   g_Modules[g_ModuleCount].patchApplied = false;
   g_Modules[g_ModuleCount].patchVersion = "";
   g_ModuleCount++;
}

//— Load patch file from MQL5/Files/SK_STOP_BOT/patches/
bool UE_LoadPatch(string patchFileName) {
   g_PatchCount = 0;
   g_PatchLoaded = false;
   string fullPath = SK_PATCH_FOLDER + patchFileName;
   int fh = FileOpen(fullPath, FILE_READ | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) {
      return false;  // No patch — normal operation
   }
   while(!FileIsEnding(fh)) {
      string line = FileReadString(fh);
      StringTrimRight(line);
      StringTrimLeft(line);
      if(StringLen(line) == 0 || StringGetCharacter(line, 0) == '#') continue;
      int eq = StringFind(line, "=");
      if(eq < 1) continue;
      if(g_PatchCount >= 256) break;
      string _key = StringSubstr(line, 0, eq);   StringTrimRight(_key);
      string _val = StringSubstr(line, eq + 1);  StringTrimLeft(_val);
      g_PatchEntries[g_PatchCount].key   = _key;
      g_PatchEntries[g_PatchCount].value = _val;
      g_PatchCount++;
   }
   FileClose(fh);
   g_PatchLoaded = (g_PatchCount > 0);
   g_PatchFile   = patchFileName;
   Print("🔧 [UpdateEngine] Patch loaded: ", patchFileName, " | Entries: ", g_PatchCount);
   return g_PatchLoaded;
}

//— Read a patch value by key (returns "" if not found)
string UE_GetPatch(string key, string defaultVal = "") {
   for(int i = 0; i < g_PatchCount; i++) {
      if(g_PatchEntries[i].key == key)
         return g_PatchEntries[i].value;
   }
   return defaultVal;
}

//— Read patch as double
double UE_GetPatchDouble(string key, double defaultVal) {
   string v = UE_GetPatch(key);
   if(v == "") return defaultVal;
   return StringToDouble(v);
}

//— Read patch as int
int UE_GetPatchInt(string key, int defaultVal) {
   string v = UE_GetPatch(key);
   if(v == "") return defaultVal;
   return (int)StringToInteger(v);
}

//— Read patch as bool
bool UE_GetPatchBool(string key, bool defaultVal) {
   string v = UE_GetPatch(key);
   if(v == "") return defaultVal;
   return (v == "true" || v == "1");
}

//— Auto-discover latest patch file in patches folder
string UE_FindLatestPatch() {
   string result = "";
   long   bestBuild = 0;
   string fname;
   long   fh = FileFindFirst(SK_PATCH_FOLDER + "*.patch", fname);
   if(fh == INVALID_HANDLE) return "";
   do {
      int dotPos = StringFind(fname, "_b");
      if(dotPos > 0) {
         string buildStr = StringSubstr(fname, dotPos + 2,
                           StringFind(fname, ".patch") - dotPos - 2);
         long b = StringToInteger(buildStr);
         if(b > bestBuild) { bestBuild = b; result = fname; }
      }
   } while(FileFindNext(fh, fname));
   FileFindClose(fh);
   return result;
}

//— Print module registry to log
void UE_PrintRegistry() {
   Print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
   Print("🗂️  ", SK_EA_NAME, " v", SK_EA_VERSION, " | Build ", SK_EA_BUILD);
   Print("📋 Module Registry (", g_ModuleCount, " modules):");
   for(int i = 0; i < g_ModuleCount; i++) {
      string status = g_Modules[i].enabled ? "✅" : "⛔";
      string patch  = g_Modules[i].patchApplied ? " [PATCH " + g_Modules[i].patchVersion + "]" : "";
      Print("  ", status, " [", i, "] ", g_Modules[i].name,
            " v", g_Modules[i].version, patch);
   }
   if(g_PatchLoaded)
      Print("🔧 Active Patch: ", g_PatchFile, " (", g_PatchCount, " entries)");
   else
      Print("🔧 No patch active — using compiled defaults");
   Print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
}

//════════════════════════════════════════════════════════════════════
//  LOGGER  —  Centralised, level-filtered, file + terminal
//════════════════════════════════════════════════════════════════════

ENUM_SK_LOG_LEVEL g_LogLevel     = LOG_INFO;
bool              g_LogToFile    = true;
int               g_LogFileHandle= INVALID_HANDLE;

void Log_Init(ENUM_SK_LOG_LEVEL level, bool toFile) {
   g_LogLevel = level;
   g_LogToFile = toFile;
   if(toFile) {
      string fname = SK_DATA_FOLDER + "sk_log_" +
                     TimeToString(TimeCurrent(), TIME_DATE) + ".txt";
      g_LogFileHandle = FileOpen(fname, FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ);
   }
}

void Log_Close() {
   if(g_LogFileHandle != INVALID_HANDLE) {
      FileClose(g_LogFileHandle);
      g_LogFileHandle = INVALID_HANDLE;
   }
}

// Adjusts the runtime log level without re-initialising the log system.
// Used during optimisation runs to suppress INFO/DEBUG noise.
void Log_SetLevel(ENUM_SK_LOG_LEVEL level) { g_LogLevel = level; }

void Log_Add(ENUM_SK_LOG_LEVEL level, string msg) {
   if(level < g_LogLevel) return;
   string prefix = "";
   if(level == LOG_DEBUG)    prefix = "🔵 [DBG] ";
   else if(level == LOG_INFO)    prefix = "⚪ [INF] ";
   else if(level == LOG_WARNING) prefix = "🟡 [WRN] ";
   else if(level == LOG_ERROR)   prefix = "🔴 [ERR] ";
   else if(level == LOG_CRITICAL)prefix = "🚨 [CRT] ";
   string stamp = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS);
   string full  = stamp + " " + prefix + msg;
   Print(full);
   if(g_LogToFile && g_LogFileHandle != INVALID_HANDLE)
      FileWriteString(g_LogFileHandle, full + "\n");
}

//════════════════════════════════════════════════════════════════════
//  GLOBAL RUNTIME STATE
//════════════════════════════════════════════════════════════════════

ENUM_SK_STATE    g_State        = S0_INIT;
ENUM_SK_FC_TIER  g_FCTier       = FC_WATCH;
ENUM_SK_NO_LOSS_STATE g_NLState = NL_MONITORING;
ENUM_SK_ADAPTIVE_STATE g_AdpState = ADP_MONITORING;
ENUM_SK_MARKET_REGIME g_Regime  = REGIME_RANGING;
ENUM_SK_SESSION  g_Session      = SESSION_DEAD;

bool   g_EmergencyMode    = false;
bool   g_NewsBlockActive  = false;
bool   g_DailyLimitHit    = false;
bool   g_SpreadBlocked    = false;
bool   g_LossStreakPaused = false;

double g_PipSize          = 0.0;
double g_TickValue        = 0.0;
double g_ContractSize     = 0.0;
double g_DailyOpenBalance = 0.0;
double g_DailyClosedPnL   = 0.0;
double g_PeakEquity       = 0.0;
double g_MaxDrawdownPct   = 0.0;
double g_RiskScale        = 1.0;
double g_StreakBooster     = 1.0;
double g_CurrentATR       = 0.0;
double g_EMA20            = 0.0;
double g_EMA50            = 0.0;

int    g_ConsecLosses     = 0;
int    g_ConsecWins       = 0;
int    g_TotalTodayTrades = 0;
int    g_TodayTPHits      = 0;
int    g_TodaySLHits      = 0;

datetime g_LossStreakPauseUntil = 0;
datetime g_LastAutoScanTime     = 0;
datetime g_LastAdaptiveReview   = 0;
datetime g_DayResetTime         = 0;

SK_GridSession   g_BuySession;
SK_GridSession   g_SellSession;
SK_SRLevel       g_SRLevels[SK_MAX_SR_LEVELS];
int              g_SRLevelCount = 0;
SK_GridPosition  g_Positions[SK_MAX_GRID_LEVELS * 2 + 4];
int              g_PositionCount = 0;
SK_PendingTree   g_PendingTrees[SK_MAX_PENDING_TREES];
SK_NewsEvent     g_NewsEvents[SK_MAX_NEWS_EVENTS];
int              g_NewsEventCount = 0;
SK_TradeRecord   g_History[SK_MAX_HISTORY];
int              g_HistoryCount  = 0;
SK_AdaptiveSnapshot g_AdpHistory[7];
int              g_AdpHistCount  = 0;
SK_SemiAutoSuggestion g_SemiAutoSug;

//════════════════════════════════════════════════════════════════════
//  UTILITY HELPERS
//════════════════════════════════════════════════════════════════════

string SK_DirStr(ENUM_SK_TRADE_DIR d) {
   return (d == DIR_BUY) ? "BUY" : (d == DIR_SELL) ? "SELL" : "NONE";
}

string SK_StateStr(ENUM_SK_STATE s) {
   switch(s) {
      case S0_INIT:           return "🔄 INIT";
      case S1_IDLE:           return "⏸️ IDLE";
      case S2_SIGNAL_DETECT:  return "🔍 SCANNING";
      case S3_ACTIVE_TRADING: return "✅ TRADING";
      case S4_HEDGE_ACTIVE:   return "🛡️ HEDGE";
      case S5_RECOVERY:       return "🔧 RECOVERY";
      case S6_SAFETY_FREEZE:  return "🟠 FROZEN";
      case S7_SAFETY_PAUSED:  return "⏹️ PAUSED";
      case S8_EMERGENCY:      return "🚨 EMERGENCY";
   }
   return "❓ UNKNOWN";
}

string SK_FCTierStr(ENUM_SK_FC_TIER t) {
   switch(t) {
      case FC_WATCH:  return "🟢 WATCH";
      case FC_FREEZE: return "🟠 FREEZE";
      case FC_DERISK: return "🔴 DERISK";
      case FC_FORCE:  return "🚨 FORCE";
   }
   return "❓";
}

string SK_RegimeStr(ENUM_SK_MARKET_REGIME r) {
   switch(r) {
      case REGIME_BULL_TREND: return "📈 BULL";
      case REGIME_BEAR_TREND: return "📉 BEAR";
      case REGIME_RANGING:    return "↔️ RANGING";
      case REGIME_VOLATILE:   return "⚡ VOLATILE";
   }
   return "❓";
}

string SK_SessionStr(ENUM_SK_SESSION s) {
   switch(s) {
      case SESSION_ASIAN:    return "🌏 ASIAN";
      case SESSION_LONDON:   return "🇬🇧 LONDON";
      case SESSION_NEW_YORK: return "🗽 NEW YORK";
      case SESSION_OVERLAP:  return "⚡ OVERLAP";
      case SESSION_DEAD:     return "💤 DEAD ZONE";
   }
   return "❓";
}

double SK_PipsToPrice(double pips) { return pips * g_PipSize; }
double SK_PriceToPips(double price) { return (g_PipSize > 0) ? price / g_PipSize : 0; }

string SK_FormatMoney(double val) {
   return (val >= 0 ? "+" : "") + DoubleToString(val, 2);
}

string SK_FormatPct(double val) {
   return (val >= 0 ? "+" : "") + DoubleToString(val, 2) + "%";
}

void SK_SetState(ENUM_SK_STATE newState) {
   if(g_State == newState) return;
   Log_Add(LOG_INFO, "🔄 State: " + SK_StateStr(g_State) + " → " + SK_StateStr(newState));
   g_State = newState;
}

void SK_SetFCTier(ENUM_SK_FC_TIER newTier) {
   if(g_FCTier == newTier) return;
   Log_Add(LOG_WARNING, "⚠️ FC-PREV: " + SK_FCTierStr(g_FCTier) + " → " + SK_FCTierStr(newTier));
   g_FCTier = newTier;
}

// NOTE: MQL5 free functions cannot return struct references (Type& not allowed as return type).
// Session access pattern: SK_GridSession sess = (dir==DIR_BUY)?g_BuySession:g_SellSession;
//   then at the end of writes: if(dir==DIR_BUY) g_BuySession=sess; else g_SellSession=sess;
// For ZeroMemory: if(dir==DIR_BUY) ZeroMemory(g_BuySession); else ZeroMemory(g_SellSession);
// For read-only: SK_GridSession sess = (dir==DIR_BUY)?g_BuySession:g_SellSession; (no write-back)

//════════════════════════════════════════════════════════════════════
//  SK_AIDecision — AI Engine output struct
//  Defined in Core.mqh (not AIEngine.mqh) so it is available to
//  all modules that are compiled BEFORE AIEngine.mqh in the include
//  chain (SignalGenerator, Dashboard, Telegram, etc.).
//  Sprint 12 — Strict AI/ML Separation Directive
//════════════════════════════════════════════════════════════════════
struct SK_AIDecision {
   double   buyConfidence;       // 0–100 final confluence score (BUY)
   double   sellConfidence;      // 0–100 final confluence score (SELL)
   bool     buySignal;           // true when buyConfidence >= AIEngine confirm threshold
   bool     sellSignal;          // true when sellConfidence >= AIEngine confirm threshold
   bool     vetoActive;          // ML Engine veto (any direction's adverse score < VetoThreshold)
   bool     semiAutoRequired;    // Signal requires Semi-Auto approval before execution
   double   mlBuyScore;          // Raw ML Engine buy probability (0.0–1.0)
   double   mlSellScore;         // Raw ML Engine sell probability (0.0–1.0)
   double   smcBuyBonus;         // SMC confluence bonus for BUY direction (0–100)
   double   smcSellBonus;        // SMC confluence bonus for SELL direction (0–100)
   double   trendBuyScore;       // EMA/regime trend score for BUY direction (0–100)
   double   trendSellScore;      // EMA/regime trend score for SELL direction (0–100)
   double   extAIBuyMod;         // External AI modifier on BUY (0 if disabled/failed)
   double   extAISellMod;        // External AI modifier on SELL (0 if disabled/failed)
   datetime decisionTime;        // Timestamp of this evaluation cycle
   string   reason;              // Human-readable confluence summary for Expert log
};

//════════════════════════════════════════════════════════════════════
//  AIEngine forward declarations
//  These allow SignalGenerator (included earlier) to call AIEngine
//  functions whose bodies are defined later in AIEngine.mqh.
//  MQL5 single-pass compiler resolves forward declarations within
//  the same compilation unit — all includes compile as one unit.
//════════════════════════════════════════════════════════════════════
bool   AIEngine_Evaluate(SK_AIDecision &out);
void   AIEngine_Init();
void   AIEngine_DailyReset();
void   AIEngine_OnManualTrigger();

//════════════════════════════════════════════════════════════════════
//  AnalysisEngine forward declarations
//  Dashboard.mqh (Tab 6) calls these; AnalysisEngine.mqh is included
//  AFTER Dashboard.mqh in the compilation chain.
//════════════════════════════════════════════════════════════════════
void   AE_RequestAnalysis();
void   AE_RequestQuick();
void   AE_RequestTrendlines();
void   AE_RequestPivots();
void   AE_RequestCluster();
void   AE_RequestRiskReport();
void   AE_RequestSupport(double price);
void   AE_RequestResistance(double price);
string AE_RequestValidate(string direction, double price);
string AE_GetLastF3Summary();   // F.3 one-line summary for Dashboard P15
bool   AE_GetLastF3Approved();  // F.3 approve/reject flag for colour coding
string AnalysisEngine_GetLastReport();

//════════════════════════════════════════════════════════════════════
//  GridEngine / EntryEngine forward declarations
//  Dashboard.mqh (Tab 2 manual grid buttons) calls these;
//  GridEngine.mqh and EntryEngine.mqh are included AFTER Dashboard.mqh
//  in the compilation chain, so forward declarations are required.
//════════════════════════════════════════════════════════════════════
bool GE_PlaceGridLevel(ENUM_SK_TRADE_DIR dir, int level, double triggerPrice);
void EntryEngine_CloseAll(string reason);

//════════════════════════════════════════════════════════════════════
//  SK_UpdateSession — maps UTC hour to ENUM_SK_SESSION
//
//  Forex session windows (UTC, approximate):
//    ASIAN    00:00–09:00 UTC  (Sydney + Tokyo)
//    LONDON   08:00–17:00 UTC  (Frankfurt + London)
//    NEW_YORK 13:00–22:00 UTC  (New York)
//    OVERLAP  13:00–17:00 UTC  (London–NY overlap — highest liquidity)
//    DEAD     22:00–00:00 UTC  (Post-NY close, pre-Sydney open)
//
//  Crypto instruments (BTC / ETH / XRP / BNB / SOL etc.) trade 24×7.
//  SESSION_DEAD is never assigned for crypto — the appropriate active
//  forex window is returned for informational / dashboard context, but
//  the label suffix "24/7" is appended to SK_SessionStr().
//
//  Detection: symbol contains any of the known crypto root strings.
//  g_IsCrypto is set once on first call and cached.
//
//  Call from: OnTimer (every 500ms) and OnNewBar.
//════════════════════════════════════════════════════════════════════

//════════════════════════════════════════════════════════════════════
//  AI ENGINE PUBLISHED SNAPSHOT
//  Written by AIEngine_Evaluate() after every decision cycle.
//  Dashboard.mqh reads these directly — Dashboard is included BEFORE
//  AIEngine so it cannot reference g_AI_LastDecision or AIEngine
//  module-level vars. This Core-level snapshot breaks that dependency.
//════════════════════════════════════════════════════════════════════
double   g_AI_Snap_BuyConf     = 0.0;    // 0–100 final BUY confidence (last cycle)
double   g_AI_Snap_SellConf    = 0.0;    // 0–100 final SELL confidence
bool     g_AI_Snap_VetoActive  = false;  // ML veto in effect
bool     g_AI_Snap_SemiAuto    = false;  // Pending semi-auto approval
double   g_AI_Snap_MLBuy       = 0.0;    // Raw ML buy probability (0.0–1.0)
double   g_AI_Snap_MLSell      = 0.0;    // Raw ML sell probability (0.0–1.0)
double   g_AI_Snap_SMCBuy      = 0.0;    // SMC confluence bonus BUY (0–100)
double   g_AI_Snap_SMCSell     = 0.0;    // SMC confluence bonus SELL (0–100)
double   g_AI_Snap_TrendBuy    = 0.0;    // EMA/trend score BUY (0–100)
double   g_AI_Snap_TrendSell   = 0.0;    // EMA/trend score SELL (0–100)
int      g_AI_Snap_RunsToday   = 0;      // AI evaluation count today
int      g_AI_Snap_SigsToday   = 0;      // AI signals generated today
datetime g_AI_Snap_LastRun     = 0;      // Timestamp of last AI evaluation
string   g_AI_Snap_Reason      = "";     // Human-readable last decision reason

//════════════════════════════════════════════════════════════════════
//  RUNTIME TOGGLE STATES (12 toggles per strategy spec §34.6)
//  Initialised from input parameters in Params_InitEffective().
//  Dashboard toggle buttons + Telegram /toggle_* commands modify these.
//  Each module checks its toggle bool INSTEAD OF the input parameter
//  so that runtime changes take effect without EA restart.
//
//  Toggle 1–12 as defined in strategy §7.5.4 (Part3 authoritative):
//════════════════════════════════════════════════════════════════════
bool g_Toggle_Grid         = true;   // Toggle 1: Grid Trading ON/OFF
bool g_Toggle_AutoDetect   = true;   // Toggle 2: Auto S/R Detection ON/OFF
bool g_Toggle_Hedge        = true;   // Toggle 3: Hedging ON/OFF
bool g_Toggle_Breakeven    = true;   // Toggle 4: Breakeven Protection ON/OFF
bool g_Toggle_Telegram     = true;   // Toggle 5: Telegram Notifications ON/OFF
bool g_Toggle_Voice        = true;   // Toggle 6: Voice Alerts ON/OFF
bool g_Toggle_VolumeFilter = true;   // Toggle 7: Volume Filter ON/OFF
bool g_Toggle_TrendFilter  = false;  // Toggle 8: Trend Filter ON/OFF
bool g_Toggle_DynamicTP    = false;  // Toggle 9: Dynamic TP ON/OFF
bool g_Toggle_NoLoss       = true;   // Toggle 10: No-Loss Auto-Booking ON/OFF
bool g_Toggle_FCPrev       = true;   // Toggle 11: Force Close Prevention ON/OFF
bool g_Toggle_Adaptive     = true;   // Toggle 12: Adaptive Learning ON/OFF

// Telegram notification group filter runtime cache (set from input param)
int  g_TelegramFilter      = TG_FILTER_ALL;  // Active filter bitmask

bool   g_IsCrypto      = false;   // Cached crypto flag (set on first call)
bool   g_CryptoChecked = false;   // Guard: detect only once

bool SK_DetectCrypto() {
   if(g_CryptoChecked) return g_IsCrypto;
   g_CryptoChecked = true;
   string sym = _Symbol;
   // Convert to uppercase for safe comparison
   StringToUpper(sym);
   // Check known crypto root pairs — BTC, ETH, XRP, BNB, SOL, DOGE, ADA, LTC, DOT
   string cryptoRoots[] = {"BTC", "ETH", "XRP", "BNB", "SOL", "DOGE", "ADA", "LTC", "DOT",
                            "AVAX", "MATIC", "LINK", "UNI", "SHIB", "ATOM", "NEAR", "FTM"};
   for(int i = 0; i < ArraySize(cryptoRoots); i++) {
      if(StringFind(sym, cryptoRoots[i]) >= 0) {
         g_IsCrypto = true;
         Log_Add(LOG_INFO, StringFormat(
            "🪙 [CORE] Crypto instrument detected: %s — SESSION_DEAD suppressed (24/7 market)",
            _Symbol));
         return true;
      }
   }
   g_IsCrypto = false;
   return false;
}

void SK_UpdateSession() {
   MqlDateTime utc;
   TimeToStruct(TimeGMT(), utc);
   int h = utc.hour;

   ENUM_SK_SESSION newSession;

   // London–NY overlap window (highest liquidity — must be checked FIRST)
   if(h >= 13 && h < 17)       newSession = SESSION_OVERLAP;
   // London session
   else if(h >= 8 && h < 17)   newSession = SESSION_LONDON;
   // New York session (extends to 22:00 UTC)
   else if(h >= 13 && h < 22)  newSession = SESSION_NEW_YORK;
   // Asian session (Sydney + Tokyo)
   else if(h >= 0 && h < 9)    newSession = SESSION_ASIAN;
   // Dead zone: 22:00–00:00 UTC (only for non-crypto)
   else                         newSession = SESSION_DEAD;

   // Crypto: never assign DEAD — use ASIAN context (post-NY pre-Sydney is
   // still traded on crypto venues; use the nearest active session label)
   bool crypto = SK_DetectCrypto();
   if(crypto && newSession == SESSION_DEAD) {
      newSession = SESSION_ASIAN;  // 22:00–00:00 UTC → label as ASIAN for crypto
   }

   g_Session = newSession;
}

//════════════════════════════════════════════════════════════════════
//  SK_SessionStr — returns display string including crypto tag
//════════════════════════════════════════════════════════════════════
string SK_SessionStrEx(ENUM_SK_SESSION s) {
   string suffix = g_IsCrypto ? " [24/7]" : "";
   switch(s) {
      case SESSION_ASIAN:    return "🌏 ASIAN" + suffix;
      case SESSION_LONDON:   return "🇬🇧 LONDON" + suffix;
      case SESSION_NEW_YORK: return "🗽 NEW YORK" + suffix;
      case SESSION_OVERLAP:  return "⚡ OVERLAP" + suffix;
      case SESSION_DEAD:     return "💤 DEAD ZONE";
   }
   return "❓";
}

#endif // SK_STOP_BOT_CORE_MQH
