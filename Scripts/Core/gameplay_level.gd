extends Node3D

@onready var player: CharacterBody3D = $PlayerCat
@onready var camera_rig: Node3D = $CameraRig
@onready var vision: Node = $CatVisionManager

func _ready() -> void:
	player.cat_vision_manager = vision
	vision.bind_view(player, camera_rig)
	$CatStatusHUD.bind_fear_system(player, vision)
	call_deferred("_register_direct_launch")

func _register_direct_launch() -> void:
	# Direct launches need the same spawn and bindings as travel via MainScene.
	if get_tree().current_scene == self:
		GameManager.register_direct_launch(self)

func capture_travel_state() -> Dictionary:
	# A camera blend is temporary. Carry its destination, never CameraTransition.
	return {
		"camera": camera_rig.active_camera.name,
		"navigation_mode": player.navigation_mode,
		"fear": player.fear,
		"purr_cooldown": player.purr_restore_cooldown_left,
	}

func enter_level(level_id: String, spawn_name: String, travel_state: Dictionary) -> void:
	var spawn := $SpawnPoints.get_node_or_null(spawn_name) as Marker3D
	if spawn == null:
		push_warning("Missing spawn %s in %s" % [spawn_name, level_id])
	else:
		player.global_position = spawn.global_position
	player.start_level(travel_state)
	SaveManager.restore_level(level_id, self, player)
	vision.set_location(level_id)

	# Check the spawn before switching to eye level, where the cat is hidden.
	var camera: Camera3D = camera_rig.refresh_gameplay_camera(travel_state.get("camera", &""))
	if not camera.is_position_in_frustum(player.global_position):
		push_error("[STARTUP ERROR] Camera cannot see PlayerCat in %s." % level_id)
	if get_tree().get_node_count_in_group("player") != 1:
		push_error("[STARTUP ERROR] Expected exactly one PlayerCat in %s." % level_id)
	if travel_state.has("navigation_mode"):
		player.set_navigation_mode(travel_state.navigation_mode)
