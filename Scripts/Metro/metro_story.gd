extends Node

## Save the last completed story point and each breach on the lower platform.
const LAYOUT := 2
const MEMORIES := [
	["Пустая лестница", "В пыли проступили следы ботинок. Я замер. Они тоже.", JournalManager.MemoryType.TRACE],
	["Турникеты", "За железными лапами кто-то прислушивается. У самой стены пахнет пылью. Туда я пролезу.", JournalManager.MemoryType.PLACE],
	["Стекло кассы", "Сначала он дважды хлопал по дивану. Потом чуть-чуть пододвигался. Я всегда укладывался в эту тёплую ямку.", JournalManager.MemoryType.OBJECT],
	["Кто стучит?", "Я знаю эти два стука. Я шёл за ними через весь город. Теперь я знаю, кто ещё умеет так стучать.", JournalManager.MemoryType.ANOMALY],
	["Между колоннами", "На второй стук все разом повернули головы к трубам. Между скамьями ещё можно проскользнуть.", JournalManager.MemoryType.PLACE],
	["Ещё ниже", "Сквозь гул вентиляции пробивается стук колёс. Там, внизу, ещё ходят поезда.", JournalManager.MemoryType.PLACE],
	["Последний поезд", "Хозяин опоздал. Я увидел его на лавке под табло. Тихие тянутся к нему со всех сторон.", JournalManager.MemoryType.ANOMALY],
	["Место рядом", "Я добрался до него. Два стука по дереву. Он чуть подвинулся, и я снова уткнулся носом в его рукав.", JournalManager.MemoryType.PLACE],
]
const INTERVAL := .43
# From the hall down to the last platform: lamp power, dead lamps, hum.
const DEPTHS := [
	{"until": 16., "power": 1., "dead": [], "hum": -34.},
	{"until": 31., "power": .82, "dead": [5], "hum": -29.},
	{"until": 52., "power": .7, "dead": [1,3], "hum": -25.},
	{"until": 70., "power": .58, "dead": [1,2,5], "hum": -20.},
	{"until": INF, "power": .42, "dead": [1,2,4], "hum": -17.},
]
@onready var cat := $"../PlayerCat"
@onready var camera_rig := $"../CameraRig"
@onready var station := $"../Station"
@onready var vision := $"../CatVisionManager"
@onready var stealth := $"../Stealth"
@onready var sound := $"../Sound"
@onready var prints := $"../Station/Hall/Footsteps"
@onready var reflection := $"../Station/Hall/Reflection"
@onready var grille := $"../Station/Passage/Shutter"
@onready var siege := $"../Siege"
@onready var train := $"../Station/Terminus/LastTrain"
@onready var bench := $"../Station/Terminus/RescueBench"
@onready var man := $"../Station/Terminus/RescueBench/Owner"
@onready var line := $Captions/Line
@onready var surface: ShaderMaterial = $"../Station/Hall/TicketHall".material_override
var stage := 0
var filming := false
var answering := false
var elapsed := 0.
var foot_count := 0.
var next_creak := 6.2
var echo_in := 1.1
var message := ""
var message_left := 0.
var lamps: Array[Node]
var powers: PackedFloat32Array
var hush := false
var seen_hint := 2.6
var false_knock := 3.4
var camera: Camera3D
var original_camera: Transform3D
var original_fov: float
var model_was_visible: bool

func _ready() -> void:
	lamps = station.find_children("Flicker","OmniLight3D",true,false)
	_dim_lamps()
	for boot in prints.get_children():
		boot.hide()
	CharacterJournalManager.purr_started.connect(_on_purr)
	cat.jump_started.connect(_on_jump)
	_say("Глава 4     /     Место рядом",3.4)

func _dim_lamps() -> void:
	var counts := [0,0,0,0,0]
	for lamp in lamps:
		var depth := _depth(lamp.global_position.z)
		var dead: bool = counts[depth] in DEPTHS[depth].dead
		counts[depth] += 1
		powers.append(0. if dead else DEPTHS[depth].power)
	for pillar in station.find_children("Column","MeshInstance3D",true,false):
		pillar.set_instance_shader_parameter("lit",.3)

func _depth(z: float) -> int:
	for i in DEPTHS.size():
		if z<DEPTHS[i].until:
			return i
	return DEPTHS.size()-1

func capture_progress() -> Dictionary:
	return {"layout": LAYOUT, "stage": stage, "cleared": siege.cleared, "gap": siege.gap>0.}

func restore_progress(state: Dictionary) -> void:
	stage = clampi(int(state.get("stage",0)),0,MEMORIES.size())
	if state.get("layout",1)<LAYOUT and stage>=6:
		# The old ending occupied coordinates that now belong to the lower stairs.
		stage = 5
		for i in range(6,9):
			JournalManager.collected_entries.erase("metro_%02d"%i)
		JournalManager.entries_changed.emit()
		_restore_upper_platform.call_deferred()
	message_left = 0.
	if stage >= 2:
		foot_count = prints.get_child_count()
		_show_tracks()
	if stage >= 4:
		grille.position.y = 5.2
		grille.get_node("Shape").disabled = true
	if stage >= 7:
		train.hide()
		siege.active = true
		siege.restore(3 if stage==8 else int(state.get("cleared",0)),bool(state.get("gap",false)))
	if stage==8:
		man.position.x = -.98
		bench.get_node("Legs").position.x = -.98
		_say("Глава 4 пройдена. Мы вместе.",4.)

func _restore_upper_platform() -> void:
	cat.global_position = Vector3(57.5,-1.04,43.5)
	cat.target_position = cat.global_position
	cat.velocity = Vector3.ZERO
	cat.set_recovery_point(cat.global_transform)
	_say("На нижнюю станцию ведёт лестница.",3.5)

func _remember(number: int) -> void:
	if number != stage+1:
		return
	stage = number
	var entry: Array = MEMORIES[number-1]
	JournalManager.collect_entries([{
		"id":"metro_%02d"%number, "title":entry[0], "category":entry[2],
		"short_description":entry[1], "full_description":entry[1],
	}],false)
	SaveManager.request_save()

func _say(text: String, seconds := 2.8) -> void:
	message = text
	message_left = seconds

func _process(delta: float) -> void:
	elapsed += delta
	var pos: Vector3 = cat.global_position
	surface.set_shader_parameter("cat_position",Vector3(0,-99,0) if filming or cat.is_first_person() else pos)
	for i in lamps.size():
		var power := powers[i]
		# The weaker the lamp, the more often and the longer it fails.
		var phase := fmod(elapsed+i*3.97,3.4+6.33*power+.7*sin(i*2.3))
		var fault := .295+(1.-power)*.55
		var flicker := phase < .085 or (phase>.17 and phase<fault)
		if power<=0.:
			# A dead tube only spits a spark now and then.
			power = .16 if phase<.05 else 0.
			flicker = false
		lamps[i].light_energy = .08 if flicker else (3.1 + .13*sin(elapsed*5.+i))*power
		lamps[i].get_parent().get_node("Fixture").set_instance_shader_parameter("lit",.06 if flicker else power)
	sound.bed_level = sound.SILENT if hush else (-36. if stage==8 else DEPTHS[_depth(pos.z)].hum)
	if GameManager.is_loading_level or (JournalManager.is_scene_input_blocked() and not filming):
		line.hide()
		return
	if pos.y < -13.:
		# Coordinates from saves made on the old flat blockout can be outside the station.
		cat.return_home_after_capture()
		cat.set_recovery_point(cat.level_start_transform)
		return
	message_left -= delta
	line.text = message if message_left>0 else _prompt(pos)
	line.visible = not line.text.is_empty()
	if stealth.seen and seen_hint>0.:
		seen_hint -= delta
	if filming:
		return
	next_creak -= delta
	if next_creak <= 0 and pos.z<72.:
		next_creak = 13.7 + sin(elapsed)*3.3
		sound.cue("creak",pos+Vector3(5.,1.,-2.),-17.,.7+.22*cos(elapsed))
	if stage<2:
		if pos.z>-.5 and stage==0:
			_remember(1)
			_say("Когда я останавливаюсь, следы тоже замирают.")
		if stage==1 and cat.get_position_delta().length()>.002:
			foot_count += delta*6.7
			_show_tracks()
			if pos.x>12.:
				_remember(2)
				_say("Удерживай Q, чтобы увидеть Тихих.  У стены есть щель.",4.1)
	if stage==2 and pos.x>46. and pos.z<15:
		_memory()
	elif stage==4 and pos.z>=33.:
		_remember(5)
		_say("На второй стук они отворачиваются. Можно спрятаться под скамьями.",4.)
		echo_in = .35
	elif stage==5 and pos.z>=53.9:
		_remember(6)
		_say("Слышу колёса. На станцию ведёт ещё одна лестница.",3.7)
		sound.cue("train",Vector3(55,-4.,59.),-15.,.7)
	elif stage==6 and pos.z>=73.3:
		_last_train()
	if stage==7 and siege.active:
		false_knock -= delta
		if false_knock<=0.:
			false_knock = 4.6+1.7*sin(elapsed*2.1)
			_false_knocks()
	if stage<6 and not answering and not filming:
		echo_in -= delta
		if echo_in<=0:
			echo_in = 6.9
			if pos.z>=32.:
				_platform_echo(pos)
			elif pos.z>=18.:
				_knocks(Vector3(40,1.4,19.9),"pipe",-7.)
			else:
				_knocks(Vector3(minf(53.,pos.x+8.),2.6,6.),"tap",-10.)

func _show_tracks() -> void:
	for i in prints.get_child_count():
		prints.get_child(i).visible = i<int(foot_count)

func _prompt(pos: Vector3) -> String:
	if filming:
		return ""
	if pos.z>=73. and stage>=7:
		if stage==8:
			return ""
		if siege.cleared==siege.ranks.size():
			return "[R]   Мурчать рядом с хозяином" if _at_bench() else "К хозяину на лавке   →"
		if siege.gap>0.:
			return "Беги в просвет!   →" if siege.cleared==0 else ""
		if siege.can_push():
			return "[R]   Мурчать, чтобы раздвинуть Тихих"
		return "Он на лавке под табло. Прорвись к нему!   →"
	if pos.z>=53.9 and pos.z<73.:
		return "↓   На нижнюю станцию" if pos.x<14. else "←   К лестнице через машинный зал"
	if stealth.hidden and stealth.in_cover():
		return "Меня здесь не видно."
	if stealth.seen and seen_hint>0.:
		return "Меня услышали…"
	if pos.z<13.:
		if pos.x>45.:
			return "К поездам   ↓"
		if pos.x>24.:
			return "Кассы   →"
		return "Удерживай Q, чтобы увидеть Тихих."
	if pos.z>18. and pos.z<27.:
		if _near_pipe():
			return "[R]   Мурчать у трубы      ·      Удерживай Q"
		if stage<4:
			return "Стук доносится от вентиля под вывеской «Переход»."
		return "←   К поездам"
	if pos.z>=33. and pos.z<54.:
		return "↓   Служебная лестница" if pos.x>53. else "К спуску в конце платформы   →"
	return ""

func _near_pipe() -> bool:
	return Vector2(cat.position.x-40.,cat.position.z-20.).length()<4.65

func _at_bench() -> bool:
	var p: Vector3 = bench.to_local(cat.global_position)
	return absf(p.x)<2.65 and p.z>.65 and p.z<3.2 and cat.is_on_floor()

func _on_purr(body: Node3D) -> void:
	if body!=cat or filming or GameManager.is_loading_level:
		return
	sound.cue("purr",cat.global_position,-6.)
	if stage>=3 and _near_pipe():
		if not answering:
			_pipe_reply()
	elif stage==7 and siege.can_push():
		message_left = 0.
		siege.push()
	elif stage==7 and siege.cleared==siege.ranks.size() and _at_bench():
		_reunion()
	elif not stealth.in_cover():
		stealth.hear(cat.global_position,10.)

func _on_jump(at: Vector3) -> void:
	stealth.hear(at,9.,1.8)

func _knocks(at: Vector3, tone: String, gain: float) -> void:
	sound.cue(tone,at,gain)
	await get_tree().create_timer(INTERVAL).timeout
	sound.cue(tone,at,gain,.977)

func _false_knocks() -> void:
	# They hurry the beat. The owner never does.
	var rank: Node3D = siege.front()
	if rank==null:
		return
	for beat in 3:
		sound.cue("pipe",rank.global_position+Vector3(0,1.,(beat-1)*4.),-10.,.78-.05*beat)
		await get_tree().create_timer(.13+.09*beat).timeout

func _swing(arm: Node3D, axis: String, windup: float, contact: float) -> void:
	var tween := create_tween()
	tween.tween_property(arm,axis,windup,.21).set_trans(Tween.TRANS_SINE)
	tween.tween_property(arm,axis,contact,.102).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(arm,axis,0.,.11)

func _pipe_reply() -> void:
	answering = true
	var source := Vector3(40,1.45,19.95)
	_say("…",.56)
	await get_tree().create_timer(.57).timeout
	for beat in 2:
		for mimic in get_tree().get_nodes_in_group("metro_mimic"):
			_swing(mimic.get_node("PipeArm"),"rotation:x",.55,-.12)
		await get_tree().create_timer(.31).timeout
		sound.cue("pipe",source,-2.,1. if beat==0 else .977)
		if beat==1:
			stealth.hear(source,18.,3.)
		await get_tree().create_timer(.12).timeout
	if stage==3:
		_remember(4)
		_say("Тихие… Они тоже умеют так стучать." if vision.is_cat_vision_enabled else "Два стука. Удерживай Q и помурчи ещё раз, чтобы увидеть, кто отвечает.",4.)
		grille.get_node("Shape").set_deferred("disabled",true)
		sound.cue("door",grille.global_position,-10.,.7)
		create_tween().tween_property(grille,"position:y",5.2,1.6).set_trans(Tween.TRANS_SINE)
	echo_in = 4.
	answering = false

func _platform_echo(pos: Vector3) -> void:
	var at := Vector3(pos.x,.3,32.7)
	sound.cue("pipe",at,-6.)
	await get_tree().create_timer(INTERVAL).timeout
	sound.cue("pipe",at,-6.,.977)
	stealth.hear(at,0.,3.65,true)
	if not filming and stage==5 and message_left<=0.:
		_say("Сейчас.",1.35)

func _start_shot() -> void:
	filming = true
	vision.close_eyes()
	model_was_visible = cat.cat_model.visible
	cat.cat_model.show()
	_set_hud(false)
	message_left = 0.
	camera = camera_rig.finish_transition()
	original_camera = camera.global_transform
	original_fov = camera.fov
	camera.set_physics_process(false)
	cat.controls_locked = true
	cat.velocity = Vector3.ZERO

func _set_hud(enabled: bool) -> void:
	$"../CatStatusHUD".visible = enabled
	$"../JournalUI".visible = enabled
	camera_rig.get_node("CameraModeHUD").visible = enabled
	cat.get_node("NavigationHUD").visible = enabled

func _shot(from: Vector3, look: Vector3, fov: float, seconds := 0.) -> void:
	var pose := Transform3D(Basis.IDENTITY,from).looking_at(look)
	if seconds<=0:
		camera.global_transform = pose
		camera.fov = fov
		return
	await _move_camera(pose,fov,seconds)

func _move_camera(pose: Transform3D, fov: float, seconds: float) -> void:
	var pan := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pan.tween_property(camera,"global_transform",pose,seconds)
	pan.tween_property(camera,"fov",fov,seconds)
	await pan.finished

func _end_shot() -> void:
	# Avoid rotating through the player when returning to a reverse angle.
	if camera.global_basis.z.dot(original_camera.basis.z)<.1 or not model_was_visible or camera.global_position.distance_to(original_camera.origin)>18.:
		camera.global_transform = original_camera
		camera.fov = original_fov
	else:
		await _move_camera(original_camera,original_fov,.78)
	cat.cat_model.visible = model_was_visible
	camera.set_physics_process(true)
	cat.controls_locked = false
	_set_hud(true)
	filming = false
	SaveManager.request_save()

func _gesture(source: Node3D) -> void:
	var hand := source.get_node("Torso/Hand" if source==man else "Hand")
	for beat in 2:
		_swing(hand,"rotation:z",.48,-.28)
		await get_tree().create_timer(.31).timeout
		sound.cue("tap",source.global_position,-3.,1. if beat==0 else .977)
		await get_tree().create_timer(.12).timeout
	await get_tree().create_timer(.26).timeout
	var move := create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	move.tween_property(source,"position:x",-.98,.86)
	await move.finished
	await get_tree().create_timer(.4).timeout

func _memory() -> void:
	_start_shot()
	reflection.show()
	await _shot(Vector3(52.74,3.86,7.32),Vector3(53,3.79,1.39),36.,.86)
	var owner := reflection.get_node("Owner")
	await _gesture(owner)
	_say("Он всегда оставлял мне место.",3.15)
	reflection.hide()
	_remember(3)
	await _end_shot()

func _last_train() -> void:
	_start_shot()
	siege.active = true
	siege.waiting = true
	_shot(Vector3(28,-4.,81.1),Vector3(37,-6.8,89.8),49.)
	sound.cue("train",Vector3(42,-7.,88.),-1.)
	var departing := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	departing.tween_property(train,"position:x",94.,3.25)
	_say("Последний поезд…",2.1)
	await departing.finished
	train.hide()
	# Empty rails and not a sound before the ranks are shown.
	hush = true
	message_left = 0.
	await get_tree().create_timer(.8).timeout
	hush = false
	siege.waiting = false
	siege.next_strike = .3
	_shot(Vector3(51.23,-4.1,84.32),Vector3(53.23,-6.07,76.85),47.)
	_say("Он опоздал. Тихие тянут его в темноту!",3.5)
	await _shot(Vector3(52.9,-5.38,82.85),Vector3(54.7,-6.18,76.95),43.,2.93)
	_remember(7)
	await _end_shot()
	_say("Подойди к Тихим, нажми R и беги в просвет.",4.)

func _reunion() -> void:
	_start_shot()
	cat.set_physics_process(false)
	cat.moving = false
	cat.mouse_down = false
	if cat.cat_animation_player:
		cat.cat_animation_player.stop()
	var start: Vector3 = cat.global_position
	var landing: Vector3 = bench.global_position+Vector3(.71,1.61,.16)
	_shot(Vector3(57.12,-5.64,82.2),Vector3(56,-6.34,77.15),40.)
	await _gesture(man)
	bench.get_node("Legs").position.x = -.98
	cat.cat_model.rotation.y = -1.6
	var jump := create_tween()
	jump.tween_method(func(t: float) -> void:
		cat.global_position = start.lerp(landing,t)+Vector3.UP*4.3*t*(1.-t)
	,0.,1.,.69)
	await jump.finished
	sound.cue("step",landing,-12.)
	sound.cue("purr",landing,-4.)
	cat.target_position = landing
	cat.set_physics_process(true)
	cat.recover_from_fear()
	_say("Я здесь.",3.2)
	var touch := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	touch.tween_property(man.get_node("Torso/Head"),"rotation",Vector3(.35,1.05,-.08),.87)
	touch.tween_property(man.get_node("Torso/Hand"),"rotation",Vector3(.24,.42,.92),.95)
	touch.tween_property(man.get_node("Torso/Hand"),"rotation:z",.56,.94).set_delay(.95)
	await _shot(Vector3(56.94,-5.14,81.6),Vector3(55.91,-6.33,77.33),38.,1.92)
	await get_tree().create_timer(1.4).timeout
	man.get_node("Torso/Hand").rotation = Vector3.ZERO
	_remember(8)
	await _end_shot()
	camera.update_camera_now()
	_say("Глава 4 пройдена. Мы вместе.",6.)
