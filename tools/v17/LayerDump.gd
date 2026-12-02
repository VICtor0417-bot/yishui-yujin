extends Node2D
## v1.7 图层审计：把每个背景的层按实际绘制顺序 / z_index / 深度 / 是否前景 打出来，
## 并统计前景层在「人物行走带」（地面以上 0~170px、整屏宽）的遮挡比例。
##
##   godot --headless --path <proj> res://tools/v17/LayerDump.tscn

const StageScript = preload("res://game/stage/Stage.gd")
const StageData = preload("res://game/stage/StageData.gd")
const FG_Z := 80


func _ready() -> void:
	await get_tree().process_frame
	var ids: Array = []
	for k in StageData.INK.keys():
		ids.append(str(k))
	for k in StageData.LAYERED.keys():
		ids.append(str(k))
	for id in ids:
		await _dump(str(id))
	print("LAYERDUMP done")
	get_tree().quit(0)


func _dump(id: String) -> void:
	var st = StageScript.new()
	add_child(st)
	st.call("load_backdrop", id, {})
	await get_tree().process_frame
	await get_tree().process_frame
	var gy: float = float(st.get("ground_y"))
	var art: Rect2 = st.get("art_rect")
	var cam = st.get("camera")
	var cx: float = 0.0
	if cam != null:
		var c: Vector2 = cam.call("center")
		cx = c.x
	var layers: Array = st.get("_layers")
	print("==== %s  ground=%.0f artw=%.0f camx=%.0f" % [id, gy, art.size.x, cx])
	var i := 0
	var depths: Array = []
	for l in layers:
		var n: Sprite2D = l["node"]
		var tex := n.texture
		var fg: bool = n.z_index >= FG_Z
		var cover := -1.0
		if fg and tex != null:
			cover = _cover_ratio(n, cx, gy)
		print("  %2d z=%4d depth=%.2f %s pos=(%.0f,%.0f) size=%.0fx%.0f cover=%s  %s" % [
			i, n.z_index, float(l["depth"]), ("FG " if fg else "bg "),
			n.global_position.x, n.global_position.y,
			(tex.get_width() if tex != null else 0), (tex.get_height() if tex != null else 0),
			("-" if cover < 0.0 else "%.1f%%" % (cover * 100.0)), str(n.name)])
		depths.append([i, float(l["depth"]), str(n.name), _rect(n)])
		i += 1
	# 只关心「空间上真的叠在一起」的逆序：近层被先画的远层盖住才会看出来
	# 判定按实际 z_index（不是列表顺序），fg 层 z=80+，bg 层 z=-200+。
	var inv := 0
	for a in range(depths.size()):
		for b in range(a + 1, depths.size()):
			var za: int = int(layers[a]["node"].z_index)
			var zb: int = int(layers[b]["node"].z_index)
			var da: float = depths[a][1]
			var db: float = depths[b][1]
			# 找出「z 更小（画在下面）但 depth 更大（其实更近）」的一对
			var lo := a
			var hi := b
			if za > zb:
				lo = b
				hi = a
			var dlo: float = depths[lo][1]
			var dhi: float = depths[hi][1]
			if dhi >= dlo - 0.05:
				continue
			var ra: Rect2 = depths[lo][3]
			var rb: Rect2 = depths[hi][3]
			var inter := ra.intersection(rb)
			var area := inter.size.x * inter.size.y
			if area <= 4000.0:
				continue
			inv += 1
			if inv <= 12:
				print("  OVERLAP-INVERSION: %s(d=%.2f, z=%d) UNDER %s(d=%.2f, z=%d) overlap=%.0fx%.0f at (%.0f,%.0f)" % [
					depths[lo][2], dlo, int(layers[lo]["node"].z_index),
					depths[hi][2], dhi, int(layers[hi]["node"].z_index), inter.size.x, inter.size.y,
					inter.position.x, inter.position.y])
	print("  inversions=%d" % inv)
	st.queue_free()
	await get_tree().process_frame


func _rect(n: Sprite2D) -> Rect2:
	if n.texture == null:
		return Rect2()
	var s := n.texture.get_size() * n.global_scale
	return Rect2(n.global_position, s)


## 这一层在「画面宽 1280、地面往上 170px」的带子里，非透明像素占多少采样点。
func _cover_ratio(n: Sprite2D, cx: float, gy: float) -> float:
	var tex := n.texture
	if tex == null:
		return 0.0
	var img := tex.get_image()
	if img == null:
		return 0.0
	if img.is_compressed():
		img.decompress()
	var tw := img.get_width()
	var th := img.get_height()
	if tw <= 0 or th <= 0:
		return 0.0
	var k: float = absf(n.global_scale.x)
	var x0 := cx - 640.0
	var x1 := cx + 640.0
	var y0 := gy - 170.0
	var y1 := gy + 10.0
	var hit := 0
	var total := 0
	var step := 4
	for py in range(0, th, step):
		var wy: float = n.global_position.y + float(py) * k
		if wy < y0 or wy > y1:
			continue
		for px in range(0, tw, step):
			var wx: float = n.global_position.x + float(px) * k
			if wx < x0 or wx >= x1:
				continue
			total += 1
			if img.get_pixel(px, py).a > 0.15:
				hit += 1
	if total == 0:
		return 0.0
	return float(hit) / float(total)
