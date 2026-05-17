//+------------------------------------------------------------------+
//|  SK_STOP_BOT_GridEngine.mqh                                      |
//|  📐 Layer 4 — Grid Level Management: L1–L20 + ATR Dynamic        |
//|  Sprint 3 | Build 20260505                                       |
//|  Events E002–E008 (BUY grid additions) and mirrors (SELL)        |
//|  AUTH-02: max 20 levels | AUTH-10: pipSize formula throughout    |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_GRIDENGINE_MQH
#define SK_STOP_BOT_GRIDENGINE_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_EntryEngine.mqh"

//════════════════════════════════════════════════════════════════════
//  CONSTANTS — Gate matrix per level range (Part 05B)
//════════════════════════════════════════════════════════════════════
#define GE_MIN_MARGIN_L9_12   300.0   // L9–L12: EnableHighRiskGridMode + margin ≥300%
#define GE_MIN_MARGIN_L13_16  400.0   // L13–L16: EnableHighRiskGridMode + margin ≥400% + no hedge recovery
#define GE_MIN_MARGIN_L17_20  400.0   // L17–L20: EnableExtremeRiskGridMode + margin ≥400% (Part 6 §41)
#define GE_L17_CONFIRM_DELAY  60      // Part 6 §41: L17–L20 require 60s Telegram confirm before entry

//════════════════════════════════════════════════════════════════════
//  L17-L20 TELEGRAM CONFIRM GATE STATE (Part 6 §41)
//  When a level-17+ entry is triggered for the first time, a Telegram
//  alert is sent and a 60-second countdown starts.  Only after
//  GE_L17_CONFIRM_DELAY seconds have elapsed does GE_LevelGatePass
//  return true and allow the actual order.  The state is reset when
//  price recovers above the trigger so a fresh cycle restarts.
//════════════════════════════════════════════════════════════════════
datetime          g_GE_L17ConfirmTime  = 0;        // 0 = no active confirm pending
int               g_GE_L17ConfirmLevel = 0;        // level that triggered the confirm
ENUM_SK_TRADE_DIR g_GE_L17ConfirmDir  = DIR_BUY;  // direction of the pending confirm

//════════════════════════════════════════════════════════════════════
//  ATR DYNAMIC GRID SPACING
//  effectiveSpacing = clamp(round(ATR(14) × ATRGridFactor), MIN, MAX)
//  AUTH-10: all pip calcs use g_PipSize
//════════════════════════════════════════════════════════════════════

int GE_CalcEffectiveSpacing() {
   double pip = g_PipSize;
   if(pip <= 0 || g_CurrentATR <= 0) return g_P_GridSpacing;

   // Fixed mode
   if(LotSizingMethod != LOT_ATR_DYNAMIC && ATRGridFactor <= 0)
      return g_P_GridSpacing;

   // ATR dynamic mode
   double atrSpacingPips = (g_CurrentATR / pip) * ATRGridFactor;
   int    spacingPips    = (int)MathRound(atrSpacingPips);
   int    minSpacing     = 5;
   int    maxSpacing     = 50;
   spacingPips = (int)MathMax((double)minSpacing, MathMin((double)spacingPips, (double)maxSpacing));
   return spacingPips;
}

string GE_SpacingMode() {
   if(LotSizingMethod == LOT_ATR_DYNAMIC || ATRGridFactor > 0) return "ATR_DYNAMIC";
   return "FIXED";
}

//════════════════════════════════════════════════════════════════════
//  GRID LEVEL GATE MATRIX (Part 05B)
//════════════════════════════════════════════════════════════════════

bool GE_LevelGatePass(int level, ENUM_SK_TRADE_DIR dir) {
   if(level <= 8) return true; // L1–L8: always allowed

   double marginLvl = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);

   if(level >= 9 && level <= 12) {
      // Require: EnableHighRiskGridMode AND margin ≥ 300%
      if(!EnableHighRiskGridMode) {
         Log_Add(LOG_WARNING, StringFormat(
            "🚫 [GE] L%d BLOCKED: EnableHighRiskGridMode=false", level));
         return false;
      }
      if(marginLvl < GE_MIN_MARGIN_L9_12) {
         Log_Add(LOG_WARNING, StringFormat(
            "🚫 [GE] L%d BLOCKED: MarginLevel %.0f%% < 300%%", level, marginLvl));
         return false;
      }
      return true;
   }

   if(level >= 13 && level <= 16) {
      // Require: EnableHighRiskGridMode AND margin ≥400% AND no active hedge recovery
      if(!EnableHighRiskGridMode) {
         Log_Add(LOG_WARNING, StringFormat(
            "🚫 [GE] L%d BLOCKED: EnableHighRiskGridMode=false", level));
         return false;
      }
      // Read-only check — direct field access avoids illegal reference alias
      bool _hedgeActive = (dir == DIR_BUY) ? g_BuySession.hedgeActive : g_SellSession.hedgeActive;
      if(_hedgeActive) {
         Log_Add(LOG_WARNING, StringFormat(
            "🚫 [GE] L%d BLOCKED: Hedge recovery active", level));
         return false;
      }
      if(marginLvl < GE_MIN_MARGIN_L13_16) {
         Log_Add(LOG_WARNING, StringFormat(
            "🚫 [GE] L%d BLOCKED: MarginLevel %.0f%% < 400%% required", level, marginLvl));
         return false;
      }
      return true;
   }

   if(level >= 17 && level <= 20) {
      // Gate 1: EnableExtremeRiskGridMode must be true
      if(!EnableExtremeRiskGridMode) {
         Log_Add(LOG_WARNING, StringFormat(
            "🚫 [GE] L%d BLOCKED: EnableExtremeRiskGridMode=false (required for L17–L20)", level));
         return false;
      }
      // Gate 2: margin ≥400% (Part 6 §41 — was incorrectly coded as 500%)
      if(marginLvl < GE_MIN_MARGIN_L17_20) {
         Log_Add(LOG_WARNING, StringFormat(
            "🚫 [GE] L%d BLOCKED: MarginLevel %.0f%% < 400%% required (ExtremeRisk gate)", level, marginLvl));
         return false;
      }
      // Gate 3: 60-second Telegram confirm (Part 6 §41)
      // First encounter for this level+dir: send Telegram alert and start countdown
      if(g_GE_L17ConfirmTime == 0 ||
         g_GE_L17ConfirmLevel != level ||
         g_GE_L17ConfirmDir  != dir) {
         // Send T-alert: extreme risk Telegram notification
         string _dirStr = SK_DirStr(dir);
         string _tgMsg  = StringFormat(
            "🔴 EXTREME RISK ALERT | %s\n"
            "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
            "Grid L%d entry triggered (%s)\n"
            "MarginLevel: %.0f%%\n"
            "ExtremeRiskMode: ACTIVE\n"
            "⏳ Auto-entry in 60 seconds.\n"
            "No action required to allow. Reject via bot if needed.",
            _Symbol, level, _dirStr, marginLvl);
         TG_SendMessage(_tgMsg, false);
         g_GE_L17ConfirmTime  = TimeGMT();
         g_GE_L17ConfirmLevel = level;
         g_GE_L17ConfirmDir   = dir;
         SK_SetState(S6_SAFETY_FREEZE);
         Log_Add(LOG_WARNING, StringFormat(
            "⏳ [GE] L%d 60s Telegram confirm started | %s | MarginLevel: %.0f%%",
            level, _dirStr, marginLvl));
         return false; // Block this tick — countdown has just started
      }
      // Countdown in progress — check elapsed time
      int elapsed = (int)(TimeGMT() - g_GE_L17ConfirmTime);
      if(elapsed < GE_L17_CONFIRM_DELAY) {
         Log_Add(LOG_INFO, StringFormat(
            "⏳ [GE] L%d confirm gate: %ds / %ds elapsed — waiting",
            level, elapsed, GE_L17_CONFIRM_DELAY));
         return false; // Still within 60s window
      }
      // 60 seconds elapsed — allow entry, clear confirm state
      g_GE_L17ConfirmTime  = 0;
      g_GE_L17ConfirmLevel = 0;
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [GE] 🔴 CRITICAL: L%d ENTERED — extreme grid depth after 60s confirm | %s",
         level, SK_DirStr(dir)));
      SK_SetState(S6_SAFETY_FREEZE); // Dashboard shows critical state at L17+
      return true;
   }

   return false;
}

//════════════════════════════════════════════════════════════════════
//  LOT SIZE SCALING PER LEVEL (Part 05B)
//  L1–L8:  normal lot
//  L9–L12: +10% per level above L8
//  L13–L16: +15% per level above L12
//  L17–L20: +20% per level above L16
//════════════════════════════════════════════════════════════════════

double GE_ScaleLot(double baseLot, int level) {
   double scaled = baseLot;
   if(level <= 8)  return baseLot;
   if(level <= 12) scaled = baseLot * MathPow(1.10, level - 8);
   else if(level <= 16) scaled = baseLot * MathPow(1.10, 4) * MathPow(1.15, level - 12);
   else             scaled = baseLot * MathPow(1.10, 4) * MathPow(1.15, 4) * MathPow(1.20, level - 16);
   double maxLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double step    = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   scaled = MathMin(scaled, MathMin(MaxLotSize, maxLot));
   if(step > 0) scaled = MathFloor(scaled / step) * step;
   return NormalizeDouble(scaled, 2);
}

//════════════════════════════════════════════════════════════════════
//  GRID TRIGGER CHECK — adverse move detected
//  BUY grid: adverse = price falls below (L_n entry − GridSpacing)
//  SELL grid: adverse = price rises above (L_n entry + GridSpacing)
//  AUTH-10: all distances in pipSize units
//════════════════════════════════════════════════════════════════════

bool GE_IsGridTrigger(ENUM_SK_TRADE_DIR dir, int nextLevel, double &triggerPrice) {
   EE_SyncPositions();
   int currentLevels = EE_CountPositions(dir);
   if(currentLevels == 0) return false;
   if(nextLevel != currentLevels + 1) return false; // Must be sequential
   if(nextLevel > g_P_MaxGridLevels) return false;

   // Find the highest grid level's entry price for this direction
   double lastEntry = 0;
   for(int i = 0; i < g_PositionCount; i++) {
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction == dir) {
         if(g_Positions[i].gridLevel == currentLevels) {
            lastEntry = g_Positions[i].entryPrice;
            break;
         }
      }
   }
   if(lastEntry <= 0) return false;

   int effectiveSpacing = GE_CalcEffectiveSpacing();
   double pip           = g_PipSize;

   if(dir == DIR_BUY) {
      triggerPrice = lastEntry - (double)effectiveSpacing * pip;
      return (SymbolInfoDouble(_Symbol, SYMBOL_BID) <= triggerPrice);
   } else {
      triggerPrice = lastEntry + (double)effectiveSpacing * pip;
      return (SymbolInfoDouble(_Symbol, SYMBOL_BID) >= triggerPrice);
   }
}

//════════════════════════════════════════════════════════════════════
//  PLACE GRID LEVEL N
//  Handles E002–E008 (BUY L2–L8) and mirrors (SELL L2–L8), and L9–L20
//════════════════════════════════════════════════════════════════════

bool GE_PlaceGridLevel(ENUM_SK_TRADE_DIR dir, int level, double triggerPrice) {
   // Gate matrix
   if(!GE_LevelGatePass(level, dir)) return false;

   // Get base lot from first position or parameter
   double baseLot = g_P_LotSize;
   for(int i = 0; i < g_PositionCount; i++) {
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction == dir && g_Positions[i].gridLevel == 1) {
         baseLot = g_Positions[i].lotSize;
         break;
      }
   }
   double lots = GE_ScaleLot(baseLot, level);

   // Safety gate
   if(!EE_SafetyGateCheck(dir, lots, level)) return false;

   // Calculate TP
   double pip  = g_PipSize;
   double ask  = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid  = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double entry = (dir == DIR_BUY) ? ask : bid;
   double tp    = (dir == DIR_BUY)
      ? entry + (double)g_P_TakeProfit * pip
      : entry - (double)g_P_TakeProfit * pip;

   int effectiveSpacing = GE_CalcEffectiveSpacing();
   string spacingMode   = GE_SpacingMode();

   // Place order
   ulong ticket = 0;
   string comment = StringFormat("GS%d", effectiveSpacing);
   if(!EE_PlaceMarketOrder(dir, lots, tp, level, comment, ticket)) return false;

   // Create mock signal for registration
   SK_Signal mockSig;
   ZeroMemory(mockSig);
   mockSig.direction = dir;
   mockSig.proposedEntry = entry;
   mockSig.proposedTP = tp;
   mockSig.proposedLots = lots;

   // Determine event ID
   int evId;
   if(dir == DIR_BUY) {
      if(level == 2)       evId = EV_E002_BUY_L2;
      else if(level == 3)  evId = EV_E005_BUY_L3;
      else                 evId = EV_E007_BUY_L4_8;
   } else {
      if(level == 2)       evId = EV_E004_SELL_L2;
      else if(level == 3)  evId = EV_E006_SELL_L3;
      else                 evId = EV_E008_SELL_L4_8;
   }

   EE_RegisterPosition(ticket, dir, level, entry, tp, lots, evId, mockSig);

   // Modify TP on ALL existing positions to match the new collective TP
   // (grid-basket TP tracks deepest level's entry + TP, not individual)
   // Each position keeps its own individual TP — collective basket managed by exit engine

   Log_Add(LOG_INFO, StringFormat(
      "📐 [GE] Grid L%d placed | %s | #%llu | Entry: %.5f | TP: %.5f | Lots: %.2f | Spacing: %d pips (%s) | Trigger: %.5f",
      level, SK_DirStr(dir), ticket, entry, tp, lots,
      effectiveSpacing, spacingMode, triggerPrice));

   return true;
}

//════════════════════════════════════════════════════════════════════
//  MAIN GRID MONITOR — call every tick (OnTick)
//  Evaluates adverse moves and adds grid levels sequentially
//════════════════════════════════════════════════════════════════════

void GridEngine_OnTick() {
   if(g_State == S8_EMERGENCY || g_State == S7_SAFETY_PAUSED) return;
   if(g_EmergencyMode || g_DailyLimitHit) return;

   // ── L17+ confirm-gate housekeeping ──────────────────────────────
   // If a 60s confirm is pending but the trigger is no longer active
   // (price recovered above the trigger), reset the confirm state so
   // the next trigger starts a fresh countdown + Telegram notification.
   if(g_GE_L17ConfirmTime > 0) {
      double _tmpTrig = 0;
      bool   _trigActive = GE_IsGridTrigger(g_GE_L17ConfirmDir,
                                             g_GE_L17ConfirmLevel, _tmpTrig);
      if(!_trigActive) {
         Log_Add(LOG_INFO, StringFormat(
            "[GE] L%d confirm reset — price recovered above trigger", g_GE_L17ConfirmLevel));
         g_GE_L17ConfirmTime  = 0;
         g_GE_L17ConfirmLevel = 0;
      }
   }

   // BUY grid monitoring (adverse = price falls)
   int buyLevels = EE_CountPositions(DIR_BUY);
   if(buyLevels > 0 && buyLevels < g_P_MaxGridLevels) {
      int nextBuyLevel = buyLevels + 1;
      double trigBuy = 0;
      if(GE_IsGridTrigger(DIR_BUY, nextBuyLevel, trigBuy)) {
         Log_Add(LOG_INFO, StringFormat(
            "🔔 [GE] BUY L%d trigger hit @ %.5f", nextBuyLevel, trigBuy));
         GE_PlaceGridLevel(DIR_BUY, nextBuyLevel, trigBuy);
      }
   }

   // SELL grid monitoring (adverse = price rises)
   int sellLevels = EE_CountPositions(DIR_SELL);
   if(sellLevels > 0 && sellLevels < g_P_MaxGridLevels) {
      int nextSellLevel = sellLevels + 1;
      double trigSell = 0;
      if(GE_IsGridTrigger(DIR_SELL, nextSellLevel, trigSell)) {
         Log_Add(LOG_INFO, StringFormat(
            "🔔 [GE] SELL L%d trigger hit @ %.5f", nextSellLevel, trigSell));
         GE_PlaceGridLevel(DIR_SELL, nextSellLevel, trigSell);
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  GRID AVERAGE ENTRY PRICE CALCULATOR (for breakeven reference)
//════════════════════════════════════════════════════════════════════

double GridEngine_AvgEntry(ENUM_SK_TRADE_DIR dir) {
   double totalLots = 0, weightedPrice = 0;
   for(int i = 0; i < g_PositionCount; i++) {
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction != dir) continue;
      totalLots     += g_Positions[i].lotSize;
      weightedPrice += g_Positions[i].entryPrice * g_Positions[i].lotSize;
   }
   return (totalLots > 0) ? weightedPrice / totalLots : 0;
}

//════════════════════════════════════════════════════════════════════
//  GRID TOTAL FLOATING PnL
//════════════════════════════════════════════════════════════════════

double GridEngine_TotalFloating(ENUM_SK_TRADE_DIR dir) {
   double total = 0;
   for(int i = 0; i < g_PositionCount; i++) {
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction != dir) continue;
      if(PositionSelectByTicket(g_Positions[i].ticket))
         total += PositionGetDouble(POSITION_PROFIT);
   }
   return total;
}

//════════════════════════════════════════════════════════════════════
//  SESSION RESET — when all positions on one side are closed
//════════════════════════════════════════════════════════════════════

void GridEngine_ResetSession(ENUM_SK_TRADE_DIR dir) {
   // ZeroMemory cannot take ternary expression — use explicit if/else
   if(dir == DIR_BUY) ZeroMemory(g_BuySession); else ZeroMemory(g_SellSession);
   Log_Add(LOG_INFO, StringFormat(
      "♻️ [GE] %s session reset", SK_DirStr(dir)));
   // If no positions remain in either direction, return to IDLE
   if(EE_CountPositions(DIR_BUY) == 0 && EE_CountPositions(DIR_SELL) == 0)
      SK_SetState(S1_IDLE);
}

//════════════════════════════════════════════════════════════════════
//  ATR UPDATE (call on new bar)
//════════════════════════════════════════════════════════════════════

void GridEngine_UpdateATR() {
   int handle = iATR(_Symbol, PERIOD_H1, ATRPeriod);
   if(handle == INVALID_HANDLE) return;
   double buf[];
   ArraySetAsSeries(buf, true);
   if(CopyBuffer(handle, 0, 1, 1, buf) > 0)
      g_CurrentATR = buf[0];
   IndicatorRelease(handle);
}

//════════════════════════════════════════════════════════════════════
//  EMA UPDATE (call on new bar — for market regime)
//════════════════════════════════════════════════════════════════════

void GridEngine_UpdateEMAs() {
   int h20 = iMA(_Symbol, PERIOD_H1, 20, 0, MODE_EMA, PRICE_CLOSE);
   int h50 = iMA(_Symbol, PERIOD_H1, 50, 0, MODE_EMA, PRICE_CLOSE);
   if(h20 == INVALID_HANDLE || h50 == INVALID_HANDLE) return;
   double b20[], b50[];
   ArraySetAsSeries(b20, true);
   ArraySetAsSeries(b50, true);
   if(CopyBuffer(h20, 0, 1, 1, b20) > 0) g_EMA20 = b20[0];
   if(CopyBuffer(h50, 0, 1, 1, b50) > 0) g_EMA50 = b50[0];
   IndicatorRelease(h20);
   IndicatorRelease(h50);
   // Market regime detection
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(g_EMA20 > g_EMA50 && bid > g_EMA50)      g_Regime = REGIME_BULL_TREND;
   else if(g_EMA20 < g_EMA50 && bid < g_EMA50) g_Regime = REGIME_BEAR_TREND;
   else if(g_CurrentATR > 0) {
      // VOLATILE regime: live ATR (bar-1) > 150% of its own 29-bar historical average.
      // Copy 30 completed H1 bars; bars[1..29] form the baseline; bars[0] = live ATR.
      // One extra handle per new-bar is acceptable — iATR() is a cached indicator handle.
      int volH = iATR(_Symbol, PERIOD_H1, ATRPeriod);
      if(volH != INVALID_HANDLE) {
         double atrBuf[];
         ArraySetAsSeries(atrBuf, true);
         if(CopyBuffer(volH, 0, 1, 30, atrBuf) == 30) {
            double atrSum = 0.0;
            for(int k = 1; k < 30; k++) atrSum += atrBuf[k]; // bars 1-29 = history
            double atrAvg29 = atrSum / 29.0;
            if(atrAvg29 > 0.0 && g_CurrentATR > atrAvg29 * 1.50)
               g_Regime = REGIME_VOLATILE;  // spike regime — grid widens via ATR overlay
            else
               g_Regime = REGIME_RANGING;   // neither trending nor spiking
         } else {
            g_Regime = REGIME_RANGING;      // insufficient history — default ranging
         }
         IndicatorRelease(volH);
      } else {
         g_Regime = REGIME_RANGING;         // indicator creation failed — safe default
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  INITIALISE MODULE
//════════════════════════════════════════════════════════════════════

void GridEngine_Init() {
   GridEngine_UpdateATR();
   GridEngine_UpdateEMAs();
   Log_Add(LOG_INFO, StringFormat(
      "📐 [GE] GridEngine initialised | ATR: %.5f | Spacing: %d pips (%s) | MaxLevels: %d",
      g_CurrentATR, GE_CalcEffectiveSpacing(), GE_SpacingMode(), g_P_MaxGridLevels));
}

#endif // SK_STOP_BOT_GRIDENGINE_MQH
