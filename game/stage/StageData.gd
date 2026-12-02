extends RefCounted
## Static staging tables for every backdrop id.
##
## Two families of art:
##  * 易水十四景 (s01..s14): painterly parallax scenes described by
##    res://assets/易水十四景/scenes.json (canvas ~3040x640). Drawn with linear
##    filtering at INK_SCALE.
##  * 场景美术 layered pixel-art scenes (2160x720, one Sprite2D per layer in
##    <name>/<name>.tscn). Drawn with nearest filtering at PIXEL_SCALE so the
##    art pixel density matches the character sprites (1.55).
##
## Per backdrop:
##   foot   : art-space y of the walk line (placed at world y = GROUND_Y)
##   range  : art-space x range that is walkable [x0, x1]
##   zoom   : default camera zoom
##   weather/intensity/fog/grade/ambience : tasteful defaults
##   step   : footstep material (dirt | stone | wood | water)
##   back_row : y offset (world px) for actors with row = "back"

const GROUND_Y := 580.0
const INK_SCALE := 0.9
const PIXEL_SCALE := 1.55
const CATALOG := "res://assets/易水十四景/scenes.json"
const BOAT_TEXTURE := "res://assets/易水十四景/窄舟.png"
const LAYERED_DIR := "res://assets/场景美术/"

const INK_IDS := ["s01", "s02", "s03", "s04", "s05", "s06", "s07", "s08", "s09", "s10", "s11", "s12", "s13", "s14"]

## 易水十四景. "walk_depth": depth of the layer the actors stand on (all depths
## are normalised by it so the ground never slides under the actors).
## "fg": layer indices drawn in front of actors (with their depth).
## "water": layer index -> uv.y where the water starts inside that image.
const INK := {
	"s01": {"index": 0, "name": "柳岸候舟", "foot": 572.0, "range": [210.0, 2900.0], "walk_depth": 0.89,
		"fg": {}, "water": {0: 0.70}, "weather": "dust", "intensity": 0.6, "fog": 0.35, "grade": "dawn",
		"ambience": "amb_river", "step": "dirt", "zoom": 1.5},
	"s02": {"index": 1, "name": "古渡辞燕", "foot": 568.0, "range": [170.0, 2300.0], "walk_depth": 0.89,
		"fg": {}, "water": {0: 0.58}, "weather": "none", "intensity": 0.0, "fog": 0.55, "grade": "normal",
		"ambience": "amb_river", "step": "dirt", "zoom": 1.5},
	"s03": {"index": 2, "name": "月下行舟", "foot": 566.0, "range": [300.0, 2800.0], "walk_depth": 0.9,
		"fg": {}, "water": {3: 0.0, 4: 0.0}, "weather": "fireflies", "intensity": 0.35, "fog": 0.3, "grade": "night",
		"ambience": "amb_night", "step": "wood", "zoom": 1.4},
	"s04": {"index": 3, "name": "苇梢渡江", "foot": 560.0, "range": [500.0, 2800.0], "walk_depth": 0.61,
		"fg": {2: 1.16, 3: 1.16}, "water": {0: 0.0}, "weather": "reeds", "intensity": 0.8, "fog": 0.0, "grade": "day",
		"ambience": "amb_reeds", "step": "wood", "zoom": 1.4},
	"s05": {"index": 4, "name": "苇汀听风", "foot": 566.0, "range": [320.0, 2850.0], "walk_depth": 0.89,
		"fg": {3: 1.14}, "water": {2: 0.64}, "weather": "reeds", "intensity": 0.6, "fog": 0.25, "grade": "dusk",
		"ambience": "amb_reeds", "step": "wood", "zoom": 1.45},
	"s06": {"index": 5, "name": "沙岸对练", "foot": 500.0, "range": [260.0, 2960.0], "walk_depth": 0.73,
		"fg": {}, "water": {3: 0.0}, "weather": "leaves", "intensity": 0.45, "fog": 0.3, "grade": "dusk",
		"ambience": "amb_river", "step": "dirt", "zoom": 1.5},
	"s07": {"index": 6, "name": "青山入关", "foot": 536.0, "range": [80.0, 2980.0], "walk_depth": 1.0,
		"fg": {}, "water": {4: 0.33}, "weather": "leaves", "intensity": 0.55, "fog": 0.2, "grade": "day",
		"ambience": "amb_wind", "step": "stone", "zoom": 1.5},
	"s08": {"index": 7, "name": "朱帷过廊", "foot": 540.0, "range": [60.0, 2800.0], "walk_depth": 0.63,
		"fg": {}, "water": {}, "weather": "dust", "intensity": 0.6, "fog": 0.0, "grade": "dusk",
		"ambience": "amb_wind", "step": "wood", "zoom": 1.5, "depth_override": {0: 0.75}},
	"s09": {"index": 8, "name": "秦阙初见", "foot": 604.0, "range": [420.0, 2900.0], "walk_depth": 0.73,
		"fg": {2: 1.1}, "water": {}, "weather": "dust", "intensity": 0.5, "fog": 0.25, "grade": "normal",
		"ambience": "amb_wind", "step": "stone", "zoom": 1.5},
	"s10": {"index": 9, "name": "日轮秦宫", "foot": 612.0, "range": [2000.0, 3100.0], "walk_depth": 0.88,
		"fg": {}, "water": {}, "weather": "light_rays", "intensity": 0.7, "fog": 0.0, "grade": "dusk",
		"ambience": "amb_palace", "step": "stone", "zoom": 1.5},
	"s11": {"index": 10, "name": "雨庭入朝", "foot": 612.0, "range": [80.0, 3100.0], "walk_depth": 0.97,
		"fg": {}, "water": {1: 0.08}, "weather": "rain", "intensity": 1.0, "fog": 0.25, "grade": "rain",
		"ambience": "amb_rain", "step": "stone", "zoom": 1.5},
	"s12": {"index": 11, "name": "殿内展绢", "foot": 590.0, "range": [80.0, 2980.0], "walk_depth": 0.98,
		"fg": {}, "water": {}, "weather": "dust", "intensity": 0.7, "fog": 0.0, "grade": "palace",
		"ambience": "amb_palace", "step": "stone", "zoom": 1.5},
	"s13": {"index": 12, "name": "殿变失手", "foot": 566.0, "range": [120.0, 2940.0], "walk_depth": 0.98,
		"fg": {}, "water": {1: 0.0}, "weather": "none", "intensity": 0.0, "fog": 0.15, "grade": "ink",
		"ambience": "amb_palace", "step": "stone", "zoom": 1.5},
	"s14": {"index": 13, "name": "白汀归燕", "foot": 568.0, "range": [140.0, 1460.0], "walk_depth": 0.89,
		"fg": {2: 1.06}, "water": {0: 0.72}, "weather": "reeds", "intensity": 0.35, "fog": 0.45, "grade": "memory",
		"ambience": "amb_river", "step": "dirt", "zoom": 1.5},
}

## 场景美术 layered scenes. "src_mult" scales art made at a smaller canvas
## (燕秦交接日出 is 720x240) up to the 2160x720 reference before PIXEL_SCALE.
## "depth": exact layer-name -> depth overrides; anything else falls back to
## keyword rules in layer_depth(). Names in "fg" are drawn in front of actors.
const LAYERED := {
	"yan_ferry": {"folder": "燕渡送行", "foot": 497.0, "range": [40.0, 1300.0], "src_mult": 1.0,
		"weather": "petals", "intensity": 0.35, "fog": 0.45, "grade": "dawn", "ambience": "amb_river",
		"step": "stone", "zoom": 1.5,
		"depth": {"右岸芦苇": 0.82, "河水与倒影": 0.6},
		"fg": {}, "water": {"河水与倒影": 0.05}},
	"reed_mist": {"folder": "薄雾苇荡", "foot": 612.0, "range": [200.0, 1960.0], "src_mult": 1.0,
		"weather": "reeds", "intensity": 0.7, "fog": 0.6, "grade": "dawn", "ambience": "amb_reeds",
		"step": "wood", "zoom": 1.45,
		"depth": {"对岸疏林": 0.4, "河水与倒影": 0.75, "左岸阔叶树岛": 0.6, "中央乔木树岛": 0.6, "枯树小洲": 0.66,
			"左侧芦苇洲": 0.76, "中央左苇洲": 0.7, "中央右苇洲": 0.7, "右岸灌丛": 0.76, "右岸斜柳": 0.76,
			"右岸芦苇洲": 0.76, "左苇洲倒影": 0.76, "中洲树影": 0.6, "右苇洲倒影": 0.76},
		"fg": {"近景左芦苇": 1.22, "近景右芦苇": 1.22}, "water": {"河水与倒影": 0.0}},
	"sand_bank": {"folder": "靠岸比剑", "foot": 592.0, "range": [1090.0, 1985.0], "src_mult": 1.0,
		"weather": "leaves", "intensity": 0.25, "fog": 0.2, "grade": "dawn", "ambience": "amb_river",
		"step": "dirt", "zoom": 1.5,
		"depth": {"霞云": 0.1, "对岸树林": 0.45, "江面": 0.7, "朝霞水光": 0.7},
		"fg": {"前景滩石": 1.14, "左岸芦苇": 1.2, "沙岸草丛": 1.1, "右岸草丛": 1.12}, "water": {"江面": 0.0, "朝霞水光": 0.0}},
	"sunrise_boat": {"folder": "燕秦交接日出", "foot": 612.0, "range": [200.0, 1960.0], "src_mult": 3.0,
		"weather": "light_rays", "intensity": 0.6, "fog": 0.2, "grade": "dusk", "ambience": "amb_river",
		"step": "wood", "zoom": 1.4,
		"depth": {"夕阳与光晕": 0.06, "滩岸": 0.4, "水色": 0.5, "倒影 · 霞光与夕阳": 0.06, "倒影 · 云影": 0.1,
			"倒影 · 群山": 0.35, "倒影 · 枯苇滩": 0.42, "粼光与碎金": 0.5, "篙尖细浪": 0.5, "舟影": 0.5, "木舟": 0.5},
		"fg": {"近岸苇丛": 1.2}, "water": {"水色": 0.0, "粼光与碎金": 0.0}},
	"qin_pass": {"folder": "秦境关口", "foot": 512.0, "range": [40.0, 2120.0], "src_mult": 1.0,
		"weather": "dust", "intensity": 0.45, "fog": 0.15, "grade": "day", "ambience": "amb_wind",
		"step": "stone", "zoom": 1.5,
		"depth": {"远楼西一": 0.35, "远楼西二": 0.35, "远楼中一": 0.35, "远楼中二": 0.35, "远楼东": 0.35, "护城河": 1.0},
		"fg": {}, "water": {"护城河": 0.0}},
	"qin_city": {"folder": "城中市井", "foot": 515.0, "range": [30.0, 2130.0], "src_mult": 1.0,
		"weather": "dust", "intensity": 0.35, "fog": 0.0, "grade": "day", "ambience": "amb_city",
		"step": "stone", "zoom": 1.5,
		"depth": {"城后树林": 0.4, "远处城墙": 0.45, "西一远楼": 0.45, "西二远楼": 0.45, "中段城楼": 0.45,
			"东段主城楼": 0.45, "东段角楼": 0.45, "城下树林": 0.5, "内街远屋": 0.72},
		"fg": {"左上老树": 1.12, "左岸前景水草": 1.2, "右岸前景水草": 1.2}, "water": {"河面与倒影": 0.0}},
	"palace_gate": {"folder": "宫门外朝", "foot": 590.0, "range": [40.0, 2040.0], "src_mult": 1.0,
		"weather": "rain", "intensity": 1.0, "fog": 0.3, "grade": "rain", "ambience": "amb_rain",
		"step": "stone", "zoom": 1.5,
		"depth": {"远处城墙": 0.35, "远城望楼": 0.35, "中景望楼": 0.45, "山下树丛": 0.3, "西侧宫墙": 0.72,
			"西侧角楼": 0.72, "远处门楼": 0.6, "西配殿": 0.76, "正殿门廊": 0.9, "正殿上层瓦檐": 0.9,
			"正殿前檐": 0.9, "宫台与石栏": 0.9, "御道石阶": 0.9, "朱柱": 0.9},
		# v1.5: 前景廊柱是画面右缘的收边，不再做视差滑动（否则会滑到画面中间挡住人、露出柱后空景）。
		"fg": {"前景廊柱与挑檐": 1.0, "前景廊柱倒影": 1.0}, "water": {"雨庭石地与倒影": 0.0}},
	"throne_hall": {"folder": "殿内献图", "foot": 600.0, "range": [50.0, 2110.0], "src_mult": 1.0,
		"weather": "dust", "intensity": 0.6, "fog": 0.0, "grade": "palace", "ambience": "amb_palace",
		"step": "stone", "zoom": 1.5,
		"depth": {"后殿墙壁": 0.8, "梁架与彩枋": 0.85, "丹陛左右侧阶": 0.9, "中央石阶": 0.9, "金龙屏风": 0.88,
			"御座": 0.9, "御前漆案": 0.9, "御前铜器": 0.9, "御座左铜灯": 0.9, "御座右铜灯": 0.9, "铜灯": 0.95,
			"幡": 0.9, "西外殿柱": 0.96, "西侧殿柱": 0.96, "御座左殿柱": 0.92, "御座右殿柱": 0.92, "盘龙柱": 0.97},
		"fg": {}, "water": {"殿前石地与倒影": 0.0}},
	"ruined_ferry": {"folder": "故渡归燕", "foot": 508.0, "range": [30.0, 1480.0], "src_mult": 1.0,
		"weather": "embers", "intensity": 0.3, "fog": 0.5, "grade": "night", "ambience": "amb_night",
		"step": "stone", "zoom": 1.5,
		"depth": {"月亮": 0.06, "月光倒影": 0.06, "河水与倒影": 0.6},
		"fg": {"岸脚枯苇": 1.12, "近景石滩与枯苇": 1.2}, "water": {"河水与倒影": 0.03, "月光倒影": 0.0}},
}

## Keyword rules for layered-scene depth (first match wins).
const DEPTH_RULES := [
	["天空", 0.04], ["雨云", 0.04], ["夜云", 0.04], ["晨雾", 0.04], ["暮色", 0.04], ["晨云", 0.04], ["云", 0.08],
	["月", 0.06], ["夕阳", 0.06], ["日", 0.06],
	["远山", 0.18], ["远岭", 0.18],
	["近山", 0.32], ["山林", 0.32], ["中景", 0.3], ["主峰", 0.34], ["峭壁", 0.34], ["青峰", 0.34], ["山群", 0.34], ["金岭", 0.34],
	["远汀", 0.42], ["对岸", 0.5], ["远楼", 0.5], ["远处", 0.5], ["望楼", 0.45],
]


static func is_ink(id: String) -> bool:
	return INK.has(id)


static func is_layered(id: String) -> bool:
	return LAYERED.has(id)


static func has_backdrop(id: String) -> bool:
	return INK.has(id) or LAYERED.has(id)


static func entry(id: String) -> Dictionary:
	if INK.has(id):
		return INK[id]
	if LAYERED.has(id):
		return LAYERED[id]
	return {}


## Depth for a layered-scene layer by its (number-stripped) name.
static func layer_depth(scene: Dictionary, layer_name: String) -> float:
	var overrides: Dictionary = scene.get("depth", {})
	if overrides.has(layer_name):
		return float(overrides[layer_name])
	for key in overrides.keys():
		if layer_name.find(str(key)) >= 0:
			return float(overrides[key])
	for rule in DEPTH_RULES:
		if layer_name.find(str(rule[0])) >= 0:
			return float(rule[1])
	return 1.0


## Foreground depth (>1) if the layer is drawn in front of actors, else 0.
static func layer_fg(scene: Dictionary, layer_name: String) -> float:
	var fg: Dictionary = scene.get("fg", {})
	if fg.has(layer_name):
		return float(fg[layer_name])
	for key in fg.keys():
		if layer_name.find(str(key)) >= 0:
			return float(fg[key])
	return 0.0


## uv.y where water shimmer starts, or -1 for none.
static func layer_water(scene: Dictionary, layer_name: String) -> float:
	var w: Dictionary = scene.get("water", {})
	if w.has(layer_name):
		return float(w[layer_name])
	return -1.0


## Strip the "_N" suffix Godot scene node names carry in 场景美术 scenes.
static func clean_layer_name(node_name: String) -> String:
	var i := node_name.rfind("_")
	if i > 0 and node_name.substr(i + 1).is_valid_int():
		return node_name.substr(0, i)
	return node_name


## Colour grade presets used by Stage.set_grade().
## tint: world CanvasModulate. The rest drive the post-process shader.
const GRADES := {
	"normal": {"tint": Color(1, 1, 1), "desat": 0.0, "contrast": 1.0, "bright": 0.0, "vignette": 0.28, "grain": 0.025,
		"sepia": 0.0, "keep_red": 0.0, "shade": Color(1, 1, 1), "vcolor": Color(0.04, 0.035, 0.03)},
	"dawn": {"tint": Color(1.0, 0.96, 0.92), "desat": 0.05, "contrast": 1.02, "bright": 0.01, "vignette": 0.3, "grain": 0.03,
		"sepia": 0.0, "keep_red": 0.0, "shade": Color(1.04, 0.98, 0.94), "vcolor": Color(0.10, 0.07, 0.08)},
	"day": {"tint": Color(1, 1, 1), "desat": 0.0, "contrast": 1.05, "bright": 0.015, "vignette": 0.22, "grain": 0.02,
		"sepia": 0.0, "keep_red": 0.0, "shade": Color(1.03, 1.01, 0.97), "vcolor": Color(0.06, 0.05, 0.04)},
	"dusk": {"tint": Color(1.0, 0.92, 0.84), "desat": 0.04, "contrast": 1.06, "bright": 0.0, "vignette": 0.36, "grain": 0.03,
		"sepia": 0.0, "keep_red": 0.0, "shade": Color(1.06, 0.95, 0.86), "vcolor": Color(0.12, 0.05, 0.04)},
	"night": {"tint": Color(0.7, 0.76, 0.95), "desat": 0.2, "contrast": 1.06, "bright": -0.04, "vignette": 0.5, "grain": 0.035,
		"sepia": 0.0, "keep_red": 0.3, "shade": Color(0.9, 0.95, 1.08), "vcolor": Color(0.01, 0.015, 0.04)},
	"rain": {"tint": Color(0.84, 0.88, 0.96), "desat": 0.22, "contrast": 1.05, "bright": -0.02, "vignette": 0.42, "grain": 0.035,
		"sepia": 0.0, "keep_red": 0.55, "shade": Color(0.95, 0.98, 1.04), "vcolor": Color(0.02, 0.03, 0.05)},
	"palace": {"tint": Color(1.0, 0.9, 0.8), "desat": 0.05, "contrast": 1.1, "bright": -0.02, "vignette": 0.5, "grain": 0.03,
		"sepia": 0.0, "keep_red": 0.0, "shade": Color(1.05, 0.96, 0.88), "vcolor": Color(0.06, 0.02, 0.01)},
	"ink": {"tint": Color(1, 1, 1), "desat": 0.94, "contrast": 1.16, "bright": 0.02, "vignette": 0.38, "grain": 0.05,
		"sepia": 0.1, "keep_red": 0.9, "shade": Color(1.0, 0.98, 0.94), "vcolor": Color(0.05, 0.045, 0.04)},
	"blood": {"tint": Color(1.0, 0.62, 0.58), "desat": 0.45, "contrast": 1.2, "bright": -0.04, "vignette": 0.62, "grain": 0.05,
		"sepia": 0.0, "keep_red": 1.0, "shade": Color(1.12, 0.72, 0.68), "vcolor": Color(0.16, 0.0, 0.0)},
	"memory": {"tint": Color(1.0, 0.97, 0.92), "desat": 0.55, "contrast": 0.94, "bright": 0.04, "vignette": 0.5, "grain": 0.07,
		"sepia": 0.6, "keep_red": 0.3, "shade": Color(1.04, 0.98, 0.9), "vcolor": Color(0.2, 0.15, 0.1)},
}


static func grade(preset: String) -> Dictionary:
	if GRADES.has(preset):
		return GRADES[preset]
	var g: Dictionary = (GRADES["normal"] as Dictionary).duplicate()
	if preset.begins_with("#") and preset.length() >= 7:
		g["tint"] = Color(preset)
	return g


## Fallback tints for actors whose sprite sheet is missing (tinted jingke).
const FALLBACK_TINT := {
	"prince_dan": Color(1.5, 1.45, 1.35), "gao_jianli": Color(1.3, 1.32, 1.4),
	"white_guest_a": Color(1.7, 1.7, 1.65), "white_guest_b": Color(1.65, 1.62, 1.58), "white_guest_c": Color(1.6, 1.6, 1.62),
	"qin_king": Color(0.55, 0.32, 0.3), "qin_sword": Color(0.5, 0.48, 0.5), "qin_spear": Color(0.48, 0.5, 0.48),
	"qin_crossbow": Color(0.52, 0.5, 0.45), "qin_captain": Color(0.6, 0.35, 0.32), "bandit_sword": Color(0.78, 0.62, 0.45),
	"bandit_spear": Color(0.72, 0.6, 0.42), "bandit_chief": Color(0.7, 0.45, 0.35), "xia_wuju": Color(0.9, 0.85, 0.7),
	"meng_jia": Color(0.85, 0.6, 0.45), "qinwuyang": Color(1.0, 0.9, 0.85),
}


static func fallback_tint(id: String) -> Color:
	if FALLBACK_TINT.has(id):
		return FALLBACK_TINT[id]
	if id.begins_with("npc_qin"):
		return Color(0.6, 0.55, 0.52)
	if id.begins_with("npc_"):
		return Color(1.15, 1.08, 0.95)
	return Color(0.9, 0.9, 0.9)
