extends Node3D
## Acto 1 (Parte 2): Calles nocturnas estilo Silent Hill, Gatorade rojo y equilibrio extremo de 3 pizzas con logro oculto.

const PIZZA_START_Z: float = -30.0
const PIZZA_END_Z: float = -62.0
const PIZZA_SPEED: float = 4.9
const PIZZA_END_SPEED: float = 3.65
const NORMAL_SPEED: float = 6.5
const SAFE_BALANCE_LIMIT: float = 0.35
const DROP_BALANCE_LIMIT: float = 0.48

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var gatorade_pickup: Area3D = $GatoradePickup
@onready var gatorade_visual: Node3D = $GatoradePickup/Visual
@onready var pizzas_pickup: Area3D = $PizzasPickup
@onready var medkit_pickup: Area3D = $MedkitPickup
@onready var exit_area: Area3D = $ExitArea
@onready var bus_return_area: Area3D = $BusReturnArea
@onready var fallen_pizza: Sprite3D = $FallenPizza
@onready var good_ending_layer: CanvasLayer = $GoodEndingLayer
@onready var good_stats_label: Label = $GoodEndingLayer/Center/Panel/VBox/StatsLabel
@onready var good_replay_button: Button = $GoodEndingLayer/Center/Panel/VBox/Buttons/ReplayButton
@onready var good_menu_button: Button = $GoodEndingLayer/Center/Panel/VBox/Buttons/MenuButton

var _in_gatorade_zone: bool = false
var _in_pizza_zone: bool = false
var _in_medkit_zone: bool = false
var _in_bus_return_zone: bool = false
var _has_gatorade: bool = false
var _has_pizzas: bool = false
var _has_medkit: bool = false
var _pizza_dropped: bool = false
var _balance: float = 0.0
var _balance_vel: float = 0.0
var _gust_dir: float = 1.0
var _gust_timer: float = 0.85
var _stumble_timer: float = 1.4
var _warn_stage: int = 0
var _transitioning: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameState.current_act = 1

	player.set_static_mode(false)
	player.head_bob_enabled = true
	player.move_speed = NORMAL_SPEED
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)

	gatorade_pickup.body_entered.connect(_on_gatorade_entered)
	gatorade_pickup.body_exited.connect(_on_gatorade_exited)
	pizzas_pickup.body_entered.connect(_on_pizzas_entered)
	pizzas_pickup.body_exited.connect(_on_pizzas_exited)
	medkit_pickup.body_entered.connect(_on_medkit_entered)
	medkit_pickup.body_exited.connect(_on_medkit_exited)
	bus_return_area.body_entered.connect(_on_bus_return_entered)
	bus_return_area.body_exited.connect(_on_bus_return_exited)
	exit_area.body_entered.connect(_on_exit_entered)
	good_replay_button.pressed.connect(_on_good_replay_pressed)
	good_menu_button.pressed.connect(func() -> void: GameState.go_to_menu())

	hud.menu_requested.connect(func() -> void: GameState.go_to_menu())
	hud.action_pressed.connect(_handle_contextual_interact)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_street_ambient()

	hud.set_hands_mode("walk")
	hud.set_objective(
		"ACTO 1 (Calles): Camina, recoge el Gatorade y las 3 pizzas.",
		"WASD / Flechas: Caminar | Ratón: Mirar | A / D: Equilibrar pizzas | Esc: Liberar ratón"
	)
	hud.set_subtitle("Patrick", "\"Diablos, no tengo dinero ni para el metro... o me voy al hostal en el bus o camino.\"")
	await hud.fade_from_black(0.35)


func _process(delta: float) -> void:
	if not _has_gatorade and gatorade_visual.visible:
		gatorade_visual.rotation.y += delta * 2.0
	if not _has_medkit and medkit_pickup.visible:
		$MedkitPickup/Visual.rotation.y += delta * 1.8


func get_pizza_progress() -> float:
	return clampf((PIZZA_START_Z - player.global_position.z) / maxf(PIZZA_START_Z - PIZZA_END_Z, 1.0), 0.0, 1.0)


func get_balance_difficulty() -> float:
	# Curva exponencial rápida: el desequilibrio aprieta pronto y se vuelve brutal en la segunda mitad.
	var prog: float = get_pizza_progress()
	return pow(prog, 1.35)


func _physics_process(delta: float) -> void:
	if _transitioning:
		return

	var walk_speed_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / NORMAL_SPEED, 0.0, 1.0)
	if not _has_pizzas or _pizza_dropped:
		player.head.rotation.z = lerpf(player.head.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		hud.set_hands_motion(walk_speed_norm, 0.0, 0.0)
		return

	var prog: float = get_pizza_progress()
	var diff: float = get_balance_difficulty()

	# A medida que la torre de 3 cajas se descontrola, caminar se vuelve más pesado.
	player.move_speed = lerpf(PIZZA_SPEED, PIZZA_END_SPEED, diff)

	var walk_input: float = absf(Input.get_axis("move_forward", "move_back"))
	var sprint_mult: float = 2.0 if player.is_sprinting() else 1.0
	var motion_factor: float = 1.0 if walk_input > 0.1 else (0.55 if prog > 0.35 else 0.25)

	# Ráfagas cambiantes de viento / inclinación que se vuelven violentas en el tramo final.
	_gust_timer -= delta
	if _gust_timer <= 0.0:
		var flip_chance: float = lerpf(0.62, 0.94, diff)
		if _rng.randf() < flip_chance:
			_gust_dir = -_gust_dir
		else:
			_gust_dir = -1.0 if _rng.randf() < 0.5 else 1.0
		_gust_timer = lerpf(0.95, 0.20, diff) * _rng.randf_range(0.75, 1.2)

	var gust_accel: float = lerpf(1.75, 7.2, diff) * sprint_mult * motion_factor
	# Gravedad de péndulo invertido: al salirte de la zona verde, la pila tira violentamente hacia el borde rojo.
	var out_of_green_boost: float = 1.65 if absf(_balance) > SAFE_BALANCE_LIMIT else 1.0
	var pendulum_accel: float = _balance * lerpf(2.2, 7.0, diff) * out_of_green_boost * sprint_mult
	var noise_accel: float = _rng.randf_range(-1.0, 1.0) * lerpf(1.1, 6.0, diff) * motion_factor

	_balance_vel += (_gust_dir * gust_accel + pendulum_accel + noise_accel) * delta

	# Tropiezos / ráfagas súbitas desde temprano (margen mínimo fuera del rectángulo verde, pero salvable con reflejos perfectos).
	if (walk_input > 0.1 or prog > 0.45) and prog > 0.18:
		_stumble_timer -= delta
		if _stumble_timer <= 0.0:
			var kick_dir: float = -signf(_balance) if (absf(_balance) > 0.14 and _rng.randf() < 0.45) else (-1.0 if _rng.randf() < 0.5 else 1.0)
			if is_zero_approx(kick_dir):
				kick_dir = 1.0
			var kick_strength: float = lerpf(0.65, 2.05, diff) * sprint_mult
			_balance_vel += kick_dir * kick_strength
			_stumble_timer = lerpf(1.15, 0.28, diff) * _rng.randf_range(0.8, 1.18)
			var sm_kick: Node = get_node_or_null("/root/SoundManager")
			if sm_kick != null and prog > 0.45:
				sm_kick.play_step()

	# Control del jugador (A / D): permite sobrevivir el logro oculto solo si mantienes la aguja dentro del rectángulo verde.
	var steer: float = Input.get_axis("move_left", "move_right")
	var steer_accel: float = 10.6
	_balance_vel += steer * steer_accel * delta

	# Amortiguación ligera para que el control responda rápido, pero castigue sobrecorregir fuera de la zona verde.
	_balance_vel = clampf(_balance_vel * exp(-2.7 * delta), -3.6, 3.6)
	_balance = clampf(_balance + _balance_vel * delta, -1.0, 1.0)

	_update_difficulty_warnings(prog)

	# Retroalimentación visual: aguja, sacudida del medidor, inclinación de cámara y manos temblando.
	var balance_ratio: float = clampf(_balance / DROP_BALANCE_LIMIT, -1.0, 1.0)
	var tremor: float = clampf(diff * 0.72 + absf(balance_ratio) * 0.38, 0.0, 1.0)
	hud.update_balance_meter(_balance, diff)
	hud.set_hands_motion(walk_speed_norm, balance_ratio * lerpf(0.24, 0.48, diff), tremor)
	player.head.rotation.z = lerpf(player.head.rotation.z, -balance_ratio * lerpf(0.035, 0.12, diff), clampf(delta * 10.0, 0.0, 1.0))

	# Cae apenas cruza el límite estrecho fuera del rectángulo verde (jamás por cruzar una línea mágica estando centrado).
	if absf(_balance) >= DROP_BALANCE_LIMIT:
		_drop_top_pizza()


func _update_difficulty_warnings(prog: float) -> void:
	if prog >= 0.78 and _warn_stage < 3:
		_warn_stage = 3
		hud.set_balance_meter_title("¡¡SE CAEN LAS PIZZAS!! (A / D)", Color("#ff3545"))
		hud.set_subtitle("Patrick", "\"¡WHOA! ¡La acera está horrible y el viento no me deja! ¡Aguanta!\"", true)
	elif prog >= 0.52 and _warn_stage < 2:
		_warn_stage = 2
		hud.set_balance_meter_title("¡EQUILIBRIO CRÍTICO! (A / D)", Color("#ffd147"))
		hud.set_subtitle("Patrick", "\"¡Mierda, las cajas resbalan demasiado! ¡Casi llego!\"")
	elif prog >= 0.28 and _warn_stage < 1:
		_warn_stage = 1
		hud.set_balance_meter_title("VIENTO FUERTE — EQUILIBRA (A / D)", Color("#a8ffb8"))


func _unhandled_input(event: InputEvent) -> void:
	if not _transitioning and event.is_action_pressed("interact"):
		_handle_contextual_interact()


func _handle_contextual_interact() -> void:
	if _in_bus_return_zone:
		_return_to_bus_good_ending()
	elif _in_gatorade_zone and not _has_gatorade:
		_collect_gatorade()
	elif _in_pizza_zone and not _has_pizzas:
		_collect_pizzas()
	elif _in_medkit_zone and not _has_medkit:
		_collect_medkit()


func _refresh_nearby_prompt() -> void:
	if _in_bus_return_zone:
		hud.show_action_prompt("[E] SUBIR DE VUELTA AL AUTOBÚS (Ir al hostal)", true)
	elif _in_gatorade_zone and not _has_gatorade:
		hud.show_action_prompt("[E] RECOGER GATORADE")
	elif _in_pizza_zone and not _has_pizzas:
		hud.show_action_prompt("[E] RECOGER 3 CAJAS DE PIZZA")
	elif _in_medkit_zone and not _has_medkit:
		hud.show_action_prompt("[E] RECOGER BOTIQUÍN MÉDICO")
	else:
		hud.hide_action_prompt()


func _collect_gatorade() -> void:
	_has_gatorade = true
	GameState.has_gatorade = true
	gatorade_pickup.visible = false
	gatorade_pickup.monitoring = false
	hud.hide_action_prompt()
	hud.set_gatorade_collected(true, true)
	if not _has_pizzas:
		hud.set_hands_mode("gatorade")
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(520.0, 820.0)
	hud.set_subtitle("Patrick", "\"¡Un Gatorade entero! Al menos algo bueno hoy.\"")


func _collect_pizzas() -> void:
	_has_pizzas = true
	_balance = 0.0
	_balance_vel = 0.0
	_gust_dir = -1.0 if _rng.randf() < 0.5 else 1.0
	_gust_timer = 0.9
	_stumble_timer = 1.3
	_warn_stage = 0
	GameState.pizzas_carried = 3
	pizzas_pickup.visible = false
	pizzas_pickup.monitoring = false

	player.move_speed = PIZZA_SPEED
	player.strafe_enabled = false

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(520.0, 820.0)
	hud.hide_action_prompt()
	hud.set_hands_mode("pizzas_3")
	hud.show_balance_meter("EQUILIBRIO DE PIZZAS (A / D)", SAFE_BALANCE_LIMIT, DROP_BALANCE_LIMIT)
	hud.set_subtitle("Patrick", "\"¡3 cajas de pizza enteras! Mantenlas dentro de la zona verde con A y D.\"")


func _drop_top_pizza() -> void:
	_pizza_dropped = true
	_balance_vel = 0.0
	GameState.pizzas_carried = 2

	player.strafe_enabled = true
	player.move_speed = NORMAL_SPEED
	player.head.rotation.z = 0.0

	var drop_x_offset: float = signf(_balance) * 0.75 if not is_zero_approx(_balance) else 0.0
	fallen_pizza.global_position = Vector3(player.global_position.x + drop_x_offset, 0.03, player.global_position.z - 1.5)
	fallen_pizza.visible = true

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()
	hud.hide_center_meter()
	hud.set_hands_mode("pizzas_2")
	hud.set_hands_motion(0.0, 0.0, 0.0)
	hud.show_fallen_pizza_popup()
	if GameState.body != null:
		GameState.body.apply_trauma(BodySystem.Limb.LEFT_LEG, 14.0, 0.0, 0.0, 16.0)
	hud.set_subtitle("Patrick", "\"¡Maldita sea! Se cayó una pizza y me torcí el tobillo... sigamos.\"")


func _on_player_stepped() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _on_gatorade_entered(body: Node3D) -> void:
	if body != player or _has_gatorade:
		return
	_in_gatorade_zone = true
	_refresh_nearby_prompt()


func _on_gatorade_exited(body: Node3D) -> void:
	if body != player:
		return
	_in_gatorade_zone = false
	_refresh_nearby_prompt()


func _on_pizzas_entered(body: Node3D) -> void:
	if body != player or _has_pizzas:
		return
	_in_pizza_zone = true
	_refresh_nearby_prompt()


func _on_pizzas_exited(body: Node3D) -> void:
	if body != player:
		return
	_in_pizza_zone = false
	_refresh_nearby_prompt()


func _collect_medkit() -> void:
	_has_medkit = true
	medkit_pickup.visible = false
	medkit_pickup.set_deferred("monitoring", false)
	hud.hide_action_prompt()
	if GameState.body != null:
		GameState.body.add_supplies(1, 1, 1)
		hud.show_body_toast("+1 Venda, +1 Férula, +1 Calmante", Color("#00ff47"))
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_heal()
	hud.set_subtitle("Patrick", "\"Un botiquín de emergencia... mejor me lo guardo.\"")


func _on_medkit_entered(body: Node3D) -> void:
	if body != player or _has_medkit:
		return
	_in_medkit_zone = true
	_refresh_nearby_prompt()


func _on_medkit_exited(body: Node3D) -> void:
	if body != player:
		return
	_in_medkit_zone = false
	_refresh_nearby_prompt()


func _on_bus_return_entered(body: Node3D) -> void:
	if body != player or _transitioning:
		return
	_in_bus_return_zone = true
	_refresh_nearby_prompt()


func _on_bus_return_exited(body: Node3D) -> void:
	if body != player:
		return
	_in_bus_return_zone = false
	_refresh_nearby_prompt()


func _return_to_bus_good_ending() -> void:
	if _transitioning:
		return
	_transitioning = true
	player.set_static_mode(true, false)
	player.set_mouse_captured(false)
	hud.set_hands_mode("none")
	hud.hide_center_meter()
	hud.hide_action_prompt()
	GameState.unlock_ending(5)
	good_stats_label.text = "Finales descubiertos: %d / 5" % GameState.get_unlocked_endings().size()
	hud.set_subtitle("Patrick", "\"Mejor me vuelvo al autobús y voy directo al hostal... paso de líos hoy.\"")
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_bus_engine()
		sm.play_heal()
	await hud.fade_to_black(0.45)
	if not is_inside_tree():
		return
	good_ending_layer.visible = true


func _on_good_replay_pressed() -> void:
	GameState.reset_run_state()
	GameState.go_to_scene(GameState.ACT1_BUS_SCENE, 1)


func _on_exit_entered(body: Node3D) -> void:
	if body != player or _transitioning:
		return
	_transitioning = true
	player.strafe_enabled = true
	player.head.rotation.z = 0.0
	player.set_static_mode(true, false)
	hud.set_hands_mode("none")
	hud.hide_center_meter()
	hud.hide_action_prompt()

	var kept_all_three: bool = _has_pizzas and not _pizza_dropped and GameState.pizzas_carried >= 3
	if kept_all_three:
		GameState.unlock_achievement("pizza_god")
		var ach_meta: Dictionary = GameState.get_achievement_meta("pizza_god")
		hud.show_achievement_unlocked(
			str(ach_meta.get("name", "EQUILIBRIO IMPOSIBLE")),
			str(ach_meta.get("desc", "Llegaste con las 3 pizzas intactas."))
		)
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_beep(660.0, 1180.0)
			sm.play_heal()
		hud.set_subtitle("Patrick", "\"¡NO PUEDE SER! ¡Llegué con las 3 pizzas enteras! ...Ahí está la casa de Aioria Mujer.\"")
		await get_tree().create_timer(2.4).timeout
		if not is_inside_tree():
			return
	else:
		hud.set_subtitle("Patrick", "\"Ahí está la casa de Aioria Mujer...\"")

	await hud.fade_to_black(0.6)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT2_HOUSE_SCENE, 2)
