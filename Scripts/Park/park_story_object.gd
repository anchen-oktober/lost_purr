extends "res://Scripts/Park/park_interactive_object.gd"

@export var story_stage := 1
@export var story_id := ""

func _ready() -> void:
	one_shot = false
	interaction_id = ""
	super._ready()

func _can_interact() -> bool:
	var story := get_tree().current_scene.find_child("Story", true, false)
	return story != null and story.has_method("can_use") and story.can_use(story_stage, story_id) and super._can_interact()

func interact() -> void:
	if not _can_interact(): return
	var story := get_tree().current_scene.find_child("Story", true, false)
	story.use_object(story_id)

func set_cat_vision_amount(amount: float) -> void:
	# The interaction volume remains active so Q can be pressed after arrival.
	if cat_vision_only_visible:
		for child in get_children():
			if child is VisualInstance3D: child.visible = amount > 0.08 and _can_interact()
