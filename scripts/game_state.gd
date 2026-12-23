extends Node
## Autoload global que centraliza el estado narrativo, psicosis, combate y finales persistentes.

signal act_changed(new_act: int)
signal trip_intensity_changed(new_intensity: float)
signal room_loop_changed(new_loop_count: int)
signal boss_player_hp_changed(current_hp: int, max_hp: int)
signal boss_hp_changed(current_hp: float, max_hp: float)
signal ending_unlocked(ending_id: int)
signal achievement_unlocked(achievement_id: String)
signal settings_changed

const ENDINGS_SAVE_PATH: String = "user://endings.cfg"
const SETTINGS_SAVE_PATH: String = "user://settings.cfg"
const ENDINGS_SECTION: String = "endings"
const ACHIEVEMENTS_SECTION: String = "achievements"
const STATE_SECTION: String = "meta"

const ACHIEVEMENTS_META: Dictionary = {
	"pizza_god": {
		"name": "EQUILIBRIO IMPOSIBLE",
		"desc": "Superaste la tormenta de equilibrio y llegaste con las 3 pizzas intactas.",
		"hidden": true
	}
}

const PIXEL_RES_PRESETS: Array[Dictionary] = [
	{"label": "Muy Alto (180p)", "height": 180.0},
	{"label": "Retro PS1 (240p)", "height": 240.0},
	{"label": "Medio (360p)", "height": 360.0},
	{"label": "Suave (480p)", "height": 480.0}
]
const WINDOW_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080)
]

const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"
const PROLOGUE_DAY1_SCENE: String = "res://scenes/acts/prologue_day1.tscn"
const PROLOGUE_DAY2_SCENE: String = "res://scenes/acts/prologue_day2.tscn"
const ACT1_BUS_SCENE: String = "res://scenes/acts/act1_bus.tscn"
const ACT1_STREETS_SCENE: String = "res://scenes/acts/act1_streets.tscn"
const ACT2_HOUSE_SCENE: String = "res://scenes/acts/act2_house.tscn"
const ACT2B_CONTAINMENT_SCENE: String = "res://scenes/acts/act2_5_containment.tscn"
const ACT3_ROOM_SCENE: String = "res://scenes/acts/act3_room.tscn"
const ACT4_BACKROOMS_SCENE: String = "res://scenes/acts/act4_backrooms.tscn"
const ACT4_EYES_SCENE: String = "res://scenes/acts/act4_eyes_room.tscn"
const ACT5_BOSS_SCENE: String = "res://scenes/acts/act5_boss.tscn"
const ACT6_HOSPITAL_SCENE: String = "res://scenes/acts/act6_hospital.tscn"
const ACT7_DOOM_SCENE: String = "res://scenes/acts/act7_doom_streets.tscn"
const ACT8_FINAL_ROOM_SCENE: String = "res://scenes/acts/act8_final_room.tscn"

const STORY_SCENE_ORDER: Array[String] = [
	ACT1_BUS_SCENE,
	ACT1_STREETS_SCENE,
	PROLOGUE_DAY1_SCENE,
	PROLOGUE_DAY2_SCENE,
	ACT2_HOUSE_SCENE,
	ACT2B_CONTAINMENT_SCENE,
	ACT3_ROOM_SCENE,
	ACT4_BACKROOMS_SCENE,
	ACT4_EYES_SCENE,
	ACT5_BOSS_SCENE,
	ACT6_HOSPITAL_SCENE,
	ACT7_DOOM_SCENE,
	ACT8_FINAL_ROOM_SCENE
]
const MAX_ROOM_LOOPS: int = 4
const DEFAULT_BOSS_PLAYER_HP: int = 4
const DEFAULT_BOSS_HP: float = 100.0

const ENDINGS_META: Dictionary = {
	1: {
		"name": "1. PRESO (No eran demonios)",
		"desc": "Derrotaste a ESSEL... pero cuando el viaje se cortó en seco, descubriste que ESSEL era Angela convertida en monstruo por tu mente. Ahora Patrick mira las rejas en silencio."
	},
	2: {
		"name": "2. EL HOSPITAL (Canónico)",
		"desc": "Aioria Mujer logró llamar a la policía mientras intentabas defenderte de Angela (ESSEL). Patrick despertó bajo la luz fría del hospital con el teléfono estrellado."
	},
	3: {
		"name": "3. TODO ES IA (Secreto)",
		"desc": "Aceptaste el código. 2, 2, 2, 3, 3, 3... Nada era real, solo un prompt reiniciándose en una segunda oportunidad infinita."
	},
	4: {
		"name": "4. ES COMÚN (Bucle Eterno)",
		"desc": "Essel te consumió. \"Es común... segunda oportunidad...\" La estática roja te devolvió bruscamente al autobús nocturno."
	},
	5: {
		"name": "5. BUEN FINAL (Volviste al autobús)",
		"desc": "Escuchaste tu mal presentimiento antes de alejarte. Subiste de vuelta al autobús nocturno, dormiste a salvo en el hostal y jamás caíste en el viaje."
	},
	6: {
		"name": "6. FINAL FELIZ 2 (Pizza y Gatorade a casa)",
		"desc": "Hiciste caso al mal presentimiento en Gran Vía. En vez de ir donde Aioria Mujer, regresaste sano y salvo a tu casa con el Gatorade rojo y tus pizzas."
	}
}

var current_act: int = 0:
	set(value):
		if current_act == value:
			return
		current_act = value
		if body != null:
			body.simulation_active = (current_act >= 1 and current_act <= 5)
		act_changed.emit(current_act)

var trip_intensity: float = 0.0:
	set(value):
		var clamped: float = clampf(value, 0.0, 1.0)
		if is_equal_approx(trip_intensity, clamped):
			return
		trip_intensity = clamped
		trip_intensity_changed.emit(trip_intensity)

var room_loop_count: int = 1:
	set(value):
		var clamped: int = clampi(value, 1, MAX_ROOM_LOOPS)
		if room_loop_count == clamped:
			return
		room_loop_count = clamped
		room_loop_changed.emit(room_loop_count)

var boss_player_max_hp: int = DEFAULT_BOSS_PLAYER_HP
var boss_player_hp: int = DEFAULT_BOSS_PLAYER_HP:
	set(value):
		var clamped: int = clampi(value, 0, boss_player_max_hp)
		if boss_player_hp == clamped:
			return
		boss_player_hp = clamped
		boss_player_hp_changed.emit(boss_player_hp, boss_player_max_hp)

var boss_max_hp: float = DEFAULT_BOSS_HP
var boss_hp: float = DEFAULT_BOSS_HP:
	set(value):
		var clamped: float = clampf(value, 0.0, boss_max_hp)
		if is_equal_approx(boss_hp, clamped):
			return
		boss_hp = clamped
		boss_hp_changed.emit(boss_hp, boss_max_hp)

var permanent_glitch_loop: bool = false
var has_gatorade: bool = false
var pizzas_carried: int = 0
var phone_broken: bool = false
var highest_act_reached: int = 1
var highest_scene_path: String = ACT1_BUS_SCENE
var body: BodySystem

var audio_muted: bool = false
var master_volume: float = 1.0
var voice_volume: float = 1.0
var pixel_enabled: bool = true
var pixel_res_index: int = 1
var resolution_index: int = 0
var fullscreen_enabled: bool = false
var vsync_enabled: bool = true
var low_spec_mode: bool = true

var _unlocked_endings: Dictionary = {
	1: false,
	2: false,
	3: false,
	4: false,
	5: false,
	6: false
}
var _unlocked_achievements: Dictionary = {
	"pizza_god": false
}
var _is_loading_scene: bool = false


func _ready() -> void:
	body = BodySystem.new()
	body.name = "BodySystem"
	add_child(body)
	_ensure_default_input_actions()
	load_endings()
	load_settings()
	call_deferred("apply_settings")


func reset_run_state() -> void:
	trip_intensity = 0.28 if permanent_glitch_loop else 0.0
	room_loop_count = 1
	boss_player_max_hp = DEFAULT_BOSS_PLAYER_HP
	boss_player_hp = DEFAULT_BOSS_PLAYER_HP
	boss_max_hp = DEFAULT_BOSS_HP
	boss_hp = DEFAULT_BOSS_HP
	has_gatorade = false
	pizzas_carried = 0
	phone_broken = false
	if body != null:
		body.reset_body()


func start_new_story(clear_glitch_loop: bool = true) -> void:
	if clear_glitch_loop:
		permanent_glitch_loop = false
	reset_run_state()
	go_to_scene(ACT1_BUS_SCENE, 1)


func go_to_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").stop_loops()
	go_to_scene(MAIN_MENU_SCENE, 0)


func go_to_scene(scene_path: String, act_number: int = -1, record_progress: bool = true) -> void:
	if _is_loading_scene:
		return
	if act_number >= 0:
		current_act = act_number
		if record_progress and scene_path != MAIN_MENU_SCENE:
			var changed: bool = false
			if act_number > highest_act_reached and act_number <= 8:
				highest_act_reached = act_number
				changed = true
			var new_idx: int = STORY_SCENE_ORDER.find(scene_path)
			var cur_idx: int = STORY_SCENE_ORDER.find(highest_scene_path)
			if new_idx != -1 and new_idx >= cur_idx and highest_scene_path != scene_path:
				highest_scene_path = scene_path
				changed = true
			if changed:
				save_endings()
	if not ResourceLoader.exists(scene_path):
		push_error("GameState: escena no encontrada en %s" % scene_path)
		return
	_load_scene_async(scene_path)


func _load_scene_async(scene_path: String) -> void:
	_is_loading_scene = true
	get_tree().paused = false

	var loader_ui: Node = get_node_or_null("/root/LoadingScreen")
	if loader_ui != null and loader_ui.has_method("begin_loading"):
		loader_ui.begin_loading(scene_path)
		await get_tree().process_frame
		await get_tree().process_frame

	var req_err: Error = ResourceLoader.load_threaded_request(scene_path, "PackedScene", false)
	if req_err != OK:
		push_warning("GameState: load_threaded_request falló (%d), usando cambio directo" % req_err)
		var fallback_err: Error = get_tree().change_scene_to_file(scene_path)
		if fallback_err != OK:
			push_error("GameState: error al cambiar a %s (código %d)" % [scene_path, fallback_err])
		await get_tree().process_frame
		if loader_ui != null and loader_ui.has_method("finish_loading"):
			await loader_ui.finish_loading(0.2)
		_is_loading_scene = false
		return

	var progress: Array = []
	var packed: PackedScene = null
	var start_ms: int = Time.get_ticks_msec()
	var is_headless: bool = DisplayServer.get_name() == "headless"

	while true:
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(scene_path, progress)
		var ratio: float = float(progress[0]) if not progress.is_empty() else 0.0
		if loader_ui != null and loader_ui.has_method("update_load_progress"):
			loader_ui.update_load_progress(ratio)

		if status == ResourceLoader.THREAD_LOAD_LOADED:
			packed = ResourceLoader.load_threaded_get(scene_path) as PackedScene
			break
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_warning("GameState: carga en hilo falló para %s (status=%d)" % [scene_path, status])
			break
		await get_tree().process_frame

	# Mantener un instante mínimo visible para que el jugador perciba la transición fluida.
	if not is_headless and loader_ui != null:
		var elapsed_ms: int = Time.get_ticks_msec() - start_ms
		if elapsed_ms < 220:
			if loader_ui.has_method("set_finalizing"):
				loader_ui.set_finalizing()
			await get_tree().create_timer(float(220 - elapsed_ms) / 1000.0).timeout
		else:
			if loader_ui.has_method("set_finalizing"):
				loader_ui.set_finalizing()
			await get_tree().process_frame

	var err: Error = OK
	if packed != null:
		err = get_tree().change_scene_to_packed(packed)
	else:
		err = get_tree().change_scene_to_file(scene_path)

	if err != OK:
		push_error("GameState: error al cambiar a %s (código %d)" % [scene_path, err])

	# Dejar que la nueva escena renderice sus primeros frames detrás del overlay antes de desvanecerlo.
	await get_tree().process_frame
	await get_tree().process_frame
	if loader_ui != null and loader_ui.has_method("finish_loading"):
		await loader_ui.finish_loading(0.0 if is_headless else 0.24)
	_is_loading_scene = false


func unlock_ending(ending_id: int) -> void:
	if not ENDINGS_META.has(ending_id):
		push_warning("GameState: ending_id inválido (%d)" % ending_id)
		return
	if ending_id == 4:
		permanent_glitch_loop = true
	if bool(_unlocked_endings.get(ending_id, false)):
		save_endings()
		return
	_unlocked_endings[ending_id] = true
	save_endings()
	ending_unlocked.emit(ending_id)


func is_ending_unlocked(ending_id: int) -> bool:
	return bool(_unlocked_endings.get(ending_id, false))


func get_unlocked_endings() -> Array[int]:
	var result: Array[int] = []
	for id: int in [1, 2, 3, 4, 5, 6]:
		if is_ending_unlocked(id):
			result.append(id)
	return result


func get_unlocked_count() -> int:
	return get_unlocked_endings().size()


func get_ending_meta(ending_id: int) -> Dictionary:
	return ENDINGS_META.get(ending_id, {})


func unlock_achievement(achievement_id: String) -> bool:
	if not ACHIEVEMENTS_META.has(achievement_id):
		push_warning("GameState: achievement_id inválido (%s)" % achievement_id)
		return false
	var was_unlocked: bool = bool(_unlocked_achievements.get(achievement_id, false))
	_unlocked_achievements[achievement_id] = true
	save_endings()
	if not was_unlocked:
		achievement_unlocked.emit(achievement_id)
		return true
	return false


func is_achievement_unlocked(achievement_id: String) -> bool:
	return bool(_unlocked_achievements.get(achievement_id, false))


func get_unlocked_achievements() -> Array[String]:
	var result: Array[String] = []
	for ach_id: String in ACHIEVEMENTS_META.keys():
		if is_achievement_unlocked(ach_id):
			result.append(ach_id)
	return result


func get_achievement_meta(achievement_id: String) -> Dictionary:
	return ACHIEVEMENTS_META.get(achievement_id, {})


func load_endings() -> void:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(ENDINGS_SAVE_PATH)
	if err != OK:
		return
	for id: int in [1, 2, 3, 4, 5, 6]:
		_unlocked_endings[id] = bool(cfg.get_value(ENDINGS_SECTION, "ending_%d" % id, false))
	for ach_id: String in ACHIEVEMENTS_META.keys():
		_unlocked_achievements[ach_id] = bool(cfg.get_value(ACHIEVEMENTS_SECTION, ach_id, false))
	permanent_glitch_loop = bool(cfg.get_value(STATE_SECTION, "permanent_glitch_loop", false))
	highest_act_reached = clampi(int(cfg.get_value(STATE_SECTION, "highest_act_reached", 1)), 1, 8)
	highest_scene_path = str(cfg.get_value(STATE_SECTION, "highest_scene_path", ""))
	if highest_scene_path.is_empty() or not ResourceLoader.exists(highest_scene_path):
		highest_scene_path = _fallback_scene_for_act(highest_act_reached)


func save_endings() -> Error:
	var cfg := ConfigFile.new()
	for id: int in [1, 2, 3, 4, 5, 6]:
		cfg.set_value(ENDINGS_SECTION, "ending_%d" % id, bool(_unlocked_endings.get(id, false)))
	for ach_id: String in ACHIEVEMENTS_META.keys():
		cfg.set_value(ACHIEVEMENTS_SECTION, ach_id, bool(_unlocked_achievements.get(ach_id, false)))
	cfg.set_value(STATE_SECTION, "permanent_glitch_loop", permanent_glitch_loop)
	cfg.set_value(STATE_SECTION, "highest_act_reached", highest_act_reached)
	cfg.set_value(STATE_SECTION, "highest_scene_path", highest_scene_path)
	var err: Error = cfg.save(ENDINGS_SAVE_PATH)
	if err != OK:
		push_warning("GameState: no se pudo guardar %s (código %d)" % [ENDINGS_SAVE_PATH, err])
	return err


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_SAVE_PATH) != OK:
		return
	audio_muted = bool(cfg.get_value("audio", "muted", false))
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	voice_volume = clampf(float(cfg.get_value("audio", "voice_volume", 1.0)), 0.0, 1.0)
	pixel_enabled = bool(cfg.get_value("graphics", "pixel_enabled", true))
	pixel_res_index = clampi(int(cfg.get_value("graphics", "pixel_res_index", 1)), 0, PIXEL_RES_PRESETS.size() - 1)
	resolution_index = clampi(int(cfg.get_value("graphics", "resolution_index", 0)), 0, WINDOW_RESOLUTIONS.size() - 1)
	fullscreen_enabled = bool(cfg.get_value("graphics", "fullscreen_enabled", false))
	vsync_enabled = bool(cfg.get_value("graphics", "vsync_enabled", true))
	low_spec_mode = bool(cfg.get_value("graphics", "low_spec_mode", true))


func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", audio_muted)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "voice_volume", voice_volume)
	cfg.set_value("graphics", "pixel_enabled", pixel_enabled)
	cfg.set_value("graphics", "pixel_res_index", pixel_res_index)
	cfg.set_value("graphics", "resolution_index", resolution_index)
	cfg.set_value("graphics", "fullscreen_enabled", fullscreen_enabled)
	cfg.set_value("graphics", "vsync_enabled", vsync_enabled)
	cfg.set_value("graphics", "low_spec_mode", low_spec_mode)
	return cfg.save(SETTINGS_SAVE_PATH)


func apply_settings(apply_window: bool = true) -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.muted = audio_muted
	AudioServer.set_bus_mute(0, audio_muted)
	AudioServer.set_bus_volume_db(0, -80.0 if master_volume <= 0.01 else linear_to_db(master_volume))
	var voice_db: float = -80.0 if voice_volume <= 0.01 else linear_to_db(voice_volume)
	for bus_name: StringName in [&"Voice", &"DemonVoice"]:
		var b_idx: int = AudioServer.get_bus_index(bus_name)
		if b_idx != -1:
			AudioServer.set_bus_volume_db(b_idx, voice_db)

	var po: Node = get_node_or_null("/root/PixelOverlay")
	if po != null and po.has_method("apply_pixel_settings"):
		var preset: Dictionary = PIXEL_RES_PRESETS[clampi(pixel_res_index, 0, PIXEL_RES_PRESETS.size() - 1)]
		po.apply_pixel_settings(pixel_enabled, float(preset.get("height", 240.0)))

	# Optimización para PCs sin GPU dedicada: reduce carga de relleno 3D y usa LODs más agresivos
	# sin afectar la nitidez del texto 2D ni del HUD.
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.mesh_lod_threshold = 6.0 if low_spec_mode else 1.5
		if DisplayServer.get_name() != "headless":
			vp.scaling_3d_scale = 0.55 if low_spec_mode else 1.0

	if apply_window and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
		)
		if fullscreen_enabled:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var target_size: Vector2i = WINDOW_RESOLUTIONS[clampi(resolution_index, 0, WINDOW_RESOLUTIONS.size() - 1)]
			DisplayServer.window_set_size(target_size)
			var screen_rect: Rect2i = DisplayServer.screen_get_usable_rect()
			DisplayServer.window_set_position(screen_rect.position + (screen_rect.size - target_size) / 2)

	settings_changed.emit()


func get_pixel_vertical_res() -> float:
	var preset: Dictionary = PIXEL_RES_PRESETS[clampi(pixel_res_index, 0, PIXEL_RES_PRESETS.size() - 1)]
	return float(preset.get("height", 240.0))


func resume_saved_progress() -> void:
	reset_run_state()
	var target: String = highest_scene_path if (not highest_scene_path.is_empty() and ResourceLoader.exists(highest_scene_path)) else _fallback_scene_for_act(highest_act_reached)
	go_to_scene(target, _act_for_scene(target), false)


func _fallback_scene_for_act(act_num: int) -> String:
	match act_num:
		8:
			return ACT8_FINAL_ROOM_SCENE
		7:
			return ACT7_DOOM_SCENE
		6:
			return ACT6_HOSPITAL_SCENE
		5:
			return ACT5_BOSS_SCENE
		4:
			return ACT4_BACKROOMS_SCENE
		3:
			return ACT3_ROOM_SCENE
		2:
			return ACT2_HOUSE_SCENE
		_:
			return ACT1_BUS_SCENE


func _act_for_scene(scene_path: String) -> int:
	if scene_path == ACT8_FINAL_ROOM_SCENE:
		return 8
	if scene_path == ACT7_DOOM_SCENE:
		return 7
	if scene_path == ACT6_HOSPITAL_SCENE:
		return 6
	if scene_path == ACT5_BOSS_SCENE:
		return 5
	if scene_path == ACT4_BACKROOMS_SCENE or scene_path == ACT4_EYES_SCENE:
		return 4
	if scene_path == ACT3_ROOM_SCENE:
		return 3
	if scene_path == ACT2_HOUSE_SCENE or scene_path == ACT2B_CONTAINMENT_SCENE:
		return 2
	return 1


func _ensure_default_input_actions() -> void:
	# Respaldo en tiempo de ejecución por si se reutiliza en otro project.godot sin estas acciones.
	var bindings: Dictionary = {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"interact": [KEY_E, KEY_SPACE],
		"jump": [KEY_SPACE],
		"sprint": [KEY_SHIFT],
		"shove_dash": [KEY_Q],
		"cycle_target": [KEY_TAB],
		"smart_heal": [KEY_F],
		"use_bandage": [KEY_1],
		"use_splint": [KEY_2],
		"use_painkiller": [KEY_3],
		"use_gatorade": [KEY_4]
	}
	for action_name: String in bindings:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var events: Array[InputEvent] = InputMap.action_get_events(action_name)
		if events.is_empty():
			for key_code: Key in bindings[action_name]:
				var ev := InputEventKey.new()
				ev.physical_keycode = key_code
				InputMap.action_add_event(action_name, ev)
