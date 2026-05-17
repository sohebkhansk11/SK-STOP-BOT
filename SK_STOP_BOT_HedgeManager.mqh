//+------------------------------------------------------------------+
//|  SK_STOP_BOT_HedgeManager.mqh                                    |
//|  🛡️ Layer 4 — Hedge Manager: Standard + Shadow + Micro Recovery  |
//|  Sprint 5 | Build 20260505                                       |
//|                                                                  |
//|  EVENT-013: Support Breakthrough → SELL hedge on BUY grid        |
//|  EVENT-014: Resistance Breakthrough → BUY hedge on SELL grid     |
//|  EVENT-015: Shadow Hedge (virtual, converts on threshold)        |
//|  EVENT-018: Micro Hedge Recovery (MicroHedgeDivisor=3 steps)    |
//|                                                                  |
//|  Hedge positions use MagicNumber + HM_HEDGE_MAGIC_OFFSET to     |
//|  isolate them from grid positions (EE_SyncPositions only syncs  |
//|  standard MagicNumber — hedge orders never pollute g_Positions[])
//|  AUTH-10: all pip calcs use g_PipSize                           |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_HEDGEMANAGER_MQH
#define SK_STOP_BOT_HEDGEMANAGER_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_EntryEngine.mqh"

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define HM_HEDGE_MAGIC_OFFSET   100   // Hedge magic = MagicNumber + 100
#define HM_SHADOW_THRESHOLD    50.0   // USD profit before shadow→real conversion
#define HM_MICRO_STEP_COOLDOWN  60    // Seconds minimum between micro-recovery steps
#define HM_RETRY_MAX             3    // Max OrderSend retries
#define HM_RETRY_DELAY_MS      500    // ms between retries

//════════════════════════════════════════════════════════════════════
//  HEDGE STATE STRUCT
//  Tracks the full lifecycle of one hedge (real or shadow).
//  Two instances: g_HM_BuyGridHedge (SELL hedge) and
//                 g_HM_SellGridHedge (BUY hedge).
//════════════════════════════════════════════════════════════════════

struct HM_HedgeState {
   bool              active;           // Hedge is live
   bool              isShadow;         // true = virtual (E015), false = real (E013/E014)
   ulong             ticket;           // MT5 ticket (0 if shadow)
   ENUM_SK_TRADE_DIR hedgeDir;         // Direction of the hedge order (opposite of grid)
   ENUM_SK_TRADE_DIR gridDir;          // Direction of the hedged grid
   double            entryPrice;       // Price where hedge was opened/anchored
   double            originalLots;     // Full lots at first placement
   double            currentLots;      // Remaining lots (reduced by micro steps)
   double            virtualPnL;       // Shadow hedge only — simulated PnL in USD
   int               microStepsDone;   // How many partial-close steps completed
   datetime          openTime;         // When hedge was placed/activated
   datetime          lastStepTime;     // Timestamp of last micro-recovery step
   double            breakthroughPrice;// Price at which breakthrough was detected
};

HM_HedgeState g_HM_BuyGridHedge;    // Hedge protecting BUY grid (SELL direction)
HM_HedgeState g_HM_SellGridHedge;   // Hedge protecting SELL grid (BUY direction)

//════════════════════════════════════════════════════════════════════
//  UTILITY HELPERS
//════════════════════════════════════════════════════════════════════

int HM_HedgeMagic() { return MagicNumber + HM_HEDGE_MAGIC_OFFSET; }

// Pip value in USD per lot (for shadow PnL calculation)
double HM_PipValuePerLot() {
   if(g_PipSize <= 0 || _Point <= 0) return g_TickValue;
   double ticksPerPip = g_PipSize / _Point;
   return g_TickValue * ticksPerPip;
}

// Calculate current floating PnL for a hedge ticket (real or virtual)
double HM_HedgeFloatingPnL(const HM_HedgeState &hstate) {
   if(hstate.isShadow) return hstate.virtualPnL;
   if(hstate.ticket == 0) return 0;
   if(!PositionSelectByTicket(hstate.ticket)) return 0;
   return PositionGetDouble(POSITION_PROFIT);
}

// Confirm a hedge ticket is still open on the broker
bool HM_IsHedgeOpen(const HM_HedgeState &hstate) {
   if(!hstate.active || hstate.isShadow) return false;
   if(hstate.ticket == 0) return false;
   return PositionSelectByTicket(hstate.ticket);
}

// NOTE: MQL5 free functions cannot return struct references (Type& return type is illegal).
// HedgeState access pattern:
//   Read-only:  HM_HedgeState hstate = (gridDir==DIR_BUY)?g_HM_BuyGridHedge:g_HM_SellGridHedge;
//   Read+write: same copy, then write-back:
//               if(gridDir==DIR_BUY) g_HM_BuyGridHedge=hstate; else g_HM_SellGridHedge=hstate;
// Session access pattern:
//   Read-only:  SK_GridSession sess = (gridDir==DIR_BUY)?g_BuySession:g_SellSession;
//   Single-field write: if(cond) g_BuySession.field=val; else g_SellSession.field=val;

//════════════════════════════════════════════════════════════════════
//  PARTIAL CLOSE — close part of a hedge position
//  Used by micro-recovery (E018) to unwind the hedge in steps.
//════════════════════════════════════════════════════════════════════

bool HM_PartialClose(ulong ticket, double closeLots, ENUM_SK_TRADE_DIR hedgeDir,
                      string reason) {
   if(!PositionSelectByTicket(ticket)) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [HM] PartialClose: ticket #%llu not found", ticket));
      return false;
   }
   double fullLots = PositionGetDouble(POSITION_VOLUME);
   double stepLots = NormalizeDouble(
      MathMin(closeLots, fullLots),
      (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS));
   double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double stepSize = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(stepSize > 0)
      stepLots = MathFloor(stepLots / stepSize) * stepSize;
   stepLots = NormalizeDouble(MathMax(stepLots, minLot), 2);

   MqlTradeRequest req = {};
   MqlTradeResult  res = {};
   req.action   = TRADE_ACTION_DEAL;
   req.symbol   = _Symbol;
   req.position = ticket;
   req.volume   = stepLots;
   req.type     = (hedgeDir == DIR_SELL) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   req.price    = (req.type == ORDER_TYPE_BUY)
      ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
      : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   req.deviation = MaxSlippage;
   req.magic     = HM_HedgeMagic();
   req.comment   = "HM_STEP_" + reason;

   for(int attempt = 1; attempt <= HM_RETRY_MAX; attempt++) {
      req.price = (req.type == ORDER_TYPE_BUY)
         ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
         : SymbolInfoDouble(_Symbol, SYMBOL_BID);
      bool sent = OrderSend(req, res);
      if(sent && res.retcode == TRADE_RETCODE_DONE) {
         Log_Add(LOG_INFO, StringFormat(
            "🔁 [HM] Partial close | #%llu | %s | %.2f lots | Reason: %s",
            ticket, SK_DirStr(hedgeDir), stepLots, reason));
         return true;
      }
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [HM] PartialClose attempt %d failed | #%llu | retcode: %d",
         attempt, ticket, res.retcode));
      if(attempt < HM_RETRY_MAX) Sleep(HM_RETRY_DELAY_MS);
   }
   Log_Add(LOG_ERROR, StringFormat(
      "❌ [HM] PartialClose FAILED #%llu after %d attempts", ticket, HM_RETRY_MAX));
   return false;
}

//════════════════════════════════════════════════════════════════════
//  PLACE REAL HEDGE ORDER
//  E013: BUY grid breakthrough → SELL hedge at market (Bid)
//  E014: SELL grid breakthrough → BUY hedge at market (Ask)
//  Hedge magic = MagicNumber + HM_HEDGE_MAGIC_OFFSET
//  No TP — HedgeManager controls full lifecycle via micro-recovery
//════════════════════════════════════════════════════════════════════

bool HM_PlaceHedgeOrder(ENUM_SK_TRADE_DIR hedgeDir, double lots,
                         double breakthroughPx, ulong &outTicket) {
   outTicket = 0;
   MqlTradeRequest req = {};
   MqlTradeResult  res = {};

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   req.action    = TRADE_ACTION_DEAL;
   req.symbol    = _Symbol;
   req.volume    = lots;
   req.type      = (hedgeDir == DIR_SELL) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
   req.price     = (hedgeDir == DIR_SELL) ? bid : ask;
   req.sl        = 0.0; // HedgeManager manages exit — no hard SL
   req.tp        = 0.0; // No broker TP — micro recovery controls close
   req.deviation = MaxSlippage;
   req.magic     = HM_HedgeMagic();
   req.comment   = StringFormat("HDGE_%s_BT%.5f",
      SK_DirStr(hedgeDir), breakthroughPx);

   for(int attempt = 1; attempt <= HM_RETRY_MAX; attempt++) {
      req.price = (hedgeDir == DIR_SELL)
         ? SymbolInfoDouble(_Symbol, SYMBOL_BID)
         : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      bool sent = OrderSend(req, res);
      if(sent && res.retcode == TRADE_RETCODE_DONE) {
         outTicket = res.order;
         Log_Add(LOG_INFO, StringFormat(
            "🛡️ [HM] Hedge placed | %s | #%llu | Lots: %.2f | @%.5f | BT: %.5f | Magic: %d",
            SK_DirStr(hedgeDir), outTicket, lots, req.price,
            breakthroughPx, HM_HedgeMagic()));
         return true;
      }
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [HM] Hedge attempt %d failed | %s | retcode: %d | %s",
         attempt, SK_DirStr(hedgeDir), res.retcode, res.comment));
      if(attempt < HM_RETRY_MAX) Sleep(HM_RETRY_DELAY_MS);
   }
   Log_Add(LOG_ERROR, StringFormat(
      "❌ [HM] Hedge FAILED after %d attempts | %s | BT: %.5f",
      HM_RETRY_MAX, SK_DirStr(hedgeDir), breakthroughPx));
   return false;
}

//════════════════════════════════════════════════════════════════════
//  BREAKTHROUGH DETECTION
//  BUY  grid: price falls > HedgeBreakthroughPips below L1 entry (support)
//  SELL grid: price rises > HedgeBreakthroughPips above L1 entry (resistance)
//  Returns true + fills outBreakthroughPx if breakthrough confirmed
//════════════════════════════════════════════════════════════════════

bool HM_IsBreakthrough(ENUM_SK_TRADE_DIR gridDir, double &outBreakthroughPx) {
   if(g_PipSize <= 0) return false;

   // Read-only session copy — no write-back needed
   SK_GridSession sess = (gridDir == DIR_BUY) ? g_BuySession : g_SellSession;
   if(sess.activeCount == 0) return false; // No active grid
   if(sess.hedgeActive)      return false; // Already hedged

   double srLevel = sess.entryPrice_L1;
   if(srLevel <= 0) return false;

   double bid        = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double breakDist  = (double)HedgeBreakthroughPips * g_PipSize;

   if(gridDir == DIR_BUY) {
      // Support breakthrough: Bid falls below (support − breakDist)
      outBreakthroughPx = srLevel - breakDist;
      return (bid <= outBreakthroughPx);
   } else {
      // Resistance breakthrough: Bid rises above (resistance + breakDist)
      outBreakthroughPx = srLevel + breakDist;
      return (bid >= outBreakthroughPx);
   }
}

//════════════════════════════════════════════════════════════════════
//  ACTIVATE HEDGE — handles the full E013/E014 flow
//  Decides shadow vs real based on EnableShadowHedge parameter.
//  gridDir = DIR_BUY → E013 (SELL hedge)
//  gridDir = DIR_SELL → E014 (BUY hedge)
//════════════════════════════════════════════════════════════════════

void HM_ActivateHedge(ENUM_SK_TRADE_DIR gridDir, double breakthroughPx) {
   // Value copies — MQL5 free functions cannot return struct references
   HM_HedgeState hstate = (gridDir == DIR_BUY) ? g_HM_BuyGridHedge : g_HM_SellGridHedge;
   if(hstate.active) return; // Already hedged — no write-back needed

   SK_GridSession sess = (gridDir == DIR_BUY) ? g_BuySession : g_SellSession;

   // Hedge direction is opposite to the grid
   ENUM_SK_TRADE_DIR hedgeDir = (gridDir == DIR_BUY) ? DIR_SELL : DIR_BUY;

   // Hedge lot = total grid lots (locks in the floating loss)
   double hedgeLots = sess.totalLots;
   if(hedgeLots <= 0) hedgeLots = g_P_LotSize;
   double minLot    = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot    = MathMin(MaxLotSize, SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX));
   double stepSize  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(stepSize > 0) hedgeLots = MathFloor(hedgeLots / stepSize) * stepSize;
   hedgeLots = NormalizeDouble(MathMax(minLot, MathMin(hedgeLots, maxLot)), 2);

   int evId = (gridDir == DIR_BUY) ? EV_E013_HEDGE_BUY : EV_E014_HEDGE_SELL;

   // Populate state struct
   ZeroMemory(hstate);
   hstate.hedgeDir          = hedgeDir;
   hstate.gridDir           = gridDir;
   hstate.originalLots      = hedgeLots;
   hstate.currentLots       = hedgeLots;
   hstate.breakthroughPrice = breakthroughPx;
   hstate.openTime          = TimeCurrent();
   hstate.lastStepTime      = TimeCurrent();
   hstate.microStepsDone    = 0;

   if(EnableShadowHedge) {
      // EVENT-015: virtual hedge — no real order placed yet
      hstate.active         = true;
      hstate.isShadow       = true;
      hstate.ticket         = 0;
      hstate.entryPrice     = (hedgeDir == DIR_SELL)
         ? SymbolInfoDouble(_Symbol, SYMBOL_BID)
         : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      hstate.virtualPnL     = 0;

      sess.shadowHedgeActive = true;
      Log_Add(LOG_INFO, StringFormat(
         "👻 [HM] EVENT-015 SHADOW HEDGE | Grid: %s | HedgeDir: %s"
         " | VirtualEntry: %.5f | Lots: %.2f | BT: %.5f",
         SK_DirStr(gridDir), SK_DirStr(hedgeDir),
         hstate.entryPrice, hedgeLots, breakthroughPx));

   } else {
      // EVENT-013 / EVENT-014: real hedge order
      ulong ticket = 0;
      if(HM_PlaceHedgeOrder(hedgeDir, hedgeLots, breakthroughPx, ticket)) {
         hstate.active     = true;
         hstate.isShadow   = false;
         hstate.ticket     = ticket;
         hstate.entryPrice = (hedgeDir == DIR_SELL)
            ? SymbolInfoDouble(_Symbol, SYMBOL_BID)
            : SymbolInfoDouble(_Symbol, SYMBOL_ASK);

         sess.hedgeActive = true;
         SK_SetState(S4_HEDGE_ACTIVE);

         Log_Add(LOG_INFO, StringFormat(
            "🛡️ [HM] %s HEDGE ACTIVE | Grid: %s | HedgeDir: %s"
            " | #%llu | Entry: %.5f | Lots: %.2f | BT: %.5f",
            (evId == EV_E013_HEDGE_BUY) ? "EVENT-013" : "EVENT-014",
            SK_DirStr(gridDir), SK_DirStr(hedgeDir),
            ticket, hstate.entryPrice, hedgeLots, breakthroughPx));
      } else {
         Log_Add(LOG_ERROR, StringFormat(
            "❌ [HM] Hedge placement failed for %s grid", SK_DirStr(gridDir)));
      }
   }

   // Write-back — applies for both shadow and real hedge paths
   if(gridDir == DIR_BUY) { g_HM_BuyGridHedge = hstate; g_BuySession = sess; }
   else                   { g_HM_SellGridHedge = hstate; g_SellSession = sess; }
}

//════════════════════════════════════════════════════════════════════
//  SHADOW HEDGE UPDATE — EVENT-015
//  Updates virtual PnL each tick. When virtual profit exceeds the
//  conversion threshold, places a real hedge order (converts).
//════════════════════════════════════════════════════════════════════

void HM_UpdateShadowHedge(HM_HedgeState &hstate) {
   if(!hstate.active || !hstate.isShadow) return;

   double bid          = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double pipValueLot  = HM_PipValuePerLot();

   // SELL hedge: profit when bid < entryPrice; BUY hedge: profit when bid > entryPrice
   double priceDiff = (hstate.hedgeDir == DIR_SELL)
      ? (hstate.entryPrice - bid)
      : (bid - hstate.entryPrice);
   double pipsMoved = priceDiff / g_PipSize;
   hstate.virtualPnL = pipsMoved * pipValueLot * hstate.originalLots;

   // Conversion check
   if(hstate.virtualPnL >= HM_SHADOW_THRESHOLD) {
      Log_Add(LOG_INFO, StringFormat(
         "👻→🛡️ [HM] EVENT-015 SHADOW CONVERTS | Grid: %s | VirtualPnL: $%.2f ≥ $%.2f threshold",
         SK_DirStr(hstate.gridDir), hstate.virtualPnL, HM_SHADOW_THRESHOLD));

      ulong ticket = 0;
      if(HM_PlaceHedgeOrder(hstate.hedgeDir, hstate.currentLots,
                              hstate.breakthroughPrice, ticket)) {
         hstate.isShadow   = false;
         hstate.ticket     = ticket;
         hstate.virtualPnL = 0;
         hstate.entryPrice = (hstate.hedgeDir == DIR_SELL)
            ? SymbolInfoDouble(_Symbol, SYMBOL_BID)
            : SymbolInfoDouble(_Symbol, SYMBOL_ASK);

         // Direct field writes — MQL5 free functions cannot return struct references
         if(hstate.gridDir == DIR_BUY) {
            g_BuySession.hedgeActive       = true;
            g_BuySession.shadowHedgeActive = false;
         } else {
            g_SellSession.hedgeActive       = true;
            g_SellSession.shadowHedgeActive = false;
         }

         SK_SetState(S4_HEDGE_ACTIVE);
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  MICRO HEDGE RECOVERY — EVENT-018
//  Partially closes the hedge in MicroHedgeDivisor steps as the grid
//  starts to recover.  Each step closes 1/MicroHedgeDivisor of the
//  original hedge lots.  Last step closes 100% of remaining volume.
//
//  Step trigger: hedge floating PnL > 0 (price moved in hedge direction)
//  AND at least HM_MICRO_STEP_COOLDOWN seconds have passed since last step.
//════════════════════════════════════════════════════════════════════

void HM_MicroRecoveryStep(HM_HedgeState &hstate) {
   if(!hstate.active || hstate.isShadow)          return;
   if(!EnableMicroHedgeRecovery)                  return;
   if(hstate.microStepsDone >= MicroHedgeDivisor) return;
   if(!HM_IsHedgeOpen(hstate))                    return;

   // Cooldown check
   if(TimeCurrent() - hstate.lastStepTime < HM_MICRO_STEP_COOLDOWN) return;

   // Only step when hedge is profitable (price moving in hedge direction)
   double pnl = HM_HedgeFloatingPnL(hstate);
   if(pnl <= 0) return;

   int step      = hstate.microStepsDone + 1;
   bool lastStep = (step >= MicroHedgeDivisor);
   double closeLots;

   if(lastStep) {
      // Close 100% of remaining volume on the last step
      if(PositionSelectByTicket(hstate.ticket))
         closeLots = PositionGetDouble(POSITION_VOLUME);
      else
         closeLots = hstate.currentLots;
   } else {
      closeLots = NormalizeDouble(hstate.originalLots / (double)MicroHedgeDivisor, 2);
   }

   string reason = StringFormat("MICRO_STEP%d_OF%d", step, MicroHedgeDivisor);
   if(HM_PartialClose(hstate.ticket, closeLots, hstate.hedgeDir, reason)) {
      hstate.microStepsDone++;
      hstate.lastStepTime = TimeCurrent();
      hstate.currentLots  = NormalizeDouble(hstate.currentLots - closeLots, 2);
      if(hstate.currentLots < 0) hstate.currentLots = 0;

      Log_Add(LOG_INFO, StringFormat(
         "🔁 [HM] EVENT-018 MICRO-STEP %d/%d | Grid: %s | Closed: %.2f lots"
         " | Remaining: %.2f | PnL at step: $%.2f",
         step, MicroHedgeDivisor,
         SK_DirStr(hstate.gridDir), closeLots, hstate.currentLots, pnl));

      if(lastStep) {
         // Hedge fully unwound
         hstate.active = false;
         hstate.ticket = 0;
         // Direct field write — MQL5 free functions cannot return struct references
         if(hstate.gridDir == DIR_BUY) g_BuySession.hedgeActive = false;
         else                           g_SellSession.hedgeActive = false;
         SK_SetState(S3_ACTIVE_TRADING);
         Log_Add(LOG_INFO, StringFormat(
            "✅ [HM] Hedge fully unwound | Grid: %s | All %d steps complete",
            SK_DirStr(hstate.gridDir), MicroHedgeDivisor));
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  STALE HEDGE DETECTION — confirms broker still holds hedge position
//  If the hedge ticket is gone (broker closed it via SL or manually),
//  reset the state so the system can re-hedge if needed.
//════════════════════════════════════════════════════════════════════

void HM_CheckHedgeStillOpen(HM_HedgeState &hstate) {
   if(!hstate.active || hstate.isShadow || hstate.ticket == 0) return;
   if(!PositionSelectByTicket(hstate.ticket)) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [HM] Hedge #%llu no longer open — resetting state (Grid: %s)",
         hstate.ticket, SK_DirStr(hstate.gridDir)));
      hstate.active = false;
      hstate.ticket = 0;
      // Direct field write — MQL5 free functions cannot return struct references
      if(hstate.gridDir == DIR_BUY) g_BuySession.hedgeActive = false;
      else                           g_SellSession.hedgeActive = false;
      // Return to recovery state if grid positions still open
      if(EE_CountPositions(hstate.gridDir) > 0)
         SK_SetState(S5_RECOVERY);
   }
}

//════════════════════════════════════════════════════════════════════
//  FORCE CLOSE HEDGE — used by Circuit Breaker, Force Close tier
//════════════════════════════════════════════════════════════════════

void HM_ForceCloseHedge(HM_HedgeState &hstate, string reason) {
   if(!hstate.active) return;
   if(!hstate.isShadow && hstate.ticket != 0) {
      if(PositionSelectByTicket(hstate.ticket)) {
         double lots = PositionGetDouble(POSITION_VOLUME);
         HM_PartialClose(hstate.ticket, lots, hstate.hedgeDir, "FORCE_" + reason);
      }
   }
   hstate.active = false;
   hstate.ticket = 0;
   // Direct field writes — MQL5 free functions cannot return struct references
   if(hstate.gridDir == DIR_BUY) {
      g_BuySession.hedgeActive       = false;
      g_BuySession.shadowHedgeActive = false;
   } else {
      g_SellSession.hedgeActive       = false;
      g_SellSession.shadowHedgeActive = false;
   }
   Log_Add(LOG_WARNING, StringFormat(
      "🔴 [HM] Hedge force-closed | Grid: %s | Reason: %s",
      SK_DirStr(hstate.gridDir), reason));
}

//════════════════════════════════════════════════════════════════════
//  LOCKED LOSS CALCULATION
//  The hedge locks in the grid's floating loss at the moment of hedge
//  placement.  Useful for circuit breaker and reporting.
//════════════════════════════════════════════════════════════════════

double HM_LockedLoss(ENUM_SK_TRADE_DIR gridDir) {
   // Read-only value copies — no write-back needed
   HM_HedgeState hstate = (gridDir == DIR_BUY) ? g_HM_BuyGridHedge : g_HM_SellGridHedge;
   if(!hstate.active) return 0;

   // Locked loss = grid floating PnL at hedge entry (negative = loss)
   // Approximation: (avgGridEntry - hedgeEntry) * lots for BUY grid SELL hedge
   SK_GridSession sess = (gridDir == DIR_BUY) ? g_BuySession : g_SellSession;
   double avgEntry = sess.avgEntryPrice;
   if(avgEntry <= 0) return 0;

   double pipsMoved = 0;
   if(gridDir == DIR_BUY) {
      // BUY grid hedged: loss when hedge entry < avgBuyEntry
      pipsMoved = (avgEntry - hstate.breakthroughPrice) / g_PipSize;
   } else {
      pipsMoved = (hstate.breakthroughPrice - avgEntry) / g_PipSize;
   }
   return -MathAbs(pipsMoved * HM_PipValuePerLot() * sess.totalLots);
}

//════════════════════════════════════════════════════════════════════
//  HEDGE MANAGER STATUS QUERY (for Dashboard / Telegram)
//════════════════════════════════════════════════════════════════════

string HM_StatusLine(ENUM_SK_TRADE_DIR gridDir) {
   // Read-only value copy — no write-back needed
   HM_HedgeState hstate = (gridDir == DIR_BUY) ? g_HM_BuyGridHedge : g_HM_SellGridHedge;
   if(!hstate.active) return SK_DirStr(gridDir) + " hedge: ⬜ NONE";
   if(hstate.isShadow)
      return StringFormat("%s hedge: 👻 SHADOW | VPnL: $%.2f (threshold $%.0f)",
         SK_DirStr(gridDir), hstate.virtualPnL, HM_SHADOW_THRESHOLD);
   return StringFormat("%s hedge: 🛡️ LIVE #%llu | %s | Steps: %d/%d | Lots: %.2f",
      SK_DirStr(gridDir), hstate.ticket,
      SK_DirStr(hstate.hedgeDir),
      hstate.microStepsDone, MicroHedgeDivisor,
      hstate.currentLots);
}

//════════════════════════════════════════════════════════════════════
//  MAIN TICK HANDLER
//  Call in OnTick after ExitEngine_OnTick().
//  Order per tick:
//    1. Check BUY grid breakthrough → E013 or E015
//    2. Check SELL grid breakthrough → E014 or E015
//    3. Update shadow hedge virtual PnL + conversion check (E015)
//    4. Micro recovery steps on live hedges (E018)
//    5. Stale hedge detection (position closed externally)
//════════════════════════════════════════════════════════════════════

void HedgeManager_OnTick() {
   if(g_State == S8_EMERGENCY) return;
   if(!g_Toggle_Hedge && !EnableShadowHedge) return;  // g_Toggle_Hedge = runtime ON/OFF

   // ── 1. BUY grid breakthrough check (EVENT-013 / E015) ──────────
   if(!g_HM_BuyGridHedge.active && EE_CountPositions(DIR_BUY) > 0) {
      double btPx = 0;
      if(HM_IsBreakthrough(DIR_BUY, btPx))
         HM_ActivateHedge(DIR_BUY, btPx);
   }

   // ── 2. SELL grid breakthrough check (EVENT-014 / E015) ─────────
   if(!g_HM_SellGridHedge.active && EE_CountPositions(DIR_SELL) > 0) {
      double btPx = 0;
      if(HM_IsBreakthrough(DIR_SELL, btPx))
         HM_ActivateHedge(DIR_SELL, btPx);
   }

   // ── 3. Shadow hedge updates (E015 — virtual PnL + conversion) ──
   if(g_HM_BuyGridHedge.active && g_HM_BuyGridHedge.isShadow)
      HM_UpdateShadowHedge(g_HM_BuyGridHedge);
   if(g_HM_SellGridHedge.active && g_HM_SellGridHedge.isShadow)
      HM_UpdateShadowHedge(g_HM_SellGridHedge);

   // ── 4. Micro recovery (E018 — step-based partial close) ─────────
   if(g_HM_BuyGridHedge.active && !g_HM_BuyGridHedge.isShadow)
      HM_MicroRecoveryStep(g_HM_BuyGridHedge);
   if(g_HM_SellGridHedge.active && !g_HM_SellGridHedge.isShadow)
      HM_MicroRecoveryStep(g_HM_SellGridHedge);

   // ── 5. Stale hedge detection ────────────────────────────────────
   if(g_HM_BuyGridHedge.active && !g_HM_BuyGridHedge.isShadow)
      HM_CheckHedgeStillOpen(g_HM_BuyGridHedge);
   if(g_HM_SellGridHedge.active && !g_HM_SellGridHedge.isShadow)
      HM_CheckHedgeStillOpen(g_HM_SellGridHedge);
}

//════════════════════════════════════════════════════════════════════
//  EXTERNAL API — for SafetySystems and Circuit Breaker
//════════════════════════════════════════════════════════════════════

void HedgeManager_ForceCloseAll(string reason) {
   HM_ForceCloseHedge(g_HM_BuyGridHedge,  reason);
   HM_ForceCloseHedge(g_HM_SellGridHedge, reason);
}

bool HedgeManager_IsHedgeActive(ENUM_SK_TRADE_DIR gridDir) {
   // Direct ternary field read — no alias needed
   return (gridDir == DIR_BUY) ? g_HM_BuyGridHedge.active : g_HM_SellGridHedge.active;
}

double HedgeManager_LockedLoss(ENUM_SK_TRADE_DIR gridDir) {
   return HM_LockedLoss(gridDir);
}

// ── ZMQ / Dashboard accessor stubs ───────────────────────────────
// True if any active hedge is running in shadow (virtual) mode
bool HedgeManager_IsShadowActive() {
   return (g_HM_BuyGridHedge.active  && g_HM_BuyGridHedge.isShadow) ||
          (g_HM_SellGridHedge.active && g_HM_SellGridHedge.isShadow);
}
// Total micro-recovery steps completed across both hedges
int HedgeManager_GetRecoveryStep() {
   return g_HM_BuyGridHedge.microStepsDone + g_HM_SellGridHedge.microStepsDone;
}
// Combined locked loss (USD) across both BUY and SELL grid hedges
double HedgeManager_GetLockedLoss() {
   return HedgeManager_LockedLoss(DIR_BUY) + HedgeManager_LockedLoss(DIR_SELL);
}

//════════════════════════════════════════════════════════════════════
//  INITIALISE MODULE
//════════════════════════════════════════════════════════════════════

void HedgeManager_Init() {
   ZeroMemory(g_HM_BuyGridHedge);
   ZeroMemory(g_HM_SellGridHedge);
   g_HM_BuyGridHedge.gridDir  = DIR_BUY;
   g_HM_BuyGridHedge.hedgeDir = DIR_SELL;
   g_HM_SellGridHedge.gridDir = DIR_SELL;
   g_HM_SellGridHedge.hedgeDir= DIR_BUY;

   UE_RegisterModule("HedgeManager", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "🛡️ [HM] HedgeManager initialised | Hedge: %s | Shadow: %s"
      " | Breakthrough: %d pips | MicroDivisor: %d | HedgeMagic: %d",
      EnableHedge ? "ON" : "OFF",
      EnableShadowHedge ? "ON" : "OFF",
      HedgeBreakthroughPips,
      MicroHedgeDivisor,
      HM_HedgeMagic()));
}

#endif // SK_STOP_BOT_HEDGEMANAGER_MQH
