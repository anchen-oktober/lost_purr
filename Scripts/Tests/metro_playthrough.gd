extends Node

## Launch with --headless --fixed-fps 60 res://Scenes/Tests/MetroPlaythrough.tscn
## Runs in memory with the autosave tick disabled.
var level: Node
var cat: CharacterBody3D
var story: Node
var failed := false
var pictures := "--screens" in OS.get_cmdline_user_args()

func _ready() -> void:
	call_deferred("_run")

func _check(ok: bool, text: String) -> void:
	if not ok:
		failed = true
		push_error(text + " at " + str(cat.position))
	else:
		print("OK  ",text)

func _wait(ticks: int) -> void:
	for i in ticks:
		await get_tree().physics_frame

func _rest(x: float, z: float) -> void:
	await _walk(x,z)
	for i in 325:
		if cat.get_calmness()==100.:
			break
		await _wait(1)
	_check(cat.get_calmness()==100.,"refuge restores calm")

func _key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	get_viewport().push_input(e,true)

func _press(code: Key) -> void:
	_key(code)
	_key(code,false)

func _walk(x: float, z: float) -> void:
	for i in 850:
		if cat.position.distance_to(Vector3(x,cat.position.y,z))<.135:
			cat.moving = false
			await _wait(2)
			return
		if not cat.controls_locked:
			cat.target_position = Vector3(x,cat.position.y,z)
			cat.moving = true
		await _wait(1)
	_check(false,"path to %.1f, %.1f"%[x,z])
	get_tree().quit(1)

func _photo(title: String) -> void:
	if not pictures:
		return
	DirAccess.make_dir_recursive_absolute("res://_codex_build/metro")
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("res://_codex_build/metro/"+title+".png")

func _transition(id: String) -> bool:
	for i in 450:
		if GameManager.current_level_id==id and not GameManager.is_loading_level:
			level = $LevelContainer.get_child(0)
			cat = level.get_node("PlayerCat")
			return true
		OS.delay_msec(5)
		await _wait(1)
	return false

func _run() -> void:
	SaveManager.set_process(false)
	SaveManager.begin_session()
	await GameManager.change_level("city","SpawnFromMetro")
	if not await _transition("city"):
		get_tree().quit(1)
		return
	await _walk(121.2,15.8)
	await _wait(5)
	_check(level.get_node("Portals/PortalToMetro").player_inside,"old station entrance")
	_press(KEY_E)
	if not await _transition("metro"):
		push_error("No transition from City")
		get_tree().quit(1)
		return
	story = level.get_node("Story")
	await _wait(14)
	_check(cat.is_on_floor() and story.stage==0,"spawn on upper stairs")
	var pick := Vector3(6,1.5,2.5)
	cat.update_target_from_mouse(get_viewport().get_camera_3d().unproject_position(pick))
	_check(cat.target_position.distance_to(pick)<.04,"cursor picks the floor below stairs")
	await _photo("entrance")
	await _walk(6,7.24)
	await _wait(4)
	var steps: float = story.foot_count
	await _wait(35)
	_check(steps>1. and steps==story.foot_count,"prints freeze with cat")
	_key(KEY_Q)
	await _walk(18,7.24)
	_check(story.stage==2 and level.get_node("Station/Hall/Watcher/Sight").visible,"vision and patrols")
	_press(KEY_R)
	_check(level.get_node("Station/Hall/Watcher").get_meta("listening")>1.,"nearby watcher hears a purr")
	await _photo("turnstiles")
	await _walk(24.6,7.24)
	await _walk(27.7,7.24)
	await _walk(27.7,3.04)
	await _walk(21,3.04)
	_check(level.get_node("Stealth").hidden,"gap is passable and sheltered")
	await _walk(17,3.04)
	await _walk(17,7.24)
	_key(KEY_Q,false)
	await _walk(34,7.24)
	# Trigger the memory while the switch from OldCamera is still blending.
	await _walk(45.6,7.24)
	var dynamic_camera: Camera3D = level.get_node("CameraRig/DynamicCamera")
	var camera_hud: CanvasLayer = level.get_node("CameraRig/CameraModeHUD")
	var gameplay_fov := dynamic_camera.fov
	_press(KEY_C)
	await _approach_shot(47,7.24)
	_check(dynamic_camera.current and not dynamic_camera.is_physics_processing(),"memory takes over the selected camera")
	_press(KEY_C)
	await _wait(77)
	_check(dynamic_camera.current and is_equal_approx(dynamic_camera.fov,36.),"camera locked during memory")
	_check(not camera_hud.visible,"camera hint hidden during memory")
	await _photo("reflection")
	await _wait(82)
	await _photo("gesture")
	await _wait(145)
	_check(story.stage==3 and not cat.controls_locked,"window memory")
	_check(dynamic_camera.current and dynamic_camera.is_physics_processing(),"memory restores dynamic camera")
	_check(is_equal_approx(dynamic_camera.fov,gameplay_fov) and camera_hud.visible,"memory restores lens and hint")
	_press(KEY_C)
	_press(KEY_C)
	await _walk(58,7.24)
	_check(level.get_node("CameraRig/OldCamera").current,"return to overhead camera")
	await _rest(55,10)
	await _walk(58,10)
	await _walk(58,23)
	await _walk(40,22)
	_check(not story.grille.get_node("Shape").disabled,"closed grille")
	_key(KEY_Q)
	_press(KEY_R)
	await _wait(65)
	await _photo("pipe")
	await _wait(129)
	_check(story.stage==4 and story.grille.get_node("Shape").disabled,"purr and answer")
	_key(KEY_Q,false)
	await _rest(38,24.6)
	await _walk(8.5,22.9)
	await _walk(8.5,35.53)
	await _wait(55)
	_check(story.stage==5 and level.get_node("Station/Platform/Watcher").get_meta("distracted",false),"second knock turns watchers")
	await _rest(5.35,39.72)
	await _walk(8.5,35.53)
	await _walk(16,35.53)
	_check(level.get_node("Stealth").hidden,"bench concealment")
	_key(KEY_Q)
	await _walk(31,35.53)
	await _photo("platform")
	_key(KEY_Q,false)
	await _walk(53.85,35.53)
	await _walk(53.85,43.2)
	await _walk(57.5,43.2)
	await _walk(57.5,50.5)
	await _photo("descent")
	await _rest(57.5,59.)
	_check(story.stage==6 and absf(cat.position.y+4.05)<.04,"fourth descent reaches machinery")
	await _walk(57.5,61.)
	await _walk(36.,61.)
	await _photo("service")
	await _walk(35.,56.6)
	await _walk(10.,56.6)
	await _rest(10.,59.)
	await _walk(9.,59.)
	await _approach_shot(9.,76.)
	await _wait(94)
	await _photo("departure")
	await _wait(218)
	await _photo("owner_in_danger")
	await _wait(120)
	_check(story.stage==7 and not story.train.visible and story.siege.active,"the last train has gone")
	_check(absf(cat.position.y+7.55)<.05,"lowest platform is below former fall limit")
	await _walk(9,82.)
	await _rest(28,82.)
	_press(KEY_R)
	_check(story.siege.gap==0. and story.siege.cleared==0,"purring at a distance cannot clear a rank")
	await _walk(31.,80.)
	await _photo("attack")
	_press(KEY_R)
	await _wait(48)
	await _photo("opening")
	_check(story.siege.gap>0. and story.siege.cleared==0,"temporary opening")
	await _wait(180)
	_check(story.siege.gap==0. and not story.siege.ranks[0].get_node("Block/Shape").disabled,"missed opening closes")
	for i in 3:
		var x := 34.+8.*i
		await _walk(x-3.,80.)
		cat.moving = true
		cat.target_position = Vector3(x+2.,cat.position.y,80.)
		await _wait(60)
		cat.moving = false
		_check(cat.position.x<x and story.stage==7,"cannot walk through rank %d"%i)
		_press(KEY_R)
		await _wait(23)
		await _walk(x+2.,80.)
		_check(story.siege.cleared==i+1,"breach %d saved"%(i+1))
	_check(not story.siege.active and story.stage==7,"attack stopped before reunion")
	await _walk(56.67,79.)
	_press(KEY_R)
	await _wait(263)
	await _photo("reunion")
	await _wait(236)
	_check(story.stage==8 and not cat.controls_locked and cat.is_on_floor(),"reunion on bench")
	_check(is_equal_approx(story.man.position.x,-.98) and cat.position.distance_to(Vector3(56.71,-6.40,77.16))<.13,"owner made space for cat")
	_check(not level.has_node("Portals") and not level.has_node("Station/Porch"),"ending stays in the station")
	for i in range(1,9):
		_check(JournalManager.is_collected("metro_%02d"%i),"memory %d"%i)
	var state: Dictionary = SaveManager._capture_level()
	_check(state.get("Story",{}).get("stage",0)==8,"stage captured")
	var resume := {
		"level_id": "metro", "levels": {"metro": state},
		"journal": JournalManager.collected_entries.duplicate(true),
		"player": cat.capture_progress(cat.global_transform),
	}
	SaveManager.end_session()
	SaveManager.begin_session(resume)
	await GameManager.change_level("metro")
	await _wait(4)
	story = $LevelContainer/Metro/Story
	cat = $LevelContainer/Metro/PlayerCat
	_check(story.stage==8 and not story.siege.active and not story.train.visible and story.grille.get_node("Shape").disabled,"restore completed rescue")
	_check(cat.position.distance_to(Vector3(56.71,-6.40,77.16))<.13,"restore on bench")
	SaveManager.end_session()
	resume.levels.metro.Story = {"stage": 8}
	resume.player.transform = Transform3D(Basis.IDENTITY,Vector3(36.,-1.,61.))
	SaveManager.begin_session(resume)
	await GameManager.change_level("metro")
	await _wait(6)
	story = $LevelContainer/Metro/Story
	cat = $LevelContainer/Metro/PlayerCat
	_check(story.stage==5 and cat.position.distance_to(Vector3(57.5,-1.04,43.5))<.15,"old ending resumes at service stairs")
	_check(JournalManager.is_collected("metro_05") and not JournalManager.is_collected("metro_08"),"old ending journal updated")
	SaveManager.end_session()
	$LevelContainer/Metro.queue_free()
	await _wait(10)
	print("METRO ", "FAILED" if failed else "PASS")
	get_tree().quit(1 if failed else 0)

func _approach_shot(x: float, z: float) -> void:
	cat.target_position = Vector3(x,cat.position.y,z)
	cat.moving = true
	for i in 450:
		if story.filming:
			return
		await _wait(1)
	_check(false,"camera did not move")
