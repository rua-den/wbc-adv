# WBC Adventure — v0.1

Fictional miniature auto-defense/idle game in portrait pixel art. Three immune heroes protect a core; waves replay automatically. The game is for entertainment, not biological or medical guidance.

## Open
Godot **4.8**, Compatibility renderer, import `project.godot`, press F5. The first milestone uses three waves; full MVP uses ten. See [MVP plan](docs/PLAN.md) and [integration contract](docs/INTERFACES.md).

Web export: install the official compatible Godot 4.8 non-threaded Web templates, choose the Web preset, export `build/web/index.html`. Host with HTTPS or a supported localhost context (Web Locks required for the one-active-tab profile). Do not open the .html directly from the filesystem. Web deployment is separate from local validation; no public deployment is automatic.

This repository is under development. Gate results and exact revision evidence will be recorded as milestones complete. No phone performance certification or visual acceptance is implied by a successful import.

## Native verification (isolated profiles)
After import, run from the project root:
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/combat/tests/battle_slice_suite.gd
godot --headless --path . -s res://game/combat/tests/battle_suite.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/profile_test.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/entrypoint_test.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/entrypoint_test.gd -- --full
```
These are Linux commands. The last two use the real main scene, explicit three/full-ten wave test settings and isolated profiles, rather than altering a player's save. Test output is technical evidence, not per-device graphical certification. See [execution ledger](docs/EXECUTION.md) and [gameplay/monster wiki](docs/wiki/index.html).
