extends RefCounted
## Authored data for the fictional arena only. Durations are at 20 game ticks/s.

const ALLIES := {
	"neutrophil": {"hp": 157, "damage": 25, "interval": 14, "range": 23, "move": 5, "role": "melee"},
	"monocyte": {"hp": 305, "damage": 24, "interval": 23, "range": 26, "move": 4, "role": "blocker"},
	"lymphocyte": {"hp": 115, "damage": 24, "interval": 19, "range": 118, "move": 4, "role": "ranged"},
	"eosinophil": {"hp": 155, "damage": 29, "interval": 25, "range": 75, "move": 4, "role": "area"},
	"basophil": {"hp": 151, "damage": 18, "interval": 22, "range": 96, "move": 4, "role": "support"},
}

const ENEMIES := {
	"spike": {"hp": 43, "damage": 8, "interval": 17, "range": 19, "move": 4, "role": "melee"},
	"rod": {"hp": 91, "damage": 13, "interval": 25, "range": 25, "move": 3, "role": "bruiser"},
	"prism": {"hp": 62, "damage": 12, "interval": 25, "range": 92, "move": 3, "role": "ranged"},
	"boss": {"hp": 1020, "damage": 18, "interval": 26, "range": 36, "move": 2, "role": "boss"},
}

# Gaps keep arrival readable; the field still resolves naturally under 2x/4x.
const WAVES := [
	{"gap": 160, "packs": [["spike"], ["spike", "spike"], ["spike"], ["rod"], ["spike", "spike"]]},
	{"gap": 180, "packs": [["spike", "spike"], ["rod"], ["spike", "rod"], ["rod"], ["spike", "spike"], ["spike", "rod"]]},
	{"gap": 180, "packs": [["spike", "spike"], ["rod", "spike"], ["rod"], ["spike", "spike", "spike"], ["rod", "spike"], ["rod", "rod"]]},
	{"gap": 190, "packs": [["prism"], ["spike", "prism"], ["rod", "spike"], ["rod", "prism"], ["spike", "spike"], ["rod", "spike", "prism"]]},
	{"gap": 200, "packs": [["rod", "spike"], ["prism", "spike"], ["rod", "rod"], ["prism", "spike", "spike"], ["rod", "prism"], ["rod", "spike", "prism"]]},
	{"gap": 180, "packs": [["spike", "spike", "prism"], ["rod", "spike"], ["rod", "prism"], ["rod", "rod"], ["spike", "prism", "spike"], ["rod", "prism"], ["rod", "rod", "spike"]]},
	{"gap": 200, "packs": [["rod", "spike", "prism"], ["spike", "spike", "spike"], ["rod", "prism"], ["rod", "spike", "spike"], ["rod", "prism", "prism"], ["rod", "rod", "spike"]]},
	{"gap": 180, "packs": [["spike", "prism", "spike"], ["rod", "rod"], ["rod", "spike", "prism"], ["spike", "spike", "prism"], ["rod", "prism"], ["rod", "rod", "spike"], ["rod", "prism", "prism"]]},
	{"gap": 170, "packs": [["rod", "rod"], ["rod", "prism", "spike"], ["spike", "spike", "prism"], ["rod", "spike", "rod"], ["prism", "prism", "spike"], ["rod", "prism", "prism"], ["rod", "rod", "spike"]]},
	{"gap": 170, "packs": [["spike", "rod"], ["rod", "prism"], ["spike", "prism", "spike"], ["rod", "rod"], ["boss"], ["spike", "prism"], ["rod", "prism"], ["spike", "spike"]]},
]

const PERKS := {
	3: [
		{"id": "surge", "label": "Xung lực", "description": "+28% sát thương cả đội", "preset": "attack"},
		{"id": "bulwark", "label": "Khiên lõi", "description": "Giảm 22% sát thương nhận; hồi 25% HP lõi", "preset": "defense"},
		{"id": "tempo", "label": "Nhịp bền", "description": "Giảm hồi đòn 18%; hồi 25% HP đồng đội", "preset": "balanced"},
	],
	6: [
		{"id": "precision", "label": "Chính xác", "description": "+34% sát thương cả đội", "preset": "attack"},
		{"id": "aegis", "label": "Giáp sáng", "description": "Giảm 26% sát thương nhận; hồi 35% HP lõi", "preset": "defense"},
		{"id": "flow", "label": "Đồng nhịp", "description": "Giảm hồi đòn 20%; hồi 35% HP đồng đội", "preset": "balanced"},
	],
}

# Authored three-ingress packs. The normal enemy definitions and tier/wave
# scaling above are deliberately shared with Stage01.
const STAGE02_WAVES := [
	{"gap": 160, "packs": [["spike", "spike"], ["rod"], ["spike"], ["rod", "spike"], ["spike", "spike"]], "bands": [0, 2, 1, 0, 2]},
	{"gap": 185, "packs": [["rod"], ["spike", "spike"], ["rod", "spike"], ["spike", "spike"], ["rod", "spike"], ["rod"]], "bands": [1, 0, 2, 1, 2, 0]},
	{"gap": 180, "packs": [["spike", "rod"], ["spike", "spike"], ["rod"], ["rod", "spike"], ["spike", "spike", "spike"], ["rod", "rod"]], "bands": [2, 0, 1, 2, 0, 1]},
	{"gap": 190, "packs": [["prism", "spike"], ["rod", "spike"], ["prism"], ["spike", "spike"], ["rod", "prism"], ["spike", "rod"]], "bands": [0, 2, 1, 0, 2, 1]},
	{"gap": 200, "packs": [["rod", "prism"], ["spike", "spike"], ["rod", "spike"], ["prism", "spike"], ["rod", "rod"], ["spike", "prism"]], "bands": [2, 0, 1, 2, 1, 0]},
	{"gap": 180, "packs": [["prism", "spike"], ["rod", "spike"], ["rod", "prism"], ["spike", "spike", "spike"], ["rod", "rod"], ["prism", "rod"], ["rod", "spike"]], "bands": [0, 1, 2, 0, 2, 1, 0]},
	{"gap": 200, "packs": [["rod", "spike", "prism"], ["rod", "spike"], ["prism", "spike"], ["rod", "rod"], ["spike", "prism"], ["rod", "spike"]], "bands": [2, 1, 0, 2, 0, 1]},
	{"gap": 180, "packs": [["prism", "rod"], ["spike", "spike", "spike"], ["rod", "prism"], ["spike", "rod"], ["prism", "prism"], ["rod", "spike"], ["rod", "rod"]], "bands": [1, 2, 0, 1, 0, 2, 1]},
	{"gap": 175, "packs": [["rod", "spike"], ["prism", "rod"], ["spike", "prism", "spike"], ["rod", "spike"], ["rod", "prism"], ["rod", "rod"], ["spike", "prism"]], "bands": [0, 2, 1, 0, 1, 2, 0]},
	{"gap": 185, "packs": [["prism", "spike"], ["rod", "rod"], ["spike", "rod"], ["boss"], ["prism", "spike"], ["rod", "prism"], ["spike", "rod"], ["spike", "spike"]], "bands": [2, 0, 1, 1, 0, 2, 1, 2]},
]

const STAGES := {
	"stage01": {
		"id": "stage01", "name": "Phòng tuyến mạch máu",
		"arena_path": "res://assets/arena.png", "boss_sprite": "res://assets/sprites/boss.png",
		"boss_name": "Boss", "waves": WAVES,
	},
	"stage02": {
		"id": "stage02", "name": "Ngã ba mạch",
		"arena_path": "res://assets/stages/stage02/arena.png", "boss_sprite": "res://assets/stages/stage02/boss.png",
		"boss_name": "Nang Chúa", "waves": STAGE02_WAVES, "ingress": [85, 180, 275],
		"boss_stats": {"hp": 1170, "damage": 16, "interval": 27, "range": 36, "move": 2, "role": "boss"},
		"boss_hazard": {"initial_cd": 44, "phase1": {"duration": 24, "radius": 35, "power": 72, "cd": 65},
			"phase2": {"duration": 20, "radius": 40, "power": 76, "cd": 30, "offset": 26, "entry_cd": 12}},
	},
}

## A run owns its definition. Callers cannot mutate canonical arrays/dicts.
static func resolve_stage(stage_id: String) -> Dictionary:
	var definition: Dictionary = STAGES.get(stage_id, {})
	return definition.duplicate(true)
