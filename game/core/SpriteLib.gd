extends Node
## Autoload "SpriteLib": builds SpriteFrames for characters from a manifest so
## every character (old and new) is created the same way.
##
## Manifest: res://assets/characters/<id>/sprite.json
## {
##   "id": "qin_king", "display_name": "秦王",
##   "frame_size": [288, 144],      # cell size in the sheet
##   "anchor": [144, 126],          # feet position inside a cell
##   "scale": 1.55,                 # default world scale
##   "filter": "nearest",
##   "animations": {
##     "idle": {"file": "idle.png", "columns": 8, "frames": 8, "fps": 8, "loop": true},
##     ...                           # "file" may also be a full res:// path
##   }
## }
## Standard combat animation names: idle, move, run, light, light2, heavy, dash,
## guard, jump, skill, hurt. NPCs may only have idle / move (+ extras).

const CHAR_DIR := "res://assets/characters/"

var _info := {}
var _frames := {}


func has(id: String) -> bool:
	return ResourceLoader.exists(CHAR_DIR + id + "/sprite.json") or FileAccess.file_exists(CHAR_DIR + id + "/sprite.json")


func info(id: String) -> Dictionary:
	if _info.has(id):
		return _info[id]
	var path := CHAR_DIR + id + "/sprite.json"
	var data := {}
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			data = parsed
	if data.is_empty():
		push_warning("SpriteLib: no manifest for '%s'" % id)
		data = {"id": id, "frame_size": [288, 144], "anchor": [144, 126], "scale": 1.55, "animations": {}}
	_info[id] = data
	return data


func display_name(id: String) -> String:
	return str(info(id).get("display_name", id))


func frames(id: String) -> SpriteFrames:
	if _frames.has(id):
		return _frames[id]
	var data := info(id)
	var fs: Array = data.get("frame_size", [288, 144])
	var fw := int(fs[0])
	var fh := int(fs[1])
	var sf := SpriteFrames.new()
	var anims: Dictionary = data.get("animations", {})
	for anim_name in anims.keys():
		var a: Dictionary = anims[anim_name]
		var file: String = str(a.get("file", anim_name + ".png"))
		var path := file if file.begins_with("res://") else CHAR_DIR + id + "/" + file
		var tex := texture(path)
		if tex == null:
			push_warning("SpriteLib: missing sheet %s" % path)
			continue
		var cols := int(a.get("columns", maxi(1, tex.get_width() / fw)))
		var count := int(a.get("frames", cols))
		var start := int(a.get("start", 0))
		sf.add_animation(anim_name)
		var fps := float(a.get("fps", 12))
		var milliseconds: Array = a.get("milliseconds", [])
		sf.set_animation_speed(anim_name, fps)
		sf.set_animation_loop(anim_name, bool(a.get("loop", false)))
		for i in range(start, start + count):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((i % cols) * fw, (i / cols) * fh, fw, fh)
			var f := i - start
			var weight := maxf(0.01, float(milliseconds[f]) * fps / 1000.0) if f < milliseconds.size() else 1.0
			sf.add_frame(anim_name, at, weight)
	if sf.has_animation("default") and sf.get_animation_names().size() > 1:
		sf.remove_animation("default")
	_frames[id] = sf
	return sf


## Offset to apply to a centered AnimatedSprite2D (before scaling is applied by
## the parent) so that the manifest anchor (feet) sits at the node origin.
func anchor_offset(id: String) -> Vector2:
	var data := info(id)
	var fs: Array = data.get("frame_size", [288, 144])
	var an: Array = data.get("anchor", [fs[0] * 0.5, fs[1]])
	return Vector2(float(fs[0]) * 0.5 - float(an[0]), float(fs[1]) * 0.5 - float(an[1]))


func default_scale(id: String) -> float:
	return float(info(id).get("scale", 1.55))


## Convenience: an AnimatedSprite2D whose feet sit at (0,0), facing right.
## extra_scale multiplies the manifest scale. Animation advances on its own;
## set speed_scale = 0 to drive frames manually.
func make_sprite(id: String, extra_scale: float = 1.0) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames(id)
	s.centered = true
	s.offset = anchor_offset(id)
	s.scale = Vector2.ONE * default_scale(id) * extra_scale
	var filter := str(info(id).get("filter", "nearest"))
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if filter == "nearest" else CanvasItem.TEXTURE_FILTER_LINEAR
	if s.sprite_frames.has_animation("idle"):
		s.play("idle")
	return s


## Height in world pixels of the character standing (for bubbles, bars).
func head_height(id: String, extra_scale: float = 1.0) -> float:
	var data := info(id)
	return float(data.get("head_height", 78)) * default_scale(id) * extra_scale


## Imported textures are used by editor and native exports; raw resources also
## work when supplied through a patch pack.
func texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	if FileAccess.file_exists(path) and path.ends_with(".png"):
		if _textures.has(path):
			return _textures[path]
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			var tex := ImageTexture.create_from_image(image)
			_textures[path] = tex
			return tex
	return null


var _textures: Dictionary = {}


func clip_duration(sf: SpriteFrames, anim: StringName) -> float:
	var units := 0.0
	for i in sf.get_frame_count(anim):
		units += sf.get_frame_duration(anim, i)
	return units / maxf(sf.get_animation_speed(anim), 0.01)


## Returns the count once a one-shot has ended.
func clip_frame(sf: SpriteFrames, anim: StringName, seconds: float, loop: bool = false) -> int:
	if loop:
		seconds = fposmod(seconds, maxf(clip_duration(sf, anim), 0.001))
	var units := seconds * sf.get_animation_speed(anim)
	var count := sf.get_frame_count(anim)
	for i in count:
		units -= sf.get_frame_duration(anim, i)
		if units < 0.0:
			return i
	return count


var _portraits: Dictionary = {}
var _prop_art: Dictionary = {}


func portrait_path(display: String, expression: String = "") -> String:
	if _portraits.is_empty():
		_portraits = _read_manifest("res://assets/dialogue_portraits/portraits.json")
	var set_data: Dictionary = _portraits.get(display, {})
	var expressions: Dictionary = set_data.get("expressions", {})
	return str(expressions.get(expression, set_data.get("default", "")))


func prop_art(id: String) -> Dictionary:
	if _prop_art.is_empty():
		_prop_art = _read_manifest("res://assets/props/art_anchors.json")
	return _prop_art.get(id, {})


func _read_manifest(path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			return data
	return {}
