extends CanvasLayer
## HUD principal reutilizable: subtítulos, teléfono interactivo, medidores (equilibrio/QTE) y psicosis.

signal action_pressed
signal menu_requested
signal phone_message_read(index: int, message: Dictionary)
signal all_phone_messages_read
signal phone_reply_selected(reply_text: String)
signal ring_qte_resolved(success: bool, perfect: bool)

const GLITCH_PHRASES: PackedStringArray = [
	"TODO ES IA",
	"NADA ES REAL",
	"2, 2, 2, 2",
	"3, 3, 3, 3, 3, 3, 3",
	"ES COMÚN",
	"SEGUNDA OPORTUNIDAD"
]

const SPEAKER_COLORS: Dictionary = {
	"Patrick": "#b8ff70",
	"Angela": "#ff4d5a",
	"ESSEL": "#ff4d5a",
	"Aioria Mujer": "#c084fc",
	"IA": "#00ff47",
	"SISTEMA": "#00ff47",
	"VOCES": "#00ff47",
	"Bus nocturno": "#00ff47",
	"Hermanos": "#8ef9b0",
	"Novia ♥": "#ff8fa3",
	"Médico": "#7de2ff"
}

@onready var psychosis_overlay: ColorRect = $PsychosisOverlay
@onready var glitch_text_layer: Control = $GlitchTextLayer
@onready var crack_overlay: Control = $CrackOverlay
@onready var hands_layer: Control = $HandsLayer
@onready var hands_aspect: AspectRatioContainer = $HandsLayer/HandsAspect
@onready var hands_texture: TextureRect = $HandsLayer/HandsAspect/HandsTexture
const TEX_GATORADE: Texture2D = preload("res://assets/sprites/gatorade.png")
const TEX_LSD: Texture2D = preload("res://assets/sprites/LSD.png")
const TEX_FALLEN_PIZZA: Texture2D = preload("res://assets/sprites/Pizza Caida/pizza_caidapng.png")

const HANDS_TEXTURES: Dictionary = {
	"walk": preload("res://assets/sprites/HANDS/walk_hands.png"),
	"gatorade": preload("res://assets/sprites/HANDS/hands_gatorade.png"),
	"pizzas_3": preload("res://assets/sprites/HANDS/hands_3pizzas.png"),
	"pizzas_2": preload("res://assets/sprites/HANDS/hands_2pizzas.png"),
	"phone": preload("res://assets/sprites/HANDS/hands_phone.png"),
	"alucinando": preload("res://assets/sprites/HANDS/hands_alucinando.png"),
	"pelea_1": preload("res://assets/sprites/HANDS/hands_pelea01.png"),
	"pelea_2": preload("res://assets/sprites/HANDS/hands_pelea02.png")
}

@onready var options_button: Button = $TopBar/OptionsButton
@onready var menu_button: Button = $TopBar/MenuButton
@onready var options_menu: CanvasLayer = $OptionsMenu
@onready var boss_panel: PanelContainer = $TopBar/BossPanel
@onready var boss_hp_label: Label = $TopBar/BossPanel/Margin/VBox/BossHpLabel
@onready var boss_hp_bar: ProgressBar = $TopBar/BossPanel/Margin/VBox/BossHpBar
@onready var player_hp_label: Label = $TopBar/BossPanel/Margin/VBox/PlayerHpLabel
@onready var player_hp_bar: ProgressBar = $TopBar/BossPanel/Margin/VBox/PlayerHpBar
@onready var item_badge: PanelContainer = $ItemBadge
@onready var item_badge_sprite: TextureRect = $ItemBadge/Margin/HBox/GatoradeSprite
@onready var item_badge_label: Label = $ItemBadge/Margin/HBox/ItemLabel
@onready var dose_popup: PanelContainer = $DosePopup
@onready var dose_sprite: TextureRect = $DosePopup/Margin/VBox/DoseSprite
@onready var dose_label: Label = $DosePopup/Margin/VBox/DoseLabel

@onready var center_meter: PanelContainer = $CenterMeter
@onready var meter_title_label: Label = $CenterMeter/Margin/VBox/MeterTitleLabel
@onready var balance_track: ColorRect = $CenterMeter/Margin/VBox/BalanceTrack
@onready var balance_safe_zone: ColorRect = $CenterMeter/Margin/VBox/BalanceTrack/SafeZone
@onready var balance_needle: ColorRect = $CenterMeter/Margin/VBox/BalanceTrack/BalanceNeedle
@onready var qte_player_bar: ProgressBar = $CenterMeter/Margin/VBox/QtePlayerBar
@onready var qte_police_box: VBoxContainer = $CenterMeter/Margin/VBox/QtePoliceBox
@onready var qte_police_label: Label = $CenterMeter/Margin/VBox/QtePoliceBox/QtePoliceLabel
@onready var qte_police_bar: ProgressBar = $CenterMeter/Margin/VBox/QtePoliceBox/QtePoliceBar

@onready var action_button: Button = $ActionButton
@onready var subtitle_panel: PanelContainer = $SubtitlePanel
@onready var subtitle_label: RichTextLabel = $SubtitlePanel/Margin/SubtitleLabel

@onready var phone_panel: Control = $PhonePanel
@onready var phone_aspect: AspectRatioContainer = $PhonePanel/PhoneAspect
@onready var phone_artwork: TextureRect = $PhonePanel/PhoneAspect/PhoneFrame/PhoneArtwork
@onready var phone_screen: PanelContainer = $PhonePanel/PhoneAspect/PhoneFrame/ScreenContainer
@onready var phone_time_label: Label = $PhonePanel/PhoneAspect/PhoneFrame/ScreenContainer/Margin/VBox/StatusBar/PhoneTimeLabel
@onready var phone_bat_label: Label = $PhonePanel/PhoneAspect/PhoneFrame/ScreenContainer/Margin/VBox/StatusBar/PhoneBatLabel
@onready var phone_heading_label: Label = $PhonePanel/PhoneAspect/PhoneFrame/ScreenContainer/Margin/VBox/PhoneHeadingLabel
@onready var phone_list: VBoxContainer = $PhonePanel/PhoneAspect/PhoneFrame/ScreenContainer/Margin/VBox/Scroll/PhoneList
@onready var phone_footer: VBoxContainer = $PhonePanel/PhoneAspect/PhoneFrame/ScreenContainer/Margin/VBox/PhoneFooter

@onready var damage_flash: ColorRect = $DamageFlash
@onready var reticle: ColorRect = $Reticle
@onready var body_toast_label: Label = $BodyToastLabel
@onready var anatomy_panel: PanelContainer = $AnatomyPanel
@onready var limb_head_rect: ColorRect = $AnatomyPanel/Margin/TopRow/Paperdoll/LimbHead
@onready var limb_torso_rect: ColorRect = $AnatomyPanel/Margin/TopRow/Paperdoll/LimbTorso
@onready var limb_arm_l_rect: ColorRect = $AnatomyPanel/Margin/TopRow/Paperdoll/LimbArmL
@onready var limb_arm_r_rect: ColorRect = $AnatomyPanel/Margin/TopRow/Paperdoll/LimbArmR
@onready var limb_leg_l_rect: ColorRect = $AnatomyPanel/Margin/TopRow/Paperdoll/LimbLegL
@onready var limb_leg_r_rect: ColorRect = $AnatomyPanel/Margin/TopRow/Paperdoll/LimbLegR
@onready var stamina_bar: ProgressBar = $AnatomyPanel/Margin/TopRow/VitalsCol/StaminaBar
@onready var status_summary_label: Label = $AnatomyPanel/Margin/TopRow/VitalsCol/StatusSummaryLabel
@onready var heal_hint_label: Label = $AnatomyPanel/Margin/TopRow/VitalsCol/HealHintLabel
@onready var target_button: Button = $AnatomyPanel/Margin/TopRow/VitalsCol/TargetButton
@onready var fade_overlay: ColorRect = $FadeOverlay

var _phone_messages: Array[Dictionary] = []
var _phone_corrupted: bool = false
var auto_glitch_text_enabled: bool = true
var _glitch_spawn_timer: float = 0.0
var _saved_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _toast_timer: float = 0.0
var _anatomy_reveal_timer: float = 0.0
var _anatomy_allowed: bool = true
var _limb_rects: Dictionary = {}
var _hands_bob_t: float = 0.0
var _hands_walk_amount: float = 0.0
var _hands_tilt_rad: float = 0.0
var _hands_tremble: float = 0.0
var _meter_base_offset_left: float = -210.0
var _meter_base_offset_right: float = 210.0
var _meter_base_offset_top: float = 104.0
var _balance_safe_limit: float = 0.35
var _balance_drop_limit: float = 0.48
var _balance_danger_left: ColorRect
var _balance_danger_right: ColorRect
var _balance_limit_line_l: ColorRect
var _balance_limit_line_r: ColorRect
var _achievement_panel: PanelContainer
var _achievement_title: Label
var _achievement_desc: Label
var _achievement_tween: Tween
var _ring_qte_root: Control
var _ring_qte_canvas: Control
var _ring_qte_prompt_label: Label
var _ring_qte_key_label: Label
var _ring_qte_result_label: Label
var _ring_qte_active: bool = false
var _ring_qte_target_key: String = "E"
var _ring_qte_elapsed: float = 0.0
var _ring_qte_duration: float = 1.25
var _ring_qte_result_timer: float = 0.0
var _normal_subtitle_style: StyleBoxFlat
var _demon_subtitle_style: StyleBoxFlat
var _normal_phone_style: StyleBoxFlat
var _corrupted_phone_style: StyleBoxFlat
var _fade_tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_cache_styles()
	_meter_base_offset_left = center_meter.offset_left
	_meter_base_offset_right = center_meter.offset_right
	_meter_base_offset_top = center_meter.offset_top
	_build_balance_danger_zones()
	_build_achievement_banner()
	_build_ring_qte_ui()

	menu_button.focus_mode = Control.FOCUS_NONE
	options_button.focus_mode = Control.FOCUS_NONE
	action_button.focus_mode = Control.FOCUS_NONE
	target_button.focus_mode = Control.FOCUS_NONE
	menu_button.pressed.connect(func() -> void:
		get_tree().paused = false
		menu_requested.emit()
	)
	options_button.pressed.connect(_open_options)
	options_menu.closed.connect(_on_options_closed)
	action_button.pressed.connect(func() -> void: action_pressed.emit())
	target_button.pressed.connect(func() -> void:
		if GameState.body != null:
			GameState.body.cycle_target_zone()
	)

	_limb_rects = {
		BodySystem.Limb.HEAD: limb_head_rect,
		BodySystem.Limb.TORSO: limb_torso_rect,
		BodySystem.Limb.LEFT_ARM: limb_arm_l_rect,
		BodySystem.Limb.RIGHT_ARM: limb_arm_r_rect,
		BodySystem.Limb.LEFT_LEG: limb_leg_l_rect,
		BodySystem.Limb.RIGHT_LEG: limb_leg_r_rect
	}
	if GameState.body != null:
		GameState.body.vitals_changed.connect(_refresh_anatomy_ui)
		GameState.body.target_zone_changed.connect(_on_target_zone_changed)
		GameState.body.limb_damaged.connect(_on_body_limb_damaged)
		GameState.body.item_applied.connect(_on_body_item_applied)

	GameState.trip_intensity_changed.connect(_on_trip_intensity_changed)
	GameState.settings_changed.connect(_on_settings_changed)
	_on_trip_intensity_changed(GameState.trip_intensity)
	_refresh_anatomy_ui()
	_on_target_zone_changed(GameState.body.target_zone if GameState.body != null else BodySystem.TargetZone.TORSO)
	body_toast_label.visible = false
	reticle.visible = false

	hide_center_meter()
	set_boss_hud(false)
	hide_action_prompt()
	clear_subtitle()
	hide_phone()
	set_gatorade_collected(GameState.has_gatorade)
	set_hands_mode("none")
	dose_popup.visible = false
	set_screen_cracks(0.0)
	damage_flash.color = Color(1.0, 0.08, 0.14, 0.0)
	fade_overlay.modulate.a = 0.0


func _exit_tree() -> void:
	if GameState.trip_intensity_changed.is_connected(_on_trip_intensity_changed):
		GameState.trip_intensity_changed.disconnect(_on_trip_intensity_changed)
	if GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.disconnect(_on_settings_changed)
	if GameState.body != null:
		if GameState.body.vitals_changed.is_connected(_refresh_anatomy_ui):
			GameState.body.vitals_changed.disconnect(_refresh_anatomy_ui)
		if GameState.body.target_zone_changed.is_connected(_on_target_zone_changed):
			GameState.body.target_zone_changed.disconnect(_on_target_zone_changed)
		if GameState.body.limb_damaged.is_connected(_on_body_limb_damaged):
			GameState.body.limb_damaged.disconnect(_on_body_limb_damaged)
		if GameState.body.item_applied.is_connected(_on_body_item_applied):
			GameState.body.item_applied.disconnect(_on_body_item_applied)
	if GameState.trip_intensity_changed.is_connected(_on_trip_intensity_changed):
		GameState.trip_intensity_changed.disconnect(_on_trip_intensity_changed)


func _unhandled_input(event: InputEvent) -> void:
	if _ring_qte_active and not get_tree().paused:
		if event is InputEventKey:
			var ke := event as InputEventKey
			if ke.pressed and not ke.echo:
				var pressed: String = _keycode_to_qte_key(ke.physical_keycode)
				if not pressed.is_empty():
					get_viewport().set_input_as_handled()
					submit_ring_qte_input(pressed)
					return
				# Durante un QTE de agarre bloquea teclas de movimiento/salto (W/S/Espacio) para no escapar.
				if ke.physical_keycode in [KEY_W, KEY_S, KEY_SPACE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SHIFT]:
					get_viewport().set_input_as_handled()
					return
	if GameState.body == null or not GameState.body.simulation_active or get_tree().paused:
		return
	if event.is_action_pressed("cycle_target"):
		GameState.body.cycle_target_zone()
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_beep(460.0, 520.0)
	elif event.is_action_pressed("smart_heal"):
		GameState.body.smart_heal(GameState)
		set_gatorade_collected(GameState.has_gatorade)
		_anatomy_reveal_timer = 1.6
		_refresh_anatomy_ui()
	elif event.is_action_pressed("use_bandage"):
		GameState.body.use_bandage()
		_anatomy_reveal_timer = 1.6
		_refresh_anatomy_ui()
	elif event.is_action_pressed("use_splint"):
		GameState.body.use_splint()
		_anatomy_reveal_timer = 1.6
		_refresh_anatomy_ui()
	elif event.is_action_pressed("use_painkiller"):
		GameState.body.use_painkiller()
		_anatomy_reveal_timer = 1.6
		_refresh_anatomy_ui()
	elif event.is_action_pressed("use_gatorade"):
		GameState.body.use_gatorade(GameState)
		set_gatorade_collected(GameState.has_gatorade)
		_anatomy_reveal_timer = 1.6
		_refresh_anatomy_ui()


func _process(delta: float) -> void:
	_update_ring_qte(delta)
	reticle.visible = (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not phone_panel.visible and not options_menu.visible and not _ring_qte_active)
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			body_toast_label.visible = false
	if _anatomy_reveal_timer > 0.0:
		_anatomy_reveal_timer -= delta
		if _anatomy_reveal_timer <= 0.0:
			_refresh_anatomy_ui()
	var intensity: float = GameState.trip_intensity
	if intensity > 0.12 and auto_glitch_text_enabled:
		_glitch_spawn_timer -= delta
		if _glitch_spawn_timer <= 0.0:
			_glitch_spawn_timer = lerpf(1.4, 0.28, intensity)
			var phrase: String = GLITCH_PHRASES[_rng.randi_range(0, GLITCH_PHRASES.size() - 1)]
			var col: Color = Color("#00ff7f") if _rng.randf() < 0.5 else Color("#ff4757")
			spawn_glitch_text(phrase, col)

	if _phone_corrupted and phone_panel.visible:
		phone_aspect.pivot_offset = phone_aspect.size * 0.5
		phone_aspect.rotation = _rng.randf_range(-0.018, 0.018)
	elif not is_zero_approx(phone_aspect.rotation):
		phone_aspect.rotation = 0.0

	if hands_layer.visible:
		if _hands_walk_amount > 0.05:
			_hands_bob_t += delta * 10.5
		var bob_y: float = 12.0 + sin(_hands_bob_t) * 14.0 * _hands_walk_amount
		var bob_x: float = cos(_hands_bob_t * 0.5) * 10.0 * _hands_walk_amount
		var shake_x: float = _rng.randf_range(-8.0, 8.0) * _hands_tremble
		var shake_y: float = _rng.randf_range(-8.0, 8.0) * _hands_tremble
		hands_aspect.offset_top = bob_y + shake_y
		hands_aspect.offset_bottom = bob_y + shake_y
		hands_aspect.offset_left = bob_x + shake_x
		hands_aspect.offset_right = bob_x + shake_x
		hands_texture.pivot_offset = Vector2(hands_texture.size.x * 0.5, hands_texture.size.y)
		hands_texture.rotation = _hands_tilt_rad + _rng.randf_range(-0.035, 0.035) * _hands_tremble


func set_objective(_objective_text: String, _controls_hint: String = "") -> void:
	pass


func set_subtitle(speaker: String, text: String, is_demon: bool = false, custom_color: String = "") -> void:
	if text.is_empty():
		clear_subtitle()
		return
	var hex_color: String = custom_color if not custom_color.is_empty() else str(SPEAKER_COLORS.get(speaker, "#00ff47"))
	var formatted: String = "[center][b][color=%s]%s:[/color][/b] %s[/center]" % [hex_color, speaker, text]
	subtitle_label.text = formatted
	subtitle_panel.add_theme_stylebox_override("panel", _demon_subtitle_style if is_demon else _normal_subtitle_style)
	subtitle_panel.visible = true


func clear_subtitle() -> void:
	subtitle_label.text = ""
	subtitle_panel.visible = false


func show_action_prompt(label_text: String, highlight: bool = false) -> void:
	action_button.text = label_text
	action_button.modulate = Color(0.75, 1.0, 0.82) if highlight else Color.WHITE
	action_button.visible = true


func hide_action_prompt() -> void:
	action_button.visible = false


func set_gatorade_collected(collected: bool, animate_pop: bool = false) -> void:
	if not collected:
		item_badge.visible = false
		_refresh_anatomy_ui()
		return
	show_item_badge(TEX_GATORADE, "Gatorade", animate_pop)
	_refresh_anatomy_ui()


func set_anatomy_visible(visible_flag: bool) -> void:
	_anatomy_allowed = visible_flag
	_refresh_anatomy_ui()


func show_body_toast(text: String, color: Color = Color("#00ff47")) -> void:
	body_toast_label.text = text
	body_toast_label.add_theme_color_override("font_color", color)
	body_toast_label.visible = true
	_toast_timer = 1.8


func show_item_badge(tex: Texture2D, label_text: String, animate_pop: bool = true) -> void:
	item_badge_sprite.texture = tex
	item_badge_label.text = label_text
	item_badge.visible = true
	if animate_pop:
		item_badge.pivot_offset = Vector2(85.0, 46.0)
		item_badge.scale = Vector2(1.3, 1.3)
		var tw: Tween = create_tween()
		tw.set_ease(Tween.EASE_OUT)
		tw.set_trans(Tween.TRANS_BACK)
		tw.tween_property(item_badge, "scale", Vector2.ONE, 0.28)


func show_lsd_dose_popup(dose_number: int) -> void:
	show_item_badge(TEX_LSD, "LSD (%d/2)" % dose_number, true)
	show_item_popup(TEX_LSD, "TOMANDO %dª DOSIS DE LSD" % dose_number, 1.1, Vector2(260.0, 148.0))


func show_fallen_pizza_popup() -> void:
	show_item_popup(TEX_FALLEN_PIZZA, "¡SE CAYÓ UNA PIZZA!", 1.8, Vector2(310.0, 480.0))


func show_item_popup(tex: Texture2D, title: String, hold_seconds: float = 1.1, image_size: Vector2 = Vector2(260.0, 148.0)) -> void:
	dose_sprite.texture = tex
	dose_sprite.custom_minimum_size = image_size
	dose_label.text = title
	var box_w: float = image_size.x + 28.0
	var box_h: float = image_size.y + 56.0
	dose_popup.offset_left = -box_w * 0.5
	dose_popup.offset_right = box_w * 0.5
	dose_popup.offset_top = -box_h * 0.5 - 32.0
	dose_popup.offset_bottom = box_h * 0.5 - 32.0
	dose_popup.visible = true
	dose_popup.modulate = Color(1.0, 1.0, 1.0, 1.0)
	dose_popup.pivot_offset = Vector2(box_w * 0.5, box_h * 0.5)
	dose_popup.scale = Vector2(0.84, 0.84)
	var tw: Tween = create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_BACK)
	tw.tween_property(dose_popup, "scale", Vector2.ONE, 0.22)
	tw.chain().tween_interval(hold_seconds)
	tw.chain().tween_property(dose_popup, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(func() -> void: dose_popup.visible = false)


func set_hands_mode(mode: String) -> void:
	if mode.is_empty() or mode == "none" or not HANDS_TEXTURES.has(mode):
		hands_layer.visible = false
		_hands_walk_amount = 0.0
		_hands_tilt_rad = 0.0
		_hands_tremble = 0.0
		return
	var tex: Texture2D = HANDS_TEXTURES[mode]
	hands_texture.texture = tex
	if tex != null and tex.get_height() > 0:
		hands_aspect.ratio = float(tex.get_width()) / float(tex.get_height())
	hands_layer.visible = true


func trigger_punch(use_left: bool) -> void:
	set_hands_mode("pelea_1" if use_left else "pelea_2")
	hands_texture.pivot_offset = Vector2(hands_texture.size.x * 0.5, hands_texture.size.y)
	hands_texture.scale = Vector2(1.12, 1.12)
	var tw: Tween = create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(hands_texture, "scale", Vector2.ONE, 0.14)


func set_hands_motion(walk_amount: float, tilt_rad: float = 0.0, tremble_amount: float = 0.0) -> void:
	_hands_walk_amount = clampf(walk_amount, 0.0, 1.0)
	_hands_tilt_rad = tilt_rad
	_hands_tremble = clampf(tremble_amount, 0.0, 1.0)


func set_screen_cracks(alpha: float) -> void:
	crack_overlay.modulate.a = clampf(alpha, 0.0, 1.0)
	if alpha > 0.0:
		crack_overlay.queue_redraw()


func show_balance_meter(title: String = "EQUILIBRIO DE PIZZAS (A / D)", safe_limit: float = 0.35, drop_limit: float = 0.48) -> void:
	_balance_safe_limit = clampf(safe_limit, 0.12, 0.85)
	_balance_drop_limit = clampf(drop_limit, _balance_safe_limit + 0.04, 0.98)
	meter_title_label.text = title
	meter_title_label.add_theme_color_override("font_color", Color.WHITE)
	balance_track.visible = true
	qte_player_bar.visible = false
	qte_police_box.visible = false
	center_meter.visible = true
	_refresh_balance_zones()
	update_balance_meter(0.0, 0.0)


func update_balance_meter(normalized_value: float, danger_level: float = 0.0) -> void:
	# normalized_value en [-1.0, 1.0]: mueve la aguja dentro de BalanceTrack.
	_refresh_balance_zones()
	var clamped: float = clampf(normalized_value, -1.0, 1.0)
	var track_w: float = maxf(balance_track.size.x, balance_track.custom_minimum_size.x)
	var needle_w: float = balance_needle.size.x
	var center_x: float = (track_w - needle_w) * 0.5
	balance_needle.position.x = center_x + clamped * (track_w * 0.45)

	var abs_v: float = absf(clamped)
	var warn_red_at: float = lerpf(_balance_safe_limit, _balance_drop_limit, 0.55)
	if abs_v >= warn_red_at:
		balance_needle.color = Color("#ff3545")
	elif abs_v >= _balance_safe_limit:
		balance_needle.color = Color("#ffd147")
	else:
		balance_needle.color = Color("#00ff47")

	var shake_mag: float = clampf(danger_level, 0.0, 1.0) * 6.5 + (5.5 if abs_v >= _balance_safe_limit else 0.0)
	if shake_mag > 0.35:
		var jx: float = _rng.randf_range(-shake_mag, shake_mag)
		var jy: float = _rng.randf_range(-shake_mag * 0.5, shake_mag * 0.5)
		center_meter.offset_left = _meter_base_offset_left + jx
		center_meter.offset_right = _meter_base_offset_right + jx
		center_meter.offset_top = _meter_base_offset_top + jy
	else:
		center_meter.offset_left = _meter_base_offset_left
		center_meter.offset_right = _meter_base_offset_right
		center_meter.offset_top = _meter_base_offset_top


func _build_balance_danger_zones() -> void:
	if balance_track == null:
		return
	var red_fill := Color(0.82, 0.06, 0.12, 0.52)
	var red_line := Color(1.0, 0.22, 0.3, 0.96)

	_balance_danger_left = ColorRect.new()
	_balance_danger_left.name = "DangerZoneLeft"
	_balance_danger_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balance_danger_left.color = red_fill
	_balance_danger_left.anchor_left = 0.0
	_balance_danger_left.anchor_right = 0.5
	_balance_danger_left.anchor_top = 0.0
	_balance_danger_left.anchor_bottom = 1.0
	balance_track.add_child(_balance_danger_left)

	_balance_danger_right = ColorRect.new()
	_balance_danger_right.name = "DangerZoneRight"
	_balance_danger_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balance_danger_right.color = red_fill
	_balance_danger_right.anchor_left = 0.5
	_balance_danger_right.anchor_right = 1.0
	_balance_danger_right.anchor_top = 0.0
	_balance_danger_right.anchor_bottom = 1.0
	balance_track.add_child(_balance_danger_right)

	_balance_limit_line_l = ColorRect.new()
	_balance_limit_line_l.name = "DropLineLeft"
	_balance_limit_line_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balance_limit_line_l.color = red_line
	_balance_limit_line_l.anchor_left = 0.5
	_balance_limit_line_l.anchor_right = 0.5
	_balance_limit_line_l.anchor_top = 0.0
	_balance_limit_line_l.anchor_bottom = 1.0
	balance_track.add_child(_balance_limit_line_l)

	_balance_limit_line_r = ColorRect.new()
	_balance_limit_line_r.name = "DropLineRight"
	_balance_limit_line_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balance_limit_line_r.color = red_line
	_balance_limit_line_r.anchor_left = 0.5
	_balance_limit_line_r.anchor_right = 0.5
	_balance_limit_line_r.anchor_top = 0.0
	_balance_limit_line_r.anchor_bottom = 1.0
	balance_track.add_child(_balance_limit_line_r)

	balance_track.move_child(balance_needle, balance_track.get_child_count() - 1)
	_refresh_balance_zones()


func _refresh_balance_zones() -> void:
	if balance_track == null or balance_safe_zone == null:
		return
	var track_w: float = maxf(balance_track.size.x, balance_track.custom_minimum_size.x)
	var half_travel: float = track_w * 0.45
	var safe_px: float = _balance_safe_limit * half_travel
	var drop_px: float = _balance_drop_limit * half_travel

	balance_safe_zone.offset_left = -safe_px
	balance_safe_zone.offset_right = safe_px

	if _balance_danger_left != null:
		_balance_danger_left.offset_left = 0.0
		_balance_danger_left.offset_right = -drop_px
	if _balance_danger_right != null:
		_balance_danger_right.offset_left = drop_px
		_balance_danger_right.offset_right = 0.0
	if _balance_limit_line_l != null:
		_balance_limit_line_l.offset_left = -drop_px - 2.0
		_balance_limit_line_l.offset_right = -drop_px
	if _balance_limit_line_r != null:
		_balance_limit_line_r.offset_left = drop_px
		_balance_limit_line_r.offset_right = drop_px + 2.0


func set_balance_meter_title(title: String, color: Color = Color.WHITE) -> void:
	meter_title_label.text = title
	meter_title_label.add_theme_color_override("font_color", color)


func show_achievement_unlocked(title: String, desc: String) -> void:
	if _achievement_panel == null:
		return
	_achievement_title.text = "★ LOGRO OCULTO: %s ★" % title
	_achievement_desc.text = desc
	_achievement_panel.visible = true
	_achievement_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_achievement_panel.offset_top = -12.0
	_achievement_panel.offset_bottom = 78.0
	if _achievement_tween != null and _achievement_tween.is_valid():
		_achievement_tween.kill()
	_achievement_tween = create_tween()
	_achievement_tween.set_parallel(true)
	_achievement_tween.tween_property(_achievement_panel, "modulate:a", 1.0, 0.25)
	_achievement_tween.tween_property(_achievement_panel, "offset_top", 22.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_achievement_tween.tween_property(_achievement_panel, "offset_bottom", 112.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_achievement_tween.chain().tween_interval(3.0)
	_achievement_tween.chain().tween_property(_achievement_panel, "modulate:a", 0.0, 0.45)
	_achievement_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(_achievement_panel):
			_achievement_panel.visible = false
	)


func _build_achievement_banner() -> void:
	_achievement_panel = PanelContainer.new()
	_achievement_panel.name = "AchievementBanner"
	_achievement_panel.visible = false
	_achievement_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_achievement_panel.anchor_left = 0.5
	_achievement_panel.anchor_right = 0.5
	_achievement_panel.offset_left = -260.0
	_achievement_panel.offset_right = 260.0
	_achievement_panel.offset_top = 22.0
	_achievement_panel.offset_bottom = 112.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.02, 0.96)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color("#ffd84d")
	style.content_margin_left = 18.0
	style.content_margin_top = 12.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 12.0
	_achievement_panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	_achievement_panel.add_child(vbox)

	_achievement_title = Label.new()
	_achievement_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_achievement_title.add_theme_color_override("font_color", Color("#ffd84d"))
	_achievement_title.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_achievement_title)

	_achievement_desc = Label.new()
	_achievement_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_achievement_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_achievement_desc.add_theme_color_override("font_color", Color(0.92, 0.96, 0.9, 0.95))
	_achievement_desc.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_achievement_desc)

	add_child(_achievement_panel)


func start_ring_qte(key_label: String, prompt_text: String, duration: float = 1.25, screen_anchor: Vector2 = Vector2(0.5, 0.5)) -> void:
	if _ring_qte_root == null:
		return
	_ring_qte_active = true
	_ring_qte_target_key = key_label.to_upper()
	_ring_qte_elapsed = 0.0
	_ring_qte_duration = maxf(duration, 0.45)
	_ring_qte_result_timer = 0.0
	_set_ring_qte_anchor(screen_anchor)
	_ring_qte_prompt_label.text = prompt_text
	_ring_qte_key_label.text = _ring_qte_target_key
	_ring_qte_key_label.add_theme_color_override("font_color", Color.WHITE)
	_ring_qte_result_label.visible = false
	_ring_qte_root.visible = true
	_ring_qte_canvas.queue_redraw()


func _set_ring_qte_anchor(anchor_pos: Vector2) -> void:
	var ax: float = clampf(anchor_pos.x, 0.16, 0.84)
	var ay: float = clampf(anchor_pos.y, 0.24, 0.78)
	for ctrl: Control in [_ring_qte_canvas, _ring_qte_key_label, _ring_qte_result_label]:
		if ctrl != null:
			ctrl.anchor_left = ax
			ctrl.anchor_right = ax
			ctrl.anchor_top = ay
			ctrl.anchor_bottom = ay
	if _ring_qte_prompt_label != null:
		_ring_qte_prompt_label.anchor_left = 0.5
		_ring_qte_prompt_label.anchor_right = 0.5
		_ring_qte_prompt_label.anchor_top = 0.18
		_ring_qte_prompt_label.anchor_bottom = 0.18
		_ring_qte_prompt_label.offset_top = -18.0
		_ring_qte_prompt_label.offset_bottom = 20.0


func cancel_ring_qte() -> void:
	_ring_qte_active = false
	_ring_qte_result_timer = 0.0
	if _ring_qte_root != null:
		_ring_qte_root.visible = false


func is_ring_qte_active() -> bool:
	return _ring_qte_active


func submit_ring_qte_input(pressed_key: String) -> bool:
	if not _ring_qte_active:
		return false
	var ratio: float = clampf(_ring_qte_elapsed / maxf(_ring_qte_duration, 0.01), 0.0, 1.0)
	var key_match: bool = pressed_key.to_upper() == _ring_qte_target_key
	var in_window: bool = ratio >= 0.50 and ratio <= 0.90
	var is_perfect: bool = ratio >= 0.62 and ratio <= 0.80
	var ok: bool = key_match and in_window
	_finish_ring_qte(ok, is_perfect and ok)
	return ok


func _finish_ring_qte(success: bool, perfect: bool) -> void:
	_ring_qte_active = false
	_ring_qte_result_timer = 0.48
	_ring_qte_result_label.visible = true
	if success:
		_ring_qte_result_label.text = "¡PERFECTO!" if perfect else "¡LIBERADO!"
		_ring_qte_result_label.add_theme_color_override("font_color", Color("#00ff47") if perfect else Color("#ffd147"))
		_ring_qte_key_label.add_theme_color_override("font_color", Color("#00ff47"))
	else:
		_ring_qte_result_label.text = "¡FALLASTE!"
		_ring_qte_result_label.add_theme_color_override("font_color", Color("#ff3545"))
		_ring_qte_key_label.add_theme_color_override("font_color", Color("#ff3545"))
	_ring_qte_canvas.queue_redraw()
	ring_qte_resolved.emit(success, perfect)


func _update_ring_qte(delta: float) -> void:
	if _ring_qte_root == null or not _ring_qte_root.visible:
		return
	if _ring_qte_active:
		_ring_qte_elapsed += delta
		_ring_qte_canvas.queue_redraw()
		if _ring_qte_elapsed >= _ring_qte_duration:
			_finish_ring_qte(false, false)
	elif _ring_qte_result_timer > 0.0:
		_ring_qte_result_timer -= delta
		if _ring_qte_result_timer <= 0.0:
			_ring_qte_root.visible = false


func _keycode_to_qte_key(keycode: Key) -> String:
	match keycode:
		KEY_E:
			return "E"
		KEY_Q:
			return "Q"
		KEY_A:
			return "A"
		KEY_D:
			return "D"
	return ""


func _build_ring_qte_ui() -> void:
	_ring_qte_root = Control.new()
	_ring_qte_root.name = "RingQteOverlay"
	_ring_qte_root.visible = false
	_ring_qte_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_qte_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_ring_qte_root)

	_ring_qte_prompt_label = Label.new()
	_ring_qte_prompt_label.anchor_left = 0.5
	_ring_qte_prompt_label.anchor_right = 0.5
	_ring_qte_prompt_label.anchor_top = 0.5
	_ring_qte_prompt_label.anchor_bottom = 0.5
	_ring_qte_prompt_label.offset_left = -280.0
	_ring_qte_prompt_label.offset_right = 280.0
	_ring_qte_prompt_label.offset_top = -178.0
	_ring_qte_prompt_label.offset_bottom = -142.0
	_ring_qte_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ring_qte_prompt_label.add_theme_color_override("font_color", Color("#ffd84d"))
	_ring_qte_prompt_label.add_theme_font_size_override("font_size", 18)
	_ring_qte_root.add_child(_ring_qte_prompt_label)

	_ring_qte_canvas = Control.new()
	_ring_qte_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_qte_canvas.anchor_left = 0.5
	_ring_qte_canvas.anchor_right = 0.5
	_ring_qte_canvas.anchor_top = 0.5
	_ring_qte_canvas.anchor_bottom = 0.5
	_ring_qte_canvas.offset_left = -150.0
	_ring_qte_canvas.offset_right = 150.0
	_ring_qte_canvas.offset_top = -150.0
	_ring_qte_canvas.offset_bottom = 150.0
	_ring_qte_canvas.draw.connect(_draw_ring_qte)
	_ring_qte_root.add_child(_ring_qte_canvas)

	_ring_qte_key_label = Label.new()
	_ring_qte_key_label.anchor_left = 0.5
	_ring_qte_key_label.anchor_right = 0.5
	_ring_qte_key_label.anchor_top = 0.5
	_ring_qte_key_label.anchor_bottom = 0.5
	_ring_qte_key_label.offset_left = -64.0
	_ring_qte_key_label.offset_right = 64.0
	_ring_qte_key_label.offset_top = -26.0
	_ring_qte_key_label.offset_bottom = 26.0
	_ring_qte_key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ring_qte_key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ring_qte_key_label.add_theme_font_size_override("font_size", 32)
	_ring_qte_root.add_child(_ring_qte_key_label)

	_ring_qte_result_label = Label.new()
	_ring_qte_result_label.visible = false
	_ring_qte_result_label.anchor_left = 0.5
	_ring_qte_result_label.anchor_right = 0.5
	_ring_qte_result_label.anchor_top = 0.5
	_ring_qte_result_label.anchor_bottom = 0.5
	_ring_qte_result_label.offset_left = -180.0
	_ring_qte_result_label.offset_right = 180.0
	_ring_qte_result_label.offset_top = 86.0
	_ring_qte_result_label.offset_bottom = 122.0
	_ring_qte_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ring_qte_result_label.add_theme_font_size_override("font_size", 22)
	_ring_qte_root.add_child(_ring_qte_result_label)


func _draw_ring_qte() -> void:
	if _ring_qte_canvas == null:
		return
	var center: Vector2 = _ring_qte_canvas.size * 0.5
	var ratio: float = clampf(_ring_qte_elapsed / maxf(_ring_qte_duration, 0.01), 0.0, 1.0)
	var in_sweet: bool = ratio >= 0.50 and ratio <= 0.90

	# Fondo circular oscuro detrás de la tecla.
	_ring_qte_canvas.draw_circle(center, 44.0, Color(0.02, 0.03, 0.02, 0.88))

	# Zona objetivo (anillo verde entre radio 46 y 78, equivalente exacto a ratio [0.50, 0.90]).
	var zone_col: Color = Color(0.0, 1.0, 0.35, 0.38 if in_sweet else 0.18)
	_ring_qte_canvas.draw_arc(center, 62.0, 0.0, TAU, 48, zone_col, 30.0, true)
	_ring_qte_canvas.draw_arc(center, 46.0, 0.0, TAU, 48, Color(0.0, 1.0, 0.35, 0.92), 2.5, true)
	_ring_qte_canvas.draw_arc(center, 78.0, 0.0, TAU, 48, Color(0.0, 1.0, 0.35, 0.92), 2.5, true)

	# Anillo exterior que se contrae hacia la zona verde.
	if _ring_qte_active:
		var outer_r: float = lerpf(118.0, 38.0, ratio)
		var ring_col: Color = Color("#00ff47") if in_sweet else (Color("#ff4d5a") if ratio > 0.90 else Color("#ffd84d"))
		_ring_qte_canvas.draw_arc(center, outer_r, 0.0, TAU, 56, ring_col, 5.0, true)


func show_qte_meter(title: String = "FORCEJEO PARA LIBERARTE", show_police: bool = true) -> void:
	meter_title_label.text = title
	balance_track.visible = false
	qte_player_bar.visible = true
	qte_police_box.visible = show_police
	center_meter.visible = true
	update_qte_meter(0.0, 0.0)


func update_qte_meter(player_pct: float, police_pct: float = 0.0) -> void:
	qte_player_bar.value = clampf(player_pct, 0.0, 100.0)
	qte_police_bar.value = clampf(police_pct, 0.0, 100.0)
	qte_police_label.text = "ANGELA LLAMANDO A LA POLICÍA: %d%%" % int(police_pct)


func hide_center_meter() -> void:
	center_meter.visible = false


func set_boss_hud(visible_flag: bool, boss_hp_val: float = 100.0, boss_max_val: float = 100.0, p_hp: int = 6, p_max: int = 6, boss_status: String = "") -> void:
	boss_panel.visible = visible_flag
	if not visible_flag:
		return
	var b_max: float = maxf(boss_max_val, 1.0)
	var b_val: float = clampf(boss_hp_val, 0.0, b_max)
	boss_hp_bar.max_value = b_max
	boss_hp_bar.value = b_val
	var pct: int = int(round((b_val / b_max) * 100.0))
	if boss_status.is_empty():
		boss_hp_label.text = "ESSEL (ENTIDAD): %d%%" % pct
	else:
		boss_hp_label.text = "ESSEL [%s]: %d%%" % [boss_status, pct]

	var clamped_p_max: int = maxi(p_max, 1)
	var clamped_p: int = clampi(p_hp, 0, clamped_p_max)
	player_hp_bar.max_value = float(clamped_p_max)
	player_hp_bar.value = float(clamped_p)
	player_hp_label.text = "PATRICK: %d / %d" % [clamped_p, clamped_p_max]
	target_button.visible = visible_flag
	_refresh_anatomy_ui()


func flash_damage(flash_color: Color = Color(1.0, 0.08, 0.14, 0.42)) -> void:
	damage_flash.color = flash_color
	var tw: Tween = create_tween()
	tw.tween_property(damage_flash, "color:a", 0.0, 0.24)


func show_phone(messages: Array, time_str: String = "22:14", battery_str: String = "BAT 24%", animate_slide: bool = true) -> void:
	_phone_messages.clear()
	for raw_msg: Variant in messages:
		if not (raw_msg is Dictionary):
			continue
		var copy: Dictionary = (raw_msg as Dictionary).duplicate(true)
		if not copy.has("read"):
			copy["read"] = false
		_phone_messages.append(copy)
	phone_time_label.text = time_str
	phone_bat_label.text = battery_str
	set_phone_corrupted(false)
	clear_phone_replies()
	_rebuild_phone_list()
	phone_panel.visible = true
	_refresh_anatomy_ui()
	subtitle_panel.anchor_left = 0.04
	subtitle_panel.anchor_right = 0.60
	subtitle_panel.offset_left = 0.0
	subtitle_panel.offset_right = 0.0

	if animate_slide:
		phone_aspect.offset_top = 340.0
		phone_aspect.offset_bottom = 340.0
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.set_ease(Tween.EASE_OUT)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(phone_aspect, "offset_top", 0.0, 0.34)
		tw.tween_property(phone_aspect, "offset_bottom", 0.0, 0.34)
	else:
		phone_aspect.offset_top = 0.0
		phone_aspect.offset_bottom = 0.0


func hide_phone() -> void:
	phone_panel.visible = false
	_refresh_anatomy_ui()
	phone_aspect.offset_top = 0.0
	phone_aspect.offset_bottom = 0.0
	set_phone_corrupted(false)
	subtitle_panel.anchor_left = 0.17
	subtitle_panel.anchor_right = 0.83
	subtitle_panel.offset_left = 0.0
	subtitle_panel.offset_right = 0.0


func set_phone_corrupted(corrupted: bool) -> void:
	_phone_corrupted = corrupted
	phone_screen.add_theme_stylebox_override("panel", _corrupted_phone_style if corrupted else _normal_phone_style)
	phone_artwork.modulate = Color(1.0, 0.72, 0.72) if corrupted else Color.WHITE
	if corrupted:
		phone_heading_label.text = "ERROR // IA"
		phone_heading_label.add_theme_color_override("font_color", Color("#ff595e"))
	else:
		phone_heading_label.add_theme_color_override("font_color", Color.WHITE)
		_update_phone_heading()


func set_phone_replies(replies: Array) -> void:
	clear_phone_replies()
	for raw_reply: Variant in replies:
		var reply: String = str(raw_reply)
		var btn := Button.new()
		btn.text = "Enviar: " + reply
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(func() -> void: phone_reply_selected.emit(reply))
		phone_footer.add_child(btn)


func clear_phone_replies() -> void:
	for child: Node in phone_footer.get_children():
		child.queue_free()


func spawn_glitch_text(text: String = "", color: Color = Color("#00ff7f")) -> void:
	var chosen: String = text if not text.is_empty() else GLITCH_PHRASES[_rng.randi_range(0, GLITCH_PHRASES.size() - 1)]
	var lbl := Label.new()
	lbl.text = chosen
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color.BLACK)
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.add_theme_font_size_override("font_size", _rng.randi_range(18, 30))

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	lbl.position = Vector2(
		_rng.randf_range(0.08, 0.72) * vp_size.x,
		_rng.randf_range(0.14, 0.78) * vp_size.y
	)
	glitch_text_layer.add_child(lbl)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 34.0, 2.0)
	tw.tween_property(lbl, "modulate:a", 0.0, 2.0).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(lbl.queue_free)


func fade_to_black(duration: float = 0.4) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(fade_overlay, "modulate:a", 1.0, duration)
	await _fade_tween.finished


func fade_from_black(duration: float = 0.4) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	fade_overlay.modulate.a = 1.0
	_fade_tween = create_tween()
	_fade_tween.tween_property(fade_overlay, "modulate:a", 0.0, duration)
	await _fade_tween.finished


func _on_trip_intensity_changed(intensity: float) -> void:
	if not is_inside_tree():
		return
	if psychosis_overlay != null:
		# En modo PC baja, evita la copia de pantalla completa del shader cuando no hay viaje activo.
		psychosis_overlay.visible = (not GameState.low_spec_mode) or (intensity > 0.005)
	var mat := psychosis_overlay.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("trip_intensity", intensity)


func _on_settings_changed() -> void:
	_on_trip_intensity_changed(GameState.trip_intensity)


func _update_phone_heading() -> void:
	var unread: int = 0
	for m: Dictionary in _phone_messages:
		if not bool(m.get("read", false)):
			unread += 1
	if _phone_corrupted:
		phone_heading_label.text = "ERROR // PROMPT_GENERANDO..."
	elif unread > 0:
		phone_heading_label.text = "Bandeja (%d sin leer)" % unread
	else:
		phone_heading_label.text = "Mensajes leídos"


func _rebuild_phone_list() -> void:
	for child: Node in phone_list.get_children():
		child.queue_free()
	_update_phone_heading()

	for i: int in _phone_messages.size():
		var msg: Dictionary = _phone_messages[i]
		var is_read: bool = bool(msg.get("read", false))
		var is_urgent: bool = bool(msg.get("urgent", false))
		var sender: String = str(msg.get("sender", "Desconocido"))
		var body: String = str(msg.get("text", ""))

		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.custom_minimum_size = Vector2(0, 46)
		card.add_theme_font_size_override("font_size", 11)

		var badge: String = "URGENTE" if is_urgent else ("LEÍDO" if is_read else "NUEVO")
		var preview: String = body if (is_read or is_urgent) else "Clic para leer..."
		card.text = "%s [%s]\n%s" % [sender, badge, preview]

		var card_style := StyleBoxFlat.new()
		card_style.set_border_width_all(1)
		card_style.content_margin_left = 7
		card_style.content_margin_right = 7
		card_style.content_margin_top = 5
		card_style.content_margin_bottom = 5
		if is_urgent:
			card_style.bg_color = Color("#240308")
			card_style.border_color = Color("#ff3b4e")
		elif is_read:
			card_style.bg_color = Color(0.01, 0.03, 0.01, 0.88)
			card_style.border_color = Color(0.32, 0.45, 0.35, 0.85)
		else:
			card_style.bg_color = Color(0.0, 0.05, 0.02, 0.94)
			card_style.border_color = Color(0.0, 1.0, 0.28, 1.0)
		var hover_style := card_style.duplicate() as StyleBoxFlat
		hover_style.set_border_width_all(2)
		hover_style.border_color = Color.WHITE
		card.add_theme_stylebox_override("normal", card_style)
		card.add_theme_stylebox_override("hover", hover_style)
		card.add_theme_stylebox_override("pressed", hover_style)

		if not is_urgent:
			var idx: int = i
			card.pressed.connect(func() -> void: _on_phone_card_clicked(idx))
		phone_list.add_child(card)


func _on_phone_card_clicked(index: int) -> void:
	if index < 0 or index >= _phone_messages.size():
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep()
	var msg: Dictionary = _phone_messages[index]
	var was_all_read: bool = _are_all_messages_read()
	msg["read"] = true
	_rebuild_phone_list()
	phone_message_read.emit(index, msg)
	if not was_all_read and _are_all_messages_read():
		all_phone_messages_read.emit()


func _open_options() -> void:
	_saved_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	options_menu.open()


func _on_options_closed() -> void:
	get_tree().paused = false
	Input.mouse_mode = _saved_mouse_mode


func _refresh_anatomy_ui() -> void:
	if GameState.body == null or _limb_rects.is_empty():
		return
	var b: BodySystem = GameState.body
	stamina_bar.value = b.stamina
	target_button.visible = boss_panel.visible

	var has_fract: bool = false
	var has_bleed: bool = b.get_total_bleed() > 0.05
	for limb_id: int in _limb_rects:
		var rect: ColorRect = _limb_rects[limb_id]
		var ratio: float = b.get_limb_ratio(limb_id)
		var fract: bool = b.is_limb_fractured(limb_id) and not b.is_limb_splinted(limb_id)
		var bleed: bool = b.is_limb_bleeding(limb_id)
		if fract:
			has_fract = true
			rect.color = Color("#ff2e42")
		elif bleed or ratio < 0.45:
			rect.color = Color("#ff595e")
		elif ratio < 0.8:
			rect.color = Color("#f2d149")
		else:
			rect.color = Color("#00ff47")

	if b.blood <= 0.0:
		status_summary_label.text = "COLAPSO"
	elif has_bleed and has_fract:
		status_summary_label.text = "SANGRANDO (%d%%)" % int(round(b.blood))
	elif has_bleed:
		status_summary_label.text = "SANGRA (%d%%)" % int(round(b.blood))
	elif has_fract:
		status_summary_label.text = "FRACTURA"
	elif b.pain >= 50.0:
		status_summary_label.text = "ATURDIDO"
	elif not b.is_healthy():
		status_summary_label.text = "HERIDO"
	else:
		status_summary_label.text = "ESTABLE"

	var total_heals: int = b.get_total_heal_charges(GameState)
	heal_hint_label.text = "[F] Curar (%d)" % total_heals if total_heals > 0 else "Sin curas"

	var should_show: bool = (
		_anatomy_allowed
		and not phone_panel.visible
		and b.simulation_active
		and (not b.is_healthy() or boss_panel.visible or _anatomy_reveal_timer > 0.0)
	)
	anatomy_panel.visible = should_show


func _on_target_zone_changed(_zone_id: int) -> void:
	if GameState.body != null:
		target_button.text = "[TAB] %s" % GameState.body.get_target_zone_name()


func _on_body_limb_damaged(limb_id: int, fractured: bool) -> void:
	_refresh_anatomy_ui()
	if not auto_glitch_text_enabled:
		return
	var l_name: String = str(BodySystem.LIMB_META.get(limb_id, {}).get("name", "Cuerpo"))
	if fractured:
		show_body_toast("¡FRACTURA: %s!" % l_name.to_upper(), Color("#ff4d5a"))
	elif GameState.body != null and GameState.body.is_limb_bleeding(limb_id):
		show_body_toast("SANGRADO: %s" % l_name.to_upper(), Color("#ff4d5a"))


func _on_body_item_applied(_action_name: String, message: String) -> void:
	_refresh_anatomy_ui()
	show_body_toast(message, Color("#00ff47"))


func _are_all_messages_read() -> bool:
	for m: Dictionary in _phone_messages:
		if not bool(m.get("read", false)) and not bool(m.get("urgent", false)):
			return false
	return not _phone_messages.is_empty()


func _cache_styles() -> void:
	_normal_subtitle_style = (subtitle_panel.get_theme_stylebox("panel") as StyleBoxFlat).duplicate()
	_demon_subtitle_style = _normal_subtitle_style.duplicate()
	_demon_subtitle_style.bg_color = Color(0.14, 0.02, 0.03, 0.94)
	_demon_subtitle_style.border_color = Color("#ff4757")

	_normal_phone_style = (phone_screen.get_theme_stylebox("panel") as StyleBoxFlat).duplicate()
	_corrupted_phone_style = _normal_phone_style.duplicate()
	_corrupted_phone_style.bg_color = Color(0.16, 0.02, 0.05, 0.92)
	_corrupted_phone_style.border_color = Color("#ff3b4e")
