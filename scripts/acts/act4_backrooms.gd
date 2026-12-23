extends Node3D
## Acto 4: Estilo Backrooms (Nivel 0) — pasillos amarillos húmedos, luces fluorescentes y persecución final hacia la salida roja.

enum BackroomsStage { EXPLORING, FINAL_CHASE, REACHED_EXIT, CAUGHT }

const FLASHBACK_DIR: String = "res://assets/flashbacks"
const FLASHBACK_PREFETCH_AHEAD: int = 5
const FLASHBACK_CACHE_MAX: int = 12
const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")
const FLASHBACK_INTERVAL_SEC: float = 10.0
const STALKER_CHASE_SPEED: float = 3.25
const STALKER_CATCH_DIST: float = 1.25

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var flashback_layer: CanvasLayer = $FlashbackLayer
@onready var flashback_backdrop: ColorRect = $FlashbackLayer/FlashbackBackdrop
@onready var flashback_image: TextureRect = $FlashbackLayer/FlashbackImage
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var lights_group: Node3D = $Lights
@onready var backrooms_shell: Node3D = $BackroomsShell
@onready var maze_walls: Node3D = $MazeWalls
@onready var fluorescent_panels: Node3D = $FluorescentPanels
@onready var exit_door: Node3D = $ExitDoor
@onready var light_hall: OmniLight3D = $Lights/LightHall
@onready var light_corridor: OmniLight3D = $Lights/LightCorridor
@onready var light_exit: OmniLight3D = $Lights/LightExit
@onready var panel_3: CSGBox3D = $FluorescentPanels/Panel3
@onready var panel_5: CSGBox3D = $FluorescentPanels/Panel5
@onready var exit_area: Area3D = $ExitArea
@onready var medkit_pickup: Area3D = $MedkitPickup
@onready var heal_pickup_hall: Area3D = $HealPickupHall
@onready var heal_pickup_corridor: Area3D = $HealPickupCorridor
@onready var heal_pickup_north: Area3D = $HealPickupNorth
@onready var shadow_entity: Node3D = $ShadowEntity

var _stage: BackroomsStage = BackroomsStage.EXPLORING
var _elapsed: float = 0.0
var _saw_hall_entity: bool = false
var _transitioning: bool = false
var _has_medkit: bool = false
var _in_medkit_zone: bool = false
var _heal_pickups: Array[Dictionary] = []
var _active_heal_pickup: Dictionary = {}
var _stalker_stun: float = 0.0
var _shove_cooldown: float = 0.0
var _flashback_paths: Array[String] = []
var _flashback_cache: Dictionary = {}
var _flashback_cache_order: Array[String] = []
var _flashback_pending: Array[String] = []
var _flashback_index: int = 0
var _flashback_cooldown: float = FLASHBACK_INTERVAL_SEC
var _burst_remaining: int = 0
var _burst_step_timer: float = 0.0
var _burst_min_hold: float = 0.11
var _burst_max_hold: float = 0.2
var _burst_alpha: float = 0.65
var _burst_gap: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_init_flashbacks()
	_schedule_flashback_prefetch()
	GameState.current_act = 4
	GameState.trip_intensity = 0.24 if GameState.permanent_glitch_loop else 0.14

	player.set_static_mode(false)
	player.head_bob_enabled = true
	player.move_speed = 4.6
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)
	_strip_inner_bounds()
	exit_area.body_entered.connect(_on_exit_entered)
	_setup_heal_pickups()
	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)
	GameState.settings_changed.connect(_sync_flashback_pixelation)
	if GameState.body != null:
		GameState.body.collapsed.connect(_on_body_collapsed)
	_sync_flashback_pixelation()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.start_backrooms_buzz(0.35)
		sm.start_random_haunt_voices(4.0, 9.5, -4.5, 2.2)

	shadow_entity.visible = false
	flashback_layer.visible = false
	hud.auto_glitch_text_enabled = false
	hud.clear_subtitle()
	hud.set_hands_mode("walk")
	if DisplayServer.get_name() != "headless":
		hud.fade_overlay.modulate.a = 1.0
		shadow_entity.visible = true
		await get_tree().process_frame
		if not is_inside_tree():
			return
		shadow_entity.visible = false
	await hud.fade_from_black(0.75)
	if is_inside_tree() and _stage == BackroomsStage.EXPLORING:
		_flashback_cooldown = FLASHBACK_INTERVAL_SEC


func _process(delta: float) -> void:
	_elapsed += delta
	if _shove_cooldown > 0.0:
		_shove_cooldown -= delta
	for entry: Dictionary in _heal_pickups:
		if not bool(entry["collected"]):
			var vis: Node3D = entry["visual"]
			if vis != null and vis.visible:
				vis.rotation.y += delta * 1.6
	if _stage == BackroomsStage.CAUGHT or _stage == BackroomsStage.REACHED_EXIT:
		flashback_layer.visible = false
		return

	_update_fluorescent_flicker()
	_poll_flashback_prefetch()
	_update_flashbacks(delta)

	var p_pos: Vector3 = player.global_position
	if not _saw_hall_entity and p_pos.z < 17.5:
		_trigger_hall_sighting()

	if _stage == BackroomsStage.EXPLORING and p_pos.z < -24.5:
		_start_final_chase()

	if _stage == BackroomsStage.FINAL_CHASE and shadow_entity.visible and not _transitioning:
		if _stalker_stun > 0.0:
			_stalker_stun -= delta
			shadow_entity.rotation.z = sin(_elapsed * 26.0) * 0.12
			return
		var target_xz := Vector3(p_pos.x, shadow_entity.global_position.y, p_pos.z)
		var dist: float = shadow_entity.global_position.distance_to(target_xz)
		if dist > 0.05:
			shadow_entity.look_at(target_xz, Vector3.UP)
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			var proximity: float = clampf(1.0 - (dist - 1.2) / 10.0, 0.0, 1.0)
			sm.set_demon_voice_proximity(proximity)
		if dist <= STALKER_CATCH_DIST:
			_trigger_caught()
			return
		var dir: Vector3 = (target_xz - shadow_entity.global_position).normalized()
		shadow_entity.global_position += dir * (STALKER_CHASE_SPEED * delta)
		shadow_entity.rotation.z = sin(_elapsed * 14.0) * 0.05


func _physics_process(_delta: float) -> void:
	if _stage == BackroomsStage.EXPLORING or _stage == BackroomsStage.FINAL_CHASE:
		var speed_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 4.6, 0.0, 1.0)
		var tremble: float = 0.25 if _stage == BackroomsStage.FINAL_CHASE else 0.08
		hud.set_hands_motion(speed_norm, 0.0, tremble)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if _stage == BackroomsStage.CAUGHT:
			_retry_backrooms()
		elif not _active_heal_pickup.is_empty():
			_collect_heal_pickup(_active_heal_pickup)
	elif _stage == BackroomsStage.EXPLORING or _stage == BackroomsStage.FINAL_CHASE:
		if event.is_action_pressed("shove_dash"):
			_shove_or_dash()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_shove_or_dash()


func _on_contextual_action() -> void:
	if _stage == BackroomsStage.CAUGHT:
		_retry_backrooms()
	elif not _active_heal_pickup.is_empty():
		_collect_heal_pickup(_active_heal_pickup)


func _on_player_stepped() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _update_fluorescent_flicker() -> void:
	var pulse: float = 1.0
	if _rng.randf() < 0.08:
		pulse = _rng.randf_range(0.18, 0.72)
	light_hall.light_energy = 1.35 * pulse
	light_corridor.light_energy = 1.15 * (0.35 if _rng.randf() < 0.06 else 1.0)
	light_exit.light_energy = 1.4 + 0.55 * sin(_elapsed * 6.5)
	panel_3.visible = pulse > 0.3
	panel_5.visible = light_corridor.light_energy > 0.5


func _trigger_hall_sighting() -> void:
	_saw_hall_entity = true
	shadow_entity.global_position = Vector3(2.0, 0.0, -4.0)
	shadow_entity.visible = true
	_flashback_cooldown = FLASHBACK_INTERVAL_SEC
	_queue_flashback_burst(4, 0.42, 0.7, 0.75)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_demon_burst(DEMON_VOICE_STREAM, -5.0)

	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree() or _stage != BackroomsStage.EXPLORING:
		return
	shadow_entity.visible = false


func _start_final_chase() -> void:
	if _stage != BackroomsStage.EXPLORING:
		return
	_stage = BackroomsStage.FINAL_CHASE
	GameState.trip_intensity = 0.36
	shadow_entity.global_position = Vector3(-12.0, 0.0, -19.0)
	shadow_entity.visible = true
	_flashback_cooldown = FLASHBACK_INTERVAL_SEC
	_queue_flashback_burst(3, 0.3, 0.5, 0.8)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_horror_drone(0.55)
		sm.start_demon_voice_loop(DEMON_VOICE_STREAM, -3.5)


func _on_exit_entered(body: Node3D) -> void:
	if body != player or _transitioning:
		return
	if _stage != BackroomsStage.EXPLORING and _stage != BackroomsStage.FINAL_CHASE:
		return
	_stage = BackroomsStage.REACHED_EXIT
	_transitioning = true
	_burst_remaining = 0
	flashback_layer.visible = false

	player.set_static_mode(true, false)
	hud.set_hands_mode("none")

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()
		sm.stop_random_haunt_voices()
		sm.play_glass_shatter()

	await hud.fade_to_black(0.45)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT4_EYES_SCENE, 4)


func _trigger_caught() -> void:
	if _transitioning:
		return
	_stage = BackroomsStage.CAUGHT
	_transitioning = true
	_burst_remaining = 0
	flashback_layer.visible = false
	player.set_static_mode(true, false)
	hud.set_hands_mode("none")
	GameState.trip_intensity = 0.92

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()
		sm.play_demon_burst(DEMON_VOICE_STREAM, 2.5)

	await hud.fade_to_black(0.45)
	if not is_inside_tree():
		return
	if sm != null:
		sm.stop_loops()
	GameState.trip_intensity = 0.0
	backrooms_shell.visible = false
	maze_walls.visible = false
	fluorescent_panels.visible = false
	exit_door.visible = false
	for entry: Dictionary in _heal_pickups:
		var area: Area3D = entry["area"]
		if area != null:
			area.visible = false
			area.set_deferred("monitoring", false)
	_active_heal_pickup = {}
	shadow_entity.visible = false
	lights_group.visible = false
	if world_env.environment != null:
		world_env.environment.background_color = Color.BLACK
		world_env.environment.ambient_light_energy = 0.0
		world_env.environment.fog_enabled = false
	hud.fade_overlay.modulate.a = 0.0
	_transitioning = false
	hud.show_action_prompt("[E] REINTENTAR BACKROOMS", true)


func _strip_inner_bounds() -> void:
	# Elimina los colliders invisibles perimetrales del GLB que bloqueaban pasillos abiertos hacia la izquierda.
	for env_tile: Node in backrooms_shell.get_children():
		for bound_name: String in ["BoundEast", "BoundNorth", "BoundSouth", "BoundWest"]:
			var bound_body := env_tile.get_node_or_null(bound_name)
			if bound_body != null:
				if bound_body is CollisionObject3D:
					(bound_body as CollisionObject3D).collision_layer = 0
					(bound_body as CollisionObject3D).collision_mask = 0
				bound_body.queue_free()


func _retry_backrooms() -> void:
	if GameState.body != null:
		GameState.body.recover_for_retry()
	GameState.go_to_scene(GameState.ACT4_BACKROOMS_SCENE, 4)


func _setup_heal_pickups() -> void:
	_heal_pickups = [
		{"area": medkit_pickup, "visual": medkit_pickup.get_node_or_null("Visual"), "bandages": 1, "splints": 0, "painkillers": 1, "prompt": "[E] RECOGER BOTIQUÍN", "collected": false},
		{"area": heal_pickup_hall, "visual": heal_pickup_hall.get_node_or_null("Visual"), "bandages": 2, "splints": 0, "painkillers": 0, "prompt": "[E] RECOGER VENDAS", "collected": false},
		{"area": heal_pickup_corridor, "visual": heal_pickup_corridor.get_node_or_null("Visual"), "bandages": 1, "splints": 1, "painkillers": 1, "prompt": "[E] RECOGER BOTIQUÍN", "collected": false},
		{"area": heal_pickup_north, "visual": heal_pickup_north.get_node_or_null("Visual"), "bandages": 1, "splints": 0, "painkillers": 1, "prompt": "[E] RECOGER CURA", "collected": false}
	]
	for idx: int in _heal_pickups.size():
		var area: Area3D = _heal_pickups[idx]["area"]
		if area != null:
			area.body_entered.connect(_on_heal_pickup_entered.bind(idx))
			area.body_exited.connect(_on_heal_pickup_exited.bind(idx))


func _collect_medkit() -> void:
	if not _heal_pickups.is_empty():
		_collect_heal_pickup(_heal_pickups[0])


func _collect_heal_pickup(entry: Dictionary) -> void:
	if entry.is_empty() or bool(entry["collected"]):
		return
	entry["collected"] = true
	var area: Area3D = entry["area"]
	if area == medkit_pickup:
		_has_medkit = true
	if area != null:
		area.visible = false
		area.set_deferred("monitoring", false)
	if _active_heal_pickup == entry:
		_active_heal_pickup = {}
		_in_medkit_zone = false
		hud.hide_action_prompt()
	if GameState.body != null:
		GameState.body.add_supplies(int(entry["bandages"]), int(entry["splints"]), int(entry["painkillers"]))
		GameState.body.blood = minf(100.0, GameState.body.blood + 8.0)
		GameState.body.stamina = minf(100.0, GameState.body.stamina + 18.0)
		GameState.body.pain = maxf(0.0, GameState.body.pain - 8.0)
		GameState.body.vitals_changed.emit()
		hud._anatomy_reveal_timer = 1.6
		hud._refresh_anatomy_ui()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_heal()


func _on_heal_pickup_entered(body: Node3D, idx: int) -> void:
	if body != player or idx < 0 or idx >= _heal_pickups.size():
		return
	var entry: Dictionary = _heal_pickups[idx]
	if bool(entry["collected"]):
		return
	_active_heal_pickup = entry
	_in_medkit_zone = (entry["area"] == medkit_pickup)
	hud.show_action_prompt(str(entry["prompt"]), true)


func _on_heal_pickup_exited(body: Node3D, idx: int) -> void:
	if body != player or idx < 0 or idx >= _heal_pickups.size():
		return
	if _active_heal_pickup == _heal_pickups[idx]:
		_active_heal_pickup = {}
		_in_medkit_zone = false
		if _stage != BackroomsStage.CAUGHT:
			hud.hide_action_prompt()


func _shove_or_dash() -> void:
	if _shove_cooldown > 0.0:
		return
	if _stage == BackroomsStage.FINAL_CHASE and shadow_entity.visible:
		var dist: float = shadow_entity.global_position.distance_to(player.global_position)
		if dist <= 3.1:
			if GameState.body == null or GameState.body.spend_stamina(20.0):
				_shove_cooldown = 1.2
				_stalker_stun = 1.15
				var push: Vector3 = shadow_entity.global_position - player.global_position
				push.y = 0.0
				if push.length_squared() > 0.01:
					shadow_entity.global_position += push.normalized() * 1.4
				hud.trigger_punch(true)
				var sm: Node = get_node_or_null("/root/SoundManager")
				if sm != null:
					sm.play_hurt()
				return
	if player.perform_dash():
		_shove_cooldown = 0.7


func _on_body_collapsed(_cause: String) -> void:
	_trigger_caught()


func _exit_tree() -> void:
	if GameState.settings_changed.is_connected(_sync_flashback_pixelation):
		GameState.settings_changed.disconnect(_sync_flashback_pixelation)
	if GameState.body != null and GameState.body.collapsed.is_connected(_on_body_collapsed):
		GameState.body.collapsed.disconnect(_on_body_collapsed)
	if flashback_image != null:
		flashback_image.texture = null
	_flashback_cache.clear()
	_flashback_cache_order.clear()
	_flashback_pending.clear()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()


func _sync_flashback_pixelation() -> void:
	if flashback_image == null:
		return
	var mat := flashback_image.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("enabled", GameState.pixel_enabled)
		mat.set_shader_parameter("target_vertical_res", clampf(GameState.get_pixel_vertical_res() * 0.85, 120.0, 480.0))


func _return_to_menu() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_menu()


func _init_flashbacks() -> void:
	var seen: Dictionary = {}
	var candidates: PackedStringArray = ResourceLoader.list_directory(FLASHBACK_DIR)
	if candidates.is_empty():
		var dir := DirAccess.open(FLASHBACK_DIR)
		if dir != null:
			candidates = dir.get_files()
	for fname: String in candidates:
		var clean_name: String = fname.trim_suffix(".remap").trim_suffix(".import")
		var ext: String = clean_name.get_extension().to_lower()
		if ext in ["png", "jpg", "jpeg", "webp"]:
			seen[FLASHBACK_DIR.path_join(clean_name)] = true
	for path_key: Variant in seen.keys():
		_flashback_paths.append(str(path_key))
	_shuffle_flashbacks()


func _shuffle_flashbacks() -> void:
	for i: int in range(_flashback_paths.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: String = _flashback_paths[i]
		_flashback_paths[i] = _flashback_paths[j]
		_flashback_paths[j] = tmp
	_flashback_index = 0


func _pop_next_flashback_texture() -> Texture2D:
	if _flashback_paths.is_empty():
		return null
	_poll_flashback_prefetch()
	var path: String = _flashback_paths[_flashback_index]
	_flashback_index += 1
	if _flashback_index >= _flashback_paths.size():
		_shuffle_flashbacks()

	var tex: Texture2D = _flashback_cache.get(path, null) as Texture2D
	if tex == null:
		if _flashback_pending.has(path):
			var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				tex = ResourceLoader.load_threaded_get(path) as Texture2D
				_flashback_pending.erase(path)
		if tex == null:
			# Fallback seguro (en especial en tests headless antes de que termine el hilo).
			tex = load(path) as Texture2D
		if tex != null:
			_store_flashback_in_cache(path, tex)

	_schedule_flashback_prefetch()
	return tex


func _store_flashback_in_cache(path: String, tex: Texture2D) -> void:
	if not _flashback_cache.has(path):
		_flashback_cache_order.append(path)
	_flashback_cache[path] = tex
	var max_cached: int = FLASHBACK_CACHE_MAX if GameState.low_spec_mode else 24
	while _flashback_cache_order.size() > max_cached:
		var evict_path: String = _flashback_cache_order.pop_front()
		if flashback_image != null and flashback_image.texture == _flashback_cache.get(evict_path, null):
			_flashback_cache_order.append(evict_path)
			break
		_flashback_cache.erase(evict_path)


func _schedule_flashback_prefetch() -> void:
	if _flashback_paths.is_empty():
		return
	var total: int = _flashback_paths.size()
	var ahead: int = mini(FLASHBACK_PREFETCH_AHEAD, total)
	for offset: int in ahead:
		var idx: int = (_flashback_index + offset) % total
		var path: String = _flashback_paths[idx]
		if _flashback_cache.has(path) or _flashback_pending.has(path):
			continue
		if ResourceLoader.load_threaded_request(path, "Texture2D", false) == OK:
			_flashback_pending.append(path)


func _poll_flashback_prefetch() -> void:
	if _flashback_pending.is_empty():
		return
	var still_pending: Array[String] = []
	for path: String in _flashback_pending:
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var tex: Texture2D = ResourceLoader.load_threaded_get(path) as Texture2D
			if tex != null:
				_store_flashback_in_cache(path, tex)
		elif status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			still_pending.append(path)
	_flashback_pending = still_pending


func _queue_flashback_burst(count: int, min_hold: float, max_hold: float, alpha: float) -> void:
	if _flashback_paths.is_empty():
		return
	_burst_remaining = maxi(_burst_remaining, count)
	_burst_min_hold = min_hold
	_burst_max_hold = max_hold
	_burst_alpha = clampf(alpha, 0.25, 0.92)
	_burst_gap = false
	_burst_step_timer = 0.0


func _update_flashbacks(delta: float) -> void:
	if _flashback_paths.is_empty():
		return

	if _burst_remaining > 0:
		_burst_step_timer -= delta
		if _burst_step_timer <= 0.0:
			if _burst_gap:
				flashback_layer.visible = false
				_burst_gap = false
				_burst_step_timer = _rng.randf_range(0.03, 0.07)
			else:
				var tex: Texture2D = _pop_next_flashback_texture()
				if tex != null:
					flashback_image.texture = tex
					flashback_image.pivot_offset = flashback_image.size * 0.5
					flashback_image.rotation = _rng.randf_range(-0.045, 0.045)
					var zoom: float = _rng.randf_range(1.0, 1.12)
					flashback_image.scale = Vector2(zoom, zoom)
					flashback_image.modulate = Color(1.0, 1.0, 1.0, _rng.randf_range(_burst_alpha - 0.1, _burst_alpha + 0.08))
					flashback_backdrop.color = Color(0.06, 0.0, 0.01, 0.58) if _stage == BackroomsStage.FINAL_CHASE else Color(0.0, 0.0, 0.0, 0.5)
					flashback_layer.visible = true
					var sm: Node = get_node_or_null("/root/SoundManager")
					if sm != null and _rng.randf() < 0.65:
						sm.play_beep(_rng.randf_range(120.0, 190.0), _rng.randf_range(75.0, 110.0))
				_burst_remaining -= 1
				_burst_gap = true
				_burst_step_timer = _rng.randf_range(_burst_min_hold, _burst_max_hold)
		return

	if flashback_layer.visible:
		_burst_step_timer -= delta
		if _burst_step_timer <= 0.0:
			flashback_layer.visible = false
		return

	_flashback_cooldown -= delta
	if _flashback_cooldown <= 0.0:
		_flashback_cooldown = FLASHBACK_INTERVAL_SEC
		if _stage == BackroomsStage.FINAL_CHASE:
			_queue_flashback_burst(_rng.randi_range(2, 3), 0.3, 0.5, 0.8)
		else:
			_queue_flashback_burst(_rng.randi_range(2, 3), 0.55, 0.95, 0.72)
