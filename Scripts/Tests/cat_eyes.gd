extends SceneTree

# godot --headless --fixed-fps 60 --script res://Scripts/Tests/cat_eyes.gd -- --village-regression
# First-person Cat Vision: view, controls, cutscenes and the characters' auras.
const PERSON := "res://Scenes/CatVision/Forms/person.tres"
var failures := 0
var player: CharacterBody3D
var vision: Node
var eyes: Camera3D
var rig: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)
	else:
		print("OK  ", message)

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _open(level: String) -> void:
	change_scene_to_file("res://Scenes/Levels/%s.tscn" % level)
	await scene_changed
	await _ticks(20)
	player = current_scene.find_child("PlayerCat", true, false)
	vision = current_scene.find_child("CatVisionManager", true, false)
	rig = current_scene.get_node("CameraRig")
	eyes = vision.get_node("CatEyes")

func _run() -> void:
	if "--village-regression" not in OS.get_cmdline_user_args():
		printerr("Use -- --village-regression to isolate journal progress")
		quit(2)
		return
	await _open("City")
	var gameplay_camera := root.get_camera_3d()
	player.cat_model.rotation.y = 1.0
	_key(KEY_Q, true)
	await _ticks(20)
	_check(eyes.is_open and root.get_camera_3d() == eyes, "Q opens the cat's eyes")
	_check(not player.cat_model.visible, "the cat does not see its own model")
	_check(eyes.global_position.distance_to(player.global_position) < 0.3, "eyes are in the head")
	_check(absf(angle_difference(eyes.global_rotation.y, 1.0 + PI)) < 0.01, "the view starts where the cat faces")
	var size := root.get_visible_rect().size
	var ahead := eyes.global_position - eyes.global_basis.z * 5.0
	_check(eyes.unproject_position(ahead).distance_to(size * 0.5) < 1.0, "labels ahead are centred")
	var edge := eyes.project_ray_normal(Vector2(size.x, size.y * 0.5))
	_check(absf(rad_to_deg(edge.angle_to(-eyes.global_basis.z)) * 2.0 - eyes.field_of_view) < 1.0, "the lens covers its field of view")

	var from := player.global_position
	var forward := -eyes.global_basis.z
	_key(KEY_W, true)
	await _ticks(12)
	_check((player.global_position - from).dot(forward) > 0.3, "W walks where the cat looks")
	_key(KEY_W, false)
	await _ticks(2)
	_check(not player.moving, "releasing W stops the cat")
	var heading := eyes.global_rotation.y
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(200, 0)
	root.push_input(mouse, true)
	await _ticks(2)
	_check(absf(angle_difference(heading, eyes.global_rotation.y)) > 0.3, "the mouse turns the head")
	_key(KEY_Q, false)
	await _ticks(20)
	_check(not eyes.is_open and root.get_camera_3d() == gameplay_camera, "release returns the camera")
	_check(player.cat_model.visible, "the cat is visible again")

	player.target_position = player.global_position + Vector3(0, 0, -6)
	player.moving = true
	_key(KEY_Q, true)
	await _ticks(15)
	from = player.global_position
	await _ticks(10)
	_check(player.moving and player.global_position.distance_to(from) > 0.2, "a clicked route continues through the eyes")
	player.controls_locked = true
	await _ticks(12)
	_check(not eyes.is_open, "a cutscene takes the camera back")
	player.controls_locked = false
	await _ticks(20)
	_check(eyes.is_open, "eyes reopen while Q is held")
	vision.set_danger_active(true)
	await _ticks(20)
	var dog: Node3D = current_scene.get_node("YardDog/CatVisionLook")
	_check(eyes.is_open and dog.visible and vision.sight_amount > 0.8, "auras stay visible in danger")
	vision.set_danger_active(false)
	_check(current_scene.get_node("YardDog").material_overlay != null, "the character is tinted")
	_key(KEY_Q, false)
	await _ticks(60)
	_check(not dog.visible and current_scene.get_node("YardDog").material_overlay == null, "the ordinary look returns")

	# A finished model replaces the aura and hides the ordinary look.
	var form: Resource = load(PERSON).duplicate()
	var stand_in := Node3D.new()
	var packed := PackedScene.new()
	packed.pack(stand_in)
	stand_in.free()
	form.model = packed
	dog.form = form
	_key(KEY_Q, true)
	await _ticks(40)
	_check(current_scene.get_node("YardDog").layers == 0 and not dog._shell.visible and dog._model != null, "a model replaces the aura")
	_key(KEY_Q, false)
	await _ticks(60)
	_check(current_scene.get_node("YardDog").layers == 1, "the model leaves no trace")

	await _open("Village")
	var neighbor: Node = current_scene.find_child("NPC_KindNeighbor", true, false)
	var look: Node3D = neighbor.get_node("CatVisionLook")
	var before: Color = look.form.color_for(look.trusted)
	_check(before.b > before.r, "the neighbour is blue before the purr")
	var quest := current_scene.find_child("Chapter1QuestManager", true, false)
	quest._chapter_root = current_scene.get_node("Chapter1")
	quest._open_neighbor_gate()
	var after: Color = look.form.color_for(look.trusted)
	_check(look.trusted and after.r > 0.9 and after.g > 0.6 and after.b < 0.4, "she turns yellow once she lets the cat in")
	var catcher: Color = current_scene.find_child("NPC_AnimalControl_01", true, false).get_node("CatVisionLook").form.aura_color
	_check(catcher.r > 0.9 and catcher.g < 0.2, "animal control is red")

	# Leaves and paths borrow cold colours only while the eyes are open.
	await _open("Park")
	for dialogue in current_scene.find_children("DialogueManager", "", true, false):
		if dialogue.is_open:
			dialogue.finish_dialogue()
	await _ticks(2)
	player.controls_locked = false
	_key(KEY_Q, true)
	await _ticks(30)
	_check(eyes.is_open and not eyes._scenery.is_empty(), "see-through scenery is found")
	var changed := 0
	for material: BaseMaterial3D in eyes._scenery:
		if material.transparency != eyes._scenery[material].transparency or material.albedo_color != eyes._scenery[material].color:
			changed += 1
	_check(changed == eyes._scenery.size(), "see-through scenery turns cold")
	_key(KEY_Q, false)
	await _ticks(30)
	changed = 0
	for material: BaseMaterial3D in eyes._scenery:
		if material.transparency != eyes._scenery[material].transparency or material.albedo_color != eyes._scenery[material].color:
			changed += 1
	_check(not eyes.is_open and changed == 0, "scenery gets its colours back")
	print("CAT_EYES failures=", failures)
	quit(1 if failures else 0)
