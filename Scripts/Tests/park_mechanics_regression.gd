extends Node

var failures := 0

func _ready() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	_check(TranslationServer.get_locale() == "ru", "Russian locale is active")
	_check(TranslationServer.translate("Но почему его запах идёт сразу в несколько сторон?") == "Но почему его запах идёт сразу в несколько сторон?", "Park dialogue stays in Russian")
	_check(TranslationServer.translate("Войти в парк") == "Войти в парк", "Park objective stays in Russian")
	# Keep this regression isolated from the player's persistent journal.
	var saves := get_node("/root/SaveManager")
	var journal := get_node("/root/JournalManager")
	saves.begin_session()
	var scene := Node3D.new()
	scene.name = "ParkTest"
	add_child(scene)
	var player := CharacterBody3D.new()
	player.name = "PlayerCat"
	scene.add_child(player)
	var vision := preload("res://Scripts/CatVision/cat_vision_manager.gd").new()
	vision.name = "CatVisionManager"
	scene.add_child(vision)
	var clue := ParkInteractiveObject.new()
	clue.requires_cat_vision = true
	clue.interaction_text = "След"
	scene.add_child(clue)
	await get_tree().process_frame
	clue._on_body_entered(player)
	_check(journal.nearby_object != clue, "Clue is unavailable without Cat Vision")
	vision.set_cat_vision_enabled(true)
	clue._process(0.0)
	_check(journal.nearby_object == clue, "Clue becomes available while standing inside")
	_check(clue.get_interaction_prompt() == "[E] След", "Clue uses its configured prompt")
	vision.set_cat_vision_enabled(false)
	clue._process(0.0)
	_check(journal.nearby_object != clue, "Clue is cleared when Cat Vision ends")
	var exit := ParkExitTrigger.new()
	scene.add_child(exit)
	exit._on_body_entered(player)
	_check(not exit.player_inside, "Closed exit does not admit the player")
	journal.set_park_flag("park_exit_opened")
	exit._process(0.0)
	_check(exit.player_inside, "Exit opens while the player is inside")
	exit._on_body_exited(player)
	_check(not exit.player_inside, "Leaving the exit clears its prompt")
	var memory := MemorySequenceController.new()
	scene.add_child(memory)
	_check(memory.try_fragment("swing"), "First memory is accepted")
	_check(not memory.try_fragment("slide") and memory.index == 0, "Wrong memory resets the sequence")
	for fragment in ["swing", "carousel", "slide"]:
		memory.try_fragment(fragment)
	_check(journal.get_park_flag("playground_memory_completed"), "Memory completion is recorded")
	_check(memory.capture_progress().index == 3, "Completed memory progress is captured")
	saves.end_session()
	scene.queue_free()
	print("PARK_MECHANICS_REGRESSION failures=", failures)
	get_tree().quit(1 if failures else 0)
