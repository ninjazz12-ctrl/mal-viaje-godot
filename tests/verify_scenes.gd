extends SceneTree
## Verificación headless de escenas, scripts tipados, SoundManager, HUD, Player, GameState y Acto 1.


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame
	print("=== INICIANDO VERIFICACIÓN MAL VIAJE ===")
	_test_game_state()
	_test_body_system()
	_test_sound_manager()
	_test_pixel_overlay()
	await _test_loading_screen()
	_test_scenes_instantiate()
	await _test_hud_and_player_behavior()
	await _test_act1_flow()
	print("=== VERIFICACIÓN COMPLETA: OK ===")
	quit(0)


func _test_game_state() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	assert(gs != null, "Autoload GameState debe existir en /root")
	assert(gs.current_act == 0)
	gs.trip_intensity = 1.8
	assert(is_equal_approx(gs.trip_intensity, 1.0), "trip_intensity debe acotarse a [0, 1]")
	gs.room_loop_count = -3
	assert(gs.room_loop_count == 1, "room_loop_count debe ser >= 1")
	gs.room_loop_count = 9
	assert(gs.room_loop_count == 4, "room_loop_count debe acotarse a MAX_ROOM_LOOPS")
	gs.boss_player_hp = -2
	assert(gs.boss_player_hp == 0, "boss_player_hp debe acotarse a >= 0")

	var backup := ConfigFile.new()
	var had_backup: bool = backup.load(gs.ENDINGS_SAVE_PATH) == OK
	gs.unlock_ending(3)
	assert(gs.is_ending_unlocked(3), "Final 3 debe marcarse como desbloqueado")
	gs.unlock_achievement("pizza_god")
	assert(gs.is_achievement_unlocked("pizza_god"), "Logro oculto pizza_god debe marcarse como desbloqueado")

	var gs_reload: Node = (load("res://scripts/game_state.gd") as GDScript).new()
	gs_reload.load_endings()
	assert(gs_reload.is_ending_unlocked(3), "Final 3 debe persistir en user://endings.cfg")
	assert(gs_reload.is_achievement_unlocked("pizza_god"), "Logro oculto pizza_god debe persistir en user://endings.cfg")
	gs_reload.free()

	if had_backup:
		backup.save(gs.ENDINGS_SAVE_PATH)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.ENDINGS_SAVE_PATH))
	gs.load_endings()
	if not had_backup:
		gs._unlocked_endings[3] = false
		gs._unlocked_achievements["pizza_god"] = false
	gs.reset_run_state()
	print("[OK] GameState, logros ocultos y persistencia user://endings.cfg")


func _test_body_system() -> void:
	var gs: Node = root.get_node("GameState")
	gs.reset_run_state()
	var b: BodySystem = gs.body
	assert(b != null, "GameState debe instanciar BodySystem")
	assert(is_equal_approx(b.blood, 100.0) and b.bandages == 1 and b.splints == 0 and b.painkillers == 0, "Debe iniciar con pocos botiquines tras el rebalanceo")
	assert(is_equal_approx(float(b.limbs[BodySystem.Limb.TORSO]["max_hp"]), 65.0) and is_equal_approx(float(b.limbs[BodySystem.Limb.HEAD]["max_hp"]), 45.0), "La vida base debe estar reducida")

	b.add_supplies(1, 1, 1)
	b.apply_trauma(BodySystem.Limb.LEFT_LEG, 38.0, 2.5, 1.0, 35.0)
	assert(b.is_limb_fractured(BodySystem.Limb.LEFT_LEG), "Trauma fuerte en pierna debe causar fractura")
	assert(b.is_limb_bleeding(BodySystem.Limb.LEFT_LEG), "Debe registrar sangrado activo")
	assert(b.get_move_speed_multiplier() < 0.7, "Pierna fracturada debe ralentizar movimiento")

	var res_band: Dictionary = b.use_bandage()
	assert(bool(res_band["ok"]) and b.bandages == 1 and not b.is_limb_bleeding(BodySystem.Limb.LEFT_LEG), "Venda debe frenar sangrado")
	var res_splint: Dictionary = b.use_splint()
	assert(bool(res_splint["ok"]) and b.splints == 0 and b.is_limb_splinted(BodySystem.Limb.LEFT_LEG), "Férula debe entablillar pierna")
	assert(b.get_move_speed_multiplier() > 0.7, "Férula debe recuperar movilidad")
	var res_pk: Dictionary = b.use_painkiller()
	assert(bool(res_pk["ok"]) and b.painkillers == 0 and b.pain < 20.0, "Calmante debe bajar dolor")

	gs.has_gatorade = true
	b.spend_stamina(60.0)
	var res_gat: Dictionary = b.use_gatorade(gs)
	assert(bool(res_gat["ok"]) and not gs.has_gatorade and b.stamina > 70.0, "Gatorade debe restaurar estamina")
	assert(b.cycle_target_zone() == BodySystem.TargetZone.ARMS, "cycle_target_zone debe rotar zonas")
	b.reset_body()
	assert(b.is_healthy(), "Cuerpo reseteado debe estar sano")
	b.apply_trauma(BodySystem.Limb.RIGHT_ARM, 16.0, 2.0, 0.0, 15.0)
	assert(not b.is_healthy() and bool(b.smart_heal(gs)["ok"]) and b.bandages == 0, "smart_heal debe curar la herida más urgente con una tecla")
	gs.reset_run_state()
	print("[OK] BodySystem anatómico (fracturas, sangrado, vendas, férulas, Gatorade y zonas) verificado")


func _test_sound_manager() -> void:
	var sm: Node = root.get_node_or_null("SoundManager")
	assert(sm != null, "Autoload SoundManager debe existir en /root")
	sm.start_bus_engine()
	sm.start_street_ambient()
	sm.start_backrooms_buzz(0.35)
	sm.start_police_siren()
	sm.start_hospital_ekg()
	sm.play_beep()
	sm.play_step()
	sm.play_hurt()
	sm.play_phone_ring()
	sm.play_glass_shatter()
	for v_path: String in [
		"res://assets/audio/voces/primer_lsd/dos.mp3",
		"res://assets/audio/voces/primer_lsd/tres.mp3",
		"res://assets/audio/voces/primer_lsd/Es comun.mp3",
		"res://assets/audio/voces/primer_lsd/segunda oportunidad.mp3",
		"res://assets/audio/voces/segundo_lsd/segundo_lsd.mp3"
	]:
		var s := load(v_path) as AudioStream
		assert(s != null, "Debe cargar audio: %s" % v_path)
		print("  Voz cargada: %s (%.2fs)" % [v_path.get_file(), s.get_length()])
	sm.set_voice_distortion(0.6, 1.5)
	assert(AudioServer.get_bus_index(&"Voice") != -1, "Debe existir el bus de audio Voice")
	sm.set_voice_distortion(0.0)
	var demon_stream := load("res://assets/audio/demon voice/demon_voice.wav") as AudioStream
	assert(demon_stream != null, "Debe cargar demon_voice.wav")
	print("  Voz demonio cargada: demon_voice.wav (%.2fs)" % demon_stream.get_length())
	assert(AudioServer.get_bus_index(&"DemonVoice") != -1, "Debe existir el bus de audio DemonVoice")
	sm.start_demon_voice_loop(demon_stream, -2.0)
	sm.set_demon_voice_proximity(0.8)
	sm.stop_demon_voice()
	assert(sm.HAUNT_VOICE_STREAMS.size() == 8, "SoundManager debe cargar los 8 audios random de otras voces")
	sm.start_random_haunt_voices(2.0, 4.0, -4.0, 0.5)
	sm.play_random_haunt_voice()
	assert(sm._haunt_active and sm._haunt_player.stream != null, "Debe reproducir un audio random tras el Acto 3")
	sm.stop_random_haunt_voices()
	assert(sm.SHOTGUN_BLAST_STREAM != null and sm.SHOTGUN_PUMP_STREAM != null, "Debe cargar sonidos reales de escopeta Mossberg")
	sm.play_weapon_shot("shotgun")
	sm.play_shotgun_pump()
	assert(sm._weapon_player.playing and sm._pump_player.playing, "Disparo y recarga de escopeta deben reproducirse")
	assert(sm.toggle_mute() == true)
	assert(sm.toggle_mute() == false)
	sm.stop_loops()
	print("[OK] SoundManager procedural")


func _test_pixel_overlay() -> void:
	var po: CanvasLayer = root.get_node_or_null("PixelOverlay") as CanvasLayer
	assert(po != null, "Autoload PixelOverlay debe existir en /root")
	assert(po.layer == 8, "PixelOverlay debe quedar por debajo del texto del HUD (layer 10)")
	var rect: ColorRect = po.get_node_or_null("PixelRect") as ColorRect
	assert(rect != null and rect.mouse_filter == Control.MOUSE_FILTER_IGNORE, "PixelRect no debe bloquear clics")
	var mat := rect.material as ShaderMaterial
	assert(mat != null and mat.shader != null, "PixelRect debe tener ShaderMaterial válido")
	print("[OK] PixelOverlay global verificado (layer=%d, target_vertical_res=%s)" % [po.layer, str(mat.get_shader_parameter("target_vertical_res"))])

	var gs: Node = root.get_node("GameState")
	var had_cfg: bool = FileAccess.file_exists(gs.SETTINGS_SAVE_PATH)
	var prev_cfg := ConfigFile.new()
	if had_cfg:
		prev_cfg.load(gs.SETTINGS_SAVE_PATH)
	var prev_px: bool = gs.pixel_enabled
	var prev_px_idx: int = gs.pixel_res_index
	var prev_low: bool = gs.low_spec_mode
	gs.pixel_enabled = false
	gs.pixel_res_index = 2
	gs.low_spec_mode = true
	gs.apply_settings(false)
	assert(mat.get_shader_parameter("enabled") == false and not rect.visible, "Options/GameState debe poder desactivar pixelado y ocultar PixelRect")
	assert(is_equal_approx(float(mat.get_shader_parameter("target_vertical_res")), 360.0), "Nivel pixelado debe actualizar shader")
	assert(root.mesh_lod_threshold >= 5.0, "Modo PC Baja debe subir mesh_lod_threshold para reducir polígonos")
	gs.pixel_enabled = prev_px
	gs.pixel_res_index = prev_px_idx
	gs.low_spec_mode = prev_low
	gs.apply_settings(false)
	if had_cfg:
		prev_cfg.save(gs.SETTINGS_SAVE_PATH)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.SETTINGS_SAVE_PATH))


func _test_loading_screen() -> void:
	var ls: CanvasLayer = root.get_node_or_null("LoadingScreen") as CanvasLayer
	assert(ls != null, "Autoload LoadingScreen debe existir en /root")
	assert(ls.layer == 100, "LoadingScreen debe renderizarse por encima del HUD y PixelOverlay")
	ls.begin_loading(root.get_node("GameState").ACT3_ROOM_SCENE)
	assert(ls.visible and ls.act_title_label.text.contains("ACTO 3"), "LoadingScreen debe mostrar título del acto")
	ls.update_load_progress(0.55)
	ls._process(0.4)
	assert(ls.progress_bar.value > 0.0 and not ls.eta_label.text.is_empty(), "LoadingScreen debe actualizar barra y ETA")
	ls.set_finalizing()
	await ls.finish_loading(0.0)
	assert(not ls.visible, "LoadingScreen debe ocultarse al finalizar")
	print("[OK] LoadingScreen animado y ETA verificados")


func _test_scenes_instantiate() -> void:
	var scene_paths: Array[String] = [
		"res://scenes/ui/hud.tscn",
		"res://scenes/ui/options_menu.tscn",
		"res://scenes/ui/pixel_overlay.tscn",
		"res://scenes/ui/loading_screen.tscn",
		"res://scenes/ui/nametag_3d.tscn",
		"res://scenes/player/player.tscn",
		"res://scenes/main_menu.tscn",
		"res://scenes/acts/prologue_day1.tscn",
		"res://scenes/acts/prologue_day2.tscn",
		"res://scenes/acts/act1_bus.tscn",
		"res://scenes/acts/act1_streets.tscn",
		"res://scenes/acts/act2_house.tscn",
		"res://scenes/acts/act2_5_containment.tscn",
		"res://scenes/acts/act3_room.tscn",
		"res://scenes/acts/act4_backrooms.tscn",
		"res://scenes/acts/act4_eyes_room.tscn",
		"res://scenes/acts/act5_boss.tscn",
		"res://scenes/acts/act6_hospital.tscn",
		"res://scenes/acts/act7_doom_streets.tscn",
		"res://scenes/acts/act8_final_room.tscn"
	]
	for path: String in scene_paths:
		var packed := load(path) as PackedScene
		assert(packed != null, "Fallo al cargar escena: %s" % path)
		var inst := packed.instantiate()
		assert(inst != null, "Fallo al instanciar escena: %s" % path)
		inst.free()
		print("[OK] Escena válida: %s" % path)


func _test_hud_and_player_behavior() -> void:
	var hud: CanvasLayer = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	root.add_child(hud)
	await process_frame

	assert(hud.get_node_or_null("TopBar/ObjectivePanel") == null, "ObjectivePanel debe haberse quitado del HUD")
	assert(hud.get_node_or_null("TopBar/AudioButton") == null, "AudioButton debe haberse quitado del HUD")
	assert(hud.options_button != null and hud.options_menu != null, "HUD debe incluir OptionsButton y OptionsMenu")
	assert(hud.anatomy_panel != null and not hud.anatomy_panel.visible, "AnatomyPanel debe ocultarse automáticamente cuando está sano o sin simulación")
	var gs_hud: Node = root.get_node("GameState")
	gs_hud.body.simulation_active = true
	gs_hud.body.apply_trauma(BodySystem.Limb.TORSO, 25.0, 2.0, 0.0, 25.0)
	assert(hud.anatomy_panel.visible, "AnatomyPanel debe aparecer al recibir daño o sangrado")
	gs_hud.reset_run_state()
	gs_hud.body.simulation_active = false
	hud.set_subtitle("Patrick", "Prueba de subtítulo", false)
	assert(hud.subtitle_panel.visible, "SubtitlePanel debe ser visible")
	hud.show_balance_meter()
	hud.update_balance_meter(0.5)
	assert(hud.center_meter.visible and hud.balance_track.visible, "Medidor de equilibrio debe mostrarse")
	hud.show_qte_meter("QTE", true)
	hud.update_qte_meter(45.0, 30.0)
	assert(hud.qte_player_bar.visible and hud.qte_police_bar.visible, "Barras QTE deben mostrarse")
	hud.set_boss_hud(true, 60.0, 100.0, 4, 6)
	assert(hud.boss_panel.visible and int(hud.boss_hp_bar.value) == 60 and int(hud.player_hp_bar.value) == 4, "Panel de Boss debe mostrar vida de ESSEL y Patrick")
	hud.set_boss_hud(false)
	hud.set_phone_corrupted(true)
	hud.set_screen_cracks(0.85)
	assert(is_equal_approx(hud.crack_overlay.modulate.a, 0.85), "CrackOverlay debe reflejar opacidad")
	for h_mode: String in ["walk", "gatorade", "pizzas_3", "pizzas_2", "phone", "alucinando", "pelea_1", "pelea_2"]:
		hud.set_hands_mode(h_mode)
		assert(hud.hands_layer.visible and hud.hands_texture.texture != null, "Debe cargar sprite de manos: %s" % h_mode)
	hud.set_hands_mode("none")
	hud.spawn_glitch_text("TODO ES IA", Color("#00ff7f"))

	var all_read_flag: Array[bool] = [false]
	hud.all_phone_messages_read.connect(func() -> void: all_read_flag[0] = true)
	hud.show_phone([
		{"sender": "Hermanos", "text": "Msg 1"},
		{"sender": "Novia", "text": "Msg 2"},
		{"sender": "Angela", "text": "Msg 3"}
	])
	assert(hud.phone_list.get_child_count() == 3, "Debe renderizar 3 tarjetas de mensaje")
	for i: int in 3:
		hud._on_phone_card_clicked(i)
	assert(all_read_flag[0], "Debe emitir all_phone_messages_read al leer los 3 mensajes")

	var player: CharacterBody3D = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	root.add_child(player)
	await process_frame
	player.set_static_mode(true, true)
	assert(player.static_mode and player.collision_shape.disabled, "Modo estático debe desactivar colisión")
	player.set_static_mode(false)
	assert(not player.static_mode and not player.collision_shape.disabled, "Modo FPS debe reactivar colisión")
	assert(player.get_hand_anchor() != null, "HandAnchor debe existir")

	player.queue_free()
	hud.queue_free()
	await process_frame
	print("[OK] HUD y Player verificados")


func _test_act1_flow() -> void:
	var gs: Node = root.get_node("GameState")
	var had_backup_act1: bool = FileAccess.file_exists(gs.ENDINGS_SAVE_PATH)
	var prev_cfg_act1 := ConfigFile.new()
	if had_backup_act1:
		prev_cfg_act1.load(gs.ENDINGS_SAVE_PATH)
	var prev_end5: bool = gs.is_ending_unlocked(5)
	var prev_end6: bool = gs.is_ending_unlocked(6)

	# Prueba Día 1: Casa de Angela -> agua, comida, cargar teléfono, hablar con Angela y salir con hermanos.
	var day1: Node3D = (load("res://scenes/acts/prologue_day1.tscn") as PackedScene).instantiate()
	root.add_child(day1)
	await process_frame
	assert(day1.get_node_or_null("AngelaNpc/AngelaModel") != null, "Día 1 debe mostrar a Angela en su casa")
	day1._zones.assign(["water"])
	day1._on_contextual_action()
	day1._zones.assign(["food"])
	day1._on_contextual_action()
	day1._zones.assign(["charger"])
	day1._on_contextual_action()
	assert(day1._has_water and day1._has_food and day1._has_charged and day1._stage == day1.Day1Stage.TALK_ANGELA, "Día 1 debe desbloquear la charla tras agua, comida y cargar teléfono")
	for _t: int in day1.TALK_BEATS.size() + 1:
		day1._zones.assign(["talk"])
		day1._on_contextual_action()
	assert(day1._stage == day1.Day1Stage.READY_TO_LEAVE and day1.exit_nametag.visible, "Tras hablar con Angela debe desbloquear salir con los hermanos")
	day1.queue_free()
	await process_frame

	# Prueba Día 2: Centro Comercial -> Arcade -> Laser Tag -> Parque LSD -> Comprar más LSD -> Bus Gran Vía.
	var day2: Node3D = (load("res://scenes/acts/prologue_day2.tscn") as PackedScene).instantiate()
	root.add_child(day2)
	await process_frame
	assert(day2._targets_meta.size() >= 4, "Día 2 Laser Tag debe incluir amigos y otra gente")
	day2._near_tag = "arcade"
	day2._on_contextual_action()
	assert(day2._stage == day2.Day2Stage.ARCADE_PLAYING, "Debe iniciar minijuego Arcade")
	day2._finish_arcade_to_lasertag()
	var wait_steps: int = 0
	while (day2._stage != day2.Day2Stage.LASER_TAG or day2._transitioning) and wait_steps < 20:
		await day2.get_tree().create_timer(0.2).timeout
		wait_steps += 1
	assert(day2._stage == day2.Day2Stage.LASER_TAG, "Después del Arcade debe pasar al Laser Tag antes del LSD")
	for entry: Dictionary in day2._targets_meta:
		var t_node: Node3D = entry["node"]
		day2.player.global_position = t_node.global_position + Vector3(0.0, 0.1, 4.0)
		day2.player.look_at(Vector3(t_node.global_position.x, day2.player.global_position.y, t_node.global_position.z), Vector3.UP)
		day2.player.camera.rotation.x = -0.14
		day2._laser_cd = 0.0
		day2._fire_laser_tag()
		if day2._stage != day2.Day2Stage.LASER_TAG or day2._transitioning:
			break
	assert(day2._laser_score >= 3, "Laser Tag debe registrar disparos a jugadores")
	day2._stage = day2.Day2Stage.PARK_FIRST_LSD
	day2._transitioning = false
	day2._near_tag = "park_lsd"
	day2._on_contextual_action()
	assert(day2._stage == day2.Day2Stage.PARK_BUY_MORE_LSD and day2.buy_lsd_area.visible, "Tras primer LSD en el parque debe cambiar de camino para comprar más")
	day2._near_tag = "buy_lsd"
	day2._on_contextual_action()
	assert(day2._stage == day2.Day2Stage.PARK_TO_BUS and day2.bus_area.visible, "Tras comprar más LSD debe habilitar salida hacia Gran Vía")
	assert(day2.get_node_or_null("ZonePark/EnviroParque") != null and day2.get_node_or_null("ZonePark/EnviroForest") != null, "Día 2 Parque debe incluir los nuevos modelos parque.glb y forest.glb")
	assert(day2.get_node_or_null("ZonePark/ParkFriends/AngelaPark") != null and day2.get_node_or_null("ZonePark/ParkFriends/JustinPark") != null, "Día 2 Parque debe mostrar a Angela, Aioria y Justin")
	await physics_frame
	await physics_frame
	var space_park: PhysicsDirectSpaceState3D = day2.get_world_3d().direct_space_state
	var hit_park: Dictionary = space_park.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(108.5, 2.0, -0.2), Vector3(108.5, -2.0, -0.2)))
	assert(not hit_park.is_empty() and absf(float((hit_park["position"] as Vector3).y)) < 0.35, "El jugador en el parque debe quedar pisando la plaza real y con colisión sólida")
	var hit_clear: Dictionary = space_park.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(108.5, 1.3, -0.2), Vector3(114.8, 1.3, -0.2)))
	assert(hit_clear.is_empty(), "Camino visual/caminable entre spawn del parque y el primer LSD debe estar despejado")
	for probe_pos: Vector3 in [Vector3(114.8, 2.0, -0.2), Vector3(124.5, 2.0, -0.8), Vector3(134.5, 2.0, -2.5), Vector3(143.0, 2.0, -8.5)]:
		var h_path: Dictionary = space_park.intersect_ray(PhysicsRayQueryParameters3D.create(probe_pos, probe_pos + Vector3(0.0, -4.5, 0.0)))
		assert(not h_path.is_empty() and float((h_path["position"] as Vector3).y) > -2.0, "Ruta parque->escaleras->desvío->bus debe tener suelo sólido en %s" % str(probe_pos))
	# Verificar movimiento físico real en ZonePark sin quedarse congelado en colisiones.
	day2._stage = day2.Day2Stage.PARK_FIRST_LSD
	day2.player.global_position = Vector3(108.5, 0.25, -0.2)
	day2.player.rotation.y = -PI * 0.5
	day2._transitioning = false
	for _i: int in 8:
		await physics_frame
	var park_x0: float = day2.player.global_position.x
	Input.action_press("move_forward")
	for _i: int in 35:
		await physics_frame
	Input.action_release("move_forward")
	assert(day2.player.global_position.x - park_x0 > 1.2, "En ZonePark el jugador debe caminar libremente hacia +X sin congelarse (dx=%.2f)" % (day2.player.global_position.x - park_x0))
	day2.queue_free()
	await process_frame

	var bus: Node3D = (load("res://scenes/acts/act1_bus.tscn") as PackedScene).instantiate()
	root.add_child(bus)
	await process_frame
	assert(bus.player.static_mode, "En el bus Player debe estar en modo estático")
	assert(bus.get_node_or_null("OutsideStreets/GranViaLoop0") != null and bus.get_node_or_null("OutsideStreets/GranViaLoop0/GranViaNew0L") != null, "En el bus debe repetirse Gran Vía y los nuevos bloques exteriores")
	assert(not bus.hud.phone_panel.visible, "En el bus el teléfono empieza guardado hasta pulsar E")
	bus._pull_out_phone()
	assert(bus.hud.phone_panel.visible, "Al sacar el teléfono debe mostrarse en el HUD")
	bus._activate_bus_exit()
	assert(not bus.player.static_mode and bus.player.head_bob_enabled, "Al detenerse el bus, Patrick debe levantarse para caminar a la salida")
	assert(bus.bus_exit_area.monitoring, "La puerta de salida del bus debe activarse")
	bus.queue_free()
	await process_frame

	var streets: Node3D = (load("res://scenes/acts/act1_streets.tscn") as PackedScene).instantiate()
	root.add_child(streets)
	await process_frame
	assert(not streets.player.static_mode and streets.player.head_bob_enabled, "En las calles Player debe caminar con head-bobbing")
	assert(streets.get_node_or_null("StreetGeometry/EnviroGranVia") != null, "Acto 1 Calles debe cargar EnviroGranVia")
	assert(streets.get_node_or_null("StreetGeometry/EnviroGranViaNorth") != null and streets.get_node_or_null("StreetGeometry/EnviroGranViaSouth") != null, "Acto 1 Calles debe repetir EnviroGranVia hacia ambos lados")
	assert(streets.get_node_or_null("StreetGeometry/EnviroGranViaNewWest0") != null and streets.get_node_or_null("StreetGeometry/EnviroCaminoAioria") != null, "Acto 1 Calles debe integrar gran_via_new.glb y camino_aioria.glb")
	assert(streets.get_node_or_null("NightBusParked") != null and streets.get_node_or_null("BusReturnArea") != null, "Acto 1 Calles debe mostrar el autobús estacionado para regresar")
	streets._collect_gatorade()
	assert(gs.has_gatorade, "Gatorade debe quedar registrado en GameState")
	assert(streets.hud.item_badge.visible, "El sprite del Gatorade debe mostrarse en el HUD al recogerlo")
	streets._collect_pizzas()
	assert(gs.pizzas_carried == 3, "Deben recogerse 3 pizzas")
	assert(not streets.player.strafe_enabled, "Strafe se desactiva para equilibrar pizzas con A/D")
	streets.player.global_position.z = -32.0
	var diff_early: float = streets.get_balance_difficulty()
	streets.player.global_position.z = -56.0
	var diff_late: float = streets.get_balance_difficulty()
	assert(diff_late > diff_early * 8.0, "La dificultad del equilibrio debe escalar drásticamente hacia el final")
	streets._balance = 0.0
	streets._balance_vel = 0.0
	streets._physics_process(0.016)
	assert(not streets._pizza_dropped and root.get_node("GameState").pizzas_carried == 3, "Si el jugador mantiene el centro no debe caerse la pizza por posición Z")
	streets._collect_medkit()
	assert(gs.body.bandages == 2, "Botiquín en calles debe dar solo 1 venda extra (menos curas)")
	assert(streets.DROP_BALANCE_LIMIT <= 0.50 and streets.DROP_BALANCE_LIMIT > streets.SAFE_BALANCE_LIMIT, "El margen fuera del rectángulo verde debe ser estrecho")
	assert(streets.hud._balance_danger_left != null and streets.hud._balance_danger_right != null, "La barra de equilibrio debe mostrar zonas rojas de caída junto al rectángulo verde")
	streets._balance = streets.DROP_BALANCE_LIMIT + 0.01
	streets._physics_process(0.016)
	assert(streets._pizza_dropped and gs.pizzas_carried == 2, "Al salirse apenas del rectángulo verde hasta el umbral debe caer la pizza")
	assert(streets.fallen_pizza.visible, "La pizza caída debe aparecer en la calle")
	assert(streets.player.strafe_enabled, "Strafe debe reactivarse tras caer la pizza")
	streets._on_bus_return_entered(streets.player)
	assert(streets._in_bus_return_zone, "Entrar a BusReturnArea debe habilitar volver al autobús")
	streets._return_to_bus_good_ending()
	await streets.get_tree().create_timer(0.75).timeout
	assert(streets.good_ending_layer.visible and gs.is_ending_unlocked(5), "Volver al autobús en Acto 1 debe desbloquear Final Feliz 1 (Final 5)")
	streets.queue_free()
	await process_frame

	# Prueba Final Feliz 2: llevarte Gatorade y Pizzas a casa.
	var streets_home: Node3D = (load("res://scenes/acts/act1_streets.tscn") as PackedScene).instantiate()
	root.add_child(streets_home)
	await process_frame
	streets_home._collect_gatorade()
	streets_home._collect_pizzas()
	streets_home.player.global_position = streets_home.home_safe_area.global_position
	streets_home._on_home_safe_entered(streets_home.player)
	streets_home._handle_contextual_interact()
	await streets_home.get_tree().create_timer(0.85).timeout
	assert(streets_home.good_ending_layer.visible and gs.is_ending_unlocked(6), "Llevarte Pizza y Gatorade a casa debe desbloquear Final Feliz 2 (Final 6)")
	streets_home.queue_free()
	await process_frame

	gs._unlocked_endings[5] = prev_end5
	gs._unlocked_endings[6] = prev_end6
	if had_backup_act1:
		prev_cfg_act1.save(gs.ENDINGS_SAVE_PATH)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.ENDINGS_SAVE_PATH))

	# Verificar logro oculto al cruzar la salida con las 3 pizzas intactas.
	var gs_ach: Node = root.get_node("GameState")
	var had_ach_backup: bool = FileAccess.file_exists(gs_ach.ENDINGS_SAVE_PATH)
	var prev_ach_cfg := ConfigFile.new()
	if had_ach_backup:
		prev_ach_cfg.load(gs_ach.ENDINGS_SAVE_PATH)
	var prev_pizza_ach: bool = gs_ach.is_achievement_unlocked("pizza_god")
	var streets_god: Node3D = (load("res://scenes/acts/act1_streets.tscn") as PackedScene).instantiate()
	root.add_child(streets_god)
	await process_frame
	streets_god._collect_pizzas()
	streets_god._on_exit_entered(streets_god.player)
	assert(gs_ach.is_achievement_unlocked("pizza_god"), "Llegar al final con 3 pizzas debe desbloquear el logro oculto pizza_god")
	assert(streets_god.hud._achievement_panel.visible, "Debe mostrarse el banner del logro oculto al llegar con 3 pizzas")
	streets_god.queue_free()
	await process_frame
	gs_ach._unlocked_achievements["pizza_god"] = prev_pizza_ach
	if had_ach_backup:
		prev_ach_cfg.save(gs_ach.ENDINGS_SAVE_PATH)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs_ach.ENDINGS_SAVE_PATH))

	var prev_glitch_house: bool = gs.permanent_glitch_loop
	gs.permanent_glitch_loop = false
	var house: Node3D = (load("res://scenes/acts/act2_house.tscn") as PackedScene).instantiate()
	root.add_child(house)
	await process_frame
	assert(house.player.static_mode, "En Acto 2 Player debe iniciar en modo estático")
	assert(house.get_node("AngelaVisual/Nametag3D").display_name == "Angela", "Debe mostrar nametag de Angela")
	assert(house.get_node("AioriaVisual/Nametag3D").display_name == "Aioria Mujer", "Debe mostrar nametag de Aioria Mujer")
	assert(house.get_node("JustinVisual/Nametag3D").display_name == "Justin", "Debe mostrar nametag de Justin")
	assert(house.get_node_or_null("AngelaVisual/BodyRig/HumanForm/AngelaModel") != null, "Angela debe usar modelo 3D angela.glb")
	assert(house.get_node_or_null("AioriaVisual/BodyRig/HumanForm/AioriaModel") != null, "Aioria Mujer debe usar modelo 3D anime_girl.glb")
	assert(house.get_node_or_null("JustinVisual/BodyRig/HumanForm/JustinModel") != null, "Justin debe usar modelo 3D justin.glb")
	house._take_first_dose()
	assert(not house.lsd_tab_1.visible and house.hud.dose_popup.visible, "Debe mostrarse sprite de LSD al tomar 1ra dosis")
	assert(is_zero_approx(house._trip) and is_zero_approx(gs.trip_intensity) and not house.hud.auto_glitch_text_enabled, "Con la 1ra dosis NO debe sentir viaje ni decir 2/3")
	house._start_psychosis_phone()
	assert(house._trip > 0.2 and gs.trip_intensity > 0.2 and house.hud.auto_glitch_text_enabled, "Todo el viaje y las voces (2, 2, 2 / 3, 3, 3) deben empezar tras el 2do LSD")
	assert(not house.lsd_tab_2.visible and house.hud.phone_panel.visible, "La psicosis debe abrir el teléfono corrupto")
	assert(house.angela_nametag.display_name == "Angela?", "Tras 2da dosis el nombre debe cambiar a Angela?")
	assert(house.aioria_blood_overlay.visible, "Tras 2da dosis debe activarse la alucinación de sangre en Aioria Mujer")
	assert(house.justin_visual.get_node_or_null("BodyRig/BloodFaceOverlay") == null and house.justin_visual.get_node_or_null("BodyRig/HumanForm/BloodFaceOverlay") == null, "Justin debe verse normal sin sangre en la cara")
	house._morph_level = 0.6
	house._set_angela_demon_visible(true)
	assert(house.angela_demon_form.visible and house.aioria_demon_form.visible and house.justin_demon_form.visible, "Los 3 NPCs deben transformarse en cambiaformas al parpadear la psicosis")
	house._set_angela_demon_visible(false)
	house._throw_phone_at_wall()
	assert(not house.hud.phone_panel.visible and house.phone_3d.visible, "Al lanzar teléfono debe ocultarse UI y volar Phone3D")
	house._start_npc_fight()
	assert(house.hud.hands_layer.visible, "En la pelea deben verse los puños")
	assert(not house.player.static_mode, "En la pelea Patrick debe poder moverse y apuntar con físicas")
	assert(house.angela_visual is CharacterBody3D and house.aioria_visual is CharacterBody3D and house.justin_visual is CharacterBody3D, "Angela, Aioria y Justin deben usar CharacterBody3D con colisiones")
	var dist_before: float = house.angela_visual.global_position.distance_to(house.player.global_position)
	for _step: int in 8:
		house._step_npcs_physics(0.1)
	var dist_after: float = house.angela_visual.global_position.distance_to(house.player.global_position)
	assert(dist_after < dist_before, "Los NPCs deben acercarse físicamente hacia Patrick")
	# Prueba: los 3 NPCs hacen daño real a Patrick durante el brote.
	var hp_torso_pre: float = float(gs.body.limbs[BodySystem.Limb.TORSO]["hp"])
	for npc_idx: int in house._npcs.size():
		house._npc_attack_player(house._npcs[npc_idx])
	var hp_sum_post: float = 0.0
	for l_id: int in gs.body.limbs:
		hp_sum_post += float(gs.body.limbs[l_id]["hp"])
	var max_sum: float = 0.0
	for l_id: int in gs.body.limbs:
		max_sum += float(gs.body.limbs[l_id]["max_hp"])
	assert(hp_sum_post < max_sum and hp_torso_pre > 0.0, "Los 3 NPCs (Angela, Aioria, Justin) deben hacer daño a Patrick")
	# Prueba: golpear a Justin funciona con retroceso, sangre y contador de golpes.
	house.angela_visual.global_position = Vector3(-3.2, 0.0, -3.2)
	house.aioria_visual.global_position = Vector3(3.2, 0.0, -3.2)
	house.justin_visual.global_position = house.player.global_position + Vector3(0.0, 0.0, -1.6)
	await physics_frame
	house._punch_npc()
	assert(house._justin_hits == 1 and house.justin_visual.velocity.length() > 1.0, "Debe poder atacar a Justin con retroceso y sangre")
	# Prueba: Aioria Mujer se va a comprar comida y desaparece después de la 2da dosis.
	house._vanish_aioria_for_food()
	assert(house._aioria_vanished and not house.aioria_visual.visible, "Aioria Mujer debe desaparecer tras la 2da dosis al salir por comida")
	house._justin_call_timer = 0.5
	house._update_police_calls(1.0)
	assert(house._police_called_by_justin and house._police_called, "Justin debe lograr completar la llamada a la policía")
	# Prueba: golpes a Angela aceleran transformación Angela? -> ESSELYN, generan sangre y caída final con 'Oh no...'.
	house.justin_visual.global_position = Vector3(3.2, 0.0, -3.2)
	house.angela_visual.global_position = house.player.global_position + Vector3(0.0, 0.0, -1.6)
	await physics_frame
	house._punch_npc()
	assert(house._angela_hits == 1 and house._blood_bursts_spawned >= 2, "El golpe debe generar partículas de sangre y contar impacto")
	assert(house.angela_visual.velocity.length() > 1.0, "El golpe debe aplicar impulso físico de retroceso")
	for _p: int in 4:
		house.angela_visual.global_position = house.player.global_position + Vector3(0.0, 0.0, -1.6)
		house._punch_npc()
	assert(house._phase == house.Act2Phase.KNOCKDOWN_REALIZATION, "El último golpe debe activar la caída y reacción")
	assert(house.angela_nametag.display_name == "ESSELYN", "Al completar la transformación el nombre debe ser ESSELYN")
	assert(bool(house._fallen_npc.get("knocked_down", false)), "La chica debe quedar caída y no levantarse")
	assert(house.hud.subtitle_label.text.contains("Oh no"), "Patrick debe decir 'Oh no...' tras el último golpe")
	assert(not house.hud.hands_layer.visible, "Tras el último golpe deben ocultarse los puños")
	for _fall: int in 15:
		house._step_npcs_physics(0.05)
	assert(bool(house._fallen_npc.get("knocked_down", false)) and float(house._fallen_npc.get("fall_angle", 0.0)) <= -1.4, "La chica caída debe quedarse tendida en el suelo sin levantarse")
	house.queue_free()
	await process_frame

	var contain: Node3D = (load("res://scenes/acts/act2_5_containment.tscn") as PackedScene).instantiate()
	root.add_child(contain)
	await process_frame
	assert(contain.get_node_or_null("Tendedero") != null and not contain.ss_police.visible, "Acto 2B debe tener tendedero y policía oculta al inicio")
	assert(contain.ss1.get_node_or_null("HumanForm/AngelaModel") != null and contain.ss2.get_node_or_null("HumanForm/AioriaModel") != null and contain.ss_police.get_node_or_null("HumanForm/JustinModel") != null, "Los 3 cambiaformas de Acto 2B deben incluir los modelos 3D de Angela, Aioria Mujer y Justin")
	contain._set_shapeshifter_demon(contain._shapeshifters[1], true)
	assert(contain.ss2.get_node("DemonForm").visible and not contain.ss2.get_node("HumanForm").visible, "Cambiaforma debe poder alternar de personaje NPC a demonio")
	contain._trigger_tendedero_crash()
	assert(contain._stage == contain.ContainmentStage.RESTRAINED_TWO and contain.hud.center_meter.visible, "Chocar contra el tendedero debe activar contención por dos figuras")
	contain._trigger_police_arrival()
	assert(contain.ss_police.visible and contain._stage == contain.ContainmentStage.POLICE_ARRIVAL, "A las 11 PM debe aparecer el tercer cambiaforma (policía)")
	contain._start_stairs_descent()
	assert(contain._stage == contain.ContainmentStage.STAIRS_DESCENT, "Debe iniciar el descenso por las escaleras oscuras")
	contain.queue_free()
	await process_frame

	var room3: Node3D = (load("res://scenes/acts/act3_room.tscn") as PackedScene).instantiate()
	root.add_child(room3)
	await process_frame
	assert(room3._stage == room3.RoomStage.INTRO_MONOLOGUE and room3.player.static_mode, "Acto 3 debe iniciar en monólogo interno tranquilo antes de la persecución")
	assert(room3.semi_demon.visible and room3.door_node.visible, "Al despertar debe haber ESSELYN y puerta")
	assert(room3.semi_demon is CharacterBody3D, "ESSELYN en Acto 3 debe tener colisión CharacterBody3D")
	assert(room3.demon_nametag.display_name == "ESSELYN", "El nametag del Acto 3 debe mostrar ESSELYN")
	assert(room3.semi_demon.get_node_or_null("ZombieModel") != null, "Acto 3 SemiDemon debe usar ZombieModel")
	assert(room3.room_props.get_node_or_null("CuartoOscuroProps") != null, "Acto 3 RoomProps debe usar CuartoOscuroProps")
	var zombie_ap := room3.semi_demon.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert(zombie_ap != null and zombie_ap.is_playing(), "ZombieModel debe reproducir su animación al iniciar Acto 3")
	# Avanza el monólogo completo y valida que recién ahí empieza la pelea y el salto.
	for _m: int in room3.INTRO_MONOLOGUE_LINES.size():
		room3._advance_intro_monologue()
	assert(room3._stage == room3.RoomStage.SEMI_DEMON_ESCAPE and not room3.player.static_mode and room3.player.jump_enabled, "Tras terminar el monólogo debe empezar la pelea con movimiento y salto")
	# Prueba: ni Player ni ESSELYN spawnean atascados y ambos se mueven libremente en el cuarto.
	await physics_frame
	await physics_frame
	var p_start: Vector3 = room3.player.global_position
	room3.player.velocity = Vector3(0.0, 0.0, -4.0)
	room3.player.move_and_slide()
	assert(room3.player.global_position.distance_to(p_start) > 0.02, "Patrick no debe spawnear bloqueado en Acto 3")
	room3.player.global_position = p_start
	room3._chase_delay_left = 0.0
	room3._parry_cooldown = 99.0
	var d_start: float = room3.semi_demon.global_position.distance_to(room3.player.global_position)
	for _chase: int in 30:
		await physics_frame
	var d_after: float = room3.semi_demon.global_position.distance_to(room3.player.global_position)
	assert(d_after < d_start - 0.5, "ESSELYN debe poder acercarse libremente hacia Patrick sin quedar atascada")
	# Prueba: animación de ahorcamiento inescapable (S/Espacio no sacan, fallar repite sin soltar, acertar ambos brazos libera).
	room3._start_choke_qte()
	assert(room3._stage == room3.RoomStage.CHOKE_QTE and room3._choke_arms_rig.visible and room3.hud.is_ring_qte_active(), "El agarre debe mostrar los brazos ahorcando y el Ring-Timing QTE")
	assert(room3.player.static_mode and not room3.player.jump_enabled, "Durante el ahorcamiento no se debe poder caminar ni saltar")
	assert(room3.hud._keycode_to_qte_key(KEY_S) == "" and room3.hud._keycode_to_qte_key(KEY_SPACE) == "", "S y Espacio no deben cancelar ni resolver el QTE")
	assert(room3.hud._ring_qte_canvas.anchor_left < 0.4, "El QTE del brazo izquierdo debe aparecer sobre el brazo izquierdo")
	# Fallar una vez NO debe soltar a Patrick, sino apretarlo y reintentar el mismo brazo.
	room3.hud._ring_qte_elapsed = 0.05
	assert(not room3.hud.submit_ring_qte_input(room3.hud._ring_qte_target_key), "Pulsar fuera de zona verde debe fallar")
	assert(room3._stage == room3.RoomStage.CHOKE_QTE and room3._choke_hp == 2, "Fallar el QTE no debe liberar a Patrick, debe seguir atrapado")
	await room3.get_tree().create_timer(0.55).timeout
	assert(room3.hud.is_ring_qte_active() and room3._choke_step == 1, "Tras fallar debe reintentar el QTE en el mismo brazo izquierdo")
	# Ahora acierta brazo izquierdo -> pasa al brazo derecho.
	room3.hud._ring_qte_elapsed = room3.hud._ring_qte_duration * 0.70
	assert(room3.hud.submit_ring_qte_input(room3.hud._ring_qte_target_key), "Paso 1 (brazo izquierdo) debe aceptarse en zona verde")
	assert(room3._left_arm_freed and not room3._right_arm_freed, "Debe liberarse el brazo izquierdo mientras el derecho sigue sujetando")
	await room3.get_tree().create_timer(0.40).timeout
	assert(room3.hud.is_ring_qte_active() and room3._choke_step == 2 and room3.hud._ring_qte_canvas.anchor_left > 0.6, "Paso 2 debe aparecer sobre el brazo derecho")
	room3.hud._ring_qte_elapsed = room3.hud._ring_qte_duration * 0.70
	assert(room3.hud.submit_ring_qte_input(room3.hud._ring_qte_target_key), "Paso 2 (brazo derecho) debe liberar a Patrick")
	await room3.get_tree().create_timer(0.32).timeout
	assert(room3._stage == room3.RoomStage.SEMI_DEMON_ESCAPE and not room3._choke_arms_rig.visible and room3._door_unlocked, "Soltarse de ambos brazos debe liberar a Patrick y desbloquear la puerta")
	room3._enter_empty_room()
	await room3.get_tree().create_timer(0.35).timeout
	assert(not room3.semi_demon.visible and not room3.door_node.visible and not room3.room_props.visible, "El otro cuarto debe quedar vacío con solo 4 paredes")
	assert(not room3.hud.subtitle_panel.visible and not room3.hud.auto_glitch_text_enabled, "El cuarto vacío no debe mostrar diálogos ni texto")
	room3.queue_free()

	var room3_go: Node3D = (load("res://scenes/acts/act3_room.tscn") as PackedScene).instantiate()
	root.add_child(room3_go)
	await process_frame
	room3_go._trigger_caught_game_over()
	await room3_go.get_tree().create_timer(0.65).timeout
	assert(not room3_go.room_shell.visible and is_zero_approx(room3_go.hud.fade_overlay.modulate.a), "Game Over debe dejar fondo negro con UI visible")
	room3_go.queue_free()

	var backrooms: Node3D = (load("res://scenes/acts/act4_backrooms.tscn") as PackedScene).instantiate()
	root.add_child(backrooms)
	await process_frame
	assert(not backrooms.shadow_entity.visible, "En Acto 4 ShadowEntity empieza oculta hasta avanzar por los pasillos")
	assert(backrooms.backrooms_shell.get_node_or_null("EnviroBackrooms") != null, "Acto 4 Backrooms debe usar EnviroBackrooms")
	assert(backrooms.backrooms_shell.get_node_or_null("EnviroBackroomsRepNorth") != null, "Acto 4 Backrooms debe repetir EnviroBackrooms para cubrir el horizonte")
	assert(backrooms.shadow_entity.get_node_or_null("Monster3Model") != null, "Acto 4 Backrooms debe usar monster_3.glb (intercambiado con el cuarto final)")
	await physics_frame
	await physics_frame
	var space_br: PhysicsDirectSpaceState3D = backrooms.get_world_3d().direct_space_state
	var q_left := PhysicsRayQueryParameters3D.create(Vector3(-12.0, 1.0, 24.0), Vector3(-28.0, 1.0, 24.0))
	var hit_left: Dictionary = space_br.intersect_ray(q_left)
	assert(hit_left.is_empty() or float((hit_left["position"] as Vector3).x) < -19.0, "No debe haber pared invisible a la izquierda en x=-18")
	assert(backrooms._flashback_paths.size() == 61, "Debe descubrir los 61 flashbacks en assets/flashbacks (hay %d)" % backrooms._flashback_paths.size())
	assert(backrooms._heal_pickups.size() == 4, "Backrooms debe tener 4 curas recogibles distribuidas por los pasillos")
	var pre_bandages: int = gs.body.bandages
	backrooms._collect_heal_pickup(backrooms._heal_pickups[1])
	assert(gs.body.bandages > pre_bandages and not backrooms.heal_pickup_hall.visible, "Recoger una cura en Backrooms debe sumar insumos y ocultar el botiquín")
	assert(backrooms.flashback_layer.layer > backrooms.hud.layer, "FlashbackLayer debe renderizarse por encima del HUD")
	assert(not backrooms.hud.auto_glitch_text_enabled and not backrooms.hud.subtitle_panel.visible, "Backrooms no debe mostrar texto ni subtítulos")
	backrooms._queue_flashback_burst(1, 0.55, 0.55, 0.7)
	backrooms._update_flashbacks(0.016)
	assert(backrooms.flashback_layer.visible and backrooms.flashback_image.texture != null, "Al disparar ráfaga debe mostrarse el flashback en Backrooms")
	assert(is_equal_approx(backrooms.FLASHBACK_INTERVAL_SEC, 10.0), "Flashbacks de Backrooms deben ocurrir cada 10 segundos")
	backrooms._start_final_chase()
	assert(backrooms.shadow_entity.visible and is_equal_approx(backrooms._flashback_cooldown, 10.0), "La persecución final debe activar ShadowEntity y reiniciar intervalo de flashbacks a 10s")
	backrooms.queue_free()

	var eyes_room: Node3D = (load("res://scenes/acts/act4_eyes_room.tscn") as PackedScene).instantiate()
	root.add_child(eyes_room)
	await process_frame
	assert(not eyes_room.hud.subtitle_panel.visible and not eyes_room.hud.auto_glitch_text_enabled, "Las zonas tipo Yume Nikki no deben mostrar diálogos")
	assert(eyes_room._eyes.size() == 25 and eyes_room._sea_eyes.size() == 4, "Cuarto de Ojos debe instanciar los 25 ojos del Nexo y 4 del Muelle")
	assert(eyes_room.get_node_or_null("ZonePier/FacelessFigure/CageSpiderModel") != null, "Muelle de Acto 4 debe incluir CageSpiderModel")
	assert(eyes_room.get_node_or_null("ZoneTVHall/CryWolfDemon/WolfModel") != null, "Pasillo TV de Acto 4 debe incluir CryWolfDemon")
	eyes_room.player.global_position = Vector3(120.0, 0.1, -24.2)
	eyes_room._switch_zone("east", Vector3(120.0, 0.1, -23.0), 0.0)
	await eyes_room.get_tree().create_timer(0.8).timeout
	assert(not eyes_room.hud.subtitle_panel.visible, "Al cruzar de zona en Yume Nikki no debe aparecer texto ni subtítulos")
	var start_eyes_n: int = eyes_room._eyes.size()
	var start_hall_n: int = eyes_room._hall_eyes.size()
	eyes_room._collect_zone_relic("west")
	eyes_room._collect_zone_relic("east")
	assert(eyes_room._got_green_seal and eyes_room._got_violet_seal, "Sellos de las dos zonas Yume Nikki deben desbloquearse")
	assert(eyes_room._wolf_aggro and eyes_room._eyes_chasing, "Al coger el coso púrpura ESSEL? y los ojos deben activarse en persecución")
	eyes_room._process(0.1)
	eyes_room._switch_zone("nexus", Vector3(0.0, 0.1, 8.0), 0.0)
	await eyes_room.get_tree().create_timer(0.85).timeout
	eyes_room._update_eye_multiplication(1.2)
	eyes_room._process(0.05)
	assert(eyes_room._eyes.size() > start_eyes_n and eyes_room._hall_eyes.size() > start_hall_n, "Los ojos deben multiplicarse al perseguir")
	eyes_room.queue_free()

	var boss: Node3D = (load("res://scenes/acts/act5_boss.tscn") as PackedScene).instantiate()
	root.add_child(boss)
	await process_frame
	assert(boss.hud.boss_panel.visible and is_equal_approx(root.get_node("GameState").boss_hp, 100.0), "Acto 5 debe iniciar BossPanel con ESSEL al 100%")
	assert(boss.get_node_or_null("EsselBoss/WeaponAnchor/MorningstarMace") != null, "Acto 5 debe equipar a ESSEL con la maza 3D Morningstar")
	assert(boss.get_node_or_null("ArenaShell/Ceiling") != null, "Acto 5 debe tener techo para no ver el vacío arriba")
	boss.boss_node.global_position = boss.player.global_position + Vector3(0.0, 0.0, -2.0)
	root.get_node("GameState").body.set_target_zone(BodySystem.TargetZone.LEGS)
	boss._on_attack_input()
	assert(root.get_node("GameState").boss_hp < 100.0 and boss._essel_legs_hp < 100.0, "Golpear piernas de ESSEL debe dañar su movilidad")
	boss._punch_cooldown = 0.0
	boss.boss_node.global_position = boss.player.global_position + Vector3(0.0, 0.0, -2.0)
	root.get_node("GameState").body.set_target_zone(BodySystem.TargetZone.ARMS)
	boss._on_attack_input()
	assert(boss._essel_arms_hp < 100.0, "Golpear brazos de ESSEL debe dañar sus brazos")
	boss._spawn_orb(boss.player.global_position)
	boss._orbs[0]["node"].global_position = boss.player.global_position + Vector3(0.0, 1.3, -1.0)
	boss._shove_cooldown = 0.0
	boss._handle_shove_or_dash()
	assert(bool(boss._orbs[0].get("reflected", false)), "Empujar cerca de un orbe debe reflejarlo hacia ESSEL")
	boss._start_qte_grab()
	assert(boss.hud.qte_player_bar.visible, "Al llegar a la fase QTE debe mostrarse el forcejeo")
	boss._resolve_qte(true)
	assert(not boss.hud.center_meter.visible, "Al ganar el QTE debe continuar el combate")
	boss.queue_free()

	var had_backup: bool = FileAccess.file_exists(gs.ENDINGS_SAVE_PATH)
	var prev_cfg := ConfigFile.new()
	if had_backup:
		prev_cfg.load(gs.ENDINGS_SAVE_PATH)
	var prev_end1: bool = gs.is_ending_unlocked(1)
	var prev_end2: bool = gs.is_ending_unlocked(2)
	var prev_end3: bool = gs.is_ending_unlocked(3)
	var prev_end4: bool = gs.is_ending_unlocked(4)

	var hospital: Node3D = (load("res://scenes/acts/act6_hospital.tscn") as PackedScene).instantiate()
	root.add_child(hospital)
	await process_frame
	assert(hospital.player.static_mode and not hospital.finale_layer.visible, "Acto 6 debe iniciar postrado mirando el cuarto del hospital")
	hospital._stage = hospital.HospitalStage.PHONE_PROMPT
	hospital._open_hospital_phone()
	assert(hospital.hud.phone_panel.visible and hospital.hud.phone_list.get_child_count() == 3, "En el hospital debe abrir el teléfono roto con 3 mensajes")
	hospital._show_finale_card()
	assert(hospital.finale_layer.visible and gs.is_ending_unlocked(2) and hospital.btn_doom != null, "El desenlace del hospital debe desbloquear el Final 2 e incluir salida DOOM")
	hospital.queue_free()

	var doom: Node3D = (load("res://scenes/acts/act7_doom_streets.tscn") as PackedScene).instantiate()
	root.add_child(doom)
	await process_frame
	assert(doom._demons.size() == 8 and doom._hp == 60 and not doom.victory_layer.visible, "Acto 7 DOOM debe instanciar 8 demonios y vida reducida (60 HP)")
	assert(doom._weapon_models_3d.size() == 5 and not doom.weapon_sprite.visible, "Acto 7 debe montar los 5 modelos 3D de armas en primera persona")
	assert(doom.get_node_or_null("StreetGeometry/EnviroGranViaNorth") != null and doom.get_node_or_null("StreetGeometry/EnviroGranViaSouth") != null, "Acto 7 debe repetir el entorno de la calle")
	assert(doom.get_node_or_null("StreetGeometry/EnviroGranViaNewWest0") != null and doom.get_node_or_null("StreetGeometry/EnviroCaminoAioria") != null, "Acto 7 DOOM debe integrar gran_via_new.glb y camino_aioria.glb")
	var first_demon: Node3D = doom._demons[0]["node"]
	doom.player.global_position = first_demon.global_position + Vector3(0.0, 0.1, 5.2)
	doom.player.look_at(Vector3(first_demon.global_position.x, doom.player.global_position.y, first_demon.global_position.z), Vector3.UP)
	doom.player.camera.rotation.x = -0.10
	doom._switch_weapon(4)
	var ammo_melee: int = doom._ammo
	doom._fire_weapon()
	assert(doom._ammo == ammo_melee, "La maza 3D cuerpo a cuerpo no debe consumir balas")
	doom._switch_weapon(0)
	doom._fire_timer = 0.0
	var hp_before: float = float(doom._demons[0]["hp"])
	var ammo_before: int = doom._ammo
	doom._fire_weapon()
	assert(doom._ammo == ammo_before - 1 and float(doom._demons[0]["hp"]) < hp_before, "Disparar al frente debe gastar bala e impactar al demonio")
	doom._switch_weapon(1)
	doom._fire_timer = 0.0
	doom.player.global_position = first_demon.global_position + Vector3(0.0, 0.1, 1.8)
	doom.player.look_at(Vector3(first_demon.global_position.x, doom.player.global_position.y, first_demon.global_position.z), Vector3.UP)
	doom.player.camera.rotation.x = -0.02
	doom._fire_weapon()
	await physics_frame
	await physics_frame
	assert(doom._kills >= 1 and doom._gore.active_ragdolls.size() >= 1, "Un tiro letal cercano debe generar un ragdoll físico con sangre en el suelo")
	assert(doom._gore._pools.size() >= 1 and doom._gore._shells.size() >= 1, "Debe expulsar casquillos y generar charcos de sangre")
	# Verificar que se puede caminar sin bloqueo dentro de AioriaHouse hasta BelongingsArea.
	doom.player.global_position = Vector3(0.0, 0.1, -64.0)
	doom.player.rotation.y = 0.0
	await physics_frame
	Input.action_press("move_forward")
	for _i: int in 180:
		await physics_frame
		if doom._in_belongings_zone:
			break
	Input.action_release("move_forward")
	assert(doom.player.global_position.z < -72.0 and doom._in_belongings_zone, "La entrada y el cuarto de pertenencias en AioriaHouse deben ser caminables (z=%.2f)" % doom.player.global_position.z)
	gs._unlocked_endings[3] = false
	doom._collect_belongings()
	assert(doom.victory_layer.visible and not gs.is_ending_unlocked(3), "Recoger pertenencias en la casa de Aioria Mujer debe completar Acto 7 sin duplicar el Final 3")
	assert(doom.btn_final_room != null, "Acto 7 debe incluir botón para volver al Cuarto Vacío")
	doom.queue_free()

	var final_room: Node3D = (load("res://scenes/acts/act8_final_room.tscn") as PackedScene).instantiate()
	root.add_child(final_room)
	await process_frame
	assert(not final_room.hud.subtitle_panel.visible and not final_room.hud.auto_glitch_text_enabled, "El cuarto vacío final no debe mostrar texto al iniciar")
	assert(final_room.get_node_or_null("CornerEntity/DemonModel") != null, "Acto Final debe usar backrooms_demon.glb (intercambiado con Backrooms)")
	assert(final_room.get_node("CornerEntity/Nametag3D").display_name == "SHAUNA GORDO", "El monstruo del último acto debe llamarse SHAUNA GORDO")
	assert(final_room.shauna_face_sticker != null and final_room.shauna_face_sticker.texture != null and final_room.shauna_face_sticker.visible, "SHAUNA GORDO debe tener su sticker tapando la cara")
	var m_start: Vector3 = final_room.entity_node.global_position
	final_room._process(0.35)
	assert(final_room._is_observed and final_room.entity_node.global_position.is_equal_approx(m_start), "El demonio de la esquina debe quedarse quieto al observarlo")
	final_room.player.rotation.y += PI
	await process_frame
	final_room._process(0.6)
	assert(not final_room._is_observed and final_room.entity_node.global_position.is_equal_approx(m_start), "Incluso al voltearse, el monstruo del último cuarto se queda quieto y no te sigue")
	final_room.player.rotation.y -= PI
	await process_frame
	final_room._process(0.1)
	assert(final_room._is_observed and final_room._stare_scares >= 1, "Al volver a mirarlo debe disparar tensión visual")
	final_room._trigger_escaped()
	await create_timer(0.95).timeout
	assert(gs.is_ending_unlocked(3) and final_room.hud.action_button.visible and final_room.hud.fade_overlay.modulate.a < 0.05, "Escapar del Acto 8 debe desbloquear Final 3 con el botón visible")
	assert(final_room._credits_layer != null and final_room._credits_layer.visible and final_room._credits_label.text == "Basado en hechos reales", "Al final del juego deben mostrarse los créditos con 'Basado en hechos reales'")
	final_room.queue_free()

	gs._unlocked_endings[1] = prev_end1
	gs._unlocked_endings[2] = prev_end2
	gs._unlocked_endings[3] = prev_end3
	gs._unlocked_endings[4] = prev_end4
	gs.permanent_glitch_loop = prev_glitch_house
	if had_backup:
		prev_cfg.save(gs.ENDINGS_SAVE_PATH)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.ENDINGS_SAVE_PATH))

	root.get_node("SoundManager").stop_loops()
	root.get_node("GameState").reset_run_state()
	await process_frame
	await process_frame
	print("[OK] Flujo Acto 1, Acto 2, Acto 3, Acto 4 (Backrooms + Ojos), Acto 5 (Jefe ESSEL) y Acto 6 (Hospital) verificados")
