extends RefCounted
## Authored data for the fictional arena only. Durations are at 20 game ticks/s.

const ALLIES := {
	"neutrophil": {"hp": 157, "damage": 25, "interval": 14, "range": 23, "move": 5, "role": "melee"},
	"monocyte": {"hp": 305, "damage": 24, "interval": 23, "range": 26, "move": 4, "role": "blocker"},
	"lymphocyte": {"hp": 115, "damage": 24, "interval": 19, "range": 118, "move": 4, "role": "ranged"},
	"eosinophil": {"hp": 155, "damage": 29, "interval": 25, "range": 75, "move": 4, "role": "area"},
	"basophil": {"hp": 151, "damage": 18, "interval": 22, "range": 96, "move": 4, "role": "support"},
}

const MONOCYTE_DAMAGE_PERCENT := 74
const EOSINOPHIL_SPLASH_RADIUS := 43
const BASOPHIL_SHIELD_REACH := 112

# One unlocked technique may be equipped per run. These are the canonical
# display and simulation parameters; the base values match the existing roles.
const MASTERY_XP_REQUIRED := 20
const MASTERY_COST := 30
const MASTERY_TECHNIQUES := {
	"neutrophil": {
		"label": "Nhịp tấn công",
		"description": "Giảm hồi đòn cơ bản từ 0,70 còn 0,65 giây.",
		"stat": "attack_interval_ticks", "base": ALLIES["neutrophil"]["interval"], "value": 13,
	},
	"monocyte": {
		"label": "Chắn đòn",
		"description": "Chỉ chịu 70% sát thương thay vì 74%, trước khi tính khiên.",
		"stat": "blocker_damage_percent", "base": MONOCYTE_DAMAGE_PERCENT, "value": 70,
	},
	"lymphocyte": {
		"label": "Tầm bắn xa",
		"description": "Tăng tầm bắn từ 118 lên 130 px.",
		"stat": "attack_range_px", "base": ALLIES["lymphocyte"]["range"], "value": 130,
	},
	"eosinophil": {
		"label": "Lan rộng",
		"description": "Tăng bán kính sát thương lan từ 43 lên 47 px.",
		"stat": "splash_radius_px", "base": EOSINOPHIL_SPLASH_RADIUS, "value": 47,
	},
	"basophil": {
		"label": "Khiên vươn xa",
		"description": "Tăng tầm cấp khiên từ 112 lên 124 px.",
		"stat": "shield_reach_px", "base": BASOPHIL_SHIELD_REACH, "value": 124,
	},
}

const ENEMIES := {
	"spike": {"hp": 43, "damage": 8, "interval": 17, "range": 19, "move": 4, "role": "melee"},
	"rod": {"hp": 91, "damage": 13, "interval": 25, "range": 25, "move": 3, "role": "bruiser"},
	"prism": {"hp": 62, "damage": 12, "interval": 25, "range": 92, "move": 3, "role": "ranged"},
	"acid_amoeba": {"hp": 48, "damage": 8, "interval": 16, "range": 19, "move": 5, "role": "melee"},
	"spirillum": {"hp": 52, "damage": 9, "interval": 18, "range": 22, "move": 5, "role": "melee"},
	"coccus_cluster": {"hp": 110, "damage": 13, "interval": 26, "range": 25, "move": 3, "role": "bruiser"},
	"violet_phage": {"hp": 66, "damage": 12, "interval": 26, "range": 104, "move": 3, "role": "ranged"},
	"fungal_spore": {"hp": 75, "damage": 11, "interval": 24, "range": 80, "move": 3, "role": "ranged"},
	"chitin_parasite": {"hp": 104, "damage": 15, "interval": 24, "range": 27, "move": 3, "role": "bruiser"},
	"acid_matron": {"hp": 560, "damage": 14, "interval": 28, "range": 36, "move": 2, "role": "boss"},
	"phage_tyrant": {"hp": 780, "damage": 15, "interval": 27, "range": 43, "move": 2, "role": "boss"},
	"spore_colossus": {"hp": 1300, "damage": 17, "interval": 26, "range": 37, "move": 2, "role": "boss"},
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

# One family from W3 and W6; two distinct families can coexist at rank 1.
const SYNERGY_VALUES := {
	"attack": {1: 25, 2: 42},
	"defense": {1: 8, 2: 14},
	"balanced": {1: 6, 2: 10},
}
const SYNERGY_SHARED_CD := {
	"defense": {1: 60, 2: 40},
	"balanced": {1: 40, 2: 30},
}
const SYNERGY_ATTACK_WINDOW := 40
const SYNERGY_ATTACK_LOCK := 40
const SYNERGY_GUARD_REACH := 96
const SYNERGY_SHIELD_CAP := 36
const SYNERGY_DESCRIPTIONS := {
	"attack": {
		1: "Liên kích I: đồng đội khác đánh cùng địch trong 2s, đòn sau +25%; hồi 2s/địch.",
		2: "Liên kích II: đồng đội khác đánh cùng địch trong 2s, đòn sau +42%; hồi 2s/địch.",
	},
	"defense": {
		1: "Hộ vệ I: khi mất HP, đồng đội gần (96px) cấp 8 khiên; tối đa 36, hồi chung 3s.",
		2: "Hộ vệ II: khi mất HP, đồng đội gần (96px) cấp 14 khiên; tối đa 36, hồi chung 2s.",
	},
	"balanced": {
		1: "Tiếp nhịp I: hạ địch giảm 0,30s hồi đòn còn lại của một đồng đội; hồi chung 2s.",
		2: "Tiếp nhịp II: hạ địch giảm 0,50s hồi đòn còn lại của một đồng đội; hồi chung 1,5s.",
	},
}
const PERK_SURGE_BONUS := 24
const PERK_SURGE_HEAL := 0
const PERK_BULWARK_BONUS := 20
const PERK_BULWARK_HEAL := 25
const PERK_TEMPO_BONUS := 15
const PERK_TEMPO_HEAL := 25
const PERK_PRECISION_BONUS := 27
const PERK_PRECISION_HEAL := 0
const PERK_AEGIS_BONUS := 24
const PERK_AEGIS_HEAL := 35
const PERK_FLOW_BONUS := 17
const PERK_FLOW_HEAL := 35
const PERKS := {
	3: [
		{"id":"surge","label":"Xung lực","description":"+%d%% sát thương cả đội" % PERK_SURGE_BONUS,"base_description":"+%d%% sát thương cả đội" % PERK_SURGE_BONUS,"preset":"attack","family":"attack","bonus_percent":PERK_SURGE_BONUS,"heal_percent":PERK_SURGE_HEAL},
		{"id":"bulwark","label":"Khiên lõi","description":"Giảm %d%% sát thương nhận; hồi %d%% HP lõi" % [PERK_BULWARK_BONUS, PERK_BULWARK_HEAL],"base_description":"Giảm %d%% sát thương nhận; hồi %d%% HP lõi" % [PERK_BULWARK_BONUS, PERK_BULWARK_HEAL],"preset":"defense","family":"defense","bonus_percent":PERK_BULWARK_BONUS,"heal_percent":PERK_BULWARK_HEAL},
		{"id":"tempo","label":"Nhịp bền","description":"Giảm hồi đòn %d%%; hồi %d%% HP đồng đội" % [PERK_TEMPO_BONUS, PERK_TEMPO_HEAL],"base_description":"Giảm hồi đòn %d%%; hồi %d%% HP đồng đội" % [PERK_TEMPO_BONUS, PERK_TEMPO_HEAL],"preset":"balanced","family":"balanced","bonus_percent":PERK_TEMPO_BONUS,"heal_percent":PERK_TEMPO_HEAL},
	],
	6: [
		{"id":"precision","label":"Chính xác","description":"+%d%% sát thương cả đội" % PERK_PRECISION_BONUS,"base_description":"+%d%% sát thương cả đội" % PERK_PRECISION_BONUS,"preset":"attack","family":"attack","bonus_percent":PERK_PRECISION_BONUS,"heal_percent":PERK_PRECISION_HEAL},
		{"id":"aegis","label":"Giáp sáng","description":"Giảm %d%% sát thương nhận; hồi %d%% HP lõi" % [PERK_AEGIS_BONUS, PERK_AEGIS_HEAL],"base_description":"Giảm %d%% sát thương nhận; hồi %d%% HP lõi" % [PERK_AEGIS_BONUS, PERK_AEGIS_HEAL],"preset":"defense","family":"defense","bonus_percent":PERK_AEGIS_BONUS,"heal_percent":PERK_AEGIS_HEAL},
		{"id":"flow","label":"Đồng nhịp","description":"Giảm hồi đòn %d%%; hồi %d%% HP đồng đội" % [PERK_FLOW_BONUS, PERK_FLOW_HEAL],"base_description":"Giảm hồi đòn %d%%; hồi %d%% HP đồng đội" % [PERK_FLOW_BONUS, PERK_FLOW_HEAL],"preset":"balanced","family":"balanced","bonus_percent":PERK_FLOW_BONUS,"heal_percent":PERK_FLOW_HEAL},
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

# Three themed bosses in separate waves; bounded packs and staged arrival.
const STAGE03_WAVES := [
	{"gap":160,"packs":[["acid_amoeba","spirillum"],["acid_amoeba"],["spirillum"],["coccus_cluster"],["acid_amoeba","spirillum"]],"bands":[0,2,1,0,2]},
	{"gap":180,"packs":[["coccus_cluster"],["spirillum","acid_amoeba"],["chitin_parasite"],["coccus_cluster"],["acid_amoeba","spirillum"],["chitin_parasite"]],"bands":[1,0,2,1,2,0]},
	{"gap":180,"packs":[["violet_phage"],["acid_amoeba","spirillum"],["fungal_spore"],["coccus_cluster","spirillum"],["violet_phage"],["chitin_parasite","acid_amoeba"]],"bands":[0,2,1,0,2,1]},
	{"gap":190,"packs":[["acid_amoeba","spirillum"],["coccus_cluster"],["acid_matron"],["fungal_spore"],["acid_amoeba"],["chitin_parasite"]],"bands":[0,2,1,0,2,1]},
	{"gap":200,"packs":[["coccus_cluster","spirillum"],["violet_phage","acid_amoeba"],["fungal_spore"],["chitin_parasite"],["spirillum","fungal_spore"],["coccus_cluster"]],"bands":[2,1,0,2,0,1]},
	{"gap":190,"packs":[["acid_amoeba","violet_phage"],["coccus_cluster"],["spirillum","fungal_spore"],["chitin_parasite","acid_amoeba"],["violet_phage"],["fungal_spore","spirillum"]],"bands":[0,1,2,0,1,2]},
	{"gap":200,"packs":[["violet_phage","spirillum"],["coccus_cluster"],["phage_tyrant"],["fungal_spore"],["chitin_parasite"],["acid_amoeba","spirillum"]],"bands":[2,0,1,0,2,1]},
	{"gap":185,"packs":[["chitin_parasite","fungal_spore"],["spirillum","acid_amoeba"],["violet_phage","coccus_cluster"],["fungal_spore"],["chitin_parasite","spirillum"],["violet_phage","acid_amoeba"],["coccus_cluster"]],"bands":[0,2,1,2,0,1,2]},
	{"gap":185,"packs":[["chitin_parasite","violet_phage"],["coccus_cluster","fungal_spore"],["spirillum","acid_amoeba"],["chitin_parasite"],["violet_phage","fungal_spore"],["coccus_cluster","spirillum"],["acid_amoeba","fungal_spore"]],"bands":[1,0,2,1,0,2,1]},
	{"gap":190,"packs":[["fungal_spore","acid_amoeba"],["coccus_cluster","spirillum"],["violet_phage"],["spore_colossus"],["chitin_parasite"],["fungal_spore","spirillum"],["violet_phage","acid_amoeba"],["coccus_cluster"]],"bands":[0,2,1,1,0,2,0,2]},
]

const STAGES := {
	"stage01": {
		"id": "stage01", "name": "Phòng tuyến mạch máu",
		"arena_path": "res://assets/art_r01/stage01.png", "boss_sprite": "res://assets/sprites/boss.png",
		"boss_name": "Boss", "waves": WAVES,
	},
	"stage03": {
		"id": "stage03", "name": "Rừng bạch huyết",
		"arena_path": "res://assets/art_r03/stage03.png", "boss_sprite": "res://assets/art_r03/spore_colossus.png",
		"boss_name": "Spore Colossus", "waves": STAGE03_WAVES, "ingress": [85, 180, 275],
		"boss_patterns": {"acid_matron": "anchor", "phage_tyrant": "far_ally", "spore_colossus": "sweep"},
		"boss_hazard": {"initial_cd": 48, "phase1": {"duration": 26, "radius": 34, "power": 70, "cd": 76},
			"phase2": {"duration": 22, "radius": 42, "power": 76, "cd": 40, "offset": 26, "entry_cd": 14}},
	},
	"stage02": {
		"id": "stage02", "name": "Ngã ba mạch",
		"arena_path": "res://assets/art_r01/stage02.png", "boss_sprite": "res://assets/stages/stage02/boss.png",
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
