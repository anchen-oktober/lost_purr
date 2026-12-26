extends CharacterBody3D

const CatVisionCharacter = preload("res://Scripts/CatVision/cat_vision_character.gd")
## Looks by character type, for an NPC without a form of its own.
const DEFAULT_FORMS := [
	preload("res://Scenes/CatVision/Forms/person.tres"),
	preload("res://Scenes/CatVision/Forms/cat.tres"),
	preload("res://Scenes/CatVision/Forms/dog.tres"),
	preload("res://Scenes/CatVision/Forms/bird.tres"),
	preload("res://Scenes/CatVision/Forms/rat.tres"),
	preload("res://Scenes/CatVision/Forms/quiet.tres"),
]

@export var authored_dimensions: Vector3 = Vector3.ONE
@export var story_npc: bool = false
@export var id: String = "npc"
@export var character_name: String = "Незнакомец"
@export_enum("Human", "Cat", "Dog", "Bird", "Rat", "Shadow") var character_type: int = CharacterJournalManager.CharacterType.HUMAN
@export_enum("Friendly", "Neutral", "Hostile") var attitude: int = CharacterJournalManager.CharacterAttitude.NEUTRAL
@export var short_phrase: String = "Mrr?"
@export_multiline var dialogue: String = "Незнакомец смотрит на кота и молчит."
@export_multiline var description: String = "Молчаливый житель этой улицы."
@export var icon: Texture2D
@export var voice_sound: AudioStream
@export var can_be_purred: bool = true
@export var highlight_color: Color = Color(0.85, 0.95, 1.0, 1.0)
@export var patrol_enabled: bool = true
@export var patrol_radius: float = 4.0
@export var patrol_speed: float = 1.15
@export var patrol_wait_min: float = 1.2
@export var patrol_wait_max: float = 3.4
@export var random_phrases: Array[String] = []
## Aura or model shown in Cat Vision. Empty picks one by character type.
@export var vision_form: Resource

var is_known: bool = false
var player_is_near: bool = false
var base_light_energy: float = 0.0
var pulse_time: float = 0.0
var spawn_position: Vector3
var patrol_target: Vector3
var patrol_wait_time: float = 0.0
var _vision_look: CatVisionCharacter
var random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var billboard: Sprite3D = $Billboard
@onready var interaction_area: Area3D = $InteractionArea
@onready var glow_light: OmniLight3D = $GlowLight
@onready var voice_player: AudioStreamPlayer3D = $VoicePlayer

func _enter_tree() -> void:
	_normalize_physics_transform()

func _ready() -> void:
	if story_npc:
		_build_story_placeholder()
	random.randomize()
	spawn_position = global_position
	patrol_target = global_position
	attitude = _validate_attitude(attitude)
	var saved_data: Dictionary = CharacterJournalManager.get_character(id)
	if not saved_data.is_empty():
		attitude = _validate_attitude(int(saved_data.get("attitude", attitude)))
		is_known = bool(saved_data.get("is_known", false))
		short_phrase = str(saved_data.get("short_phrase", short_phrase))
		dialogue = str(saved_data.get("dialogue", dialogue))
	interaction_area.body_entered.connect(player_entered)
	interaction_area.body_exited.connect(player_exited)
	if icon != null:
		billboard.texture = icon
	base_light_energy = glow_light.light_energy
	glow_light.light_color = highlight_color
	highlight_off()
	_choose_new_patrol_target()
	_vision_look = CatVisionCharacter.new()
	_vision_look.name = "CatVisionLook"
	_vision_look.form = vision_form if vision_form != null else DEFAULT_FORMS[character_type]
	_vision_look.trusted = attitude == CharacterJournalManager.CharacterAttitude.FRIENDLY
	add_child(_vision_look)

func _process(delta: float) -> void:
	if not player_is_near:
		return

	pulse_time += delta
	var pulse: float = 0.45 + sin(pulse_time * 2.0) * 0.2
	glow_light.light_energy = base_light_energy + pulse

func _physics_process(delta: float) -> void:
	if player_is_near or not patrol_enabled:
		velocity = Vector3.ZERO
		move_and_slide()
		return

	if patrol_wait_time > 0.0:
		patrol_wait_time -= delta
		velocity = Vector3.ZERO
		move_and_slide()
		return

	var direction: Vector3 = patrol_target - global_position
	direction.y = 0.0
	if direction.length() <= 0.18:
		velocity = Vector3.ZERO
		patrol_wait_time = random.randf_range(patrol_wait_min, patrol_wait_max)
		_choose_new_patrol_target()
		move_and_slide()
	else:
		direction = direction.normalized()
		velocity.x = direction.x * patrol_speed
		velocity.z = direction.z * patrol_speed
		move_and_slide()

func player_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	player_is_near = true
	highlight_on()
	if not story_npc:
		CharacterJournalManager.set_nearby_npc(self)

func player_exited(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	player_is_near = false
	highlight_off()
	CharacterJournalManager.clear_nearby_npc(self)

func interact() -> void:
	is_known = true
	CharacterJournalManager.register_character(get_character_data())
	show_phrase()

func show_phrase() -> void:
	var phrase: String = _get_random_phrase()
	if CharacterJournalManager.journal_ui != null and CharacterJournalManager.journal_ui.has_method("show_world_text_for_node"):
		CharacterJournalManager.journal_ui.show_world_text_for_node(phrase, self)

	if voice_sound != null:
		voice_player.stream = voice_sound
		voice_player.play()

func start_dialogue() -> void:
	if CharacterJournalManager.journal_ui != null:
		CharacterJournalManager.journal_ui.show_character_popup(get_character_data())

func change_attitude(new_attitude: int) -> void:
	attitude = _validate_attitude(new_attitude)
	CharacterJournalManager.update_character_attitude(id, attitude)
	if _vision_look != null:
		_vision_look.trusted = attitude == CharacterJournalManager.CharacterAttitude.FRIENDLY

func receive_purr() -> void:
	if not can_be_purred:
		return
	if attitude != CharacterJournalManager.CharacterAttitude.NEUTRAL:
		return
	if character_type != CharacterJournalManager.CharacterType.CAT and character_type != CharacterJournalManager.CharacterType.HUMAN:
		return

	change_attitude(CharacterJournalManager.CharacterAttitude.FRIENDLY)
	short_phrase = "Ты тоже его ищешь?"
	dialogue = "Мурчание смягчает тишину. Кажется, теперь этот житель немного больше доверяет коту."
	CharacterJournalManager.register_character(get_character_data())
	show_phrase()

func get_character_data() -> Dictionary:
	return {
		"id": id,
		"character_name": character_name,
		"character_type": character_type,
		"attitude": attitude,
		"short_phrase": short_phrase,
		"dialogue": dialogue,
		"description": description,
		"portrait": icon.resource_path if icon != null else "",
		"icon": icon.resource_path if icon != null else "",
		"is_known": true,
		"is_friendly": attitude == CharacterJournalManager.CharacterAttitude.FRIENDLY,
		"world_position": {
			"x": global_position.x,
			"y": global_position.y,
			"z": global_position.z,
		},
		"voice_sound": voice_sound.resource_path if voice_sound != null else "",
		"can_be_purred": can_be_purred,
	}

func highlight_on() -> void:
	pulse_time = 0.0
	glow_light.visible = true

func highlight_off() -> void:
	glow_light.light_energy = base_light_energy

func _choose_new_patrol_target() -> void:
	var angle: float = random.randf_range(0.0, TAU)
	var distance: float = random.randf_range(1.0, patrol_radius)
	patrol_target = spawn_position + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)

func _get_random_phrase() -> String:
	var phrases: Array[String] = random_phrases
	if phrases.is_empty():
		phrases = _get_default_phrases()
	if phrases.is_empty():
		return short_phrase

	var index: int = random.randi_range(0, phrases.size() - 1)
	return phrases[index]

func _get_default_phrases() -> Array[String]:
	match character_type:
		CharacterJournalManager.CharacterType.CAT:
			return _get_cat_phrases()
		CharacterJournalManager.CharacterType.HUMAN:
			return _get_human_phrases()
		CharacterJournalManager.CharacterType.DOG:
			return _get_dog_phrases()
		CharacterJournalManager.CharacterType.BIRD:
			return _get_bird_phrases()
		CharacterJournalManager.CharacterType.RAT:
			return _get_rat_phrases()
		CharacterJournalManager.CharacterType.DEMON:
			return _get_shadow_phrases()
	return [short_phrase]

func _get_cat_phrases() -> Array[String]:
	match attitude:
		CharacterJournalManager.CharacterAttitude.FRIENDLY:
			return [
				"Ты тоже его ищешь?",
				"Я знаю все крыши и двери.",
				"Держись ближе к тёплому свету.",
			]
	return [
		short_phrase,
		"Mrr?",
		"Сегодня ночью улица пахнет странно.",
	]

func _get_human_phrases() -> Array[String]:
	match attitude:
		CharacterJournalManager.CharacterAttitude.FRIENDLY:
			return [
				"Ты тоже его ищешь?",
				"Я видел странный свет возле метро.",
				"Будь осторожен.",
			]
		CharacterJournalManager.CharacterAttitude.HOSTILE:
			return [
				"Не подходи ближе.",
				"Уходи.",
				"На этой улице опасно.",
			]
	return [
		short_phrase,
		"Оставь меня в покое.",
		"У меня нет времени.",
	]

func _get_dog_phrases() -> Array[String]:
	match attitude:
		CharacterJournalManager.CharacterAttitude.FRIENDLY:
			return [
				"Woof.",
				"Я помню этот запах.",
				"Держись за мной.",
			]
		CharacterJournalManager.CharacterAttitude.HOSTILE:
			return [
				"Woof!",
				"Не подходи ближе!",
				"Моё. Эти ворота мои.",
			]
	return [
		"Woof?",
		"Здесь кто-то прошёл.",
		"Я чую дождь и страх.",
	]

func _get_bird_phrases() -> Array[String]:
	match attitude:
		CharacterJournalManager.CharacterAttitude.HOSTILE:
			return [
				"Кар-кар-кар!",
				"Слишком близко!",
				"Смотрите вниз, смотрите вниз!",
			]
	return [
		"Caw.",
		"Я видела движение там, где его не должно быть.",
		"Крыши знают.",
	]

func _get_rat_phrases() -> Array[String]:
	match attitude:
		CharacterJournalManager.CharacterAttitude.HOSTILE:
			return [
				"Отойди.",
				"Котам в трубах не место.",
				"Я сказал, уходи.",
			]
	return [
		short_phrase,
		"Я знаю путь под улицей.",
		"Не спрашивай меня. Не здесь.",
	]

func _get_shadow_phrases() -> Array[String]:
	return [
		"Не подходи ближе.",
		"Ты слышал это в другом месте.",
		"Свет ошибается.",
	]

func _validate_attitude(value: int) -> int:
	match character_type:
		CharacterJournalManager.CharacterType.CAT:
			if value == CharacterJournalManager.CharacterAttitude.HOSTILE:
				return CharacterJournalManager.CharacterAttitude.NEUTRAL
		CharacterJournalManager.CharacterType.BIRD, CharacterJournalManager.CharacterType.RAT:
			if value == CharacterJournalManager.CharacterAttitude.FRIENDLY:
				return CharacterJournalManager.CharacterAttitude.NEUTRAL
		CharacterJournalManager.CharacterType.DEMON:
			return CharacterJournalManager.CharacterAttitude.HOSTILE
	return value

# Jolt capsules require uniform body scale. Keep the authored world position,
# bake dimensions into unique shapes, and detach inherited nonuniform scale.
func _normalize_physics_transform() -> void:
	var authored := global_transform
	var dimensions := authored.basis.get_scale().abs() * authored_dimensions
	top_level = true
	global_transform = Transform3D(authored.basis.orthonormalized(), authored.origin)
	for shape_node in [get_node("CollisionShape3D"), get_node("InteractionArea/CollisionShape3D")]:
		shape_node.shape = shape_node.shape.duplicate()
		if shape_node.shape is CapsuleShape3D:
			shape_node.shape.radius *= maxf(dimensions.x, dimensions.z)
			shape_node.shape.height = maxf(shape_node.shape.radius * 2.0, shape_node.shape.height * dimensions.y)
		elif shape_node.shape is SphereShape3D:
			shape_node.shape.radius *= maxf(dimensions.x, dimensions.z)
		shape_node.position *= dimensions
	get_node("Billboard").scale *= dimensions

func _build_story_placeholder() -> void:
	var model := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.24 if character_type == CharacterJournalManager.CharacterType.CAT else 0.32
	mesh.height = 0.55 if character_type == CharacterJournalManager.CharacterType.CAT else 1.7
	model.mesh = mesh
	model.position.y = mesh.height * 0.5
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("cf8e44") if character_type == CharacterJournalManager.CharacterType.CAT else (Color("626eae") if name.begins_with("NPC_AnimalControl") else Color("9b69a8"))
	model.material_override = material
	add_child(model)
	var label := Label3D.new()
	label.text = character_name
	label.position.y = mesh.height + 0.4
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.pixel_size = 0.008
	add_child(label)
