extends "res://Scripts/Portals/scene_portal.gd"
class_name ParkExitTrigger
@export var required_flag := "park_exit_opened"

var _waiting_for_open := false

func _on_body_entered(body: Node3D) -> void:
	if body.name != "PlayerCat": return
	if JournalManager.get_park_flag(required_flag):
		super._on_body_entered(body)
	else:
		_waiting_for_open = true

func _process(_delta: float) -> void:
	if _waiting_for_open and JournalManager.get_park_flag(required_flag):
		_waiting_for_open = false
		player_inside = true
		_set_prompt_visible(true)

func _on_body_exited(body: Node3D) -> void:
	if body.name == "PlayerCat": _waiting_for_open = false
	super._on_body_exited(body)

func _start_transition() -> void:
	if JournalManager.get_park_flag(required_flag):
		var story := get_tree().current_scene.find_child("Story", true, false)
		if story != null and story.has_method("begin_city_transition"):
			if int(story.get("stage")) != 8: return
			story.begin_city_transition()
		super._start_transition()
