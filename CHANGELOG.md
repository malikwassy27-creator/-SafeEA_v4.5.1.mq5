# SafeEA v4.5.1 Correction (static audit of v4.5; v4.5 preserved unchanged)

Fixes found after the v4.5 technical review, before first compile:

1. V21/V22 were NOT isolated variants. Both also enabled the quality-score
   gate, and V21 was byte-identical to EURUSD_M5_Normal.set, so a
   Normal-vs-V21 comparison would have been a duplicate run. V21/V22 now
   differ from the V1 baseline by exactly one setting each
   (min-hold 120s / structure exit on), like V18-V20. Normal vs V18
   still isolates min-hold inside the score-gated context.
2. Tickless dashboard/state: OnTimer now refreshes the EA state and
   dashboard every 5s. Dashboard throttles use TimeLocal() instead of
   TimeCurrent() (last-quote server time can freeze without ticks and
   would have blocked the refresh). State is also recomputed after
   kill-switch sync on each tick (previously set before sync, lagging
   one tick), WAITING_FOR_NEXT_SETUP is no longer overwritten on the
   next tick, and daily-loss/profit lock now show as RISK_LOCKED.
3. Structure-exit guard: a failed iLowest/iHighest lookup (shift -1,
   price 0) could have read as a swing break and falsely exited a
   profitable sell (close > 0 is always true). Swing/close prices are
   now validated > 0 before any structure exit.
4. Input validation: InpMinHoldSecondsBeforeManage must be 0-3600s
   (an unbounded value could delay break-even/trailing for hours) and
   InpMinQualityScore must be 0-100.
5. Stale "SafeEA v2.1" preset headers corrected to v4.5.1; trade
   comment updated. All 24 .set files re-verified 114/114 inputs.

No risk limits, defaults, or strategy rules changed. Compilation,
backtesting and runtime behavior still NOT TESTED (no MT5 here).

# SafeEA v4.5 Changelog (EUR/USD only; prior versions preserved)
- Explicit state machine (INITIALIZING..ERROR) shown on dashboard;
  WAITING_FOR_NEXT_SETUP/RISK_LOCKED are monitoring states. Audit:
  no code path terminates the EA after a trade; entries are new-bar
  only, management every tick, maintenance on 5s timer. Apparent
  'stopping' is normally waiting for next M5 bar/session/setup, or
  daily/kill lock - now visible as State on dashboard.
- Winner protection: InpMinHoldSecondsBeforeManage delays BE/trail/
  partial reaction to noise (presets 120s; server SL/TP/time exit
  stay active). Optional structure exit on opposite 5-bar swing break.
- Measured quality score + pullback from v4.4.1 retained.
- No chart manipulation: no timeframe/zoom/scroll changes in code;
  visual-mode chart movement is Strategy Tester behavior.
114 inputs. Gold not implemented/optimized in this release.
