extends SceneTree
# Full playthrough: only mouse/key input drives the player and dialogue UI.
var player: CharacterBody3D
var quest: Node
var dialogue: Node
var journal: Node
var started: Array[String] = []
var finished: Array[String] = []
var failure := ""
var stop_at := ""
var debug_log: Array[String] = []
var last_stage := ""
var last_journal: Dictionary = {}
var routes: Dictionary = {}
var trace: Array = []
func _initialize():
	run.call_deferred()
func key(code: Key, down: bool):
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func tap(code: Key):
	key(code, true)
	await process_frame
	key(code, false)
	await process_frame
func run():
	if not "--village-regression" in OS.get_cmdline_user_args():
		printerr("Use -- --village-regression to isolate saved progress")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--village-stop-at="): stop_at = arg.trim_prefix("--village-stop-at=")
	journal = root.get_node("JournalManager")
	change_scene_to_file("res://Scenes/Levels/Village.tscn")
	await process_frame
	await physics_frame
	await process_frame
	player = current_scene.find_child("PlayerCat", true, false)
	quest = current_scene.find_child("Chapter1QuestManager", true, false)
	dialogue = current_scene.find_child("DialogueManager", true, false)
	quest.get("_hint_manager").hint_shown.connect(func(kind,text): trace.append({"hint":kind,"text":text}))
	journal.entries_changed.connect(func(): trace.append({"journal": journal.get("chapter1_story").duplicate(true)}))
	dialogue.line_displayed.connect(func(id,index,line):
		trace.append({"dialogue":id,"line":index,"text":line})
		check(dialogue.get("_text_label").visible and dialogue.get("_text_label").text == line, "Dialogue UI failed: " + id))
	for trigger in quest.get("_triggers").values():
		trigger.chapter_triggered.connect(func(id,reason,_p): trace.append({"trigger":id,"reason":reason}))
	dialogue.dialogue_started.connect(func(id): started.append(id))
	dialogue.dialogue_finished.connect(func(id): finished.append(id))
	capture_intro()
	await create_timer(12).timeout
	await checkpoint()
	key(KEY_SHIFT, true)
	await process_frame
	check(Input.is_key_pressed(KEY_SHIFT), "Shift input was not held")
	await walk("OBJ_CarTracks")
	key(KEY_SHIFT, false)
	await tap(KEY_E)
	check(not dialogue.get("is_open"), "Track investigation accepted E without Q")
	key(KEY_Q, true)
	await create_timer(0.4).timeout
	await tap(KEY_E)
	await read_dialogue("DIALOGUE_CarTracks")
	key(KEY_Q, false)
	for id in ["chapter1_car_tracks", "chapter1_owner_aura", "chapter1_strange_aura"]:
		check(journal.call("is_collected", id), "Missing journal clue: " + id)
	key(KEY_Q, true)
	await walk("TR_AnimalControlScene")
	await read_dialogue("DIALOGUE_AnimalControl")
	key(KEY_Q, false)
	await jump_fence()
	check(quest.call("get_quest_state", "Quest_04_EscapeAnimalControl") == 2, "Fence jump did not complete the chase")
	await walk("TR_NeighborArea")
	await tap(KEY_R)
	check(not dialogue.get("is_open"), "Neighbor purr accepted before conversation")
	await tap(KEY_E)
	await read_dialogue("DIALOGUE_KindNeighbor_BeforePurr")
	await tap(KEY_R)
	await read_dialogue("DIALOGUE_KindNeighbor_AfterPurr")
	await walk("TR_OtherCatDialogue")
	await tap(KEY_E)
	await read_dialogue("DIALOGUE_OtherCat")
	await tap(KEY_J)
	var ui: Node = current_scene.find_child("JournalUI",true,false)
	var story_button: Button
	for button in ui.get("tabs_box").get_children():
		if button is Button and button.text == "Сюжет": story_button = button
	check(story_button != null, "Journal story tab missing")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = story_button.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click,true)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click,true)
	await process_frame
	check(ui.get("showing_story") and ui.get("entries_list").item_count == journal.get("chapter1_story").size(), "Journal UI is out of sync")
	await capture("journal_after_other_cat")
	await tap(KEY_J)
	key(KEY_Q, true)
	await walk("TR_RoadStart")
	while not quest.get("traffic_green"): await process_frame
	await walk("TR_RoadSafeIsland")
	while not quest.get("traffic_green"): await process_frame
	await walk("TR_RoadEnd")
	await read_dialogue("DIALOGUE_ChapterEnd")
	for id in quest.get_script().get_script_constant_map()["QUEST_ORDER"]:
		check(quest.call("get_quest_state", id) == 2, "Quest not completed: " + id)
	write_report("transitioning")
	await create_timer(5).timeout
	await capture("park_reached")
	check(root.get_node("GameManager").get("current_level_id") == "park", "Park was not reached")
	print("VILLAGE_PLAYTHROUGH_PASS dialogues=", finished) if failure == "" else printerr("VILLAGE_PLAYTHROUGH_FAIL ", failure)
	write_report("pass" if failure == "" else "fail")
	quit(0 if failure == "" else 1)
func check(ok: bool, message: String):
	if not ok:
		printerr("VILLAGE_PLAYTHROUGH_FAIL ", message, " stage=", quest.get("current_stage"), " position=", player.global_position)
		failure = message
		write_report("fail")
		quit(1)
func read_dialogue(id: String):
	check(dialogue.get("is_open") and dialogue.get("active_dialogue_id") == id, "Expected dialogue " + id)
	if failure != "": return
	await capture(id)
	var deadline := Time.get_ticks_msec() + 10000
	while dialogue.get("is_open"):
		if Time.get_ticks_msec() > deadline:
			check(false, "Dialogue input stalled: " + id)
			return
		await create_timer(0.15).timeout
		await tap(KEY_E)
	check(id in finished, "Dialogue did not finish: " + id)
	check(started.count(id) == 1 and finished.count(id) == 1, "Repeated one-shot dialogue: " + id)
	await checkpoint()

func click_world(point: Vector3) -> void:
	# Q hides the cursor: turn the head with the mouse and walk with W.
	if player.looking_through_eyes:
		var eyes := root.get_camera_3d()
		var way := point - player.global_position
		var turn := InputEventMouseMotion.new()
		turn.relative.x = -wrapf(atan2(-way.x, -way.z) - eyes.global_rotation.y, -PI, PI) / eyes.look_sensitivity
		root.push_input(turn, true)
		key(KEY_W, true)
		return
	key(KEY_W, false)
	var screen := root.get_camera_3d().unproject_position(point)
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	root.push_input(motion, true)
	var click := InputEventMouseButton.new()
	click.position = screen
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)

func jump_fence() -> void:
	if failure != "":
		return
	var fence: Node3D = current_scene.find_child("07_JumpTutorial", true, false)
	var target := fence.global_position + Vector3(3.2, 0.0, 0.0)
	var jumped := false
	var deadline := Time.get_ticks_msec() + 15000
	key(KEY_SHIFT, true)
	while quest.call("is_quest_active", "Quest_04_EscapeAnimalControl"):
		var position := player.global_position
		click_world(target)
		if not jumped and position.x > fence.global_position.x - 1.75 and position.x < fence.global_position.x - 0.5:
			await tap(KEY_SPACE)
			jumped = true
		if Time.get_ticks_msec() > deadline:
			key(KEY_SHIFT, false)
			check(false, "Fence jump stalled at " + str(position))
			return
		await physics_frame
	key(KEY_SHIFT, false)
	check(jumped, "The chase ended before the fence jump")

func walk(node_name: String):
	if failure != "": return
	var target: Vector3 = current_scene.find_child(node_name, true, false).global_position
	print("WALK ", node_name, " from=", player.global_position, " target=", target)
	var route := plan_path(target)
	routes[node_name] = Array(route).map(func(p): return [p.x,p.y,p.z])
	write_report("running")
	check(not route.is_empty(), "No physical path to " + node_name)
	print("PLANNED ", node_name, " steps=", route.size())
	var route_index := 0
	var deadline := Time.get_ticks_msec() + 90000
	while Vector2(player.global_position.x-target.x, player.global_position.z-target.z).length() > 0.9:
		if dialogue.get("is_open"):
			key(KEY_W, false)
			print("WALK interrupted by dialogue: ", dialogue.get("active_dialogue_id"))
			return
		while route_index < route.size()-1 and Vector2(player.global_position.x-route[route_index].x, player.global_position.z-route[route_index].z).length() < 0.4:
			route_index += 1
		click_world(route[route_index])
		await create_timer(0.12).timeout
		if Time.get_ticks_msec() > deadline:
			print("MOUSE target=", player.get("target_position"), " moving=", player.get("moving"))
			check(false, "Movement blocked at " + node_name)
			return
	key(KEY_W, false)
	print("ARRIVED ", node_name, " position=", player.global_position)
	await create_timer(0.2).timeout
	await checkpoint()

func plan_path(target: Vector3) -> PackedVector3Array:
	var grid := AStarGrid2D.new()
	var start_cell := Vector2i(roundi(player.global_position.x*2),roundi(player.global_position.z*2))
	var end_cell := Vector2i(roundi(target.x*2),roundi(target.z*2))
	var minimum := Vector2i(mini(start_cell.x,end_cell.x)-20,mini(start_cell.y,end_cell.y)-20)
	var maximum := Vector2i(maxi(start_cell.x,end_cell.x)+20,maxi(start_cell.y,end_cell.y)+20)
	grid.region = Rect2i(minimum, maximum-minimum+Vector2i.ONE)
	grid.cell_size = Vector2(0.5, 0.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.46
	query.shape = shape
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for x in range(grid.region.position.x, grid.region.end.x):
		for z in range(grid.region.position.y, grid.region.end.y):
			query.transform.origin = Vector3(x*0.5, 0.53, z*0.5)
			if not space.intersect_shape(query, 1).is_empty(): grid.set_point_solid(Vector2i(x,z))
	var start := Vector2i(roundi(player.global_position.x*2),roundi(player.global_position.z*2))
	var end := Vector2i(roundi(target.x*2),roundi(target.z*2))
	grid.set_point_solid(start, false)
	# Interaction can be reached beside the NPC's body.
	if grid.is_point_solid(end):
		var nearest := end
		var distance := INF
		for dx in range(-3,4):
			for dz in range(-3,4):
				var candidate := end+Vector2i(dx,dz)
				if not grid.is_point_solid(candidate) and Vector2(dx,dz).length() < distance:
					nearest = candidate
					distance = Vector2(dx,dz).length()
		end = nearest
	var points := PackedVector3Array()
	for point in grid.get_point_path(start,end): points.append(Vector3(point.x,0,point.y))
	return points


func checkpoint():
	if stop_at == "" or not quest.call("is_quest_active", stop_at): return
	print("VILLAGE_DEBUG_READY ", stop_at, " (predecessors replayed using game input)")
	key(KEY_Q, false)
	key(KEY_SHIFT, false)
	var layer := CanvasLayer.new()
	layer.layer = 60
	root.add_child(layer)
	var label := Label.new()
	label.position = Vector2(15,100)
	label.add_theme_font_size_override("font_size",16)
	layer.add_child(label)
	while is_instance_valid(quest):
		var conditions := ""
		for id in quest.get("quest_states"):
			conditions += "%s: %s\n" % [id, ["ожидает", "активно", "выполнено"][quest.get("quest_states")[id]]]
		label.text = "Village debug — автоматизация остановлена\n" + conditions + "\nДиалоги: " + str(finished) + "\nЖурнал: " + str(journal.get("chapter1_story")) + "\nСобытия: " + str(trace.slice(maxi(0,trace.size()-10)))
		await create_timer(0.5).timeout

func write_report(status: String):
	if is_instance_valid(quest):
		last_stage = quest.get("current_stage")
		last_journal = journal.get("chapter1_story").duplicate(true)
	DirAccess.make_dir_recursive_absolute("res://_codex_build/village")
	var f := FileAccess.open("res://_codex_build/village/" + ("debug.json" if stop_at != "" else "playthrough.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"status":status,"failure":failure,"dialogues_started":started,"dialogues_finished":finished,"stage":last_stage,"journal":last_journal,"routes":routes,"trace":trace}, "  "))

func capture_intro():
	await create_timer(3).timeout
	await capture("intro")
func capture(id: String):
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://_codex_build/village")
	root.get_texture().get_image().save_png("res://_codex_build/village/" + id + ".png")
