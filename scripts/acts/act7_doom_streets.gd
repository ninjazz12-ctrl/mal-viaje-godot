extends Node3D
## Acto 7 (Prototipo DOOM / Wolfenstein): Tras arrancarse las correas en el hospital,
## Patrick dispara por la calle infestada de demonios hasta la casa de Aioria Mujer y recupera sus pertenencias.

enum DoomStage { FIGHTING, GAME_OVER, VICTORY }

const ZOMBIE_SCENE: PackedScene = preload("res://assets/3d/EYES/DEMONIO/zombie_schoolgirl.glb")
const DEMON_SCENE: PackedScene = preload("res://assets/3d/backrooms_demon.glb")
const WOLF_SCENE: PackedScene = preload("res://assets/3d/cry_wolf.glb")
const SPIDER_SCENE: PackedScene = preload("res://assets/3d/cage_spider.glb")
const NAMETAG_SCENE: PackedScene = preload("res://scenes/ui/nametag_3d.tscn")
const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")

# Lista modular de encuentros: cambia o añade tus modelos 3D futuros aquí.
const ENEMY_SPAWNS: Array[Dictionary] = [
	{"kind": "zombie", "pos": Vector3(-2.4, 0.0, -9.0), "hp": 60.0, "speed": 3.2, "scale": 0.95, "tag": "ACECHANTE"},
	{"kind": "zombie", "pos": Vector3(2.8, 0.0, -14.5), "hp": 60.0, "speed": 3.4, "scale": 0.95, "tag": "CORRUPTA"},
	{"kind": "wolf", "pos": Vector3(-1.2, 0.0, -23.0), "hp": 95.0, "speed": 4.2, "scale": 1.0, "tag": "BESTIA"},
	{"kind": "demon", "pos": Vector3(2.2, 0.0, -32.0), "hp": 115.0, "speed": 3.5, "scale": 1.0, "tag": "SOMBRA"},
	{"kind": "zombie", "pos": Vector3(-3.6, 0.0, -37.0), "hp": 70.0, "speed": 3.6, "scale": 1.0, "tag": "ESPECTRO"},
	{"kind": "wolf", "pos": Vector3(3.1, 0.0, -47.0), "hp": 100.0, "speed": 4.4, "scale": 1.05, "tag": "CLAMOR"},
	{"kind": "demon", "pos": Vector3(-1.8, 0.0, -54.0), "hp": 130.0, "speed": 3.7, "scale": 1.08, "tag": "CENTINELA"},
	{"kind": "spider", "pos": Vector3(0.4, 0.0, -61.5), "hp": 160.0, "speed": 2.9, "scale": 1.15, "tag": "GUARDIÁN"}
]

const MAX_HP: int = 100
const INITIAL_AMMO: int = 24
const FIRE_COOLDOWN: float = 0.40
const SHOT_RANGE: float = 38.0
const SHOT_CONE_COS: float = 0.985 # ~10 grados de dispersión tipo escopeta DOOM
const DEMON_AGGRO_DIST: float = 28.0
const DEMON_MELEE_DIST: float = 1.45

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var doom_hud: CanvasLayer = $DoomHUD
@onready var demons_container: Node3D = $DemonsContainer
@onready var belongings_area: Area3D = $AioriaHouse/BelongingsArea
@onready var belongings_visual: Node3D = $AioriaHouse/BelongingsArea/Visual
@onready var weapon_root: Control = $DoomHUD/WeaponRoot
@onready var weapon_sprite: TextureRect = $DoomHUD/WeaponRoot/WeaponSprite
@onready var muzzle_flash: ColorRect = $DoomHUD/WeaponRoot/MuzzleFlash
@onready var hp_label: Label = $DoomHUD/DoomBar/Row/HpLabel
@onready var ammo_label: Label = $DoomHUD/DoomBar/Row/AmmoLabel
@onready var kills_label: Label = $DoomHUD/DoomBar/Row/KillsLabel
@onready var goal_label: Label = $DoomHUD/DoomBar/Row/GoalLabel
@onready var victory_layer: CanvasLayer = $VictoryLayer
@onready var victory_stats: Label = $VictoryLayer/CenterBox/Margin/VBox/StatsLabel
@onready var btn_replay_doom: Button = $VictoryLayer/CenterBox/Margin/VBox/ButtonsRow/ReplayDoomButton
@onready var btn_replay_story: Button = $VictoryLayer/CenterBox/Margin/VBox/ButtonsRow/ReplayStoryButton
@onready var btn_menu: Button = $VictoryLayer/CenterBox/Margin/VBox/ButtonsRow/MenuButton

var _stage: DoomStage = DoomStage.FIGHTING
var _hp: int = MAX_HP
var _ammo: int = INITIAL_AMMO
var _kills: int = 0
var _elapsed: float = 0.0
var _fire_timer: float = 0.0
var _flash_timer: float = 0.0
var _recoil_kick: float = 0.0
var _reload_timer: float = 0.0
var _in_belongings_zone: bool = false
var _reached_house: bool = false
var _demons: Array[Dictionary] = []
var _weapon_base_pos: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameState.current_act = 7
	GameState.trip_intensity = 0.22
	if GameState.body != null:
		GameState.body.reset_body()
		GameState.body.simulation_active = false

	player.set_static_mode(false)
	player.jump_enabled = false
	player.head_bob_enabled = true
	player.move_speed = 8.2
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)

	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)
	hud.set_hands_mode("none")
	hud.set_anatomy_visible(false)
	hud.set_boss_hud(false)
	hud.set_screen_cracks(0.0)

	belongings_area.body_entered.connect(_on_belongings_entered)
	belongings_area.body_exited.connect(_on_belongings_exited)
	_connect_street_pickups()

	btn_replay_doom.pressed.connect(func() -> void: GameState.go_to_scene(GameState.ACT7_DOOM_SCENE, 7))
	btn_replay_story.pressed.connect(func() -> void: GameState.start_new_story(false))
	btn_menu.pressed.connect(_return_to_menu)
	victory_layer.visible = false

	_weapon_base_pos = weapon_root.position
	weapon_sprite.texture = _build_retro_shotgun_texture()
	_spawn_demons()
	_refresh_doom_hud()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.start_horror_drone(0.45)

	hud.set_objective(
		"ACTO 7 (DOOM): ¡Dispara a los demonios y llega a la Casa de Aioria Mujer!",
		"WASD: Moverse | Clic Izq / [Espacio]: Disparar | [E]: Recoger | Esc: Ratón"
	)
	hud.set_subtitle("Patrick", "\"¡Me arranqué las correas! Tengo que abrirme paso hasta la casa de Aioria Mujer y recuperar mis cosas.\"")
	await hud.fade_from_black(0.45)


func _connect_street_pickups() -> void:
	for p_name: String in ["AmmoPickup1", "AmmoPickup2"]:
		var area := $Pickups.get_node_or_null(p_name) as Area3D
		if area != null:
			area.body_entered.connect(func(b: Node3D) -> void: _pickup_supply(b, area, true))
	for p_name: String in ["HealthPickup1", "HealthPickup2"]:
		var area := $Pickups.get_node_or_null(p_name) as Area3D
		if area != null:
			area.body_entered.connect(func(b: Node3D) -> void: _pickup_supply(b, area, false))


func _pickup_supply(body: Node3D, area: Area3D, is_ammo: bool) -> void:
	if body != player or not area.visible or _stage != DoomStage.FIGHTING:
		return
	area.visible = false
	area.set_deferred("monitoring", false)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if is_ammo:
		_ammo += 12
		hud.spawn_glitch_text("+12 CARTUCHOS", Color("#ffd147"))
		if sm != null:
			sm.play_beep(660.0, 990.0)
	else:
		_hp = mini(MAX_HP, _hp + 35)
		hud.spawn_glitch_text("+35 SALUD", Color("#40ff7a"))
		if sm != null:
			sm.play_heal()
	_refresh_doom_hud()


func _spawn_demons() -> void:
	for spec: Dictionary in ENEMY_SPAWNS:
		var kind: String = str(spec.get("kind", "zombie"))
		var scene: PackedScene = ZOMBIE_SCENE
		if kind == "demon":
			scene = DEMON_SCENE
		elif kind == "wolf":
			scene = WOLF_SCENE
		elif kind == "spider":
			scene = SPIDER_SCENE

		var root_node := Node3D.new()
		demons_container.add_child(root_node)
		root_node.global_position = spec["pos"]

		var model := scene.instantiate() as Node3D
		var sc: float = float(spec.get("scale", 1.0))
		model.scale = Vector3(sc, sc, sc)
		root_node.add_child(model)

		var tag := NAMETAG_SCENE.instantiate()
		tag.position = Vector3(0.0, 2.35 * sc, 0.0)
		tag.display_name = str(spec.get("tag", "DEMONIO"))
		root_node.add_child(tag)

		_play_demon_anim(model, "walk" if kind == "wolf" else "")

		_demons.append({
			"node": root_node,
			"model": model,
			"kind": kind,
			"hp": float(spec.get("hp", 70.0)),
			"max_hp": float(spec.get("hp", 70.0)),
			"speed": float(spec.get("speed", 3.4)),
			"alive": true,
			"aggro": false,
			"attack_cd": 0.6,
			"hit_flash": 0.0
		})


func _play_demon_anim(model: Node3D, preferred: String = "") -> void:
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or ap.get_animation_list().is_empty():
		return
	var anim_name: String = preferred if (not preferred.is_empty() and ap.has_animation(preferred)) else str(ap.get_animation_list()[0])
	var anim := ap.get_animation(anim_name)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play(anim_name)


func _process(delta: float) -> void:
	_elapsed += delta
	if _fire_timer > 0.0:
		_fire_timer -= delta
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			muzzle_flash.visible = false
	_recoil_kick = lerpf(_recoil_kick, 0.0, clampf(delta * 14.0, 0.0, 1.0))

	for area: Node in $Pickups.get_children():
		if area.visible:
			var vis := area.get_node_or_null("Visual") as Node3D
			if vis != null:
				vis.rotation.y += delta * 2.2
	if belongings_area.visible:
		belongings_visual.rotation.y += delta * 1.8
		belongings_visual.position.y = sin(_elapsed * 2.6) * 0.12

	if _stage != DoomStage.FIGHTING:
		return

	if _ammo <= 0:
		_reload_timer += delta
		if _reload_timer >= 1.25:
			_reload_timer = 0.0
			_ammo = 6
			hud.spawn_glitch_text("RECARGA DE EMERGENCIA", Color("#ffd147"))
			_refresh_doom_hud()

	if not _reached_house and player.global_position.z <= -66.5:
		_reached_house = true
		goal_label.text = "OBJETIVO: ¡AGARRA TUS PERTENENCIAS!"
		hud.set_subtitle("Patrick", "\"¡Llegué a la casa de Aioria Mujer! Ahí están mis cosas sobre la mesa.\"")

	_update_weapon_sway()
	_update_demons(delta)


func _update_weapon_sway() -> void:
	var spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	var walk_amt: float = clampf(spd / 8.2, 0.0, 1.0)
	var sway_x: float = cos(_elapsed * 8.5) * 14.0 * walk_amt
	var sway_y: float = absf(sin(_elapsed * 8.5)) * 12.0 * walk_amt
	weapon_root.position = _weapon_base_pos + Vector2(sway_x, sway_y + _recoil_kick * 38.0)
	weapon_sprite.scale = Vector2.ONE * (1.0 + _recoil_kick * 0.14)


func _update_demons(delta: float) -> void:
	var p_pos: Vector3 = player.global_position
	for d: Dictionary in _demons:
		if not bool(d["alive"]):
			continue
		var node: Node3D = d["node"]
		if float(d["hit_flash"]) > 0.0:
			d["hit_flash"] = float(d["hit_flash"]) - delta
			node.rotation.z = sin(_elapsed * 32.0) * 0.14
		else:
			node.rotation.z = lerpf(node.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))

		var d_pos: Vector3 = node.global_position
		var dist: float = d_pos.distance_to(Vector3(p_pos.x, d_pos.y, p_pos.z))
		if not bool(d["aggro"]) and dist <= DEMON_AGGRO_DIST:
			d["aggro"] = true

		if not bool(d["aggro"]):
			continue

		var look_target := Vector3(p_pos.x, d_pos.y, p_pos.z)
		if dist > 0.1:
			node.look_at(look_target, Vector3.UP)

		var acd: float = float(d["attack_cd"]) - delta
		d["attack_cd"] = acd
		if dist <= DEMON_MELEE_DIST:
			if acd <= 0.0:
				d["attack_cd"] = 1.15
				_damage_player(14)
			continue

		if p_pos.z < -67.5 and d_pos.z >= -67.0:
			continue

		var dir := (look_target - d_pos).normalized()
		var next := d_pos + dir * (float(d["speed"]) * delta)
		next.x = clampf(next.x, -8.8, 8.8)
		next.z = clampf(next.z, -65.5, 4.5)
		node.global_position = next


func _unhandled_input(event: InputEvent) -> void:
	if _stage == DoomStage.GAME_OVER:
		if event.is_action_pressed("interact"):
			GameState.go_to_scene(GameState.ACT7_DOOM_SCENE, 7)
		return
	if _stage == DoomStage.VICTORY:
		return

	if event.is_action_pressed("interact") and _in_belongings_zone:
		_collect_belongings()
		return

	var wants_fire: bool = false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				player.set_mouse_captured(true)
			else:
				wants_fire = true
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_CTRL):
		wants_fire = true

	if wants_fire:
		_fire_weapon()


func _fire_weapon() -> void:
	if _stage != DoomStage.FIGHTING or _fire_timer > 0.0 or _ammo <= 0:
		return
	_fire_timer = FIRE_COOLDOWN
	_ammo -= 1
	_flash_timer = 0.075
	_recoil_kick = 1.0
	muzzle_flash.visible = true
	_refresh_doom_hud()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_shoot()

	# Retroceso breve de cámara estilo DOOM
	player.camera.rotation.x = clampf(player.camera.rotation.x + 0.032, deg_to_rad(-80.0), deg_to_rad(80.0))

	# Hitscan estilo DOOM sobre cápsula cilíndrica (no falla a quemarropa ni por altura de mira)
	var cam_origin: Vector3 = player.camera.global_position
	var cam_fwd: Vector3 = -player.camera.global_transform.basis.z.normalized()
	var best_idx: int = -1
	var best_dist: float = SHOT_RANGE

	for i: int in _demons.size():
		var d: Dictionary = _demons[i]
		if not bool(d["alive"]):
			continue
		var center: Vector3 = (d["node"] as Node3D).global_position + Vector3(0.0, 1.05, 0.0)
		var to_d: Vector3 = center - cam_origin
		var along: float = to_d.dot(cam_fwd)
		if along < 0.25 or along > SHOT_RANGE:
			continue
		var closest_pt: Vector3 = cam_origin + cam_fwd * along
		var radial_offset: Vector3 = center - closest_pt
		var lat_dist: float = Vector2(radial_offset.x, radial_offset.z).length()
		var vert_ok: bool = absf(radial_offset.y) <= 1.45
		var hit_radius: float = 0.9 + along * 0.045
		if vert_ok and lat_dist <= hit_radius and along < best_dist:
			best_dist = along
			best_idx = i

	if best_idx >= 0:
		_hit_demon(best_idx, cam_fwd, best_dist)


func _hit_demon(idx: int, shot_dir: Vector3, dist: float) -> void:
	var d: Dictionary = _demons[idx]
	var falloff: float = clampf(1.0 - (dist / (SHOT_RANGE * 1.35)), 0.45, 1.0)
	var dmg: float = 75.0 * falloff
	d["hp"] = float(d["hp"]) - dmg
	d["aggro"] = true
	d["hit_flash"] = 0.22

	var d_node := d["node"] as Node3D
	var push := Vector3(shot_dir.x, 0.0, shot_dir.z)
	if push.length_squared() > 0.001:
		d_node.global_position += push.normalized() * 0.95

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()

	if float(d["hp"]) <= 0.0:
		d["alive"] = false
		_kills += 1
		var tw := create_tween()
		tw.tween_property(d_node, "rotation:x", deg_to_rad(-86.0), 0.28)
		tw.parallel().tween_property(d_node, "scale", Vector3(1.0, 0.15, 1.0), 0.35)
		tw.tween_callback(func() -> void: d_node.visible = false)
		hud.spawn_glitch_text("DEMONIO ABATIDO", Color("#ff4d5a"))

	_refresh_doom_hud()


func _damage_player(amount: int) -> void:
	if _stage != DoomStage.FIGHTING or player.is_dashing_invuln():
		return
	_hp = maxi(0, _hp - amount)
	_refresh_doom_hud()
	hud.flash_damage()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()
	if _hp <= 0:
		_trigger_doom_game_over()


func _trigger_doom_game_over() -> void:
	_stage = DoomStage.GAME_OVER
	player.set_static_mode(true, false)
	hud.set_subtitle("SISTEMA", "Caíste rodeado por los demonios. Pulsa [E] para reintentar el escape DOOM.", true)
	hud.show_action_prompt("[E] REINTENTAR MODO DOOM", true)


func _on_belongings_entered(body: Node3D) -> void:
	if body != player or _stage != DoomStage.FIGHTING:
		return
	_in_belongings_zone = true
	hud.show_action_prompt("[E] RECUPERAR PERTENENCIAS", true)


func _on_belongings_exited(body: Node3D) -> void:
	if body != player:
		return
	_in_belongings_zone = false
	hud.hide_action_prompt()


func _on_contextual_action() -> void:
	if _stage == DoomStage.GAME_OVER:
		GameState.go_to_scene(GameState.ACT7_DOOM_SCENE, 7)
	elif _stage == DoomStage.FIGHTING and _in_belongings_zone:
		_collect_belongings()


func _collect_belongings() -> void:
	if _stage != DoomStage.FIGHTING:
		return
	_stage = DoomStage.VICTORY
	_in_belongings_zone = false
	hud.hide_action_prompt()
	belongings_area.visible = false
	player.set_static_mode(true, true)
	doom_hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	GameState.unlock_ending(3)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.play_heal()

	hud.set_subtitle("Patrick", "\"¡Mis llaves, mi teléfono y mis cosas! Salí vivo del infierno de Essel.\"")
	victory_stats.text = "Demonios eliminados: %d / %d  |  Salud restante: %d%%" % [_kills, _demons.size(), _hp]
	victory_layer.visible = true
	btn_replay_doom.grab_focus()


func _refresh_doom_hud() -> void:
	hp_label.text = "SALUD: %d%%" % _hp
	ammo_label.text = "CARTUCHOS: %d" % _ammo
	kills_label.text = "DEMONIOS: %d/%d" % [_kills, _demons.size()]


func _build_retro_shotgun_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var metal_dark := Color(0.18, 0.19, 0.22, 1.0)
	var metal_mid := Color(0.36, 0.38, 0.42, 1.0)
	var metal_hi := Color(0.62, 0.65, 0.70, 1.0)
	var wood_dark := Color(0.34, 0.17, 0.09, 1.0)
	var wood_mid := Color(0.48, 0.25, 0.13, 1.0)

	# Cañones dobles centrados
	img.fill_rect(Rect2i(24, 14, 7, 26), metal_dark)
	img.fill_rect(Rect2i(33, 14, 7, 26), metal_dark)
	img.fill_rect(Rect2i(25, 14, 4, 24), metal_mid)
	img.fill_rect(Rect2i(34, 14, 4, 24), metal_mid)
	img.fill_rect(Rect2i(26, 15, 1, 22), metal_hi)
	img.fill_rect(Rect2i(35, 15, 1, 22), metal_hi)
	# Boca / mira delantera
	img.fill_rect(Rect2i(31, 11, 2, 4), Color(0.9, 0.85, 0.4, 1.0))
	# Guardamano y culata estilo escopeta clásica
	img.fill_rect(Rect2i(22, 34, 20, 10), wood_dark)
	img.fill_rect(Rect2i(24, 35, 16, 8), wood_mid)
	img.fill_rect(Rect2i(20, 44, 24, 20), wood_dark)
	img.fill_rect(Rect2i(23, 45, 18, 19), wood_mid)
	# Guante / mano agarrando culata
	img.fill_rect(Rect2i(16, 48, 7, 14), Color(0.68, 0.56, 0.48, 1.0))
	return ImageTexture.create_from_image(img)


func _on_player_stepped() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _return_to_menu() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_menu()
