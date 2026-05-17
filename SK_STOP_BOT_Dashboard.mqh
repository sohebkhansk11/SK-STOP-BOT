//+------------------------------------------------------------------+
//|  SK_STOP_BOT_Dashboard.mqh                                       |
//|  📊 Layer 7 — Dashboard: 5-Tab Layout | Standard + Glassmorphism |
//|  Sprint 12 — Tabbed Redesign (was 13-panel linear stack)         |
//|  Build 20260517                                                   |
//|                                                                   |
//|  Tabs (switchable via tab-bar clicks or keyboard 1–5):           |
//|    Tab 1 OVERVIEW  — EA Status | Regime | Performance             |
//|    Tab 2 GRID      — BUY Grid | SELL Grid | Pending Trees         |
//|    Tab 3 AI/ML     — No-Loss | Semi-Auto | Adaptive Learning      |
//|    Tab 4 SAFETY    — Hedge | FC-Prevention | Circuit Breaker       |
//|    Tab 5 CALENDAR  — Economic Calendar                            |
//|                                                                   |
//|  Buttons registered with OBJPROP_SELECTABLE = true so that       |
//|  CHARTEVENT_OBJECT_CLICK fires in OnChartEvent. Tab buttons are  |
//|  named "SK_DB_TAB_1" … "SK_DB_TAB_5" so the dispatcher can      |
//|  match them with a single StringFind() call.                     |
//|                                                                   |
//|  20 DS-COLOR tokens unchanged (AUTH-03 compliance).              |
//|  All pip calculations via g_PipSize (AUTH-10).                   |
//|  Zero MQL4 syntax (AUTH-01).                                     |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_DASHBOARD_MQH
#define SK_STOP_BOT_DASHBOARD_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_SafetySystems.mqh"

//════════════════════════════════════════════════════════════════════
//  20 DS-COLOR TOKENS (AUTH-03 specification)
//════════════════════════════════════════════════════════════════════
#define DS_COL_BG_PRIMARY      (color)C'12,16,26'
#define DS_COL_BG_PANEL        (color)C'18,26,42'
#define DS_COL_BG_GLASS        (color)C'28,40,65'
#define DS_COL_BORDER          (color)C'38,58,90'
#define DS_COL_BORDER_ACCENT   (color)C'55,115,210'
#define DS_COL_TEXT_PRIMARY    (color)C'218,228,255'
#define DS_COL_TEXT_SECONDARY  (color)C'135,158,205'
#define DS_COL_TEXT_DIM        (color)C'72,92,130'
#define DS_COL_STATUS_OK       (color)C'45,200,95'
#define DS_COL_STATUS_WARN     (color)C'255,188,48'
#define DS_COL_STATUS_DANGER   (color)C'255,98,48'
#define DS_COL_STATUS_CRIT     (color)C'255,48,48'
#define DS_COL_BUY             (color)C'48,178,255'
#define DS_COL_SELL            (color)C'255,78,118'
#define DS_COL_HEDGE           (color)C'178,118,255'
#define DS_COL_PROFIT          (color)C'78,255,148'
#define DS_COL_LOSS            (color)C'255,78,78'
#define DS_COL_NEUTRAL         (color)C'158,168,188'
#define DS_COL_HIGHLIGHT       (color)C'255,218,48'
#define DS_COL_TITLE           (color)C'255,255,255'

//════════════════════════════════════════════════════════════════════
//  LAYOUT CONSTANTS
//════════════════════════════════════════════════════════════════════
#define DB_PANEL_WIDTH      290     // Pixels wide per panel
#define DB_PANEL_PADDING      5     // Inner text padding
#define DB_LINE_HEIGHT       18     // Pixels per text row
#define DB_TITLE_HEIGHT      22     // Title bar height
#define DB_PANEL_GAP          4     // Vertical gap between panels
#define DB_X_FROM_RIGHT      10     // Distance from chart right edge
#define DB_FONT          "Consolas"
#define DB_FONT_SIZE          8
#define DB_TITLE_SIZE         9
#define DB_CHART_ID           0
#define DB_OBJ_PREFIX       "SK_DB_"

// Tab bar geometry
#define DB_TAB_COUNT          6     // 6 tabs: OVERVIEW/GRID/AI/SAFETY/NEWS/ANALYSIS
#define DB_TAB_HEIGHT        22     // Tab button height (narrower to fit 6)
#define DB_TAB_Y_TOP          5     // Tab bar top Y (from chart top-right)
#define DB_TAB_GAP            2     // Gap between tab buttons

//════════════════════════════════════════════════════════════════════
//  DASHBOARD STATE
//════════════════════════════════════════════════════════════════════
bool g_DB_GlassMode    = false;
bool g_DB_Initialised  = false;
int  g_DB_UpdateTick   = 0;
int  g_DB_UpdateEvery  = 3;
int  g_DB_ActiveTab    = 1;    // 1 = OVERVIEW (default)

//════════════════════════════════════════════════════════════════════
//  TAB METADATA
//════════════════════════════════════════════════════════════════════
string g_DB_TabLabels[DB_TAB_COUNT] = {"⚡OVER", "📐GRID", "🧠AI/ML", "🛡️SAFE", "📰NEWS", "📊ANALYS"};

//════════════════════════════════════════════════════════════════════
//  OBJECT NAME GENERATOR
//════════════════════════════════════════════════════════════════════
string DB_Name(int panel, string suffix) {
   return DB_OBJ_PREFIX + "P" + IntegerToString(panel, 2, '0') + "_" + suffix;
}
string DB_TabName(int tab) {
   return DB_OBJ_PREFIX + "TAB_" + IntegerToString(tab);
}
string DB_TabBGName(int tab) {
   return DB_OBJ_PREFIX + "TABBG_" + IntegerToString(tab);
}

//════════════════════════════════════════════════════════════════════
//  OBJECT CREATION HELPERS
//════════════════════════════════════════════════════════════════════

void DB_CreateRect(string name, int xDist, int yDist, int w, int h, color bg, color border) {
   if(ObjectFind(DB_CHART_ID, name) >= 0) ObjectDelete(DB_CHART_ID, name);
   ObjectCreate(DB_CHART_ID, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_CORNER,       CORNER_RIGHT_UPPER);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_XDISTANCE,    xDist);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_YDISTANCE,    yDist);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_XSIZE,        w);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_YSIZE,        h);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_BGCOLOR,      bg);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_BORDER_COLOR, border);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_BORDER_TYPE,  BORDER_FLAT);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_BACK,         false);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_SELECTABLE,   false);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_HIDDEN,       true);
}

void DB_CreateLabel(string name, int xDist, int yDist, string text, color clr,
                    int fontSize, ENUM_ANCHOR_POINT anchor = ANCHOR_RIGHT_UPPER) {
   if(ObjectFind(DB_CHART_ID, name) >= 0) ObjectDelete(DB_CHART_ID, name);
   ObjectCreate(DB_CHART_ID, name, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_CORNER,    CORNER_RIGHT_UPPER);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_XDISTANCE, xDist);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_YDISTANCE, yDist);
   ObjectSetString (DB_CHART_ID, name, OBJPROP_TEXT,      text);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_COLOR,     clr);
   ObjectSetString (DB_CHART_ID, name, OBJPROP_FONT,      DB_FONT);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_FONTSIZE,  fontSize);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_ANCHOR,    anchor);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_BACK,      false);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_SELECTABLE,false);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_HIDDEN,    true);
}

// Creates a BUTTON object — OBJPROP_SELECTABLE=true is required for
// CHARTEVENT_OBJECT_CLICK to fire when the user clicks it on the chart.
void DB_CreateButton(string name, int xDist, int yDist, int w, int h,
                     string text, color bgClr, color textClr, color borderClr) {
   if(ObjectFind(DB_CHART_ID, name) >= 0) ObjectDelete(DB_CHART_ID, name);
   ObjectCreate(DB_CHART_ID, name, OBJ_BUTTON, 0, 0, 0);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_CORNER,      CORNER_RIGHT_UPPER);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_XDISTANCE,   xDist);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_YDISTANCE,   yDist);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_XSIZE,       w);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_YSIZE,       h);
   ObjectSetString (DB_CHART_ID, name, OBJPROP_TEXT,        text);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_COLOR,       textClr);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_BGCOLOR,     bgClr);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_BORDER_COLOR,borderClr);
   ObjectSetString (DB_CHART_ID, name, OBJPROP_FONT,        DB_FONT);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_FONTSIZE,    DB_FONT_SIZE);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_BACK,        false);
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_SELECTABLE,  true);   // CLICK ENABLED
   ObjectSetInteger(DB_CHART_ID, name, OBJPROP_HIDDEN,      false);  // Buttons must be visible
}

void DB_SetText(string name, string text, color clr = 0) {
   ObjectSetString(DB_CHART_ID, name, OBJPROP_TEXT, text);
   if(clr != 0) ObjectSetInteger(DB_CHART_ID, name, OBJPROP_COLOR, clr);
}

//════════════════════════════════════════════════════════════════════
//  CREATE ONE PANEL (background + title bar + N data rows)
//  yTop = Y from top-right corner in pixels (below tab bar)
//════════════════════════════════════════════════════════════════════
int DB_CreatePanel(int panelId, int yTop, int lineCount) {
   color bgColor  = g_DB_GlassMode ? DS_COL_BG_GLASS  : DS_COL_BG_PANEL;
   color borColor = g_DB_GlassMode ? DS_COL_BORDER_ACCENT : DS_COL_BORDER;
   color titleBg  = g_DB_GlassMode ? DS_COL_BORDER_ACCENT : DS_COL_BG_PRIMARY;

   int h = DB_TITLE_HEIGHT + lineCount * DB_LINE_HEIGHT + DB_PANEL_PADDING * 2;
   int xFrom = DB_X_FROM_RIGHT + DB_PANEL_WIDTH;

   DB_CreateRect(DB_Name(panelId, "BG"), xFrom, yTop, DB_PANEL_WIDTH, h, bgColor, borColor);
   DB_CreateRect(DB_Name(panelId, "TB"), xFrom, yTop, DB_PANEL_WIDTH, DB_TITLE_HEIGHT, titleBg, borColor);
   DB_CreateLabel(DB_Name(panelId, "TT"), DB_X_FROM_RIGHT + DB_PANEL_PADDING, yTop + 4, "─", DS_COL_TITLE, DB_TITLE_SIZE);

   for(int row = 0; row < lineCount; row++) {
      int rowY = yTop + DB_TITLE_HEIGHT + DB_PANEL_PADDING + row * DB_LINE_HEIGHT + 2;
      DB_CreateLabel(DB_Name(panelId, "R" + IntegerToString(row)),
         DB_X_FROM_RIGHT + DB_PANEL_PADDING, rowY, "...", DS_COL_TEXT_SECONDARY, DB_FONT_SIZE);
   }
   return yTop + h + DB_PANEL_GAP;  // Returns next Y position
}

//════════════════════════════════════════════════════════════════════
//  ROW / TITLE UPDATERS
//════════════════════════════════════════════════════════════════════
void DB_Row(int panel, int row, string text, color clr = 0) {
   DB_SetText(DB_Name(panel, "R" + IntegerToString(row)),
              text, (clr == 0 ? DS_COL_TEXT_SECONDARY : clr));
}
void DB_Title(int panel, string text) {
   DB_SetText(DB_Name(panel, "TT"), text, DS_COL_TITLE);
}

//════════════════════════════════════════════════════════════════════
//  COLOR HELPERS
//════════════════════════════════════════════════════════════════════
color DB_PnLColor(double pnl) {
   if(pnl > 0) return DS_COL_PROFIT;
   if(pnl < 0) return DS_COL_LOSS;
   return DS_COL_NEUTRAL;
}
color DB_MarginColor(double ml) {
   if(ml >= 300) return DS_COL_STATUS_OK;
   if(ml >= 200) return DS_COL_STATUS_WARN;
   if(ml >= 120) return DS_COL_STATUS_DANGER;
   return DS_COL_STATUS_CRIT;
}
color DB_StateColor(ENUM_SK_STATE s) {
   switch(s) {
      case S3_ACTIVE_TRADING: return DS_COL_STATUS_OK;
      case S4_HEDGE_ACTIVE:   return DS_COL_HEDGE;
      case S5_RECOVERY:       return DS_COL_STATUS_WARN;
      case S6_SAFETY_FREEZE:  return DS_COL_STATUS_DANGER;
      case S7_SAFETY_PAUSED:  return DS_COL_STATUS_DANGER;
      case S8_EMERGENCY:      return DS_COL_STATUS_CRIT;
      default:                return DS_COL_TEXT_DIM;
   }
}

//════════════════════════════════════════════════════════════════════
//  HIDE / SHOW PANEL OBJECTS
//  Hiding = set OBJPROP_HIDDEN true + OBJPROP_COLOR to background
//  (MQL5 doesn't support layered show/hide — we move objects off-screen
//   by toggling visibility and making them transparent to clicks.)
//════════════════════════════════════════════════════════════════════

void DB_SetPanelVisible(int panelId, int lineCount, bool visible) {
   // MQL5: OBJPROP_TIMEFRAMES bitmask — 0 = hidden on all TFs, OBJ_ALL_PERIODS = visible.
   // OBJ_NO_PERIODS does NOT exist in MQL5; use literal 0 instead.
   long tfFlags = visible ? OBJ_ALL_PERIODS : 0;
   string suffix[] = {"BG", "TB", "TT"};
   for(int k = 0; k < ArraySize(suffix); k++) {
      string n = DB_Name(panelId, suffix[k]);
      if(ObjectFind(DB_CHART_ID, n) >= 0)
         ObjectSetInteger(DB_CHART_ID, n, OBJPROP_TIMEFRAMES, tfFlags);
   }
   for(int row = 0; row < lineCount; row++) {
      string rn = DB_Name(panelId, "R" + IntegerToString(row));
      if(ObjectFind(DB_CHART_ID, rn) >= 0)
         ObjectSetInteger(DB_CHART_ID, rn, OBJPROP_TIMEFRAMES, tfFlags);
   }
}

// Line counts per panel ID (1-indexed: panel 1..13, using same indices as original)
// TAB1(OVERVIEW):  P01(4), P02(3), P11(5)
// TAB2(GRID):      P03(5), P04(5), P10(4)
// TAB3(AI/ML):     P06(3), P09(3), P13(3)
// TAB4(SAFETY):    P05(3), P07(2), P08(3)
// TAB5(CALENDAR):  P12(3)
int DB_GetLineCount(int panelId) {
   switch(panelId) {
      case 1:  return 4;    // EA Status
      case 2:  return 3;    // Market Regime
      case 3:  return 5;    // Buy Grid
      case 4:  return 5;    // Sell Grid
      case 5:  return 3;    // Hedge Status
      case 6:  return 3;    // No-Loss Booking
      case 7:  return 2;    // FC-Prevention
      case 8:  return 3;    // Circuit Breaker
      case 9:  return 3;    // Semi-Auto
      case 10: return 4;    // Pending Trees
      case 11: return 5;    // Performance Today
      case 12: return 3;    // Economic Calendar
      case 13: return 3;    // Adaptive Learning
      case 14: return 7;    // AI Scores (NEW — Pure AI confluence display)
      case 15: return 4;    // Analysis Engine (NEW — AE state + last report)
      case 16: return 6;    // Toggles (NEW — 12 runtime toggles, 2 per row)
   }
   return 3;
}

// Panels belonging to each tab (panel IDs in draw order).
// Fills the passed panels[] reference array and returns count.
// Uses explicit ArrayResize + assignment — no local array initialiser
// required (MQL5-safe for all build versions).
// DB_TabPanels — returns the panel IDs belonging to each tab.
// NEW 6-TAB LAYOUT:
//   Tab 1 OVERVIEW:  P01(Status), P02(Regime), P11(Perf), P16(Toggles)
//   Tab 2 GRID:      P03(BuyGrid), P04(SellGrid), P10(PendingTrees)
//   Tab 3 AI/ML:     P14(AI Scores*NEW), P09(Semi-Auto), P13(Adaptive)
//   Tab 4 SAFETY:    P05(Hedge), P06(No-Loss), P07(FC-Prev), P08(CB)
//   Tab 5 NEWS:      P12(Calendar)
//   Tab 6 ANALYSIS:  P15(Analysis Engine*NEW)
// *P06 moved from Tab 3 to Tab 4 — Tab 3 now dedicated to AI/ML data.
int DB_TabPanels(int tab, int &panels[]) {
   if(tab == 1) {
      ArrayResize(panels, 4);
      panels[0]=1; panels[1]=2; panels[2]=11; panels[3]=16;
      return 4;
   }
   if(tab == 2) {
      ArrayResize(panels, 3);
      panels[0]=3; panels[1]=4; panels[2]=10;
      return 3;
   }
   if(tab == 3) {
      // AI/ML tab — P14 first (real AI scores), then Semi-Auto, Adaptive
      ArrayResize(panels, 3);
      panels[0]=14; panels[1]=9; panels[2]=13;
      return 3;
   }
   if(tab == 4) {
      // Safety tab — all 4 protection panels (P06 No-Loss moved here from Tab 3)
      ArrayResize(panels, 4);
      panels[0]=5; panels[1]=6; panels[2]=7; panels[3]=8;
      return 4;
   }
   if(tab == 5) {
      ArrayResize(panels, 1);
      panels[0]=12;
      return 1;
   }
   if(tab == 6) {
      ArrayResize(panels, 1);
      panels[0]=15;
      return 1;
   }
   return 0;
}

//════════════════════════════════════════════════════════════════════
//  TAB BAR CREATION
//  5 OBJ_BUTTON objects across the top of the panel area.
//  Active tab: DS_COL_BORDER_ACCENT background.
//  Inactive:   DS_COL_BG_PRIMARY background.
//════════════════════════════════════════════════════════════════════

void DB_CreateTabBar() {
   int totalW  = DB_PANEL_WIDTH;
   int tabW    = (totalW - DB_TAB_GAP * (DB_TAB_COUNT - 1)) / DB_TAB_COUNT;
   int xOrigin = DB_X_FROM_RIGHT + DB_PANEL_WIDTH;  // right-edge X distance

   for(int t = 1; t <= DB_TAB_COUNT; t++) {
      int xOff = xOrigin - (t - 1) * (tabW + DB_TAB_GAP);
      bool isActive = (t == g_DB_ActiveTab);
      color bgClr     = isActive ? DS_COL_BORDER_ACCENT : DS_COL_BG_PRIMARY;
      color textClr   = isActive ? DS_COL_TITLE : DS_COL_TEXT_SECONDARY;
      color borderClr = isActive ? DS_COL_HIGHLIGHT : DS_COL_BORDER;

      DB_CreateButton(DB_TabName(t), xOff, DB_TAB_Y_TOP, tabW, DB_TAB_HEIGHT,
                      g_DB_TabLabels[t - 1], bgClr, textClr, borderClr);
   }
}

void DB_UpdateTabBar() {
   int totalW = DB_PANEL_WIDTH;
   int tabW   = (totalW - DB_TAB_GAP * (DB_TAB_COUNT - 1)) / DB_TAB_COUNT;

   for(int t = 1; t <= DB_TAB_COUNT; t++) {
      string n = DB_TabName(t);
      if(ObjectFind(DB_CHART_ID, n) < 0) continue;
      bool isActive = (t == g_DB_ActiveTab);
      color bgClr     = isActive ? DS_COL_BORDER_ACCENT : DS_COL_BG_PRIMARY;
      color textClr   = isActive ? DS_COL_TITLE : DS_COL_TEXT_SECONDARY;
      color borderClr = isActive ? DS_COL_HIGHLIGHT : DS_COL_BORDER;
      ObjectSetInteger(DB_CHART_ID, n, OBJPROP_BGCOLOR,      bgClr);
      ObjectSetInteger(DB_CHART_ID, n, OBJPROP_COLOR,        textClr);
      ObjectSetInteger(DB_CHART_ID, n, OBJPROP_BORDER_COLOR, borderClr);
      // Reset button state so it does not stay "pressed"
      ObjectSetInteger(DB_CHART_ID, n, OBJPROP_STATE, false);
   }
}

//════════════════════════════════════════════════════════════════════
//  SHOW ACTIVE TAB PANELS / HIDE ALL OTHERS
//════════════════════════════════════════════════════════════════════

void DB_ApplyTabVisibility() {
   for(int tab = 1; tab <= DB_TAB_COUNT; tab++) {
      int panels[];
      int cnt = DB_TabPanels(tab, panels);
      bool visible = (tab == g_DB_ActiveTab);
      for(int k = 0; k < cnt; k++)
         DB_SetPanelVisible(panels[k], DB_GetLineCount(panels[k]), visible);
   }
   // Grid tab (tab 2) standalone buttons — show when tab 2 active, hide otherwise
   bool gridVisible = (g_DB_ActiveTab == 2);
   long gridTF = gridVisible ? OBJ_ALL_PERIODS : 0;
   string gridButtons[] = {"SK_DB_GRID_BUY", "SK_DB_GRID_SELL", "SK_DB_GRID_CLOSE_ALL"};
   for(int i = 0; i < ArraySize(gridButtons); i++) {
      if(ObjectFind(DB_CHART_ID, gridButtons[i]) >= 0)
         ObjectSetInteger(DB_CHART_ID, gridButtons[i], OBJPROP_TIMEFRAMES, gridTF);
   }
   // Analysis tab (tab 6) standalone buttons — show when tab 6 active, hide otherwise
   bool aeVisible = (g_DB_ActiveTab == 6);
   long aeTF = aeVisible ? OBJ_ALL_PERIODS : 0;
   string aeButtons[] = {"SK_DB_AE_FULL", "SK_DB_AE_QUICK"};
   for(int i = 0; i < ArraySize(aeButtons); i++) {
      if(ObjectFind(DB_CHART_ID, aeButtons[i]) >= 0)
         ObjectSetInteger(DB_CHART_ID, aeButtons[i], OBJPROP_TIMEFRAMES, aeTF);
   }
   // Toggle buttons (Tab 1 OVERVIEW only) — show when tab 1 active, hide otherwise
   bool tglVisible = (g_DB_ActiveTab == 1);
   long tglTF = tglVisible ? OBJ_ALL_PERIODS : 0;
   for(int t = 1; t <= 12; t++) {
      string tglName = "SK_DB_TGL_" + IntegerToString(t);
      if(ObjectFind(DB_CHART_ID, tglName) >= 0)
         ObjectSetInteger(DB_CHART_ID, tglName, OBJPROP_TIMEFRAMES, tglTF);
   }
}

//════════════════════════════════════════════════════════════════════
//  SWITCH TO TAB (called from OnChartEvent + keyboard handler)
//════════════════════════════════════════════════════════════════════

void Dashboard_SetTab(int tab) {
   if(tab < 1 || tab > DB_TAB_COUNT) return;
   if(tab == g_DB_ActiveTab) return;
   g_DB_ActiveTab = tab;
   DB_UpdateTabBar();
   DB_ApplyTabVisibility();
   ChartRedraw(DB_CHART_ID);
   Log_Add(LOG_INFO, StringFormat(
      "📊 [DB] Tab switched → %s", g_DB_TabLabels[tab - 1]));
}

//════════════════════════════════════════════════════════════════════
//  DASHBOARD CLICK HANDLER
//  Call from OnChartEvent when id==CHARTEVENT_OBJECT_CLICK.
//  Returns true if the click was consumed by the dashboard.
//════════════════════════════════════════════════════════════════════

bool Dashboard_OnClick(const string &sparam) {
   // ── Tab bar clicks — "SK_DB_TAB_1" … "SK_DB_TAB_6" ─────────────
   for(int t = 1; t <= DB_TAB_COUNT; t++) {
      if(sparam == DB_TabName(t)) {
         Dashboard_SetTab(t);
         return true;
      }
   }

   // ── Analysis Engine action buttons ───────────────────────────────
   if(sparam == "SK_DB_AE_FULL") {
      AE_RequestAnalysis();
      Log_Add(LOG_INFO, "📊 [DB] Full Analysis triggered via chart button");
      Dashboard_Update();
      return true;
   }
   if(sparam == "SK_DB_AE_QUICK") {
      AE_RequestQuick();
      Log_Add(LOG_INFO, "📊 [DB] Quick Analysis triggered via chart button");
      Dashboard_Update();
      return true;
   }

   // ── Tab 2 GRID: manual one-click BUY L1 / SELL L1 / CLOSE ALL ────
   if(sparam == "SK_DB_GRID_BUY") {
      if(!g_Toggle_Grid) {
         Log_Add(LOG_WARNING, "⚠️ [DB] Manual BUY L1 blocked — Grid toggle is OFF");
      } else {
         double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
         bool ok = GE_PlaceGridLevel(DIR_BUY, 1, ask);
         Log_Add(LOG_INFO, ok
            ? StringFormat("🔵 [DB] Manual BUY L1 opened @ %.5f", ask)
            : "⚠️ [DB] Manual BUY L1 failed — check safety gate / margin");
      }
      Dashboard_Update();
      return true;
   }
   if(sparam == "SK_DB_GRID_SELL") {
      if(!g_Toggle_Grid) {
         Log_Add(LOG_WARNING, "⚠️ [DB] Manual SELL L1 blocked — Grid toggle is OFF");
      } else {
         double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
         bool ok = GE_PlaceGridLevel(DIR_SELL, 1, bid);
         Log_Add(LOG_INFO, ok
            ? StringFormat("🔴 [DB] Manual SELL L1 opened @ %.5f", bid)
            : "⚠️ [DB] Manual SELL L1 failed — check safety gate / margin");
      }
      Dashboard_Update();
      return true;
   }
   if(sparam == "SK_DB_GRID_CLOSE_ALL") {
      EntryEngine_CloseAll("Manual: chart button Tab2");
      Log_Add(LOG_WARNING, "✖  [DB] CLOSE ALL triggered via chart button");
      Dashboard_Update();
      return true;
   }

   // ── Runtime Toggle buttons (named "SK_DB_TGL_N" for toggle N) ───
   // Each click flips the corresponding g_Toggle_* global and redisplays.
   if(sparam == "SK_DB_TGL_1")  { g_Toggle_Grid         = !g_Toggle_Grid;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle Grid → " + (g_Toggle_Grid?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_2")  { g_Toggle_AutoDetect   = !g_Toggle_AutoDetect;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle AutoDetect → " + (g_Toggle_AutoDetect?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_3")  { g_Toggle_Hedge        = !g_Toggle_Hedge;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle Hedge → " + (g_Toggle_Hedge?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_4")  { g_Toggle_Breakeven    = !g_Toggle_Breakeven;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle Breakeven → " + (g_Toggle_Breakeven?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_5")  { g_Toggle_Telegram     = !g_Toggle_Telegram;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle Telegram → " + (g_Toggle_Telegram?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_6")  { g_Toggle_Voice        = !g_Toggle_Voice;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle Voice → " + (g_Toggle_Voice?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_7")  { g_Toggle_VolumeFilter = !g_Toggle_VolumeFilter;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle VolumeFilter → " + (g_Toggle_VolumeFilter?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_8")  { g_Toggle_TrendFilter  = !g_Toggle_TrendFilter;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle TrendFilter → " + (g_Toggle_TrendFilter?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_9")  { g_Toggle_DynamicTP    = !g_Toggle_DynamicTP;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle DynamicTP → " + (g_Toggle_DynamicTP?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_10") { g_Toggle_NoLoss       = !g_Toggle_NoLoss;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle NoLoss → " + (g_Toggle_NoLoss?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_11") { g_Toggle_FCPrev       = !g_Toggle_FCPrev;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle FCPrev → " + (g_Toggle_FCPrev?"ON":"OFF"));
      Dashboard_Update(); return true; }
   if(sparam == "SK_DB_TGL_12") { g_Toggle_Adaptive     = !g_Toggle_Adaptive;
      Log_Add(LOG_INFO, "🔘 [DB] Toggle Adaptive → " + (g_Toggle_Adaptive?"ON":"OFF"));
      Dashboard_Update(); return true; }

   // ── Semi-Auto approve / reject ────────────────────────────────────
   if(StringFind(sparam, "SK_DB_SA_APPROVE") >= 0) {
      if(SS_SemiAuto_IsPending()) {
         bool ok = SS_SemiAuto_Approve();
         Log_Add(LOG_INFO, ok ? "✅ Semi-Auto APPROVED via chart" : "⚠️ Semi-Auto APPROVE failed");
      }
      Dashboard_Update();
      return true;
   }
   if(StringFind(sparam, "SK_DB_SA_REJECT") >= 0) {
      if(SS_SemiAuto_IsPending()) SS_SemiAuto_Reject();
      Dashboard_Update();
      return true;
   }

   // ── CB Resume prompt ──────────────────────────────────────────────
   if(StringFind(sparam, "SK_CB_RESUME") >= 0) {
      Comment("CB active. Use /cb_resume <32-char-code> in Telegram.");
      return true;
   }
   return false;
}

//════════════════════════════════════════════════════════════════════
//  PANEL CONTENT UPDATE FUNCTIONS (per original panel ID)
//════════════════════════════════════════════════════════════════════

// Panel 1 — EA STATUS (4 rows)
void DB_Update_P01() {
   DB_Title(1, "⚡ SK STOP BOT v" SK_EA_VERSION);
   double spreadPips = (g_PipSize > 0)
      ? ((int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) * _Point) / g_PipSize : 0;
   DB_Row(1, 0, "State: " + SK_StateStr(g_State), DB_StateColor(g_State));
   DB_Row(1, 1, "Session: " + SK_SessionStrEx(g_Session), DS_COL_TEXT_PRIMARY);
   DB_Row(1, 2, StringFormat("Spread: %.1f pips | Symbol: %s", spreadPips, _Symbol),
          (spreadPips > (double)g_P_MaxSpread) ? DS_COL_STATUS_DANGER : DS_COL_STATUS_OK);
   DB_Row(1, 3, StringFormat("Balance: $%.2f  Equity: $%.2f",
          AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY)), DS_COL_TEXT_PRIMARY);
}

// Panel 2 — MARKET REGIME (3 rows)
void DB_Update_P02() {
   DB_Title(2, "📈 MARKET REGIME");
   DB_Row(2, 0, "Regime: " + SK_RegimeStr(g_Regime), DS_COL_TEXT_PRIMARY);
   DB_Row(2, 1, StringFormat("ATR(14): %.5f  = %.1f pips",
          g_CurrentATR, (g_PipSize > 0 ? g_CurrentATR / g_PipSize : 0)), DS_COL_TEXT_SECONDARY);
   DB_Row(2, 2, StringFormat("EMA20: %.5f | EMA50: %.5f", g_EMA20, g_EMA50),
          (g_EMA20 > g_EMA50) ? DS_COL_BUY : DS_COL_SELL);
}

// Panel 3 — BUY GRID (5 rows)
void DB_Update_P03() {
   DB_Title(3, "🔵 BUY GRID");
   int buyPos    = EE_CountPositions(DIR_BUY);
   double buyPnL = ExitEngine_FloatingPnL(DIR_BUY);
   DB_Row(3, 0, StringFormat("Levels: L%d of %d  |  Pos: %d",
          g_BuySession.maxLevelReached, g_P_MaxGridLevels, buyPos),
          buyPos > 0 ? DS_COL_BUY : DS_COL_TEXT_DIM);
   DB_Row(3, 1, StringFormat("AvgEntry: %.5f  |  Lots: %.2f",
          g_BuySession.avgEntryPrice, g_BuySession.totalLots), DS_COL_TEXT_SECONDARY);
   DB_Row(3, 2, StringFormat("Floating: %s", SK_FormatMoney(buyPnL)), DB_PnLColor(buyPnL));
   DB_Row(3, 3, StringFormat("Hedge: %s  |  ShadowHedge: %s",
          g_BuySession.hedgeActive ? "ACTIVE" : "none",
          g_BuySession.shadowHedgeActive ? "ACTIVE" : "none"),
          g_BuySession.hedgeActive ? DS_COL_HEDGE : DS_COL_TEXT_DIM);
   DB_Row(3, 4, StringFormat("GridSpacing: %d pips  |  ATR mode: %s",
          g_BuySession.spacingAtOpen, (ATRGridFactor > 0) ? "ON" : "OFF"), DS_COL_TEXT_DIM);
}

// Panel 4 — SELL GRID (5 rows)
void DB_Update_P04() {
   DB_Title(4, "🔴 SELL GRID");
   int sellPos    = EE_CountPositions(DIR_SELL);
   double sellPnL = ExitEngine_FloatingPnL(DIR_SELL);
   DB_Row(4, 0, StringFormat("Levels: L%d of %d  |  Pos: %d",
          g_SellSession.maxLevelReached, g_P_MaxGridLevels, sellPos),
          sellPos > 0 ? DS_COL_SELL : DS_COL_TEXT_DIM);
   DB_Row(4, 1, StringFormat("AvgEntry: %.5f  |  Lots: %.2f",
          g_SellSession.avgEntryPrice, g_SellSession.totalLots), DS_COL_TEXT_SECONDARY);
   DB_Row(4, 2, StringFormat("Floating: %s", SK_FormatMoney(sellPnL)), DB_PnLColor(sellPnL));
   DB_Row(4, 3, StringFormat("Hedge: %s  |  ShadowHedge: %s",
          g_SellSession.hedgeActive ? "ACTIVE" : "none",
          g_SellSession.shadowHedgeActive ? "ACTIVE" : "none"),
          g_SellSession.hedgeActive ? DS_COL_HEDGE : DS_COL_TEXT_DIM);
   DB_Row(4, 4, StringFormat("GridSpacing: %d pips  |  ATR mode: %s",
          g_SellSession.spacingAtOpen, (ATRGridFactor > 0) ? "ON" : "OFF"), DS_COL_TEXT_DIM);
}

// Panel 5 — HEDGE STATUS (3 rows)
void DB_Update_P05() {
   DB_Title(5, "🛡️ HEDGE STATUS");
   DB_Row(5, 0, HM_StatusLine(DIR_BUY),
          HedgeManager_IsHedgeActive(DIR_BUY) ? DS_COL_HEDGE : DS_COL_TEXT_DIM);
   DB_Row(5, 1, HM_StatusLine(DIR_SELL),
          HedgeManager_IsHedgeActive(DIR_SELL) ? DS_COL_HEDGE : DS_COL_TEXT_DIM);
   double lockedB = HedgeManager_LockedLoss(DIR_BUY);
   double lockedS = HedgeManager_LockedLoss(DIR_SELL);
   DB_Row(5, 2, StringFormat("Locked B: %s  S: %s",
          SK_FormatMoney(lockedB), SK_FormatMoney(lockedS)),
          (lockedB < 0 || lockedS < 0) ? DS_COL_LOSS : DS_COL_TEXT_DIM);
}

// Panel 6 — NO-LOSS AUTO-BOOKING (3 rows)
void DB_Update_P06() {
   DB_Title(6, "💰 NO-LOSS BOOKING");
   string nlStateStr;
   switch(SafetySystems_NLState()) {
      case NL_MONITORING:    nlStateStr = "MONITORING"; break;
      case NL_TRIGGERED:     nlStateStr = "ARMED";      break;
      case NL_PARTIAL_CLOSE: nlStateStr = "BOOKING";    break;
      case NL_LOCKED:        nlStateStr = "LOCKED";     break;
      case NL_RESET:         nlStateStr = "RESET";      break;
      default:               nlStateStr = "UNKNOWN";    break;
   }
   color nlClr = (SafetySystems_NLState() == NL_TRIGGERED) ? DS_COL_STATUS_WARN
              : (SafetySystems_NLState() == NL_LOCKED)      ? DS_COL_STATUS_OK
              : DS_COL_TEXT_DIM;
   DB_Row(6, 0, StringFormat("State: %s  |  Enabled: %s",
          nlStateStr, EnableNoLossAutoBooking ? "YES" : "NO"), nlClr);
   DB_Row(6, 1, StringFormat("Threshold: $%.2f  |  Peak: $%.2f",
          NoLossTriggerUSD, SafetySystems_NLPeak()), DS_COL_TEXT_SECONDARY);
   DB_Row(6, 2, StringFormat("Total Float: %s",
          SK_FormatMoney(ExitEngine_TotalFloatingPnL())),
          DB_PnLColor(ExitEngine_TotalFloatingPnL()));
}

// Panel 7 — FC-PREVENTION (2 rows)
void DB_Update_P07() {
   DB_Title(7, "🔧 FC-PREVENTION");
   double marginLvl = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);
   DB_Row(7, 0, StringFormat("Tier: %s  |  Margin: %.0f%%",
          SK_FCTierStr(g_FCTier), marginLvl), DB_MarginColor(marginLvl));
   long rem = SafetySystems_FCForceRemaining();
   DB_Row(7, 1,
          SafetySystems_FCForceTimer()
            ? StringFormat("FORCE TIMER: %lds remaining", rem)
            : StringFormat("MaxDrawdown: %.1f%% / %.1f%%", g_MaxDrawdownPct, MaxDrawdownPercent),
          SafetySystems_FCForceTimer() ? DS_COL_STATUS_CRIT : DS_COL_TEXT_DIM);
}

// Panel 8 — CIRCUIT BREAKER (3 rows)
void DB_Update_P08() {
   DB_Title(8, "🚨 CIRCUIT BREAKER");
   bool cbActive = SafetySystems_CBActive();
   DB_Row(8, 0,
          cbActive ? "STATUS: 🚨 ACTIVE" : "STATUS: ✅ STANDBY",
          cbActive ? DS_COL_STATUS_CRIT : DS_COL_STATUS_OK);
   DB_Row(8, 1,
          cbActive ? "Trigger: " + SafetySystems_CBTrigger() : "All 5 triggers clear",
          cbActive ? DS_COL_STATUS_DANGER : DS_COL_TEXT_DIM);
   DB_Row(8, 2,
          cbActive ? "Resume code: " + SafetySystems_CBResumeCode()
                   : "KeepOpen: " + (g_SS_CB_KeepOpen ? "YES" : "NO"),
          cbActive ? DS_COL_HIGHLIGHT : DS_COL_TEXT_DIM);
}

// Panel 9 — SEMI-AUTO (3 rows + inline approve/reject buttons)
void DB_Update_P09() {
   DB_Title(9, "🤖 SEMI-AUTO");
   bool pending = SS_SemiAuto_IsPending();
   DB_Row(9, 0,
          pending ? "PENDING SUGGESTION"
                  : (SemiAutoMode ? "Armed — awaiting signal" : "Mode: OFF"),
          pending ? DS_COL_HIGHLIGHT
                  : (SemiAutoMode ? DS_COL_STATUS_WARN : DS_COL_TEXT_DIM));
   if(pending) {
      DB_Row(9, 1, StringFormat("  %s @ %.5f  Conf: %d%%",
             SK_DirStr(g_SemiAutoSug.direction),
             g_SemiAutoSug.proposedEntry, g_SemiAutoSug.confidenceScore),
             (g_SemiAutoSug.direction == DIR_BUY) ? DS_COL_BUY : DS_COL_SELL);
      long expSec = (long)(g_SemiAutoSug.expiresAt - TimeCurrent());
      DB_Row(9, 2, StringFormat("  Expires: %lds | [Approve] [Reject]",
             MathMax(0, expSec)), (expSec < 10) ? DS_COL_STATUS_CRIT : DS_COL_TEXT_DIM);
   } else {
      DB_Row(9, 1, "  No pending suggestion", DS_COL_TEXT_DIM);
      DB_Row(9, 2, "  /approve /reject /skip via Telegram", DS_COL_TEXT_DIM);
   }
}

// Panel 10 — PENDING TREES (4 rows)
void DB_Update_P10() {
   DB_Title(10, "🌳 PENDING TREES");
   DB_Row(10, 0, PendingTrees_StatusLine(PT_BUY_STOP),
          (g_Trees[PT_BUY_STOP].state == PEND_ACTIVE) ? DS_COL_BUY : DS_COL_TEXT_DIM);
   DB_Row(10, 1, PendingTrees_StatusLine(PT_SELL_STOP),
          (g_Trees[PT_SELL_STOP].state == PEND_ACTIVE) ? DS_COL_SELL : DS_COL_TEXT_DIM);
   DB_Row(10, 2, PendingTrees_StatusLine(PT_BUY_LIMIT),
          (g_Trees[PT_BUY_LIMIT].state == PEND_ACTIVE) ? DS_COL_BUY : DS_COL_TEXT_DIM);
   DB_Row(10, 3, PendingTrees_StatusLine(PT_SELL_LIMIT),
          (g_Trees[PT_SELL_LIMIT].state == PEND_ACTIVE) ? DS_COL_SELL : DS_COL_TEXT_DIM);
}

// Panel 11 — PERFORMANCE (5 rows)
void DB_Update_P11() {
   DB_Title(11, "📊 PERFORMANCE");
   double equity      = AccountInfoDouble(ACCOUNT_EQUITY);
   double balance     = AccountInfoDouble(ACCOUNT_BALANCE);
   double freeMargin  = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   DB_Row(11, 0, StringFormat("Today: %d trades | TP: %d | SL: %d",
          g_TotalTodayTrades, g_TodayTPHits, g_TodaySLHits), DS_COL_TEXT_PRIMARY);
   DB_Row(11, 1, StringFormat("Daily PnL: %s", SK_FormatMoney(g_DailyClosedPnL)),
          DB_PnLColor(g_DailyClosedPnL));
   DB_Row(11, 2, StringFormat("Streak: W%d / L%d  |  MaxDD: %.1f%%",
          g_ConsecWins, g_ConsecLosses, g_MaxDrawdownPct),
          (g_ConsecLosses >= 3) ? DS_COL_STATUS_DANGER : DS_COL_TEXT_SECONDARY);
   DB_Row(11, 3, StringFormat("Free Margin: $%.2f", freeMargin),
          (freeMargin < 500) ? DS_COL_STATUS_WARN : DS_COL_TEXT_SECONDARY);
   DB_Row(11, 4, StringFormat("Peak Equity: $%.2f  |  Now: $%.2f",
          g_PeakEquity, equity), DB_PnLColor(equity - balance));
}

// Panel 12 — ECONOMIC CALENDAR (3 rows)
void DB_Update_P12() {
   DB_Title(12, "📰 ECONOMIC CALENDAR");
   if(!UseNewsFilter) {
      DB_Row(12, 0, "News filter: DISABLED", DS_COL_TEXT_DIM);
      DB_Row(12, 1, "--", DS_COL_TEXT_DIM);
      DB_Row(12, 2, "--", DS_COL_TEXT_DIM);
      return;
   }
   SK_NewsEvent nearest;
   bool found = false;
   datetime nowt = TimeCurrent();
   for(int i = 0; i < g_NewsEventCount; i++) {
      if(g_NewsEvents[i].eventTime > nowt) {
         if(!found || g_NewsEvents[i].eventTime < nearest.eventTime) {
            nearest = g_NewsEvents[i];
            found = true;
         }
      }
   }
   if(!found) {
      DB_Row(12, 0, "No upcoming events", DS_COL_TEXT_DIM);
      DB_Row(12, 1, "--", DS_COL_TEXT_DIM);
   } else {
      long secUntil = (long)(nearest.eventTime - nowt);
      string countdown = StringFormat("%dh %dm", (int)(secUntil / 3600), (int)((secUntil % 3600) / 60));
      color impactClr = (nearest.impactLevel == 3) ? DS_COL_STATUS_CRIT
                      : (nearest.impactLevel == 2) ? DS_COL_STATUS_WARN : DS_COL_TEXT_SECONDARY;
      DB_Row(12, 0, StringFormat("[%s] %s", nearest.currency, nearest.title), impactClr);
      DB_Row(12, 1, StringFormat("In: %s  |  %s",
             countdown, TimeToString(nearest.eventTime, TIME_DATE | TIME_MINUTES)), DS_COL_TEXT_SECONDARY);
   }
   DB_Row(12, 2, g_NewsBlockActive ? "🚫 NEWS BLOCK ACTIVE" : "Trading: ALLOWED",
          g_NewsBlockActive ? DS_COL_STATUS_CRIT : DS_COL_STATUS_OK);
}

// Panel 13 — ADAPTIVE LEARNING (3 rows)
void DB_Update_P13() {
   DB_Title(13, "🔄 ADAPTIVE LEARNING");
   string adpStateStr;
   switch(g_AdpState) {
      case ADP_LEARNING:   adpStateStr = "LEARNING";   break;
      case ADP_ADAPTING:   adpStateStr = "ADAPTING";   break;
      case ADP_MONITORING: adpStateStr = "MONITORING"; break;
      case ADP_RESET:      adpStateStr = "RESET";      break;
      default:             adpStateStr = "IDLE";       break;
   }
   color adpClr = (g_AdpState == ADP_ADAPTING) ? DS_COL_STATUS_WARN
               : (g_AdpState == ADP_LEARNING)   ? DS_COL_BUY : DS_COL_TEXT_DIM;
   DB_Row(13, 0, StringFormat("State: %s  |  Enabled: %s",
          adpStateStr, EnableAdaptiveLearning ? "YES" : "NO"), adpClr);
   DB_Row(13, 1, StringFormat("Lot: %.2f  |  TP: %d  |  Grid: %d",
          g_P_LotSize, g_P_TakeProfit, g_P_GridSpacing), DS_COL_TEXT_SECONDARY);
   string lastRev = (g_LastAdaptiveReview > 0)
      ? TimeToString(g_LastAdaptiveReview, TIME_DATE) : "Never";
   DB_Row(13, 2, "Last review: " + lastRev, DS_COL_TEXT_DIM);
}

// ════════════════════════════════════════════════════════════════════
// Panel 14 — AI SCORES (7 rows) — reads Core snapshot (g_AI_Snap_*)
// NOT g_AI_LastDecision (defined in AIEngine — include order conflict).
// ════════════════════════════════════════════════════════════════════
void DB_Update_P14() {
   DB_Title(14, "🧠 AI CONFLUENCE SCORES");
   bool aiEnabled = EnableAIEngine;
   if(!aiEnabled) {
      DB_Row(14, 0, "AIEngine: DISABLED (EnableAIEngine=false)", DS_COL_TEXT_DIM);
      for(int r = 1; r <= 6; r++) DB_Row(14, r, "--", DS_COL_TEXT_DIM);
      return;
   }
   // BUY/SELL confidence bars
   color buyC  = (g_AI_Snap_BuyConf  >= 70) ? DS_COL_STATUS_OK
               : (g_AI_Snap_BuyConf  >= 50) ? DS_COL_STATUS_WARN : DS_COL_TEXT_DIM;
   color sellC = (g_AI_Snap_SellConf >= 70) ? DS_COL_STATUS_OK
               : (g_AI_Snap_SellConf >= 50) ? DS_COL_STATUS_WARN : DS_COL_TEXT_DIM;
   DB_Row(14, 0, StringFormat("BUY  Conf: %.1f%%  %s",
          g_AI_Snap_BuyConf,
          (g_AI_Snap_BuyConf >= 70) ? "✅ SIGNAL" : "— wait"),
          buyC);
   DB_Row(14, 1, StringFormat("SELL Conf: %.1f%%  %s",
          g_AI_Snap_SellConf,
          (g_AI_Snap_SellConf >= 70) ? "✅ SIGNAL" : "— wait"),
          sellC);
   // ML sub-scores
   DB_Row(14, 2, StringFormat("ML  Buy: %.3f  |  ML  Sell: %.3f",
          g_AI_Snap_MLBuy, g_AI_Snap_MLSell),
          (g_AI_Snap_MLBuy > 0 || g_AI_Snap_MLSell > 0)
             ? DS_COL_TEXT_SECONDARY : DS_COL_TEXT_DIM);
   // SMC scores
   DB_Row(14, 3, StringFormat("SMC Buy: %.1f  |  SMC Sell: %.1f",
          g_AI_Snap_SMCBuy, g_AI_Snap_SMCSell), DS_COL_TEXT_SECONDARY);
   // Trend scores
   DB_Row(14, 4, StringFormat("Trend Buy: %.1f  |  Trend Sell: %.1f",
          g_AI_Snap_TrendBuy, g_AI_Snap_TrendSell), DS_COL_TEXT_SECONDARY);
   // Veto + semi-auto status
   string vetoStr = g_AI_Snap_VetoActive ? "🔴 VETO ACTIVE" : "✅ No Veto";
   string saStr   = g_AI_Snap_SemiAuto   ? "⏳ PENDING" : "—";
   color vetoClr  = g_AI_Snap_VetoActive ? DS_COL_STATUS_CRIT : DS_COL_STATUS_OK;
   DB_Row(14, 5, StringFormat("Veto: %s  |  SemiAuto: %s", vetoStr, saStr), vetoClr);
   // Runs today + last evaluation time
   string lastRunStr = (g_AI_Snap_LastRun > 0)
      ? TimeToString(g_AI_Snap_LastRun, TIME_MINUTES | TIME_SECONDS) : "--:--:--";
   DB_Row(14, 6, StringFormat("Runs: %d  |  Signals: %d  |  Last: %s",
          g_AI_Snap_RunsToday, g_AI_Snap_SigsToday, lastRunStr), DS_COL_TEXT_DIM);
}

// ════════════════════════════════════════════════════════════════════
// Panel 15 — ANALYSIS ENGINE (4 rows)
// Shows AE state, last report type, time, and progress.
// "Run Full" and "Quick" OBJ_BUTTON objects are created in
// Dashboard_Init() and handled in Dashboard_OnClick().
// ════════════════════════════════════════════════════════════════════
void DB_Update_P15() {
   DB_Title(15, "📊 ANALYSIS ENGINE");
   // AE State is tracked via AnalysisEngine_GetLastReport() return
   string lastReport = AnalysisEngine_GetLastReport();
   bool hasReport    = (StringLen(lastReport) > 5);
   DB_Row(15, 0, "Press ▶FULL or ⚡QUICK to run analysis", DS_COL_TEXT_DIM);
   if(hasReport) {
      // Trim to first 60 chars for display
      string snippet = (StringLen(lastReport) > 60)
         ? StringSubstr(lastReport, 0, 60) + "…" : lastReport;
      DB_Row(15, 1, snippet, DS_COL_TEXT_SECONDARY);
   } else {
      DB_Row(15, 1, "No report generated yet", DS_COL_TEXT_DIM);
   }
   DB_Row(15, 2, StringFormat("Mode: %s  | /analysis /quick /cluster /risk",
          PureAIConfluenceMode ? "Pure AI" : "6-Factor"), DS_COL_TEXT_DIM);
   // Row 3: F.3 last validation result (updates each tick after /validate)
   string f3sum = AE_GetLastF3Summary();
   if(f3sum != "")
      DB_Row(15, 3, "F.3 " + f3sum, AE_GetLastF3Approved() ? DS_COL_STATUS_OK : DS_COL_STATUS_DANGER);
   else
      DB_Row(15, 3, "F.3: no run yet  | /validate <BUY|SELL> <price>", DS_COL_TEXT_DIM);
}

// ════════════════════════════════════════════════════════════════════
// Panel 16 — RUNTIME TOGGLES (6 rows — 2 toggles per row)
// Shows live state of all 12 toggles (g_Toggle_* globals).
// Click button "SK_DB_TGL_N" to toggle item N (Dashboard_OnClick).
// ════════════════════════════════════════════════════════════════════
string DB_ToggleStr(bool on) { return on ? "🟢ON" : "🔴OFF"; }

void DB_Update_P16() {
   DB_Title(16, "🔘 RUNTIME TOGGLES  (click to flip)");
   // Clear the 6 placeholder text rows — buttons render on top of the panel bg
   for(int r = 0; r < 5; r++) DB_Row(16, r, "", DS_COL_TEXT_DIM);
   DB_Row(16, 5, "/toggle_* in Telegram also works", DS_COL_TEXT_DIM);

   // Live-update each of the 12 toggle OBJ_BUTTON objects
   bool   states[12];
   states[0]  = g_Toggle_Grid;         states[1]  = g_Toggle_AutoDetect;
   states[2]  = g_Toggle_Hedge;        states[3]  = g_Toggle_Breakeven;
   states[4]  = g_Toggle_Telegram;     states[5]  = g_Toggle_Voice;
   states[6]  = g_Toggle_VolumeFilter; states[7]  = g_Toggle_TrendFilter;
   states[8]  = g_Toggle_DynamicTP;    states[9]  = g_Toggle_NoLoss;
   states[10] = g_Toggle_FCPrev;       states[11] = g_Toggle_Adaptive;

   string labels[12];
   labels[0]  = "Grid";    labels[1]  = "AutoDet";
   labels[2]  = "Hedge";   labels[3]  = "Brkeven";
   labels[4]  = "Telegm";  labels[5]  = "Voice";
   labels[6]  = "VolFlt";  labels[7]  = "TrendFl";
   labels[8]  = "DynTP";   labels[9]  = "NoLoss";
   labels[10] = "FCPrev";  labels[11] = "Adaptive";

   for(int t = 0; t < 12; t++) {
      string nm = "SK_DB_TGL_" + IntegerToString(t + 1);
      if(ObjectFind(DB_CHART_ID, nm) < 0) continue;
      bool on   = states[t];
      string txt = labels[t] + (on ? ":ON" : ":OFF");
      ObjectSetString (DB_CHART_ID, nm, OBJPROP_TEXT,    txt);
      ObjectSetInteger(DB_CHART_ID, nm, OBJPROP_BGCOLOR,
                       on ? (long)DS_COL_STATUS_OK : (long)DS_COL_STATUS_DANGER);
      ObjectSetInteger(DB_CHART_ID, nm, OBJPROP_COLOR,   (long)DS_COL_TITLE);
      ObjectSetInteger(DB_CHART_ID, nm, OBJPROP_STATE,   false);  // reset pressed look
   }
}

//════════════════════════════════════════════════════════════════════
//  UPDATE ACTIVE TAB PANELS
//════════════════════════════════════════════════════════════════════

void DB_UpdateActiveTab() {
   switch(g_DB_ActiveTab) {
      case 1:  // OVERVIEW
         DB_Update_P01();
         DB_Update_P02();
         DB_Update_P11();
         DB_Update_P16();
         break;
      case 2:  // GRID
         DB_Update_P03();
         DB_Update_P04();
         DB_Update_P10();
         break;
      case 3:  // AI/ML — real AI scores (P14) + Semi-Auto + Adaptive
         DB_Update_P14();
         DB_Update_P09();
         DB_Update_P13();
         break;
      case 4:  // SAFETY — all 4 protection panels (P06 No-Loss moved here)
         DB_Update_P05();
         DB_Update_P06();
         DB_Update_P07();
         DB_Update_P08();
         break;
      case 5:  // NEWS CALENDAR
         DB_Update_P12();
         break;
      case 6:  // ANALYSIS ENGINE
         DB_Update_P15();
         break;
   }
}

//════════════════════════════════════════════════════════════════════
//  MAIN INIT — Create all panels + tab bar
//════════════════════════════════════════════════════════════════════

void Dashboard_Init(bool glassMode = false) {
   g_DB_GlassMode  = glassMode;
   g_DB_ActiveTab  = 1;

   // Content starts below the tab bar
   int contentTop = DB_TAB_Y_TOP + DB_TAB_HEIGHT + DB_PANEL_GAP;

   // Create all 13 panels at their Y positions per-tab.
   // We lay all panels out stacked from contentTop — tab switching
   // uses OBJPROP_TIMEFRAMES to hide inactive panels, not Y position.

   // Panels laid out stacked from contentTop per tab.
   // OBJPROP_TIMEFRAMES hides inactive tab panels — Y positions reuse contentTop for each tab.

   // ── TAB 1 OVERVIEW: P01(Status), P02(Regime), P11(Perf), P16(Toggles) ──
   int y = contentTop;
   y = DB_CreatePanel(1,  y, 4);
   y = DB_CreatePanel(2,  y, 3);
   y = DB_CreatePanel(11, y, 5);
   int p16Top = y;                   // Save Y before P16 for button positioning
   y = DB_CreatePanel(16, y, 6);

   // ── 12 TOGGLE BUTTONS inside P16 panel (2 per row, 6 rows) ──────────
   // Each named "SK_DB_TGL_N" (1-based) — click handled in Dashboard_OnClick().
   // Pair layout: col 0 = right button, col 1 = left button (CORNER_RIGHT_UPPER).
   {
      int xBase = DB_X_FROM_RIGHT + DB_PANEL_WIDTH - DB_PANEL_PADDING;
      int btnW  = (DB_PANEL_WIDTH - DB_PANEL_PADDING * 2 - 4) / 2;  // ~138px each
      int btnH  = DB_LINE_HEIGHT - 2;  // 16px — fits within one row slot
      int rowY0 = p16Top + DB_TITLE_HEIGHT + DB_PANEL_PADDING;

      bool   initStates[12];
      initStates[0]  = g_Toggle_Grid;         initStates[1]  = g_Toggle_AutoDetect;
      initStates[2]  = g_Toggle_Hedge;        initStates[3]  = g_Toggle_Breakeven;
      initStates[4]  = g_Toggle_Telegram;     initStates[5]  = g_Toggle_Voice;
      initStates[6]  = g_Toggle_VolumeFilter; initStates[7]  = g_Toggle_TrendFilter;
      initStates[8]  = g_Toggle_DynamicTP;    initStates[9]  = g_Toggle_NoLoss;
      initStates[10] = g_Toggle_FCPrev;       initStates[11] = g_Toggle_Adaptive;

      string initLabels[12];
      initLabels[0]  = "Grid";    initLabels[1]  = "AutoDet";
      initLabels[2]  = "Hedge";   initLabels[3]  = "Brkeven";
      initLabels[4]  = "Telegm";  initLabels[5]  = "Voice";
      initLabels[6]  = "VolFlt";  initLabels[7]  = "TrendFl";
      initLabels[8]  = "DynTP";   initLabels[9]  = "NoLoss";
      initLabels[10] = "FCPrev";  initLabels[11] = "Adaptive";

      for(int t = 0; t < 12; t++) {
         int row = t / 2;   // row 0..5
         int col = t % 2;   // col 0 (left pair) or 1 (right pair)
         int bY  = rowY0 + row * DB_LINE_HEIGHT + 1;
         // col 0: left button — further from right edge
         // col 1: right button — closer to right edge
         int bX  = xBase - col * (btnW + 4);
         bool on = initStates[t];
         DB_CreateButton(
            "SK_DB_TGL_" + IntegerToString(t + 1),
            bX, bY, btnW, btnH,
            initLabels[t] + (on ? ":ON" : ":OFF"),
            on ? DS_COL_STATUS_OK : DS_COL_STATUS_DANGER,
            DS_COL_TITLE,
            DS_COL_BORDER);
      }
   }

   // ── TAB 2 GRID: P03(BuyGrid), P04(SellGrid), P10(PendingTrees) ──────────
   y = contentTop;
   y = DB_CreatePanel(3,  y, 5);
   y = DB_CreatePanel(4,  y, 5);
   y = DB_CreatePanel(10, y, 4);

   // ── TAB 2 GRID: one-click manual entry / close buttons ───────────────────
   // Row 1 — BUY L1 (left) | SELL L1 (right)
   // Row 2 — CLOSE ALL full-width
   // Buttons are hidden when Tab 2 is not active (DB_ApplyTabVisibility).
   {
      int xBase = DB_X_FROM_RIGHT + DB_PANEL_WIDTH;
      int halfW = (DB_PANEL_WIDTH - 6) / 2;   // two side-by-side buttons with 6px gap
      int btnH  = 24;

      // "SK_DB_GRID_BUY"  → GE_PlaceGridLevel(DIR_BUY,  1, Ask)
      DB_CreateButton("SK_DB_GRID_BUY",
                      xBase,           y, halfW, btnH,
                      "▶ BUY L1",
                      DS_COL_BUY, DS_COL_BG_PRIMARY, DS_COL_BUY);
      // "SK_DB_GRID_SELL" → GE_PlaceGridLevel(DIR_SELL, 1, Bid)
      DB_CreateButton("SK_DB_GRID_SELL",
                      xBase - halfW - 6, y, halfW, btnH,
                      "▼ SELL L1",
                      DS_COL_SELL, DS_COL_BG_PRIMARY, DS_COL_SELL);
      y += btnH + DB_PANEL_GAP;

      // "SK_DB_GRID_CLOSE_ALL" → EntryEngine_CloseAll("Manual: chart button")
      DB_CreateButton("SK_DB_GRID_CLOSE_ALL",
                      xBase, y, DB_PANEL_WIDTH, btnH,
                      "✖  CLOSE ALL GRID POSITIONS",
                      DS_COL_BG_GLASS, DS_COL_STATUS_WARN, DS_COL_STATUS_DANGER);
   }

   // ── TAB 3 AI/ML: P14(AI Scores), P09(Semi-Auto), P13(Adaptive) ──────────
   y = contentTop;
   y = DB_CreatePanel(14, y, 7);   // NEW: AI confidence scores
   y = DB_CreatePanel(9,  y, 3);
   y = DB_CreatePanel(13, y, 3);

   // ── TAB 4 SAFETY: P05(Hedge), P06(No-Loss), P07(FC), P08(CB) ────────────
   y = contentTop;
   y = DB_CreatePanel(5,  y, 3);
   y = DB_CreatePanel(6,  y, 3);   // P06 moved from Tab 3 to here
   y = DB_CreatePanel(7,  y, 2);
   y = DB_CreatePanel(8,  y, 3);

   // ── TAB 5 NEWS: P12(Calendar) ────────────────────────────────────────────
   y = contentTop;
   DB_CreatePanel(12, y, 3);

   // ── TAB 6 ANALYSIS: P15(Analysis Engine state) + action buttons ──────────
   y = contentTop;
   y = DB_CreatePanel(15, y, 4);

   // Analysis action buttons — FULL ANALYSIS and QUICK ANALYSIS
   // Positioned below P15. Each button spans half the panel width minus gap.
   {
      int xBase = DB_X_FROM_RIGHT + DB_PANEL_WIDTH;
      int halfW = (DB_PANEL_WIDTH - 6) / 2;    // two buttons with 6px gap between
      int btnH  = 22;
      // "SK_DB_AE_FULL" → triggers AE_RequestAnalysis() (detailed, 800-1200 words)
      DB_CreateButton("SK_DB_AE_FULL",
                      xBase,           y, halfW, btnH,
                      "▶ FULL ANALYSIS",
                      DS_COL_BORDER_ACCENT, DS_COL_TITLE, DS_COL_HIGHLIGHT);
      // "SK_DB_AE_QUICK" → triggers AE_RequestQuick() (summary, 250-350 words)
      DB_CreateButton("SK_DB_AE_QUICK",
                      xBase - halfW - 6, y, halfW, btnH,
                      "⚡ QUICK",
                      DS_COL_BG_PRIMARY, DS_COL_TEXT_SECONDARY, DS_COL_BORDER);
   }

   // Tab bar (buttons on top — created LAST so they render above panels)
   DB_CreateTabBar();

   // Show only active tab panels
   DB_ApplyTabVisibility();

   g_DB_Initialised = true;
   ChartRedraw(DB_CHART_ID);
   UE_RegisterModule("Dashboard", "3.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "📊 [DB] Dashboard v3 initialised | 6 tabs | Mode: %s | ActiveTab: %s",
      g_DB_GlassMode ? "Glassmorphism" : "Standard", g_DB_TabLabels[g_DB_ActiveTab - 1]));
}

//════════════════════════════════════════════════════════════════════
//  MAIN UPDATE — Refresh active tab panels every N ticks
//════════════════════════════════════════════════════════════════════

void Dashboard_Update() {
   if(!g_DB_Initialised) return;

   g_DB_UpdateTick++;
   if(g_DB_UpdateTick < g_DB_UpdateEvery) return;
   g_DB_UpdateTick = 0;

   DB_UpdateActiveTab();
   ChartRedraw(DB_CHART_ID);
}

//════════════════════════════════════════════════════════════════════
//  DESTROY — Remove all dashboard objects (call from OnDeinit)
//════════════════════════════════════════════════════════════════════

void Dashboard_Destroy() {
   if(!g_DB_Initialised) return;
   int total = ObjectsTotal(DB_CHART_ID);
   for(int i = total - 1; i >= 0; i--) {
      string name = ObjectName(DB_CHART_ID, i);
      if(StringFind(name, DB_OBJ_PREFIX) == 0)
         ObjectDelete(DB_CHART_ID, name);
   }
   g_DB_Initialised = false;
   ChartRedraw(DB_CHART_ID);
   Log_Add(LOG_INFO, "📊 [DB] Dashboard destroyed");
}

//════════════════════════════════════════════════════════════════════
//  TOGGLE GLASS MODE
//════════════════════════════════════════════════════════════════════

void Dashboard_SetGlassMode(bool glass) {
   if(g_DB_GlassMode == glass) return;
   g_DB_GlassMode = glass;
   Dashboard_Destroy();
   Dashboard_Init(glass);
   Log_Add(LOG_INFO, StringFormat(
      "📊 [DB] Mode switched to: %s", glass ? "Glassmorphism" : "Standard"));
}

#endif // SK_STOP_BOT_DASHBOARD_MQH
