# Unavoidable conversion quests

If every offered quest requires conversion and no usable reroll remains, RBC now selects a quest (preferring explicit hive conversion), completes round setup, and ends the challenge once the round is active. The end screen clears the pending exit state and the normal rewards/restart flow continues with Auto RBC enabled.

Round 14+ still filters conversion quests when another option exists and tries the existing single reroll first. Empty quest menus wait for their choices to load. A pending exit from a different round is discarded.

Validation: source-extracted simulations exercise unavailable and already-used rerolls, mixed and empty choices, and the select/start/end/reward sequence at rounds 5, 14 and 25. Full source compilation and stack overflow regressions also pass. Live game behavior remains unverified.

```sh
python tests/rbc_conversion_fallback_test.py --luau /path/to/luau
```
