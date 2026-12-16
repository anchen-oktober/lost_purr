extends SceneTree

var _journal: Node
var _saved_entries: Dictionary

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var result := change_scene_to_file("res://Scenes/Levels/Village.tscn")
	if result != OK:
		_fail("Village failed to load")
		return
	await process_frame
	await physics_frame
	var scene := current_scene
	var quest := scene.find_child("Chapter1QuestManager", true, false)
	var player := scene.find_child("PlayerCat", true, false) as CharacterBody3D
	var tracks := scene.find_child("OBJ_CarTracks", true, false) as Node3D
	var owner := scene.find_child("OBJ_OwnerAura_CarTracks", true, false) as Node3D
	var strange := scene.find_child("OBJ_StrangeAura_CarTracks", true, false) as Node3D
	var vision := scene.find_child("CatVisionManager", true, false)
	var dialogue := scene.find_child("DialogueManager", true, false)
	var journal_ui := scene.find_child("JournalUI", true, false)
	var journal := root.get_node("JournalManager")
	if quest == null or player == null or tracks == null or owner == null or strange == null or vision == null or dialogue == null or journal_ui == null:
		_fail("Chapter 1 nodes are missing")
		return
	_journal = journal
	_saved_entries = journal.get("collected_entries").duplicate(true)
	for entry_id in ["chapter1_car_tracks", "chapter1_owner_aura", "chapter1_strange_aura"]:
		journal.get("collected_entries").erase(entry_id)
	quest.set("_intro_played", true)
	player.set("controls_locked", false)
	quest.call("_begin_car_tracks_quest")
	_next_mode() # Sengoku: investigate the tracks with Q + E.
	player.global_position = tracks.global_position + Vector3(0.0, 0.35, 0.0)
	await physics_frame
	await physics_frame
	await process_frame
	if not quest.call("is_quest_active", "Quest_02_InspectTracksWithCatVision"):
		_fail("Entering tracks did not start quest 2")
		return
	if not tracks.call("is_interaction_available") or journal.get("nearby_object") != tracks:
		_fail("Tracks are not detected in interaction range")
		return
	if owner.global_position.distance_to(tracks.global_position) > 3.0 or strange.global_position.distance_to(tracks.global_position) > 3.0:
		_fail("Both auras must be near the tracks")
		return
	if journal.call("is_collected", "chapter1_car_tracks"):
		_fail("Entering the trigger collected tracks prematurely")
		return
	_send_key(KEY_E, true)
	_send_key(KEY_E, false)
	await process_frame
	if quest.call("get_quest_state", "Quest_02_InspectTracksWithCatVision") != 1:
		_fail("E without Cat Vision completed the investigation")
		return
	_send_key(KEY_Q, true)
	await create_timer(0.2).timeout
	if int(vision.call("get_cat_state")) != 1:
		_fail("Cat Vision did not activate")
		return
	if not owner.visible or not strange.visible:
		_fail("Auras did not reveal in Cat Vision")
		return
	if not String(tracks.call("get_interaction_prompt")).contains("E"):
		_fail("E prompt is missing")
		return
	var prompt_label := journal_ui.get("prompt_label") as Label
	if prompt_label == null or not prompt_label.visible or not prompt_label.text.contains("E"):
		_fail("Visible E prompt is missing from JournalUI")
		return
	_send_key(KEY_E, true)
	await process_frame
	if quest.call("get_quest_state", "Quest_02_InspectTracksWithCatVision") != 2:
		_fail("E did not complete track investigation")
		return
	for entry_id in ["chapter1_car_tracks", "chapter1_owner_aura", "chapter1_strange_aura"]:
		if not journal.call("is_collected", entry_id):
			_fail("Journal entry missing: " + entry_id)
			return
	if dialogue.get("active_dialogue_id") != "DIALOGUE_CarTracks":
		_fail("Track dialogue did not start")
		return
	dialogue.call("finish_dialogue")
	if not quest.call("is_quest_active", "Quest_03_FollowOwnerAura"):
		_fail("Owner aura quest did not start")
		return
	_send_key(KEY_Q, false)
	var chase_zone := scene.find_child("TR_AnimalControlScene", true, false) as Area3D
	var chase_end := scene.find_child("TR_ChaseEnd", true, false) as Area3D
	var neighbor_zone := scene.find_child("TR_NeighborArea", true, false) as Area3D
	var other_cat_zone := scene.find_child("TR_OtherCatDialogue", true, false) as Area3D
	if chase_zone == null or chase_end == null or neighbor_zone == null or other_cat_zone == null:
		_fail("Later Chapter 1 triggers are missing")
		return
	if chase_zone.get("activation_type") != 0 or chase_end.get("activation_type") != 0 or neighbor_zone.get("activation_type") != 1 or other_cat_zone.get("activation_type") != 1:
		_fail("Chapter 1 trigger activation methods changed")
		return
	await _enter_zone(player, chase_zone)
	if dialogue.get("active_dialogue_id") != "DIALOGUE_AnimalControl":
		_fail("Chase did not start on zone entry")
		return
	dialogue.call("finish_dialogue")
	if not quest.call("is_quest_active", "Quest_04_EscapeAnimalControl"):
		_fail("Chase quest did not start")
		return
	# The chase ends only after the cat actually jumps across the fence.
	_next_mode() # Syberia
	var fence := scene.find_child("07_JumpTutorial", true, false) as Node3D
	player.global_position = fence.global_position + Vector3(-1.25, 0.46, 0)
	player.velocity = Vector3.ZERO
	for i in 6:
		await physics_frame
	var click := InputEventMouseButton.new()
	click.position = root.get_camera_3d().unproject_position(fence.global_position + Vector3.RIGHT * 2.3)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.double_click = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	_send_key(KEY_SPACE, true)
	_send_key(KEY_SPACE, false)
	for i in 42:
		await physics_frame
	if not quest.call("is_quest_active", "Quest_045_PurrWithNeighbor"):
		_fail("Jumping the fence did not start the neighbor quest")
		return
	_next_mode() # Call of the Sea
	await _enter_zone(player, neighbor_zone)
	_send_key(KEY_E, false)
	_send_key(KEY_E, true)
	await process_frame
	if dialogue.get("active_dialogue_id") != "DIALOGUE_KindNeighbor_BeforePurr":
		_fail("E did not start the neighbor dialogue")
		return
	dialogue.call("finish_dialogue")
	if neighbor_zone.get("activation_type") != 2:
		_fail("Neighbor did not switch to purr interaction")
		return
	_send_key(KEY_R, true)
	_send_key(KEY_R, false)
	await process_frame
	if dialogue.get("active_dialogue_id") != "DIALOGUE_KindNeighbor_AfterPurr":
		_fail("Purring did not trigger the neighbor event")
		return
	dialogue.call("finish_dialogue")
	if not quest.call("is_quest_active", "Quest_05_TalkToOtherCat"):
		_fail("Other cat quest did not start")
		return
	_next_mode() # Current
	await _enter_zone(player, other_cat_zone)
	_send_key(KEY_E, false)
	_send_key(KEY_E, true)
	await process_frame
	if dialogue.get("active_dialogue_id") != "DIALOGUE_OtherCat":
		_fail("E did not start the other cat dialogue")
		return
	dialogue.call("finish_dialogue")
	if not quest.call("is_quest_active", "Quest_06_FollowTrailToRoad"):
		_fail("Road trail quest did not start")
		return
	var road_start := scene.find_child("TR_RoadStart", true, false) as Area3D
	var road_end := scene.find_child("TR_RoadEnd", true, false) as Area3D
	if road_start == null or road_end == null or road_start.get("activation_type") != 0 or road_end.get("activation_type") != 0:
		_fail("Road crossing zones are missing or require the wrong input")
		return
	await _enter_zone(player, road_start)
	if not quest.call("is_quest_active", "Quest_07_CrossRoadToPark"):
		_fail("Road crossing quest did not start on zone entry")
		return
	await _enter_zone(player, scene.find_child("TR_RoadSafeIsland", true, false))
	await _enter_zone(player, road_end)
	if dialogue.get("active_dialogue_id") != "DIALOGUE_ChapterEnd":
		_fail("Chapter end dialogue did not start on zone entry")
		return
	print("CHAPTER1_INTERACTION_SMOKE_PASS")
	_restore_journal()
	quit(0)

func _fail(message: String) -> void:
	printerr("CHAPTER1_INTERACTION_SMOKE_FAIL: " + message)
	_restore_journal()
	quit(1)

func _restore_journal() -> void:
	if _journal != null and _saved_entries != null:
		_journal.set("collected_entries", _saved_entries)
		_journal.call("save_progress")

func _next_mode() -> void:
	_send_key(KEY_N, true)
	_send_key(KEY_N, false)
	Input.flush_buffered_events()

func _send_key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)

func _enter_zone(player: CharacterBody3D, zone: Area3D) -> void:
	player.set("moving", false)
	player.set("mouse_down", false)
	player.velocity = Vector3.ZERO
	player.global_position = zone.global_position
	for i in 4:
		await physics_frame
	await process_frame
