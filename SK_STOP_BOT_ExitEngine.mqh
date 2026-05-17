//+------------------------------------------------------------------+
//|  SK_STOP_BOT_ExitEngine.mqh                                      |
//|  🎯 Layer 4 — Exit Engine: TP + Breakeven Management            |
//|  Sprint 4 | Build 20260505                                       |
//|  Events E009–E012 (BUY/SELL TP, BUY/SELL Breakeven)            |
//|  AUTH-10: g_PipSize throughout all pip calculations              |
//|  Authoritative formula: Part 04A Section 5 + Part 9B walkthroughs
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_EXITENGINE_MQH
#define SK_STOP_BOT_EXITENGINE_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_EntryEngine.mqh"

//════════════════════════════════════════════════════════════════════
//  POSITION STATE CACHE
//  peakFavorablePrice and breakevenActive are in-memory fields only.
//  EE_SyncPositions() completely rebuilds g_Positions[] from MT5 on
//  every call, zeroing all fields it does not explicitly set.
//  This cache preserves directional peak tracking + BE state across
//  tick boundaries, keyed by ticket number.
//════════════════════════════════════════════════════════════════════
#define XE_CACHE_MAX (SK_MAX_GRID_LEVELS * 2 + 4)

struct XE_PosState {
   ulong  ticket;
   double peakFavorablePrice;   // Highest Bid (BUY) / Lowest Bid (SELL) seen
   bool   breakevenActive;      // BE SL already placed
};

XE_PosState g_XE_Cache[XE_CACHE_MAX];
int         g_XE_CacheCount  = 0;
int         g_XE_TPsThisTick = 0;   // Gap cascade counter
datetime    g_XE_LastTPTime  = 0;

//────────────────────────────────────────────────────────────────────
//  Cache helpers
//────────────────────────────────────────────────────────────────────

int XE_CacheFind(ulong ticket) {
   for(int i = 0; i < g_XE_CacheCount; i++)
      if(g_XE_Cache[i].ticket == ticket) return i;
   return -1;
}

void XE_CacheAdd(ulong ticket, double peakPrice, bool beActive) {
   if(g_XE_CacheCount >= XE_CACHE_MAX) {
      Log_Add(LOG_WARNING, "⚠️ [XE] Cache full — cannot add entry");
      return;
   }
   g_XE_Cache[g_XE_CacheCount].ticket             = ticket;
   g_XE_Cache[g_XE_CacheCount].peakFavorablePrice = peakPrice;
   g_XE_Cache[g_XE_CacheCount].breakevenActive    = beActive;
   g_XE_CacheCount++;
}

void XE_CacheUpdate(int idx, double peakPrice, bool beActive) {
   if(idx < 0 || idx >= g_XE_CacheCount) return;
   g_XE_Cache[idx].peakFavorablePrice = peakPrice;
   g_XE_Cache[idx].breakevenActive    = beActive;
}

void XE_CacheRemove(ulong ticket) {
   int idx = XE_CacheFind(ticket);
   if(idx < 0) return;
   for(int i = idx; i < g_XE_CacheCount - 1; i++)
      g_XE_Cache[i] = g_XE_Cache[i + 1];
   g_XE_CacheCount--;
}

// Remove cache entries whose tickets are no longer in g_Positions[]
void XE_PruneCache() {
   for(int c = g_XE_CacheCount - 1; c >= 0; c--) {
      bool found = false;
      for(int p = 0; p < g_PositionCount; p++) {
         if(g_Positions[p].ticket == g_XE_Cache[c].ticket) { found = true; break; }
      }
      if(!found) {
         for(int i = c; i < g_XE_CacheCount - 1; i++)
            g_XE_Cache[i] = g_XE_Cache[i + 1];
         g_XE_CacheCount--;
      }
   }
}

// Apply cache → g_Positions[]: restores fields zeroed by EE_SyncPositions
void XE_ApplyCacheToPositions() {
   for(int p = 0; p < g_PositionCount; p++) {
      ulong ticket = g_Positions[p].ticket;
      int   idx    = XE_CacheFind(ticket);
      if(idx >= 0) {
         // Restore from persisted state
         g_Positions[p].peakFavorablePrice = g_XE_Cache[idx].peakFavorablePrice;
         g_Positions[p].breakevenActive    = g_XE_Cache[idx].breakevenActive;
      } else {
         // First encounter (new position or EA restart): seed from entry price.
         // entryPrice for BUY = Ask at fill; for SELL = Bid at fill — correct anchors.
         double seed = g_Positions[p].entryPrice;
         if(seed <= 0) seed = SymbolInfoDouble(_Symbol, SYMBOL_BID);

         // Infer breakevenActive from existing SL (EA restart detection):
         // BUY:  SL >= entryPrice means a breakeven SL was already moved up
         // SELL: SL <= entryPrice means a breakeven SL was already moved down
         bool beGuess = false;
         double sl = g_Positions[p].stopLoss;
         if(sl > 0) {
            if(g_Positions[p].direction == (int)DIR_BUY  && sl >= g_Positions[p].entryPrice)
               beGuess = true;
            if(g_Positions[p].direction == (int)DIR_SELL && sl <= g_Positions[p].entryPrice)
               beGuess = true;
         }

         g_Positions[p].peakFavorablePrice = seed;
         g_Positions[p].breakevenActive    = beGuess;
         XE_CacheAdd(ticket, seed, beGuess);
      }
   }
}

// Save g_Positions[] state → cache after ExitEngine processes the tick
void XE_SaveCacheFromPositions() {
   for(int p = 0; p < g_PositionCount; p++) {
      ulong ticket = g_Positions[p].ticket;
      int   idx    = XE_CacheFind(ticket);
      if(idx >= 0)
         XE_CacheUpdate(idx,
            g_Positions[p].peakFavorablePrice,
            g_Positions[p].breakevenActive);
      else
         XE_CacheAdd(ticket,
            g_Positions[p].peakFavorablePrice,
            g_Positions[p].breakevenActive);
   }
}

//════════════════════════════════════════════════════════════════════
//  SESSION RESET (inline — avoids circular include with GridEngine)
//  Called after all positions on one side are confirmed closed.
//════════════════════════════════════════════════════════════════════

void XE_ResetSessionIfComplete(ENUM_SK_TRADE_DIR dir) {
   if(dir == DIR_BUY) ZeroMemory(g_BuySession); else ZeroMemory(g_SellSession);
   Log_Add(LOG_INFO, StringFormat(
      "♻️ [XE] %s session complete — all levels closed", SK_DirStr(dir)));
   if(EE_CountPositions(DIR_BUY) == 0 && EE_CountPositions(DIR_SELL) == 0)
      SK_SetState(S1_IDLE);
}

//════════════════════════════════════════════════════════════════════
//  STOP LOSS MODIFICATION — TRADE_ACTION_SLTP (MQL5 only, AUTH-01)
//  Used exclusively by the breakeven engine to move SL to BE price.
//════════════════════════════════════════════════════════════════════

bool XE_ModifySL(ulong ticket, double newSL) {
   if(!PositionSelectByTicket(ticket)) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [XE] ModifySL: ticket #%llu not found on broker", ticket));
      return false;
   }
   MqlTradeRequest req = {};
   MqlTradeResult  res = {};
   req.action   = TRADE_ACTION_SLTP;
   req.symbol   = _Symbol;
   req.position = ticket;
   req.sl       = NormalizeDouble(newSL, _Digits);
   req.tp       = PositionGetDouble(POSITION_TP);

   bool ok = OrderSend(req, res);
   if(!ok || res.retcode != TRADE_RETCODE_DONE) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [XE] ModifySL failed | #%llu | newSL: %.5f | retcode: %d | %s",
         ticket, newSL, res.retcode, res.comment));
      return false;
   }
   return true;
}

//════════════════════════════════════════════════════════════════════
//  TP ENGINE — Events E009 (BUY TP Hit) and E010 (SELL TP Hit)
//
//  Hit conditions (Part 9B, Section 4):
//    BUY:  Bid >= pos.takeProfit  → close via ORDER_TYPE_SELL
//    SELL: Ask <= pos.takeProfit  → close via ORDER_TYPE_BUY
//
//  Gap cascade: checking every position on every tick means a price
//  gap past multiple TPs naturally closes all of them in one tick.
//  No special gap-detection code needed — it is implicit.
//════════════════════════════════════════════════════════════════════

bool XE_IsTPHit(const SK_GridPosition &pos) {
   if(pos.takeProfit <= 0) return false;
   if(pos.direction == (int)DIR_BUY) {
      return (SymbolInfoDouble(_Symbol, SYMBOL_BID) >= pos.takeProfit);
   } else {
      return (SymbolInfoDouble(_Symbol, SYMBOL_ASK) <= pos.takeProfit);
   }
}

// Close one position at TP.  All field copies happen BEFORE the close
// call because EntryEngine_ClosePosition shifts g_Positions[] in-place.
bool XE_CloseAtTP(int posIdx) {
   if(posIdx < 0 || posIdx >= g_PositionCount) return false;

   // Snapshot before modification
   ulong  ticket  = g_Positions[posIdx].ticket;
   int    dir     = g_Positions[posIdx].direction;
   int    level   = g_Positions[posIdx].gridLevel;
   double entryPx = g_Positions[posIdx].entryPrice;
   double tpPx    = g_Positions[posIdx].takeProfit;
   double lots    = g_Positions[posIdx].lotSize;

   int    evId   = (dir == (int)DIR_BUY) ? EV_E009_BUY_TP : EV_E010_SELL_TP;
   string evTag  = (evId == EV_E009_BUY_TP) ? "EVENT-009" : "EVENT-010";
   string reason = StringFormat("%s_TP_L%d", evTag, level);

   if(!EntryEngine_ClosePosition(ticket, reason)) return false;

   // Post-close telemetry (position already gone from broker)
   double closePx  = (dir == (int)DIR_BUY)
      ? SymbolInfoDouble(_Symbol, SYMBOL_BID)
      : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double pipGain  = (g_PipSize > 0) ? MathAbs(closePx - entryPx) / g_PipSize : 0;
   double comm     = BrokerCommission * lots;

   g_XE_TPsThisTick++;
   g_XE_LastTPTime = TimeCurrent();
   XE_CacheRemove(ticket);

   Log_Add(LOG_INFO, StringFormat(
      "💰 [XE] %s | %s L%d TP HIT | #%llu | Entry: %.5f | TP: %.5f | Close≈%.5f | Pips: %.1f | Lots: %.2f | Comm: $%.2f",
      evTag, SK_DirStr((ENUM_SK_TRADE_DIR)dir), level,
      ticket, entryPx, tpPx, closePx, pipGain, lots, comm));

   return true;
}

// Scan all positions for TP hits.  Iterates backwards so array compaction
// from EntryEngine_ClosePosition does not invalidate remaining indices.
void XE_CheckAllTPs() {
   g_XE_TPsThisTick = 0;
   bool anyBuyClosed  = false;
   bool anySellClosed = false;

   for(int i = g_PositionCount - 1; i >= 0; i--) {
      if(!XE_IsTPHit(g_Positions[i])) continue;
      int dir = g_Positions[i].direction;
      if(XE_CloseAtTP(i)) {
         if(dir == (int)DIR_BUY)  anyBuyClosed  = true;
         else                      anySellClosed = true;
         // g_PositionCount is now decremented; i continues backwards safely
      }
   }

   if(g_XE_TPsThisTick > 1)
      Log_Add(LOG_INFO, StringFormat(
         "⚡ [XE] GAP CASCADE: %d positions TP-closed in one tick",
         g_XE_TPsThisTick));

   // Session cleanup when all positions on one side are gone
   if(anyBuyClosed && EE_CountPositions(DIR_BUY) == 0)
      XE_ResetSessionIfComplete(DIR_BUY);
   if(anySellClosed && EE_CountPositions(DIR_SELL) == 0)
      XE_ResetSessionIfComplete(DIR_SELL);
}

//════════════════════════════════════════════════════════════════════
//  BREAKEVEN ENGINE — Events E011 (BUY BE) and E012 (SELL BE)
//
//  Authoritative formula (Part 04A, Section 5):
//
//  BUY — track highest Bid since open:
//    if(bid > peakFavorablePrice)  peakFavorablePrice = bid
//    peakGain    = peakFavorablePrice − entryPrice
//    currentGain = bid − entryPrice
//    reversalPct = (peakGain − currentGain) / peakGain × 100
//    if(reversalPct ≥ BreakevenReversalPct)
//        newSL = entryPrice + BreakevenBufferPips × g_PipSize
//
//  SELL — track lowest Bid since open:
//    if(bid < peakFavorablePrice)  peakFavorablePrice = bid
//    peakGain    = entryPrice − peakFavorablePrice
//    currentGain = entryPrice − bid
//    reversalPct = (peakGain − currentGain) / peakGain × 100
//    if(reversalPct ≥ BreakevenReversalPct)
//        newSL = entryPrice − BreakevenBufferPips × g_PipSize
//════════════════════════════════════════════════════════════════════

void XE_UpdateBreakeven(SK_GridPosition &pos) {
   if(!g_Toggle_Breakeven)   return;  // g_Toggle_Breakeven = runtime ON/OFF
   if(pos.breakevenActive)   return;
   if(g_PipSize <= 0)        return;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   // Safety: ensure peak is anchored to a valid price
   if(pos.peakFavorablePrice <= 0)
      pos.peakFavorablePrice = pos.entryPrice;

   if(pos.direction == (int)DIR_BUY) {
      // ── BUY breakeven (EVENT-011) ──────────────────────────────
      if(bid > pos.peakFavorablePrice)
         pos.peakFavorablePrice = bid;

      double peakGain    = pos.peakFavorablePrice - pos.entryPrice;
      double currentGain = bid - pos.entryPrice;

      if(peakGain <= 0) return; // Position not yet in profit — nothing to protect

      double reversalPct = (peakGain - currentGain) / peakGain * 100.0;

      if(reversalPct >= (double)g_P_BreakevenReversalPct) {
         double newSL = NormalizeDouble(
            pos.entryPrice + (double)BreakevenBufferPips * g_PipSize, _Digits);

         if(XE_ModifySL(pos.ticket, newSL)) {
            pos.breakevenActive = true;
            pos.stopLoss        = newSL;

            Log_Add(LOG_INFO, StringFormat(
               "🛡️ [XE] EVENT-011 BUY BE | #%llu | L%d | Peak: %.5f | Entry: %.5f"
               " | ReversalPct: %.1f%% (≥%d%%) | NewSL: %.5f | Buffer: %d pips",
               pos.ticket, pos.gridLevel,
               pos.peakFavorablePrice, pos.entryPrice,
               reversalPct, g_P_BreakevenReversalPct,
               newSL, BreakevenBufferPips));
         }
      }

   } else {
      // ── SELL breakeven (EVENT-012) ─────────────────────────────
      if(bid < pos.peakFavorablePrice)
         pos.peakFavorablePrice = bid;

      double peakGain    = pos.entryPrice - pos.peakFavorablePrice;
      double currentGain = pos.entryPrice - bid;

      if(peakGain <= 0) return; // Position not yet in profit

      double reversalPct = (peakGain - currentGain) / peakGain * 100.0;

      if(reversalPct >= (double)g_P_BreakevenReversalPct) {
         double newSL = NormalizeDouble(
            pos.entryPrice - (double)BreakevenBufferPips * g_PipSize, _Digits);

         if(XE_ModifySL(pos.ticket, newSL)) {
            pos.breakevenActive = true;
            pos.stopLoss        = newSL;

            Log_Add(LOG_INFO, StringFormat(
               "🛡️ [XE] EVENT-012 SELL BE | #%llu | L%d | Peak: %.5f | Entry: %.5f"
               " | ReversalPct: %.1f%% (≥%d%%) | NewSL: %.5f | Buffer: %d pips",
               pos.ticket, pos.gridLevel,
               pos.peakFavorablePrice, pos.entryPrice,
               reversalPct, g_P_BreakevenReversalPct,
               newSL, BreakevenBufferPips));
         }
      }
   }
}

void XE_CheckAllBreakevens() {
   for(int i = 0; i < g_PositionCount; i++)
      XE_UpdateBreakeven(g_Positions[i]);
}

//════════════════════════════════════════════════════════════════════
//  MAIN TICK HANDLER
//  Call order each tick (after EE_SyncPositions has already run):
//    1. Restore in-memory state from cache (lost by SyncPositions)
//    2. TP check — close all positions whose TP is breached
//    3. Re-apply cache (close shifted the array, zeroing fields again)
//    4. Breakeven update — track peaks, fire BE SL when reversal met
//    5. Save updated state to cache for next tick
//    6. Prune cache entries for positions no longer open
//════════════════════════════════════════════════════════════════════

void ExitEngine_OnTick() {
   if(g_State == S8_EMERGENCY) return;
   if(g_PositionCount == 0)    return;

   // Step 1: restore fields zeroed by the last EE_SyncPositions call
   XE_ApplyCacheToPositions();

   // Step 2: TP check — close any position whose TP is at or beyond current price
   XE_CheckAllTPs();

   // Step 3–5: if positions remain, update breakeven and persist state
   if(g_PositionCount > 0) {
      // Re-apply: XE_CloseAtTP → EntryEngine_ClosePosition shifted the array,
      // re-zeroing peakFavorablePrice on any positions that shifted up in slot
      XE_ApplyCacheToPositions();

      if(g_Toggle_Breakeven)
         XE_CheckAllBreakevens();

      XE_SaveCacheFromPositions();
   }

   // Step 6: remove stale cache entries (closed externally or by broker SL/TP)
   XE_PruneCache();
}

//════════════════════════════════════════════════════════════════════
//  EXTERNAL API — used by HedgeManager, SafetySystems, CircuitBreaker
//════════════════════════════════════════════════════════════════════

// Force-close all positions — Circuit Breaker (E026), FC_FORCE tier
void ExitEngine_ForceCloseAll(string reason) {
   Log_Add(LOG_WARNING, StringFormat(
      "🚨 [XE] FORCE CLOSE ALL | Reason: %s | Positions: %d",
      reason, g_PositionCount));
   EntryEngine_CloseAll(reason);
   g_XE_CacheCount = 0;
   ZeroMemory(g_XE_Cache);
   // CROSS-VERIFY FIX: reset both session structs so the next new entry
   // starts a clean session. Without this, sess.activeCount > 0 from the
   // closed session causes EE_RegisterPosition to skip re-init, leaving
   // entryPrice_L1 / avgEntryPrice / totalLots all stale.
   // NOTE: do NOT set state here — the caller (SafetySystems/CB) sets it.
   ZeroMemory(g_BuySession);
   ZeroMemory(g_SellSession);
}

// Close all positions for one direction — used by HedgeManager mesh reset
void ExitEngine_CloseDirection(ENUM_SK_TRADE_DIR dir, string reason) {
   Log_Add(LOG_INFO, StringFormat(
      "🔴 [XE] Close %s direction | Reason: %s", SK_DirStr(dir), reason));
   for(int i = g_PositionCount - 1; i >= 0; i--) {
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction != dir) continue;
      ulong tkt = g_Positions[i].ticket;
      EntryEngine_ClosePosition(tkt, reason);
      XE_CacheRemove(tkt);
   }
   if(EE_CountPositions(dir) == 0)
      XE_ResetSessionIfComplete(dir);
}

// Partial close: close the single worst-floating position for a direction
// Used by NoLoss Auto-Booking (E016) — returns ticket closed or 0
ulong ExitEngine_CloseWorstPosition(ENUM_SK_TRADE_DIR dir, string reason) {
   int    worstIdx  = -1;
   double worstPnL  = 0;
   for(int i = 0; i < g_PositionCount; i++) {
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction != dir) continue;
      if(!PositionSelectByTicket(g_Positions[i].ticket)) continue;
      double pnl = PositionGetDouble(POSITION_PROFIT);
      if(worstIdx < 0 || pnl < worstPnL) {
         worstIdx = i;
         worstPnL = pnl;
      }
   }
   if(worstIdx < 0) return 0;
   ulong tkt = g_Positions[worstIdx].ticket;
   if(EntryEngine_ClosePosition(tkt, reason)) {
      XE_CacheRemove(tkt);
      return tkt;
   }
   return 0;
}

// Total floating PnL for one direction — used by SafetySystems, NoLoss
double ExitEngine_FloatingPnL(ENUM_SK_TRADE_DIR dir) {
   double total = 0;
   for(int i = 0; i < g_PositionCount; i++) {
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction != dir) continue;
      if(PositionSelectByTicket(g_Positions[i].ticket))
         total += PositionGetDouble(POSITION_PROFIT);
   }
   return total;
}

// Combined BUY + SELL floating PnL — used by Circuit Breaker
double ExitEngine_TotalFloatingPnL() {
   return ExitEngine_FloatingPnL(DIR_BUY) + ExitEngine_FloatingPnL(DIR_SELL);
}

// How many TPs fired this tick (gap cascade detection by external systems)
int ExitEngine_TPsThisTick() { return g_XE_TPsThisTick; }

// Check if a specific ticket's breakeven is already active
bool ExitEngine_IsBreakevenActive(ulong ticket) {
   int idx = XE_CacheFind(ticket);
   if(idx >= 0) return g_XE_Cache[idx].breakevenActive;
   return false;
}

// Peak price for a ticket — used by Dashboard for display
double ExitEngine_PeakPrice(ulong ticket) {
   int idx = XE_CacheFind(ticket);
   if(idx >= 0) return g_XE_Cache[idx].peakFavorablePrice;
   return 0;
}

//════════════════════════════════════════════════════════════════════
//  INITIALISE MODULE
//════════════════════════════════════════════════════════════════════

void ExitEngine_Init() {
   g_XE_CacheCount  = 0;
   g_XE_TPsThisTick = 0;
   g_XE_LastTPTime  = 0;
   ZeroMemory(g_XE_Cache);

   // Seed cache for any positions already open (EA restart / re-attach)
   EE_SyncPositions();
   for(int i = 0; i < g_PositionCount; i++) {
      double seed = g_Positions[i].entryPrice;
      if(seed <= 0) seed = SymbolInfoDouble(_Symbol, SYMBOL_BID);

      // Infer whether breakeven SL was already moved:
      // BUY:  SL at or above entry → BE was activated
      // SELL: SL at or below entry (and > 0) → BE was activated
      bool beGuess = false;
      double sl = g_Positions[i].stopLoss;
      if(sl > 0) {
         if(g_Positions[i].direction == (int)DIR_BUY  && sl >= g_Positions[i].entryPrice)
            beGuess = true;
         if(g_Positions[i].direction == (int)DIR_SELL && sl <= g_Positions[i].entryPrice)
            beGuess = true;
      }

      XE_CacheAdd(g_Positions[i].ticket, seed, beGuess);
   }

   UE_RegisterModule("ExitEngine", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "🎯 [XE] ExitEngine initialised | Positions cached: %d"
      " | BE: %s | BEReversal: %d%% | BEBuffer: %d pips",
      g_PositionCount,
      g_Toggle_Breakeven ? "ON" : "OFF",
      g_P_BreakevenReversalPct,
      BreakevenBufferPips));
}

#endif // SK_STOP_BOT_EXITENGINE_MQH
