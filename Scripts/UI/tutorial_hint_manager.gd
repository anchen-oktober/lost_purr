extends CanvasLayer
class_name TutorialHintManager

signal hint_shown(kind: String, text: String)

var _hint_label: Label
var _context_label: Label
var _transient_label: Label
var _hint_timer: Timer
var _transient_tween: Tween

func _ready() -> void:
	layer = 35
	_build_ui()

func show_hint(text: String, duration: float = 0.0) -> void:
	if text == "":
		return

	SaveManager.record_hint(text)
	hint_shown.emit("objective", text)
	print("[HINT] ", text)
	_hint_label.text = text
	_hint_label.visible = true
	if duration > 0.0:
		_hint_timer.start(duration)
	else:
		_hint_timer.stop()

func get_objective_hint() -> String:
	return _hint_label.text if _hint_label.visible else ""

func hide_hint() -> void:
	_hint_timer.stop()
	_hint_label.visible = false

func show_context_hint(text: String) -> void:
	if text == "":
		return

	SaveManager.record_hint(text)
	hint_shown.emit("interaction", text)
	_context_label.text = text
	_context_label.visible = true

func hide_context_hint() -> void:
	_context_label.visible = false


func show_transient_hint(text: String, duration: float = 3.0) -> void:
	if text == "":
		return

	if _transient_tween != null:
		_transient_tween.kill()
	SaveManager.record_hint(text)
	hint_shown.emit("tutorial", text)
	_transient_label.text = text
	_transient_label.visible = true
	_transient_label.modulate.a = 0.0
	_transient_tween = create_tween()
	_transient_tween.tween_property(_transient_label, "modulate:a", 1.0, 0.2)
	_transient_tween.tween_interval(maxf(0.0, duration - 0.55))
	_transient_tween.tween_property(_transient_label, "modulate:a", 0.0, 0.35)
	_transient_tween.tween_callback(_hide_transient_hint)


func hide_transient_hint() -> void:
	if _transient_tween != null:
		_transient_tween.kill()
	_transient_tween = null
	_hide_transient_hint()


func _hide_transient_hint() -> void:
	_transient_label.visible = false
	_transient_label.modulate.a = 1.0

func _build_ui() -> void:
	_hint_label = _make_label("HintLabel")
	_hint_label.offset_bottom = -58.0
	add_child(_hint_label)

	_context_label = _make_label("ContextHintLabel")
	_context_label.offset_bottom = -102.0
	add_child(_context_label)

	_transient_label = _make_label("TransientHintLabel")
	_transient_label.offset_top = -138.0
	_transient_label.offset_bottom = -96.0
	add_child(_transient_label)

	_hint_timer = Timer.new()
	_hint_timer.name = "HintTimer"
	_hint_timer.one_shot = true
	_hint_timer.timeout.connect(hide_hint)
	add_child(_hint_timer)

func _make_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.visible = false
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_left = 160.0
	label.offset_right = -160.0
	label.offset_top = -96.0
	label.offset_bottom = -58.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(0.88, 0.84, 0.75, 0.9))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label
