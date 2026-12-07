extends Control

@export var game_scene_path: String = "res://MainScene.tscn"

@onready var new_game_button: Button = $Root/Menu/NewGameButton
@onready var load_button: Button = $Root/Menu/LoadButton
@onready var settings_button: Button = $Root/Menu/SettingsButton
@onready var exit_button: Button = $Root/Menu/ExitButton

var _restart_dialog: ConfirmationDialog
var _error_dialog: AcceptDialog

func _ready() -> void:
	for button in [new_game_button, load_button, settings_button, exit_button]:
		_apply_button_style(button)

	new_game_button.pressed.connect(_on_new_game_pressed)
	load_button.pressed.connect(_continue_game)
	exit_button.pressed.connect(_exit_game)
	settings_button.disabled = true
	settings_button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_refresh_continue()

	_restart_dialog = ConfirmationDialog.new()
	_restart_dialog.name = "RestartConfirmation"
	_restart_dialog.title = "Новая игра"
	_restart_dialog.dialog_text = "Начать новую игру? Текущий прогресс будет потерян."
	_restart_dialog.ok_button_text = "Начать заново"
	_restart_dialog.cancel_button_text = "Отмена"
	_restart_dialog.confirmed.connect(_start_new_game)
	add_child(_restart_dialog)
	_apply_button_style(_restart_dialog.get_ok_button())
	_apply_button_style(_restart_dialog.get_cancel_button())

	_error_dialog = AcceptDialog.new()
	_error_dialog.title = "Lost Purr"
	add_child(_error_dialog)

func _refresh_continue() -> void:
	load_button.disabled = SaveManager.read_save().is_empty()
	load_button.mouse_default_cursor_shape = Control.CURSOR_ARROW if load_button.disabled else Control.CURSOR_POINTING_HAND

func _on_new_game_pressed() -> void:
	if SaveManager.read_save().is_empty():
		_start_new_game()
	else:
		_restart_dialog.popup_centered()
		_restart_dialog.get_cancel_button().grab_focus()

func _start_new_game() -> void:
	var game := load(game_scene_path) as PackedScene
	if game == null or SaveManager.discard_save() != OK:
		_show_error("Не удалось начать новую игру.")
		return
	_open_game(game, {})

func _continue_game() -> void:
	var data := SaveManager.read_save()
	var game := load(game_scene_path) as PackedScene
	if data.is_empty() or game == null:
		_refresh_continue()
		_show_error("Не удалось загрузить сохранение.")
		return
	_open_game(game, data)

func _open_game(game: PackedScene, data: Dictionary) -> void:
	if get_tree().change_scene_to_packed(game) != OK:
		_show_error("Не удалось открыть игру.")
		return
	SaveManager.begin_session(data)

func _show_error(message: String) -> void:
	_error_dialog.dialog_text = message
	_error_dialog.popup_centered()

func _exit_game() -> void:
	get_tree().quit()

func _apply_button_style(button: Button) -> void:
	button.add_theme_color_override("font_color", Color(0.96, 0.88, 0.68, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.72, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.78, 0.64, 0.42, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.42, 0.36, 0.28, 1.0))
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_stylebox_override("normal", _make_button_style(Color(0.08, 0.07, 0.05, 0.78), Color(0.36, 0.30, 0.20, 0.75)))
	button.add_theme_stylebox_override("hover", _make_button_style(Color(0.16, 0.13, 0.09, 0.88), Color(0.64, 0.52, 0.32, 0.95)))
	button.add_theme_stylebox_override("pressed", _make_button_style(Color(0.05, 0.04, 0.03, 0.92), Color(0.86, 0.72, 0.42, 1.0)))
	button.add_theme_stylebox_override("disabled", _make_button_style(Color(0.05, 0.045, 0.035, 0.42), Color(0.18, 0.15, 0.11, 0.50)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _make_button_style(background_color: Color, border_color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	return style
