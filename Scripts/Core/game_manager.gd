extends Node

const GameplayLevel = preload("res://Scripts/Core/gameplay_level.gd")
const LEVELS: Dictionary = {
	"village": {
		"path": "res://Scenes/Levels/Village.tscn",
		"spawn": "SpawnFromVillage",
	},
	"park": {
		"path": "res://Scenes/Levels/Park.tscn",
		"spawn": "SpawnFromPark",
	},
	"city": {
		"path": "res://Scenes/Levels/City.tscn",
		"spawn": "SpawnFromCity",
	},
	"metro": {
		"path": "res://Scenes/Levels/Metro.tscn",
		"spawn": "SpawnFromCity",
	},
	"other_world": {
		"path": "res://Scenes/Levels/OtherWorld.tscn",
		"spawn": "SpawnFromMetro",
	},
}
const QUICK_TRAVEL_LEVELS := {
	KEY_1: "village", KEY_KP_1: "village",
	KEY_2: "park", KEY_KP_2: "park",
	KEY_3: "city", KEY_KP_3: "city",
	KEY_4: "metro", KEY_KP_4: "metro",
	KEY_5: "other_world", KEY_KP_5: "other_world",
}
const CHAPTER1_SCENE_PATH: String = "res://Scenes/Chapter1/Chapter1.tscn"
const MAIN_MENU_PATH := "res://Scenes/UI/MainMenu.tscn"

var _current_level: GameplayLevel
var fade_layer: CanvasLayer
var fade_rect: ColorRect
var is_loading_level := false
var current_level_id: String = ""
var current_spawn_name: String = ""

func _enter_tree() -> void:
	TranslationServer.set_locale("ru")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_fade_overlay()

func _unhandled_input(event: InputEvent) -> void:
	if event is not InputEventKey:
		return

	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if is_loading_level or not is_instance_valid(_current_level) or JournalManager.is_scene_input_blocked():
		return

	var destination: String = QUICK_TRAVEL_LEVELS.get(key_event.physical_keycode, "")
	if not destination.is_empty():
		get_viewport().set_input_as_handled()
		jump_to_level(destination)

func jump_to_level(level_id: String, spawn_name: String = "") -> void:
	await change_level(level_id, spawn_name)

func reload_current_level() -> void:
	if current_level_id == "":
		push_warning("No current level to reload.")
		return

	await change_level(current_level_id, current_spawn_name)

func change_level(level_id: String, spawn_name: String = "") -> void:
	if is_loading_level:
		return
	if not LEVELS.has(level_id):
		push_error("Unknown level id: %s" % level_id)
		return

	print("Loading level: ", level_id)
	var path: String = LEVELS[level_id]["path"]
	if not ResourceLoader.exists(path):
		push_error("Level scene not found: %s" % path)
		return

	is_loading_level = true
	var container := _find_scene_container()
	var fade_duration := 0.35 if container != null else 0.45
	var travel_state := {}
	if is_instance_valid(_current_level) and SaveManager.resume_data.is_empty():
		travel_state = _current_level.capture_travel_state()

	await _fade_to(1.0, fade_duration)
	_set_bootstrap_loading_visible(true)
	var packed_scene := await _load_packed_scene(path)
	if packed_scene == null:
		push_error("Failed to load level: %s" % path)
	else:
		SaveManager.leave_level()
		var level: GameplayLevel
		if container != null:
			for child in container.get_children():
				child.queue_free()
			await get_tree().process_frame
			level = packed_scene.instantiate()
			container.add_child(level)
		elif get_tree().change_scene_to_packed(packed_scene) == OK:
			await get_tree().scene_changed
			level = get_tree().current_scene

		if level != null:
			_enter_level(level, level_id, spawn_name, travel_state)
			await get_tree().process_frame
		else:
			push_error("Could not open gameplay level: %s" % path)

	_set_bootstrap_loading_visible(false)
	await _fade_to(0.0, fade_duration)
	is_loading_level = false

func register_direct_launch(level: GameplayLevel) -> void:
	# During a scene change the caller already owns spawn and state restoration.
	if is_loading_level:
		return
	for level_id: String in LEVELS:
		if LEVELS[level_id]["path"] == level.scene_file_path:
			_enter_level(level, level_id, "", {})
			return
	push_warning("Level is missing from GameManager.LEVELS: %s" % level.scene_file_path)

func _enter_level(level: GameplayLevel, level_id: String, spawn_name: String, travel_state: Dictionary) -> void:
	_current_level = level
	current_level_id = level_id
	current_spawn_name = LEVELS[level_id]["spawn"] if spawn_name.is_empty() else spawn_name
	_attach_chapter_overlay(level_id, level)
	level.enter_level(level_id, current_spawn_name, travel_state)

func return_to_main_menu() -> void:
	if is_loading_level:
		return
	SaveManager.save_current()
	var error := get_tree().change_scene_to_file(MAIN_MENU_PATH)
	if error != OK:
		push_error("Could not open the main menu.")
		return
	SaveManager.end_session()
	current_level_id = ""
	current_spawn_name = ""
	_current_level = null
	get_tree().paused = false

func _load_packed_scene(path: String) -> PackedScene:
	var request_error: int = ResourceLoader.load_threaded_request(path)
	if request_error != OK:
		return load(path) as PackedScene

	var progress: Array = []
	var status: int = ResourceLoader.load_threaded_get_status(path, progress)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		status = ResourceLoader.load_threaded_get_status(path, progress)

	if status != ResourceLoader.THREAD_LOAD_LOADED:
		return null

	return ResourceLoader.load_threaded_get(path) as PackedScene

func _attach_chapter_overlay(level_id: String, level_instance: Node) -> void:
	if level_id != "village" or level_instance == null:
		return
	if level_instance.find_child("Chapter1", true, false) != null:
		return
	if not ResourceLoader.exists(CHAPTER1_SCENE_PATH):
		push_warning("Chapter 1 scene not found: %s" % CHAPTER1_SCENE_PATH)
		return

	var chapter_scene := load(CHAPTER1_SCENE_PATH) as PackedScene
	if chapter_scene == null:
		push_warning("Could not load Chapter 1 scene.")
		return

	level_instance.add_child(chapter_scene.instantiate())

func _find_scene_container() -> Node:
	if get_tree().current_scene == null:
		return null

	var level_container: Node = get_tree().current_scene.get_node_or_null("LevelContainer")
	if level_container != null:
		return level_container

	return get_tree().current_scene.get_node_or_null("SceneContainer")

func _set_bootstrap_loading_visible(is_visible: bool) -> void:
	if get_tree().current_scene == null:
		return

	var loading_layer: CanvasLayer = get_tree().current_scene.get_node_or_null("LoadingLayer") as CanvasLayer
	if loading_layer != null:
		loading_layer.visible = is_visible

func _create_fade_overlay() -> void:
	fade_layer = CanvasLayer.new()
	fade_layer.name = "SceneFadeLayer"
	fade_layer.layer = 101
	fade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(fade_layer)

	fade_rect = ColorRect.new()
	fade_rect.name = "Fade"
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(fade_rect)

func _fade_to(alpha: float, duration: float) -> void:
	if fade_rect == null:
		return

	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade_rect, "color", Color(0.0, 0.0, 0.0, alpha), duration)
	await tween.finished
