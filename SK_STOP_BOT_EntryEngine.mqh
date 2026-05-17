//+------------------------------------------------------------------+
//|  SK_STOP_BOT_EntryEngine.mqh                                     |
//|  🚀 Layer 4 — Order Placement: Safety Gates + MQL5 Execution     |
//|  Sprint 2 | Build 20260505                                       |
//|  Handles EVENT-001 (BUY L1) and EVENT-003 (SELL L1) execution   |
//|  All orders via MQL5 MqlTradeRequest — zero MQL4 syntax          |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_ENTRYENGINE_MQH
#define SK_STOP_BOT_ENTRYENGINE_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_SignalGenerator.mqh"

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define EE_MAX_RETRY      3     // Max order send retries
#define EE_RETRY_DELAY_MS 500   // Delay between retries (ms)
#define EE_COMMENT_PREFIX "SKBOT_"

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════

int     g_EE_TodayTrades = 0;
datetime g_EE_LastOrderTime = 0;

//════════════════════════════════════════════════════════════════════
//  MAGIC NUMBER OWNERSHIP CHECK
//  Accepts all magic numbers owned by this EA:
//    MagicNumber+0   = Grid market positions
//    MagicNumber+100 = Hedge positions (HM_HEDGE_MAGIC_OFFSET)
//    MagicNumber+200 = Buy Stop tree fills  (PT_BUY_STOP)
//    MagicNumber+300 = Sell Stop tree fills (PT_SELL_STOP)
//    MagicNumber+400 = Buy Limit tree fills (PT_BUY_LIMIT)
//    MagicNumber+500 = Sell Limit tree fills (PT_SELL_LIMIT)
//════════════════════════════════════════════════════════════════════

bool EE_IsOurMagic(long magic) {
   return (magic == (long)MagicNumber        ||
           magic == (long)(MagicNumber + 100) ||
           magic == (long)(MagicNumber + 200) ||
           magic == (long)(MagicNumber + 300) ||
           magic == (long)(MagicNumber + 400) ||
           magic == (long)(MagicNumber + 500));
}

//════════════════════════════════════════════════════════════════════
//  POSITION TRACKER — sync g_Positions[] from open trades
//════════════════════════════════════════════════════════════════════

void EE_SyncPositions() {
   g_PositionCount = 0;
   for(int i = 0; i < PositionsTotal(); i++) {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(!EE_IsOurMagic(PositionGetInteger(POSITION_MAGIC))) continue;
      if(g_PositionCount >= SK_MAX_GRID_LEVELS * 2 + 4) break;

      int _gpi = g_PositionCount; // cache index — static array cannot be aliased with &
      g_Positions[_gpi].ticket       = ticket;
      g_Positions[_gpi].direction    = (int)PositionGetInteger(POSITION_TYPE); // 0=BUY 1=SELL
      g_Positions[_gpi].entryPrice   = PositionGetDouble(POSITION_PRICE_OPEN);
      g_Positions[_gpi].takeProfit   = PositionGetDouble(POSITION_TP);
      g_Positions[_gpi].stopLoss     = PositionGetDouble(POSITION_SL);
      g_Positions[_gpi].lotSize      = PositionGetDouble(POSITION_VOLUME);
      g_Positions[_gpi].openTime     = (datetime)PositionGetInteger(POSITION_TIME);
      g_Positions[_gpi].floatingPL   = PositionGetDouble(POSITION_PROFIT);
      g_Positions[_gpi].comment      = PositionGetString(POSITION_COMMENT);

      // Parse grid level from comment (e.g. "SKBOT_BUYL3" → level 3)
      g_Positions[_gpi].gridLevel    = 1;
      string cmt = g_Positions[_gpi].comment;
      int lPos = StringFind(cmt, "_L");
      if(lPos >= 0) g_Positions[_gpi].gridLevel = (int)StringToInteger(StringSubstr(cmt, lPos + 2));

      g_PositionCount++;
   }
}

//════════════════════════════════════════════════════════════════════
//  COUNT GRID POSITIONS by direction
//════════════════════════════════════════════════════════════════════

int EE_CountPositions(ENUM_SK_TRADE_DIR dir) {
   int count = 0;
   for(int i = 0; i < g_PositionCount; i++)
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction == dir) count++;
   return count;
}

int EE_MaxGridLevelActive(ENUM_SK_TRADE_DIR dir) {
   int maxLvl = 0;
   for(int i = 0; i < g_PositionCount; i++)
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction == dir)
         maxLvl = MathMax(maxLvl, g_Positions[i].gridLevel);
   return maxLvl;
}

//════════════════════════════════════════════════════════════════════
//  DAILY LOSS GUARD
//════════════════════════════════════════════════════════════════════

bool EE_IsDailyLossBreached() {
   if(g_DailyLimitHit) return true;
   double balance  = AccountInfoDouble(ACCOUNT_BALANCE);
   double todayPnL = g_DailyClosedPnL;

   // Absolute USD limit
   if(g_P_DailyLossLimit > 0 && todayPnL <= -g_P_DailyLossLimit) {
      g_DailyLimitHit = true;
      Log_Add(LOG_WARNING, StringFormat(
         "🚫 [EE] Daily loss limit breached: $%.2f | Limit: $%.2f",
         todayPnL, g_P_DailyLossLimit));
      return true;
   }
   // Percentage limit
   if(DailyLossLimitPct > 0 && balance > 0) {
      double pct = (todayPnL / balance) * 100.0;
      if(pct <= -DailyLossLimitPct) {
         g_DailyLimitHit = true;
         Log_Add(LOG_WARNING, StringFormat(
            "🚫 [EE] Daily loss %% breached: %.2f%% | Limit: %.2f%%",
            pct, DailyLossLimitPct));
         return true;
      }
   }
   return false;
}

//════════════════════════════════════════════════════════════════════
//  MARGIN LEVEL CHECK (Force-Close Prevention tier evaluation)
//════════════════════════════════════════════════════════════════════

void EE_EvalFCTier() {
   double marginLevel = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);
   // No margin used → treat as healthy (no positions open) — use FC_WATCH baseline
   if(AccountInfoDouble(ACCOUNT_MARGIN) == 0) { SK_SetFCTier(FC_WATCH); return; }

   // Evaluate worst-to-best; first match wins.
   // FC_WATCH (enum value 0) is the mildest tier — does NOT block trading.
   // Core.mqh defines no separate FC_HEALTHY tier, so FC_WATCH covers both
   // the "elevated monitoring" range (300–499%) and the truly healthy range (≥500%).
   // OnTimer should use the raw marginLevel value to differentiate the two sub-ranges
   // rather than relying on the FC_WATCH enum value alone.
   if(marginLevel < 120.0)       SK_SetFCTier(FC_FORCE);   // 🚨 < 120%: 30s countdown → force-close all
   else if(marginLevel < 200.0)  SK_SetFCTier(FC_DERISK);  // 🔴 < 200%: close 25% + SL to entry
   else if(marginLevel < 300.0)  SK_SetFCTier(FC_FREEZE);  // 🟠 < 300%: block entries + cancel trees
   else                           SK_SetFCTier(FC_WATCH);   // 💛 ≥300%: no entry block (OnTimer elevates at 300–499%)
}

//════════════════════════════════════════════════════════════════════
//  PRE-ENTRY SAFETY GATE CHECKLIST (all must pass before any order)
//  Returns true = OK to proceed | false = blocked (reason logged)
//════════════════════════════════════════════════════════════════════

bool EE_SafetyGateCheck(ENUM_SK_TRADE_DIR dir, double lots, int gridLevel) {
   // Gate 1: Emergency / pause states
   if(g_EmergencyMode || g_State == S8_EMERGENCY) {
      Log_Add(LOG_WARNING, "🚫 [EE] Gate1 FAIL: Emergency mode active");
      return false;
   }

   // Gate 2: Daily loss limit
   if(EE_IsDailyLossBreached()) {
      Log_Add(LOG_WARNING, "🚫 [EE] Gate2 FAIL: Daily loss limit hit");
      return false;
   }

   // Gate 3: Loss streak pause
   if(g_LossStreakPaused) {
      Log_Add(LOG_WARNING, "🚫 [EE] Gate3 FAIL: Loss streak pause active");
      return false;
   }

   // Gate 4: Force-close prevention tier
   EE_EvalFCTier();
   if(g_FCTier >= FC_FREEZE) {
      Log_Add(LOG_WARNING, StringFormat(
         "🚫 [EE] Gate4 FAIL: FC Tier = %s — new entries blocked", SK_FCTierStr(g_FCTier)));
      return false;
   }

   // Gate 5: Max grid level check (AUTH-02: max 20)
   if(gridLevel > g_P_MaxGridLevels) {
      Log_Add(LOG_WARNING, StringFormat(
         "🚫 [EE] Gate5 FAIL: gridLevel %d > MaxGridLevels %d", gridLevel, g_P_MaxGridLevels));
      return false;
   }

   // Gate 6: Max drawdown check
   if(MaxDrawdownPercent > 0 && g_MaxDrawdownPct >= MaxDrawdownPercent) {
      Log_Add(LOG_WARNING, StringFormat(
         "🚫 [EE] Gate6 FAIL: MaxDrawdown %.1f%% ≥ limit %.1f%%",
         g_MaxDrawdownPct, MaxDrawdownPercent));
      return false;
   }

   // Gate 7: Spread check
   int spreadPoints = (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   double spreadPips = (g_PipSize > 0) ? (spreadPoints * _Point) / g_PipSize : 0;
   if(g_P_MaxSpread > 0 && spreadPips > (double)g_P_MaxSpread) {
      Log_Add(LOG_WARNING, StringFormat(
         "🚫 [EE] Gate7 FAIL: Spread %.1f pips > MaxSpread %d", spreadPips, g_P_MaxSpread));
      return false;
   }

   // Gate 8: Lot size within allowed bounds
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(lots < minLot || lots > maxLot || lots > MaxLotSize) {
      Log_Add(LOG_WARNING, StringFormat(
         "🚫 [EE] Gate8 FAIL: Lot %.2f outside bounds [%.2f, %.2f] or MaxLot %.2f",
         lots, minLot, maxLot, MaxLotSize));
      return false;
   }

   // Gate 9: Tiered risk gate — requirements escalate by level range
   if(gridLevel >= 9) {
      double marginLvl = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);

      if(gridLevel <= 12) {
         // L9–L12: EnableHighRiskGridMode + margin ≥ 300%
         if(!EnableHighRiskGridMode) {
            Log_Add(LOG_WARNING, StringFormat(
               "🚫 [EE] Gate9 FAIL: L%d requires EnableHighRiskGridMode=true", gridLevel));
            return false;
         }
         if(marginLvl < 300.0) {
            Log_Add(LOG_WARNING, StringFormat(
               "🚫 [EE] Gate9 FAIL: L%d requires MarginLevel≥300%%, current=%.0f%%",
               gridLevel, marginLvl));
            return false;
         }
      } else if(gridLevel <= 16) {
         // L13–L16: EnableHighRiskGridMode + margin ≥ 400%
         if(!EnableHighRiskGridMode) {
            Log_Add(LOG_WARNING, StringFormat(
               "🚫 [EE] Gate9 FAIL: L%d requires EnableHighRiskGridMode=true", gridLevel));
            return false;
         }
         if(marginLvl < 400.0) {
            Log_Add(LOG_WARNING, StringFormat(
               "🚫 [EE] Gate9 FAIL: L%d requires MarginLevel≥400%%, current=%.0f%%",
               gridLevel, marginLvl));
            return false;
         }
      } else {
         // L17–L20: EnableExtremeRiskGridMode (separate toggle) + margin ≥400% (Part 6 §41)
         if(!EnableExtremeRiskGridMode) {
            Log_Add(LOG_WARNING, StringFormat(
               "🚫 [EE] Gate9 FAIL: L%d requires EnableExtremeRiskGridMode=true", gridLevel));
            return false;
         }
         if(marginLvl < 400.0) {
            Log_Add(LOG_WARNING, StringFormat(
               "🚫 [EE] Gate9 FAIL: L%d requires MarginLevel≥400%% (ExtremeRisk), current=%.0f%%",
               gridLevel, marginLvl));
            return false;
         }
      }
   }

   return true;
}

//════════════════════════════════════════════════════════════════════
//  PLACE MARKET ORDER — MQL5 MqlTradeRequest (zero MQL4 syntax)
//  BUY entries use Ask | SELL entries use Bid  (AUTH rule 9)
//════════════════════════════════════════════════════════════════════

bool EE_PlaceMarketOrder(ENUM_SK_TRADE_DIR dir, double lots, double tp,
                          int gridLevel, string extraComment,
                          ulong &outTicket) {
   outTicket = 0;
   MqlTradeRequest request = {};
   MqlTradeResult  result  = {};

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   request.action    = TRADE_ACTION_DEAL;
   request.symbol    = _Symbol;
   request.volume    = lots;
   request.type      = (dir == DIR_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   request.price     = (dir == DIR_BUY) ? ask : bid;  // AUTH rule 9
   request.sl        = 0.0;  // EA manages SL via breakeven/hedge — no hard SL
   request.tp        = NormalizeDouble(tp, _Digits);
   request.deviation = MaxSlippage;
   request.magic     = MagicNumber;
   request.comment   = EE_COMMENT_PREFIX +
                        (dir == DIR_BUY ? "BUY" : "SEL") + "L" +
                        IntegerToString(gridLevel) +
                        (extraComment != "" ? "_" + extraComment : "");

   // Retry loop (up to EE_MAX_RETRY attempts)
   for(int attempt = 1; attempt <= EE_MAX_RETRY; attempt++) {
      request.price = (dir == DIR_BUY)
         ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
         : SymbolInfoDouble(_Symbol, SYMBOL_BID);

      bool sent = OrderSend(request, result);

      if(sent && result.retcode == TRADE_RETCODE_DONE) {
         outTicket = result.order;
         Log_Add(LOG_INFO, StringFormat(
            "✅ [EE] Order placed | #%llu | %s L%d | %.2f lots @ %.5f | TP: %.5f | Attempt: %d",
            outTicket, SK_DirStr(dir), gridLevel, lots, request.price, tp, attempt));
         return true;
      }

      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [EE] OrderSend attempt %d failed | retcode: %d | %s",
         attempt, result.retcode, result.comment));

      if(attempt < EE_MAX_RETRY) Sleep(EE_RETRY_DELAY_MS);
   }

   Log_Add(LOG_ERROR, StringFormat(
      "❌ [EE] Order FAILED after %d attempts | retcode: %d", EE_MAX_RETRY, result.retcode));
   return false;
}

//════════════════════════════════════════════════════════════════════
//  REGISTER NEW POSITION into g_Positions[]
//════════════════════════════════════════════════════════════════════

void EE_RegisterPosition(ulong ticket, ENUM_SK_TRADE_DIR dir, int gridLevel,
                          double entryPrice, double tp, double lots,
                          int eventId, const SK_Signal &sig) {
   if(g_PositionCount >= SK_MAX_GRID_LEVELS * 2 + 4) {
      Log_Add(LOG_WARNING, "⚠️ [EE] Position register: buffer full");
      return;
   }
   int _gpi = g_PositionCount; // cache index — static array cannot be aliased with &
   g_Positions[_gpi].ticket               = ticket;
   g_Positions[_gpi].direction            = (int)dir;
   g_Positions[_gpi].gridLevel            = gridLevel;
   g_Positions[_gpi].entryPrice           = entryPrice;
   g_Positions[_gpi].takeProfit           = tp;
   g_Positions[_gpi].stopLoss             = 0.0;
   g_Positions[_gpi].lotSize              = lots;
   g_Positions[_gpi].openTime             = TimeCurrent();
   g_Positions[_gpi].floatingPL           = 0.0;
   g_Positions[_gpi].peakFavorablePrice   = entryPrice;
   g_Positions[_gpi].breakevenActive      = false;
   g_Positions[_gpi].trailingActive       = false;
   g_Positions[_gpi].entrySource          = eventId;
   g_Positions[_gpi].comment              = EE_COMMENT_PREFIX +
                              (dir == DIR_BUY ? "BUY" : "SEL") + "L" +
                              IntegerToString(gridLevel);
   g_PositionCount++;

   // Update session state — value copy (MQL5 cannot return struct& from free functions)
   SK_GridSession sess = (dir == DIR_BUY) ? g_BuySession : g_SellSession;
   if(sess.activeCount == 0) {
      sess.direction       = dir;
      sess.entryPrice_L1   = entryPrice;
      sess.sessionOpenTime = TimeCurrent();
      sess.atrAtOpen       = g_CurrentATR;
      sess.spacingAtOpen   = g_P_GridSpacing;
   }
   sess.activeCount++;
   sess.totalLots     += lots;
   sess.avgEntryPrice  = (sess.avgEntryPrice * (sess.activeCount - 1) + entryPrice) / sess.activeCount;
   if(gridLevel > sess.maxLevelReached) sess.maxLevelReached = gridLevel;
   if(dir == DIR_BUY) g_BuySession = sess; else g_SellSession = sess; // write-back

   g_TotalTodayTrades++;
   g_EE_LastOrderTime = TimeCurrent();
}

//════════════════════════════════════════════════════════════════════
//  UPDATE TP for existing position via MQL5 trade modify
//════════════════════════════════════════════════════════════════════

bool EE_ModifyTP(ulong ticket, double newTP) {
   if(!PositionSelectByTicket(ticket)) return false;
   MqlTradeRequest req = {};
   MqlTradeResult  res = {};
   req.action   = TRADE_ACTION_SLTP;
   req.symbol   = _Symbol;
   req.position = ticket;
   req.sl       = PositionGetDouble(POSITION_SL);
   req.tp       = NormalizeDouble(newTP, _Digits);
   bool ok = OrderSend(req, res);
   if(!ok || res.retcode != TRADE_RETCODE_DONE) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [EE] ModifyTP failed for #%llu | retcode: %d", ticket, res.retcode));
      return false;
   }
   Log_Add(LOG_INFO, StringFormat(
      "📝 [EE] TP modified | #%llu | New TP: %.5f", ticket, newTP));
   return true;
}

//════════════════════════════════════════════════════════════════════
//  EXECUTE SIGNAL — EVENT-001 (BUY L1) or EVENT-003 (SELL L1)
//════════════════════════════════════════════════════════════════════

bool EntryEngine_ExecuteSignal(const SK_Signal &sig) {
   if(!sig.valid) return false;
   ENUM_SK_TRADE_DIR dir = sig.direction;
   int gridLevel = 1;

   // Safety gates
   if(!EE_SafetyGateCheck(dir, sig.proposedLots, gridLevel)) return false;

   // Semi-auto mode: request approval, do not execute
   if(!SignalGenerator_RequestSemiAutoApproval(sig)) return false;

   // Prevent duplicate L1 if session already active
   if(EE_CountPositions(dir) > 0) {
      Log_Add(LOG_INFO, StringFormat(
         "ℹ️ [EE] %s L1 skipped — session already has %d positions",
         SK_DirStr(dir), EE_CountPositions(dir)));
      return false;
   }

   ulong ticket = 0;
   if(!EE_PlaceMarketOrder(dir, sig.proposedLots, sig.proposedTP,
                            gridLevel, "", ticket)) return false;

   EE_RegisterPosition(ticket, dir, gridLevel, sig.proposedEntry,
                        sig.proposedTP, sig.proposedLots,
                        (int)((dir == DIR_BUY) ? EV_E001_BUY_L1 : EV_E003_SELL_L1), sig);

   SK_SetState(S3_ACTIVE_TRADING);
   Log_Add(LOG_INFO, StringFormat(
      "🚀 [EE] %s | %s L1 EXECUTED | #%llu | Entry: %.5f | TP: %.5f | Lots: %.2f | Conf: %.0f%%",
      (dir == DIR_BUY) ? "EVENT-001" : "EVENT-003",
      SK_DirStr(dir), ticket, sig.proposedEntry,
      sig.proposedTP, sig.proposedLots, sig.confidence.totalScore));

   return true;
}

//════════════════════════════════════════════════════════════════════
//  CLOSE POSITION — used by TP engine, breakeven, hedge etc.
//════════════════════════════════════════════════════════════════════

bool EntryEngine_ClosePosition(ulong ticket, string reason) {
   if(!PositionSelectByTicket(ticket)) {
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [EE] ClosePosition: ticket #%llu not found", ticket));
      return false;
   }
   MqlTradeRequest req = {};
   MqlTradeResult  res = {};
   req.action    = TRADE_ACTION_DEAL;
   req.symbol    = _Symbol;
   req.position  = ticket;
   req.volume    = PositionGetDouble(POSITION_VOLUME);
   req.type      = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
                   ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
   req.price     = (req.type == ORDER_TYPE_SELL)
                   ? SymbolInfoDouble(_Symbol, SYMBOL_BID)
                   : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   req.deviation = MaxSlippage;
   req.magic     = MagicNumber;
   req.comment   = "CLOSE_" + reason;

   for(int attempt = 1; attempt <= EE_MAX_RETRY; attempt++) {
      req.price = (req.type == ORDER_TYPE_SELL)
                  ? SymbolInfoDouble(_Symbol, SYMBOL_BID)
                  : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      bool sent = OrderSend(req, res);
      if(sent && res.retcode == TRADE_RETCODE_DONE) {
         double profit = PositionGetDouble(POSITION_PROFIT);
         Log_Add(LOG_INFO, StringFormat(
            "💰 [EE] Position closed | #%llu | Reason: %s | P&L: $%.2f",
            ticket, reason, profit));
         // Remove from g_Positions[]
         for(int i = 0; i < g_PositionCount; i++) {
            if(g_Positions[i].ticket == ticket) {
               double gross = profit;
               double comm  = BrokerCommission * req.volume;
               double net   = gross - comm;
               g_DailyClosedPnL += net;
               int _hi = g_HistoryCount % SK_MAX_HISTORY; // static array — no alias with &
               g_History[_hi].ticket           = ticket;
               g_History[_hi].direction        = (int)g_Positions[i].direction;
               g_History[_hi].openPrice        = g_Positions[i].entryPrice;
               g_History[_hi].closePrice       = req.price;
               g_History[_hi].lots             = req.volume;
               g_History[_hi].grossPnL         = gross;
               g_History[_hi].commission       = comm;
               g_History[_hi].netPnL           = net;
               g_History[_hi].pips             = (g_PipSize > 0)
                  ? MathAbs(req.price - g_Positions[i].entryPrice) / g_PipSize : 0;
               g_History[_hi].openTime         = g_Positions[i].openTime;
               g_History[_hi].closeTime        = TimeCurrent();
               g_History[_hi].gridLevel        = g_Positions[i].gridLevel;
               g_History[_hi].closeReason      = reason;
               if(g_HistoryCount < SK_MAX_HISTORY) g_HistoryCount++;
               // Shift array
               for(int j = i; j < g_PositionCount - 1; j++)
                  g_Positions[j] = g_Positions[j + 1];
               g_PositionCount--;
               // Track win/loss streak
               if(net >= 0) {
                  g_ConsecWins++;
                  g_ConsecLosses = 0;
                  g_TodayTPHits++;
               } else {
                  g_ConsecLosses++;
                  g_ConsecWins = 0;
                  g_TodaySLHits++;
                  // Loss-streak pause: ≥5 consecutive losses
                  if(EnableLossStreakProtect && g_ConsecLosses >= 5) {
                     g_LossStreakPaused = true;
                     g_LossStreakPauseUntil = TimeCurrent() + 3600; // 1h pause
                     Log_Add(LOG_WARNING,
                        "⏸️ [EE] Loss streak of 5 — trading paused 1 hour");
                  }
               }
               break;
            }
         }
         return true;
      }
      Log_Add(LOG_WARNING, StringFormat(
         "⚠️ [EE] ClosePosition attempt %d failed | retcode: %d", attempt, res.retcode));
      if(attempt < EE_MAX_RETRY) Sleep(EE_RETRY_DELAY_MS);
   }
   Log_Add(LOG_ERROR, StringFormat(
      "❌ [EE] ClosePosition FAILED #%llu after %d attempts", ticket, EE_MAX_RETRY));
   return false;
}

//════════════════════════════════════════════════════════════════════
//  CLOSE ALL POSITIONS (emergency, daily limit, hedge, etc.)
//════════════════════════════════════════════════════════════════════

void EntryEngine_CloseAll(string reason) {
   Log_Add(LOG_WARNING, StringFormat("🔴 [EE] CLOSE ALL triggered | Reason: %s", reason));
   EE_SyncPositions();
   for(int i = g_PositionCount - 1; i >= 0; i--) {
      if(g_Positions[i].ticket != 0)
         EntryEngine_ClosePosition(g_Positions[i].ticket, reason);
   }
}

//════════════════════════════════════════════════════════════════════
//  LOSS-STREAK PAUSE EXPIRY CHECK (call on every tick)
//════════════════════════════════════════════════════════════════════

void EntryEngine_CheckStreakPause() {
   if(g_LossStreakPaused && TimeCurrent() >= g_LossStreakPauseUntil) {
      g_LossStreakPaused  = false;
      g_ConsecLosses      = 0;
      Log_Add(LOG_INFO, "▶️ [EE] Loss streak pause expired — trading resumed");
   }
}

//════════════════════════════════════════════════════════════════════
//  DAILY RESET (call at DayResetHour each day)
//════════════════════════════════════════════════════════════════════

void EntryEngine_DailyReset() {
   g_DailyClosedPnL   = 0.0;
   g_DailyLimitHit    = false;
   g_TotalTodayTrades = 0;
   g_TodayTPHits      = 0;
   g_TodaySLHits      = 0;
   g_DailyOpenBalance = AccountInfoDouble(ACCOUNT_BALANCE);
   g_EE_TodayTrades   = 0;
   Log_Add(LOG_INFO, StringFormat(
      "🌅 [EE] Daily reset | Balance: $%.2f | %s",
      g_DailyOpenBalance, TimeToString(TimeCurrent(), TIME_DATE)));
}

//════════════════════════════════════════════════════════════════════
//  PEAK EQUITY TRACKER (for drawdown calculation)
//════════════════════════════════════════════════════════════════════

void EntryEngine_UpdateEquityTracker() {
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(equity > g_PeakEquity) g_PeakEquity = equity;
   if(g_PeakEquity > 0) {
      g_MaxDrawdownPct = MathMax(g_MaxDrawdownPct,
         ((g_PeakEquity - equity) / g_PeakEquity) * 100.0);
   }
}

//════════════════════════════════════════════════════════════════════
//  INITIALISE MODULE
//════════════════════════════════════════════════════════════════════

void EntryEngine_Init() {
   g_DailyOpenBalance = AccountInfoDouble(ACCOUNT_BALANCE);
   g_PeakEquity       = AccountInfoDouble(ACCOUNT_EQUITY);
   g_EE_LastOrderTime = 0;
   g_EE_TodayTrades   = 0;

   // Validate symbol pip size (AUTH-10)
   // Formula: 5-digit or 3-digit brokers → 1 pip = 10 points; else 1 pip = 1 point.
   // BTC/ETH/indices: _Digits=2 → g_PipSize=_Point (smallest tick = 1 pip)
   g_PipSize     = (_Digits == 5 || _Digits == 3) ? _Point * 10.0 : _Point;
   g_TickValue   = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   g_ContractSize= SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);

   // ── ATR-PROPORTIONAL DISTANCE AUTO-SCALE (AUTH-10 universality) ──────
   // For high-price instruments (BTCUSD, ETHUSD, indices) user-input pip
   // values (BounceDistance=30, GridSpacing=10, TakeProfit=10) may be far
   // too small — e.g. 30 pips × $0.01/pip = $0.30 on BTCUSD.
   // Correction: if effective distance params are below 10% of the current
   // H1 ATR(14) expressed in pips, auto-raise them to 30% / 50% / 50% of
   // ATR respectively.  User-set values are NEVER reduced, only raised.
   // This ensures the EA is trade-ready on any instrument from first bar.
   {
      double initATR = 0.0;
      int _atrH = iATR(_Symbol, PERIOD_H1, 14);
      if(_atrH != INVALID_HANDLE) {
         double _atrBuf[1];
         if(CopyBuffer(_atrH, 0, 0, 1, _atrBuf) > 0) initATR = _atrBuf[0];
         IndicatorRelease(_atrH);
      }
      double atrPips = (g_PipSize > 0 && initATR > 0) ? initATR / g_PipSize : 0.0;

      if(atrPips > 0) {
         // BounceDistance: minimum = 30% of ATR in pips
         double minBounce = MathMax(5.0, atrPips * 0.30);
         if((double)g_P_BounceDistance < minBounce) {
            int newBounce = (int)MathRound(minBounce);
            Log_Add(LOG_WARNING, StringFormat(
               "⚙️ [EE] AUTO-SCALE BounceDistance: %d→%d pips (ATR=%.1f pips, 30%% floor) | %s",
               g_P_BounceDistance, newBounce, atrPips, _Symbol));
            g_P_BounceDistance = newBounce;
         }
         // GridSpacing: minimum = 50% of ATR in pips
         double minGrid = MathMax(5.0, atrPips * 0.50);
         if((double)g_P_GridSpacing < minGrid) {
            int newGrid = (int)MathRound(minGrid);
            Log_Add(LOG_WARNING, StringFormat(
               "⚙️ [EE] AUTO-SCALE GridSpacing: %d→%d pips (ATR=%.1f pips, 50%% floor) | %s",
               g_P_GridSpacing, newGrid, atrPips, _Symbol));
            g_P_GridSpacing = newGrid;
         }
         // TakeProfit: minimum = 50% of ATR in pips
         double minTP = MathMax(5.0, atrPips * 0.50);
         if((double)g_P_TakeProfit < minTP) {
            int newTP = (int)MathRound(minTP);
            Log_Add(LOG_WARNING, StringFormat(
               "⚙️ [EE] AUTO-SCALE TakeProfit: %d→%d pips (ATR=%.1f pips, 50%% floor) | %s",
               g_P_TakeProfit, newTP, atrPips, _Symbol));
            g_P_TakeProfit = newTP;
         }
         if(atrPips > 100.0) {
            Log_Add(LOG_INFO, StringFormat(
               "⚙️ [EE] HIGH-PRICE instrument detected | ATR=%.1f pips (%.5f price units)"
               " | BounceD=%d | GridSpacing=%d | TP=%d",
               atrPips, initATR, g_P_BounceDistance, g_P_GridSpacing, g_P_TakeProfit));
         }
      }
   }

   // ── MaxSpread AUTO-SCALE ──────────────────────────────────────────
   // SpreadCategory=CUSTOM sets g_P_MaxSpread from the MaxSpread input.
   // If the current observed spread already exceeds g_P_MaxSpread, the
   // spread gate in SignalGenerator will block EVERY tick (common on
   // crypto/exotic instruments with wide pip-denominated spreads, e.g.
   // BTCUSD spread = $82 = 8234 pips at 0.01 pip value).
   // RULE: auto-raise g_P_MaxSpread to 2× observed spread if needed.
   //       Auto-lower g_P_MaxSpread for standard forex pairs if current
   //       value is comically high (> 200 pips on EURUSD-class pairs).
   //       Never go below 2 pips minimum.
   {
      double obsSpreadPips = 0.0;
      if(g_PipSize > 0)
         obsSpreadPips = ((double)(int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) * _Point)
                         / g_PipSize;

      if(obsSpreadPips > 0.0) {
         // Raise if too tight (current spread > configured max)
         if((double)g_P_MaxSpread < obsSpreadPips) {
            int newMax = (int)MathCeil(obsSpreadPips * 2.0);  // 2× buffer
            Log_Add(LOG_WARNING, StringFormat(
               "⚙️ [EE] AUTO-SCALE MaxSpread ↑: %d→%d pips (observed %.1f pips × 2) | %s",
               g_P_MaxSpread, newMax, obsSpreadPips, _Symbol));
            g_P_MaxSpread = newMax;
         }
         // Lower if absurdly wide for a low-spread pair (> 200 pips on
         // instrument with spread < 5 pips) — i.e. user left default
         // 10000 on EURUSD which would allow 100-pip spread attacks.
         // Heuristic: cap at max(observed × 5, 20) for non-crypto forex.
         else if(!g_IsCrypto && (double)g_P_MaxSpread > 200.0
                 && obsSpreadPips <= 20.0) {
            int newMax = (int)MathCeil(MathMax(obsSpreadPips * 5.0, 20.0));
            Log_Add(LOG_WARNING, StringFormat(
               "⚙️ [EE] AUTO-SCALE MaxSpread ↓: %d→%d pips (forex: 5× observed %.1f pips) | %s",
               g_P_MaxSpread, newMax, obsSpreadPips, _Symbol));
            g_P_MaxSpread = newMax;
         }
      }
   }

   // ── TOGGLE STATE INIT (from input parameters) ─────────────────────
   // Runtime toggles shadow their matching input parameters so that
   // Dashboard button clicks and Telegram /toggle_* commands can change
   // behaviour without EA restart.  InitEffective already ran, so we
   // read from the inputs (raw) rather than g_P_* cache here.
   g_Toggle_Grid         = true;                    // Toggle 1: Grid always on at start
   g_Toggle_AutoDetect   = EnableAutoMode;          // Toggle 2: from B2 input
   g_Toggle_Hedge        = EnableHedge;             // Toggle 3: from B8 input
   g_Toggle_Breakeven    = EnableBreakeven;         // Toggle 4: from B8 input
   g_Toggle_Telegram     = EnableTelegram;          // Toggle 5: from B5 input
   g_Toggle_Voice        = EnableVoiceAlerts;       // Toggle 6: from B5 input
   g_Toggle_VolumeFilter = EnableVolumeConfirmCheck; // Toggle 7: from B2 input
   g_Toggle_TrendFilter  = EnableTrendBooster;      // Toggle 8: trend boost proxy
   g_Toggle_DynamicTP    = false;                   // Toggle 9: no input param yet
   g_Toggle_NoLoss       = EnableNoLossAutoBooking; // Toggle 10: from B8 input
   g_Toggle_FCPrev       = true;                    // Toggle 11: FC system always on
   g_Toggle_Adaptive     = EnableAdaptiveLearning;  // Toggle 12: from B7 input
   Log_Add(LOG_INFO, StringFormat(
      "🔘 [EE] Toggles initialised | Grid:%s AutoDetect:%s Hedge:%s Breakeven:%s"
      " | Telegram:%s NoLoss:%s FCPrev:%s Adaptive:%s",
      g_Toggle_Grid?"ON":"OFF",      g_Toggle_AutoDetect?"ON":"OFF",
      g_Toggle_Hedge?"ON":"OFF",     g_Toggle_Breakeven?"ON":"OFF",
      g_Toggle_Telegram?"ON":"OFF",  g_Toggle_NoLoss?"ON":"OFF",
      g_Toggle_FCPrev?"ON":"OFF",    g_Toggle_Adaptive?"ON":"OFF"));

   EE_SyncPositions();
   Log_Add(LOG_INFO, StringFormat(
      "🚀 [EE] EntryEngine initialised | Symbol: %s | PipSize: %.5f | TickValue: %.5f"
      " | Digits: %d | BounceD: %d | GridSpacing: %d | TP: %d pips | MaxSpread: %d pips",
      _Symbol, g_PipSize, g_TickValue, _Digits,
      g_P_BounceDistance, g_P_GridSpacing, g_P_TakeProfit, g_P_MaxSpread));
}

#endif // SK_STOP_BOT_ENTRYENGINE_MQH
