# RBC Edition stack overflow fixes

`loader-rbc-edition.lua` loads `atlasbss-showers-smileys.lua`; the loader URL is unchanged.

- The shared call helper is a yielding Lua function instead of an executor C closure. Its worker is scheduled with a zero-delay task, so nested callbacks do not execute inline on the caller's native stack. Identity setup errors, callback errors, nil return values and cancellation propagate to the caller.
- Twenty-six recursive restart sites now unwind before the next iteration: RBC menus/rounds, combat selection, Commando, Stick Bug, sprouts, puffshrooms, planter cycles, Robo Party and conversion checks.
- The conversion `"continue"` result is handled before the truthy-success check.
- Cooldown refresh does not recursively alternate between expired cached timers and visible game timers.
- Table copying uses a worklist and preserves cycles/shared values. Blender recipe dependencies reject cycles or paths beyond 32 levels.

Validation: the complete RBC source compiles with Luau. Run:

```sh
python tests/stack_overflow_regression.py --luau /path/to/luau
```

The source-extracted deterministic tests cover 10,000 calls, 300 nested callbacks, 100,000 job restarts, nil/false returns, yielding and failing callbacks, identity setup failure, cancellation, worker cleanup, 20,000 nested tables, cyclic/shared tables and cooldown refresh.

These tests simulate scheduling and do not reproduce executor internals or a live Roblox session. They verify the changed helper/iteration mechanisms, not every game branch. The screenshot's original lines 7281 and 43458 both call the shared helper; this identifies a common risk but does not prove every reported overflow has the same cause. Rejoin a fresh server session and launch the usual RBC loader to validate. If another overflow occurs, capture the full trace and build revision.
