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
const MACE_SCENE: PackedScene = preload("res://assets/3d/EYES/ACTO LUEGO DEL HOSPITAL ASSETS 3D/ARMAS/weapon boss fight_morningstar_mace.glb")
const GLOCK_SCENE: PackedScene = preload("res://assets/3d/weapons/glock.glb")
const SAWED_OFF_SCENE: PackedScene = preload("res://assets/3d/weapons/shotgun_sawed_off.glb")
const PUMP_SHOTGUN_SCENE: PackedScene = preload("res://assets/3d/weapons/shotgun_pump.glb")
const M16_SCENE: PackedScene = preload("res://assets/3d/weapons/m16.glb")
const GORE_SYSTEM_SCRIPT: GDScript = preload("res://scripts/vfx/gore_ragdoll_system.gd")

const WEAPON_SPECS: Array[Dictionary] = [
	{"id": "glock", "label": "GLOCK [1]", "scene": GLOCK_SCENE, "cd": 0.20, "dmg": 46.0, "pellets": 1, "spread": 0.012, "force": 4.8, "cam_kick": 0.032, "sound": "pistol", "cost": 1, "range": 42.0, "melee": false, "offset": Vector3(0.22, -0.17, -0.36), "rot_deg": Vector3(0.0, 2.0, 0.0), "scale": Vector3.ONE},
	{"id": "shotgun_sawed_off", "label": "RECORTADA [2]", "scene": SAWED_OFF_SCENE, "cd": 0.44, "dmg": 14.5, "pellets": 8, "spread": 0.068, "force": 10.5, "cam_kick": 0.072, "sound": "shotgun", "cost": 1, "range": 38.0, "melee": false, "offset": Vector3(0.21, -0.18, -0.39), "rot_deg": Vector3(0.0, 2.0, 0.0), "scale": Vector3.ONE},
	{"id": "shotgun_pump", "label": "ESCOPETA [3]", "scene": PUMP_SHOTGUN_SCENE, "cd": 0.56, "dmg": 15.0, "pellets": 10, "spread": 0.044, "force": 12.2, "cam_kick": 0.068, "sound": "shotgun", "cost": 1, "range": 40.0, "melee": false, "offset": Vector3(0.21, -0.19, -0.44), "rot_deg": Vector3(0.0, 2.0, 0.0), "scale": Vector3.ONE},
	{"id": "m16", "label": "M16 [4]", "scene": M16_SCENE, "cd": 0.13, "dmg": 44.0, "pellets": 1, "spread": 0.018, "force": 5.8, "cam_kick": 0.028, "sound": "rifle", "cost": 1, "range": 48.0, "melee": false, "offset": Vector3(0.22, -0.19, -0.44), "rot_deg": Vector3(0.0, 2.0, 0.0), "scale": Vector3.ONE},
	{"id": "mace", "label": "MAZA [5]", "scene": MACE_SCENE, "cd": 0.46, "dmg": 125.0, "pellets": 1, "spread": 0.04, "force": 13.5, "cam_kick": 0.048, "sound": "mace", "cost": 0, "range": 3.8, "melee": true, "offset": Vector3(0.32, -0.36, -0.52), "rot_deg": Vector3(-22.0, 8.0, 12.0), "scale": Vector3(0.0085, 0.0085, 0.0085)}
]

# Lista modular de encuentros: cambia o añade tus modelos 3D futuros aquí.
const ENEMY_SPAWNS: Array[Dictionary] = [
	{"kind": "zombie", "pos": Vector3(-2.4, 0.0, -9.0), "hp": 60.0, "speed": 2.4, "scale": 0.95, "tag": "ACECHANTE"},
	{"kind": "zombie", "pos": Vector3(2.8, 0.0, -14.5), "hp": 60.0, "speed": 2.5, "scale": 0.95, "tag": "CORRUPTA"},
	{"kind": "wolf", "pos": Vector3(-1.2, 0.0, -23.0), "hp": 95.0, "speed": 3.1, "scale": 1.0, "tag": "BESTIA"},
	{"kind": "demon", "pos": Vector3(2.2, 0.0, -32.0), "hp": 115.0, "speed": 2.6, "scale": 1.0, "tag": "SOMBRA"},
	{"kind": "zombie", "pos": Vector3(-3.6, 0.0, -37.0), "hp": 70.0, "speed": 2.7, "scale": 1.0, "tag": "ESPECTRO"},
	{"kind": "wolf", "pos": Vector3(3.1, 0.0, -47.0), "hp": 100.0, "speed": 3.2, "scale": 1.05, "tag": "CLAMOR"},
	{"kind": "demon", "pos": Vector3(-1.8, 0.0, -54.0), "hp": 130.0, "speed": 2.7, "scale": 1.08, "tag": "CENTINELA"},
	{"kind": "spider", "pos": Vector3(0.4, 0.0, -61.5), "hp": 160.0, "speed": 2.2, "scale": 1.15, "tag": "GUARDIÁN"}
]

const MAX_HP: int = 60
const INITIAL_AMMO: int = 18
const FIRE_COOLDOWN: float = 0.48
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
@onready var btn_final_room: Button = $VictoryLayer/CenterBox/Margin/VBox/ButtonsRow/FinalRoomButton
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
var _weapon_idx: int = 1
var _weapon_rig_3d: Node3D
var _weapon_models_3d: Array[Node3D] = []
var _muzzle_light_3d: OmniLight3D
var _gore: Node3D
var _fov_punch: float = 0.0
var _hitstop_timer: float = 0.0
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
	player.move_speed = 5.4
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

	btn_final_room.pressed.connect(func() -> void: GameState.go_to_scene(GameState.ACT8_FINAL_ROOM_SCENE, 8))
	btn_replay_doom.pressed.connect(func() -> void: GameState.go_to_scene(GameState.ACT7_DOOM_SCENE, 7))
	btn_replay_story.pressed.connect(func() -> void: GameState.start_new_story(false))
	btn_menu.pressed.connect(_return_to_menu)
	victory_layer.visible = false

	_weapon_base_pos = weapon_root.position
	weapon_sprite.visible = false
	_gore = GORE_SYSTEM_SCRIPT.new() as Node3D
	_gore.name = "GoreRagdollSystem"
	add_child(_gore)
	_setup_3d_weapons()
	_spawn_demons()
	_refresh_doom_hud()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.start_horror_drone(0.45)
		sm.start_random_haunt_voices(5.0, 11.5, -5.0, 2.5)

	hud.set_objective(
		"ACTO 7 (DOOM): ¡Dispara a los demonios y llega a la Casa de Aioria Mujer!",
		"WASD: Moverse | Clic Izq / [Espacio]: Disparar/Golpear | 1-5 / Q: Cambiar Arma | [E]: Recoger"
	)
	hud.set_subtitle("Patrick", "\"¡Me arranqué las correas! Tengo que abrirme paso hasta la casa de Aioria Mujer y recuperar mis cosas.\"")
	await hud.fade_from_black(0.45)


func _setup_3d_weapons() -> void:
	_weapon_rig_3d = Node3D.new()
	_weapon_rig_3d.name = "WeaponRig3D"
	player.camera.add_child(_weapon_rig_3d)

	_muzzle_light_3d = OmniLight3D.new()
	_muzzle_light_3d.light_color = Color(1.0, 0.78, 0.35, 1.0)
	_muzzle_light_3d.light_energy = 0.0
	_muzzle_light_3d.omni_range = 6.5
	_muzzle_light_3d.position = Vector3(0.22, -0.1, -0.85)
	_weapon_rig_3d.add_child(_muzzle_light_3d)

	_weapon_models_3d.clear()
	for spec: Dictionary in WEAPON_SPECS:
		var holder := Node3D.new()
		holder.position = spec["offset"]
		holder.rotation_degrees = spec["rot_deg"]
		var inst := (spec["scene"] as PackedScene).instantiate() as Node3D
		inst.scale = spec["scale"]
		holder.add_child(inst)
		holder.visible = false
		_weapon_rig_3d.add_child(holder)
		_weapon_models_3d.append(holder)

	_switch_weapon(1)


func _switch_weapon(new_idx: int) -> void:
	if _weapon_models_3d.is_empty():
		return
	_weapon_idx = posmod(new_idx, WEAPON_SPECS.size())
	for i: int in _weapon_models_3d.size():
		_weapon_models_3d[i].visible = (i == _weapon_idx)
	_recoil_kick = 0.35
	if str(WEAPON_SPECS[_weapon_idx]["sound"]) == "shotgun":
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_shotgun_pump()
	_refresh_doom_hud()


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
		_hp = mini(MAX_HP, _hp + 15)
		hud.spawn_glitch_text("+15 SALUD", Color("#40ff7a"))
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
			"scale": sc,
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
			if _muzzle_light_3d != null:
				_muzzle_light_3d.light_energy = 0.0
	_recoil_kick = lerpf(_recoil_kick, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	_fov_punch = lerpf(_fov_punch, 0.0, clampf(delta * 16.0, 0.0, 1.0))
	player.set_camera_fov(72.0 + _fov_punch)

	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		_update_weapon_sway()
		return

	if _stage == DoomStage.FIGHTING and _weapon_idx == 3 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_fire_weapon()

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

	if _weapon_rig_3d != null:
		var is_melee: bool = bool(WEAPON_SPECS[_weapon_idx]["melee"])
		_weapon_rig_3d.position = Vector3(
			cos(_elapsed * 8.5) * 0.012 * walk_amt,
			absf(sin(_elapsed * 8.5)) * 0.012 * walk_amt,
			0.0 if is_melee else _recoil_kick * 0.075
		)
		if is_melee:
			_weapon_rig_3d.rotation = Vector3(-_recoil_kick * 1.15, _recoil_kick * 0.38, _recoil_kick * 0.55)
		else:
			_weapon_rig_3d.rotation = Vector3(_recoil_kick * 0.16, 0.0, 0.0)


func _update_demons(delta: float) -> void:
	var p_pos: Vector3 = player.global_position
	for d: Dictionary in _demons:
		if not bool(d["alive"]):
			continue
		var node: Node3D = d["node"]
		var m_node: Node3D = d["model"]
		if float(d["hit_flash"]) > 0.0:
			d["hit_flash"] = float(d["hit_flash"]) - delta
			node.rotation.z = sin(_elapsed * 32.0) * 0.14
		else:
			node.rotation.z = lerpf(node.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			m_node.rotation.x = lerpf(m_node.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))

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
				d["attack_cd"] = 1.05
				_damage_player(18)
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

	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode >= KEY_1 and ke.keycode <= KEY_5:
				_switch_weapon(ke.keycode - KEY_1)
				return
			elif ke.keycode == KEY_Q:
				_switch_weapon(_weapon_idx + 1)
				return

	var wants_fire: bool = false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_switch_weapon(_weapon_idx + 1)
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_switch_weapon(_weapon_idx - 1)
				return
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					player.set_mouse_captured(true)
				else:
					wants_fire = true
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_CTRL):
		wants_fire = true

	if wants_fire:
		_fire_weapon()


func _fire_weapon() -> void:
	var spec: Dictionary = WEAPON_SPECS[_weapon_idx]
	var ammo_cost: int = int(spec["cost"])
	var is_melee: bool = bool(spec["melee"])
	var max_range: float = float(spec["range"])
	var base_dmg: float = float(spec["dmg"])
	var pellets: int = int(spec["pellets"])
	var spread: float = float(spec["spread"])
	var force: float = float(spec["force"])
	var sound_kind: String = str(spec["sound"])
	if _stage != DoomStage.FIGHTING or _fire_timer > 0.0 or (ammo_cost > 0 and _ammo < ammo_cost):
		return
	_fire_timer = float(spec["cd"])
	_ammo -= ammo_cost
	_flash_timer = 0.075
	_recoil_kick = 1.0
	_fov_punch = 4.5 if sound_kind == "shotgun" else 2.2
	if not is_melee:
		muzzle_flash.visible = true
		if _muzzle_light_3d != null:
			_muzzle_light_3d.light_energy = 5.2
		if _gore != null:
			_gore.spawn_shell_casing(player.camera, sound_kind == "shotgun")
			_play_delayed_clink()
	_refresh_doom_hud()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_weapon_shot(sound_kind)
		if str(spec["id"]) == "shotgun_pump":
			_play_delayed_pump()

	# Sacudida cruda y asimétrica de cámara al disparar.
	player.camera.rotation.x = clampf(player.camera.rotation.x + float(spec["cam_kick"]), deg_to_rad(-80.0), deg_to_rad(80.0))
	player.rotation.y += _rng.randf_range(-0.014, 0.014) * (1.6 if sound_kind == "shotgun" else 0.7)

	var cam_origin: Vector3 = player.camera.global_position
	var cam_basis: Basis = player.camera.global_transform.basis
	var cam_fwd: Vector3 = -cam_basis.z.normalized()
	var world_space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null

	# Acumular perdigones e impactos por zona anatómica (head / torso / legs).
	var hits_by_demon: Dictionary = {}
	for p_i: int in pellets:
		var rx: float = _rng.randf_range(-spread, spread)
		var ry: float = _rng.randf_range(-spread, spread)
		var pellet_dir: Vector3 = (cam_fwd + cam_basis.x * rx + cam_basis.y * ry).normalized()
		var hit_info: Dictionary = _trace_pellet_against_demons(cam_origin, pellet_dir, max_range, is_melee)
		if hit_info.is_empty():
			if not is_melee and world_space != null and _gore != null:
				var q := PhysicsRayQueryParameters3D.create(cam_origin, cam_origin + pellet_dir * max_range, 1)
				var res: Dictionary = world_space.intersect_ray(q)
				if not res.is_empty():
					_gore.spawn_bullet_hole(res["position"], res["normal"])
			continue

		var idx: int = int(hit_info["idx"])
		if not hits_by_demon.has(idx):
			hits_by_demon[idx] = {
				"dmg": 0.0,
				"dist": float(hit_info["dist"]),
				"zone": str(hit_info["zone"]),
				"pos": hit_info["pos"] as Vector3,
				"dir": pellet_dir
			}
		var rec: Dictionary = hits_by_demon[idx]
		var zone_mult: float = 2.5 if str(hit_info["zone"]) == "head" else (0.85 if str(hit_info["zone"]) == "legs" else 1.0)
		var falloff: float = clampf(1.0 - (float(hit_info["dist"]) / (max_range * 1.4)), 0.45, 1.0)
		rec["dmg"] = float(rec["dmg"]) + base_dmg * zone_mult * falloff
		if str(hit_info["zone"]) == "head":
			rec["zone"] = "head"
			rec["pos"] = hit_info["pos"]

	for idx_key: Variant in hits_by_demon.keys():
		var rec: Dictionary = hits_by_demon[idx_key]
		_apply_visceral_hit(int(idx_key), rec["dir"], float(rec["dist"]), float(rec["dmg"]), str(rec["zone"]), rec["pos"], force, sound_kind)


func _play_delayed_clink() -> void:
	await get_tree().create_timer(0.32).timeout
	if not is_inside_tree():
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_shell_clink()


func _trace_pellet_against_demons(origin: Vector3, dir: Vector3, max_range: float, is_melee: bool) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = max_range
	for i: int in _demons.size():
		var d: Dictionary = _demons[i]
		if not bool(d["alive"]):
			continue
		var d_pos: Vector3 = (d["node"] as Node3D).global_position
		var sc: float = float(d.get("scale", 1.0))
		var zones: Array[Dictionary] = [
			{"name": "head", "pos": d_pos + Vector3(0.0, 1.65 * sc, 0.0), "r": (0.55 if is_melee else 0.44) * sc},
			{"name": "torso", "pos": d_pos + Vector3(0.0, 1.08 * sc, 0.0), "r": (0.78 if is_melee else 0.62) * sc},
			{"name": "legs", "pos": d_pos + Vector3(0.0, 0.48 * sc, 0.0), "r": (0.68 if is_melee else 0.52) * sc}
		]
		for z: Dictionary in zones:
			var z_pos: Vector3 = z["pos"]
			var to_z: Vector3 = z_pos - origin
			var along: float = to_z.dot(dir)
			if along < 0.2 or along > best_dist:
				continue
			var closest: Vector3 = origin + dir * along
			var rad: float = float(z["r"]) + (0.028 * along if not is_melee else 0.15)
			if closest.distance_to(z_pos) <= rad:
				best_dist = along
				best = {"idx": i, "dist": along, "zone": str(z["name"]), "pos": closest}
				break
	return best


func _apply_visceral_hit(idx: int, shot_dir: Vector3, dist: float, dmg: float, zone: String, hit_pos: Vector3, force: float, sound_kind: String) -> void:
	var d: Dictionary = _demons[idx]
	d["hp"] = float(d["hp"]) - dmg
	d["aggro"] = true
	d["hit_flash"] = 0.24
	if zone == "legs":
		d["speed"] = maxf(1.05, float(d["speed"]) * 0.62)

	var d_node := d["node"] as Node3D
	var is_lethal: bool = float(d["hp"]) <= 0.0
	if _gore != null:
		_gore.spawn_blood_burst(hit_pos, shot_dir, 10 if zone == "head" else 7, force * 0.72, 0.5)
		_gore.spawn_blood_pool(d_node.global_position, _rng.randf_range(0.35, 0.72), false)
		if sound_kind == "shotgun" or sound_kind == "mace":
			_gore.spawn_viscera_gibs(hit_pos, shot_dir, 3, force * 0.55)

	if dist < 3.1:
		hud.flash_damage()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_gore_impact(is_lethal)
		sm.play_hurt()

	if not is_lethal:
		var push := Vector3(shot_dir.x, 0.0, shot_dir.z)
		if push.length_squared() > 0.001:
			d_node.global_position += push.normalized() * clampf(force * 0.09, 0.35, 1.35)
		(d["model"] as Node3D).rotation.x = deg_to_rad(14.0 if zone == "head" else 8.0)
	else:
		d["alive"] = false
		_kills += 1
		var tag := d_node.get_node_or_null("Nametag3D") as Node3D
		if tag != null:
			tag.visible = false
		var decap: bool = (zone == "head") or (force >= 10.0 and dist < 6.8 and _rng.randf() < 0.6)
		var sever_arm: bool = not decap and force >= 10.0 and dist < 5.8 and _rng.randf() < 0.45
		if force >= 10.0 or decap:
			_hitstop_timer = 0.032
		if _gore != null:
			_gore.kill_with_ragdoll(d_node, d["model"], zone, shot_dir, force, decap, sever_arm)
		else:
			var tw := create_tween()
			tw.tween_property(d_node, "rotation:x", deg_to_rad(-86.0), 0.28)
		var label_gore: String = "CRÁNEO REVENTADO" if decap else ("BRAZO ARRANCADO" if sever_arm else "CARNE AL ASFALTO")
		hud.spawn_glitch_text(label_gore, Color("#ff4d5a"))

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
	btn_final_room.grab_focus()


func _play_delayed_pump() -> void:
	await get_tree().create_timer(0.28).timeout
	if not is_inside_tree():
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_shotgun_pump()


func _refresh_doom_hud() -> void:
	var w_label: String = str(WEAPON_SPECS[_weapon_idx]["label"])
	hp_label.text = "SALUD: %d%%" % _hp
	ammo_label.text = "%s | BALAS: %d" % [w_label, _ammo]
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
