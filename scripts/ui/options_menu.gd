extends CanvasLayer
## Menú reutilizable de opciones de Audio y Gráficos (se sincroniza con GameState y user://settings.cfg).

signal closed

@onready var btn_mute: Button = $CenterBox/Margin/VBox/MuteRow/MuteButton
@onready var slider_master: HSlider = $CenterBox/Margin/VBox/MasterRow/MasterSlider
@onready var lbl_master: Label = $CenterBox/Margin/VBox/MasterRow/MasterVal
@onready var slider_voice: HSlider = $CenterBox/Margin/VBox/VoiceRow/VoiceSlider
@onready var lbl_voice: Label = $CenterBox/Margin/VBox/VoiceRow/VoiceVal
@onready var btn_pixel: Button = $CenterBox/Margin/VBox/PixelToggleRow/PixelButton
@onready var opt_pixel_res: OptionButton = $CenterBox/Margin/VBox/PixelResRow/PixelResOption
@onready var opt_res: OptionButton = $CenterBox/Margin/VBox/ResRow/ResOption
@onready var btn_fullscreen: Button = $CenterBox/Margin/VBox/FullscreenRow/FullscreenButton
@onready var btn_vsync: Button = $CenterBox/Margin/VBox/VsyncRow/VsyncButton
@onready var btn_low_spec: Button = $CenterBox/Margin/VBox/LowSpecRow/LowSpecButton
@onready var btn_close: Button = $CenterBox/Margin/VBox/CloseButton

var _syncing: bool = false


func _ready() -> void:
	opt_pixel_res.clear()
	for preset: Dictionary in GameState.PIXEL_RES_PRESETS:
		opt_pixel_res.add_item(str(preset.get("label", "240p")))

	opt_res.clear()
	for res: Vector2i in GameState.WINDOW_RESOLUTIONS:
		opt_res.add_item("%d × %d" % [res.x, res.y])

	btn_mute.pressed.connect(_on_mute_pressed)
	slider_master.value_changed.connect(_on_master_changed)
	slider_voice.value_changed.connect(_on_voice_changed)
	btn_pixel.pressed.connect(_on_pixel_pressed)
	opt_pixel_res.item_selected.connect(_on_pixel_res_selected)
	opt_res.item_selected.connect(_on_res_selected)
	btn_fullscreen.pressed.connect(_on_fullscreen_pressed)
	btn_vsync.pressed.connect(_on_vsync_pressed)
	btn_low_spec.pressed.connect(_on_low_spec_pressed)
	btn_close.pressed.connect(close)
	_sync_from_state()


func open() -> void:
	_sync_from_state()
	visible = true
	btn_close.grab_focus()


func close() -> void:
	visible = false
	GameState.save_settings()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _sync_from_state() -> void:
	_syncing = true
	btn_mute.text = "SILENCIADO" if GameState.audio_muted else "ACTIVADO"
	slider_master.value = GameState.master_volume
	lbl_master.text = "%d%%" % int(round(GameState.master_volume * 100.0))
	slider_voice.value = GameState.voice_volume
	lbl_voice.text = "%d%%" % int(round(GameState.voice_volume * 100.0))
	btn_pixel.text = "ACTIVADO" if GameState.pixel_enabled else "DESACTIVADO"
	opt_pixel_res.selected = clampi(GameState.pixel_res_index, 0, opt_pixel_res.item_count - 1)
	opt_pixel_res.disabled = not GameState.pixel_enabled
	opt_res.selected = clampi(GameState.resolution_index, 0, opt_res.item_count - 1)
	opt_res.disabled = GameState.fullscreen_enabled
	btn_fullscreen.text = "PANTALLA COMPLETA" if GameState.fullscreen_enabled else "VENTANA"
	btn_vsync.text = "ACTIVADO" if GameState.vsync_enabled else "DESACTIVADO"
	btn_low_spec.text = "ACTIVADO" if GameState.low_spec_mode else "DESACTIVADO"
	_syncing = false


func _on_mute_pressed() -> void:
	GameState.audio_muted = not GameState.audio_muted
	GameState.apply_settings(false)
	GameState.save_settings()
	_sync_from_state()


func _on_master_changed(val: float) -> void:
	if _syncing:
		return
	GameState.master_volume = val
	lbl_master.text = "%d%%" % int(round(val * 100.0))
	GameState.apply_settings(false)
	GameState.save_settings()


func _on_voice_changed(val: float) -> void:
	if _syncing:
		return
	GameState.voice_volume = val
	lbl_voice.text = "%d%%" % int(round(val * 100.0))
	GameState.apply_settings(false)
	GameState.save_settings()


func _on_pixel_pressed() -> void:
	GameState.pixel_enabled = not GameState.pixel_enabled
	GameState.apply_settings(false)
	GameState.save_settings()
	_sync_from_state()


func _on_pixel_res_selected(idx: int) -> void:
	if _syncing:
		return
	GameState.pixel_res_index = idx
	GameState.apply_settings(false)
	GameState.save_settings()


func _on_res_selected(idx: int) -> void:
	if _syncing:
		return
	GameState.resolution_index = idx
	GameState.fullscreen_enabled = false
	GameState.apply_settings(true)
	GameState.save_settings()
	_sync_from_state()


func _on_fullscreen_pressed() -> void:
	GameState.fullscreen_enabled = not GameState.fullscreen_enabled
	GameState.apply_settings(true)
	GameState.save_settings()
	_sync_from_state()


func _on_vsync_pressed() -> void:
	GameState.vsync_enabled = not GameState.vsync_enabled
	GameState.apply_settings(true)
	GameState.save_settings()
	_sync_from_state()


func _on_low_spec_pressed() -> void:
	GameState.low_spec_mode = not GameState.low_spec_mode
	GameState.apply_settings(false)
	GameState.save_settings()
	_sync_from_state()
