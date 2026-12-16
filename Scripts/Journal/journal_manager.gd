extends Node

signal entries_changed

const SAVE_PATH: String = "user://memory_journal.json"

enum MemoryType {
	SMELL,
	TRACE,
	OBJECT,
	SYMBOL,
	PLACE,
	ANOMALY
}

const CATEGORY_NAMES: Dictionary = {
	MemoryType.SMELL: "Запахи",
	MemoryType.TRACE: "Следы",
	MemoryType.OBJECT: "Предметы",
	MemoryType.SYMBOL: "Символы",
	MemoryType.PLACE: "Места",
	MemoryType.ANOMALY: "Аномалии",
}

const CHAPTER1_QUEST_DEFINITIONS: Dictionary = {
	"Cutscene_Intro": {"title": "Пробуждение", "objective": "Вспомнить, что случилось с хозяином."},
	"Quest_01_GoToCarTracks": {"title": "Найти следы шин", "objective": "Добраться до следов машины."},
	"Tutorial_01_Run": {"title": "Бег", "objective": "Для бега удерживай Shift. В Syberia дважды щёлкни ЛКМ."},
	"Quest_02_InspectTracksWithCatVision": {"title": "Изучить следы", "objective": "Удерживая Q, нажать E у следов шин."},
	"Tutorial_02_CatVision": {"title": "Кошачье зрение", "objective": "Удерживать Q, чтобы увидеть скрытые ауры."},
	"Quest_03_FollowOwnerAura": {"title": "След хозяина", "objective": "Идти по знакомой ауре."},
	"Quest_04_EscapeAnimalControl": {"title": "Убежать от отлова", "objective": "Убежать от службы отлова."},
	"Tutorial_03_Jump": {"title": "Прыжок", "objective": "Нажать Space, чтобы прыгнуть."},
	"Quest_045_PurrWithNeighbor": {"title": "Добрая соседка", "objective": "Мурчанием заслужить доверие соседки."},
	"Quest_05_TalkToOtherCat": {"title": "Другой кот", "objective": "Поговорить с дворовым котом."},
	"Dialogue_01_OtherCat": {"title": "Тихие", "objective": "Выслушать предупреждение другого кота."},
	"Quest_06_FollowTrailToRoad": {"title": "К дороге", "objective": "Продолжить идти по следу хозяина."},
	"Quest_07_CrossRoadToPark": {"title": "Перейти дорогу", "objective": "Безопасно перейти дорогу."},
	"Chapter_01_End": {"title": "Выход к парку", "objective": "Добраться до парка."},
}

const PARK_QUEST_DEFINITIONS: Dictionary = {
	"P01": {"title": "Вход в парк", "objective": "Войти в парк"},
	"P02": {"title": "Ложные следы", "objective": "Отыскать настоящий след хозяина"},
	"P03": {"title": "Отголоски прошлого", "objective": "Восстановить воспоминание на площадке"},
	"P04": {"title": "Служба отлова", "objective": "Незаметно пробраться в глубину парка"},
	"P05": {"title": "Искажённое пространство", "objective": "Найти выход из лабиринта"},
	"P06": {"title": "Агрессивная собака", "objective": "Найти способ пройти мимо собаки"},
	"P07": {"title": "Заброшенный парк", "objective": "Выяснить, что произошло с хозяином"},
	"P08": {"title": "Мудрая ворона", "objective": "Поговорить с вороной"},
	"P09": {"title": "Огни города", "objective": "Отправиться в город"},
}

const MEMORY_DEFINITIONS: Dictionary = {
	"chapter1_car_tracks": {
		"title": "Следы шин",
		"short_description": "Следы машины рядом со знакомым запахом.",
		"full_description": "На следах шин остался запах хозяина. Он был здесь, но рядом с его следом притаилось что-то чужое.",
		"category": MemoryType.TRACE,
	},
	"chapter1_owner_aura": {
		"title": "Аура хозяина",
		"short_description": "Тонкий знакомый след ведёт дальше.",
		"full_description": "Кошачье зрение различает знакомую ауру хозяина. След уходит от шин через деревню.",
		"category": MemoryType.TRACE,
		"requires_cat_vision": true,
	},
	"chapter1_strange_aura": {
		"title": "Неизвестная аура",
		"short_description": "Холодный след соприкасается со следом хозяина.",
		"full_description": "Рядом с аурой хозяина остаётся чужая холодная аура. Кот ещё не знает, кому она принадлежит.",
		"category": MemoryType.ANOMALY,
		"requires_cat_vision": true,
	},
	"chapter1_the_quiet": {
		"title": "Тихие",
		"short_description": "Дворовый кот предупреждает о тех, кого люди не замечают.",
		"full_description": "Тихие приходят, когда люди начинают пахнуть пустотой. Они остаются рядом, пока их не замечают.",
		"category": MemoryType.ANOMALY,
	},
	"old_tobacco_smell": {
		"title": "Запах старого табака",
		"short_description": "Сухой вечерний запах у пустого крыльца.",
		"full_description": "У крыльца ещё пахнет старым табаком. Хозяин часто сидел здесь по вечерам. Запах почти выветрился, но кот всё ещё помнит это место.",
		"category": MemoryType.SMELL,
	},
	"scratched_fence_trace": {
		"title": "Царапины на досках",
		"short_description": "Тонкие царапины тянутся вдоль забора.",
		"full_description": "На старых досках остались свежие царапины. Они слишком низко для человека и слишком ровные, чтобы быть случайными.",
		"category": MemoryType.TRACE,
	},
	"lost_key_object": {
		"title": "Ржавый ключ",
		"short_description": "От маленького ключа пахнет дождём и железом.",
		"full_description": "Ржавый ключ лежит в пыли, словно кто-то уронил его впопыхах. Здесь он ничего не открывает, но воспоминание о двери становится яснее.",
		"category": MemoryType.OBJECT,
	},
	"chalk_symbol": {
		"title": "Меловая метка",
		"short_description": "Метка на земле кажется знакомой только в темноте.",
		"full_description": "Меловая метка почти стёрлась. Её линии напоминают карту района, но один переулок нарисован там, где его никогда не было.",
		"category": MemoryType.SYMBOL,
	},
	"quiet_bench_place": {
		"title": "Пустая скамейка",
		"short_description": "Кто-то долго ждал здесь.",
		"full_description": "Скамейка стоит чуть в стороне от фонаря. Дерево всё ещё хранит тепло незнакомых рук, хотя ночь давно остыла.",
		"category": MemoryType.PLACE,
	},
	"cold_window_anomaly": {
		"title": "Холодное окно",
		"short_description": "В окне отражается улица, которой здесь нет.",
		"full_description": "Стекло холоднее воздуха. В отражении виднеется другой двор: тёмный, пустой и слишком тихий.",
		"category": MemoryType.ANOMALY,
	},
	"raincoat_smell": {
		"title": "Запах мокрого пальто",
		"short_description": "На камне остался тяжёлый запах дождя.",
		"full_description": "У края дорожки держится запах мокрого пальто. Кто-то долго стоял здесь, боясь выйти на свет фонаря.",
		"category": MemoryType.SMELL,
	},
	"spilled_milk_smell": {
		"title": "Запах кислого молока",
		"short_description": "У крыльца пахнет пролитым молоком.",
		"full_description": "У ступенек притаился запах кислого молока. Миска давно пуста, но кот помнит, как её наполняли каждый вечер.",
		"category": MemoryType.SMELL,
	},
	"tiny_paw_trace": {
		"title": "Маленькие следы лап",
		"short_description": "Цепочка маленьких следов уходит между домами.",
		"full_description": "Маленькие следы пересекают дорогу и внезапно обрываются, словно тот, кто их оставил, остановился и поднял взгляд.",
		"category": MemoryType.TRACE,
	},
	"ash_footprint_trace": {
		"title": "Пепельный след лапы",
		"short_description": "След на земле похож на тень лапы.",
		"full_description": "Пепельный след не исчезает на ветру. Он холоднее земли вокруг и заметен почти только краем глаза.",
		"category": MemoryType.TRACE,
	},
	"cracked_cup_object": {
		"title": "Треснувшая чашка",
		"short_description": "У стены стоит маленькая чашка.",
		"full_description": "Треснувшую чашку аккуратно поставили у стены. Воды в ней нет, но на дне осталось тонкое тёмное кольцо, похожее на след старого чая.",
		"category": MemoryType.OBJECT,
	},
	"bent_lantern_object": {
		"title": "Погнутый фонарь",
		"short_description": "Фонарь светит ниже, чем должен.",
		"full_description": "Погнутый фонарь наклонился к дороге. Его свет тёплый, но усталый, словно он давно пытается на что-то указать.",
		"category": MemoryType.OBJECT,
	},
	"red_thread_object": {
		"title": "Красная нить",
		"short_description": "Тонкая нить зацепилась за доску.",
		"full_description": "Красная нить зацепилась за старую доску. Она слишком чистая для этой улицы и тянется к пустому двору.",
		"category": MemoryType.OBJECT,
	},
	"door_scratch_symbol": {
		"title": "Метка на двери",
		"short_description": "На двери выцарапан неровный знак.",
		"full_description": "Метка на двери похожа на букву, которую кто-то забыл дописать. Дерево вокруг царапин потемнело, словно после дождя.",
		"category": MemoryType.SYMBOL,
	},
	"crooked_moon_symbol": {
		"title": "Кривая луна",
		"short_description": "На камне нарисована тонкая дуга.",
		"full_description": "Кривую луну едва видно. Если кот смотрит слишком долго, дуга словно меняет форму.",
		"category": MemoryType.SYMBOL,
	},
	"warm_window_place": {
		"title": "Тёплое окно",
		"short_description": "Единственное окно, в котором ещё горит свет.",
		"full_description": "Тёплое окно смотрит на пустую улицу. За ним ничего не движется, но кот ощущает знакомое спокойствие.",
		"category": MemoryType.PLACE,
	},
	"narrow_alley_place": {
		"title": "Узкий проход",
		"short_description": "Место, где город становится слишком тихим.",
		"full_description": "Узкий проход между домами поглощает шаги. Даже фонарь светит здесь осторожнее, чем на дороге.",
		"category": MemoryType.PLACE,
	},
	"whispering_stone_anomaly": {
		"title": "Шепчущий камень",
		"short_description": "Камень едва заметно дрожит у самой земли.",
		"full_description": "Шепчущий камень кажется обычным, пока кот не подойдёт ближе. Что-то внутри него звучит как очень далёкая лестница.",
		"category": MemoryType.ANOMALY,
	},
	"hidden_bell_anomaly": {
		"title": "Безмолвный колокольчик",
		"short_description": "Он виден только кошачьим зрением.",
		"full_description": "Маленький колокольчик висит в воздухе без верёвки. Он не звенит, но от него расходятся холодные круги тишины.",
		"category": MemoryType.ANOMALY,
	},
	"blue_thread_trace": {
		"title": "Синяя нить",
		"short_description": "След виден только особым взглядом.",
		"full_description": "Синяя нить тянется над землёй, не касаясь пыли. Она дрожит, когда кот смотрит на неё слишком долго.",
		"category": MemoryType.TRACE,
	},
	"mirror_shard_object": {
		"title": "Осколок зеркала",
		"short_description": "При обычном свете его почти не видно.",
		"full_description": "Осколок зеркала отражает не дома, а пустую улицу после дождя. На миг в отражении появляется рука.",
		"category": MemoryType.OBJECT,
	},
	"cold_fishbone_symbol": {
		"title": "Знак рыбьей кости",
		"short_description": "На дороге проступает тонкая метка.",
		"full_description": "Рыбья кость нарисована линиями холодного света. Это не еда и не след, а скорее предупреждение для кота.",
		"category": MemoryType.SYMBOL,
	},
	"empty_bowl_smell": {
		"title": "Запах пустой миски",
		"short_description": "Почти незаметный запах давней заботы.",
		"full_description": "Запах пустой миски различим только кошачьим зрением. Он тёплый и грустный, как место, где кто-то долго ждал.",
		"category": MemoryType.SMELL,
	},
	"memory_footprints_path": {
		"title": "Цепочка следов лап",
		"short_description": "Следы ведут к тихой части улицы.",
		"full_description": "След виден только кошачьим зрением. Отпечатки тянутся вдоль дороги с удивительной уверенностью, словно их оставил тот, кто точно знал, куда идти.",
		"category": MemoryType.TRACE,
		"requires_cat_vision": true,
	},
	"park_playground_memory": {
		"title": "Хозяин был здесь",
		"short_description": "Хозяин был на площадке не один.",
		"full_description": "Хозяин был здесь. Он заметил кого-то среди деревьев. Кажется, эти странные тени преследовали его.",
		"category": MemoryType.PLACE,
	},
	"park_other_world_memory": {
		"title": "Отражение Иного мира",
		"short_description": "Хозяин тоже видел этот странный мир.",
		"full_description": "Хозяин тоже видел этот странный мир. Возможно, он знал о Тихих гораздо больше, чем я думал.",
		"category": MemoryType.ANOMALY,
	},
}
var collected_entries: Dictionary = {}
const INITIAL_PARK_STATE := {"owner_trail_discovered": false, "playground_memory_completed": false, "maze_completed": false, "other_world_memory_seen": false, "silent_encounter_seen": false, "crow_conversation_completed": false, "park_exit_opened": false, "found_memory_ids": {}, "triggered_event_ids": {}}
var park_state: Dictionary = INITIAL_PARK_STATE.duplicate(true)
var nearby_object: Node = null
var journal_ui: Node = null
var current_popup_requires_cat_vision: bool = false
var chapter1_story: Dictionary = {}

func _ready() -> void:
	load_progress()

func restore_session(data: Dictionary) -> void:
	collected_entries = data.get("journal", {})
	chapter1_story = data.get("quests", {})
	park_state = INITIAL_PARK_STATE.duplicate(true)
	park_state.merge(data.get("park", {}), true)
	nearby_object = null
	current_popup_requires_cat_vision = false
	entries_changed.emit()

func _input(event: InputEvent) -> void:
	if is_player_control_locked() or is_story_dialogue_open():
		return
	if event is InputEventKey and not event.echo:
		if event.physical_keycode == KEY_Q and not event.pressed:
			_close_cat_vision_prompt()
			get_viewport().set_input_as_handled()
			return

		if not event.pressed:
			return

		if event.physical_keycode == KEY_E:
			if journal_ui != null and journal_ui.is_memory_popup_open():
				_close_memory_popup()
				get_viewport().set_input_as_handled()
			elif nearby_object != null and (journal_ui == null or not journal_ui.is_journal_open()):
				nearby_object.interact()
				get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_TAB or event.physical_keycode == KEY_J:
			_toggle_journal()
			get_viewport().set_input_as_handled()

func set_journal_ui(ui: Node) -> void:
	journal_ui = ui

func set_nearby_object(object: Node) -> void:
	nearby_object = object
	if journal_ui != null and object != null:
		var prompt_text := "[E] Осмотреть"
		if object.has_method("get_interaction_prompt"):
			prompt_text = str(object.call("get_interaction_prompt"))
		if object is Node3D and journal_ui.has_method("show_prompt_for_node"):
			journal_ui.show_prompt_for_node(prompt_text, object)
		else:
			journal_ui.show_prompt(prompt_text)

func clear_nearby_object(object: Node) -> void:
	if nearby_object != object:
		return

	nearby_object = null
	if journal_ui != null:
		journal_ui.hide_prompt()

func collect_entry(entry: Dictionary) -> void:
	_collect_entries([entry], true)

func collect_entries(entries: Array[Dictionary], show_popup: bool = true) -> void:
	_collect_entries(entries, show_popup)

func _collect_entries(entries: Array[Dictionary], show_popup: bool) -> void:
	var last_new_entry: Dictionary = {}
	var changed := false
	for entry in entries:
		var entry_id: String = str(entry.get("id", ""))
		if entry_id.is_empty():
			continue
		var normalized_entry: Dictionary = _normalize_entry(entry)
		var was_new: bool = not collected_entries.has(entry_id)
		normalized_entry["is_collected"] = true
		collected_entries[entry_id] = normalized_entry
		if was_new:
			changed = true
			last_new_entry = normalized_entry

	if changed:
		save_progress()
		entries_changed.emit()
	if show_popup and not last_new_entry.is_empty() and journal_ui != null:
		current_popup_requires_cat_vision = bool(last_new_entry.get("requires_cat_vision", false))
		journal_ui.show_memory_popup(last_new_entry)

func reset_chapter1_story() -> void:
	chapter1_story.clear()
	entries_changed.emit()

func record_chapter1_quest(quest_id: String, state: String) -> void:
	chapter1_story[quest_id] = state
	entries_changed.emit()

func get_chapter1_story() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for quest_id in chapter1_story:
		var definition: Dictionary = PARK_QUEST_DEFINITIONS.get(quest_id, CHAPTER1_QUEST_DEFINITIONS.get(quest_id, {})) as Dictionary
		result.append({
			"id": quest_id,
			"title": tr(str(definition.get("title", quest_id))),
			"objective": tr(str(definition.get("objective", ""))),
			"state": str(chapter1_story[quest_id]),
		})
	return result

func get_entries_for_category(category: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in collected_entries.values():
		if entry is Dictionary:
			var entry_dictionary: Dictionary = _normalize_entry(entry as Dictionary)
			if int(entry_dictionary.get("category", -1)) == category:
				result.append(entry_dictionary)
	return result

func is_collected(entry_id: String) -> bool:
	return collected_entries.has(entry_id)

func is_player_control_locked() -> bool:
	var player: Node = get_tree().get_first_node_in_group("player")
	return is_instance_valid(player) and player.get("controls_locked") == true

func is_story_dialogue_open() -> bool:
	var scene := get_tree().current_scene
	var dialogue := scene.find_child("DialogueManager", true, false) if scene != null else null
	return dialogue != null and dialogue.get("is_open") == true

func is_scene_input_blocked() -> bool:
	return is_story_dialogue_open() or is_player_control_locked() or (journal_ui != null and (journal_ui.is_journal_open() or journal_ui.is_memory_popup_open()))

func save_progress() -> void:
	if SaveManager.session_active:
		SaveManager.request_save()
		return
	if "--village-regression" in OS.get_cmdline_user_args(): return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return

	var save_data: Dictionary = collected_entries.duplicate(true)
	save_data["_park_state"] = park_state
	file.store_string(JSON.stringify(save_data))

func load_progress() -> void:
	if "--village-regression" in OS.get_cmdline_user_args(): return
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		collected_entries = parsed as Dictionary
		if collected_entries.has("_park_state") and collected_entries["_park_state"] is Dictionary:
			park_state.merge(collected_entries["_park_state"] as Dictionary, true)
			collected_entries.erase("_park_state")

func get_park_flag(flag_name: String) -> bool:
	return bool(park_state.get(flag_name, false))

func set_park_flag(flag_name: String, value: bool = true) -> void:
	if bool(park_state.get(flag_name, false)) == value: return
	park_state[flag_name] = value
	save_progress()

func is_park_event_triggered(event_id: String) -> bool:
	return bool((park_state.get("triggered_event_ids", {}) as Dictionary).get(event_id, false))

func mark_park_event_triggered(event_id: String) -> void:
	if event_id.is_empty(): return
	var events: Dictionary = park_state.get("triggered_event_ids", {}) as Dictionary
	events[event_id] = true
	park_state["triggered_event_ids"] = events
	save_progress()

func get_category_name(category: int) -> String:
	return str(CATEGORY_NAMES.get(category, "Запись"))

func _normalize_entry(entry: Dictionary) -> Dictionary:
	var normalized_entry: Dictionary = entry.duplicate(true)
	var entry_id: String = str(normalized_entry.get("id", ""))
	if MEMORY_DEFINITIONS.has(entry_id):
		var definition: Dictionary = MEMORY_DEFINITIONS[entry_id] as Dictionary
		for key in definition.keys():
			normalized_entry[key] = definition[key]
	for key in ["title", "short_description", "full_description"]:
		if normalized_entry.has(key):
			normalized_entry[key] = tr(str(normalized_entry[key]))
	return normalized_entry

func _toggle_journal() -> void:
	if journal_ui == null:
		return

	if journal_ui.is_journal_open():
		journal_ui.close_journal()
	else:
		current_popup_requires_cat_vision = false
		journal_ui.open_journal()

func _close_memory_popup() -> void:
	if journal_ui == null:
		return

	current_popup_requires_cat_vision = false
	journal_ui.close_memory_popup()

func _close_cat_vision_prompt() -> void:
	if nearby_object != null and nearby_object.is_in_group("cat_vision_revealed"):
		if nearby_object.has_method("force_hide_cat_vision_prompt"):
			nearby_object.call("force_hide_cat_vision_prompt")
		else:
			clear_nearby_object(nearby_object)

	if journal_ui != null and journal_ui.is_memory_popup_open() and current_popup_requires_cat_vision:
		_close_memory_popup()
