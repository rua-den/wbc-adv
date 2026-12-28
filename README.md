# WBC Adventure — v0.1

Fictional miniature auto-defense/idle game in portrait pixel art. Three immune heroes protect a core; waves replay automatically. The game is for entertainment, not biological or medical guidance.

## Open
Godot **4.8**, Compatibility renderer, import `project.godot`, press F5. The production MVP runs ten waves per cycle; the archived three-wave milestone is retained in the repository history. See [MVP plan](docs/PLAN.md) and [integration contract](docs/INTERFACES.md).

Web export: install the official compatible Godot 4.8 non-threaded Web templates, choose the Web preset, export `build/web/index.html`. Host with HTTPS or a supported localhost context (Web Locks required for the one-active-tab profile). Do not open the .html directly from the filesystem. Web deployment is separate from local validation; no public deployment is automatic.

MVP native and actual Web verification passed on runtime checkpoint 14a2d12e1ab00681d5447913da52d02a1835a889. See [actual gameplay QA](docs/evidence/s2/QA.md). Physical phone/native graphical device certification and public hosting are separate; no claim implied by import.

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
