extends Node3D
## Prólogo / Acto 1 (Día 2): Centro comercial -> Arcade -> Laser Tag (antes del LSD) -> Parque (LSD + comprar más) -> Gran Vía.

enum Day2Stage {
	MALL_EXPLORE,
	ARCADE_PLAYING,
	LASER_TAG,
	PARK_FIRST_LSD,
	PARK_BUY_MORE_LSD,
	PARK_TO_BUS,
	DONE
}

const REQUIRED_ARCADE_SCORE: int = 3
const REQUIRED_LASER_TAGS: int = 3

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var arcade_area: Area3D = $ZoneMall/ArcadeArea
@onready var mall_angela: Node3D = $ZoneMall/MallFriends/AngelaMall
@onready var mall_aioria: Node3D = $ZoneMall/MallFriends/AioriaMall
@onready var mall_justin: Node3D = $ZoneMall/MallFriends/JustinMall
@onready var laser_targets_node: Node3D = $ZoneLaserTag/Targets
@onready var park_lsd_area: Area3D = $ZonePark/ParkLsdArea
@onready var park_angela: Node3D = $ZonePark/ParkFriends/AngelaPark
@onready var park_aioria: Node3D = $ZonePark/ParkFriends/AioriaPark
@onready var park_justin: Node3D = $ZonePark/ParkFriends/JustinPark
@onready var buy_lsd_area: Area3D = $ZonePark/BuyLsdArea
@onready var bus_area: Area3D = $ZonePark/GranViaBusArea

var _stage: Day2Stage = Day2Stage.MALL_EXPLORE
var _elapsed: float = 0.0
var _near_tag: String = ""
var _arcade_score: int = 0
var _laser_score: int = 0
var _laser_cd: float = 0.0
var _beam_mesh: CSGBox3D
var _beam_timer: float = 0.0
var _targets_meta: Array[Dictionary] = []
var _transitioning: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameState.current_act = 1
	GameState.trip_intensity = 0.0

	player.set_static_mode(false)
	player.jump_enabled = false
	player.head_bob_enabled = true
	player.move_speed = 4.0
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)

	_connect_zone(arcade_area, "arcade")
	_connect_zone(park_lsd_area, "park_lsd")
	_connect_zone(buy_lsd_area, "buy_lsd")
	_connect_zone(bus_area, "bus_stop")

	buy_lsd_area.visible = false
	bus_area.visible = false

	_init_laser_targets()
	_build_laser_beam()
	_play_idle(mall_angela, "Excited_Idle")
	_play_idle(mall_aioria, "Idle")
	_play_idle(mall_justin, "Idle")
	_play_idle(park_angela, "Excited_Idle")
	_play_idle(park_aioria, "Idle")
	_play_idle(park_justin, "Idle")

	hud.menu_requested.connect(func() -> void: GameState.go_to_menu())
	hud.action_pressed.connect(_on_contextual_action)
	hud.set_anatomy_visible(false)
	hud.set_boss_hud(false)
	hud.set_hands_mode("walk")
	hud.auto_glitch_text_enabled = false

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()

	hud.set_subtitle("Angela", "\"Llegamos al centro comercial con Aioria Mujer y Justin. ¡Vamos a jugar primero en el arcade!\"")
	await hud.fade_from_black(0.6)


func _init_laser_targets() -> void:
	var anchors: Array[Vector3] = [
		Vector3(-5.5, 0.0, -4.5),
		Vector3(5.5, 0.0, -6.5),
		Vector3(-1.8, 0.0, -7.8),
		Vector3(2.4, 0.0, -2.5)
	]
	var children: Array[Node] = laser_targets_node.get_children()
	for i: int in children.size():
		var t_node := children[i] as Node3D
		if t_node == null:
			continue
		var origin: Vector3 = anchors[i] if i < anchors.size() else t_node.position
		_targets_meta.append({
			"node": t_node,
			"base": origin,
			"phase": _rng.randf_range(0.0, TAU),
			"tagged_cd": 0.0
		})


func _build_laser_beam() -> void:
	_beam_mesh = CSGBox3D.new()
	_beam_mesh.name = "LaserBeamFX"
	_beam_mesh.size = Vector3(0.05, 0.05, 1.0)
	_beam_mesh.visible = false
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 1.0, 0.45)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 1.0, 0.45)
	mat.emission_energy_multiplier = 2.8
	_beam_mesh.material = mat
	add_child(_beam_mesh)


func _process(delta: float) -> void:
	_elapsed += delta
	if _laser_cd > 0.0:
		_laser_cd = maxf(0.0, _laser_cd - delta)
	if _beam_timer > 0.0:
		_beam_timer -= delta
		if _beam_timer <= 0.0:
			_beam_mesh.visible = false

	if _stage == Day2Stage.LASER_TAG:
		for entry: Dictionary in _targets_meta:
			var t_node: Node3D = entry["node"]
			var base: Vector3 = entry["base"]
			var ph: float = float(entry["phase"])
			t_node.position = base + Vector3(sin(_elapsed * 1.45 + ph) * 2.4, 0.0, cos(_elapsed * 1.1 + ph) * 1.6)
			t_node.rotation.y = sin(_elapsed * 0.9 + ph) * 0.9
			if float(entry["tagged_cd"]) > 0.0:
				entry["tagged_cd"] = maxf(0.0, float(entry["tagged_cd"]) - delta)

	if _stage == Day2Stage.PARK_FIRST_LSD and park_lsd_area.visible:
		$ZonePark/ParkLsdArea/LsdBeacon.position.y = 0.1 + sin(_elapsed * 3.0) * 0.08
	if buy_lsd_area.visible:
		$ZonePark/BuyLsdArea/StashOrb.position.y = 0.1 + sin(_elapsed * 2.4) * 0.08


func _physics_process(_delta: float) -> void:
	if _transitioning:
		return
	var walk_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 4.2, 0.0, 1.0)
	hud.set_hands_motion(walk_norm, 0.0, 0.02 if _stage >= Day2Stage.PARK_BUY_MORE_LSD else 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if _stage == Day2Stage.LASER_TAG:
		if event.is_action_pressed("interact"):
			_fire_laser_tag()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					player.set_mouse_captured(true)
					get_viewport().set_input_as_handled()
				else:
					_fire_laser_tag()
		return

	if event.is_action_pressed("interact"):
		_on_contextual_action()
	elif _stage == Day2Stage.ARCADE_PLAYING and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_on_contextual_action()


func _connect_zone(area: Area3D, tag: String) -> void:
	area.body_entered.connect(func(b: Node3D) -> void:
		if b == player:
			_near_tag = tag
			_refresh_prompt()
	)
	area.body_exited.connect(func(b: Node3D) -> void:
		if b == player and _near_tag == tag:
			_near_tag = ""
			_refresh_prompt()
	)


func _refresh_prompt() -> void:
	if _transitioning:
		hud.hide_action_prompt()
		return
	if _stage == Day2Stage.MALL_EXPLORE and _near_tag == "arcade":
		hud.show_action_prompt("[E] JUGAR EN EL ARCADE", true)
	elif _stage == Day2Stage.ARCADE_PLAYING:
		hud.show_action_prompt("[E / CLIC] PULSAR BOTÓN ARCADE (%d/%d)" % [_arcade_score, REQUIRED_ARCADE_SCORE], true)
	elif _stage == Day2Stage.LASER_TAG:
		hud.show_action_prompt("[CLIC / E] MARCAR JUGADORES (%d/%d)" % [_laser_score, REQUIRED_LASER_TAGS], true)
	elif _stage == Day2Stage.PARK_FIRST_LSD:
		if _near_tag == "park_lsd":
			hud.show_action_prompt("[E] METERSE LSD EN EL PARQUE", true)
		else:
			hud.show_action_prompt("ACÉRCATE A TUS AMIGOS EN EL PARQUE [E]", false)
	elif _stage == Day2Stage.PARK_BUY_MORE_LSD:
		if _near_tag == "buy_lsd":
			hud.show_action_prompt("[E] COMPRAR MÁS LSD", true)
		else:
			hud.show_action_prompt("BAJA LAS ESCALERAS AL BOSQUE → COMPRAR MÁS LSD", false)
	elif _stage == Day2Stage.PARK_TO_BUS:
		if _near_tag == "bus_stop":
			hud.show_action_prompt("[E] IR POR GRAN VÍA A CASA DE AIORIA", true)
		else:
			hud.show_action_prompt("SIGUE EL SENDERO HACIA GRAN VÍA", false)
	else:
		hud.hide_action_prompt()


func _on_contextual_action() -> void:
	if _transitioning:
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if _stage == Day2Stage.MALL_EXPLORE and _near_tag == "arcade":
		_stage = Day2Stage.ARCADE_PLAYING
		_arcade_score = 0
		player.set_static_mode(true, true)
		hud.set_subtitle("Justin", "\"¡Dale! Completa la partida del arcade antes del laser tag.\"")
		_refresh_prompt()
	elif _stage == Day2Stage.ARCADE_PLAYING:
		_arcade_score += 1
		if sm != null:
			sm.play_beep(460.0 + float(_arcade_score) * 110.0, 680.0 + float(_arcade_score) * 130.0)
		if _arcade_score >= REQUIRED_ARCADE_SCORE:
			_finish_arcade_to_lasertag()
		else:
			_refresh_prompt()
	elif _stage == Day2Stage.LASER_TAG:
		_fire_laser_tag()
	elif _stage == Day2Stage.PARK_FIRST_LSD and _near_tag == "park_lsd":
		_take_park_lsd()
	elif _stage == Day2Stage.PARK_BUY_MORE_LSD and _near_tag == "buy_lsd":
		_buy_more_lsd()
	elif _stage == Day2Stage.PARK_TO_BUS and _near_tag == "bus_stop":
		_board_bus_to_gran_via()


func _finish_arcade_to_lasertag() -> void:
	_transitioning = true
	hud.hide_action_prompt()
	hud.set_subtitle("Aioria Mujer", "\"¡Bien jugado! Ahora entremos al Laser Tag con los demás.\"")
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	await hud.fade_to_black(0.6)
	if not is_inside_tree():
		return
	_stage = Day2Stage.LASER_TAG
	_laser_score = 0
	player.global_position = Vector3(-120.0, 0.1, 8.8)
	player.rotation.y = 0.0
	player.set_static_mode(false)
	player.move_speed = 4.3
	player.set_mouse_captured(true)
	await hud.fade_from_black(0.55)
	_transitioning = false
	hud.set_subtitle("Justin", "\"¡Laser Tag antes de ir al parque! Apunta y dispara [Clic / E] a los demás.\"")
	_refresh_prompt()


func _fire_laser_tag() -> void:
	if _laser_cd > 0.0 or _stage != Day2Stage.LASER_TAG:
		return
	_laser_cd = 0.35
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(980.0, 320.0)

	var cam: Camera3D = player.camera
	var origin: Vector3 = cam.global_position
	var fwd: Vector3 = (-cam.global_transform.basis.z).normalized()
	var best_entry: Dictionary = {}
	var best_dot: float = 0.92
	var hit_point: Vector3 = origin + fwd * 18.0

	for entry: Dictionary in _targets_meta:
		if float(entry["tagged_cd"]) > 0.0:
			continue
		var t_node: Node3D = entry["node"]
		var center: Vector3 = t_node.global_position + Vector3(0.0, 1.05, 0.0)
		var to_t: Vector3 = center - origin
		var d: float = to_t.length()
		if d > 22.0 or d < 0.5:
			continue
		var dot_val: float = fwd.dot(to_t / d)
		if dot_val >= best_dot:
			best_dot = dot_val
			best_entry = entry
			hit_point = center

	var beam_start: Vector3 = origin + (-cam.global_transform.basis.y) * 0.18 + cam.global_transform.basis.x * 0.16
	var span: float = beam_start.distance_to(hit_point)
	_beam_mesh.size = Vector3(0.045, 0.045, maxf(span, 0.2))
	_beam_mesh.global_position = (beam_start + hit_point) * 0.5
	_beam_mesh.look_at(hit_point, Vector3.UP)
	_beam_mesh.visible = true
	_beam_timer = 0.11

	if not best_entry.is_empty():
		best_entry["tagged_cd"] = 1.4
		_laser_score += 1
		if sm != null:
			sm.play_beep(660.0, 1120.0)
		if _laser_score >= REQUIRED_LASER_TAGS:
			_finish_lasertag_to_park()
		else:
			_refresh_prompt()


func _finish_lasertag_to_park() -> void:
	_transitioning = true
	hud.hide_action_prompt()
	hud.set_subtitle("Angela", "\"¡Ganamos el Laser Tag! Vamos afuera al parque un rato.\"")
	await get_tree().create_timer(1.8).timeout
	if not is_inside_tree():
		return
	await hud.fade_to_black(0.65)
	if not is_inside_tree():
		return
	_stage = Day2Stage.PARK_FIRST_LSD
	player.set_static_mode(false)
	player.global_position = Vector3(120.0 - 11.5, 0.25, -0.2)
	player.rotation.y = -PI * 0.5
	player.move_speed = 3.8
	player.set_mouse_captured(true)
	await hud.fade_from_black(0.6)
	_transitioning = false
	hud.set_subtitle("Angela", "\"Aquí en el parque podemos meternos el primer cuadro de LSD... ven.\"")
	_refresh_prompt()


func _take_park_lsd() -> void:
	_stage = Day2Stage.PARK_BUY_MORE_LSD
	park_lsd_area.set_deferred("monitoring", false)
	$ZonePark/ParkLsdArea/LsdBeacon.visible = false
	hud.show_lsd_dose_popup(1)
	GameState.trip_intensity = 0.0
	buy_lsd_area.visible = true
	buy_lsd_area.set_deferred("monitoring", true)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(440.0, 520.0)
	hud.set_subtitle("Patrick", "\"Ya nos metimos el primer LSD... pero no siento nada. Bajemos al bosque por allá para comprar más.\"")
	_refresh_prompt()


func _buy_more_lsd() -> void:
	_stage = Day2Stage.PARK_TO_BUS
	buy_lsd_area.visible = false
	buy_lsd_area.set_deferred("monitoring", false)
	GameState.trip_intensity = 0.0
	bus_area.visible = true
	bus_area.set_deferred("monitoring", true)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(480.0, 620.0)
	hud.set_subtitle("Aioria Mujer", "\"Ya tenemos más cuadros. Salgamos hacia Gran Vía rumbo a mi casa.\"")
	_refresh_prompt()


func _board_bus_to_gran_via() -> void:
	if _transitioning:
		return
	_transitioning = true
	_stage = Day2Stage.DONE
	hud.hide_action_prompt()
	hud.set_hands_mode("none")
	player.set_static_mode(true, false)
	hud.set_subtitle("Patrick", "\"Caminamos por Gran Vía hacia casa de Aioria Mujer... me empiezo a sentir muy mal.\"")
	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree():
		return
	await hud.fade_to_black(0.65)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT2_HOUSE_SCENE, 2)


func _on_player_stepped() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _play_idle(root_node: Node, preferred: String) -> void:
	var ap := root_node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or ap.get_animation_list().is_empty():
		return
	var anim_name: String = preferred if ap.has_animation(preferred) else str(ap.get_animation_list()[0])
	var anim := ap.get_animation(anim_name)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play(anim_name)
