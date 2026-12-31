# R02 microbe expansion
Original ImageGen designs, using WBC R01 masters and runtime register as references. This is a visual expansion, not a stage/balance update.

- 6 normal concepts, row-major: Acid Amoeba, Spirillum, Coccus Cluster, Violet Phage, Fungal Spore, Chitin Parasite. Soft glow in source sheet is **concept only**; it is not clean enough to use directly as an atlas.
- 3 boss concepts: Acid Matron, Phage Tyrant, Spore Colossus.
- Stage 03 Lymphatic Grove: emerald lymphatic chamber. Concept only; no stage unlock, combat, collision or wave changes.
- Acid Amoeba: independently authored 8-pose runtime skin for existing Spike. Deterministically selected by positive enemy actor ID divisible by 3; all stats, HP bar, animation timings, hitboxes, AI, rewards, seed and pose grid are unchanged. One additional 128×64 atlas, no additional draw calls per actor. The pilot is a compact production interpretation of the amoeba concept; not a new combat species.

All raw masters retain original PNG bytes under the source .gdignore. Manifest records dimensions, SHA256, region layouts, exact source references and art brief. Repack with the repo skill's pack_actor.py; run verify_pack.py against manifest.json. Art structural QA is not a gameplay screenshot or physical phone FPS benchmark.
