# V0.2 Stage01 regression reference

Source remote e7b706baca7edbe9c2d7cdb42590e98eb740957d, actual Godot 4.8. Ten native uninterrupted seed/roster/preset configurations (106,611 total simulation ticks); deterministic hash of every observed 20Hz snapshot and battle event, including full terminal receipt waves, HP, tick count and result.

Run with isolated user data:

```sh
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s "$PWD/docs/evidence/v02/stage01_trace.gd"
```

Compare the emitted `STAGE01_TRACE_JSON` value with `stage01-golden.json`'s trace field. Stage02 metadata may add stage_id, but Stage01 events/snapshots otherwise remain exact. Native simulation test is not a graphical or real-wall-time device measurement.

## Reward balance measured against real deterministic run length

Using observed simulation ticks plus both 10s visible perk windows, 1×. Does not count optional user menu time or 3s replay delay (would add equally to full-run comparisons).

| Seeds 104/271/313 | Actual 1× elapsed | Recurring payout in A | Tokens/min |
|---|---:|---:|---:|
| Stage01 I rank0 balanced starts, all wins | 559.10–559.90s | 25 | 2.679–2.683 |
| Stage01 II rank5 defense starts, all wins | 566.05–567.00s | 35 | 3.704–3.710 |
| Stage01 II rank0 balanced, defeats | 504.05–563.00s | 24,27,24 | 2.79–2.88 |

Prepared Tier II full-clear recurring rate is ~38% greater than Tier I; the once-only +10 W10 incentive is excluded. Unprepared II loses after 8,9,8 credited waves respectively. Those credits are actual clears, not a failed boss reward; automatic lower-tier fallback prevents unattended high-tier failure farming. No reward is delivered offline for any combat/wave.
