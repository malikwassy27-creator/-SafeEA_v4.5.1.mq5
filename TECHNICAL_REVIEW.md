# SafeEA v4.5 Technical Review (static code inspection only)

1. Min-hold scope: the 120s delay is a `continue` inside
   ManagePositions only, after the time-exit check. It delays
   break-even, trailing, partial TP and structure exit. It cannot
   delay server SL/TP (broker-side), Friday close, kill-switch
   emergency close (UpdateKillSwitch), or daily-loss/profit closes
   (UpdateDailyLockCloses) - separate functions, not gated by it.
2. State reset: OnTick recomputes state every tick from kill flag +
   own-position count; after a close it returns to MONITORING, next
   bar WAITING_FOR_NEXT_SETUP or SIGNAL_DETECTED. No latch prevents
   resuming. Limitation: OnTimer does not refresh state/dashboard,
   so display can lag in a tickless market (cosmetic).
3. Timer: EventSetTimer(5) in OnInit; OnTimer heartbeat, kill sync,
   RefreshDailyStats, UpdateKillSwitch, UpdateDailyLockCloses.
   Timer events are terminal-generated, tick-independent. Runtime
   behavior NOT TESTED.
4. Active mode drawdown/expectancy: NOT TESTED - no backtest data.
   No claim made.
5. Normal/Active/V21/V22 comparison: NOT PERFORMED (no MT5/data).
   Protocol: identical EURUSD M5 real-tick period, deposit, spread/
   commission/slippage, IS/OOS split; report PF, expectancy, DD,
   trades, avg win/loss, holding time.
6. Score: HTF 0-20 (10 alignment + up to 10 distance/ATR), EMA
   separation/ATR 0-15, ADX 0-15 (15->0, 40->15), RSI zone 0/10,
   ATR-vs-average band 0/5/10, spread/ATR 0/5/10, session liquidity
   4/7/10, candle direction 0/10. Thresholds 60 Normal / 50 Active
   are unverified hypotheses chosen so a majority of independent
   components must agree; validate OOS, do not trust a priori.
7. Structure exit: swing from bars 2-6 (iLowest/iHighest start=2),
   compared with bar 1 close. All closed bars; no look-ahead.
   It only exits profitable positions (profitDist>0) and is subject
   to min-hold delay.
8. Presets: 114 declared inputs; all 24 .set files verified
   114/114, no missing, no extra.
9. Unresolved / NOT TESTED: compilation, EX5, all backtests,
   Active expectancy/DD, continuous-operation runtime, timer
   tickless runtime, multi-instance stress, restart/disconnect,
   score weight validity, min-hold/structure benefit, dashboard
   tickless refresh lag. EA is NOT proven profitable or
   production-ready.

## v4.5.1 correction addendum
Items 2-3 above are superseded: OnTimer now refreshes state/dashboard
(TimeLocal throttles), and V21/V22 isolation, structure-exit price
guards, and min-hold/score input validation were fixed. See
CHANGELOG.md v4.5.1 section. All runtime/backtest items remain
NOT TESTED.
