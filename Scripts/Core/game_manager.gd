extends Node

const PLAYER_NAME: String = "PlayerCat"
const PLAYER_SCRIPT: Script = preload("res://Scripts/Player/player_cat.gd")
const GAMEPLAY_CAMERA_SCRIPT: Script = preload("res://Scripts/Camera/camera_3d.gd")
const CAT_VISION_MANAGER_SCRIPT: Script = preload("res://Scripts/CatVision/cat_vision_manager.gd")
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
const QUICK_TRAVEL_LEVELS: Dictionary = {
	KEY_1: {"level": "village", "spawn": "SpawnFromVillage"},
	KEY_2: {"level": "park", "spawn": "SpawnFromPark"},
	KEY_3: {"level": "city", "spawn": "SpawnFromCity"},
	KEY_4: {"level": "metro", "spawn": "SpawnFromCity"},
	KEY_5: {"level": "other_world", "spawn": "SpawnFromMetro"},
	KEY_KP_1: {"level": "village", "spawn": "SpawnFromVillage"},
	KEY_KP_2: {"level": "park", "spawn": "SpawnFromPark"},
	KEY_KP_3: {"level": "city", "spawn": "SpawnFromCity"},
	KEY_KP_4: {"level": "metro", "spawn": "SpawnFromCity"},
	KEY_KP_5: {"level": "other_world", "spawn": "SpawnFromMetro"},
}
const CHAPTER1_SCENE_PATH: String = "res://Scenes/Chapter1/Chapter1.tscn"
const MAIN_MENU_PATH := "res://Scenes/UI/MainMenu.tscn"

var pending_spawn_name: String = ""
var player_state: Dictionary = {}
var fade_layer: CanvasLayer
var fade_rect: ColorRect
var is_quick_traveling: bool = false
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

	if is_quick_traveling or JournalManager.is_scene_input_blocked():
		return

	var destination: Dictionary = QUICK_TRAVEL_LEVELS.get(key_event.physical_keycode, {})
	if destination.is_empty() or _find_player() == null:
		return

	get_viewport().set_input_as_handled()
	is_quick_traveling = true
	await jump_to_level(destination["level"], destination["spawn"])
	is_quick_traveling = false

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
	var level_data: Dictionary = LEVELS[level_id]
	var path: String = level_data["path"]
	var resolved_spawn_name: String = spawn_name
	if resolved_spawn_name == "":
		resolved_spawn_name = level_data["spawn"]

	if not ResourceLoader.exists(path):
		push_error("Level scene not found: %s" % path)
		return

	is_loading_level = true
	var scene_container: Node = _find_scene_container()
	if scene_container == null:
		SaveManager.leave_level()
		current_level_id = level_id
		current_spawn_name = resolved_spawn_name
		await change_scene(path, resolved_spawn_name)
		is_loading_level = false
		return

	_store_player_state()
	await _fade_to(1.0, 0.35)
	_set_bootstrap_loading_visible(true)

	var packed_scene: PackedScene = await _load_packed_scene(path)
	if packed_scene == null:
		push_error("Failed to load level: %s" % path)
		_set_bootstrap_loading_visible(false)
		await _fade_to(0.0, 0.25)
		is_loading_level = false
		return

	SaveManager.leave_level()
	pending_spawn_name = resolved_spawn_name
	for child in scene_container.get_children():
		child.queue_free()
	await get_tree().process_frame

	var level_instance: Node = packed_scene.instantiate()
	current_level_id = level_id
	current_spawn_name = resolved_spawn_name
	scene_container.add_child(level_instance)
	_attach_chapter_overlay(level_id, level_instance)
	_restore_player_at_spawn()
	SaveManager.restore_level(level_id, level_instance, _find_player())

	await get_tree().process_frame
	await get_tree().process_frame
	_apply_location_to_cat_vision(level_id)
	_validate_gameplay_startup(level_id)
	_set_bootstrap_loading_visible(false)
	await _fade_to(0.0, 0.35)
	is_loading_level = false

func change_scene(scene_path: String, spawn_name: String) -> void:
	pending_spawn_name = spawn_name
	_store_player_state()
	await _fade_to(1.0, 0.45)

	var error: int = get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_warning("Could not change scene to %s" % scene_path)
		pending_spawn_name = ""
		await _fade_to(0.0, 0.25)
		return

	await get_tree().scene_changed
	_restore_player_at_spawn()
	SaveManager.restore_level(current_level_id, get_tree().current_scene, _find_player())
	await get_tree().process_frame
	_apply_location_to_cat_vision(current_level_id)
	_validate_gameplay_startup(current_level_id)
	await _fade_to(0.0, 0.45)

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
	pending_spawn_name = ""
	player_state.clear()
	get_tree().paused = false

func register_current_scene_player() -> void:
	# A transition already owns spawn restoration and level registration.
	if is_loading_level or pending_spawn_name != "":
		return
	var scene: Node = get_tree().current_scene
	if scene != null:
		for level_id: String in LEVELS:
			if LEVELS[level_id]["path"] == scene.scene_file_path:
				current_level_id = level_id
				current_spawn_name = LEVELS[level_id]["spawn"]
				pending_spawn_name = current_spawn_name
				break
	_apply_location_to_cat_vision(current_level_id)
	_restore_player_at_spawn()
	_validate_gameplay_startup(current_level_id)

func _apply_location_to_cat_vision(level_id: String) -> void:
	if get_tree().current_scene == null:
		return

	var cat_vision_manager: Node = get_tree().current_scene.find_child("CatVisionManager", true, false)
	if cat_vision_manager == null:
		return
	if not cat_vision_manager.has_method("set_location"):
		push_warning("CatVisionManager was missing its controller; restoring it.")
		cat_vision_manager.set_script(CAT_VISION_MANAGER_SCRIPT)
		cat_vision_manager.set_process_input(true)
		cat_vision_manager.set_process(true)
		cat_vision_manager.call("_ready")
	if not cat_vision_manager.has_method("set_location"):
		push_error("[STARTUP ERROR] CatVisionManager controller could not be restored.")
		return

	cat_vision_manager.call("set_location", _get_location_id(level_id))

func _get_location_id(level_id: String) -> String:
	match level_id:
		"other_world":
			return "OtherWorld"
		"village":
			return "Village"
		"park":
			return "Park"
		"city":
			return "City"
		"metro":
			return "Metro"
		_:
			return level_id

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

func _store_player_state() -> void:
	var player: CharacterBody3D = _find_player()
	if player == null:
		return

	player_state["velocity"] = player.velocity
	player_state["navigation_mode"] = player.get("navigation_mode")

func _restore_player_at_spawn() -> void:
	var player: CharacterBody3D = _find_player()
	if player == null:
		push_error("[STARTUP ERROR] PlayerCat was not spawned.")
		return

	if pending_spawn_name != "":
		var spawn: Marker3D = _find_spawn(pending_spawn_name)
		if spawn != null:
			player.global_position = spawn.global_position
			player.set("target_position", spawn.global_position)
			player.set("moving", false)
			player.set("mouse_down", false)
			player.velocity = Vector3.ZERO
		else:
			push_warning("Player spawn point not found: %s" % pending_spawn_name)

	if player.has_method("set_level_start_recovery_point"):
		player.call("set_level_start_recovery_point", player.global_transform)

	pending_spawn_name = ""

func _validate_gameplay_startup(level_id: String) -> void:
	var player: CharacterBody3D = _find_player()
	if player == null:
		push_error("[STARTUP ERROR] PlayerCat was not spawned for level: %s" % level_id)
	else:
		if not player.has_method("update_target_from_mouse"):
			push_warning("PlayerCat was missing its controller; restoring it.")
			player.set_script(PLAYER_SCRIPT)
			player.set_process_input(true)
			player.set_physics_process(true)
			player.call("_ready")
		if not player.is_in_group("player"):
			player.add_to_group("player")
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if players.size() != 1:
			push_error("[STARTUP ERROR] Expected exactly one player, found %d." % players.size())

	var active_camera: Camera3D = get_viewport().get_camera_3d()
	if active_camera != null and active_camera.get_parent().has_method("refresh_gameplay_camera"):
		active_camera = active_camera.get_parent().call("refresh_gameplay_camera") as Camera3D
	if active_camera == null:
		push_error("[STARTUP ERROR] No active gameplay Camera3D after loading %s." % level_id)
	else:
		if not active_camera.has_method("_update_isometric_camera"):
			push_warning("Gameplay Camera3D was missing its controller; restoring it.")
			active_camera.set_script(GAMEPLAY_CAMERA_SCRIPT)
			active_camera.set_process_input(true)
			active_camera.set_physics_process(true)
			active_camera.call("_ready")
		if player != null and active_camera.get("target") != player:
			active_camera.set("target", player)
			if active_camera.has_method("_update_isometric_camera"):
				active_camera.call("_update_isometric_camera")
		if player != null and not active_camera.is_position_in_frustum(player.global_position):
			push_error("[STARTUP ERROR] Active Camera3D cannot see PlayerCat after loading %s." % level_id)

	# Validate the spawn in the scene's original view before switching to eye level.
	# The trial mode follows level transitions only within this play session.
	if player != null and player_state.has("navigation_mode"):
		player.call("set_navigation_mode", player_state["navigation_mode"])

func _find_player() -> CharacterBody3D:
	if get_tree().current_scene == null:
		return null

	return get_tree().current_scene.find_child(PLAYER_NAME, true, false) as CharacterBody3D

func _find_spawn(spawn_name: String) -> Marker3D:
	if get_tree().current_scene == null:
		return null

	return get_tree().current_scene.find_child(spawn_name, true, false) as Marker3D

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
