extends Control
## Menú principal minimalista retro con gradiente verde neón/negro y navegación por teclado o ratón.

@onready var btn_new_game: Button = $MenuUI/MenuColumn/NewGameButton
@onready var btn_continue: Button = $MenuUI/MenuColumn/ContinueButton
@onready var btn_act2: Button = $MenuUI/MenuColumn/Act2Button
@onready var btn_act3: Button = $MenuUI/MenuColumn/Act3Button
@onready var btn_act4: Button = $MenuUI/MenuColumn/Act4Button
@onready var btn_eyes: Button = $MenuUI/MenuColumn/EyesRoomButton
@onready var btn_act5: Button = $MenuUI/MenuColumn/Act5Button
@onready var btn_act6: Button = $MenuUI/MenuColumn/Act6Button
@onready var btn_act7: Button = $MenuUI/MenuColumn/Act7Button
@onready var btn_options: Button = $MenuUI/MenuColumn/OptionsButton
@onready var btn_quit: Button = $MenuUI/MenuColumn/QuitButton
@onready var endings_label: Label = $MenuUI/Footer/EndingsLabel
@onready var options_menu: CanvasLayer = $OptionsMenu

var _buttons: Array[Button] = []


func _ready() -> void:
	GameState.current_act = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").stop_loops()

	_buttons = [btn_new_game, btn_continue, btn_act2, btn_act3, btn_act4, btn_eyes, btn_act5, btn_act6, btn_act7, btn_options, btn_quit]
	for b: Button in _buttons:
		b.mouse_entered.connect(func() -> void: b.grab_focus())

	btn_new_game.pressed.connect(func() -> void: GameState.start_new_story(true))
	btn_continue.pressed.connect(_on_continue_pressed)
	btn_act2.pressed.connect(func() -> void: _launch_act(GameState.ACT2_HOUSE_SCENE, 2))
	btn_act3.pressed.connect(func() -> void: _launch_act(GameState.ACT3_ROOM_SCENE, 3))
	btn_act4.pressed.connect(func() -> void: _launch_act(GameState.ACT4_BACKROOMS_SCENE, 4))
	btn_eyes.pressed.connect(func() -> void: _launch_act(GameState.ACT4_EYES_SCENE, 4))
	btn_act5.pressed.connect(func() -> void: _launch_act(GameState.ACT5_BOSS_SCENE, 5))
	btn_act6.pressed.connect(func() -> void: _launch_act(GameState.ACT6_HOSPITAL_SCENE, 6))
	btn_act7.pressed.connect(func() -> void: _launch_act(GameState.ACT7_DOOM_SCENE, 7))
	btn_options.pressed.connect(func() -> void: options_menu.open())
	options_menu.closed.connect(func() -> void: btn_options.grab_focus())
	btn_quit.pressed.connect(func() -> void: get_tree().quit())

	GameState.ending_unlocked.connect(func(_id: int) -> void: _refresh_endings_ui())
	GameState.achievement_unlocked.connect(func(_id: String) -> void: _refresh_endings_ui())
	_refresh_endings_ui()

	var default_btn: Button = btn_continue if (GameState.get_unlocked_count() > 0 or GameState.highest_act_reached > 1) else btn_new_game
	default_btn.grab_focus()


func _launch_act(scene_path: String, act_num: int) -> void:
	GameState.reset_run_state()
	GameState.go_to_scene(scene_path, act_num)


func _on_continue_pressed() -> void:
	GameState.reset_run_state()
	if GameState.highest_act_reached >= 7:
		GameState.go_to_scene(GameState.ACT7_DOOM_SCENE, 7)
	elif GameState.highest_act_reached >= 6:
		GameState.go_to_scene(GameState.ACT6_HOSPITAL_SCENE, 6)
	elif GameState.highest_act_reached >= 5:
		GameState.go_to_scene(GameState.ACT5_BOSS_SCENE, 5)
	elif GameState.highest_act_reached >= 4:
		GameState.go_to_scene(GameState.ACT4_BACKROOMS_SCENE, 4)
	elif GameState.highest_act_reached >= 3:
		GameState.go_to_scene(GameState.ACT3_ROOM_SCENE, 3)
	elif GameState.highest_act_reached >= 2:
		GameState.go_to_scene(GameState.ACT2_HOUSE_SCENE, 2)
	else:
		GameState.start_new_story(false)


func _refresh_endings_ui() -> void:
	var unlocked: Array[int] = GameState.get_unlocked_endings()
	var endings_text: String = "Finales desbloqueados: 0/6 (2 finales felices)"
	if not unlocked.is_empty():
		var names: PackedStringArray = []
		for id: int in unlocked:
			var meta: Dictionary = GameState.get_ending_meta(id)
			names.append(str(meta.get("name", "Final %d" % id)))
		endings_text = "Finales desbloqueados (%d/6): %s" % [unlocked.size(), " • ".join(names)]

	var unlocked_achs: Array[String] = GameState.get_unlocked_achievements()
	if not unlocked_achs.is_empty():
		var ach_names: PackedStringArray = []
		for ach_id: String in unlocked_achs:
			var ach_meta: Dictionary = GameState.get_achievement_meta(ach_id)
			ach_names.append("★ %s" % str(ach_meta.get("name", ach_id)))
		endings_text += "  |  Logro oculto: %s" % " • ".join(ach_names)

	endings_label.text = endings_text
