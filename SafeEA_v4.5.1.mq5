//+------------------------------------------------------------------+
//| SafeEA_v4.5.1.mq5                                            |
//| Safety-first MT5 EA starter template.                            |
//|                                                                  |
//| IMPORTANT:                                                       |
//| - The EMA-cross signal below is ONLY a placeholder example.      |
//|   It is not a proven profitable strategy.                        |
//| - Replace GetSignal() with your own tested rules.                |
//| - Test: real-tick backtest -> walk-forward -> demo -> small live.|
//| - No EA can guarantee profit or prevent all losses.              |
//+------------------------------------------------------------------+
#property copyright "SafeEA Starter"
#property version   "4.51"
#property strict

#include <Trade\Trade.mqh>

CTrade trade;

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "=== General ==="
input long   InpMagicNumber          = 20261214;
input string InpTradeComment         = "SafeEA_v4.5.1";
input ulong  InpMaxSlippagePoints    = 20;      // Max deviation, points
input int    InpMaxOrderRetries      = 3;       // Only for requote/price-change

input group "=== Placeholder Signal (REPLACE with your rules) ==="
input int             InpFastEmaPeriod   = 20;
input int             InpSlowEmaPeriod   = 50;
input bool            InpUseHtfFilter    = true;
input ENUM_TIMEFRAMES InpHtfTimeframe    = PERIOD_H1;
input int             InpHtfEmaPeriod    = 50;
input int             InpAtrPeriod       = 14;
input double          InpStopLossAtrMult = 1.5;
input double          InpTakeProfitAtrMult = 2.25; // 1.5R if SL = 1.5 ATR
input bool            InpRequireCandleConfirmation = false; // Signal candle direction + close beyond slow EMA
input bool            InpUseRsiFilter    = false; // Experimental: test on/off, do not assume it helps
input int             InpRsiPeriod       = 14;
input double          InpRsiBuyMin       = 50.0;
input double          InpRsiBuyMax       = 70.0;
input double          InpRsiSellMin      = 30.0;
input double          InpRsiSellMax      = 50.0;
input bool            InpUseAdxFilter    = false; // Experimental trend-strength filter
input int             InpAdxPeriod       = 14;
input double          InpAdxMinimum       = 25.0;
input double          InpMinAtrPercentOfPrice = 0.0; // 0 = off; volatility floor
input double          InpMaxAtrPercentOfPrice = 0.0; // 0 = off; volatility ceiling
input bool            InpUseRetestEntry  = false; // Wait for pullback to fast EMA after crossover
input int             InpRetestExpiryBars = 5;
input double          InpRetestToleranceAtr = 0.25;
input bool            InpUseAtrRelativeFilter = false; // Current ATR vs its recent average
input int             InpAtrAveragePeriod = 100;
input double          InpAtrRelativeMinRatio = 0.7;
input double          InpAtrRelativeMaxRatio = 1.8;

input group "=== Risk Engine (most important) ==="
input double InpRiskPercentPerTrade  = 0.5;   // Hard-capped at 2.0 in code
input double InpMaxTotalRiskPercent  = 1.5;   // All open EA trades combined
input double InpMaxDailyLossPercent  = 2.0;   // Stop opening trades for today
input double InpMaxDrawdownPercent   = 10.0;  // Kill switch from equity peak
input bool   InpCloseAllOnKillSwitch = true;  // Enable emergency close on kill switch
input int    InpKillSwitchCloseScope = 1;     // 0=this symbol+magic 1=EA magic all symbols 2=ALL account (explicit only)
input bool   InpCloseAllOnDailyLimit = false;
input int    InpDailyLimitCloseScope = 1;     // Same scope codes as kill switch
input int    InpMaxOpenPositions     = 1;     // This symbol+magic only
input int    InpMaxOpenPositionsEaWide = 1;   // EA magic, all symbols (0=off)
input bool   InpCountManualInPositionLimit = false; // Also count manual/other-EA in account limit
input int    InpMaxOpenPositionsAccount = 0;  // All account positions (0=off)
input int    InpMaxTradesPerDay      = 3;
input int    InpCooldownAfterLossMin = 60;
input bool   InpReduceRiskAfterLosses = true; // 2 losses: half risk, 3+: quarter
input bool   InpAllowMinLotOverRisk  = false; // false = skip trade if min lot risks too much
input bool   InpDailyLimitAccountWide = true;  // true: all symbols/magics; false: this EA magic, all symbols
input bool   InpIncludeAllPositionsInRisk = true; // Count manual/other-EA positions in total risk cap
input double InpDailyProfitLockPercent = 0.0;  // 0 = off; test before enabling
input bool   InpProfitLockPersistent   = true; // Once hit, stays locked all day even if floating falls
input bool   InpCloseAllOnProfitLock  = false;
input int    InpProfitLockCloseScope  = 1;    // Same scope codes as kill switch
input double InpEstimatedCommissionPerLot = 0.0; // Round-turn commission per 1.0 lot, account currency
input bool   InpResetKillSwitchOnInit = false; // Manual reset only, after review
input bool   InpResetPeakEquityOnInit = false; // Use after deposit/withdrawal or deliberate reset
input long   InpSlippageAllowancePoints = 0; // Added to stop distance for sizing only
input int    InpSuspendAfterLossStreak = 0;  // 0 = off; suspend entries after N consecutive losses
input int    InpLossStreakSuspendHours = 24;
input int    InpMaxCooldownMinutes     = 480; // Cap for escalating post-loss cooldown
input double InpRetryRecalcThresholdAtr = 0.10; // Recalc lot size if retry entry moved > this x ATR
input int    InpStatsLookbackDays      = 30;   // Completed-trade statistics window
input double InpOpenRiskCostAllowancePoints = 0.0; // Extra execution-cost allowance in open-risk calc
input bool   InpUseInitialAtrForManagement = false; // BE offset/partial trigger use entry ATR (test)
input double InpMinSlModifyAtrFraction = 0.05; // Ignore SL improvements smaller than this x ATR
input double InpMinEmaSeparationAtrFraction = 0.0; // 0=off; min |fast-slow| as fraction of ATR (selectivity, test)
input bool   InpUseQualityScore = false; // Weighted setup score gate (UNVERIFIED weights; A/B test)
input double InpMinQualityScore = 60.0;  // Minimum score 0-100 when scoring enabled
input bool   InpUsePullbackEntry = false; // Trend pullback-to-fast-EMA pattern (test separately)
input int    InpMinHoldSecondsBeforeManage = 0; // Delay BE/trail/partial after entry (winner protection, test)
input bool   InpUseStructureExit = false; // Close on opposite swing break (test separately)
input int    InpSymbolProfile = 0;    // 0=auto 1=EURUSD 2=XAUUSD (guard against wrong preset)
input bool   InpStrictSymbolProfile = false; // true=refuse start on profile/symbol mismatch

input group "=== Safety Gate / Filters ==="
input double InpMaxSpreadToAtrPercent = 15.0; // Spread must be <= this % of ATR
input long   InpMaxSpreadPoints       = 0;    // 0 = disabled, else absolute cap
input bool   InpUseSessionFilter      = true;  // Generic session; named London/NY/Overlap below override it when enabled
input int    InpSessionStartHour      = 7;    // SERVER time, not your local time
input int    InpSessionEndHour        = 20;   // SERVER time
input bool   InpUseNewsFilter         = false;// Verify on demo before enabling
input int    InpNewsBlackoutMinutes   = 30;   // Before/after high-impact news
input bool   InpUseFridayClose        = false;
input int    InpFridayCloseHour       = 20;   // SERVER time
input double InpMinMarginLevelPercent = 300.0;// Block new trades below this (if positions open)
input bool   InpUseSecondSession      = false;
input int    InpSession2StartHour     = 13;   // SERVER time
input int    InpSession2EndHour       = 17;   // SERVER time
input int    InpMaxTickAgeSeconds     = 60;   // 0 = off; block entries on stale quotes
input bool   InpNewsFailClosed        = true; // true: block if calendar unavailable; false: allow + log
input bool   InpUseLondonSession      = false; // Named sessions override generic session if any enabled
input int    InpLondonStartHour       = 8;    // SERVER time; adjust for broker DST
input int    InpLondonEndHour         = 17;
input bool   InpUseNewYorkSession     = false;
input int    InpNewYorkStartHour      = 13;   // SERVER time; adjust for broker DST
input int    InpNewYorkEndHour        = 22;
input bool   InpUseOverlapSession     = false;
input int    InpOverlapStartHour      = 13;   // SERVER time; adjust for broker DST
input int    InpOverlapEndHour        = 17;
input int    InpNoEntryMinutesBeforeSessionEnd = 15;

input group "=== Trade Management ==="
input bool   InpUseBreakEven          = true;
input double InpBreakEvenTriggerAtr   = 1.0;  // Move to BE after +1.0 ATR
input double InpBreakEvenOffsetAtr    = 0.05; // Lock a tiny profit, in ATR
input bool   InpUseAtrTrailing        = true;
input double InpTrailingStartAtr      = 1.5;  // Start trailing after +1.5 ATR
input double InpTrailingDistanceAtr   = 1.0;  // Trail 1.0 ATR behind price
input bool   InpUsePartialTakeProfit  = false;
input double InpPartialTriggerAtr     = 1.5;
input double InpPartialClosePercent   = 50.0;
input int    InpMaxBarsInTrade        = 0;    // 0 = disabled (time exit)
input int    InpBreakEvenMode         = 0;    // 0 = ATR trigger, 1 = R-multiple trigger
input double InpBreakEvenTriggerR     = 1.0;
input int    InpTrailingMode          = 0;    // 0 = ATR, 1 = conservative ATR, 2 = fast-EMA trend

input group "=== Alerts / Dashboard ==="
input bool   InpShowDashboard         = true;
input bool   InpSendPushAlerts        = false;// Needs MetaQuotes ID in MT5 options
input bool   InpWriteCsvJournal       = false; // MQL5/Files/SafeEA_journal_<login>_<magic>.csv

//+------------------------------------------------------------------+
//| Globals                                                          |
//+------------------------------------------------------------------+
int      g_fastEmaHandle = INVALID_HANDLE;
int      g_slowEmaHandle = INVALID_HANDLE;
int      g_htfEmaHandle  = INVALID_HANDLE;
int      g_atrHandle     = INVALID_HANDLE;
int      g_rsiHandle     = INVALID_HANDLE;
int      g_adxHandle     = INVALID_HANDLE;
datetime g_lastBarTime   = 0;
double   g_peakEquity    = 0.0;
bool     g_killSwitch    = false;
bool     g_killAlertSent = false;
bool     g_dailyAlertSent = false;
datetime g_lastDashboard = 0;
string   g_peakKey       = "";
string   g_killKey       = "";
string   g_dayBaseKey    = "";
string   g_dayBaseDateKey = "";
string   g_dailyAlertKey = "";
string   g_profitAlertKey = "";
double   g_dayStartBaseline = 0.0;   // Equity/balance baseline for daily % (persistent live)
datetime g_baselineDate  = 0;
int      g_pendingSignal = 0;        // Retest-entry state
int      g_pendingBarsLeft = 0;
string   g_lastGateReason = "not evaluated yet";
double   g_lastFastEma = 0.0, g_lastSlowEma = 0.0, g_lastRsi = 0.0, g_lastAdx = 0.0;
double   g_lastPlannedRiskMoney = 0.0, g_lastPlannedLots = 0.0;
long     g_instanceId = 0;   // Deterministic owner code (chart+symbol+magic+login hash)
string   g_lockKey = "";     // Single atomic lock variable (owner+heartbeat)
datetime g_lastHeartbeat = 0;
ulong    g_closeRetryTickets[];
ulong    g_closeRetryTimes[];

// Daily stats, refreshed before entry decisions.
// EA scope = this magic, ALL symbols. Account scope = everything,
// excluding deposits/credit/bonus from trading P/L.
double   g_dailyRealizedPL = 0.0;        // Scope selected by InpDailyLimitAccountWide
double   g_dailyFloatingPL = 0.0;
double   g_dailyEaRealizedPL = 0.0;
double   g_dailyEaFloatingPL = 0.0;
double   g_dailyAccountFloatingPL = 0.0;
double   g_lastPartialActualClosed = 0.0;
bool     g_lockLost = false;
bool     g_profitLockActive = false;
datetime g_cooldownUntil = 0;
double   g_lastKnownBalance = 0.0;
datetime g_lastFlowCheckTime = 0;
string   g_riskMutexKey = "";
bool     g_riskMutexHeld = false;
long     g_riskMutexToken = 0;
long     g_authorizedKillGen = -1; // Kill generation at authorization
double   g_lastQualityScore = 0.0;
// Continuous-operation state machine. The EA never terminates itself;
// WAITING/RISK_LOCKED are normal monitoring states, not shutdown.
enum ENUM_EA_STATE
  {
   STATE_INITIALIZING, STATE_RUNNING, STATE_MONITORING,
   STATE_SIGNAL_DETECTED, STATE_TRADE_EXECUTION, STATE_POSITION_OPEN,
   STATE_POSITION_MANAGEMENT, STATE_WAITING_FOR_NEXT_SETUP,
   STATE_RISK_LOCKED, STATE_ERROR
  };
ENUM_EA_STATE g_eaState = STATE_INITIALIZING;
string EaStateName()
  {
   switch(g_eaState)
     {
      case STATE_INITIALIZING: return "INITIALIZING";
      case STATE_RUNNING: return "RUNNING";
      case STATE_MONITORING: return "MONITORING";
      case STATE_SIGNAL_DETECTED: return "SIGNAL_DETECTED";
      case STATE_TRADE_EXECUTION: return "TRADE_EXECUTION";
      case STATE_POSITION_OPEN: return "POSITION_OPEN";
      case STATE_POSITION_MANAGEMENT: return "POSITION_MANAGEMENT";
      case STATE_WAITING_FOR_NEXT_SETUP: return "WAITING_FOR_NEXT_SETUP";
      case STATE_RISK_LOCKED: return "RISK_LOCKED";
      default: return "ERROR";
     }
  }
bool     g_dailyStatsValid = true;
bool     g_completedStatsDirty = true;
datetime g_lastCompletedStatsTime = 0;
bool     g_lastCloseThrottled = false;
double   g_lastEmaSeparationAtr = 0.0;
datetime g_pendingBarTime = 0;
double   g_dailyAccountRealizedPL = 0.0;
double   g_allCashEffectsToday = 0.0; // Incl. deposits, for baseline reconstruction
int      g_tradesToday     = 0;          // Distinct EA positions opened today
int      g_consecutiveLosses = 0;        // Completed positions, grouped by position ID
datetime g_lastLossTime    = 0;
int      g_completedTrades = 0;          // Last 30 days, EA magic, all symbols
int      g_winningTrades   = 0;
double   g_grossProfit     = 0.0;
double   g_grossLoss       = 0.0;        // Positive number

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
bool IsTester()
  {
   return (bool)MQLInfoInteger(MQL_TESTER);
  }

void LogMsg(const string msg)
  {
   PrintFormat("[SafeEA] %s | %s", TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS), msg);
  }

void Notify(const string msg)
  {
   LogMsg(msg);
   if(IsTester())
      return;
   Alert(msg);
   if(InpSendPushAlerts)
      SendNotification(StringSubstr(msg, 0, 255)); // Push length limit
  }

void JournalCsv(const string eventName, string details)
  {
   if(!InpWriteCsvJournal || MQLInfoInteger(MQL_OPTIMIZATION))
      return; // Never write files during optimization passes
   StringReplace(details, ",", ";");
   string filename = StringFormat("SafeEA_journal_%I64d_%s_%I64d.csv",
                                  AccountInfoInteger(ACCOUNT_LOGIN), _Symbol,
                                  InpMagicNumber);
   int handle = FileOpen(filename, FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI, ',');
   if(handle == INVALID_HANDLE)
     {
      static bool warned = false;
      if(!warned)
        {
         LogMsg("CSV journal open failed, error " + IntegerToString(GetLastError()));
         warned = true;
        }
      return;
     }
   FileSeek(handle, 0, SEEK_END);
   if(FileTell(handle) == 0)
      FileWrite(handle, "server_time", "symbol", "event", "details");
   FileWrite(handle, TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS),
             _Symbol, eventName, details);
   FileClose(handle);
  }

// A trade function returning true is NOT proof of execution.
// Always confirm the trade-server return code.
bool TradeResultOk(const string action, bool sent, bool allowPartial)
  {
   uint retcode = trade.ResultRetcode();
   bool ok = sent && (retcode == TRADE_RETCODE_DONE ||
                      (allowPartial && retcode == TRADE_RETCODE_DONE_PARTIAL));
   if(!ok)
     {
      string msg = StringFormat("%s FAILED sent=%s retcode=%u %s",
                                action, (sent ? "true" : "false"), retcode,
                                trade.ResultRetcodeDescription());
      LogMsg(msg);
      JournalCsv("TRADE_ERROR", msg);
     }
   return ok;
  }

// Throttle repeated close attempts per ticket (avoid spamming the server
// every tick when a close keeps being rejected).
bool ShouldAttemptClose(ulong ticket)
  {
   ulong now = GetTickCount64(); // Monotonic: works without ticks
   for(int i = 0; i < ArraySize(g_closeRetryTickets); i++)
     {
      if(g_closeRetryTickets[i] == ticket)
        {
         if(now - g_closeRetryTimes[i] < 10000)
            return false;
         g_closeRetryTimes[i] = now;
         return true;
        }
     }
   int n = ArraySize(g_closeRetryTickets);
   ArrayResize(g_closeRetryTickets, n + 1);
   ArrayResize(g_closeRetryTimes, n + 1);
   g_closeRetryTickets[n] = ticket;
   g_closeRetryTimes[n] = now;
   return true;
  }

bool ClosePositionChecked(ulong ticket, const string reason, bool force = false)
  {
   g_lastCloseThrottled = false;
   if(!force && !ShouldAttemptClose(ticket))
     {
      g_lastCloseThrottled = true; // Not a failure: retry interval only
      return false;
     }
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))
     {
      LogMsg(StringFormat("Close deferred ticket=%I64u reason=%s: terminal disconnected (server SL/TP still protect the position)",
                          ticket, reason));
      return false;
     }
   bool sent = trade.PositionClose(ticket, InpMaxSlippagePoints);
   if(!TradeResultOk(StringFormat("Close ticket=%I64u reason=%s", ticket, reason), sent, true))
      return false;
   if(PositionSelectByTicket(ticket))
     {
      LogMsg(StringFormat("Close ticket=%I64u partially filled; %.2f lots remain (reason=%s)",
                          ticket, PositionGetDouble(POSITION_VOLUME), reason));
      JournalCsv("CLOSE_PARTIAL", StringFormat("ticket=%I64u remaining=%.2f reason=%s",
                                               ticket, PositionGetDouble(POSITION_VOLUME), reason));
      return false;
     }
   LogMsg(StringFormat("Closed ticket=%I64u reason=%s", ticket, reason));
   JournalCsv("CLOSE", StringFormat("ticket=%I64u reason=%s", ticket, reason));
   return true;
  }

bool ModifyPositionChecked(ulong ticket, double sl, double tp)
  {
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))
     {
      LogMsg(StringFormat("SL modify deferred ticket=%I64u: terminal disconnected", ticket));
      return false;
     }
   bool sent = trade.PositionModify(ticket, sl, tp);
   if(!TradeResultOk(StringFormat("Modify ticket=%I64u SL=%.5f TP=%.5f", ticket, sl, tp),
                     sent, false))
      return false;
   if(PositionSelectByTicket(ticket))
     {
      double tickSize = SymbolInfoDouble(PositionGetString(POSITION_SYMBOL),
                                         SYMBOL_TRADE_TICK_SIZE);
      double actualSL = PositionGetDouble(POSITION_SL);
      if(tickSize > 0 && MathAbs(actualSL - sl) > tickSize * 0.51)
        {
         LogMsg(StringFormat("Modify ticket=%I64u reported DONE but SL is %.5f, expected %.5f",
                             ticket, actualSL, sl));
         return false;
        }
     }
   LogMsg(StringFormat("SL moved ticket=%I64u newSL=%.5f", ticket, sl));
   JournalCsv("MODIFY_SL", StringFormat("ticket=%I64u newSL=%.5f", ticket, sl));
   return true;
  }

bool PartialCloseChecked(ulong ticket, double volume)
  {
   if(!PositionSelectByTicket(ticket))
      return false;
   double before = PositionGetDouble(POSITION_VOLUME);
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))
     {
      LogMsg(StringFormat("Partial close deferred ticket=%I64u: terminal disconnected", ticket));
      return false;
     }
   g_lastPartialActualClosed = 0.0;
   bool sent = trade.PositionClosePartial(ticket, volume, InpMaxSlippagePoints);
   if(!TradeResultOk(StringFormat("Partial close ticket=%I64u volume=%.2f", ticket, volume),
                     sent, true))
      return false;
   if(PositionSelectByTicket(ticket))
     {
      double remaining = PositionGetDouble(POSITION_VOLUME);
      double step = SymbolInfoDouble(PositionGetString(POSITION_SYMBOL), SYMBOL_VOLUME_STEP);
      if(step <= 0)
         step = 0.01;
      g_lastPartialActualClosed = before - remaining;
      if(g_lastPartialActualClosed < step * 0.5)
        {
         LogMsg(StringFormat("Partial close ticket=%I64u reported success but volume unchanged %.2f",
                             ticket, remaining));
         return false;
        }
      double expectedRemaining = before - volume;
      if(remaining > expectedRemaining + step * 0.5)
         LogMsg(StringFormat("Partial close ticket=%I64u UNDERFILLED: requested %.2f, actually closed %.2f, remaining %.2f (expected %.2f). Marking partial done to avoid repeated partial closes.",
                             ticket, volume, g_lastPartialActualClosed, remaining, expectedRemaining));
      else
         LogMsg(StringFormat("Partial TP ticket=%I64u closed %.2f lots, remaining %.2f (expected %.2f)",
                             ticket, g_lastPartialActualClosed, remaining, expectedRemaining));
     }
   else
     {
      g_lastPartialActualClosed = before;
      LogMsg(StringFormat("Partial close ticket=%I64u closed the whole position", ticket));
     }
   JournalCsv("PARTIAL_CLOSE", StringFormat("ticket=%I64u requested=%.2f", ticket, volume));
   return true;
  }

double SymbolPointValue(const string symbol)
  {
   return SymbolInfoDouble(symbol, SYMBOL_POINT);
  }

// Minimum distance for stops: broker stops level, and freeze level
// when modifying/closing near existing SL/TP.
double MinStopDistance(const string symbol, bool includeFreeze)
  {
   long stops = SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL);
   long freeze = includeFreeze ? SymbolInfoInteger(symbol, SYMBOL_TRADE_FREEZE_LEVEL) : 0;
   return MathMax(stops, freeze) * SymbolPointValue(symbol);
  }

bool PriceIsTickAligned(const string symbol, double price)
  {
   double tickSize = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize <= 0 || price <= 0)
      return false;
   double ticks = price / tickSize;
   return MathAbs(ticks - MathRound(ticks)) < 0.000001;
  }

// Validate SL/TP direction, broker distance and tick alignment BEFORE sending.
bool ValidateStops(const string symbol, bool isBuy, double sl, double tp,
                   bool forModify, string &whyNot)
  {
   double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
   if(bid <= 0 || ask <= 0 || ask < bid)
     { whyNot = "invalid bid/ask"; return false; }
   double minDist = MinStopDistance(symbol, forModify);
   double eps = SymbolPointValue(symbol) * 0.1;
   if(sl > 0)
     {
      if(!PriceIsTickAligned(symbol, sl))
        { whyNot = "SL not aligned to tick size"; return false; }
      if(isBuy && bid - sl < minDist - eps)
        { whyNot = StringFormat("buy SL too close to bid (dist=%.5f min=%.5f)", bid - sl, minDist); return false; }
      if(!isBuy && sl - ask < minDist - eps)
        { whyNot = StringFormat("sell SL too close to ask (dist=%.5f min=%.5f)", sl - ask, minDist); return false; }
     }
   if(tp > 0)
     {
      if(!PriceIsTickAligned(symbol, tp))
        { whyNot = "TP not aligned to tick size"; return false; }
      if(isBuy && tp - bid < minDist - eps)
        { whyNot = StringFormat("buy TP too close to bid (dist=%.5f min=%.5f)", tp - bid, minDist); return false; }
      if(!isBuy && ask - tp < minDist - eps)
        { whyNot = StringFormat("sell TP too close to ask (dist=%.5f min=%.5f)", ask - tp, minDist); return false; }
     }
   return true;
  }

// Full cash effect of a deal on the balance.
double DealCashEffect(ulong deal)
  {
   return HistoryDealGetDouble(deal, DEAL_PROFIT)
        + HistoryDealGetDouble(deal, DEAL_SWAP)
        + HistoryDealGetDouble(deal, DEAL_COMMISSION)
        + HistoryDealGetDouble(deal, DEAL_FEE);
  }

bool IsDepositLikeDeal(long dealType)
  {
   // Deposits/withdrawals/credit/bonus are not trading performance.
   return (dealType == DEAL_TYPE_BALANCE ||
           dealType == DEAL_TYPE_CREDIT ||
           dealType == DEAL_TYPE_BONUS);
  }

double NormalizePrice(double price)
  {
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize > 0)
      price = MathRound(price / tickSize) * tickSize;
   return NormalizeDouble(price, _Digits);
  }

// Direction-aware rounding: never round a stop closer to the market
// than intended. Buy SL rounds down, buy TP up, sell SL up, sell TP down.
double NormalizeStopPrice(double price, bool isBuy, bool isStopLoss)
  {
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize <= 0)
      return NormalizeDouble(price, _Digits);
   double ticks = price / tickSize;
   bool roundUp = (isBuy && !isStopLoss) || (!isBuy && isStopLoss);
   ticks = roundUp ? MathCeil(ticks - 0.0000001) : MathFloor(ticks + 0.0000001);
   return NormalizeDouble(ticks * tickSize, _Digits);
  }

double NormalizeVolumeDown(double volume)
  {
   double maxVol  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double step    = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(step <= 0)
      step = 0.01;
   volume = MathFloor(volume / step) * step;
   if(volume > maxVol)
      volume = MathFloor(maxVol / step) * step; // Step-aligned cap
   // Return below-min volume as-is so caller can reject instead of rounding up risk.
   return NormalizeDouble(volume, 8);
  }

bool GetBufferValue(int handle, int shift, double &value)
  {
   double buf[];
   if(CopyBuffer(handle, 0, shift, 1, buf) != 1)
      return false;
   value = buf[0];
   return (value != EMPTY_VALUE && value > 0);
  }

datetime StartOfDay(datetime t)
  {
   MqlDateTime dt;
   TimeToStruct(t, dt);
   dt.hour = 0;
   dt.min  = 0;
   dt.sec  = 0;
   return StructToTime(dt);
  }

//+------------------------------------------------------------------+
//| Position / history accounting (this EA only: magic + symbol)     |
//+------------------------------------------------------------------+
int CountOwnPositions()
  {
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         count++;
     }
   return count;
  }

// Account-limit count: all positions, or excluding manual (magic 0)
// when InpCountManualInPositionLimit=false. The limit itself is always
// active when InpMaxOpenPositionsAccount > 0 (v3.0 silently required
// both switches - fixed).
int CountAccountPositionsForLimit()
  {
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      if(PositionGetTicket(i) == 0)
         continue;
      if(!InpCountManualInPositionLimit &&
         PositionGetInteger(POSITION_MAGIC) == 0)
         continue;
      count++;
     }
   return count;
  }

int CountEaPositionsAllSymbols()
  {
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      if(PositionGetTicket(i) == 0)
         continue;
      if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         count++;
     }
   return count;
  }

double OwnFloatingPL()
  {
   // This EA's magic on ALL symbols, so a second chart cannot hide risk.
   double pl = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         pl += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
     }
   return pl;
  }

double AccountFloatingPL()
  {
   return AccountInfoDouble(ACCOUNT_EQUITY) - AccountInfoDouble(ACCOUNT_BALANCE);
  }

// Estimated money lost if the currently selected position hits its SL.
// Uses OrderCalcProfit (account currency, symbol calculation mode),
// with a tick-value fallback. Returns -1 if it cannot be estimated,
// and a huge number if the position has no SL.
double SelectedPositionRiskMoney()
  {
   double entry = PositionGetDouble(POSITION_PRICE_OPEN);
   double sl    = PositionGetDouble(POSITION_SL);
   double vol   = PositionGetDouble(POSITION_VOLUME);
   string symbol = PositionGetString(POSITION_SYMBOL);
   long posType = PositionGetInteger(POSITION_TYPE);
   if(sl <= 0)
      return 999999999.0; // Unprotected position: block new risk
   double dist = (posType == POSITION_TYPE_BUY) ? (entry - sl) : (sl - entry);
   if(dist <= 0)
      return 0.0; // SL at/past break-even (gap risk still exists)

   // Estimated exit costs: commission allowance plus configurable
   // execution-cost points. NOTE: SL risk is planned risk, not a
   // guaranteed maximum loss - gaps/slippage can exceed it.
   double costAllowance = InpEstimatedCommissionPerLot * vol
      + InpOpenRiskCostAllowancePoints
        * SymbolInfoDouble(symbol, SYMBOL_POINT)
        / MathMax(SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE), 1e-12)
        * SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE_LOSS) * vol;
   double profit = 0.0;
   ENUM_ORDER_TYPE action = (posType == POSITION_TYPE_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   if(OrderCalcProfit(action, symbol, vol, entry, sl, profit) && profit < 0)
      return -profit + MathMax(0.0, costAllowance);

   double tickVal = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tickVal <= 0)
      tickVal = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickVal <= 0 || tickSize <= 0)
      return -1.0;
   return (dist / tickSize) * tickVal * vol
        + InpEstimatedCommissionPerLot * vol;
  }

// Estimated % of equity lost if open positions hit their SLs.
// Scope: all account positions (default) or only this EA's magic,
// across ALL symbols either way. Huge value = unprotected/unknown risk.
double OpenRiskPercentScope(bool accountWide)
  {
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(equity <= 0)
      return 999.0;
   double riskMoney = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(!accountWide &&
         PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;
      double risk = SelectedPositionRiskMoney();
      if(risk < 0 || risk >= 999999999.0)
         return 999.0; // No SL / unpriceable: block new risk
      riskMoney += risk;
     }
   return riskMoney / equity * 100.0;
  }

// Gate scope respects InpIncludeAllPositionsInRisk; dashboard shows both.
double OwnOpenRiskPercent()
  {
   return OpenRiskPercentScope(InpIncludeAllPositionsInRisk);
  }

long DateKey(datetime t)
  {
   MqlDateTime dt;
   TimeToStruct(t, dt);
   return dt.year * 10000 + dt.mon * 100 + dt.day;
  }

// Daily % needs a stable start-of-day baseline that survives restarts.
// Live: persisted in a global variable. If the EA was running at midnight
// the baseline is the equity snapshot; if first attached mid-day it is
// reconstructed from today's deal cash effects (deposits excluded from
// trading P/L, included in the reconstruction so they do not distort it).
void EnsureDailyBaseline()
  {
   datetime today = StartOfDay(TimeCurrent());
   if(g_baselineDate == today && g_dayStartBaseline > 0)
      return;

   if(!IsTester() && StringLen(g_dayBaseKey) > 0 &&
      GlobalVariableCheck(g_dayBaseKey) && GlobalVariableCheck(g_dayBaseDateKey) &&
      (long)GlobalVariableGet(g_dayBaseDateKey) == DateKey(today) &&
      GlobalVariableGet(g_dayBaseKey) > 0)
     {
      double stored = GlobalVariableGet(g_dayBaseKey);
      double equityNow = AccountInfoDouble(ACCOUNT_EQUITY);
      if(equityNow > 0 && (stored < equityNow * 0.1 || stored > equityNow * 10.0))
         LogMsg(StringFormat("Stored daily baseline %.2f implausible vs equity %.2f; reconstructing.", stored, equityNow));
      else
        {
         g_dayStartBaseline = stored;
         g_baselineDate = today;
         return;
        }
      // Implausible stored baseline: fall through to reconstruction.
     }

   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   double baseline = 0.0;
   if(dt.hour == 0 && dt.min < 30)
      baseline = AccountInfoDouble(ACCOUNT_EQUITY); // Snapshot near midnight
   else
     {
      baseline = AccountInfoDouble(ACCOUNT_BALANCE) - g_allCashEffectsToday;
      if(baseline <= 0)
         baseline = AccountInfoDouble(ACCOUNT_EQUITY)
                  - (g_dailyAccountRealizedPL + AccountFloatingPL());
      if(baseline <= 0)
         baseline = AccountInfoDouble(ACCOUNT_EQUITY);
     }
   g_dayStartBaseline = baseline;
   g_baselineDate = today;
   if(!IsTester() && StringLen(g_dayBaseKey) > 0 && baseline > 0)
     {
      GlobalVariableSet(g_dayBaseKey, baseline);
      GlobalVariableSet(g_dayBaseDateKey, (double)DateKey(today));
     }
   LogMsg(StringFormat("Daily baseline set: %.2f for %s",
                       baseline, TimeToString(today, TIME_DATE)));
  }

void RefreshDailyStats()
  {
   double prevEa = g_dailyEaRealizedPL;
   double prevAcct = g_dailyAccountRealizedPL;
   double prevCash = g_allCashEffectsToday;
   int prevTrades = g_tradesToday;
   g_dailyEaRealizedPL = 0.0;
   g_dailyAccountRealizedPL = 0.0;
   g_allCashEffectsToday = 0.0;
   g_tradesToday = 0;
   datetime dayStart = StartOfDay(TimeCurrent());

   ulong openedIds[];
   bool histOk = HistorySelect(dayStart, TimeCurrent());
   if(histOk)
     {
      int total = HistoryDealsTotal();
      for(int i = 0; i < total; i++)
        {
         ulong deal = HistoryDealGetTicket(i);
         if(deal == 0)
            continue;
         long dealType = HistoryDealGetInteger(deal, DEAL_TYPE);
         long entry    = HistoryDealGetInteger(deal, DEAL_ENTRY);
         long magic    = HistoryDealGetInteger(deal, DEAL_MAGIC);
         double cash   = DealCashEffect(deal); // profit+swap+commission+fee
         g_allCashEffectsToday += cash;

         if(dealType == DEAL_TYPE_BUY || dealType == DEAL_TYPE_SELL)
           {
            // ALL symbols, ALL entries: entry commissions count too.
            g_dailyAccountRealizedPL += cash;
            if(magic == InpMagicNumber)
              {
               g_dailyEaRealizedPL += cash;
               if(entry == DEAL_ENTRY_IN || entry == DEAL_ENTRY_INOUT)
                 {
                  ulong posId = (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);
                  bool seen = false;
                  for(int k = 0; k < ArraySize(openedIds); k++)
                     if(openedIds[k] == posId)
                        seen = true;
                  if(!seen && posId != 0)
                    {
                     int n = ArraySize(openedIds);
                     ArrayResize(openedIds, n + 1);
                     openedIds[n] = posId;
                    }
                 }
              }
           }
         else if(!IsDepositLikeDeal(dealType))
           {
            // Charges, corrections, daily/monthly commission, interest,
            // dividends, tax: real cash P/L, counted account-wide.
            // Allocated to EA-only only when broker history carries this
            // EA's magic on the charge deal (often magic=0, then it
            // cannot be attributed and stays account-wide only).
            g_dailyAccountRealizedPL += cash;
            if(magic == InpMagicNumber)
               g_dailyEaRealizedPL += cash;
           }
        }
     }
   if(histOk)
     {
      g_tradesToday = ArraySize(openedIds);
      g_dailyStatsValid = true;
     }
   else
     {
      // Failure must not zero daily P/L and hide a loss.
      g_dailyEaRealizedPL = prevEa;
      g_dailyAccountRealizedPL = prevAcct;
      g_allCashEffectsToday = prevCash;
      g_tradesToday = prevTrades;
      g_dailyStatsValid = false;
      LogMsg("WARNING: HistorySelect failed; daily stats stale, entries blocked.");
     }
   g_dailyEaFloatingPL = OwnFloatingPL();
   g_dailyAccountFloatingPL = AccountFloatingPL();
   g_dailyRealizedPL = InpDailyLimitAccountWide ? g_dailyAccountRealizedPL
                                                : g_dailyEaRealizedPL;
   g_dailyFloatingPL = InpDailyLimitAccountWide ? g_dailyAccountFloatingPL
                                                : g_dailyEaFloatingPL;
   bool lockStored = !IsTester() && StringLen(g_profitAlertKey) > 0 &&
      GlobalVariableCheck(g_profitAlertKey) &&
      (long)GlobalVariableGet(g_profitAlertKey) == DateKey(StartOfDay(TimeCurrent()));
   g_profitLockActive = InpDailyProfitLockPercent > 0 &&
      (DailyPLPercent() >= InpDailyProfitLockPercent ||
       (InpProfitLockPersistent && lockStored));
   EnsureDailyBaseline();

   //--- Completed-position statistics + consecutive losses.
   // Cached: the 400-day history grouping runs at most every 60s, or
   // immediately after an exit deal marks it dirty.
   if(!g_completedStatsDirty &&
      TimeCurrent() - g_lastCompletedStatsTime < 60)
      return;
   g_completedStatsDirty = false;
   g_lastCompletedStatsTime = TimeCurrent();
   // Group ALL deals by position ID so partial exits and entry
   // commissions do not distort the count.
   g_consecutiveLosses = 0;
   g_lastLossTime = 0;
   g_completedTrades = 0;
   g_winningTrades = 0;
   g_grossProfit = 0.0;
   g_grossLoss = 0.0;

   ulong  posIds[];
   double posPL[];
   datetime posLastClose[];
   bool   posHasOut[];
   bool   posHasIn[];
   double posInVol[];
   double posOutVol[];

   // Fetch far beyond the stats window so positions OPENED before the
   // window still include their entry commission/swap/fees. Only
   // positions CLOSED inside the window are counted below.
   int lookbackDays = MathMax(1, InpStatsLookbackDays);
   datetime statsFrom = TimeCurrent() - lookbackDays * 86400;
   if(HistorySelect(TimeCurrent() - (lookbackDays + 370) * 86400, TimeCurrent()))
     {
      int total = HistoryDealsTotal();
      for(int i = 0; i < total; i++)
        {
         ulong deal = HistoryDealGetTicket(i);
         if(deal == 0)
            continue;
         long dealType = HistoryDealGetInteger(deal, DEAL_TYPE);
         if(dealType != DEAL_TYPE_BUY && dealType != DEAL_TYPE_SELL)
            continue;
         if(HistoryDealGetInteger(deal, DEAL_MAGIC) != InpMagicNumber)
            continue;
         ulong posId = (ulong)HistoryDealGetInteger(deal, DEAL_POSITION_ID);
         if(posId == 0)
            continue;
         int idx = -1;
         // Search newest-first: a position's deals cluster near the end.
         for(int k = ArraySize(posIds) - 1; k >= 0; k--)
            if(posIds[k] == posId)
              { idx = k; break; }
         if(idx < 0)
           {
            idx = ArraySize(posIds);
            ArrayResize(posIds, idx + 1);
            ArrayResize(posPL, idx + 1);
            ArrayResize(posLastClose, idx + 1);
            ArrayResize(posHasOut, idx + 1);
            ArrayResize(posHasIn, idx + 1);
            ArrayResize(posInVol, idx + 1);
            ArrayResize(posOutVol, idx + 1);
            posIds[idx] = posId;
            posPL[idx] = 0.0;
            posLastClose[idx] = 0;
            posHasOut[idx] = false;
            posHasIn[idx] = false;
            posInVol[idx] = 0.0;
            posOutVol[idx] = 0.0;
           }
         posPL[idx] += DealCashEffect(deal); // profit+swap+commission+fee
         long entry = HistoryDealGetInteger(deal, DEAL_ENTRY);
         double dealVol = HistoryDealGetDouble(deal, DEAL_VOLUME);
         if(entry == DEAL_ENTRY_IN || entry == DEAL_ENTRY_INOUT)
           {
            posHasIn[idx] = true;
            posInVol[idx] += dealVol;
           }
         if(entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_OUT_BY)
            posOutVol[idx] += dealVol;
         if(entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_INOUT ||
            entry == DEAL_ENTRY_OUT_BY)
           {
            posHasOut[idx] = true;
            datetime dealTime = (datetime)HistoryDealGetInteger(deal, DEAL_TIME);
            if(dealTime > posLastClose[idx])
               posLastClose[idx] = dealTime;
           }
        }
     }

   // Exclude positions that are still open (partially closed).
   ulong openIds[];
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;
      int n = ArraySize(openIds);
      ArrayResize(openIds, n + 1);
      openIds[n] = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
     }

   double   compPL[];
   datetime compClose[];
   for(int i = 0; i < ArraySize(posIds); i++)
     {
      if(!posHasOut[i] || posLastClose[i] < statsFrom)
         continue; // Closed outside the statistics window
      if(!posHasIn[i])
         continue; // Entry deal unavailable: P/L incomplete, do not classify
      if(posOutVol[i] < posInVol[i] - 1e-8)
         continue; // Not fully closed (partial): not a completed trade
      bool stillOpen = false;
      for(int k = 0; k < ArraySize(openIds); k++)
         if(openIds[k] == posIds[i])
            stillOpen = true;
      if(stillOpen)
         continue;
      int n = ArraySize(compPL);
      ArrayResize(compPL, n + 1);
      ArrayResize(compClose, n + 1);
      compPL[n] = posPL[i];
      compClose[n] = posLastClose[i];
      g_completedTrades++;
      if(posPL[i] > 0)
        {
         g_winningTrades++;
         g_grossProfit += posPL[i];
        }
      else if(posPL[i] < 0)
         g_grossLoss += -posPL[i];
     }

   // Sort completed positions newest-close first (selection sort;
   // 30-day EA history is small).
   for(int i = 0; i < ArraySize(compPL); i++)
      for(int j = i + 1; j < ArraySize(compPL); j++)
         if(compClose[j] > compClose[i])
           {
            double tmpPL = compPL[i]; compPL[i] = compPL[j]; compPL[j] = tmpPL;
            datetime tmpT = compClose[i]; compClose[i] = compClose[j]; compClose[j] = tmpT;
           }

   for(int i = 0; i < ArraySize(compPL); i++)
     {
      if(compPL[i] < 0)
        {
         if(g_consecutiveLosses == 0)
            g_lastLossTime = compClose[i];
         g_consecutiveLosses++;
        }
      else
         break;
     }
   if(g_consecutiveLosses == 0)
      g_lastLossTime = 0;
  }

double DailyPLMoney()
  {
   return g_dailyRealizedPL + g_dailyFloatingPL;
  }

double DailyPLPercent()
  {
   if(g_dayStartBaseline <= 0)
      return 0.0;
   return DailyPLMoney() / g_dayStartBaseline * 100.0;
  }

bool PositionInCloseScope(int scope)
  {
   if(scope == 2)
      return true; // ALL account positions - only when explicitly enabled
   if(PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
      return false;
   if(scope == 1)
      return true; // This EA's magic, all symbols
   return PositionGetString(POSITION_SYMBOL) == _Symbol; // scope 0
  }

string CloseScopeName(int scope)
  {
   if(scope == 2) return "ALL account positions";
   if(scope == 1) return "EA magic, all symbols";
   return "this symbol+magic";
  }

int CountPositionsByScope(int scope)
  {
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionInCloseScope(scope))
         count++;
     }
   return count;
  }

bool ClosePositionsByScope(int scope, const string reason)
  {
   bool allOk = true;
   int failedCount = 0;
   LogMsg(StringFormat("Emergency close scope=%s reason=%s positions=%d",
                       CloseScopeName(scope), reason, CountPositionsByScope(scope)));
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(!PositionInCloseScope(scope))
         continue;
      string posSymbol = PositionGetString(POSITION_SYMBOL);
      long posMagic = PositionGetInteger(POSITION_MAGIC);
      if(!ClosePositionChecked(ticket, reason) && !g_lastCloseThrottled)
        {
         allOk = false;
         failedCount++;
         LogMsg(StringFormat("Emergency close FAILED ticket=%I64u symbol=%s magic=%I64d scope=%s - will retry while trigger persists",
                             ticket, posSymbol, posMagic,
                             CloseScopeName(scope)));
        }
     }
   if(failedCount > 0)
      Notify(StringFormat("SafeEA WARNING: %d position(s) could not be emergency-closed (%s). Check terminal now.",
                          failedCount, reason));
   return allOk;
  }

// Strategy-local close (Friday): this symbol+magic only, always.
bool CloseOwnPositions(const string reason)
  {
   return ClosePositionsByScope(0, reason);
  }

//+------------------------------------------------------------------+
//| Safety gate                                                      |
//+------------------------------------------------------------------+
bool TradingAllowed(string &whyNot)
  {
   if(g_lockLost)
     { whyNot = "instance lock lost to another EA instance"; return false; }
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))
     { whyNot = "Terminal disconnected from trade server"; return false; }
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
     { whyNot = "AutoTrading disabled in terminal"; return false; }
   if(!MQLInfoInteger(MQL_TRADE_ALLOWED))
     { whyNot = "Trading not allowed for this EA (check Algo Trading settings)"; return false; }
   if(!AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))
     { whyNot = "Trading not allowed on account"; return false; }
   if(!AccountInfoInteger(ACCOUNT_TRADE_EXPERT))
     { whyNot = "Expert Advisors not allowed on account"; return false; }
   long tradeMode = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE);
   if(tradeMode == SYMBOL_TRADE_MODE_DISABLED || tradeMode == SYMBOL_TRADE_MODE_CLOSEONLY)
     { whyNot = "Symbol is disabled/close-only"; return false; }
   return true;
  }

bool HourInRange(int hour, int startHour, int endHour)
  {
   if(startHour <= endHour)
      return (hour >= startHour && hour < endHour);
   return (hour >= startHour || hour < endHour); // Overnight, e.g. 22 -> 6
  }

bool NamedSessionsEnabled()
  {
   return InpUseLondonSession || InpUseNewYorkSession || InpUseOverlapSession;
  }

string CurrentSessionName()
  {
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt); // Server time
   if(dt.day_of_week == 0 || dt.day_of_week == 6)
      return "Weekend";
   string name = "";
   if(HourInRange(dt.hour, InpLondonStartHour, InpLondonEndHour))
      name += "London ";
   if(HourInRange(dt.hour, InpNewYorkStartHour, InpNewYorkEndHour))
      name += "NewYork ";
   if(HourInRange(dt.hour, InpOverlapStartHour, InpOverlapEndHour))
      name += "Overlap ";
   if(StringLen(name) == 0)
      return "Off-session";
   return name;
  }

bool InSession()
  {
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt); // Server time
   if(dt.day_of_week == 0 || dt.day_of_week == 6)
      return false; // Weekend
   if(NamedSessionsEnabled())
     {
      if(InpUseLondonSession && HourInRange(dt.hour, InpLondonStartHour, InpLondonEndHour))
         return true;
      if(InpUseNewYorkSession && HourInRange(dt.hour, InpNewYorkStartHour, InpNewYorkEndHour))
         return true;
      if(InpUseOverlapSession && HourInRange(dt.hour, InpOverlapStartHour, InpOverlapEndHour))
         return true;
      return false;
     }
   if(!InpUseSessionFilter && !InpUseSecondSession)
      return true;
   if(InpUseSessionFilter && HourInRange(dt.hour, InpSessionStartHour, InpSessionEndHour))
      return true;
   if(InpUseSecondSession && HourInRange(dt.hour, InpSession2StartHour, InpSession2EndHour))
      return true;
   return false;
  }

// Block fresh entries in the last minutes of an enabled session.
bool NearSessionEnd()
  {
   if(InpNoEntryMinutesBeforeSessionEnd <= 0)
      return false;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   int nowMinutes = dt.hour * 60 + dt.min;
   int starts[5], ends[5];
   bool enabled[5];
   starts[0] = InpSessionStartHour;  ends[0] = InpSessionEndHour;
   enabled[0] = InpUseSessionFilter && !NamedSessionsEnabled();
   starts[1] = InpSession2StartHour; ends[1] = InpSession2EndHour;
   enabled[1] = InpUseSecondSession && !NamedSessionsEnabled();
   starts[2] = InpLondonStartHour;   ends[2] = InpLondonEndHour;
   enabled[2] = InpUseLondonSession;
   starts[3] = InpNewYorkStartHour;  ends[3] = InpNewYorkEndHour;
   enabled[3] = InpUseNewYorkSession;
   starts[4] = InpOverlapStartHour;  ends[4] = InpOverlapEndHour;
   enabled[4] = InpUseOverlapSession;
   for(int i = 0; i < 5; i++)
     {
      if(!enabled[i] || starts[i] > ends[i])
         continue; // Overnight ranges: end-block not applied
      int endMinutes = ends[i] * 60;
      if(nowMinutes >= endMinutes - InpNoEntryMinutesBeforeSessionEnd &&
         nowMinutes < endMinutes)
         return true;
     }
   return false;
  }

bool IsFridayCloseTime()
  {
   if(!InpUseFridayClose)
      return false;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   return (dt.day_of_week == 5 && dt.hour >= InpFridayCloseHour);
  }

bool HighImpactNewsNearby()
  {
   if(!InpUseNewsFilter)
      return false;
   if(IsTester())
     {
      // Calendar data in the tester is unreliable; do not silently block all trades.
      static bool warned = false;
      if(!warned)
        {
         LogMsg("News filter is ON but calendar is unreliable in Strategy Tester; ignoring in tester.");
         warned = true;
        }
      return false;
     }

   datetime now  = TimeCurrent();
   datetime from = now - InpNewsBlackoutMinutes * 60;
   datetime to   = now + InpNewsBlackoutMinutes * 60;
   string currencies[2];
   currencies[0] = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_BASE);
   currencies[1] = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);

   bool anyQuerySucceeded = false;
   for(int c = 0; c < 2; c++)
     {
      if(StringLen(currencies[c]) == 0)
         continue;
      if(c == 1 && currencies[1] == currencies[0])
         continue;
      MqlCalendarValue values[];
      ResetLastError();
      // CalendarValueHistory returns an int count: >=0 success
      // (0 simply means no events), -1 means the query failed.
      int count = CalendarValueHistory(values, from, to, NULL, currencies[c]);
      if(count < 0)
        {
         int err = GetLastError();
         // Some base assets (XAU, BTC, indices) have no calendar currency.
         // Only fail closed if NO currency query worked at all.
         LogMsg(StringFormat("News filter: calendar query failed for %s, error %d",
                             currencies[c], err));
         continue;
        }
      anyQuerySucceeded = true;
      for(int i = 0; i < ArraySize(values); i++)
        {
         MqlCalendarEvent ev;
         if(!CalendarEventById(values[i].event_id, ev))
            continue;
         if(ev.importance == CALENDAR_IMPORTANCE_HIGH)
           {
            LogMsg(StringFormat("News blackout: %s (%s) at %s",
                                ev.name, currencies[c],
                                TimeToString(values[i].time, TIME_DATE|TIME_MINUTES)));
            return true;
           }
        }
     }
   if(!anyQuerySucceeded)
     {
      if(InpNewsFailClosed)
        {
         LogMsg("News filter: no calendar data available; blocking entry (fail closed).");
         return true;
        }
      LogMsg("News filter: no calendar data available; allowing entry (fail open by input).");
      return false;
     }
   return false;
  }

// Returns true if a NEW trade may be opened right now.
string CooldownKey()
  {
   return StringFormat("SAFEA30_COOLDOWN_%I64d_%I64d",
                       AccountInfoInteger(ACCOUNT_LOGIN), InpMagicNumber);
  }


//+------------------------------------------------------------------+
//| Account-wide risk reservation mutex (multi-instance safety)      |
//| Cooperating SafeEA instances serialize the critical section      |
//| "read remaining risk budget -> size lots -> send order" through  |
//| an atomic compare-and-swap global variable, so two charts cannot |
//| both reserve the same remaining allowance. Stale takeover after  |
//| 15s recovers from crashes. Limitation: manual trades and other   |
//| EAs do not participate and cannot be bound by this mutex.        |
//+------------------------------------------------------------------+
// Timeout uses GetTickCount64(): monotonic milliseconds since system
// start (MQL5 reference), independent of server ticks/TimeCurrent,
// ulong so wraparound is not a practical concern; elapsed computed by
// unsigned subtraction. Lease timestamps use TimeLocal() (advances
// without market ticks), never TimeCurrent().
//
// Lease safety design (v4.2): the mutex is held ONLY for the bounded
// sizing/reservation critical section (no trade operation, no Sleep),
// then released BEFORE the order is sent. Protection during a slow
// synchronous trade operation comes from a per-instance risk
// RESERVATION (risk % + expiry) that other instances include in their
// budget. A blocking trade therefore cannot cause lock theft, and no
// heartbeat is needed inside the critical section.
bool AcquireRiskMutex()
  {
   if(IsTester())
      return true;
   if(StringLen(g_riskMutexKey) == 0)
      g_riskMutexKey = StringFormat("SAFEA45_RISKMUTEX_%I64d",
                                    AccountInfoInteger(ACCOUNT_LOGIN));
   if(!GlobalVariableCheck(g_riskMutexKey))
      GlobalVariableSet(g_riskMutexKey, 0.0);
   ulong startMs = GetTickCount64();
   while(true)
     {
      double current = GlobalVariableGet(g_riskMutexKey);
      long owner = LockOwner(current);
      datetime when = LockTime(current);
      if(owner == 0 || owner == g_instanceId ||
         TimeLocal() - when >= 10) // Bounded section: >10s means crashed
        {
         if(GlobalVariableSetOnCondition(g_riskMutexKey,
                                         EncodeLock(g_instanceId, TimeLocal()),
                                         current))
           {
            g_riskMutexHeld = true;
            g_riskMutexToken = 1 + (MathRand() % 2000000000);
            GlobalVariableSet(g_riskMutexKey + "_TOKEN",
                              (double)g_riskMutexToken);
            return true;
           }
        }
      if(GetTickCount64() - startMs >= 3000)
         return false; // Never proceed without protection
      Sleep(50);
     }
  }

void ReleaseRiskMutex()
  {
   if(IsTester() || !g_riskMutexHeld)
      return;
   double current = GlobalVariableGet(g_riskMutexKey);
   // Only the actual owner (instance + acquisition token) may release.
   if(LockOwner(current) == g_instanceId &&
      GlobalVariableCheck(g_riskMutexKey + "_TOKEN") &&
      (long)GlobalVariableGet(g_riskMutexKey + "_TOKEN") == g_riskMutexToken)
      GlobalVariableSetOnCondition(g_riskMutexKey, 0.0, current);
   g_riskMutexHeld = false;
   g_riskMutexToken = 0;
  }

string ReservationPrefix()
  {
   return StringFormat("SAFEA45_RES_%I64d_",
                       AccountInfoInteger(ACCOUNT_LOGIN));
  }

string OwnHeartbeatKey()
  {
   return StringFormat("SAFEA45_HB_%I64d_%I64d",
                       AccountInfoInteger(ACCOUNT_LOGIN), g_instanceId);
  }

void WriteOwnHeartbeat()
  {
   if(!IsTester())
      GlobalVariableSet(OwnHeartbeatKey(), (double)TimeLocal());
  }

// Reservation states: 1=pending execution, 2=uncertain outcome.
// A reservation is NEVER released merely because time passed. It is
// counted while its owner heartbeat is fresh, or while younger than
// 600s (pending) / 3600s (uncertain) even if the owner is blocked or
// crashed. After that it is treated as abandoned ONLY if no position
// or pending order with the reservation magic exists (reconciliation);
// if such exposure exists it is already counted as open risk.
void WriteOwnReservation(double riskPercent)
  {
   if(IsTester())
      return;
   string base = ReservationPrefix() + IntegerToString(g_instanceId);
   GlobalVariableSet(base + "_RISK", riskPercent);
   GlobalVariableSet(base + "_STATE", 1.0);
   GlobalVariableSet(base + "_MAGIC", (double)InpMagicNumber);
   GlobalVariableSet(base + "_BORN", (double)TimeLocal());
   GlobalVariableSet(base + "_GEN", (double)g_authorizedKillGen);
   WriteOwnHeartbeat();
  }

void MarkOwnReservationUncertain()
  {
   if(IsTester())
      return;
   string base = ReservationPrefix() + IntegerToString(g_instanceId);
   GlobalVariableSet(base + "_STATE", 2.0);
   JournalCsv("RESERVATION_UNCERTAIN", "execution outcome uncertain; risk held");
  }

void ClearOwnReservation()
  {
   if(IsTester())
      return;
   string base = ReservationPrefix() + IntegerToString(g_instanceId);
   if(GlobalVariableCheck(base + "_STATE") &&
      GlobalVariableGet(base + "_STATE") >= 2.0)
      return; // Uncertain outcome: hold risk until reconciliation
   GlobalVariableSet(base + "_RISK", 0.0);
   GlobalVariableSet(base + "_STATE", 0.0);
  }

bool MagicHasExposure(long magic)
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket > 0 && PositionGetInteger(POSITION_MAGIC) == magic)
         return true;
     }
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong ticket = OrderGetTicket(i);
      if(ticket > 0 && OrderGetInteger(ORDER_MAGIC) == magic)
         return true;
     }
   return false;
  }

double ReservedRiskPercentOthers()
  {
   if(IsTester())
      return 0.0;
   string prefix = ReservationPrefix();
   string ownBase = prefix + IntegerToString(g_instanceId);
   double total = 0.0;
   int count = GlobalVariablesTotal();
   for(int i = 0; i < count; i++)
     {
      string name = GlobalVariableName(i);
      if(StringFind(name, prefix) != 0)
         continue;
      if(StringFind(name, "_RISK") != StringLen(name) - 5)
         continue;
      string base = StringSubstr(name, 0, StringLen(name) - 5);
      if(base == ownBase)
         continue;
      double risk = GlobalVariableGet(name);
      if(risk <= 0 || risk > 5.0)
         continue;
      double state = GlobalVariableCheck(base + "_STATE")
                     ? GlobalVariableGet(base + "_STATE") : 1.0;
      if(state <= 0)
         continue;
      datetime born = GlobalVariableCheck(base + "_BORN")
                      ? (datetime)GlobalVariableGet(base + "_BORN") : TimeLocal();
      long age = (long)(TimeLocal() - born);
      string ownerId = StringSubstr(base, StringLen(prefix));
      string hbKey = StringFormat("SAFEA45_HB_%I64d_%s",
                                  AccountInfoInteger(ACCOUNT_LOGIN), ownerId);
      bool ownerAlive = GlobalVariableCheck(hbKey) &&
                        TimeLocal() - (datetime)GlobalVariableGet(hbKey) <= 30;
      long limit = (state >= 2.0) ? 3600 : 600;
      if(ownerAlive || age < limit)
        {
         total += risk;
         continue;
        }
      long magic = GlobalVariableCheck(base + "_MAGIC")
                   ? (long)GlobalVariableGet(base + "_MAGIC") : 0;
      if(magic != 0 && MagicHasExposure(magic))
         continue; // Already counted in open risk; do not double count
      // Owner dead, old, no exposure: abandoned after reconciliation.
     }
   return total;
  }


// Kill-switch synchronization: every instance polls the shared account
// kill variable (OnTick, OnTimer, and before every order via the gate),
// so a kill triggered on one chart stops entries on all charts.
string KillGenKey()
  {
   return StringFormat("SAFEA45_KILLGEN_%I64d",
                       AccountInfoInteger(ACCOUNT_LOGIN));
  }

long CurrentKillGen()
  {
   if(IsTester() || !GlobalVariableCheck(KillGenKey()))
      return 0;
   return (long)GlobalVariableGet(KillGenKey());
  }

// Authorization protocol: entry authorization (kill check + generation
// capture + reservation write) happens under the risk mutex. Kill
// activation also takes the mutex (best effort) before setting kill
// and bumping generation. Guarantee: no NEW authorization is granted
// after kill activation completes; an order authorized before kill may
// still fill and is then handled by emergency closing. A final
// Boolean check alone is NOT claimed to be atomic.
void ActivateKillSwitchShared()
  {
   bool locked = AcquireRiskMutex();
   if(!IsTester())
     {
      if(StringLen(g_killKey) > 0)
         GlobalVariableSet(g_killKey, 1.0);
      GlobalVariableSet(KillGenKey(), (double)(CurrentKillGen() + 1));
     }
   g_killSwitch = true;
   if(locked)
      ReleaseRiskMutex();
  }

void SyncKillSwitch()
  {
   if(IsTester() || g_killSwitch || StringLen(g_killKey) == 0)
      return;
   if(GlobalVariableCheck(g_killKey) && GlobalVariableGet(g_killKey) >= 1.0)
     {
      g_killSwitch = true;
      Notify("SafeEA: account-wide kill switch detected from another instance. Entries blocked; emergency close scope applies.");
      JournalCsv("KILL_SWITCH_SYNC", "activated by another instance");
     }
  }

bool SafetyGate(double atr, string &whyNot)
  {
   string why = "";
   if(!TradingAllowed(why))
     { whyNot = why; return false; }
   SyncKillSwitch(); // Shared-state check before every new order
   if(!g_dailyStatsValid)
     { whyNot = "Daily statistics unavailable (HistorySelect failed)"; return false; }
   if(g_killSwitch)
     { whyNot = "Kill switch active (max drawdown)"; return false; }
   if(IsFridayCloseTime())
     { whyNot = "Friday close time"; return false; }
   if(!InSession())
     { whyNot = "Outside trading session (server time): " + CurrentSessionName(); return false; }
   if(NearSessionEnd())
     { whyNot = "Too close to session end for a new entry"; return false; }

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(bid <= 0 || ask <= 0 || ask < bid)
     { whyNot = "Invalid bid/ask"; return false; }
   double spread = ask - bid;
   if(atr > 0 && InpMaxSpreadToAtrPercent > 0 &&
      spread > atr * InpMaxSpreadToAtrPercent / 100.0)
     {
      whyNot = StringFormat("Spread too wide: %.5f vs ATR %.5f", spread, atr);
      return false;
     }
   if(InpMaxSpreadPoints > 0 && spread > InpMaxSpreadPoints * _Point)
     { whyNot = "Spread above absolute point cap"; return false; }
   if(InpMaxTickAgeSeconds > 0 && !IsTester())
     {
      MqlTick tick;
      if(!SymbolInfoTick(_Symbol, tick) || tick.time <= 0 ||
         TimeCurrent() - tick.time > InpMaxTickAgeSeconds)
        { whyNot = "Stale/missing quote"; return false; }
     }
   if(atr > 0 && bid > 0)
     {
      double atrPercent = atr / bid * 100.0;
      if(InpMinAtrPercentOfPrice > 0 && atrPercent < InpMinAtrPercentOfPrice)
        { whyNot = StringFormat("Volatility too low: ATR %.3f%% of price", atrPercent); return false; }
      if(InpMaxAtrPercentOfPrice > 0 && atrPercent > InpMaxAtrPercentOfPrice)
        { whyNot = StringFormat("Volatility too high: ATR %.3f%% of price", atrPercent); return false; }
     }

   if(InpUseAtrRelativeFilter && atr > 0)
     {
      double atrBuf[];
      int copied = CopyBuffer(g_atrHandle, 0, 1, InpAtrAveragePeriod, atrBuf);
      if(copied < InpAtrAveragePeriod / 2)
        { whyNot = "ATR history insufficient for relative-volatility filter"; return false; }
      double sum = 0.0;
      for(int i = 0; i < copied; i++)
         sum += atrBuf[i];
      double avgAtr = (copied > 0 ? sum / copied : 0.0);
      if(avgAtr > 0)
        {
         double ratio = atr / avgAtr;
         if(ratio < InpAtrRelativeMinRatio || ratio > InpAtrRelativeMaxRatio)
           {
            whyNot = StringFormat("ATR relative volatility unsuitable: ratio %.2f (allowed %.2f-%.2f)",
                                  ratio, InpAtrRelativeMinRatio, InpAtrRelativeMaxRatio);
            return false;
           }
        }
     }

   RefreshDailyStats();

   if(InpMaxDailyLossPercent > 0 && DailyPLPercent() <= -InpMaxDailyLossPercent)
     {
      whyNot = StringFormat("Daily loss limit hit: %.2f%% (%.2f)", DailyPLPercent(), DailyPLMoney());
      // Alert flag persists across restarts for this date; the limit
      // itself is re-derived from deal history, so it cannot reset.
      bool alertAlready = g_dailyAlertSent;
      if(!IsTester() && StringLen(g_dailyAlertKey) > 0 &&
         GlobalVariableCheck(g_dailyAlertKey) &&
         (long)GlobalVariableGet(g_dailyAlertKey) == DateKey(StartOfDay(TimeCurrent())))
         alertAlready = true;
      if(!alertAlready)
        {
         Notify("SafeEA: daily loss limit hit, no new trades today. " + whyNot);
         JournalCsv("DAILY_LOSS_LIMIT", whyNot);
         g_dailyAlertSent = true;
         if(!IsTester() && StringLen(g_dailyAlertKey) > 0)
            GlobalVariableSet(g_dailyAlertKey, (double)DateKey(StartOfDay(TimeCurrent())));
         if(InpCloseAllOnDailyLimit)
            ClosePositionsByScope(InpDailyLimitCloseScope, "Daily loss limit");
        }
      return false;
     }
   bool profitLockStoredToday = !IsTester() && StringLen(g_profitAlertKey) > 0 &&
      GlobalVariableCheck(g_profitAlertKey) &&
      (long)GlobalVariableGet(g_profitAlertKey) == DateKey(StartOfDay(TimeCurrent()));
   g_profitLockActive = InpDailyProfitLockPercent > 0 &&
      (DailyPLPercent() >= InpDailyProfitLockPercent ||
       (InpProfitLockPersistent && profitLockStoredToday));
   if(g_profitLockActive)
     {
      whyNot = StringFormat("Daily profit lock %s: %.2f%% (%.2f)",
                            (InpProfitLockPersistent && profitLockStoredToday &&
                             DailyPLPercent() < InpDailyProfitLockPercent)
                            ? "active (persistent, threshold hit earlier today)"
                            : "reached",
                            DailyPLPercent(), DailyPLMoney());
      bool alertAlready = false;
      if(!IsTester() && StringLen(g_profitAlertKey) > 0 &&
         GlobalVariableCheck(g_profitAlertKey) &&
         (long)GlobalVariableGet(g_profitAlertKey) == DateKey(StartOfDay(TimeCurrent())))
         alertAlready = true;
      if(!alertAlready)
        {
         Notify("SafeEA: daily profit lock reached, no new trades today. " + whyNot);
         JournalCsv("DAILY_PROFIT_LOCK", whyNot);
         if(!IsTester() && StringLen(g_profitAlertKey) > 0)
            GlobalVariableSet(g_profitAlertKey, (double)DateKey(StartOfDay(TimeCurrent())));
         if(InpCloseAllOnProfitLock)
            ClosePositionsByScope(InpProfitLockCloseScope, "Daily profit lock");
        }
      return false;
     }
   if(InpMaxTradesPerDay > 0 && g_tradesToday >= InpMaxTradesPerDay)
     { whyNot = "Max trades per day reached"; return false; }
   if(CountOwnPositions() >= InpMaxOpenPositions)
     { whyNot = "Max open positions (symbol+magic) reached"; return false; }
   if(InpMaxOpenPositionsEaWide > 0 &&
      CountEaPositionsAllSymbols() >= InpMaxOpenPositionsEaWide)
     { whyNot = "Max open positions (EA magic, all symbols) reached"; return false; }
   if(InpMaxOpenPositionsAccount > 0 &&
      CountAccountPositionsForLimit() >= InpMaxOpenPositionsAccount)
     { whyNot = "Max open positions (account limit) reached"; return false; }
   if(InpSuspendAfterLossStreak > 0 &&
      g_consecutiveLosses >= InpSuspendAfterLossStreak &&
      g_lastLossTime > 0 &&
      TimeCurrent() - g_lastLossTime < InpLossStreakSuspendHours * 3600)
     {
      whyNot = StringFormat("Suspended after %d consecutive losses until %s",
                            g_consecutiveLosses,
                            TimeToString(g_lastLossTime + InpLossStreakSuspendHours * 3600,
                                         TIME_DATE|TIME_MINUTES));
      return false;
     }
   if(InpCooldownAfterLossMin > 0 && g_lastLossTime > 0 && g_consecutiveLosses > 0)
     {
      // Escalating cooldown: base, 2x, 4x... capped. Never increases risk.
      int shift = MathMin(g_consecutiveLosses - 1, 10);
      long cooldownMin = (long)InpCooldownAfterLossMin * (1 << shift);
      if(InpMaxCooldownMinutes > 0)
         cooldownMin = MathMin(cooldownMin, (long)InpMaxCooldownMinutes);
      g_cooldownUntil = g_lastLossTime + (datetime)(cooldownMin * 60);
      if(!IsTester())
         GlobalVariableSet(CooldownKey(), (double)g_cooldownUntil);
      if(TimeCurrent() < g_cooldownUntil)
        {
         whyNot = StringFormat("Cooldown after %d loss(es) until %s",
                               g_consecutiveLosses,
                               TimeToString(g_cooldownUntil, TIME_DATE|TIME_MINUTES));
         return false;
        }
     }
   if(g_cooldownUntil > TimeCurrent() && g_consecutiveLosses == 0)
     {
      whyNot = "Restored cooldown until " +
               TimeToString(g_cooldownUntil, TIME_DATE|TIME_MINUTES);
      return false;
     }
   if(OwnOpenRiskPercent() >= InpMaxTotalRiskPercent)
     { whyNot = "Total open risk limit reached"; return false; }

   if(PositionsTotal() > 0 && InpMinMarginLevelPercent > 0)
     {
      double marginLevel = AccountInfoDouble(ACCOUNT_MARGIN_LEVEL);
      if(marginLevel > 0 && marginLevel < InpMinMarginLevelPercent)
        { whyNot = StringFormat("Margin level too low: %.1f%%", marginLevel); return false; }
     }

   if(HighImpactNewsNearby())
     { whyNot = "High-impact news blackout"; return false; }

   g_lastGateReason = "OK";
   return true;
  }

//+------------------------------------------------------------------+
//| Signal (PLACEHOLDER - replace with your own tested rules)        |
//| Returns: +1 buy, -1 sell, 0 no trade. Closed candles only.       |
//+------------------------------------------------------------------+
int GetSignal()
  {
   double fast1, fast2, slow1, slow2;
   if(!GetBufferValue(g_fastEmaHandle, 1, fast1)) return 0;
   g_lastFastEma = fast1;
   if(!GetBufferValue(g_fastEmaHandle, 2, fast2)) return 0;
   if(!GetBufferValue(g_slowEmaHandle, 1, slow1)) return 0;
   g_lastSlowEma = slow1;
   double tmpVal;
   g_lastRsi = GetBufferValue(g_rsiHandle, 1, tmpVal) ? tmpVal : 0.0;
   g_lastAdx = GetBufferValue(g_adxHandle, 1, tmpVal) ? tmpVal : 0.0;
   if(!GetBufferValue(g_slowEmaHandle, 2, slow2)) return 0;

   int signal = 0;
   if(fast2 <= slow2 && fast1 > slow1)
      signal = 1;   // Bullish cross on last closed bar
   else if(fast2 >= slow2 && fast1 < slow1)
      signal = -1;  // Bearish cross on last closed bar
   else if(InpUsePullbackEntry)
     {
      // Trend continuation: aligned EMAs, bar 2 touched fast EMA,
      // bar 1 closed back in trend direction beyond fast EMA.
      double low2 = iLow(_Symbol, _Period, 2);
      double high2 = iHigh(_Symbol, _Period, 2);
      double close1 = iClose(_Symbol, _Period, 1);
      if(fast1 > slow1 && low2 <= fast2 && close1 > fast1)
         signal = 1;
      else if(fast1 < slow1 && high2 >= fast2 && close1 < fast1)
         signal = -1;
      else
         return 0;
     }
   else
      return 0;

   // Entry selectivity (optional, default off): require meaningful EMA
   // separation relative to ATR so marginal crosses in flat markets are
   // skipped. Must be A/B tested; do not assume it helps.
   double atrNow = 0.0;
   if(GetBufferValue(g_atrHandle, 1, atrNow) && atrNow > 0)
      g_lastEmaSeparationAtr = MathAbs(fast1 - slow1) / atrNow;
   if(InpMinEmaSeparationAtrFraction > 0 &&
      g_lastEmaSeparationAtr < InpMinEmaSeparationAtrFraction)
      return 0;

   if(InpUseHtfFilter)
     {
      double htfEma;
      if(!GetBufferValue(g_htfEmaHandle, 1, htfEma))
         return 0;
      double htfClose = iClose(_Symbol, InpHtfTimeframe, 1);
      if(htfClose <= 0)
         return 0;
      if(signal == 1 && htfClose < htfEma)
         return 0; // Do not buy against higher-timeframe trend
      if(signal == -1 && htfClose > htfEma)
         return 0; // Do not sell against higher-timeframe trend
     }

   if(InpRequireCandleConfirmation)
     {
      double open1 = iOpen(_Symbol, _Period, 1);
      double close1 = iClose(_Symbol, _Period, 1);
      if(open1 <= 0 || close1 <= 0)
         return 0;
      if(signal == 1 && !(close1 > open1 && close1 > slow1))
         return 0;
      if(signal == -1 && !(close1 < open1 && close1 < slow1))
         return 0;
     }

   if(InpUseRsiFilter)
     {
      double rsi = g_lastRsi;
      if(rsi <= 0)
         return 0;
      if(signal == 1 && (rsi < InpRsiBuyMin || rsi > InpRsiBuyMax))
         return 0;
      if(signal == -1 && (rsi < InpRsiSellMin || rsi > InpRsiSellMax))
         return 0;
     }

   if(InpUseAdxFilter)
     {
      double adx = g_lastAdx;
      if(adx <= 0)
         return 0;
      if(adx < InpAdxMinimum)
         return 0; // Weak/sideways market: crossover signals whipsaw here
     }

   // Weighted quality score (UNVERIFIED weights - validate OOS before
   // trusting): HTF 20, EMA separation 15, ADX 15, RSI zone 10,
   // ATR regime 10, spread/ATR 10, session 10, candle/structure 10.
   // v4.4.1: every component is MEASURED - no free points. In v4.4 the
   // HTF (20), ATR-regime (10) and session (10) components were awarded
   // almost automatically, so a 60 threshold was far weaker than it
   // looked. Weights/thresholds remain UNVERIFIED hypotheses.
   double score = 0.0;
   double atrScore = 0.0;
   GetBufferValue(g_atrHandle, 1, atrScore);
   // HTF alignment 0-20: 0 if HTF trend opposes the signal or data is
   // unavailable; 10 for alignment + up to 10 for HTF distance from
   // its EMA (in current-timeframe ATR units, capped at 2 ATR).
   double htfEmaScore;
   if(GetBufferValue(g_htfEmaHandle, 1, htfEmaScore))
     {
      double htfCloseScore = iClose(_Symbol, InpHtfTimeframe, 1);
      if(htfCloseScore > 0 &&
         ((signal == 1 && htfCloseScore > htfEmaScore) ||
          (signal == -1 && htfCloseScore < htfEmaScore)))
        {
         score += 10.0;
         if(atrScore > 0)
            score += MathMin(10.0, MathAbs(htfCloseScore - htfEmaScore)
                                   / atrScore * 5.0);
        }
     }
   if(atrScore > 0)
      score += MathMin(15.0, MathAbs(fast1 - slow1) / atrScore * 50.0);
   score += MathMin(15.0, MathMax(0.0, (g_lastAdx - 15.0) / 25.0 * 15.0));
   if(signal == 1 && g_lastRsi >= 50 && g_lastRsi <= 70) score += 10.0;
   if(signal == -1 && g_lastRsi <= 50 && g_lastRsi >= 30) score += 10.0;
   // ATR regime 0-10: current ATR vs its recent average. Full points
   // in a normal volatility band, partial at the edges, none when
   // volatility is abnormally low/high or the average is unavailable.
   if(atrScore > 0 && InpAtrAveragePeriod >= 10)
     {
      double atrBufScore[];
      int copiedScore = CopyBuffer(g_atrHandle, 0, 1,
                                   InpAtrAveragePeriod, atrBufScore);
      if(copiedScore > 0)
        {
         double sumScore = 0.0;
         for(int i = 0; i < copiedScore; i++) sumScore += atrBufScore[i];
         double avgAtrScore = sumScore / copiedScore;
         if(avgAtrScore > 0)
           {
            double atrRatio = atrScore / avgAtrScore;
            if(atrRatio >= 0.8 && atrRatio <= 1.5) score += 10.0;
            else if(atrRatio >= 0.6 && atrRatio <= 2.0) score += 5.0;
           }
        }
     }
   double spreadNow = SymbolInfoDouble(_Symbol, SYMBOL_ASK) -
                      SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(atrScore > 0 && spreadNow <= 0.15 * atrScore) score += 10.0;
   else if(atrScore > 0 && spreadNow <= 0.30 * atrScore) score += 5.0;
   // Session liquidity 0-10 (the safety gate already blocks
   // off-session entries, so flat in-session points were free):
   // Overlap 10, London/New York 7, other permitted session 4.
   string sessionNow = CurrentSessionName();
   if(StringFind(sessionNow, "Overlap") >= 0) score += 10.0;
   else if(StringFind(sessionNow, "London") >= 0 ||
           StringFind(sessionNow, "NewYork") >= 0) score += 7.0;
   else if(InSession()) score += 4.0;
   double open1s = iOpen(_Symbol, _Period, 1);
   double close1s = iClose(_Symbol, _Period, 1);
   if((signal == 1 && close1s > open1s) ||
      (signal == -1 && close1s < open1s)) score += 10.0;
   g_lastQualityScore = score;
   if(InpUseQualityScore && score < InpMinQualityScore)
     {
      LogMsg(StringFormat("Setup rejected by quality score %.0f < %.0f",
                          score, InpMinQualityScore));
      return 0;
     }
   return signal;
  }

// Optional retest entry: after a crossover, wait for a pullback to the
// fast EMA and a close back in the signal direction. Experimental -
// A/B test against immediate entry; do not assume it is better.

// Pending-retest persistence (validated on restore; tester excluded).
string PendingKey(const string suffix)
  {
   return StringFormat("SAFEA22_PEND_%I64d_%s_%I64d_%d_%s",
                       AccountInfoInteger(ACCOUNT_LOGIN), _Symbol,
                       InpMagicNumber, (int)_Period, suffix);
  }

void SavePendingRetest()
  {
   if(IsTester())
      return;
   GlobalVariableSet(PendingKey("SIG"), (double)g_pendingSignal);
   GlobalVariableSet(PendingKey("BARS"), (double)g_pendingBarsLeft);
   GlobalVariableSet(PendingKey("TIME"), (double)g_pendingBarTime);
  }

void ClearPendingRetest()
  {
   g_pendingSignal = 0;
   g_pendingBarsLeft = 0;
   g_pendingBarTime = 0;
   if(IsTester())
      return;
   GlobalVariableSet(PendingKey("SIG"), 0.0);
   GlobalVariableSet(PendingKey("BARS"), 0.0);
   GlobalVariableSet(PendingKey("TIME"), 0.0);
  }

void RestorePendingRetest()
  {
   if(IsTester() || !InpUseRetestEntry)
      return;
   if(!GlobalVariableCheck(PendingKey("SIG")))
      return;
   int sig = (int)GlobalVariableGet(PendingKey("SIG"));
   int bars = (int)GlobalVariableGet(PendingKey("BARS"));
   datetime when = (datetime)GlobalVariableGet(PendingKey("TIME"));
   long maxAge = (long)(InpRetestExpiryBars + 2) * PeriodSeconds(_Period) + 3600;
   bool valid = (sig == 1 || sig == -1) &&
                bars >= 1 && bars <= InpRetestExpiryBars &&
                when > 0 && when <= TimeCurrent() &&
                TimeCurrent() - when <= maxAge;
   if(!valid)
     {
      if(sig != 0)
         LogMsg("Discarding stale/invalid saved pending retest state.");
      ClearPendingRetest();
      return;
     }
   g_pendingSignal = sig;
   g_pendingBarsLeft = bars;
   g_pendingBarTime = when;
   LogMsg(StringFormat("Restored pending retest: signal=%d barsLeft=%d saved=%s",
                       sig, bars, TimeToString(when)));
  }

int EntrySignalWithRetest(int rawSignal, double atr)
  {
   if(!InpUseRetestEntry)
      return rawSignal;

   if(g_pendingSignal != 0)
     {
      if(rawSignal != 0 && rawSignal != g_pendingSignal)
        {
         LogMsg("Retest pending cancelled by opposite crossover.");
         ClearPendingRetest();
        }
      else
        {
         double fast1, slow1;
         double high1 = iHigh(_Symbol, _Period, 1);
         double low1 = iLow(_Symbol, _Period, 1);
         double close1 = iClose(_Symbol, _Period, 1);
         if(GetBufferValue(g_fastEmaHandle, 1, fast1) &&
            GetBufferValue(g_slowEmaHandle, 1, slow1) &&
            high1 > 0 && low1 > 0 && close1 > 0 && atr > 0)
           {
            bool invalidated = (g_pendingSignal == 1 && close1 < slow1) ||
                               (g_pendingSignal == -1 && close1 > slow1);
            bool retested = false;
            if(g_pendingSignal == 1)
               retested = (low1 <= fast1 + atr * InpRetestToleranceAtr && close1 > fast1);
            else
               retested = (high1 >= fast1 - atr * InpRetestToleranceAtr && close1 < fast1);
            if(retested && !invalidated)
              {
               int confirmed = g_pendingSignal;
               ClearPendingRetest();
               LogMsg("Retest entry confirmed.");
               return confirmed;
              }
            if(invalidated)
              {
               LogMsg("Retest pending invalidated (close beyond slow EMA).");
               ClearPendingRetest();
               return 0;
              }
           }
         g_pendingBarsLeft--;
         if(g_pendingBarsLeft <= 0)
           {
            LogMsg("Retest pending expired.");
            ClearPendingRetest();
            return 0;
           }
         SavePendingRetest();
         return 0;
        }
     }

   if(rawSignal != 0)
     {
      g_pendingSignal = rawSignal;
      g_pendingBarsLeft = InpRetestExpiryBars;
      g_pendingBarTime = iTime(_Symbol, _Period, 1);
      SavePendingRetest();
      LogMsg(StringFormat("Crossover signal stored; waiting up to %d bars for retest.",
                          InpRetestExpiryBars));
   }
   return 0;
  }

//+------------------------------------------------------------------+
//| Risk engine: position size from stop distance                    |
//+------------------------------------------------------------------+
double RiskMultiplier()
  {
   if(!InpReduceRiskAfterLosses)
      return 1.0;
   if(g_consecutiveLosses >= 3)
      return 0.25;
   if(g_consecutiveLosses == 2)
      return 0.5;
   return 1.0;
  }

bool CalculateLotSize(double slDistance, ENUM_ORDER_TYPE orderType,
                      double entryPrice, double &lots, string &whyNot)
  {
   double equity   = AccountInfoDouble(ACCOUNT_EQUITY);
   double tickVal  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tickVal <= 0)
      tickVal = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(equity <= 0 || tickVal <= 0 || tickSize <= 0 || slDistance <= 0 || entryPrice <= 0)
     { whyNot = "Invalid equity/tick value/stop distance/entry"; return false; }

   double riskPercent = InpRiskPercentPerTrade * RiskMultiplier();
   double remainingRisk = InpMaxTotalRiskPercent - OwnOpenRiskPercent()
                         - ReservedRiskPercentOthers();
   if(remainingRisk <= 0)
     { whyNot = "No remaining total-risk budget"; return false; }
   if(riskPercent > remainingRisk)
      riskPercent = remainingRisk;
   double riskMoney = equity * riskPercent / 100.0;

   // Loss per lot measured two independent ways; use the LARGER.
   double lossPerLotTicks = (slDistance / tickSize) * tickVal;
   double slPrice = (orderType == ORDER_TYPE_BUY) ? entryPrice - slDistance
                                                  : entryPrice + slDistance;
   double minVol = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double testVol = (minVol > 0 ? minVol : 0.01);
   double calcProfit = 0.0;
   if(!OrderCalcProfit(orderType, _Symbol, testVol, entryPrice, slPrice, calcProfit) ||
      calcProfit >= 0)
     {
      whyNot = StringFormat("OrderCalcProfit validation failed (profit=%.2f, error %d)",
                            calcProfit, GetLastError());
      return false; // Fail closed: do not guess lot size
     }
   double lossPerLotCalc = -calcProfit / testVol;
   double lossPerLot = MathMax(lossPerLotTicks, lossPerLotCalc)
                     + InpEstimatedCommissionPerLot;
   if(lossPerLot <= 0)
     { whyNot = "Invalid loss-per-lot"; return false; }
   if(lossPerLotCalc > lossPerLotTicks * 1.10)
      LogMsg(StringFormat("Lot-size cross-check: OrderCalcProfit loss/lot %.2f > tick-value %.2f; using larger",
                          lossPerLotCalc, lossPerLotTicks));

   lots = NormalizeVolumeDown(riskMoney / lossPerLot);
   if(lots < minVol)
     {
      if(!InpAllowMinLotOverRisk)
        {
         whyNot = StringFormat(
            "Min lot %.2f would risk more than %.2f%% (stop too wide or account too small); skipping",
            minVol, riskPercent);
         return false;
        }
      lots = minVol;
     }

   // Re-validate expected loss after volume normalization.
   double finalProfit = 0.0;
   if(!OrderCalcProfit(orderType, _Symbol, lots, entryPrice, slPrice, finalProfit) ||
      finalProfit >= 0)
     { whyNot = "Final OrderCalcProfit validation failed"; return false; }
   double estimatedLoss = -finalProfit + InpEstimatedCommissionPerLot * lots;
   if(estimatedLoss > riskMoney * 1.02 && !InpAllowMinLotOverRisk)
     {
      lots = NormalizeVolumeDown(lots * riskMoney / estimatedLoss);
      if(lots < minVol)
        {
         whyNot = StringFormat("Validated loss %.2f exceeds risk budget %.2f at min lot; skipping",
                               estimatedLoss, riskMoney);
         return false;
        }
      if(!OrderCalcProfit(orderType, _Symbol, lots, entryPrice, slPrice, finalProfit) ||
         finalProfit >= 0 ||
         -finalProfit + InpEstimatedCommissionPerLot * lots > riskMoney * 1.02)
        { whyNot = "Lot size still exceeds validated risk budget; skipping"; return false; }
      estimatedLoss = -finalProfit + InpEstimatedCommissionPerLot * lots;
     }
   g_lastPlannedRiskMoney = estimatedLoss;
   g_lastPlannedLots = lots;
   LogMsg(StringFormat("Risk sizing: risk=%.2f%% budget=%.2f lots=%.2f estimatedLoss=%.2f",
                       riskPercent, riskMoney, lots, estimatedLoss));

   double margin = 0.0;
   if(!OrderCalcMargin(orderType, _Symbol, lots, entryPrice, margin))
     { whyNot = "OrderCalcMargin failed"; return false; }
   double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   if(margin * 1.2 > freeMargin)
     {
      whyNot = StringFormat("Not enough free margin: need %.2f (with buffer), free %.2f",
                            margin * 1.2, freeMargin);
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| Execution with retcode verification + bounded retry              |
//+------------------------------------------------------------------+
string InitialAtrKey(ulong posId)
  {
   return StringFormat("SAFEA30_ATR_%I64d_%I64d",
                       AccountInfoInteger(ACCOUNT_LOGIN), (long)posId);
  }

string RiskDistanceKey(ulong posId)
  {
   return StringFormat("SAFEA22_R_%I64d_%I64d",
                       AccountInfoInteger(ACCOUNT_LOGIN), (long)posId);
  }

bool OpenTrade(int signal, double atr)
  {
   bool result = OpenTradeLocked(signal, atr);
   ClearOwnReservation(); // Position (if opened) now counts in open risk
   return result;
  }

bool OpenTradeLocked(int signal, double atr)
  {
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double slDistance = atr * InpStopLossAtrMult;
   double tpDistance = atr * InpTakeProfitAtrMult;

   if(bid <= 0 || ask <= 0 || ask < bid)
     {
      LogMsg("OpenTrade aborted: invalid bid/ask.");
      return false;
     }
   // Respect broker minimum stop distance; widen BEFORE sizing lots.
   double minDistance = MinStopDistance(_Symbol, true) + (ask - bid);
   if(slDistance < minDistance)
      slDistance = minDistance;
   if(tpDistance < minDistance)
      tpDistance = minDistance;

   ENUM_ORDER_TYPE orderType = (signal > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   double entry = (signal > 0 ? ask : bid);

   double lots = 0.0;
   string whyNot = "";
   double sizingDistance = slDistance + InpSlippageAllowancePoints * _Point;
   if(!AcquireRiskMutex())
     {
      LogMsg("Entry skipped: another SafeEA instance is reserving account risk (mutex timeout).");
      JournalCsv("ENTRY_BLOCKED_MUTEX", "risk reservation timeout");
      return false;
     }
   SyncKillSwitch(); // Recheck shared kill state after acquiring mutex
   g_authorizedKillGen = CurrentKillGen();
   if(g_killSwitch)
     {
      ReleaseRiskMutex();
      LogMsg("Entry aborted: kill switch active after mutex acquisition.");
      return false;
     }
   bool sized = CalculateLotSize(sizingDistance, orderType, entry, lots, whyNot);
   if(sized)
     {
      double equityNow = AccountInfoDouble(ACCOUNT_EQUITY);
      WriteOwnReservation(equityNow > 0
                          ? g_lastPlannedRiskMoney / equityNow * 100.0 : 0.0);
     }
   ReleaseRiskMutex(); // Reservation protects budget during execution
   if(!sized)
     {
      LogMsg("Trade skipped by risk engine: " + whyNot);
      return false;
     }

   double sizedEntry = entry;
   for(int attempt = 0; attempt <= InpMaxOrderRetries; attempt++)
     {
      bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      if(bid <= 0 || ask <= 0 || ask < bid)
        {
         LogMsg("Order attempt aborted: invalid bid/ask on retry.");
         return false;
        }
      entry = (signal > 0 ? ask : bid);
      // Material price move since sizing: recalculate lots so expected
      // monetary loss, remaining account-wide risk budget and margin are
      // all revalidated at the actual retry price (CalculateLotSize
      // checks all three). SL/TP distances are rebuilt from the new
      // entry below and revalidated by ValidateStops every attempt.
      if(attempt > 0 && MathAbs(entry - sizedEntry) >
                         MathMax(0.0, InpRetryRecalcThresholdAtr) * atr)
        {
         string recalcWhy = "";
         double newLots = 0.0;
         if(!AcquireRiskMutex())
           {
            LogMsg("Retry aborted: risk mutex timeout.");
            return false;
           }
         SyncKillSwitch();
         bool recalcOk = !g_killSwitch &&
            CalculateLotSize(sizingDistance, orderType, entry, newLots, recalcWhy);
         if(recalcOk)
           {
            double equityNow = AccountInfoDouble(ACCOUNT_EQUITY);
            WriteOwnReservation(equityNow > 0
                                ? g_lastPlannedRiskMoney / equityNow * 100.0 : 0.0);
           }
         ReleaseRiskMutex();
         if(!recalcOk)
           {
            LogMsg("Retry aborted by risk engine after price move: " + recalcWhy);
            JournalCsv("ORDER_BLOCKED_RETRY_RISK", recalcWhy);
            return false;
           }
         LogMsg(StringFormat("Retry entry moved %.5f -> %.5f: lots recalculated %.2f -> %.2f",
                             sizedEntry, entry, lots, newLots));
         lots = newLots;
         sizedEntry = entry;
        }
      double sl = NormalizeStopPrice(signal > 0 ? entry - slDistance : entry + slDistance,
                                     signal > 0, true);
      double tp = NormalizeStopPrice(signal > 0 ? entry + tpDistance : entry - tpDistance,
                                     signal > 0, false);
      string stopWhy = "";
      if(!ValidateStops(_Symbol, signal > 0, sl, tp, false, stopWhy))
        {
         LogMsg("Order not sent, stop validation failed: " + stopWhy);
         JournalCsv("ORDER_BLOCKED_STOPS", stopWhy);
         return false;
        }

      SyncKillSwitch(); // Final check immediately before submission
      if(g_killSwitch || CurrentKillGen() != g_authorizedKillGen)
        {
         LogMsg("Order aborted: kill switch activated before submission.");
         JournalCsv("ORDER_ABORTED_KILL", "kill switch before submission");
         return false;
        }
      bool sent = false;
      if(signal > 0)
         sent = trade.Buy(lots, _Symbol, entry, sl, tp, InpTradeComment);
      else
         sent = trade.Sell(lots, _Symbol, entry, sl, tp, InpTradeComment);

      uint retcode = trade.ResultRetcode();
      LogMsg(StringFormat(
         "Order attempt %d: %s lots=%.2f entry=%.5f SL=%.5f TP=%.5f sent=%s retcode=%u %s",
         attempt + 1, (signal > 0 ? "BUY" : "SELL"), lots, entry, sl, tp,
         (sent ? "true" : "false"), retcode, trade.ResultRetcodeDescription()));

      if(sent && (retcode == TRADE_RETCODE_DONE || retcode == TRADE_RETCODE_DONE_PARTIAL))
        {
         JournalCsv("ORDER_FILLED", StringFormat(
            "%s lots=%.2f entry=%.5f SL=%.5f TP=%.5f plannedRisk=%.2f spreadPts=%.0f ATR=%.5f fastEMA=%.5f slowEMA=%.5f RSI=%.1f ADX=%.1f retcode=%u",
            (signal > 0 ? "BUY" : "SELL"), lots, entry, sl, tp,
            g_lastPlannedRiskMoney,
            (SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID)) / _Point,
            atr, g_lastFastEma, g_lastSlowEma, g_lastRsi, g_lastAdx, retcode));
         ulong dealTicket = trade.ResultDeal();
         if(dealTicket > 0 && HistoryDealSelect(dealTicket))
           {
            ulong posId = (ulong)HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
            if(posId > 0)
              {
               GlobalVariableSet(RiskDistanceKey(posId), slDistance);
               GlobalVariableSet(InitialAtrKey(posId), atr);
              }
           }
         if(retcode == TRADE_RETCODE_DONE_PARTIAL)
            Notify("SafeEA WARNING: order partially filled. Check position size.");
         return true;
        }

      // Retry ONLY transient price errors, with a fresh quote.
      if(retcode == TRADE_RETCODE_REQUOTE ||
         retcode == TRADE_RETCODE_PRICE_CHANGED ||
         retcode == TRADE_RETCODE_PRICE_OFF)
        {
         Sleep(300);
         continue;
        }
      // Any other error (invalid stops, no money, market closed, etc.):
      // do not blindly retry. Fix the cause first.
      if(retcode == TRADE_RETCODE_TIMEOUT ||
         retcode == TRADE_RETCODE_CONNECTION)
         MarkOwnReservationUncertain();
      Notify(StringFormat("SafeEA order rejected: retcode=%u %s",
                          retcode, trade.ResultRetcodeDescription()));
      return false;
     }
   LogMsg("Order failed after retries (price kept changing).");
   return false;
  }

//+------------------------------------------------------------------+
//| Trade management: break-even, trailing, partial TP, time exit    |
//+------------------------------------------------------------------+
void ManagePositions(double atr)
  {
   if(atr <= 0)
      return;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   long stopsLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   long freezeLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL);
   // SL modifications must respect BOTH stops level and freeze level.
   double minDistance = MathMax(stopsLevel, freezeLevel) * _Point;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol ||
         PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;

      long   type      = PositionGetInteger(POSITION_TYPE);
      double entry     = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl        = PositionGetDouble(POSITION_SL);
      double tp        = PositionGetDouble(POSITION_TP);
      double volume    = PositionGetDouble(POSITION_VOLUME);
      datetime openTime = (datetime)PositionGetInteger(POSITION_TIME);
      bool   isBuy     = (type == POSITION_TYPE_BUY);
      double profitDist = isBuy ? (bid - entry) : (entry - ask);

      // Time exit: actual chart bars since entry (iBarShift), not an
      // elapsed-seconds estimate that breaks over weekends/gaps.
      if(InpMaxBarsInTrade > 0)
        {
         int barsHeld = iBarShift(_Symbol, _Period, openTime, false);
         if(barsHeld < 0 && PeriodSeconds(_Period) > 0)
            barsHeld = (int)((TimeCurrent() - openTime) / PeriodSeconds(_Period));
         if(barsHeld >= InpMaxBarsInTrade)
           {
            LogMsg(StringFormat("Time exit ticket=%I64u after %d bars", ticket, barsHeld));
            ClosePositionChecked(ticket, "Time exit");
            continue;
           }
        }

      // Winner protection: do not let BE/trailing/partial react to
      // noise in the first seconds. Server SL/TP and time exit above
      // remain active during the minimum-hold window.
      if(InpMinHoldSecondsBeforeManage > 0 &&
         TimeCurrent() - openTime < InpMinHoldSecondsBeforeManage)
         continue;
      // Structure exit (optional): close if last closed bar breaks
      // the prior 5-bar swing against the position.
      if(InpUseStructureExit && profitDist > 0)
        {
         int lowShift = iLowest(_Symbol, _Period, MODE_LOW, 5, 2);
         int highShift = iHighest(_Symbol, _Period, MODE_HIGH, 5, 2);
         double swingLow = (lowShift >= 0) ? iLow(_Symbol, _Period, lowShift) : 0.0;
         double swingHigh = (highShift >= 0) ? iHigh(_Symbol, _Period, highShift) : 0.0;
         double close1x = iClose(_Symbol, _Period, 1);
         // Guard: a failed swing lookup returns shift -1 / price 0, which
         // must never be read as a structure break (close > 0 is always
         // true and would falsely exit a profitable sell).
         if(close1x > 0 &&
            ((isBuy && swingLow > 0 && close1x < swingLow) ||
             (!isBuy && swingHigh > 0 && close1x > swingHigh)))
           {
            LogMsg(StringFormat("Structure exit ticket=%I64u", ticket));
            ClosePositionChecked(ticket, "Structure exit");
            continue;
           }
        }
      // Management ATR: current by default; optionally the ATR at entry
      // (persisted), so volatility expansion cannot delay break-even.
      double mgmtAtr = atr;
      ulong posIdMgmt = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      if(InpUseInitialAtrForManagement &&
         GlobalVariableCheck(InitialAtrKey(posIdMgmt)))
        {
         double savedAtr = GlobalVariableGet(InitialAtrKey(posIdMgmt));
         if(savedAtr > 0 && savedAtr < entry * 0.5)
            mgmtAtr = savedAtr;
        }

      // Partial take-profit, once per position.
      if(InpUsePartialTakeProfit && profitDist >= mgmtAtr * InpPartialTriggerAtr)
        {
         ulong posId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
         string key = "SAFEA_P_" + IntegerToString((long)posId);
         // Partial policy: state 1=done, 2=severe underfill (<50% of
         // requested) allowing ONE recovery attempt after 60s. This
         // prevents repeated excessive closing while not abandoning a
         // badly underfilled partial forever.
         double partialState = GlobalVariableCheck(key)
                               ? GlobalVariableGet(key) : 0.0;
         string partialTimeKey = key + "_T";
         bool partialRetryDue = (partialState == 2.0 &&
            GlobalVariableCheck(partialTimeKey) &&
            TimeCurrent() - (datetime)GlobalVariableGet(partialTimeKey) >= 60);
         if(partialState == 0.0 || partialRetryDue)
           {
            double closeVol = NormalizeVolumeDown(volume * InpPartialClosePercent / 100.0);
            double minVol = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
            // Volume-step/minimum validation is inside NormalizeVolumeDown
            // plus the remaining-volume check here; freeze level: do not
            // attempt a partial close while price is inside the freeze
            // zone of the existing SL/TP.
            // A buy position closes at bid, a sell position at ask.
            double execPrice = isBuy ? bid : ask;
            bool inFreezeZone = (sl > 0 && MathAbs(execPrice - sl) < minDistance) ||
                                (tp > 0 && MathAbs(execPrice - tp) < minDistance);
            if(closeVol >= minVol && (volume - closeVol) >= minVol && !inFreezeZone)
              {
               if(PartialCloseChecked(ticket, closeVol))
                 {
                  if(g_lastPartialActualClosed >= closeVol * 0.5 ||
                     partialState == 2.0)
                     GlobalVariableSet(key, 1.0); // Done (or recovery used)
                  else
                    {
                     GlobalVariableSet(key, 2.0);
                     GlobalVariableSet(partialTimeKey, (double)TimeCurrent());
                     LogMsg("Partial severely underfilled; one recovery attempt allowed after 60s.");
                    }
                 }
              }
           }
        }

      // Desired new stop loss from break-even and/or trailing.
      double desiredSL = sl;
      double oneR = atr * InpStopLossAtrMult;
      ulong posIdForR = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      string rKey = RiskDistanceKey(posIdForR);
      if(GlobalVariableCheck(rKey))
        {
         double savedR = GlobalVariableGet(rKey);
         // Sanity: a real initial SL distance is positive and far below
         // the instrument price. Corrupt/stale values fall back to ATR.
         if(savedR > 0 && savedR < entry * 0.5)
            oneR = savedR;
         else
            LogMsg(StringFormat("Ignoring implausible saved 1R=%.5f for position %I64u; using ATR estimate.", savedR, posIdForR));
        }
      double beTriggerDist = (InpBreakEvenMode == 1)
                             ? oneR * InpBreakEvenTriggerR
                             : atr * InpBreakEvenTriggerAtr;
      if(InpUseBreakEven && profitDist >= beTriggerDist)
        {
         double beSL = isBuy ? entry + mgmtAtr * InpBreakEvenOffsetAtr
                             : entry - mgmtAtr * InpBreakEvenOffsetAtr;
         if(isBuy)
            desiredSL = MathMax(desiredSL, beSL);
         else
            desiredSL = (desiredSL == 0 ? beSL : MathMin(desiredSL, beSL));
        }
      double trailStart = atr * InpTrailingStartAtr;
      double trailDistance = atr * InpTrailingDistanceAtr;
      if(InpTrailingMode == 1)
        {
         trailStart *= 1.25;
         trailDistance *= 1.5;
        }
      if(InpUseAtrTrailing && profitDist >= trailStart)
        {
         double trailSL;
         if(InpTrailingMode == 2)
           {
            double fastEma;
            if(!GetBufferValue(g_fastEmaHandle, 1, fastEma))
               fastEma = isBuy ? bid - trailDistance : ask + trailDistance;
            trailSL = isBuy ? fastEma - atr * 0.25 : fastEma + atr * 0.25;
           }
         else
            trailSL = isBuy ? bid - trailDistance : ask + trailDistance;
         if(isBuy)
            desiredSL = MathMax(desiredSL, trailSL);
         else
            desiredSL = (desiredSL == 0 ? trailSL : MathMin(desiredSL, trailSL));
        }

      desiredSL = NormalizeStopPrice(desiredSL, isBuy, true);
      // Only move SL in the profit direction, by a meaningful amount,
      // and respect the broker stops level.
      double minMove = atr * MathMax(0.0, InpMinSlModifyAtrFraction); // Anti-spam: ignore tiny SL improvements
      bool shouldModify = false;
      if(isBuy && desiredSL > sl + minMove && desiredSL < bid - minDistance)
         shouldModify = true;
      if(!isBuy && (sl == 0 || desiredSL < sl - minMove) && desiredSL > ask + minDistance)
         shouldModify = true;

      if(shouldModify)
        {
         string stopWhy = "";
         if(!ValidateStops(_Symbol, isBuy, desiredSL, tp, true, stopWhy))
            LogMsg(StringFormat("SL modify skipped ticket=%I64u: %s", ticket, stopWhy));
         else
            ModifyPositionChecked(ticket, desiredSL, tp);
        }
     }
  }

//+------------------------------------------------------------------+
//| Kill switch + dashboard                                          |
//+------------------------------------------------------------------+
void UpdateKillSwitch()
  {
   // Deposit/withdrawal adjustment: a balance change not explained by
   // recent trading cash effects is an external flow; shift the equity
   // peak by the same amount so deposits do not fake new highs and
   // withdrawals do not fake drawdown.
   double balanceNow = AccountInfoDouble(ACCOUNT_BALANCE);
   if(g_lastKnownBalance > 0 && MathAbs(balanceNow - g_lastKnownBalance) > 0.01)
     {
      double tradingCash = 0.0;
      datetime flowFrom = (g_lastFlowCheckTime > 0)
                          ? g_lastFlowCheckTime : TimeCurrent() - 300;
      if(HistorySelect(flowFrom, TimeCurrent()))
         for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
           {
            ulong deal = HistoryDealGetTicket(i);
            if(deal == 0)
               continue;
            long dealType = HistoryDealGetInteger(deal, DEAL_TYPE);
            if(dealType == DEAL_TYPE_BUY || dealType == DEAL_TYPE_SELL ||
               !IsDepositLikeDeal(dealType))
               tradingCash += DealCashEffect(deal);
           }
      double externalFlow = (balanceNow - g_lastKnownBalance) - tradingCash;
      if(MathAbs(externalFlow) > 0.01 && g_peakEquity > 0)
        {
         g_peakEquity = MathMax(0.0, g_peakEquity + externalFlow);
         if(!IsTester() && StringLen(g_peakKey) > 0)
            GlobalVariableSet(g_peakKey, g_peakEquity);
         LogMsg(StringFormat("External balance flow %.2f detected; equity peak adjusted to %.2f",
                             externalFlow, g_peakEquity));
        }
     }
   g_lastKnownBalance = balanceNow;
   g_lastFlowCheckTime = TimeCurrent();
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(equity > g_peakEquity)
     {
      g_peakEquity = equity;
      if(!IsTester() && StringLen(g_peakKey) > 0)
         GlobalVariableSet(g_peakKey, g_peakEquity);
     }
   if(g_killSwitch)
     {
      // Keep trying to flatten if the first close attempt failed,
      // but throttle retries to once every 10 seconds.
      static ulong lastCloseRetry = 0;
      if(InpCloseAllOnKillSwitch &&
         CountPositionsByScope(InpKillSwitchCloseScope) > 0 &&
         GetTickCount64() - lastCloseRetry >= 10000)
        {
         lastCloseRetry = GetTickCount64();
         ClosePositionsByScope(InpKillSwitchCloseScope, "Kill switch retry");
        }
      return;
     }
   if(InpMaxDrawdownPercent <= 0 || g_peakEquity <= 0)
      return;
   double ddPercent = (g_peakEquity - equity) / g_peakEquity * 100.0;
   if(ddPercent >= InpMaxDrawdownPercent)
     {
      ActivateKillSwitchShared(); // Mutex-coordinated, generation bumped
      JournalCsv("KILL_SWITCH", StringFormat("drawdown=%.2f%% limit=%.2f%%",
                                             ddPercent, InpMaxDrawdownPercent));
      if(!g_killAlertSent)
        {
         Notify(StringFormat(
            "SafeEA KILL SWITCH: drawdown %.2f%% reached limit %.2f%%. EA stopped. Review before restarting.",
            ddPercent, InpMaxDrawdownPercent));
         g_killAlertSent = true;
        }
      if(InpCloseAllOnKillSwitch)
         ClosePositionsByScope(InpKillSwitchCloseScope, "Kill switch: max drawdown");
     }
  }


// Daily-loss / profit-lock emergency closing must keep attempting
// eligible closes until the configured scope is actually flat, not
// only on the first alert (v4.0 bug). Throttled to every 10s; the
// per-ticket close throttle also applies.
void UpdateDailyLockCloses()
  {
   static ulong lastAttempt = 0;
   if(GetTickCount64() - lastAttempt < 10000)
      return;
   bool dailyHit = InpMaxDailyLossPercent > 0 &&
                   DailyPLPercent() <= -InpMaxDailyLossPercent;
   if(dailyHit && InpCloseAllOnDailyLimit &&
      CountPositionsByScope(InpDailyLimitCloseScope) > 0)
     {
      lastAttempt = GetTickCount64();
      ClosePositionsByScope(InpDailyLimitCloseScope, "Daily loss limit retry");
      return;
     }
   if(g_profitLockActive && InpCloseAllOnProfitLock &&
      CountPositionsByScope(InpProfitLockCloseScope) > 0)
     {
      lastAttempt = GetTickCount64();
      ClosePositionsByScope(InpProfitLockCloseScope, "Daily profit lock retry");
     }
  }

void ShowDashboard()
  {
   if(!InpShowDashboard || IsTester())
      return;
   if(TimeLocal() - g_lastDashboard < 1)
      return;
   g_lastDashboard = TimeLocal();
   // Refresh realized P/L / trades-today too (throttled to every 5s),
   // otherwise the dashboard goes stale after a trade closes mid-bar.
   static datetime lastStatsRefresh = 0;
   if(TimeLocal() - lastStatsRefresh >= 5)
     {
      lastStatsRefresh = TimeLocal();
      RefreshDailyStats();
     }
   // Keep floating P/L current in BOTH scopes; headline daily P/L must
   // match the safety-gate scope exactly.
   g_dailyEaFloatingPL = OwnFloatingPL();
   g_dailyAccountFloatingPL = AccountFloatingPL();
   g_dailyFloatingPL = InpDailyLimitAccountWide ? g_dailyAccountFloatingPL
                                                : g_dailyEaFloatingPL;
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double dd = (g_peakEquity > 0 ? (g_peakEquity - equity) / g_peakEquity * 100.0 : 0.0);
   double spreadPts = (SymbolInfoDouble(_Symbol, SYMBOL_ASK) -
                       SymbolInfoDouble(_Symbol, SYMBOL_BID)) / _Point;
   double winRate = (g_completedTrades > 0)
                    ? (double)g_winningTrades / g_completedTrades * 100.0 : 0.0;
   double profitFactor = (g_grossLoss > 0) ? g_grossProfit / g_grossLoss : 0.0;
   string status = g_killSwitch ? "STOPPED - KILL SWITCH"
                 : (InpMaxDailyLossPercent > 0 && DailyPLPercent() <= -InpMaxDailyLossPercent)
                   ? "DAILY LOSS LOCK"
                   : (!InSession() ? "WAITING - OFF SESSION" : "ACTIVE");
   Comment(StringFormat(
      "SafeEA v4.5.1 | %s %s | Status: %s\n"
      "Balance: %.2f | Equity: %.2f | Drawdown: %.2f%% (limit %.1f%%)\n"
      "Risk/trade: %.2f%% (effective %.2f%%) | Open risk EA: %.2f%% account: %.2f%% | Spread: %.0f pts\n"
      "Daily (%s scope) realized: %.2f floating: %.2f P/L: %.2f%% (limit -%.1f%%)\n"
      "Daily account realized/floating: %.2f / %.2f | EA realized/floating: %.2f / %.2f\n"
      "Emergency close protects: kill=%s (%d pos) daily=%s\n"
      "Trades today: %d/%d | Positions symbol/EA/account: %d/%d/%d (max %d/%d/%d) | Loss streak: %d\n"
      "Cooldown until: %s | Profit lock: %s\n"
      "Session: %s | News filter: %s | Last gate: %s\n"
      "State: %s | Quality score: %.0f (gate %s, min %.0f) | Pullback: %s\n"
      "%dd completed: %d | Win rate: %.1f%% | Profit factor: %.2f",
      _Symbol, EnumToString(_Period), status,
      AccountInfoDouble(ACCOUNT_BALANCE), equity, dd, InpMaxDrawdownPercent,
      InpRiskPercentPerTrade, InpRiskPercentPerTrade * RiskMultiplier(),
      OpenRiskPercentScope(false), OpenRiskPercentScope(true), spreadPts,
      (InpDailyLimitAccountWide ? "account" : "EA"),
      g_dailyRealizedPL, g_dailyFloatingPL, DailyPLPercent(), InpMaxDailyLossPercent,
      g_dailyAccountRealizedPL, g_dailyAccountFloatingPL,
      g_dailyEaRealizedPL, g_dailyEaFloatingPL,
      CloseScopeName(InpKillSwitchCloseScope),
      CountPositionsByScope(InpKillSwitchCloseScope),
      CloseScopeName(InpDailyLimitCloseScope),
      g_tradesToday, InpMaxTradesPerDay, CountOwnPositions(),
      CountEaPositionsAllSymbols(), PositionsTotal(),
      InpMaxOpenPositions, InpMaxOpenPositionsEaWide,
      InpMaxOpenPositionsAccount, g_consecutiveLosses,
      (g_cooldownUntil > TimeCurrent()
       ? TimeToString(g_cooldownUntil, TIME_DATE|TIME_MINUTES) : "none"),
      (g_profitLockActive ? "ACTIVE" : "off/not hit"),
      CurrentSessionName(), (InpUseNewsFilter ? "ON" : "OFF"), g_lastGateReason,
      EaStateName(), g_lastQualityScore, (InpUseQualityScore ? "ON" : "OFF"),
      InpMinQualityScore, (InpUsePullbackEntry ? "ON" : "OFF"),
      InpStatsLookbackDays, g_completedTrades, winRate, profitFactor));
  }

//+------------------------------------------------------------------+
//| Init / deinit / tick                                             |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Atomic duplicate-instance lock                                   |
//| One terminal global variable encodes owner code and heartbeat:   |
//|   value = ownerCode * 2^32 + unixTime                            |
//| Acquisition and heartbeat use GlobalVariableSetOnCondition()     |
//| (atomic compare-and-swap), so two instances starting in the      |
//| same instant cannot both win. A crashed instance's lock goes     |
//| stale after 20s and can be taken over by CAS. Release only       |
//| clears the value if this instance still owns it; the variable    |
//| itself is never deleted, so another instance's lock cannot be    |
//| removed accidentally.                                            |
//+------------------------------------------------------------------+
double EncodeLock(long owner, datetime when)
  {
   return (double)owner * 4294967296.0 + (double)when;
  }

long LockOwner(double value)
  {
   return (long)MathFloor(value / 4294967296.0);
  }

datetime LockTime(double value)
  {
   return (datetime)(value - (double)LockOwner(value) * 4294967296.0);
  }

bool AcquireInstanceLock()
  {
   if(IsTester())
      return true;
   if(!GlobalVariableCheck(g_lockKey))
      GlobalVariableSet(g_lockKey, 0.0); // Create for CAS; harmless if raced
   for(int attempt = 0; attempt < 5; attempt++)
     {
      double current = GlobalVariableGet(g_lockKey);
      long owner = LockOwner(current);
      datetime heartbeat = LockTime(current);
      if(owner != 0 && owner != g_instanceId &&
         TimeLocal() - heartbeat < 20)
         return false; // Live duplicate
      if(GlobalVariableSetOnCondition(g_lockKey,
                                      EncodeLock(g_instanceId, TimeLocal()),
                                      current))
        {
         g_lastHeartbeat = TimeLocal();
         return true;
        }
      // CAS lost a race: re-read and re-evaluate.
     }
   return false;
  }

void HeartbeatInstanceLock()
  {
   if(IsTester() || StringLen(g_lockKey) == 0 || g_lockLost)
      return;
   if(TimeLocal() - g_lastHeartbeat < 5)
      return;
   double current = GlobalVariableGet(g_lockKey);
   if(LockOwner(current) != g_instanceId)
     {
      g_lockLost = true;
      Notify("SafeEA: instance lock was taken over by another EA instance. This instance will not open new trades.");
      return;
     }
   if(GlobalVariableSetOnCondition(g_lockKey,
                                   EncodeLock(g_instanceId, TimeLocal()),
                                   current))
      g_lastHeartbeat = TimeLocal();
   else if(LockOwner(GlobalVariableGet(g_lockKey)) != g_instanceId)
     {
      g_lockLost = true;
      Notify("SafeEA: instance lock lost. This instance will not open new trades.");
     }
  }

void ReleaseInstanceLock()
  {
   if(IsTester() || StringLen(g_lockKey) == 0)
      return;
   double current = GlobalVariableGet(g_lockKey);
   if(LockOwner(current) == g_instanceId)
      GlobalVariableSetOnCondition(g_lockKey, 0.0, current);
   // Never delete the variable: another instance may own it by now.
  }

int OnInit()
  {
   // --- Symbol profile guard: EUR/USD and Gold must never share a
   // preset by accident (different digits, contract size, spread).
   string symUpper = _Symbol;
   StringToUpper(symUpper);
   int detectedProfile = 0;
   if(StringFind(symUpper, "EURUSD") >= 0) detectedProfile = 1;
   if(StringFind(symUpper, "XAUUSD") >= 0 || StringFind(symUpper, "GOLD") >= 0)
      detectedProfile = 2;
   if(InpSymbolProfile != 0 && detectedProfile != 0 &&
      InpSymbolProfile != detectedProfile)
     {
      string msg = StringFormat(
         "SafeEA: symbol profile mismatch - preset profile=%d but chart symbol %s looks like profile=%d. Load the correct EURUSD/XAUUSD preset.",
         InpSymbolProfile, _Symbol, detectedProfile);
      Print(msg);
      if(InpStrictSymbolProfile)
         return INIT_PARAMETERS_INCORRECT;
      Alert(msg);
     }
   if(detectedProfile == 2 && InpMaxSpreadPoints > 0 && InpMaxSpreadPoints < 100)
      Print("SafeEA WARNING: Gold chart with very small InpMaxSpreadPoints - check Gold spread units on this broker.");
   // --- Input validation: fail loudly instead of trading wrong ---
   if(InpKillSwitchCloseScope < 0 || InpKillSwitchCloseScope > 2 ||
      InpDailyLimitCloseScope < 0 || InpDailyLimitCloseScope > 2 ||
      InpProfitLockCloseScope < 0 || InpProfitLockCloseScope > 2)
     {
      Print("SafeEA: emergency close scope must be 0, 1 or 2.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpRiskPercentPerTrade <= 0 || InpRiskPercentPerTrade > 2.0)
     {
      Print("SafeEA: InpRiskPercentPerTrade must be > 0 and <= 2.0 (hard safety cap).");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpFastEmaPeriod <= 0 || InpSlowEmaPeriod <= InpFastEmaPeriod ||
      InpHtfEmaPeriod <= 0 || InpAtrPeriod <= 0)
     {
      Print("SafeEA: EMA/ATR periods invalid (slow EMA must be > fast EMA).");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpStopLossAtrMult <= 0 || InpTakeProfitAtrMult <= 0)
     {
      Print("SafeEA: SL/TP ATR multipliers must be > 0.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpSessionStartHour < 0 || InpSessionStartHour > 23 ||
      InpSessionEndHour < 0 || InpSessionEndHour > 23)
     {
      Print("SafeEA: session hours must be 0-23 (server time).");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMaxOpenPositions <= 0 || InpMaxTotalRiskPercent <= 0 ||
      InpMaxTotalRiskPercent > 5.0)
     {
      Print("SafeEA: max positions must be > 0 and total risk in (0, 5]%.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMaxDailyLossPercent < 0 || InpMaxDailyLossPercent > 20.0 ||
      InpMaxDrawdownPercent < 0 || InpMaxDrawdownPercent > 50.0)
     {
      Print("SafeEA: daily loss limit must be 0-20%, max drawdown 0-50% (0 = off).");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseSessionFilter && InpSessionStartHour == InpSessionEndHour)
     {
      Print("SafeEA: session start and end hour are equal; EA would never trade.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpFridayCloseHour < 0 || InpFridayCloseHour > 23 ||
      InpNewsBlackoutMinutes < 0 || InpCooldownAfterLossMin < 0 ||
      InpMaxTradesPerDay < 0 || InpMaxBarsInTrade < 0)
     {
      Print("SafeEA: Friday hour must be 0-23; minutes/counts cannot be negative.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMaxSpreadToAtrPercent < 0 || InpMaxSpreadPoints < 0 ||
      InpMinMarginLevelPercent < 0)
     {
      Print("SafeEA: spread/margin filters cannot be negative.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpBreakEvenTriggerAtr < 0 || InpBreakEvenOffsetAtr < 0 ||
      InpTrailingStartAtr < 0 || InpTrailingDistanceAtr < 0 ||
      InpPartialTriggerAtr < 0 ||
      InpPartialClosePercent <= 0 || InpPartialClosePercent >= 100.0)
     {
      Print("SafeEA: trade-management ATR values cannot be negative; partial % must be 1-99.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMaxOpenPositionsEaWide < 0 || InpMaxOpenPositionsAccount < 0 ||
      InpSymbolProfile < 0 || InpSymbolProfile > 2 ||
      InpMinEmaSeparationAtrFraction < 0 ||
      InpMinEmaSeparationAtrFraction > 2.0 ||
      InpOpenRiskCostAllowancePoints < 0 ||
      InpRetryRecalcThresholdAtr < 0 || InpStatsLookbackDays < 1 ||
      InpStatsLookbackDays > 365 || InpMinSlModifyAtrFraction < 0)
     {
      Print("SafeEA: position-limit/profile/selectivity/allowance inputs out of range.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMagicNumber <= 0)
     {
      Print("SafeEA: magic number must be positive and unique per EA/symbol.");
      return INIT_PARAMETERS_INCORRECT;
     }

   if(InpRiskPercentPerTrade > InpMaxTotalRiskPercent)
     {
      Print("SafeEA: risk per trade cannot exceed max total risk %.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpDailyProfitLockPercent < 0 || InpDailyProfitLockPercent > 50.0 ||
      InpEstimatedCommissionPerLot < 0 || InpMaxTickAgeSeconds < 0 ||
      InpMaxOrderRetries < 0 || InpMaxOrderRetries > 5)
     {
      Print("SafeEA: profit lock 0-50%, commission/tick-age >= 0, retries 0-5.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseRsiFilter &&
      (InpRsiPeriod <= 0 || InpRsiBuyMin < 0 || InpRsiBuyMax > 100 ||
       InpRsiBuyMin >= InpRsiBuyMax || InpRsiSellMin < 0 ||
       InpRsiSellMax > 100 || InpRsiSellMin >= InpRsiSellMax))
     {
      Print("SafeEA: RSI period/bands invalid.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseAdxFilter && (InpAdxPeriod <= 0 || InpAdxMinimum <= 0 || InpAdxMinimum > 100))
     {
      Print("SafeEA: ADX period/minimum invalid.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMinAtrPercentOfPrice < 0 || InpMaxAtrPercentOfPrice < 0 ||
      (InpMinAtrPercentOfPrice > 0 && InpMaxAtrPercentOfPrice > 0 &&
       InpMinAtrPercentOfPrice >= InpMaxAtrPercentOfPrice))
     {
      Print("SafeEA: ATR volatility band invalid.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseSecondSession &&
      (InpSession2StartHour < 0 || InpSession2StartHour > 23 ||
       InpSession2EndHour < 0 || InpSession2EndHour > 23 ||
       InpSession2StartHour == InpSession2EndHour))
     {
      Print("SafeEA: second session hours invalid (server time).");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseRetestEntry && (InpRetestExpiryBars <= 0 || InpRetestToleranceAtr < 0))
     {
      Print("SafeEA: retest expiry must be > 0 bars, tolerance >= 0.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseBreakEven && InpBreakEvenOffsetAtr >= InpBreakEvenTriggerAtr &&
      InpBreakEvenTriggerAtr > 0)
     {
      Print("SafeEA: break-even offset must be smaller than its trigger.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseAtrTrailing && (InpTrailingStartAtr <= 0 || InpTrailingDistanceAtr <= 0))
     {
      Print("SafeEA: trailing start/distance must be > 0 when enabled.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseHtfFilter && PeriodSeconds(InpHtfTimeframe) < PeriodSeconds(_Period))
     {
      Print("SafeEA: HTF timeframe must not be lower than chart timeframe.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpSlippageAllowancePoints < 0 || InpSuspendAfterLossStreak < 0 ||
      InpLossStreakSuspendHours <= 0 || InpMaxCooldownMinutes < 0 ||
      InpNoEntryMinutesBeforeSessionEnd < 0 || InpNoEntryMinutesBeforeSessionEnd > 240)
     {
      Print("SafeEA: slippage/suspension/cooldown/session-end inputs invalid.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpUseAtrRelativeFilter &&
      (InpAtrAveragePeriod < 10 || InpAtrRelativeMinRatio <= 0 ||
       InpAtrRelativeMaxRatio <= InpAtrRelativeMinRatio))
     {
      Print("SafeEA: ATR relative filter inputs invalid.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpBreakEvenMode < 0 || InpBreakEvenMode > 1 || InpBreakEvenTriggerR <= 0 ||
      InpTrailingMode < 0 || InpTrailingMode > 2)
     {
      Print("SafeEA: break-even mode 0-1, trigger R > 0, trailing mode 0-2.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if((InpUseLondonSession && (InpLondonStartHour < 0 || InpLondonEndHour > 23 ||
                               InpLondonStartHour == InpLondonEndHour)) ||
      (InpUseNewYorkSession && (InpNewYorkStartHour < 0 || InpNewYorkEndHour > 23 ||
                                InpNewYorkStartHour == InpNewYorkEndHour)) ||
      (InpUseOverlapSession && (InpOverlapStartHour < 0 || InpOverlapEndHour > 23 ||
                                InpOverlapStartHour == InpOverlapEndHour)))
     {
      Print("SafeEA: named session hours invalid (server time).");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMinHoldSecondsBeforeManage < 0 || InpMinHoldSecondsBeforeManage > 3600)
     {
      Print("SafeEA: InpMinHoldSecondsBeforeManage must be 0-3600 seconds.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpMinQualityScore < 0.0 || InpMinQualityScore > 100.0)
     {
      Print("SafeEA: InpMinQualityScore must be 0-100.");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(StringLen(InpTradeComment) > 31)
     {
      Print("SafeEA: trade comment too long (max 31 chars).");
      return INIT_PARAMETERS_INCORRECT;
     }

   if(!SymbolSelect(_Symbol, true))
     {
      Print("SafeEA: cannot select symbol ", _Symbol);
      return INIT_FAILED;
     }

   g_fastEmaHandle = iMA(_Symbol, _Period, InpFastEmaPeriod, 0, MODE_EMA, PRICE_CLOSE);
   g_slowEmaHandle = iMA(_Symbol, _Period, InpSlowEmaPeriod, 0, MODE_EMA, PRICE_CLOSE);
   g_htfEmaHandle  = iMA(_Symbol, InpHtfTimeframe, InpHtfEmaPeriod, 0, MODE_EMA, PRICE_CLOSE);
   g_atrHandle     = iATR(_Symbol, _Period, InpAtrPeriod);
   g_rsiHandle = iRSI(_Symbol, _Period, MathMax(InpRsiPeriod, 2), PRICE_CLOSE);
   g_adxHandle = iADX(_Symbol, _Period, MathMax(InpAdxPeriod, 2));
   if(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE) <= 0 ||
      SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE) <= 0 ||
      SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN) <= 0 ||
      SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX) <
         SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN) ||
      SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP) <= 0)
     {
      Print("SafeEA: symbol specifications incomplete for ", _Symbol,
            " (tick/contract/volume). Refusing to trade blind.");
      return INIT_FAILED;
     }
   if(g_fastEmaHandle == INVALID_HANDLE || g_slowEmaHandle == INVALID_HANDLE ||
      g_htfEmaHandle == INVALID_HANDLE || g_atrHandle == INVALID_HANDLE ||
      g_rsiHandle == INVALID_HANDLE || g_adxHandle == INVALID_HANDLE)
     {
      Print("SafeEA: indicator handle creation failed, error ", GetLastError());
      return INIT_FAILED;
     }

   trade.SetExpertMagicNumber(InpMagicNumber);
   trade.SetDeviationInPoints(InpMaxSlippagePoints);
   trade.SetTypeFillingBySymbol(_Symbol); // Avoids "unsupported filling mode" (10030)
   trade.SetAsyncMode(false);             // Synchronous: retcode is meaningful

   // Persistent risk state (live/demo only; tester stays in-memory so
   // optimization passes cannot contaminate each other).
   g_peakEquity = AccountInfoDouble(ACCOUNT_EQUITY);
   long login = AccountInfoInteger(ACCOUNT_LOGIN);
   // Peak/kill are ACCOUNT-wide: one SafeEA chart hitting the limit
   // stops every SafeEA chart on the account.
   g_peakKey        = StringFormat("SAFEA2_%I64d_PEAK", login);
   g_killKey        = StringFormat("SAFEA2_%I64d_KILL", login);
   g_dayBaseKey     = StringFormat("SAFEA2_%I64d_DAYBASE", login);
   g_dayBaseDateKey = StringFormat("SAFEA2_%I64d_DAYDATE", login);
   g_dailyAlertKey  = StringFormat("SAFEA2_%I64d_%I64d_DALERT", login, InpMagicNumber);
   g_profitAlertKey = StringFormat("SAFEA2_%I64d_%I64d_PALERT", login, InpMagicNumber);
   if(!IsTester())
     {
      if(InpResetPeakEquityOnInit)
        {
         GlobalVariableDel(g_peakKey);
         LogMsg("Peak equity reset by input. Set InpResetPeakEquityOnInit=false again.");
        }
      else if(GlobalVariableCheck(g_peakKey))
        {
         double savedPeak = GlobalVariableGet(g_peakKey);
         // Validate stored state: reject absurd values (corruption or
         // a large withdrawal since the peak was recorded).
         if(savedPeak > g_peakEquity && savedPeak <= g_peakEquity * 5.0 + 1000.0)
            g_peakEquity = savedPeak;
         else if(savedPeak > 0)
            LogMsg(StringFormat("Stored peak %.2f looks invalid vs equity %.2f; ignoring. Use reset input if needed.",
                                savedPeak, g_peakEquity));
        }
      if(InpResetKillSwitchOnInit)
        {
         GlobalVariableSet(g_killKey, 0.0);
         g_killSwitch = false;
         LogMsg("Kill switch manually reset by input. Set InpResetKillSwitchOnInit=false again.");
        }
      else if(GlobalVariableCheck(g_killKey) && GlobalVariableGet(g_killKey) >= 1.0)
        {
         g_killSwitch = true;
         Notify("SafeEA: kill switch is ACTIVE from a previous session. EA will not open trades. Review, then reset with InpResetKillSwitchOnInit=true once.");
        }
     }

   // Duplicate-instance protection (atomic CAS lock, see above).
   g_lockKey = StringFormat("SAFEA22_LOCK_%I64d_%s_%I64d", login, _Symbol, InpMagicNumber);
   // Deterministic identity: same chart+symbol+magic+login keeps the
   // same owner code across restarts (ownership recovery); different
   // charts/magics/symbols hash to different codes. FNV-1a style mix.
   ulong hash = 1469598103934665603;
   string identity = StringFormat("%I64d|%s|%I64d|%I64d",
                                  login, _Symbol, InpMagicNumber,
                                  (long)ChartID());
   for(int i = 0; i < StringLen(identity); i++)
     {
      hash ^= (ulong)StringGetCharacter(identity, i);
      hash *= 1099511628211;
     }
   g_instanceId = 1 + (long)(hash % 2000000); // <2^21: lock double encoding stays exact
   if(!AcquireInstanceLock())
     {
      Print("SafeEA: another instance with same account+symbol+magic is already running. Refusing to start duplicate.");
      return INIT_FAILED;
     }

   RestorePendingRetest();
   if(!IsTester() && GlobalVariableCheck(CooldownKey()))
     {
      datetime savedCooldown = (datetime)GlobalVariableGet(CooldownKey());
      if(savedCooldown > TimeCurrent() &&
         savedCooldown < TimeCurrent() + 7 * 86400)
        {
         g_cooldownUntil = savedCooldown;
         LogMsg("Restored post-loss cooldown until " +
                TimeToString(g_cooldownUntil, TIME_DATE|TIME_MINUTES));
        }
     }
   g_lastKnownBalance = AccountInfoDouble(ACCOUNT_BALANCE);
   RefreshDailyStats();
   LogMsg(StringFormat("Initialized on %s %s | risk=%.2f%%/trade dailyLimit=%.1f%% maxDD=%.1f%% existingPositions=%d",
                       _Symbol, EnumToString(_Period), InpRiskPercentPerTrade,
                       InpMaxDailyLossPercent, InpMaxDrawdownPercent, CountOwnPositions()));
   EventSetTimer(5); // Heartbeat/kill-sync even without ticks
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   if(g_fastEmaHandle != INVALID_HANDLE) IndicatorRelease(g_fastEmaHandle);
   if(g_slowEmaHandle != INVALID_HANDLE) IndicatorRelease(g_slowEmaHandle);
   if(g_htfEmaHandle  != INVALID_HANDLE) IndicatorRelease(g_htfEmaHandle);
   if(g_atrHandle     != INVALID_HANDLE) IndicatorRelease(g_atrHandle);
   if(g_rsiHandle     != INVALID_HANDLE) IndicatorRelease(g_rsiHandle);
   if(g_adxHandle     != INVALID_HANDLE) IndicatorRelease(g_adxHandle);
   Comment("");
   EventKillTimer();
   ReleaseRiskMutex();
   ClearOwnReservation();
   ReleaseInstanceLock();
  }

// Log actual exit results (profit, commission, swap, fee) per closing deal.
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD || trans.deal == 0)
      return;
   if(!HistoryDealSelect(trans.deal))
      return;
   if(HistoryDealGetInteger(trans.deal, DEAL_MAGIC) != InpMagicNumber)
      return;
   long entry = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_INOUT &&
      entry != DEAL_ENTRY_OUT_BY)
      return;
   double pl = DealCashEffect(trans.deal);
   string msg = StringFormat(
      "Exit deal=%I64u position=%I64u symbol=%s volume=%.2f price=%.5f P/L=%.2f (profit=%.2f commission=%.2f swap=%.2f fee=%.2f) reason=%I64d",
      trans.deal,
      HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID),
      HistoryDealGetString(trans.deal, DEAL_SYMBOL),
      HistoryDealGetDouble(trans.deal, DEAL_VOLUME),
      HistoryDealGetDouble(trans.deal, DEAL_PRICE),
      pl,
      HistoryDealGetDouble(trans.deal, DEAL_PROFIT),
      HistoryDealGetDouble(trans.deal, DEAL_COMMISSION),
      HistoryDealGetDouble(trans.deal, DEAL_SWAP),
      HistoryDealGetDouble(trans.deal, DEAL_FEE),
      HistoryDealGetInteger(trans.deal, DEAL_REASON));
   LogMsg(msg);
   JournalCsv("EXIT_DEAL", msg);
   g_completedStatsDirty = true;
   // If the position is fully closed, remove its saved 1R/partial state
   // so stale values can never attach to a future position.
   ulong posId = (ulong)HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
   bool stillOpen = false;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      if(PositionGetTicket(i) == 0)
         continue;
      if((ulong)PositionGetInteger(POSITION_IDENTIFIER) == posId)
         stillOpen = true;
     }
   if(!stillOpen && posId > 0)
     {
      GlobalVariableDel(RiskDistanceKey(posId));
      GlobalVariableDel(InitialAtrKey(posId));
      GlobalVariableDel("SAFEA_P_" + IntegerToString((long)posId));
      GlobalVariableDel("SAFEA_P_" + IntegerToString((long)posId) + "_T");
     }
  }

// Recompute the displayed state from current facts. Called on every
// tick AND from the 5-second timer, so the dashboard stays truthful
// in a tickless market (position closed by server SL/TP, kill switch
// set by another instance, daily lock hit). WAITING/SIGNAL states set
// by the bar evaluation are preserved until the next bar re-evaluates.
void RefreshEaState()
  {
   bool dailyLocked = (InpMaxDailyLossPercent > 0 &&
                       DailyPLPercent() <= -InpMaxDailyLossPercent) ||
                      g_profitLockActive;
   if(g_killSwitch || dailyLocked)
      g_eaState = STATE_RISK_LOCKED;
   else if(CountOwnPositions() > 0)
      g_eaState = STATE_POSITION_MANAGEMENT;
   else if(g_eaState != STATE_WAITING_FOR_NEXT_SETUP &&
           g_eaState != STATE_SIGNAL_DETECTED &&
           g_eaState != STATE_MONITORING)
      g_eaState = STATE_MONITORING; // e.g. position just closed
  }

void OnTimer()
  {
   // Timer heartbeat: a missing tick (quiet market) must not make this
   // instance look dead to the duplicate lock or other instances.
   HeartbeatInstanceLock();
   WriteOwnHeartbeat();
   SyncKillSwitch();
   RefreshDailyStats(); // Current realized/floating even without ticks
   UpdateKillSwitch();
   UpdateDailyLockCloses();
   RefreshEaState();
   ShowDashboard(); // State/dashboard must not go stale without ticks
  }

void OnTick()
  {
   HeartbeatInstanceLock();
   SyncKillSwitch();
   // 1) Capital protection first, on every tick.
   UpdateKillSwitch();
   RefreshEaState(); // After kill sync, so state never lags a tick

   double atr = 0.0;
   bool haveAtr = GetBufferValue(g_atrHandle, 1, atr);

   // 2) Friday/weekend protection.
   if(IsFridayCloseTime() && CountOwnPositions() > 0)
      CloseOwnPositions("Friday close");

   // 3) Manage open trades on every tick.
   if(haveAtr)
      ManagePositions(atr);

   static datetime lastStatsTick = 0;
   if(TimeCurrent() - lastStatsTick >= 5)
     {
      lastStatsTick = TimeCurrent();
      RefreshDailyStats();
     }
   ShowDashboard();

   // 4) New entries only on a new bar (closed-candle signal, no repainting).
   datetime barTime = iTime(_Symbol, _Period, 0);
   if(barTime == 0 || barTime == g_lastBarTime)
      return;
   bool firstBarAfterAttach = (g_lastBarTime == 0);
   g_lastBarTime = barTime;
   if(firstBarAfterAttach)
     {
      // Do not enter mid-bar on a signal from the previous closed candle:
      // price may already have moved far from where that signal fired.
      // Wait for the next fresh bar. (Existing positions are still managed.)
      LogMsg("Attached/restarted: waiting for next fresh bar before any new entry.");
      return;
     }

   // Reset daily alert flag on a new day.
   static datetime lastDay = 0;
   datetime today = StartOfDay(TimeCurrent());
   if(today != lastDay)
     {
      lastDay = today;
      g_dailyAlertSent = false;
     }

   if(!haveAtr)
     {
      LogMsg("ATR not ready yet; skipping entry check.");
      return;
     }

   // Evaluate signal/retest state every fresh bar so a pending retest
   // expires on schedule even outside the session. A confirmed entry
   // that the safety gate blocks is dropped, never queued stale.
   int rawSignal = GetSignal();
   int signal = EntrySignalWithRetest(rawSignal, atr);
   if(signal == 0)
     {
      g_eaState = STATE_WAITING_FOR_NEXT_SETUP; // Monitoring continues
      return;
     }
   g_eaState = STATE_SIGNAL_DETECTED;

   string whyNot = "";
   if(!SafetyGate(atr, whyNot))
     {
      g_lastGateReason = whyNot;
      LogMsg("Safety gate blocked entry: " + whyNot);
      JournalCsv("ENTRY_BLOCKED", whyNot);
      return;
     }

   LogMsg(StringFormat("Signal: %s | ATR=%.5f", (signal > 0 ? "BUY" : "SELL"), atr));
   JournalCsv("SIGNAL", StringFormat("%s ATR=%.5f", (signal > 0 ? "BUY" : "SELL"), atr));
   g_eaState = STATE_TRADE_EXECUTION;
   OpenTrade(signal, atr);
   g_eaState = CountOwnPositions() > 0 ? STATE_POSITION_OPEN
                                       : STATE_WAITING_FOR_NEXT_SETUP;
  }
//+------------------------------------------------------------------+

// Custom optimization criterion: reward profit factor and sample size,
// penalize equity drawdown. Passes with <30 trades score negatively so
// the optimizer cannot crown a lucky handful of trades.
double OnTester()
  {
   double trades = TesterStatistics(STAT_TRADES);
   if(trades < 30)
      return -1000.0 + trades;
   double profitFactor = TesterStatistics(STAT_PROFIT_FACTOR);
   double ddPercent = TesterStatistics(STAT_EQUITY_DDREL_PERCENT);
   if(profitFactor <= 0)
      return -500.0;
   return profitFactor * MathSqrt(trades) / (1.0 + ddPercent / 10.0);
  }
