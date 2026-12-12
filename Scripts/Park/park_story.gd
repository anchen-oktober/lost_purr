extends Node3D

# Scene-specific story direction. Quest history, saving, input and UI remain in
# JournalManager, SaveManager, ParkInteractiveObject and DialogueManager.
const QUESTS := ["P01", "P02", "P03", "P04", "P05", "P06", "P07", "P08", "P09"]
const OBJECTIVES := ["Войти в парк", "Отыскать настоящий след хозяина", "Восстановить воспоминание на площадке", "Незаметно пробраться в глубину парка", "Найти выход из лабиринта", "Найти способ пройти мимо собаки", "Выяснить, что произошло с хозяином", "Поговорить с вороной", "Отправиться в город"]
const MEMORY_ORDER := ["swing", "carousel", "slide"]
const MAZE_ORDER := ["maze_1", "maze_2", "maze_3"]
const INVESTIGATIONS := ["pavilion", "pond", "bridge", "thicket"]
var stage := 0
var memory_index := 0
var maze_index := 0
var examined := {}
var dog_calmed := false
var _started := false
var _bark_timer := 0.0
var _capture_cooldown := 0.0
var _patrol_target := 0
var _chasing := false
var _memory_clock := 0.0
var _pending_intro := ""
@onready var player: CharacterBody3D = get_parent().get_node("PlayerCat")
@onready var dialogue: DialogueManager = get_parent().get_node("DialogueManager")
@onready var hint: TutorialHintManager = get_parent().get_node("TutorialHintManager")
@onready var catcher: CharacterBody3D = $"03_Dogcatchers/Catcher"
@onready var checkpoint: Marker3D = $"03_Dogcatchers/Checkpoint"
@onready var human: Node3D = $"05_DogEncounter/Human"
@onready var dog: Node3D = $"05_DogEncounter/Dog"

func _ready() -> void:
	add_to_group("save_progress")
	dialogue.dialogue_finished.connect(_dialogue_finished)
	CharacterJournalManager.purr_started.connect(_on_purr)
	# The old prototype contains independent interactions that overlap the story.
	var prototype := get_parent().get_node_or_null("ParkGameplay")
	if prototype != null:
		prototype.process_mode = Node.PROCESS_MODE_DISABLED
		prototype.visible = false
		for area in prototype.find_children("*", "Area3D", true, false):
			area.set_deferred("monitoring", false)
	$"07_WiseCrow/Crow".body_entered.connect(_crow_entered)
	call_deferred("_begin")

func _exit_tree() -> void:
	for audio_name in ["BackgroundMusic", "CatVisionMusic"]:
		var audio := get_parent().get_node_or_null(audio_name) as AudioStreamPlayer
		if audio != null:
			audio.stop()

func _begin() -> void:
	await get_tree().process_frame
	if _started: return
	_started = true
	_refresh()
	if stage == 0:
		_say("intro", [["", "Здесь пахнет хозяином…"], ["", "Но почему его запах идёт сразу в несколько сторон?"]])

func capture_progress() -> Dictionary:
	return {"stage": stage, "memory": memory_index, "maze": maze_index, "examined": examined.duplicate(), "dog_calmed": dog_calmed}

func restore_progress(data: Dictionary) -> void:
	stage = clampi(int(data.get("stage", 0)), 0, 9)
	memory_index = clampi(int(data.get("memory", 0)), 0, 3)
	maze_index = clampi(int(data.get("maze", 0)), 0, 3)
	examined = data.get("examined", {}).duplicate()
	dog_calmed = bool(data.get("dog_calmed", false))
	_refresh.call_deferred()

func can_use(required_stage: int, id: String) -> bool:
	if stage != required_stage or dialogue.is_open: return false
	if id in INVESTIGATIONS and examined.has(id): return false
	if id in MAZE_ORDER and MAZE_ORDER.find(id) < maze_index: return false
	return true

func use_object(id: String) -> void:
	match id:
		"false_bench", "false_bush":
			_say("false", [["", "Нет… Это не он. Кто-то пытается меня запутать."]])
		"real_trail":
			JournalManager.set_park_flag("owner_trail_discovered")
			_say("real", [["", "Вот он! Я помню этот запах."]])
			_advance()
		"hint_memory":
			_say("memory_hint", [["", "Силуэт хозяина проходит мимо качелей, карусели и горки."]])
		"swing", "carousel", "slide":
			_memory(id)
		"patrol_exit":
			_say("maze_intro", [["", "Я уже проходил здесь… Или мне показалось?"]])
			_advance()
		"maze_1", "maze_2", "maze_3":
			_maze(id)
		"bypass":
			_say("bypass", [["", "Через кусты можно обойти собаку."]])
			_advance()
		"pavilion", "pond", "bridge", "thicket":
			_investigate(id)
		"crow":
			_crow()

func _memory(id: String) -> void:
	if id != MEMORY_ORDER[memory_index]:
		memory_index = 0
		hint.show_transient_hint(tr("Воспоминание рассеялось. Попробуй ещё раз."), 3.0)
	else:
		memory_index += 1
		var lines := {"swing": "Смех хозяина и голоса детей…", "carousel": "Хозяин говорил по телефону. Слова почти не слышны.", "slide": "Он смотрел на что-то среди деревьев."}
		_say("fragment", [["", lines[id]]])
		if memory_index == 3:
			JournalManager.set_park_flag("playground_memory_completed")
			JournalManager.collect_entries([{"id":"park_playground_memory"}], false)
			_advance()
	SaveManager.request_save()

func _maze(id: String) -> void:
	if id != MAZE_ORDER[maze_index]:
		maze_index = 0
		hint.show_transient_hint(tr("След снова приводит к знакомому месту. Ищи царапины и лапы."), 4.0)
	else:
		maze_index += 1
		if maze_index == 3:
			JournalManager.set_park_flag("maze_completed")
			JournalManager.collect_entries([{"id":"park_maze_story", "title":"Искажённое пространство", "short_description":"Парк больше, чем кажется.", "full_description":"Тихие могут искажать пространство. Возможно, хозяин тоже потерял здесь дорогу.", "category":JournalManager.MemoryType.ANOMALY}], false)
			_say("maze_end", [["", "Здесь что-то не так. Этот парк больше, чем кажется."]])
			_advance()
		else:
			hint.show_transient_hint(tr("Знакомая аура ведёт дальше."), 2.5)
	SaveManager.request_save()

func _investigate(id: String) -> void:
	examined[id] = true
	var texts := {"pavilion":"Хозяин был у старого павильона.", "pond":"Это не небо… И не деревья… Что это за место?", "bridge":"На противоположном берегу ещё видна аура хозяина.", "thicket":"Тихие окружали хозяина среди деревьев."}
	_say("investigation", [["", texts[id]]])
	if examined.size() == INVESTIGATIONS.size():
		JournalManager.set_park_flag("other_world_memory_seen")
		JournalManager.collect_entries([{"id":"park_other_world_memory", "title":"Отражение Иного мира", "short_description":"Хозяин тоже видел этот мир.", "full_description":"Хозяин тоже видел этот странный мир. Возможно, он знал о Тихих гораздо больше, чем я думал.", "category":JournalManager.MemoryType.ANOMALY}], false)
		_advance()
	SaveManager.request_save()

func _crow() -> void:
	if stage != 7 or dialogue.is_open: return
	_say("crow", [["Ворона", "Ты идёшь за человеком. Кар. Я видела его."], ["Кот", "Где? Где он?"], ["Ворона", "На краю парка. Он долго сидел один. Он пахнул пустотой. Вокруг него ходили Тихие."], ["Кот", "Они забрали его?"], ["Ворона", "Нет. Он поднялся и ушёл туда, где много света и шума. Но он ещё слышал. Значит, ещё не поздно."], ["Кот", "Тогда я найду его."]])

func _crow_entered(body: Node3D) -> void:
	if body == player: _crow()

func _dialogue_finished(id: String) -> void:
	if id == "intro" and stage == 0: _advance()
	if id == "crow" and stage == 7:
		JournalManager.set_park_flag("crow_conversation_completed")
		JournalManager.set_park_flag("park_exit_opened")
		_advance()
	if not _pending_intro.is_empty() and not dialogue.is_open:
		var text := _pending_intro
		_pending_intro = ""
		_say("stage_intro", [["", text]])

func _say(id: String, lines: Array) -> void:
	if dialogue.is_open: return
	var translated: Array = []
	for line in lines: translated.append({"speaker_name": tr(line[0]), "text": tr(line[1])})
	dialogue.dialogues[id] = translated
	dialogue.start_dialogue(id)

func _advance() -> void:
	if stage >= 9: return
	JournalManager.record_chapter1_quest(QUESTS[stage], "completed")
	stage += 1
	_refresh()
	var introductions := {2: "Здесь столько голосов… Но вокруг никого нет.", 3: "Опять эти люди! Нужно пройти так, чтобы они меня не заметили.", 5: "Собака заметила меня. Нужно найти другой путь или успокоить её."}
	if introductions.has(stage):
		_pending_intro = introductions[stage]
		if not dialogue.is_open:
			var line := _pending_intro
			_pending_intro = ""
			_say("stage_intro", [["", line]])
	SaveManager.request_save()

func _refresh() -> void:
	if stage < 9:
		JournalManager.record_chapter1_quest(QUESTS[stage], "active")
		hint.show_hint(tr(OBJECTIVES[stage]))
	else:
		hint.hide_hint()
	catcher.visible = stage == 3
	dog.visible = stage == 5 and not dog_calmed
	human.visible = stage == 5
	if stage == 3 and not _chasing:
		player.set_recovery_point(checkpoint.global_transform)

func begin_city_transition() -> void:
	if stage == 8: _advance()

func _on_purr(body: Node3D) -> void:
	if stage != 5 or dog_calmed or body != player: return
	var human_distance := Vector2(body.global_position.x - human.global_position.x, body.global_position.z - human.global_position.z).length()
	var dog_distance := Vector2(body.global_position.x - dog.global_position.x, body.global_position.z - dog.global_position.z).length()
	if human_distance <= 6.0 and dog_distance >= 3.0:
		dog_calmed = true
		_say("dog", [["Человек", "Тихо, тихо! Смотри, он же совсем тебя не боится."]])
		_advance()

func _physics_process(delta: float) -> void:
	if not _started or not is_instance_valid(player) or dialogue.is_open: return
	if stage == 3:
		_patrol(delta)
	elif stage == 5 and not dog_calmed:
		var d := Vector2(player.global_position.x - dog.global_position.x, player.global_position.z - dog.global_position.z).length()
		if d < 8.0:
			_bark_timer -= delta
			if _bark_timer <= 0.0:
				_bark_timer = 2.0
				dog.get_node("Bark").play()
				CatCalmManager.reduce_calm(12.0 if d < 2.5 else 3.0, "park_dog", "barking", dog)
				hint.show_transient_hint(tr("Собака лает! Обойди её или мурчи рядом с человеком."), 2.0)

func _process(delta: float) -> void:
	_memory_clock += delta
	for seat_name in ["Swing_Seat_01", "Swing_Seat_02"]:
		var seat := get_parent().get_node_or_null("Playground/" + seat_name) as Node3D
		if seat != null: seat.rotation.z = 0.05 * sin(_memory_clock * 0.9)
	var vision := get_parent().get_node_or_null("CatVisionManager")
	if vision == null: return
	var seeing := int(vision.get_cat_state()) == 1
	var ghosts := $"02_PlaygroundMemories/Visions"
	ghosts.visible = stage == 2 and seeing
	$"06_AbandonedPark/Visions".visible = stage == 6 and seeing
	if ghosts.visible:
		var positions := [$"02_PlaygroundMemories/Swing".global_position, $"02_PlaygroundMemories/Carousel".global_position, $"02_PlaygroundMemories/Slide".global_position]
		var phase := fmod(_memory_clock, 12.0) / 4.0
		var segment := int(phase)
		ghosts.get_node("Owner").global_position = positions[segment].lerp(positions[(segment + 1) % 3], smoothstep(0.2, 0.8, phase - segment))

func _patrol(delta: float) -> void:
	_capture_cooldown = maxf(0.0, _capture_cooldown - delta)
	var points := [$"03_Dogcatchers/PatrolA", $"03_Dogcatchers/PatrolB"]
	var difference := player.global_position - catcher.global_position
	difference.y = 0.0
	var distance := difference.length()
	# A solid obstacle or hedge breaks line of sight, as in the Village chase.
	var ray := PhysicsRayQueryParameters3D.create(catcher.global_position + Vector3.UP, player.global_position + Vector3.UP * 0.4, 1)
	ray.exclude = [catcher.get_rid(), player.get_rid()]
	var blocked := not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	if distance < 8.0 and not blocked and _capture_cooldown <= 0.0: _chasing = true
	if distance > 13.0 or blocked: _chasing = false
	if _chasing and distance < 1.2:
		player.global_transform = checkpoint.global_transform
		player.target_position = player.global_position
		player.velocity = Vector3.ZERO
		player.moving = false
		player.mouse_down = false
		catcher.global_position = points[0].global_position
		_capture_cooldown = 3.0
		_chasing = false
		hint.show_transient_hint(tr("Отловщики заметили тебя. Попробуй ещё раз."), 3.0)
		SaveManager.request_save()
		return
	var target: Vector3 = player.global_position if _chasing else points[_patrol_target].global_position
	var offset := target - catcher.global_position
	offset.y = 0.0
	if offset.length() < 0.5 and not _chasing: _patrol_target = 1 - _patrol_target
	else: catcher.global_position += offset.normalized() * (2.4 if _chasing else 1.1) * delta
