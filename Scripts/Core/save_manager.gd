extends Node

const SAVE_PATH := "user://progress.save"
const TEMP_PATH := "user://progress.tmp"
const VERSION := 1
const DIGEST_BYTES := 32
const AUTOSAVE_INTERVAL := 30.0
const MAX_SAVE_BYTES := 4 * 1024 * 1024

var session_active := false
var resume_data: Dictionary = {}
var _level_states: Dictionary = {}
var _shown_dialogues: Dictionary = {}
var _shown_hints: Dictionary = {}
var _level: Node
var _player: CharacterBody3D
var _save_requested := false
var _time_until_save := AUTOSAVE_INTERVAL

func _ready() -> void:
	JournalManager.entries_changed.connect(request_save)
	CharacterJournalManager.characters_changed.connect(request_save)

func read_save() -> Dictionary:
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null or file.get_length() <= DIGEST_BYTES or file.get_length() > MAX_SAVE_BYTES:
		return {}
	var digest := file.get_buffer(DIGEST_BYTES)
	var payload := file.get_buffer(file.get_length() - DIGEST_BYTES)
	if digest != _digest(payload):
		return {}
	var data: Variant = bytes_to_var(payload)
	if not data is Dictionary:
		return {}
	if data.get("version") != VERSION or not data.get("level_id") is String:
		return {}
	var level: Dictionary = GameManager.LEVELS.get(data["level_id"], {})
	if level.is_empty() or data.get("scene") != level["path"] or not ResourceLoader.exists(level["path"], "PackedScene"):
		return {}
	if not data.get("spawn") is String or not _valid_player_state(data.get("player")):
		return {}
	for key in ["levels", "journal", "park", "quests", "characters", "dialogues", "hints"]:
		if not data.get(key) is Dictionary:
			return {}
	if not data["park"].get("triggered_event_ids") is Dictionary or not data["levels"].get(data["level_id"]) is Dictionary:
		return {}
	return data

func discard_save() -> Error:
	if not FileAccess.file_exists(SAVE_PATH):
		return OK
	return DirAccess.remove_absolute(SAVE_PATH)

func begin_session(data: Dictionary = {}) -> void:
	session_active = true
	resume_data = data
	_level_states = data.get("levels", {})
	_shown_dialogues = data.get("dialogues", {})
	_shown_hints = data.get("hints", {})
	JournalManager.restore_session(data)
	CharacterJournalManager.restore_session(data.get("characters", {}))
	_save_requested = false
	_time_until_save = AUTOSAVE_INTERVAL

func end_session() -> void:
	session_active = false
	resume_data = {}
	_level_states = {}
	_level = null
	_player = null

func has_level_state(level_id: String) -> bool:
	return session_active and _level_states.has(level_id)

func restore_level(level_id: String, level: Node, player: CharacterBody3D) -> void:
	if not session_active or not is_instance_valid(player):
		return
	_level = level
	_player = player
	var states: Dictionary = _level_states.get(level_id, {})
	for node in _progress_nodes():
		var state: Variant = states.get(str(_level.get_path_to(node)))
		if state is Dictionary:
			node.restore_progress(state)
	if resume_data.get("level_id") == level_id:
		_player.restore_progress(resume_data["player"])
		resume_data = {}
	request_save()

func leave_level() -> void:
	if not session_active or not is_instance_valid(_level):
		return
	var quest := _level.find_child("Chapter1QuestManager", true, false) as Chapter1QuestManager
	if not JournalManager.is_story_dialogue_open() and (quest == null or quest.can_capture_story()):
		_level_states[GameManager.current_level_id] = _capture_level()
	_level = null
	_player = null

func request_save() -> void:
	if session_active:
		_save_requested = true

func record_dialogue(dialogue_id: String) -> void:
	if session_active and not dialogue_id.is_empty():
		_shown_dialogues[dialogue_id] = true
		request_save()

func record_hint(text: String) -> void:
	if session_active and not _shown_hints.has(text):
		_shown_hints[text] = true
		request_save()

func _process(delta: float) -> void:
	if not session_active or not is_instance_valid(_player) or GameManager.is_loading_level:
		return
	_time_until_save -= delta
	if _save_requested or _time_until_save <= 0.0:
		save_current(_save_requested)

func save_current(allow_checkpoint: bool = true) -> void:
	if not session_active or not is_instance_valid(_player) or not is_instance_valid(_level):
		return
	# Quest transitions may span a dialogue. Save the next coherent stage after it closes.
	if JournalManager.is_story_dialogue_open() or _player.controls_locked or _player.is_critical_fear:
		return

	var transform_to_save: Transform3D = _player.global_transform
	var quest := _level.find_child("Chapter1QuestManager", true, false) as Chapter1QuestManager
	if quest != null and not quest.can_save_story():
		return
	var checkpoint: Variant = quest.get_save_checkpoint() if quest != null else null
	if checkpoint is Transform3D:
		# Story progress can be committed at a checkpoint while the player is in danger.
		if not allow_checkpoint:
			return
		transform_to_save = checkpoint
	elif not _player.is_on_floor() or not _player.can_receive_positive_restore():
		return
	for node in get_tree().get_nodes_in_group("LPTrigger"):
		if node.player_inside and node.is_periodic and node.calm_delta < 0.0:
			return

	var level_id := GameManager.current_level_id
	_level_states[level_id] = _capture_level()
	var data := {
		"version": VERSION,
		"level_id": level_id,
		"scene": _level.scene_file_path,
		"spawn": GameManager.current_spawn_name,
		"player": _player.capture_progress(transform_to_save),
		"levels": _level_states,
		"journal": JournalManager.collected_entries,
		"park": JournalManager.park_state,
		"quests": JournalManager.chapter1_story,
		"characters": CharacterJournalManager.known_characters,
		"dialogues": _shown_dialogues,
		"hints": _shown_hints,
	}
	_save_requested = false
	_time_until_save = AUTOSAVE_INTERVAL
	if not _write_save(data):
		push_warning("Could not write the Lost Purr autosave.")

func _progress_nodes() -> Array[Node]:
	var result: Array[Node] = []
	for node in get_tree().get_nodes_in_group("save_progress"):
		if _level.is_ancestor_of(node):
			result.append(node)
	return result

func _capture_level() -> Dictionary:
	var result := {}
	for node in _progress_nodes():
		result[str(_level.get_path_to(node))] = node.capture_progress()
	return result

func _write_save(data: Dictionary) -> bool:
	var payload := var_to_bytes(data)
	if payload.size() + DIGEST_BYTES > MAX_SAVE_BYTES:
		return false
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_buffer(_digest(payload)) and file.store_buffer(payload)
	file.flush()
	var error := file.get_error()
	file.close()
	return written and error == OK and DirAccess.rename_absolute(TEMP_PATH, SAVE_PATH) == OK

func _digest(payload: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(payload)
	return context.finish()

func _valid_player_state(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key in ["transform", "safe_point"]:
		var transform: Variant = data.get(key)
		if not transform is Transform3D or not transform.is_finite() or is_zero_approx(transform.basis.determinant()):
			return false
	var rotation: Variant = data.get("model_rotation")
	var calm: Variant = data.get("calm")
	return rotation is Vector3 and rotation.is_finite() and (calm is float or calm is int) and calm > 0.0 and calm <= 100.0
