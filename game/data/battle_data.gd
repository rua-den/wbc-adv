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
