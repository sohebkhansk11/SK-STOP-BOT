//+------------------------------------------------------------------+
//|  SK_STOP_BOT_SafetySystems.mqh                                   |
//|  🔐 Layer 5 — Safety Systems: NoLoss + FC-Prev + CB + Semi-Auto  |
//|  Sprint 6 | Build 20260505                                       |
//|                                                                  |
//|  A3-031 / EVENT-016: No-Loss Auto-Booking (5-state machine)     |
//|  A3-032 / EVENT-017: Force-Close Prevention (4-tier, 30s timer) |
//|  EVENT-026: Circuit Breaker (5 triggers, KEEP_OPEN default)     |
//|  EVENT-027: Semi-Auto Confirmation (4 branches + timeout)       |
//|                                                                  |
//|  AUTH-01: MQL5 only | AUTH-10: g_PipSize for pip calcs         |
//+------------------------------------------------------------------+
#ifndef SK_STOP_BOT_SAFETYSYSTEMS_MQH
#define SK_STOP_BOT_SAFETYSYSTEMS_MQH

#include "SK_STOP_BOT_Core.mqh"
#include "SK_STOP_BOT_Parameters.mqh"
#include "SK_STOP_BOT_ExitEngine.mqh"
#include "SK_STOP_BOT_HedgeManager.mqh"

//════════════════════════════════════════════════════════════════════
//  CONSTANTS
//════════════════════════════════════════════════════════════════════
#define SS_FC_FORCE_DELAY_SEC    30    // Seconds between FC_FORCE detection and force-close
#define SS_NOLOSS_LOCK_PCT       0.50  // Fire NL booking when PnL drops to 50% of peak
#ifndef SS_SEMI_AUTO_EXPIRY_SEC
#define SS_SEMI_AUTO_EXPIRY_SEC  300   // Semi-Auto suggestion expires after 300s (5 min — Document 6)
#endif
#define SS_CB_MARGIN_COLLAPSE    50.0  // Circuit breaker: margin < 50% (extreme)
#define SS_CB_FILE               "SK_STOP_BOT\\circuit_breaker.json"
#define SS_CB_CODE_LEN           32    // Resume code: 32-char alphanumeric (no 0/O/1/I — spec Document 6)
#define SS_DERISK_MARGIN_LEVEL  200.0  // FC_DERISK triggers below 200%

//════════════════════════════════════════════════════════════════════
//  MODULE STATE
//════════════════════════════════════════════════════════════════════

// No-Loss Auto-Booking state
double   g_SS_NL_PeakFloating   = 0;
double   g_SS_NL_ArmThreshold   = 0;
datetime g_SS_NL_LastAction     = 0;

// FC-Prevention 30-second force timer
datetime g_SS_FC_ForceFirstTime = 0;
bool     g_SS_FC_ForceTimerActive = false;

// Circuit Breaker
bool     g_SS_CB_Active         = false;
bool     g_SS_CB_KeepOpen       = true;   // Default: keep positions open on CB
string   g_SS_CB_TriggerReason  = "";
string   g_SS_CB_ResumeCode     = "";
datetime g_SS_CB_ActivationTime = 0;
int      g_SS_CB_TripsToday     = 0;   // Incremented each time CB activates this session

// Semi-Auto
bool     g_SS_SA_Pending        = false;

//════════════════════════════════════════════════════════════════════
//  SHARED HELPER — modify SL on a position by ticket
//════════════════════════════════════════════════════════════════════

bool SS_ModifySL(ulong ticket, double newSL) {
   if(!PositionSelectByTicket(ticket)) return false;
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
         "⚠️ [SS] ModifySL #%llu → %.5f | retcode: %d",
         ticket, newSL, res.retcode));
      return false;
   }
   return true;
}

// Move SL to entry+buffer for all positions in one direction (no-loss protection)
void SS_LockBreakevenOnAll(ENUM_SK_TRADE_DIR dir, int bufferPips) {
   double pip = g_PipSize;
   for(int i = 0; i < g_PositionCount; i++) {
      if((ENUM_SK_TRADE_DIR)g_Positions[i].direction != dir) continue;
      if(g_Positions[i].breakevenActive) continue; // Already locked
      double entry = g_Positions[i].entryPrice;
      double newSL = (dir == DIR_BUY)
         ? NormalizeDouble(entry + (double)bufferPips * pip, _Digits)
         : NormalizeDouble(entry - (double)bufferPips * pip, _Digits);
      if(SS_ModifySL(g_Positions[i].ticket, newSL)) {
         g_Positions[i].breakevenActive = true;
         g_Positions[i].stopLoss        = newSL;
         Log_Add(LOG_INFO, StringFormat(
            "🔒 [SS] BE-lock on #%llu | %s L%d | SL: %.5f",
            g_Positions[i].ticket,
            SK_DirStr(dir), g_Positions[i].gridLevel, newSL));
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  A3-031 / EVENT-016 — NO-LOSS AUTO-BOOKING
//
//  State machine (ENUM_SK_NO_LOSS_STATE defined in Core.mqh):
//    NL_MONITORING → NL_TRIGGERED → NL_PARTIAL_CLOSE → NL_LOCKED → NL_RESET
//
//  Algorithm:
//    1. NL_MONITORING: watch total floating PnL for BOTH directions
//    2. NL_TRIGGERED: PnL > NoLossTriggerUSD — record peak, arm system
//    3. NL_PARTIAL_CLOSE: PnL drops to peak × SS_NOLOSS_LOCK_PCT
//       → close worst position → lock BE on all runners → NL_LOCKED
//    4. NL_LOCKED: runners protected, monitor for further moves
//       → if PnL recovers above threshold again → back to NL_TRIGGERED
//       → if all positions closed → NL_RESET
//    5. NL_RESET: back to NL_MONITORING (session cleanup)
//════════════════════════════════════════════════════════════════════

void SS_NoLoss_OnTick() {
   if(!g_Toggle_NoLoss) return;  // g_Toggle_NoLoss = runtime ON/OFF (input: EnableNoLossAutoBooking)
   if(g_PositionCount == 0) {
      if(g_NLState != NL_MONITORING) {
         g_NLState          = NL_MONITORING;
         g_SS_NL_PeakFloating = 0;
         g_SS_NL_ArmThreshold = 0;
      }
      return;
   }

   // Total floating PnL across all managed positions (BUY + SELL)
   double totalPnL = ExitEngine_TotalFloatingPnL();

   switch(g_NLState) {
      case NL_MONITORING: {
         if(totalPnL >= NoLossTriggerUSD) {
            g_NLState            = NL_TRIGGERED;
            g_SS_NL_PeakFloating = totalPnL;
            g_SS_NL_ArmThreshold = NoLossTriggerUSD;
            Log_Add(LOG_INFO, StringFormat(
               "🔔 [SS] EVENT-016 NL ARMED | PnL: $%.2f ≥ threshold $%.2f",
               totalPnL, NoLossTriggerUSD));
         }
         break;
      }

      case NL_TRIGGERED: {
         // Track peak (keep rising to max observed)
         if(totalPnL > g_SS_NL_PeakFloating)
            g_SS_NL_PeakFloating = totalPnL;

         // Check if PnL has fallen to the lock level
         double lockThreshold = g_SS_NL_PeakFloating * SS_NOLOSS_LOCK_PCT;
         if(totalPnL <= lockThreshold && g_SS_NL_PeakFloating > 0) {
            g_NLState = NL_PARTIAL_CLOSE;
            Log_Add(LOG_INFO, StringFormat(
               "📉 [SS] EVENT-016 NL REVERSAL | Peak: $%.2f | Now: $%.2f (%.0f%% lock)",
               g_SS_NL_PeakFloating, totalPnL, SS_NOLOSS_LOCK_PCT * 100.0));
         }
         break;
      }

      case NL_PARTIAL_CLOSE: {
         // Close the worst-floating position on the most-exposed direction
         // Determine which direction has more gross floating loss
         double buyPnL  = ExitEngine_FloatingPnL(DIR_BUY);
         double sellPnL = ExitEngine_FloatingPnL(DIR_SELL);
         ENUM_SK_TRADE_DIR worstDir = (buyPnL < sellPnL) ? DIR_BUY : DIR_SELL;

         ulong closed = ExitEngine_CloseWorstPosition(worstDir, "NL_BOOKING");
         if(closed > 0) {
            g_SS_NL_LastAction = TimeCurrent();
            Log_Add(LOG_INFO, StringFormat(
               "💰 [SS] EVENT-016 NL PARTIAL CLOSE | #%llu | %s direction",
               closed, SK_DirStr(worstDir)));
         }

         // Lock breakeven on all remaining positions (BreakevenBufferPips buffer)
         SS_LockBreakevenOnAll(DIR_BUY,  BreakevenBufferPips);
         SS_LockBreakevenOnAll(DIR_SELL, BreakevenBufferPips);

         g_NLState = NL_LOCKED;
         break;
      }

      case NL_LOCKED: {
         // Monitor for recovery above arm threshold → re-arm
         if(totalPnL >= g_SS_NL_ArmThreshold) {
            g_NLState            = NL_TRIGGERED;
            g_SS_NL_PeakFloating = totalPnL;
            Log_Add(LOG_INFO, StringFormat(
               "🔄 [SS] EVENT-016 NL RE-ARMED | PnL recovered to $%.2f", totalPnL));
         }
         // All positions gone → full reset
         if(g_PositionCount == 0) {
            g_NLState = NL_RESET;
         }
         break;
      }

      case NL_RESET: {
         g_NLState            = NL_MONITORING;
         g_SS_NL_PeakFloating = 0;
         g_SS_NL_ArmThreshold = 0;
         Log_Add(LOG_INFO, "♻️ [SS] EVENT-016 NL RESET → MONITORING");
         break;
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  A3-032 / EVENT-017 — FORCE-CLOSE PREVENTION (4-TIER STATE MACHINE)
//
//  Tier evaluation (EE_EvalFCTier already handles WATCH/FREEZE/DERISK/FORCE).
//  This module extends it with:
//    FC_DERISK: actively close net-losing positions one by one
//    FC_FORCE:  30-second countdown then force-close all
//
//  FREEZE is enforced by EntryEngine gate (Gate 4 in EE_SafetyGateCheck).
//════════════════════════════════════════════════════════════════════

void SS_FCPrev_OnTick() {
   EE_EvalFCTier(); // Refresh tier from live margin

   switch(g_FCTier) {
      case FC_WATCH:
         // Reset force timer if we recover
         g_SS_FC_ForceFirstTime    = 0;
         g_SS_FC_ForceTimerActive  = false;
         break;

      case FC_FREEZE:
         // New entries blocked by EntryEngine Gate 4 — nothing to close yet
         g_SS_FC_ForceTimerActive = false;
         g_SS_FC_ForceFirstTime   = 0;
         break;

      case FC_DERISK: {
         // Close worst 25% of positions per direction (min 1), then SL→entry on remaining
         // Spec: FC_DERISK = margin < 200%; action relieves margin without full force-close
         g_SS_FC_ForceTimerActive = false;
         g_SS_FC_ForceFirstTime   = 0;
         double marginLvl = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);

         for(int d = 0; d < 2; d++) {
            ENUM_SK_TRADE_DIR side = (d == 0) ? DIR_BUY : DIR_SELL;

            // Count positions on this side from the cached position array
            int snapCount = 0;
            for(int i = 0; i < g_PositionCount; i++) {
               if((ENUM_SK_TRADE_DIR)g_Positions[i].direction == side) snapCount++;
            }
            if(snapCount == 0) continue;

            // Close worst 25% (ceil, minimum 1)
            int closeCount = (int)MathMax(1.0, MathCeil((double)snapCount * 0.25));
            for(int k = 0; k < closeCount; k++) {
               ulong c = ExitEngine_CloseWorstPosition(side, "FCPREV_DERISK");
               if(c == 0) break; // No more closeable positions on this side
               Log_Add(LOG_WARNING, StringFormat(
                  "⚠️ [SS] EVENT-017 FC_DERISK | Closed %s #%llu (%d/%d) | Margin: %.0f%%",
                  SK_DirStr(side), c, k + 1, closeCount, marginLvl));
            }

            // Move SL to entry+buffer on all remaining positions for this side
            SS_LockBreakevenOnAll(side, NoLossBufferPips);
         }
         break;
      }

      case FC_FORCE: {
         // 30-second countdown before force-close ALL
         if(!g_SS_FC_ForceTimerActive) {
            g_SS_FC_ForceFirstTime   = TimeCurrent();
            g_SS_FC_ForceTimerActive = true;
            Log_Add(LOG_WARNING, StringFormat(
               "🚨 [SS] EVENT-017 FC_FORCE TIMER STARTED | 30s countdown | MarginLvl: %.0f%%",
               AccountInfoDouble(ACCOUNT_MARGIN_LEVEL)));
         }

         long elapsed = TimeCurrent() - g_SS_FC_ForceFirstTime;
         if(elapsed >= SS_FC_FORCE_DELAY_SEC) {
            Log_Add(LOG_CRITICAL, StringFormat(
               "🚨 [SS] EVENT-017 FC_FORCE EXECUTING | %ds elapsed | MarginLvl: %.0f%%",
               (int)elapsed, AccountInfoDouble(ACCOUNT_MARGIN_LEVEL)));
            ExitEngine_ForceCloseAll("FC_FORCE_A3032");
            HedgeManager_ForceCloseAll("FC_FORCE_A3032");
            PendingTrees_CancelAll("FC_FORCE_A3032");
            SK_SetState(S8_EMERGENCY);
            g_SS_FC_ForceTimerActive = false;
         } else {
            // Log countdown warning every 10 seconds
            if(elapsed % 10 == 0)
               Log_Add(LOG_WARNING, StringFormat(
                  "⏱️ [SS] FC_FORCE T-%.0fs | MarginLvl: %.0f%%",
                  (double)(SS_FC_FORCE_DELAY_SEC - elapsed),
                  AccountInfoDouble(ACCOUNT_MARGIN_LEVEL)));
         }
         break;
      }
   }
}

//════════════════════════════════════════════════════════════════════
//  EVENT-026 — CIRCUIT BREAKER EMERGENCY STOP
//
//  Five triggers:
//    CB-T1: MaxDrawdownPercent breach (g_MaxDrawdownPct)
//    CB-T2: DailyLossLimit breach (g_DailyClosedPnL)
//    CB-T3: Loss streak ≥ 5 consecutive losses (g_ConsecLosses)
//    CB-T4: Margin collapse < SS_CB_MARGIN_COLLAPSE (extreme)
//    CB-T5: Manual trigger (external command — sets g_SS_CB_Active directly)
//
//  Default behavior on trigger: KEEP_OPEN (do not force-close positions).
//  Only blocks new entries, sets S8_EMERGENCY.
//  Resume: requires correct resume code via Telegram /cb_resume <code>.
//  Persistence: writes SS_CB_FILE for restart survival.
//════════════════════════════════════════════════════════════════════

string SS_CB_GenerateCode() {
   static string charset = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
   MathSrand((int)TimeCurrent());
   string code = "";
   for(int i = 0; i < SS_CB_CODE_LEN; i++) {
      int idx = MathRand() % StringLen(charset);
      code += StringSubstr(charset, idx, 1);
   }
   return code;
}

void SS_CB_WritePersistence() {
   string path = SS_CB_FILE;
   int fh = FileOpen(path, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) {
      Log_Add(LOG_WARNING, "⚠️ [SS] Cannot write circuit_breaker.json");
      return;
   }
   string ts = TimeToString(g_SS_CB_ActivationTime, TIME_DATE | TIME_SECONDS);
   FileWriteString(fh, StringFormat(
      "{\n  \"activated\": true,\n  \"activationTime\": \"%s\","
      "\n  \"triggerReason\": \"%s\",\n  \"resumeCode\": \"%s\","
      "\n  \"keepOpen\": %s\n}\n",
      ts, g_SS_CB_TriggerReason, g_SS_CB_ResumeCode,
      g_SS_CB_KeepOpen ? "true" : "false"));
   FileClose(fh);
}

void SS_CB_ClearPersistence() {
   FileDelete(SS_CB_FILE);
}

// Check if circuit breaker file exists from a previous session
bool SS_CB_LoadPersistence() {
   int fh = FileOpen(SS_CB_FILE, FILE_READ | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE) return false;
   // Read and parse (simple line-by-line key extraction)
   while(!FileIsEnding(fh)) {
      string line = FileReadString(fh); StringTrimRight(line); StringTrimLeft(line);
      if(StringFind(line, "\"resumeCode\"") >= 0) {
         int start = StringFind(line, ": \"") + 3;
         int end   = StringFind(line, "\"", start);
         if(end > start) g_SS_CB_ResumeCode = StringSubstr(line, start, end - start);
      }
      if(StringFind(line, "\"triggerReason\"") >= 0) {
         int start = StringFind(line, ": \"") + 3;
         int end   = StringFind(line, "\"", start);
         if(end > start) g_SS_CB_TriggerReason = StringSubstr(line, start, end - start);
      }
   }
   FileClose(fh);
   return true;
}

void SS_CB_Activate(string reason) {
   if(g_SS_CB_Active) return; // Already active

   g_SS_CB_Active         = true;
   g_SS_CB_TriggerReason  = reason;
   g_SS_CB_ActivationTime = TimeCurrent();
   g_SS_CB_ResumeCode     = SS_CB_GenerateCode();
   g_SS_CB_TripsToday++;
   g_EmergencyMode        = true;

   SK_SetState(S8_EMERGENCY);
   PendingTrees_CancelAll("CIRCUIT_BREAKER");

   if(!g_SS_CB_KeepOpen) {
      ExitEngine_ForceCloseAll("CB_" + reason);
      HedgeManager_ForceCloseAll("CB_" + reason);
   }

   SS_CB_WritePersistence();

   Log_Add(LOG_CRITICAL, StringFormat(
      "🚨 [SS] EVENT-026 CIRCUIT BREAKER | Trigger: %s | KeepOpen: %s"
      " | Resume code: %s | Time: %s",
      reason,
      g_SS_CB_KeepOpen ? "YES (positions kept)" : "NO (force-close)",
      g_SS_CB_ResumeCode,
      TimeToString(g_SS_CB_ActivationTime, TIME_DATE | TIME_SECONDS)));
}

// External API: resume trading after circuit breaker (validates code)
bool SS_CB_Resume(string submittedCode) {
   if(!g_SS_CB_Active) return true; // Not active
   if(submittedCode != g_SS_CB_ResumeCode) {
      Log_Add(LOG_WARNING, StringFormat(
         "🚫 [SS] CB Resume rejected | Wrong code: %s | Expected: %s",
         submittedCode, g_SS_CB_ResumeCode));
      return false;
   }
   g_SS_CB_Active    = false;
   g_EmergencyMode   = false;
   g_SS_CB_ResumeCode = "";
   SS_CB_ClearPersistence();
   SK_SetState(S1_IDLE);
   Log_Add(LOG_INFO, StringFormat(
      "✅ [SS] EVENT-026 CIRCUIT BREAKER RESUMED | Duration: %ds | Trigger was: %s",
      (int)(TimeCurrent() - g_SS_CB_ActivationTime), g_SS_CB_TriggerReason));
   return true;
}

// Five-trigger evaluation — call every tick
void SS_CB_OnTick() {
   if(g_SS_CB_Active) return; // Already activated

   // CB-T1: Drawdown breach
   if(MaxDrawdownPercent > 0 && g_MaxDrawdownPct >= MaxDrawdownPercent) {
      SS_CB_Activate(StringFormat(
         "CB-T1_DRAWDOWN_%.1f_PCT_LIMIT_%.1f",
         g_MaxDrawdownPct, MaxDrawdownPercent));
      return;
   }

   // CB-T2: Daily loss limit breach
   if(g_P_DailyLossLimit > 0 && g_DailyClosedPnL <= -g_P_DailyLossLimit) {
      SS_CB_Activate(StringFormat(
         "CB-T2_DAILY_LOSS_$%.2f_LIMIT_$%.2f",
         g_DailyClosedPnL, g_P_DailyLossLimit));
      return;
   }
   if(DailyLossLimitPct > 0) {
      double bal = AccountInfoDouble(ACCOUNT_BALANCE);
      if(bal > 0 && (g_DailyClosedPnL / bal) * 100.0 <= -DailyLossLimitPct) {
         SS_CB_Activate(StringFormat(
            "CB-T2_DAILY_LOSS_PCT_%.2f_LIMIT_%.1f",
            (g_DailyClosedPnL / bal) * 100.0, DailyLossLimitPct));
         return;
      }
   }

   // CB-T3: Loss streak
   if(EnableLossStreakProtect && g_ConsecLosses >= 10) {
      // Note: 5-loss streak triggers pause in EntryEngine; 10 triggers CB
      SS_CB_Activate(StringFormat(
         "CB-T3_LOSS_STREAK_%d_CONSECUTIVE", g_ConsecLosses));
      return;
   }

   // CB-T4: Margin collapse (extreme — below SS_CB_MARGIN_COLLAPSE)
   double marginLvl = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);
   if(AccountInfoDouble(ACCOUNT_MARGIN) > 0 &&
      marginLvl > 0 && marginLvl < SS_CB_MARGIN_COLLAPSE) {
      SS_CB_Activate(StringFormat(
         "CB-T4_MARGIN_COLLAPSE_%.0f_PCT", marginLvl));
      return;
   }

   // CB-T5: Manual trigger (g_EmergencyMode set externally via Telegram)
   // Handled via SS_CB_TriggerManual() external API below
}

// CB-T5: manual trigger from Telegram command
void SS_CB_TriggerManual(string callerNote) {
   SS_CB_Activate("CB-T5_MANUAL_" + callerNote);
}

//════════════════════════════════════════════════════════════════════
//  EVENT-027 — SEMI-AUTO CONFIRMATION
//
//  When SemiAutoMode=true, incoming signals are stored as suggestions
//  in g_SemiAutoSug instead of being executed immediately.
//  The trader approves/rejects/skips via Telegram commands.
//
//  Branches:
//    APPROVE  (SA_APPROVED)  → execute the stored signal
//    REJECT   (SA_REJECTED)  → discard signal, back to monitoring
//    SKIP     (SA_PENDING→)  → clear current suggestion (arm for next)
//    TIMEOUT  (SA_EXPIRED)   → suggestion expired, log and discard
//
//  Suggestion lifetime: SS_SEMI_AUTO_EXPIRY_SEC seconds from generatedAt.
//════════════════════════════════════════════════════════════════════

// Store a new suggestion (called by SignalGenerator / EntryEngine)
bool SS_SemiAuto_StoreSuggestion(const SK_Signal &sig) {
   if(!SemiAutoMode) return true; // Pass-through when not in semi-auto

   if(g_SemiAutoSug.status == SA_PENDING) {
      // Slot occupied — skip this new signal
      Log_Add(LOG_INFO, "⏸️ [SS] EVENT-027 Semi-Auto slot occupied — new signal skipped");
      return false;
   }

   // GAP-07: SA_ID canonical format "SA-{YYYYMMDD}-{HHMMSS}-{SYMBOL}-{DIR}"
   MqlDateTime _dt;
   TimeToStruct(TimeGMT(), _dt);
   string sugId = StringFormat("SA-%04d%02d%02d-%02d%02d%02d-%s-%s",
      _dt.year, _dt.mon, _dt.day, _dt.hour, _dt.min, _dt.sec,
      _Symbol, SK_DirStr(sig.direction));

   g_SemiAutoSug.suggestionId    = sugId;
   g_SemiAutoSug.direction       = sig.direction;
   g_SemiAutoSug.proposedEntry   = sig.proposedEntry;
   g_SemiAutoSug.proposedTP      = sig.proposedTP;
   g_SemiAutoSug.proposedLots    = sig.proposedLots;
   g_SemiAutoSug.confidenceScore = (int)sig.confidence.totalScore;
   // sig.level is SK_SRLevel (nested struct) — extract its price for the flat double field
   g_SemiAutoSug.srLevel         = sig.level.price;
   // sig.patternConfirmed is bool; use triggerReason as the human-readable pattern label
   // when confirmed, otherwise report "None" so the SA panel stays informative
   g_SemiAutoSug.patternDetected = sig.patternConfirmed ? sig.triggerReason : "None";
   g_SemiAutoSug.generatedAt     = TimeCurrent();
   g_SemiAutoSug.expiresAt       = TimeCurrent() + SS_SEMI_AUTO_EXPIRY_SEC;
   g_SemiAutoSug.status          = SA_PENDING;
   g_SS_SA_Pending               = true;

   // GAP-07: Send T27 Telegram notification with inline keyboard
   // TG_SendT27_SemiAuto() defined in Telegram.mqh (forward-resolved by MQL5 compiler)
   TG_SendT27_SemiAuto(sugId, sig.direction,
                        sig.proposedEntry, sig.proposedTP,
                        sig.proposedLots, (int)sig.confidence.totalScore,
                        g_SemiAutoSug.patternDetected, SS_SEMI_AUTO_EXPIRY_SEC);

   Log_Add(LOG_INFO, StringFormat(
      "📋 [SS] EVENT-027 SUGGESTION | ID: %s | %s @ %.5f | TP: %.5f"
      " | Lots: %.2f | Conf: %d%% | Expires: %s",
      sugId, SK_DirStr(sig.direction),
      sig.proposedEntry, sig.proposedTP,
      sig.proposedLots, (int)sig.confidence.totalScore,
      TimeToString(g_SemiAutoSug.expiresAt, TIME_SECONDS)));
   return false; // Signal is NOT executed immediately
}

// Approve the current suggestion — execute the stored signal
// Returns true if signal was valid and execution attempted
bool SS_SemiAuto_Approve() {
   if(g_SemiAutoSug.status != SA_PENDING) {
      Log_Add(LOG_WARNING, "⚠️ [SS] Semi-Auto APPROVE: no pending suggestion");
      return false;
   }
   if(TimeCurrent() > g_SemiAutoSug.expiresAt) {
      g_SemiAutoSug.status = SA_EXPIRED;
      g_SS_SA_Pending      = false;
      Log_Add(LOG_WARNING, "⚠️ [SS] Semi-Auto APPROVE: suggestion already expired");
      return false;
   }

   g_SemiAutoSug.status = SA_APPROVED;

   // Reconstruct signal from stored suggestion for EntryEngine
   SK_Signal execSig;
   ZeroMemory(execSig);
   execSig.valid          = true;
   execSig.direction      = g_SemiAutoSug.direction;
   execSig.proposedEntry  = g_SemiAutoSug.proposedEntry;
   execSig.proposedTP     = g_SemiAutoSug.proposedTP;
   execSig.proposedLots   = g_SemiAutoSug.proposedLots;
   execSig.triggerReason  = "SEMI_AUTO_" + g_SemiAutoSug.suggestionId;
   execSig.patternConfirmed = (StringLen(g_SemiAutoSug.patternDetected) > 0);
   execSig.confidence.totalScore = (double)g_SemiAutoSug.confidenceScore;

   Log_Add(LOG_INFO, StringFormat(
      "✅ [SS] EVENT-027 APPROVED | ID: %s | Executing %s signal",
      g_SemiAutoSug.suggestionId, SK_DirStr(execSig.direction)));

   bool result = EntryEngine_ExecuteSignal(execSig);
   g_SemiAutoSug.status = result ? SA_EXECUTED : SA_FAILED;
   g_SS_SA_Pending      = false;
   return result;
}

// Reject the current suggestion — discard, back to monitoring
void SS_SemiAuto_Reject() {
   if(g_SemiAutoSug.status != SA_PENDING) return;
   Log_Add(LOG_INFO, StringFormat(
      "❌ [SS] EVENT-027 REJECTED | ID: %s | %s signal discarded",
      g_SemiAutoSug.suggestionId, SK_DirStr(g_SemiAutoSug.direction)));
   g_SemiAutoSug.status = SA_REJECTED;
   g_SS_SA_Pending      = false;
}

// Skip the current suggestion — clears slot, arms for next signal
void SS_SemiAuto_Skip() {
   if(g_SemiAutoSug.status != SA_PENDING) return;
   Log_Add(LOG_INFO, StringFormat(
      "⏭️ [SS] EVENT-027 SKIPPED | ID: %s | Armed for next signal",
      g_SemiAutoSug.suggestionId));
   ZeroMemory(g_SemiAutoSug);
   g_SS_SA_Pending = false;
}

// Timeout check — call every tick
void SS_SemiAuto_OnTick() {
   if(!SemiAutoMode) return;
   if(g_SemiAutoSug.status != SA_PENDING) return;
   if(TimeCurrent() < g_SemiAutoSug.expiresAt) return;

   // Suggestion expired
   Log_Add(LOG_INFO, StringFormat(
      "⏰ [SS] EVENT-027 TIMEOUT | ID: %s | %s signal expired after %ds",
      g_SemiAutoSug.suggestionId,
      SK_DirStr(g_SemiAutoSug.direction),
      SS_SEMI_AUTO_EXPIRY_SEC));
   g_SemiAutoSug.status = SA_EXPIRED;
   g_SS_SA_Pending      = false;
}

// Query: is a suggestion pending? (for Dashboard + Telegram)
bool SS_SemiAuto_IsPending()    { return g_SS_SA_Pending; }
string SS_SemiAuto_SuggestionId() { return g_SemiAutoSug.suggestionId; }

//════════════════════════════════════════════════════════════════════
//  MAIN TICK HANDLER
//  Call order each tick:
//    1. Circuit Breaker trigger evaluation (E026)
//    2. FC-Prevention tier update (E017)
//    3. No-Loss Auto-Booking (E016)
//    4. Semi-Auto timeout check (E027)
//════════════════════════════════════════════════════════════════════

void SafetySystems_OnTick() {
   // E026: Circuit Breaker must run first — can halt everything
   SS_CB_OnTick();
   if(g_SS_CB_Active) return; // All other systems suspended during CB

   // E017: FC-Prevention (manages margin tier, may close positions)
   SS_FCPrev_OnTick();

   // E016: No-Loss Auto-Booking (arms on profit, books on reversal)
   SS_NoLoss_OnTick();

   // E027: Semi-Auto timeout
   SS_SemiAuto_OnTick();
}

//════════════════════════════════════════════════════════════════════
//  QUERY FUNCTIONS — for Dashboard, Telegram, and main EA
//════════════════════════════════════════════════════════════════════

bool  SafetySystems_CBActive()        { return g_SS_CB_Active; }
string SafetySystems_CBResumeCode()   { return g_SS_CB_ResumeCode; }
string SafetySystems_CBTrigger()      { return g_SS_CB_TriggerReason; }
bool  SafetySystems_CBResume(string c){ return SS_CB_Resume(c); }
void  SafetySystems_CBManual(string r){ SS_CB_TriggerManual(r); }

ENUM_SK_NO_LOSS_STATE SafetySystems_NLState() { return g_NLState; }
double SafetySystems_NLPeak()         { return g_SS_NL_PeakFloating; }

bool  SafetySystems_FCForceTimer()    { return g_SS_FC_ForceTimerActive; }
long  SafetySystems_FCForceRemaining() {
   if(!g_SS_FC_ForceTimerActive) return SS_FC_FORCE_DELAY_SEC;
   return (long)SS_FC_FORCE_DELAY_SEC - (TimeCurrent() - g_SS_FC_ForceFirstTime);
}

// ── ZMQ / Dashboard accessor stubs ───────────────────────────────
// NL armed = peak floating has been set above zero
bool  SafetySystems_IsNLActive()                  { return g_SS_NL_PeakFloating > 0.0; }
// FC armed = force-close timer is running
bool  SafetySystems_IsFCActive()                  { return g_SS_FC_ForceTimerActive; }
// Semi-Auto: is a suggestion awaiting dashboard approval?
bool  SafetySystems_IsSemiAutoPending()           { return g_SS_SA_Pending; }
// How many times CB has tripped this session (resets on Init)
int   SafetySystems_CBTripsToday()                { return g_SS_CB_TripsToday; }
// Approve the pending semi-auto suggestion (sugId is informational)
bool  SafetySystems_ApproveSemiAuto(string sugId) { return SS_SemiAuto_Approve(); }
// Reject the pending semi-auto suggestion
void  SafetySystems_RejectSemiAuto(string sugId)  { SS_SemiAuto_Reject(); }

//════════════════════════════════════════════════════════════════════
//  INITIALISE MODULE
//════════════════════════════════════════════════════════════════════

void SafetySystems_Init() {
   g_NLState                = NL_MONITORING;
   g_SS_NL_PeakFloating     = 0;
   g_SS_NL_ArmThreshold     = 0;
   g_SS_NL_LastAction       = 0;
   g_SS_FC_ForceFirstTime   = 0;
   g_SS_FC_ForceTimerActive = false;
   g_SS_SA_Pending          = false;
   g_SS_CB_TripsToday       = 0;
   ZeroMemory(g_SemiAutoSug);

   // Check if circuit breaker was active from previous session
   if(SS_CB_LoadPersistence()) {
      g_SS_CB_Active         = true;
      g_EmergencyMode        = true;
      g_SS_CB_ActivationTime = TimeCurrent(); // Reset to now (approx)
      SK_SetState(S8_EMERGENCY);
      Log_Add(LOG_CRITICAL, StringFormat(
         "🚨 [SS] Circuit Breaker RESTORED from file | Trigger: %s | Resume code: %s",
         g_SS_CB_TriggerReason, g_SS_CB_ResumeCode));
   } else {
      g_SS_CB_Active        = false;
      g_SS_CB_TriggerReason = "";
      g_SS_CB_ResumeCode    = "";
   }

   UE_RegisterModule("SafetySystems", "1.0.0");
   Log_Add(LOG_INFO, StringFormat(
      "🔐 [SS] SafetySystems initialised | NoLoss: %s ($%.0f)"
      " | SemiAuto: %s | CB: %s | FCForceTimer: %ds",
      EnableNoLossAutoBooking ? "ON" : "OFF",
      NoLossTriggerUSD,
      SemiAutoMode ? "ON" : "OFF",
      g_SS_CB_Active ? "ACTIVE (from file)" : "STANDBY",
      SS_FC_FORCE_DELAY_SEC));
}

#endif // SK_STOP_BOT_SAFETYSYSTEMS_MQH
