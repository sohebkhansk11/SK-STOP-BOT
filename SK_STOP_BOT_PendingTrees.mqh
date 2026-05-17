//+------------------------------------------------------------------+
//|  SK_STOP_BOT_PendingTrees.mqh                                    |
//|  🌳 Layer 4 — Pending Order Tree Manager                         |
//|  Sprint 3 | Build 20260505                                       |
//|                                                                  |
//|  COMPONENT-P001: Buy Stop Tree Placement System                  |
//|  COMPONENT-P002: Sell Stop Tree Placement System                 |
//|  COMPONENT-P007: Buy Limit Tree Placement System (NEW)           |
//|  COMPONENT-P008: Sell Limit Tree Placement System (NEW)          |
//|                                                                  |
//|  Events: E021 (Buy Stop Tree) E022 (Sell Stop Tree)              |
//|           E023 (Buy Limit Tree) E024 (Buy Limit Fill)            |
//|           E025 (Sell Limit Tree)                                 |
//|                                                                  |
//|  AUTH-10: All pip distance calcs use g_PipSize                   |
//|  Zero MQL4 syntax — full MqlTradeRequest / ORDER_TYPE_* only     |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_PENDINGTREES_MQH
#define SK_STOP_BOT_PENDINGTREES_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_EntryEngine.mqh"

//════════════════════════════════════════════════════════════════════
//  TREE TYPE DEFINITIONS
//════════════════════════════════════════════════════════════════════
#define PT_BUY_STOP   0  // P001: Buy Stop Tree (above price)
#define PT_SELL_STOP  1  // P002: Sell Stop Tree (below price)
#define PT_BUY_LIMIT  2  // P007: Buy Limit Tree (below price)
#define PT_SELL_LIMIT 3  // P008: Sell Limit Tree (above price)

//════════════════════════════════════════════════════════════════════
//  GLOBAL TREE STATE (4 trees: one per type)
//════════════════════════════════════════════════════════════════════

SK_PendingTree g_Trees[SK_MAX_PENDING_TREES]; // Indexed by PT_* constants
bool           g_TreesInitialised = false;

// NOTE: MQL5 prohibits both reference aliases to array elements (SK_PendingTree &t = g_Trees[idx])
// AND reference-returning free functions (SK_PendingTree& PT_GetTree(int idx)).
// Use direct subscript field access: g_Trees[idx].field = value; (always legal in MQL5)

//════════════════════════════════════════════════════════════════════
//  HELPER — Get broker minimum stop distance in price units
//════════════════════════════════════════════════════════════════════

double PT_MinStopDistance() {
   int stopLvlPoints = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   return stopLvlPoints * _Point;
}

//════════════════════════════════════════════════════════════════════
//  HELPER — Magic number offset per tree type
//  MagicNumber+200 = Buy Stop  (P001)
//  MagicNumber+300 = Sell Stop (P002)
//  MagicNumber+400 = Buy Limit (P007)
//  MagicNumber+500 = Sell Limit (P008)
//  Allows EE_SyncPositions + OnTradeTransaction to track tree fills
//  independently from grid positions (MagicNumber+0) and hedge (+100).
//════════════════════════════════════════════════════════════════════

int PT_TreeMagicOffset(int treeType) {
   switch(treeType) {
      case PT_BUY_STOP:   return 200;
      case PT_SELL_STOP:  return 300;
      case PT_BUY_LIMIT:  return 400;
      case PT_SELL_LIMIT: return 500;
   }
   return 0; // Should never reach here
}

//════════════════════════════════════════════════════════════════════
//  HELPER — Validate base level placement
//  Buy Stop:   baseLevel MUST be above current Ask + minDist
//  Sell Stop:  baseLevel MUST be below current Bid - minDist
//  Buy Limit:  baseLevel MUST be below current Bid - minDist
//  Sell Limit: baseLevel MUST be above current Ask + minDist
//════════════════════════════════════════════════════════════════════

bool PT_ValidateBase(int treeType, double baseLevel, string &failReason) {
   double ask    = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid    = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double minDst = PT_MinStopDistance();

   switch(treeType) {
      case PT_BUY_STOP:
         if(baseLevel <= ask + minDst) {
            failReason = StringFormat(
               "Buy Stop base %.5f must be above Ask+minDist (%.5f)", baseLevel, ask + minDst);
            return false;
         }
         break;
      case PT_SELL_STOP:
         if(baseLevel >= bid - minDst) {
            failReason = StringFormat(
               "Sell Stop base %.5f must be below Bid-minDist (%.5f)", baseLevel, bid - minDst);
            return false;
         }
         break;
      case PT_BUY_LIMIT:
         if(baseLevel >= bid - minDst) {
            failReason = StringFormat(
               "Buy Limit base %.5f must be below Bid-minDist (%.5f)", baseLevel, bid - minDst);
            return false;
         }
         break;
      case PT_SELL_LIMIT:
         if(baseLevel <= ask + minDst) {
            failReason = StringFormat(
               "Sell Limit base %.5f must be above Ask+minDist (%.5f)", baseLevel, ask + minDst);
            return false;
         }
         break;
      default: failReason = "Unknown tree type"; return false;
   }
   return true;
}

//════════════════════════════════════════════════════════════════════
//  CALCULATE ORDER PRICE FOR LEVEL n WITHIN A TREE
//  Buy Stop:   baseLevel + (n-1) × spacing  (ascending above price)
//  Sell Stop:  baseLevel - (n-1) × spacing  (descending below price)
//  Buy Limit:  baseLevel - (n-1) × spacing  (descending into support)
//  Sell Limit: baseLevel + (n-1) × spacing  (ascending into resistance)
//  AUTH-10: spacing in pips × g_PipSize
//════════════════════════════════════════════════════════════════════

double PT_CalcOrderPrice(int treeType, double baseLevel, int levelN, int spacingPips) {
   double dist = (double)(levelN - 1) * spacingPips * g_PipSize;
   switch(treeType) {
      case PT_BUY_STOP:   return NormalizeDouble(baseLevel + dist, _Digits);
      case PT_SELL_STOP:  return NormalizeDouble(baseLevel - dist, _Digits);
      case PT_BUY_LIMIT:  return NormalizeDouble(baseLevel - dist, _Digits);
      case PT_SELL_LIMIT: return NormalizeDouble(baseLevel + dist, _Digits);
   }
   return 0;
}

//════════════════════════════════════════════════════════════════════
//  ORDER TYPE ENUM for each tree type (MQL5, zero MQL4)
//════════════════════════════════════════════════════════════════════

ENUM_ORDER_TYPE PT_OrderType(int treeType) {
   switch(treeType) {
      case PT_BUY_STOP:   return ORDER_TYPE_BUY_STOP;
      case PT_SELL_STOP:  return ORDER_TYPE_SELL_STOP;
      case PT_BUY_LIMIT:  return ORDER_TYPE_BUY_LIMIT;
      case PT_SELL_LIMIT: return ORDER_TYPE_SELL_LIMIT;
   }
   return ORDER_TYPE_BUY_STOP;
}

//════════════════════════════════════════════════════════════════════
//  COMMENT PREFIX per tree type
//════════════════════════════════════════════════════════════════════

string PT_CommentPrefix(int treeType) {
   switch(treeType) {
      case PT_BUY_STOP:   return "BUYSTOPL";   // BUYSTOPL1 through BUYSTOPL20
      case PT_SELL_STOP:  return "SELLSTOPL";
      case PT_BUY_LIMIT:  return "BUYLIMITL";
      case PT_SELL_LIMIT: return "SELLLIMITL";
   }
   return "PENDL";
}

string PT_TypeName(int treeType) {
   switch(treeType) {
      case PT_BUY_STOP:   return "Buy Stop Tree (P001)";
      case PT_SELL_STOP:  return "Sell Stop Tree (P002)";
      case PT_BUY_LIMIT:  return "Buy Limit Tree (P007)";
      case PT_SELL_LIMIT: return "Sell Limit Tree (P008)";
   }
   return "Unknown Tree";
}

//════════════════════════════════════════════════════════════════════
//  PLACE ONE PENDING ORDER (internal helper)
//  Uses TRADE_ACTION_PENDING + correct ORDER_TYPE_*
//════════════════════════════════════════════════════════════════════

bool PT_PlacePending(int treeType, int levelN, double orderPrice, double tp,
                      double lots, int spacingPips, ulong &outTicket) {
   outTicket = 0;
   MqlTradeRequest req = {};
   MqlTradeResult  res = {};

   req.action     = TRADE_ACTION_PENDING;
   req.symbol     = _Symbol;
   req.volume     = lots;
   req.type       = PT_OrderType(treeType);
   req.price      = NormalizeDouble(orderPrice, _Digits);
   req.sl         = 0.0;
   req.tp         = NormalizeDouble(tp, _Digits);
   req.deviation  = MaxSlippage;
   req.magic      = MagicNumber + PT_TreeMagicOffset(treeType); // +200/300/400/500 per tree type
   req.comment    = PT_CommentPrefix(treeType) + IntegerToString(levelN);
   // Stop trees expire after 24 hours; Limit trees are GTC (spec Document 5)
   if(treeType == PT_BUY_STOP || treeType == PT_SELL_STOP) {
      req.type_time  = ORDER_TIME_SPECIFIED;
      req.expiration = TimeCurrent() + 86400; // 24-hour TTL
   } else {
      req.type_time  = ORDER_TIME_GTC;
      req.expiration = 0; // Limit trees: Good Till Cancelled
   }

   for(int attempt = 1; attempt <= 3; attempt++) {
      bool sent = OrderSend(req, res);
      if(sent && res.retcode == TRADE_RETCODE_DONE) {
         outTicket = res.order;
         Log_Add(LOG_INFO, StringFormat(
            "📌 [PT] Pending placed | %s L%d | #%llu | Price: %.5f | TP: %.5f | Lots: %.2f",
            PT_CommentPrefix(treeType), levelN, outTicket, orderPrice, tp, lots));
         return true;
      }
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [PT] Pending attempt %d failed | Type: %s | Price: %.5f | retcode: %d | %s",
         attempt, PT_TypeName(treeType), orderPrice, res.retcode, res.comment));
      if(attempt < 3) Sleep(500);
   }
   Log_Add(LOG_ERROR, StringFormat(
      "❌ [PT] Pending FAILED | %s L%d | Price: %.5f", PT_TypeName(treeType), levelN, orderPrice));
   return false;
}

//════════════════════════════════════════════════════════════════════
//  PLACE FULL TREE (all levels at once)
//  COMPONENT-P001: Buy Stop Tree  (E021)
//  COMPONENT-P002: Sell Stop Tree (E022)
//  COMPONENT-P007: Buy Limit Tree (E023)
//  COMPONENT-P008: Sell Limit Tree (E025)
//════════════════════════════════════════════════════════════════════

bool PendingTrees_PlaceTree(int treeType, double baseLevel, int spacingPips,
                             int maxLevels, double lotSize, double tpPips) {
   // Validate input constraints
   if(maxLevels < 1 || maxLevels > SK_MAX_GRID_LEVELS) {
      Log_Add(LOG_ERROR, StringFormat(
         "❌ [PT] PlaceTree: maxLevels %d out of range [1,%d]", maxLevels, SK_MAX_GRID_LEVELS));
      return false;
   }
   if(spacingPips < 5) {
      Log_Add(LOG_ERROR, "❌ [PT] PlaceTree: GridSpacing must be ≥ 5 pips");
      return false;
   }

   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(lotSize < minLot || lotSize > MathMin(MaxLotSize, maxLot)) {
      Log_Add(LOG_ERROR, StringFormat(
         "❌ [PT] PlaceTree: Lot %.2f outside bounds [%.2f, %.2f]",
         lotSize, minLot, MathMin(MaxLotSize, maxLot)));
      return false;
   }

   // Validate base level placement
   string failReason = "";
   if(!PT_ValidateBase(treeType, baseLevel, failReason)) {
      Log_Add(LOG_ERROR, "❌ [PT] PlaceTree: " + failReason);
      return false;
   }

   // Volume gate: < 120% of 50-bar avg = hard block; < VolumeThresholdPercent = soft block
   // Spec: tree placement requires ≥ VolumeThresholdPercent% (default 150%) volume confirmation
   if(EnableVolumeConfirmCheck) {
      double volAvg = 0.0;
      for(int vi = 1; vi <= 50; vi++) volAvg += (double)iVolume(_Symbol, PERIOD_M15, vi);
      volAvg /= 50.0;
      if(volAvg > 0.0) {
         double curVol = (double)iVolume(_Symbol, PERIOD_M15, 0);
         double volPct = (curVol / volAvg) * 100.0;
         if(volPct < 120.0) {
            Log_Add(LOG_INFO, StringFormat(
               "⏸️ [PT] %s BLOCKED — volume %.0f%% < 120%% minimum",
               PT_TypeName(treeType), volPct));
            return false;
         }
         if(volPct < (double)VolumeThresholdPercent) {
            Log_Add(LOG_INFO, StringFormat(
               "⏸️ [PT] %s BLOCKED — volume %.0f%% below threshold %d%%",
               PT_TypeName(treeType), volPct, VolumeThresholdPercent));
            return false;
         }
      }
   }

   // Safety gate check
   if(!EE_SafetyGateCheck(
         (treeType == PT_BUY_STOP || treeType == PT_BUY_LIMIT) ? DIR_BUY : DIR_SELL,
         lotSize, 1)) {
      return false;
   }

   // Cancel any existing tree of same type
   PendingTrees_CancelTree(treeType, "REPLACED_BY_NEW");

   // Initialise tree state — direct subscript access; MQL5 forbids reference alias to array element
   g_Trees[treeType].state       = PEND_ACTIVE;
   g_Trees[treeType].direction   = (treeType == PT_BUY_STOP || treeType == PT_BUY_LIMIT) ? DIR_BUY : DIR_SELL;
   g_Trees[treeType].treeType    = treeType;
   g_Trees[treeType].levelCount  = maxLevels;
   g_Trees[treeType].filledCount = 0;
   g_Trees[treeType].basePrice   = baseLevel;
   g_Trees[treeType].spacing     = spacingPips;
   g_Trees[treeType].placedTime  = TimeCurrent();
   // Stop trees: 24-hour broker-level expiry; Limit trees: GTC (spec Document 5)
   g_Trees[treeType].expiryTime  = (treeType == PT_BUY_STOP || treeType == PT_SELL_STOP)
                      ? TimeCurrent() + 86400
                      : 0; // 0 = GTC for Limit trees

   double pip = g_PipSize;
   int placed = 0;

   for(int n = 1; n <= maxLevels; n++) {
      double orderPrice = PT_CalcOrderPrice(treeType, baseLevel, n, spacingPips);
      double tp;
      // TP: for stop orders — price moves in entry direction by tpPips
      // For Buy Stop: TP above entry
      // For Sell Stop: TP below entry
      // For Buy Limit: TP above order price
      // For Sell Limit: TP below order price
      if(treeType == PT_BUY_STOP || treeType == PT_BUY_LIMIT)
         tp = orderPrice + tpPips * pip;
      else
         tp = orderPrice - tpPips * pip;

      ulong ticket = 0;
      if(PT_PlacePending(treeType, n, orderPrice, tp, lotSize, spacingPips, ticket)) {
         g_Trees[treeType].tickets[placed] = ticket;
         placed++;
      }
   }

   if(placed == 0) {
      g_Trees[treeType].state = PEND_CANCELLED;
      Log_Add(LOG_ERROR, StringFormat(
         "❌ [PT] %s: no levels placed successfully", PT_TypeName(treeType)));
      return false;
   }

   g_Trees[treeType].levelCount = placed;
   Log_Add(LOG_INFO, StringFormat(
      "🌳 [PT] %s PLACED | Base: %.5f | Levels: %d/%d | Spacing: %d pips | TP: %.0f pips | Lots: %.2f",
      PT_TypeName(treeType), baseLevel, placed, maxLevels, spacingPips, tpPips, lotSize));

   // Log event
   int evId = (treeType == PT_BUY_STOP) ? EV_E021_BUY_STOP
            : (treeType == PT_SELL_STOP) ? EV_E022_SELL_STOP
            : (treeType == PT_BUY_LIMIT) ? EV_E023_BUY_LIMIT
            : EV_E025_SELL_LIMIT;
   Log_Add(LOG_INFO, StringFormat("📋 [PT] Event %d logged", evId));
   return (placed > 0);
}

//════════════════════════════════════════════════════════════════════
//  CANCEL FULL TREE — cancel all pending orders of one tree type
//════════════════════════════════════════════════════════════════════

void PendingTrees_CancelTree(int treeType, string reason) {
   // Direct subscript — MQL5 forbids reference alias to array element
   if(g_Trees[treeType].state != PEND_ACTIVE && g_Trees[treeType].state != PEND_PARTIAL_FILL) {
      return;
   }
   int cancelled = 0;
   for(int i = 0; i < g_Trees[treeType].levelCount; i++) {
      ulong ticket = g_Trees[treeType].tickets[i];
      if(ticket == 0) continue;
      if(!OrderSelect(ticket)) continue; // Already filled or deleted
      MqlTradeRequest req = {};
      MqlTradeResult  res = {};
      req.action   = TRADE_ACTION_REMOVE;
      req.order    = ticket;
      bool ok = OrderSend(req, res);
      if(ok && res.retcode == TRADE_RETCODE_DONE) {
         cancelled++;
         Log_Add(LOG_INFO, StringFormat(
            "🗑️ [PT] Pending cancelled | %s #%llu | Reason: %s",
            PT_TypeName(treeType), ticket, reason));
      } else {
         Log_Add(LOG_WARNING, StringFormat(
            "⚠️ [PT] Cancel failed | #%llu | retcode: %d", ticket, res.retcode));
      }
   }
   g_Trees[treeType].state = PEND_CANCELLED;
   Log_Add(LOG_INFO, StringFormat(
      "🗑️ [PT] %s cancelled | %d orders removed | Reason: %s",
      PT_TypeName(treeType), cancelled, reason));
}

//════════════════════════════════════════════════════════════════════
//  CANCEL ALL TREES (emergency, daily limit, manual stop etc.)
//════════════════════════════════════════════════════════════════════

void PendingTrees_CancelAll(string reason) {
   for(int t = 0; t < SK_MAX_PENDING_TREES; t++)
      PendingTrees_CancelTree(t, reason);
}

//════════════════════════════════════════════════════════════════════
//  MONITOR FILL EVENTS — detect when a pending order gets filled
//  Called from OnTradeTransaction() event handler
//  EVENT-024: Buy Limit Level Filled
//════════════════════════════════════════════════════════════════════

void PendingTrees_OnFill(ulong filledTicket, double fillPrice, double lots) {
   for(int t = 0; t < SK_MAX_PENDING_TREES; t++) {
      // Direct subscript — MQL5 forbids reference alias to array element
      if(g_Trees[t].state != PEND_ACTIVE && g_Trees[t].state != PEND_PARTIAL_FILL) continue;
      for(int i = 0; i < g_Trees[t].levelCount; i++) {
         if(g_Trees[t].tickets[i] != filledTicket) continue;
         g_Trees[t].filledCount++;
         Log_Add(LOG_INFO, StringFormat(
            "✅ [PT] %s L%d FILLED | #%llu | Price: %.5f | Lots: %.2f | Fills: %d/%d",
            PT_TypeName(t), i + 1, filledTicket, fillPrice, lots,
            g_Trees[t].filledCount, g_Trees[t].levelCount));

         if(g_Trees[t].filledCount >= g_Trees[t].levelCount) {
            g_Trees[t].state = PEND_COMPLETE;
            Log_Add(LOG_INFO, StringFormat(
               "🎯 [PT] %s COMPLETE — all %d levels filled", PT_TypeName(t), g_Trees[t].levelCount));
         } else {
            g_Trees[t].state = PEND_PARTIAL_FILL;
         }

         // Register as a grid position
         ENUM_SK_TRADE_DIR dir = g_Trees[t].direction;
         double tp = (dir == DIR_BUY)
            ? fillPrice + (double)g_P_TakeProfit * g_PipSize
            : fillPrice - (double)g_P_TakeProfit * g_PipSize;

         SK_Signal mockSig;
         ZeroMemory(mockSig);
         mockSig.direction = dir;
         mockSig.proposedEntry = fillPrice;
         mockSig.proposedTP = tp;
         mockSig.proposedLots = lots;
         EE_RegisterPosition(filledTicket, dir, i + 1, fillPrice, tp, lots,
            EV_E024_LIMIT_FILL, mockSig);
         return;
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  MONITOR PENDING ORDERS — check for auto-cancel conditions
//  Called every tick
//  Auto-cancel triggers: emergency, daily-loss, invalid base shift, expiry
//════════════════════════════════════════════════════════════════════

void PendingTrees_OnTick() {
   // Emergency or daily limit → cancel all pending
   if(g_EmergencyMode || g_DailyLimitHit || g_State == S8_EMERGENCY) {
      PendingTrees_CancelAll("EMERGENCY_OR_DAILY_LIMIT");
      return;
   }

   for(int t = 0; t < SK_MAX_PENDING_TREES; t++) {
      // Direct subscript — MQL5 forbids reference alias to array element
      if(g_Trees[t].state != PEND_ACTIVE && g_Trees[t].state != PEND_PARTIAL_FILL) continue;

      // Expiry check (if set)
      if(g_Trees[t].expiryTime > 0 && TimeCurrent() >= g_Trees[t].expiryTime) {
         Log_Add(LOG_INFO, StringFormat(
            "⏰ [PT] %s expired — cancelling", PT_TypeName(t)));
         PendingTrees_CancelTree(t, "EXPIRY");
         continue;
      }

      // Level invalidation: if the base S/R level becomes invalid, cancel tree
      // (Not checking every tick to avoid overhead — check on new bar via OnNewBar)
   }
}

//════════════════════════════════════════════════════════════════════
//  ON NEW BAR — re-check base level validity
//════════════════════════════════════════════════════════════════════

void PendingTrees_OnNewBar() {
   for(int t = 0; t < SK_MAX_PENDING_TREES; t++) {
      // Direct subscript — MQL5 forbids reference alias to array element
      if(g_Trees[t].state != PEND_ACTIVE && g_Trees[t].state != PEND_PARTIAL_FILL) continue;

      // Check if the base level is still within the bounce zone
      // If price has moved far from base (> 3× GridSpacing), cancel tree
      double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      double pip = g_PipSize;
      if(pip <= 0) continue;
      double dist = MathAbs(bid - g_Trees[t].basePrice) / pip;
      double maxDist = (double)g_P_GridSpacing * 4.0;
      if(dist > maxDist) {
         Log_Add(LOG_INFO, StringFormat(
            "🔄 [PT] %s base %.5f invalid — price moved %.1f pips away (max %.0f)",
            PT_TypeName(t), g_Trees[t].basePrice, dist, maxDist));
         PendingTrees_CancelTree(t, "BASE_INVALIDATED");
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  CONVENIENCE WRAPPERS — P001/P002/P007/P008
//════════════════════════════════════════════════════════════════════

// P001: Buy Stop Tree — EVENT-021
bool PendingTrees_PlaceBuyStopTree(double baseLevel) {
   return PendingTrees_PlaceTree(
      PT_BUY_STOP, baseLevel,
      g_P_GridSpacing, g_P_MaxGridLevels,
      g_P_LotSize, (double)g_P_TakeProfit);
}

// P002: Sell Stop Tree — EVENT-022
bool PendingTrees_PlaceSellStopTree(double baseLevel) {
   return PendingTrees_PlaceTree(
      PT_SELL_STOP, baseLevel,
      g_P_GridSpacing, g_P_MaxGridLevels,
      g_P_LotSize, (double)g_P_TakeProfit);
}

// P007: Buy Limit Tree — EVENT-023
bool PendingTrees_PlaceBuyLimitTree(double baseLevel) {
   return PendingTrees_PlaceTree(
      PT_BUY_LIMIT, baseLevel,
      g_P_GridSpacing, g_P_MaxGridLevels,
      g_P_LotSize, (double)g_P_TakeProfit);
}

// P008: Sell Limit Tree — EVENT-025
bool PendingTrees_PlaceSellLimitTree(double baseLevel) {
   return PendingTrees_PlaceTree(
      PT_SELL_LIMIT, baseLevel,
      g_P_GridSpacing, g_P_MaxGridLevels,
      g_P_LotSize, (double)g_P_TakeProfit);
}

//════════════════════════════════════════════════════════════════════
//  STATUS SUMMARY for dashboard / Telegram
//════════════════════════════════════════════════════════════════════

string PendingTrees_StatusLine(int treeType) {
   // Direct subscript — MQL5 forbids reference alias to array element
   if(g_Trees[treeType].state == PEND_IDLE)     return PT_TypeName(treeType) + ": ⬜ IDLE";
   if(g_Trees[treeType].state == PEND_ACTIVE)   return StringFormat("%s: 🟢 ACTIVE %d levels", PT_TypeName(treeType), g_Trees[treeType].levelCount);
   if(g_Trees[treeType].state == PEND_PARTIAL_FILL) return StringFormat("%s: 🟡 PARTIAL %d/%d filled", PT_TypeName(treeType), g_Trees[treeType].filledCount, g_Trees[treeType].levelCount);
   if(g_Trees[treeType].state == PEND_COMPLETE) return StringFormat("%s: ✅ COMPLETE %d filled", PT_TypeName(treeType), g_Trees[treeType].filledCount);
   if(g_Trees[treeType].state == PEND_CANCELLED)return PT_TypeName(treeType) + ": 🔴 CANCELLED";
   return PT_TypeName(treeType) + ": ❓ UNKNOWN";
}

//════════════════════════════════════════════════════════════════════
//  INITIALISE MODULE
//════════════════════════════════════════════════════════════════════

void PendingTrees_Init() {
   for(int t = 0; t < SK_MAX_PENDING_TREES; t++) {
      ZeroMemory(g_Trees[t]);
      g_Trees[t].state = PEND_IDLE;
   }
   g_TreesInitialised = true;
   Log_Add(LOG_INFO,
      "🌳 [PT] PendingTrees initialised | P001 Buy Stop | P002 Sell Stop | P007 Buy Limit | P008 Sell Limit");
}

#endif // SK_STOP_BOT_PENDINGTREES_MQH
