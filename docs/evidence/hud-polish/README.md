# HUD polish — test receipt
Baseline: b9f6350b0e14bfc154e2a1ace849b07011d127f7 (R03). Godot 4.8 stable Standard, Linux headless, Compatibility. No gameplay, profile, assets, viewport or arena changes. Existing button callbacks and UI labels retained; footer hit targets 104×48, speed 44×44. Soft navy/mint palette, rounded native surfaces, icon pills, antialiased focus/hover/pressed states, exact health fraction and warning tint; no additional textures, shaders or per-frame node creation. Full wallet is also readable in upgrade panel.
## Technical results
- New HUD test: RED (four intended failures on unmodified baseline); GREEN 11/11 including low and zero HP, unchanged arena, touch sizes and roster entry.
- 17 existing test invocations: 1,448/1,448 assertions passed. Combat slice 14, combat 44, mastery 188, Stage02 51, Stage03 69, synergy 511, arena contacts 53, profile 277, native entrypoint S1 38 / S2 56 / returning 15 / returning-stage2 20, mastery UI 30, synergy UI 49, result contact 9, stage routing 17, Stage03 entrypoint 7.
- R03 manifest structural verification: 21 PNG records PASS; assets unchanged.
- Web release export exit 0; PCK SHA256 7283e37a4d1711d04130c9b3ca7fadf97b14cb5b1affa8cb5dc6713c18a5c0dd, WASM SHA256 ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0. Local only.
- Actual graphical acceptance NOT_RUN: installed Chromium launcher lacked its browser executable; isolated Playwright download failed; Xorg dummy server could not open local sockets; cloud browser could not reach sandbox localhost. No screenshots or FPS claims are fabricated. Web/phone visual sign-off and public deployment remain separate.
## Reproduce
From root, run README native verification commands with isolated XDG_DATA_HOME plus:
```sh
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/ui/tests/hud_polish_test.gd
godot --headless --path . -s res://game/combat/tests/stage03_suite.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s res://game/profile/tests/stage03_entrypoint.gd
python .agents/skills/wbc-production-art/scripts/verify_pack.py assets/source/art_r03/manifest.json
godot --headless --path . --export-release Web build/web/index.html
```
