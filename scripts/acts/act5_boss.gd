extends Node3D
## Acto 5: Combate contra el jefe demoníaco ESSEL (golpes, esquive entre pilares, QTE y desenlace hacia el hospital).

enum BossPhase { FIGHTING, QTE_GRAB, VICTORY, GAME_OVER }

const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")
const PILLAR_COORDS: Array[Vector2] = [
	Vector2(-5.2, -5.2),
	Vector2(5.2, -5.2),
	Vector2(-5.2, 5.2),
	Vector2(5.2, 5.2)
]
const PILLAR_HALF_SIZE: float = 0.92
const ARENA_LIMIT: float = 10.75
const MELEE_RANGE: float = 4.3
const ORB_SPEED: float = 8.2
const ORB_HIT_RADIUS: float = 0.9

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var boss_light: OmniLight3D = $BossLight
@onready var arena_shell: Node3D = $ArenaShell
@onready var boss_node: Node3D = $EsselBoss
@onready var boss_torso: MeshInstance3D = $EsselBoss/Torso
@onready var boss_head: CSGBox3D = $EsselBoss/Head
@onready var boss_halo: CSGTorus3D = $EsselBoss/BrokenHalo
@onready var weapon_anchor: Node3D = $EsselBoss/WeaponAnchor
@onready var orb_template: MeshInstance3D = $OrbTemplate
@onready var projectiles_node: Node3D = $Projectiles

var _phase: BossPhase = BossPhase.FIGHTING
var _elapsed: float = 0.0
var _enraged: bool = false
var _qte_triggered: bool = false
var _qte_player_pct: float = 18.0
var _qte_police_pct: float = 12.0
var _punch_count: int = 0
var _punch_cooldown: float = 0.0
var _player_invuln: float = 0.0
var _orb_cooldown: float = 1.9
var _lunge_cooldown: float = 5.4
var _lunge_windup: float = 0.0
var _lunge_active: float = 0.0
var _lunge_dir: Vector3 = Vector3.ZERO
var _boss_stagger: float = 0.0
var _boss_flash_timer: float = 0.0
var _shove_cooldown: float = 0.0
var _essel_arms_hp: float = 100.0
var _essel_legs_hp: float = 100.0
var _orbs: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameState.current_act = 5
	GameState.boss_player_max_hp = GameState.DEFAULT_BOSS_PLAYER_HP
	GameState.boss_player_hp = GameState.DEFAULT_BOSS_PLAYER_HP
	GameState.boss_max_hp = GameState.DEFAULT_BOSS_HP
	GameState.boss_hp = GameState.DEFAULT_BOSS_HP
	GameState.trip_intensity = 0.42

	player.set_static_mode(false)
	player.head_bob_enabled = true
	player.move_speed = 4.7
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)
	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)
	if GameState.body != null:
		GameState.body.collapsed.connect(_on_body_collapsed)
		_sync_player_hp_from_body()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.start_horror_drone(0.75)
		sm.start_demon_voice_loop(DEMON_VOICE_STREAM, -1.0)
		sm.start_random_haunt_voices(5.5, 11.5, -5.5, 3.0)

	hud.set_hands_mode("pelea_1")
	hud.set_boss_hud(true, GameState.boss_hp, GameState.boss_max_hp, GameState.boss_player_hp, GameState.boss_player_max_hp)
	hud.set_objective(
		"ACTO 5 (JEFE FINAL): Acércate y golpea a ESSEL; cúbrete tras los pilares.",
		"WASD: Esquivar | Clic Izq / [E]: Golpear | Esc: Liberar ratón"
	)
	hud.set_subtitle("ESSEL", "\"YA NO QUEDAN PASILLOS... AQUÍ TERMINA TU MENTE, PATRICK.\"", true)
	await hud.fade_from_black(0.6)


func _process(delta: float) -> void:
	_elapsed += delta
	boss_halo.rotate_z(delta * (3.6 if _enraged else 1.8))

	if _boss_flash_timer > 0.0:
		_boss_flash_timer -= delta
		if _boss_flash_timer <= 0.0:
			_set_boss_tint(Color(0.58, 0.09, 0.14), Color(0.32, 0.02, 0.04))

	if _phase == BossPhase.FIGHTING:
		_update_fighting(delta)
	elif _phase == BossPhase.QTE_GRAB:
		_update_qte(delta)


func _physics_process(_delta: float) -> void:
	if _phase == BossPhase.FIGHTING:
		var speed_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 6.9, 0.0, 1.0)
		var arm_tremor: float = (0.25 if _enraged else 0.12) + (GameState.body.get_arm_tremor() * 0.5 if GameState.body != null else 0.0)
		hud.set_hands_motion(speed_norm, 0.0, arm_tremor)


func _unhandled_input(event: InputEvent) -> void:
	if _phase == BossPhase.GAME_OVER:
		if event.is_action_pressed("interact"):
			_retry_boss()
		return

	if event.is_action_pressed("shove_dash"):
		_handle_shove_or_dash()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT and (_phase == BossPhase.QTE_GRAB or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
				_on_attack_input()
				return
			elif mb.button_index == MOUSE_BUTTON_RIGHT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_handle_shove_or_dash()
				return

	if event.is_action_pressed("interact"):
		_on_attack_input()


func _on_contextual_action() -> void:
	if _phase == BossPhase.GAME_OVER:
		_retry_boss()
	else:
		_on_attack_input()


func _on_attack_input() -> void:
	if _phase == BossPhase.QTE_GRAB:
		_qte_player_pct = minf(100.0, _qte_player_pct + 12.0)
		hud.update_qte_meter(_qte_player_pct, _qte_police_pct)
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_beep(620.0, 780.0)
		if _qte_player_pct >= 100.0:
			_resolve_qte(true)
		return

	if _phase != BossPhase.FIGHTING or _punch_cooldown > 0.0:
		return

	var b: BodySystem = GameState.body
	var cd_mult: float = b.get_melee_cooldown_multiplier() if b != null else 1.0
	var dmg_mult: float = b.get_melee_damage_multiplier() if b != null else 1.0
	var target_zone: int = b.target_zone if b != null else BodySystem.TargetZone.TORSO
	var stam_cost: float = 10.0 if target_zone == BodySystem.TargetZone.HEAD else 7.0
	if b != null:
		b.spend_stamina(stam_cost)

	_punch_cooldown = 0.28 * cd_mult
	_punch_count += 1
	hud.trigger_punch(_punch_count % 2 == 1)

	var max_reach: float = 3.25 if target_zone == BodySystem.TargetZone.HEAD else MELEE_RANGE
	var sm: Node = get_node_or_null("/root/SoundManager")
	if _is_player_in_melee_range(max_reach):
		if sm != null:
			sm.play_hurt()
		var base_dmg: float = 13.0 * dmg_mult
		var push_dist: float = 0.85
		if target_zone == BodySystem.TargetZone.HEAD:
			base_dmg *= 1.42
			_boss_stagger = 0.55
			push_dist = 1.15
			hud.spawn_glitch_text("CRÍTICO CABEZA!", Color("#00ff47"))
		elif target_zone == BodySystem.TargetZone.ARMS:
			base_dmg *= 0.88
			_essel_arms_hp = maxf(0.0, _essel_arms_hp - 28.0)
			if _lunge_windup > 0.0:
				_lunge_windup = 0.0
				_boss_stagger = 0.65
				hud.show_body_toast("¡EMBESTIDA CORTADA!", Color("#00ff47"))
			elif _essel_arms_hp <= 50.0:
				hud.show_body_toast("ESSEL: BRAZOS DEBILITADOS", Color("#f2d149"))
			_boss_stagger = maxf(_boss_stagger, 0.35)
		elif target_zone == BodySystem.TargetZone.LEGS:
			base_dmg *= 0.88
			_essel_legs_hp = maxf(0.0, _essel_legs_hp - 30.0)
			_boss_stagger = maxf(_boss_stagger, 0.38)
			if _essel_legs_hp <= 55.0:
				hud.show_body_toast("ESSEL: ¡PIERNAS COJAS!", Color("#00ff47"))
		else:
			_boss_stagger = 0.35

		GameState.boss_hp -= base_dmg
		_boss_flash_timer = 0.14
		_set_boss_tint(Color(1.0, 0.85, 0.85), Color(1.0, 0.25, 0.25))

		var push: Vector3 = (boss_node.global_position - player.global_position)
		push.y = 0.0
		if push.length_squared() > 0.01:
			boss_node.global_position += push.normalized() * push_dist
			_clamp_boss_to_arena()

		hud.spawn_glitch_text("NO ERES REAL" if _punch_count % 2 == 1 else "TODO ES IA", Color("#00ff47"))
		_sync_boss_hud()

		if GameState.boss_hp <= 0.0:
			_trigger_victory()
			return
		if not _qte_triggered and GameState.boss_hp <= 50.0:
			_start_qte_grab()
	else:
		if sm != null:
			sm.play_step()


func _update_fighting(delta: float) -> void:
	if _punch_cooldown > 0.0:
		_punch_cooldown -= delta
	if _shove_cooldown > 0.0:
		_shove_cooldown -= delta
	if _player_invuln > 0.0:
		_player_invuln -= delta
	if _boss_stagger > 0.0:
		_boss_stagger -= delta

	var p_pos: Vector3 = player.global_position
	var b_pos: Vector3 = boss_node.global_position
	var target_xz := Vector3(p_pos.x, b_pos.y, p_pos.z)
	var dist: float = b_pos.distance_to(target_xz)
	if dist > 0.05:
		boss_node.look_at(target_xz, Vector3.UP)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.set_demon_voice_proximity(clampf(1.0 - (dist - 1.5) / 10.0, 0.0, 1.0))

	if _is_player_in_melee_range():
		hud.show_action_prompt("[CLIC / E] ¡GOLPEAR A ESSEL!", true)
	else:
		hud.hide_action_prompt()

	_update_projectiles(delta)

	if _boss_stagger > 0.0:
		return

	if _lunge_windup > 0.0:
		_lunge_windup -= delta
		boss_node.rotation.z = sin(_elapsed * 32.0) * 0.12
		weapon_anchor.rotation.x = lerpf(weapon_anchor.rotation.x, 0.85, clampf(delta * 10.0, 0.0, 1.0))
		if _lunge_windup <= 0.0:
			_lunge_active = 0.52
			var d := (target_xz - boss_node.global_position)
			d.y = 0.0
			_lunge_dir = d.normalized() if d.length_squared() > 0.01 else Vector3.BACK
		return

	var legs_crippled: bool = _essel_legs_hp <= 55.0
	var arms_crippled: bool = _essel_arms_hp <= 50.0
	var speed_factor: float = 0.58 if legs_crippled else 1.0

	if _lunge_active > 0.0:
		_lunge_active -= delta
		weapon_anchor.rotation.x = lerpf(weapon_anchor.rotation.x, -1.25, clampf(delta * 18.0, 0.0, 1.0))
		boss_node.global_position += _lunge_dir * (8.5 * speed_factor * delta)
		_clamp_boss_to_arena()
		if boss_node.global_position.distance_to(target_xz) <= 1.55:
			_damage_player("ESSEL", "\"¡NO ESCAPARÁS DE TUS PROPIOS OJOS!\"", true)
			_lunge_active = 0.0
			_boss_stagger = 0.7
		return

	var move_spd: float = (4.25 if _enraged else 3.35) * speed_factor
	if dist > 1.85:
		var dir: Vector3 = (target_xz - b_pos).normalized()
		boss_node.global_position += dir * (move_spd * delta)
		_clamp_boss_to_arena()
	elif dist <= 1.45:
		_damage_player("ESSEL", "\"¡MÍRAME! ¡SOY LO QUE CREASTE!\"", false)

	boss_node.position.y = absf(sin(_elapsed * 6.5)) * 0.18
	weapon_anchor.rotation.x = lerpf(weapon_anchor.rotation.x, sin(_elapsed * 4.5) * 0.18, clampf(delta * 8.0, 0.0, 1.0))

	_orb_cooldown -= delta
	if _orb_cooldown <= 0.0:
		_orb_cooldown = (1.85 if _enraged else 2.55) * (1.35 if arms_crippled else 1.0)
		_spawn_orb(target_xz)

	_lunge_cooldown -= delta
	if _lunge_cooldown <= 0.0 and dist > 3.5:
		_lunge_cooldown = 4.8 if _enraged else 6.6
		_lunge_windup = 0.65
		_set_boss_tint(Color(1.0, 0.35, 0.25), Color(1.0, 0.2, 0.2))
		hud.spawn_glitch_text("¡ESQUIVA!", Color("#ff4d5a"))
		if sm != null:
			sm.play_demon_burst(DEMON_VOICE_STREAM, 0.5)


func _spawn_orb(target_xz: Vector3) -> void:
	var spawn_pos: Vector3 = boss_node.global_position + Vector3(0.0, 1.65, 0.0)
	var aim_pos := Vector3(target_xz.x, 1.35, target_xz.z)
	var dir: Vector3 = (aim_pos - spawn_pos).normalized()
	var mesh_inst := orb_template.duplicate() as MeshInstance3D
	mesh_inst.visible = true
	projectiles_node.add_child(mesh_inst)
	mesh_inst.global_position = spawn_pos
	_orbs.append({"node": mesh_inst, "vel": dir * ORB_SPEED, "life": 3.5, "reflected": false})


func _update_projectiles(delta: float) -> void:
	var p_head: Vector3 = player.global_position + Vector3(0.0, 1.3, 0.0)
	var b_chest: Vector3 = boss_node.global_position + Vector3(0.0, 1.65, 0.0)
	for i: int in range(_orbs.size() - 1, -1, -1):
		var orb: Dictionary = _orbs[i]
		var node: MeshInstance3D = orb["node"]
		var vel: Vector3 = orb["vel"]
		var is_reflected: bool = bool(orb.get("reflected", false))
		orb["life"] = float(orb["life"]) - delta
		node.global_position += vel * delta

		var pos: Vector3 = node.global_position
		var hit_obstacle: bool = absf(pos.x) >= ARENA_LIMIT or absf(pos.z) >= ARENA_LIMIT
		if not hit_obstacle:
			for p: Vector2 in PILLAR_COORDS:
				if absf(pos.x - p.x) <= PILLAR_HALF_SIZE and absf(pos.z - p.y) <= PILLAR_HALF_SIZE:
					hit_obstacle = true
					break

		if is_reflected and pos.distance_to(b_chest) <= 1.35:
			GameState.boss_hp -= 12.0
			_boss_stagger = maxf(_boss_stagger, 0.55)
			_boss_flash_timer = 0.14
			_set_boss_tint(Color(1.0, 0.85, 0.85), Color(1.0, 0.25, 0.25))
			_sync_boss_hud()
			hud.show_body_toast("¡PARRY AL ORBE!", Color("#00ff47"))
			node.queue_free()
			_orbs.remove_at(i)
			if GameState.boss_hp <= 0.0:
				_trigger_victory()
				return
			elif not _qte_triggered and GameState.boss_hp <= 50.0:
				_start_qte_grab()
			continue

		if not is_reflected and pos.distance_to(p_head) <= ORB_HIT_RADIUS:
			if player.is_dashing_invuln():
				hud.show_body_toast("¡ESQUIVADO!", Color("#00ff47"))
				node.queue_free()
				_orbs.remove_at(i)
				continue
			_damage_player("ESSEL", "\"2, 2, 2... ¡SIENTE EL IMPACTO!\"", false)
			node.queue_free()
			_orbs.remove_at(i)
		elif hit_obstacle or float(orb["life"]) <= 0.0:
			node.queue_free()
			_orbs.remove_at(i)


func _clear_projectiles() -> void:
	for orb: Dictionary in _orbs:
		var node: MeshInstance3D = orb["node"]
		if is_instance_valid(node):
			node.queue_free()
	_orbs.clear()


func _start_qte_grab() -> void:
	_qte_triggered = true
	_enraged = true
	_phase = BossPhase.QTE_GRAB
	_clear_projectiles()
	hud.hide_action_prompt()
	player.set_static_mode(true, true)
	hud.set_hands_mode("alucinando")
	hud.set_hands_motion(0.0, 0.0, 0.85)
	GameState.trip_intensity = 0.72
	_qte_player_pct = 20.0
	_qte_police_pct = 15.0

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_demon_burst(DEMON_VOICE_STREAM, 2.0)

	hud.spawn_glitch_text("ESSEL = ANGELA", Color("#ff4d5a"))
	hud.set_subtitle("Aioria Mujer", "\"¡Patrick, basta! ¡Angela no es un demonio! ¡Voy a llamar a la policía!\"", true)
	hud.show_qte_meter("¡FORCEJEA PARA SOLTARTE! [E] / [ESPACIO] / [CLIC]", true)
	hud.update_qte_meter(_qte_player_pct, _qte_police_pct)
	hud.qte_police_label.text = "AIORIA LLAMANDO A LA POLICÍA: %d%%" % int(_qte_police_pct)


func _update_qte(delta: float) -> void:
	_qte_player_pct = maxf(0.0, _qte_player_pct - 14.0 * delta)
	_qte_police_pct = minf(100.0, _qte_police_pct + 11.5 * delta)
	hud.update_qte_meter(_qte_player_pct, _qte_police_pct)
	hud.qte_police_label.text = "AIORIA LLAMANDO A LA POLICÍA: %d%%" % int(_qte_police_pct)
	if _qte_police_pct >= 100.0:
		_resolve_qte(false)


func _resolve_qte(won: bool) -> void:
	hud.hide_center_meter()
	_phase = BossPhase.FIGHTING
	player.set_static_mode(false)
	player.set_mouse_captured(true)
	hud.set_hands_mode("pelea_1")
	GameState.trip_intensity = 0.62

	if won:
		GameState.boss_hp = maxf(8.0, GameState.boss_hp - 14.0)
		_boss_stagger = 0.9
		_sync_boss_hud()
		hud.spawn_glitch_text("¡LIBERADO!", Color("#00ff47"))
		hud.set_subtitle("Patrick", "\"¡SUÉLTAME! ¡NO VAS A QUEDARTE CON MI CABEZA!\"", true)
	else:
		_damage_player("Aioria Mujer", "\"¡Ya marqué al 911! ¡No es un demonio, es Angela!\"")
		hud.set_subtitle("Patrick", "\"¿Angela...? ¡No, me mientes! ¡Solo es otro truco de Essel!\"", true)


func _damage_player(speaker: String, line: String, is_heavy: bool = false) -> void:
	if _player_invuln > 0.0 or _phase == BossPhase.VICTORY or _phase == BossPhase.GAME_OVER:
		return
	if player.is_dashing_invuln():
		hud.show_body_toast("¡ESQUIVADO!", Color("#00ff47"))
		return
	_player_invuln = 0.85

	var arms_weak: float = 0.68 if _essel_arms_hp <= 50.0 else 1.0
	if GameState.body != null:
		var brute: float = (22.0 if is_heavy else 14.0) * arms_weak
		var bleed: float = (1.6 if is_heavy else 0.9) * arms_weak
		var frac: float = (0.38 if is_heavy else 0.18) * arms_weak
		GameState.body.apply_random_limb_trauma(brute, bleed, frac, 13.0)
		if _phase == BossPhase.GAME_OVER or _phase == BossPhase.VICTORY:
			return
		_sync_player_hp_from_body()
	else:
		GameState.boss_player_hp -= 1
	_sync_boss_hud()
	hud.flash_damage()
	hud.set_subtitle(speaker, line, true)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()

	if GameState.boss_player_hp <= 0:
		_trigger_game_over()


func _trigger_victory() -> void:
	if _phase == BossPhase.VICTORY or _phase == BossPhase.GAME_OVER:
		return
	_phase = BossPhase.VICTORY
	if GameState.body != null:
		GameState.body.simulation_active = false
	GameState.unlock_ending(1)
	_clear_projectiles()
	hud.hide_action_prompt()
	hud.hide_center_meter()
	player.set_static_mode(true, true)
	hud.set_hands_mode("alucinando")
	hud.set_hands_motion(0.0, 0.0, 0.95)
	hud.set_screen_cracks(0.9)
	GameState.trip_intensity = 0.95
	hud.spawn_glitch_text("NO ERAN DEMONIOS", Color("#ff4d5a"))
	hud.spawn_glitch_text("SIRENAS...", Color("#00ff47"))

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()
		sm.stop_random_haunt_voices()
		sm.play_glass_shatter()
		sm.play_demon_burst(DEMON_VOICE_STREAM, 2.5)

	hud.set_subtitle("ESSEL", "\"NO PUEDES MATAR AL CÓDIGO... 2, 2, 2... ¡3, 3, 3...!\"", true)
	await get_tree().create_timer(1.5).timeout
	if not is_inside_tree():
		return

	if sm != null:
		sm.start_police_siren()
	boss_light.light_color = Color(0.25, 0.45, 1.0)
	boss_node.rotation.x = deg_to_rad(-70.0)
	boss_node.position.y = -0.35
	$EsselBoss/Nametag3D.display_name = "Angela (Sin demonio)"
	hud.spawn_glitch_text("ESSEL ERA ANGELA", Color("#00ff47"))
	hud.set_subtitle("Aioria Mujer", "\"¡No era un demonio, Patrick... era Angela! ¡Ya llegaron las patrullas y la ambulancia!\"", true)

	await get_tree().create_timer(2.3).timeout
	if not is_inside_tree():
		return

	await hud.fade_to_black(0.85)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT6_HOSPITAL_SCENE, 6)


func _trigger_game_over() -> void:
	if _phase == BossPhase.GAME_OVER or _phase == BossPhase.VICTORY:
		return
	_phase = BossPhase.GAME_OVER
	if GameState.body != null:
		GameState.body.simulation_active = false
	_clear_projectiles()
	hud.hide_action_prompt()
	hud.hide_center_meter()
	player.set_static_mode(true, false)
	hud.set_hands_mode("none")
	GameState.unlock_ending(4)
	GameState.trip_intensity = 0.95
	hud.spawn_glitch_text("ES COMÚN", Color("#ff4d5a"))
	hud.set_subtitle("ESSEL", "\"TU MENTE CEDIÓ. ES COMÚN... SEGUNDA OPORTUNIDAD...\"", true)

	await hud.fade_to_black(0.45)
	if not is_inside_tree():
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
	GameState.trip_intensity = 0.0
	arena_shell.visible = false
	boss_node.visible = false
	boss_light.visible = false
	if world_env.environment != null:
		world_env.environment.background_color = Color.BLACK
		world_env.environment.ambient_light_energy = 0.0
		world_env.environment.fog_enabled = false
	hud.fade_overlay.modulate.a = 0.0
	hud.set_boss_hud(false)
	hud.set_objective("FIN DEL JUEGO — FINAL 4/6 DESBLOQUEADO (ES COMÚN)", "[E] / [Espacio]: Reintentar | MENÚ: Salir")
	hud.show_action_prompt("[E] REINTENTAR JEFE FINAL", true)


func _is_player_in_melee_range(max_range: float = MELEE_RANGE) -> bool:
	var to_boss: Vector3 = boss_node.global_position - player.global_position
	var flat_dist: float = Vector2(to_boss.x, to_boss.z).length()
	if flat_dist > max_range:
		return false
	if flat_dist <= 2.4:
		return true
	var cam_fwd: Vector3 = -player.camera.global_transform.basis.z
	cam_fwd.y = 0.0
	var dir_xz := Vector3(to_boss.x, 0.0, to_boss.z).normalized()
	return cam_fwd.normalized().dot(dir_xz) >= 0.35


func _clamp_boss_to_arena() -> void:
	var min_clear: float = 1.32
	for p: Vector2 in PILLAR_COORDS:
		var dx: float = boss_node.global_position.x - p.x
		var dz: float = boss_node.global_position.z - p.y
		if absf(dx) < min_clear and absf(dz) < min_clear:
			if absf(dx) > absf(dz):
				boss_node.global_position.x = p.x + (min_clear if dx >= 0.0 else -min_clear)
			else:
				boss_node.global_position.z = p.y + (min_clear if dz >= 0.0 else -min_clear)
	boss_node.global_position.x = clampf(boss_node.global_position.x, -ARENA_LIMIT + 0.9, ARENA_LIMIT - 0.9)
	boss_node.global_position.z = clampf(boss_node.global_position.z, -ARENA_LIMIT + 0.9, ARENA_LIMIT - 0.9)


func _set_boss_tint(albedo: Color, emission_col: Color) -> void:
	var mat := boss_torso.get_surface_override_material(0) as StandardMaterial3D
	if mat != null:
		mat.albedo_color = albedo
		mat.emission = emission_col


func _sync_boss_hud() -> void:
	_sync_player_hp_from_body()
	var tags: PackedStringArray = []
	if _essel_legs_hp <= 55.0:
		tags.append("COJO")
	if _essel_arms_hp <= 50.0:
		tags.append("BRAZOS ROTOS")
	hud.set_boss_hud(true, GameState.boss_hp, GameState.boss_max_hp, GameState.boss_player_hp, GameState.boss_player_max_hp, ", ".join(tags))


func _sync_player_hp_from_body() -> void:
	if GameState.body == null:
		return
	var b: BodySystem = GameState.body
	if b.blood <= 0.0 or b.get_limb_ratio(BodySystem.Limb.HEAD) <= 0.0 or b.get_limb_ratio(BodySystem.Limb.TORSO) <= 0.0:
		GameState.boss_player_hp = 0
	else:
		var head_r: float = b.get_limb_ratio(BodySystem.Limb.HEAD)
		var torso_r: float = b.get_limb_ratio(BodySystem.Limb.TORSO)
		var score: float = minf(b.blood / 100.0, minf(head_r * 1.15, torso_r * 1.15))
		GameState.boss_player_hp = clampi(int(ceil(score * float(GameState.boss_player_max_hp))), 1, GameState.boss_player_max_hp)


func _handle_shove_or_dash() -> void:
	if _phase != BossPhase.FIGHTING or _shove_cooldown > 0.0:
		return
	var p_head: Vector3 = player.global_position + Vector3(0.0, 1.3, 0.0)
	for orb: Dictionary in _orbs:
		var node: MeshInstance3D = orb["node"]
		if is_instance_valid(node) and node.global_position.distance_to(p_head) <= 2.9:
			if GameState.body == null or GameState.body.spend_stamina(16.0):
				_shove_cooldown = 0.55
				var away: Vector3 = (boss_node.global_position + Vector3(0.0, 1.6, 0.0) - node.global_position).normalized()
				orb["vel"] = away * (ORB_SPEED * 1.25)
				orb["reflected"] = true
				hud.trigger_punch(false)
				hud.show_body_toast("¡ORBE DESVIADO!", Color("#00ff47"))
				var sm: Node = get_node_or_null("/root/SoundManager")
				if sm != null:
					sm.play_beep(760.0, 960.0)
				return

	var dist: float = boss_node.global_position.distance_to(player.global_position)
	if dist <= 3.1:
		if GameState.body == null or GameState.body.spend_stamina(20.0):
			_shove_cooldown = 1.0
			_boss_stagger = maxf(_boss_stagger, 0.9)
			var push: Vector3 = boss_node.global_position - player.global_position
			push.y = 0.0
			if push.length_squared() > 0.01:
				boss_node.global_position += push.normalized() * 1.85
				_clamp_boss_to_arena()
			hud.trigger_punch(true)
			hud.show_body_toast("¡EMPUJÓN A ESSEL!", Color("#00ff47"))
			var sm: Node = get_node_or_null("/root/SoundManager")
			if sm != null:
				sm.play_hurt()
			return

	if player.perform_dash():
		_shove_cooldown = 0.65


func _on_body_collapsed(_cause: String) -> void:
	if _phase == BossPhase.GAME_OVER or _phase == BossPhase.VICTORY:
		return
	GameState.boss_player_hp = 0
	_sync_boss_hud()
	_trigger_game_over()


func _on_player_stepped() -> void:
	if _phase == BossPhase.FIGHTING:
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_step()


func _retry_boss() -> void:
	if GameState.body != null:
		GameState.body.recover_for_retry()
	GameState.go_to_scene(GameState.ACT5_BOSS_SCENE, 5)


func _exit_tree() -> void:
	if GameState.body != null and GameState.body.collapsed.is_connected(_on_body_collapsed):
		GameState.body.collapsed.disconnect(_on_body_collapsed)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()


func _return_to_menu() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_menu()
