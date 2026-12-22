extends Node3D
## Acto 1 (Parte 2): Calles nocturnas estilo Silent Hill, Gatorade rojo y equilibrio de 3 pizzas con sprites 2D en primera persona.

const DROP_Z_THRESHOLD: float = -50.0
const PIZZA_SPEED: float = 5.4
const NORMAL_SPEED: float = 6.5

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
var _balance_drift: float = 0.5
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


func _physics_process(delta: float) -> void:
	if _transitioning:
		return

	var walk_speed_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / NORMAL_SPEED, 0.0, 1.0)
	if not _has_pizzas or _pizza_dropped:
		hud.set_hands_motion(walk_speed_norm, 0.0, 0.0)
		return

	var walk_input: float = absf(Input.get_axis("move_forward", "move_back"))
	if walk_input > 0.1:
		var sprint_wobble: float = 1.6 if player.is_sprinting() else 1.0
		_balance_drift = clampf(_balance_drift + _rng.randf_range(-1.0, 1.0) * delta * 2.4 * sprint_wobble, -0.85 * sprint_wobble, 0.85 * sprint_wobble)
		_balance += _balance_drift * delta

	var steer: float = Input.get_axis("move_left", "move_right")
	_balance = clampf(_balance + steer * delta * 1.65, -1.0, 1.0)

	hud.update_balance_meter(_balance)
	hud.set_hands_motion(walk_speed_norm, _balance * 0.24, 0.0)

	if player.global_position.z <= DROP_Z_THRESHOLD or absf(_balance) >= 0.96:
		_drop_top_pizza()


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
	hud.show_balance_meter("EQUILIBRIO DE PIZZAS (A / D)")
	hud.set_subtitle("Patrick", "\"¡3 cajas de pizza enteras! Equilíbralas con A y D.\"")


func _drop_top_pizza() -> void:
	_pizza_dropped = true
	GameState.pizzas_carried = 2

	player.strafe_enabled = true
	player.move_speed = NORMAL_SPEED

	fallen_pizza.global_position = Vector3(player.global_position.x, 0.03, player.global_position.z - 1.5)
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
	player.set_static_mode(true, false)
	hud.set_hands_mode("none")
	hud.hide_center_meter()
	hud.hide_action_prompt()
	hud.set_subtitle("Patrick", "\"Ahí está la casa de Aioria Mujer...\"")
	await hud.fade_to_black(0.6)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT2_HOUSE_SCENE, 2)
