extends Button

const DIAMETER := 44.0
const HOLD_SECONDS := 0.7
const ICON_COLOR := Color("#eadfc9")
const UI = preload("res://game/ui/UITheme.gd")

var cinema_button := false
var _speed_label: Label
var _ring_progress := 0.0


func _ready() -> void:
    toggle_mode = true
    set_process(not cinema_button)
    if not cinema_button:
        process_mode = Node.PROCESS_MODE_ALWAYS
    focus_mode = Control.FOCUS_NONE
    set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    offset_right = -178 if cinema_button else -24
    offset_left = offset_right - DIAMETER
    offset_top = 18
    offset_bottom = offset_top + DIAMETER
    for mode in ["normal", "hover", "pressed", "hover_pressed"]:
        var box := StyleBoxFlat.new()
        box.bg_color = Color("#762f24") if "pressed" in mode else Color("#312821")
        box.border_color = Color("#ccb489")
        box.set_border_width_all(1)
        box.set_corner_radius_all(int(DIAMETER / 2))
        box.corner_detail = 12
        add_theme_stylebox_override(mode, box)
    _speed_label = UI.label("观影" if cinema_button else "按 B 快进", "body", 17, ICON_COLOR, 4, Color("#231b12"))
    _speed_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _speed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    UI.place(_speed_label, Vector2(-105, 0), Vector2(96, DIAMETER))
    add_child(_speed_label)
    toggled.connect(_update_hint)
    _update_hint(button_pressed)


func _draw() -> void:
    var center := size * 0.5
    if cinema_button:
        draw_rect(Rect2(center - Vector2(12, 9), Vector2(24, 18)), ICON_COLOR, false, 1.5)
        draw_colored_polygon(PackedVector2Array([
            center + Vector2(-3, -5), center + Vector2(6, 0), center + Vector2(-3, 5)
        ]), ICON_COLOR)
        return
    if _ring_progress > 0.0:
        var radius := DIAMETER * 0.5 + 2.0
        draw_arc(center, radius, 0.0, TAU, 48, Color(ICON_COLOR, 0.22), 2.0, true)
        draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * _ring_progress,
            48, Color("#f6d887"), 2.5, true)
    for x in [-10.0, 1.0]:
        var left := center + Vector2(x, 0)
        draw_colored_polygon(PackedVector2Array([
            left + Vector2(0, -7), left + Vector2(10, 0), left + Vector2(0, 7)
        ]), ICON_COLOR)


func _has_point(point: Vector2) -> bool:
    return point.distance_squared_to(size * 0.5) <= DIAMETER * DIAMETER * 0.25


func _update_hint(on: bool) -> void:
    if cinema_button:
        tooltip_text = "关闭观影模式" if on else "点击开启观影模式 · 一倍速自动推进"
        _speed_label.text = "观影 1X" if on else "观影"
        _speed_label.visible = true
    else:
        tooltip_text = "松开恢复正常速度" if on else "按住 B 或长按此按钮快进"
        _speed_label.text = "4X" if on else "按 B 快进"
        _speed_label.visible = true
    accessibility_name = tooltip_text


func _process(delta: float) -> void:
    var real_delta := minf(delta / maxf(Engine.time_scale, 0.0001), 0.1)
    sync_fast_forward(real_delta)


func sync_fast_forward(real_delta: float = 0.0) -> void:
    var b_down := (Input.is_physical_key_pressed(KEY_B) or Input.is_action_pressed("fast_forward"))
    if not b_down:
        Game.story_fast_forward_wait_for_b_release = false
    if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        Game.story_fast_forward_mouse = false
    var held := (b_down and not Game.story_fast_forward_wait_for_b_release) or Game.story_fast_forward_mouse
    var available := is_visible_in_tree() and not Game.transitioning and not get_tree().paused
    if Game.story_cinema:
        held = false
        if b_down:
            Game.story_fast_forward_wait_for_b_release = true
    if not held:
        Game.story_fast_forward_progress = 0.0
    elif available:
        Game.story_fast_forward_progress = move_toward(
            Game.story_fast_forward_progress, 1.0, real_delta / HOLD_SECONDS)
    var ring := Game.story_fast_forward_progress if available else 0.0
    if _ring_progress != ring:
        _ring_progress = ring
        queue_redraw()
    button_pressed = available and held and _ring_progress >= 1.0


func cancel_fast_forward() -> void:
    Game.cancel_story_fast_forward()
    sync_fast_forward()


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not cinema_button and is_node_ready():
        cancel_fast_forward()


# Only a click on this button toggles cinema mode.
func _input(event: InputEvent) -> void:
    var mouse := event as InputEventMouseButton
    var mouse_left := mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT
    var available := is_visible_in_tree() and not Game.transitioning and not get_tree().paused
    var on_button := mouse_left and available and _has_point(make_input_local(event).position)
    if cinema_button:
        if on_button:
            get_viewport().set_input_as_handled()
            if event.pressed:
                button_pressed = not button_pressed
        return
    if Game.story_cinema:
        if on_button:
            get_viewport().set_input_as_handled()
        return
    if event is InputEventKey and event.physical_keycode == KEY_B and not event.pressed:
        sync_fast_forward()
    if not mouse_left:
        return
    if not event.pressed and Game.story_fast_forward_mouse:
        Game.story_fast_forward_mouse = false
        sync_fast_forward()
        get_viewport().set_input_as_handled()
    elif on_button:
        get_viewport().set_input_as_handled()
        if event.pressed:
            Game.story_fast_forward_mouse = true
