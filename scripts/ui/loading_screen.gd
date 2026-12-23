extends CanvasLayer
## Pantalla de carga global animada con progreso real, indicador giratorio y tiempo estimado (ETA).

const SCENE_TITLES: Dictionary = {
	"res://scenes/main_menu.tscn": "MENÚ PRINCIPAL",
	"res://scenes/acts/prologue_day1.tscn": "ACTO 1 — DÍA 1: CASA DE ANGELA",
	"res://scenes/acts/prologue_day2.tscn": "ACTO 1 — DÍA 2: MALL, LASER TAG Y PARQUE",
	"res://scenes/acts/act1_bus.tscn": "ACTO 1 — BUS NOCTURNO",
	"res://scenes/acts/act1_streets.tscn": "ACTO 1 — CALLES NOCTURNAS",
	"res://scenes/acts/act2_house.tscn": "ACTO 2 — CASA DE AIORIA MUJER",
	"res://scenes/acts/act3_room.tscn": "ACTO 3 — EL CUARTO",
	"res://scenes/acts/act4_backrooms.tscn": "ACTO 4 — BACKROOMS",
	"res://scenes/acts/act4_eyes_room.tscn": "ZONA 1 — CUARTO DE OJOS",
	"res://scenes/acts/act5_boss.tscn": "ACTO 5 — JEFE FINAL: ESSEL",
	"res://scenes/acts/act6_hospital.tscn": "ACTO 6 — EL HOSPITAL",
	"res://scenes/acts/act7_doom_streets.tscn": "ACTO 7 — ESCAPE DOOM",
	"res://scenes/acts/act8_final_room.tscn": "ACTO FINAL — EL CUARTO VACÍO"
}

const LOADING_TIPS: PackedStringArray = [
	"Consejo: Pulsa [F] para curar automáticamente la herida más urgente.",
	"Consejo: Usa [Q] o Clic Derecho en persecuciones para empujar o esquivar.",
	"Consejo: Pulsa [Tab] en combate para cambiar la zona objetivo.",
	"Consejo: Pulsa [Esc] para liberar el cursor o abrir Opciones.",
	"Consejo: En Opciones puedes cambiar la resolución retro del pixelado."
]

@onready var root_control: Control = $Root
@onready var spinner: Control = $Root/CenterContainer/Card/VBox/HeaderRow/Spinner
@onready var act_title_label: Label = $Root/CenterContainer/Card/VBox/HeaderRow/TitleCol/ActTitleLabel
@onready var status_label: Label = $Root/CenterContainer/Card/VBox/HeaderRow/TitleCol/StatusLabel
@onready var progress_bar: ProgressBar = $Root/CenterContainer/Card/VBox/ProgressBar
@onready var percent_label: Label = $Root/CenterContainer/Card/VBox/MetaRow/PercentLabel
@onready var eta_label: Label = $Root/CenterContainer/Card/VBox/MetaRow/EtaLabel
@onready var tip_label: Label = $Root/CenterContainer/Card/VBox/TipLabel

var _active: bool = false
var _spin_angle: float = 0.0
var _elapsed: float = 0.0
var _displayed_progress: float = 0.0
var _target_progress: float = 0.0
var _status_base: String = "Cargando recursos 3D"
var _smoothed_eta: float = -1.0
var _fade_tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	visible = false
	root_control.modulate.a = 0.0
	spinner.draw.connect(_draw_spinner)


func _process(delta: float) -> void:
	if not visible:
		return
	_spin_angle = fmod(_spin_angle + delta * 5.2, TAU)
	spinner.queue_redraw()

	if _active:
		_elapsed += delta
		var lerp_speed: float = 8.5 if _target_progress >= 0.99 else 5.5
		_displayed_progress = lerpf(_displayed_progress, _target_progress, clampf(delta * lerp_speed, 0.0, 1.0))
		if absf(_target_progress - _displayed_progress) < 0.004:
			_displayed_progress = _target_progress
		_refresh_labels()


func begin_loading(scene_path: String) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_active = true
	_elapsed = 0.0
	_displayed_progress = 0.02
	_target_progress = 0.06
	_smoothed_eta = -1.0
	_status_base = "Cargando escena y recursos 3D"

	act_title_label.text = str(SCENE_TITLES.get(scene_path, "CARGANDO ESCENA"))
	tip_label.text = LOADING_TIPS[_rng.randi_range(0, LOADING_TIPS.size() - 1)]
	root_control.modulate.a = 1.0
	visible = true
	_refresh_labels()
	spinner.queue_redraw()


func update_load_progress(raw_ratio: float) -> void:
	# Reserva 0%–90% para lectura en hilo de fondo y 90%–100% para instanciación/shaders.
	var mapped: float = clampf(raw_ratio, 0.0, 1.0) * 0.90
	_target_progress = maxf(_target_progress, maxf(0.06, mapped))
	_status_base = "Cargando escena y recursos 3D"

	if raw_ratio > 0.06 and raw_ratio < 0.99 and _elapsed > 0.15:
		var raw_eta: float = (_elapsed * (1.0 - raw_ratio) / maxf(raw_ratio, 0.06)) + 0.4
		raw_eta = clampf(raw_eta, 0.5, 45.0)
		_smoothed_eta = raw_eta if _smoothed_eta < 0.0 else lerpf(_smoothed_eta, raw_eta, 0.2)
	_refresh_labels()


func set_finalizing() -> void:
	_target_progress = 0.96
	_displayed_progress = maxf(_displayed_progress, 0.92)
	_status_base = "Inicializando escena y shaders"
	_smoothed_eta = 0.5
	_refresh_labels()


func set_complete() -> void:
	_target_progress = 1.0
	_displayed_progress = 1.0
	_status_base = "Listo"
	_smoothed_eta = 0.0
	_refresh_labels()


func finish_loading(fade_duration: float = 0.24) -> void:
	_active = false
	set_complete()
	if not visible:
		return
	if fade_duration <= 0.0 or DisplayServer.get_name() == "headless":
		root_control.modulate.a = 0.0
		visible = false
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(root_control, "modulate:a", 0.0, fade_duration)
	await _fade_tween.finished
	if not _active:
		visible = false


func _refresh_labels() -> void:
	var pct: int = clampi(int(round(_displayed_progress * 100.0)), 0, 100)
	progress_bar.value = float(pct)
	percent_label.text = "%d%%" % pct

	var dots_count: int = (int(floor(_elapsed * 3.0)) % 3) + 1
	var dots: String = ".".repeat(dots_count) if pct < 100 else ""
	status_label.text = "%s%s" % [_status_base, dots]

	if pct >= 100:
		eta_label.text = "Iniciando..."
	elif _smoothed_eta >= 0.0:
		var secs: int = maxi(1, int(ceil(_smoothed_eta)))
		eta_label.text = "Tiempo aprox.: ~%ds" % secs
	elif _elapsed < 1.2:
		eta_label.text = "Tiempo aprox.: ~1–3s"
	else:
		eta_label.text = "Tiempo aprox.: unos segundos..."


func _draw_spinner() -> void:
	var center: Vector2 = spinner.size * 0.5
	var radius: float = minf(spinner.size.x, spinner.size.y) * 0.38
	var segs: int = 12
	for i: int in segs:
		var a: float = _spin_angle - (float(i) / float(segs)) * TAU
		var fade: float = 1.0 - (float(i) / float(segs))
		var col := Color(0.0, 1.0, 0.35, 0.14 + 0.86 * fade * fade)
		var p1: Vector2 = center + Vector2(cos(a), sin(a)) * (radius * 0.52)
		var p2: Vector2 = center + Vector2(cos(a), sin(a)) * radius
		spinner.draw_line(p1, p2, col, 3.0, false)
