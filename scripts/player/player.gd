extends CharacterBody3D
## Controlador reutilizable en primera persona con head-bobbing opcional y modo estático para cinemáticas o bus.

signal stepped

@export_group("Movimiento")
@export var move_speed: float = 4.4
@export var gravity: float = 18.0
@export var jump_enabled: bool = true
@export var jump_velocity: float = 6.0
@export var mouse_sensitivity: float = 0.0024
@export var strafe_enabled: bool = true
@export var capture_mouse_on_ready: bool = false
@export var allow_click_capture: bool = true

@export_group("Head Bobbing")
@export var head_bob_enabled: bool = true
@export var bob_frequency: float = 9.0
@export var bob_amplitude: float = 0.038

@export_group("Modo Estático / Cinemática")
@export var static_mode: bool = false:
	set(value):
		static_mode = value
		if is_node_ready():
			_apply_static_mode_state()
@export var static_look_enabled: bool = true
@export var static_look_yaw_limit_deg: float = 26.0
@export var static_look_pitch_limit_deg: float = 14.0
@export var bus_vibration_amplitude: float = 0.0
@export var bus_vibration_frequency: float = 8.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var hand_anchor: Node3D = $Head/Camera3D/HandAnchor
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var _base_head_y: float = 1.55
var _bob_phase: float = 0.0
var _last_sin_sign: float = 0.0
var _elapsed: float = 0.0
var _pitch: float = 0.0
var _static_target_yaw: float = 0.0
var _static_target_pitch: float = 0.0
var _dash_timer: float = 0.0
var _dash_invuln_timer: float = 0.0
var _dash_dir: Vector3 = Vector3.ZERO
var _is_sprinting: bool = false


func _ready() -> void:
	_base_head_y = head.position.y
	_apply_static_mode_state()
	if capture_mouse_on_ready and not static_mode:
		set_mouse_captured(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		set_mouse_captured(false)
		return

	if static_mode:
		if static_look_enabled and event is InputEventMouseMotion:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_static_target_yaw = clampf(
					_static_target_yaw - event.relative.x * mouse_sensitivity,
					-deg_to_rad(static_look_yaw_limit_deg),
					deg_to_rad(static_look_yaw_limit_deg)
				)
				_static_target_pitch = clampf(
					_static_target_pitch - event.relative.y * mouse_sensitivity,
					-deg_to_rad(static_look_pitch_limit_deg),
					deg_to_rad(static_look_pitch_limit_deg)
				)
			else:
				var vp_size: Vector2 = get_viewport().get_visible_rect().size
				if vp_size.x > 0.0 and vp_size.y > 0.0:
					var nx: float = (event.position.x / vp_size.x) * 2.0 - 1.0
					var ny: float = (event.position.y / vp_size.y) * 2.0 - 1.0
					_static_target_yaw = -nx * deg_to_rad(static_look_yaw_limit_deg)
					_static_target_pitch = -ny * deg_to_rad(static_look_pitch_limit_deg)
		return

	if allow_click_capture and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			set_mouse_captured(true)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-80.0), deg_to_rad(80.0))
		camera.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _dash_invuln_timer > 0.0:
		_dash_invuln_timer -= delta

	if static_mode:
		velocity = Vector3.ZERO
		head.rotation.z = lerpf(head.rotation.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		if static_look_enabled:
			head.rotation.y = lerpf(head.rotation.y, _static_target_yaw, clampf(delta * 8.0, 0.0, 1.0))
			camera.rotation.x = lerpf(camera.rotation.x, _static_target_pitch, clampf(delta * 8.0, 0.0, 1.0))
		if bus_vibration_amplitude > 0.0:
			head.position.y = _base_head_y + sin(_elapsed * bus_vibration_frequency) * bus_vibration_amplitude
		else:
			head.position.y = lerpf(head.position.y, _base_head_y, clampf(delta * 10.0, 0.0, 1.0))
		return

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif jump_enabled and Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity
		stepped.emit()

	var forward_input: float = Input.get_axis("move_forward", "move_back")
	var strafe_input: float = Input.get_axis("move_left", "move_right") if strafe_enabled else 0.0
	var raw_dir := Vector3(strafe_input, 0.0, forward_input)
	var move_dir: Vector3 = (transform.basis * raw_dir).normalized() if raw_dir.length_squared() > 0.0 else Vector3.ZERO
	var is_moving: bool = move_dir.length_squared() > 0.01

	var b: BodySystem = GameState.body if has_node("/root/GameState") else null
	var body_mult: float = b.get_move_speed_multiplier() if b != null else 1.0
	var wants_sprint: bool = Input.is_action_pressed("sprint") and is_moving
	_is_sprinting = wants_sprint and (b == null or b.stamina > 1.0)
	if b != null:
		b.update_stamina(_is_sprinting, is_moving, delta)

	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity.x = _dash_dir.x * 11.6
		velocity.z = _dash_dir.z * 11.6
	else:
		var eff_speed: float = move_speed * body_mult * (1.28 if _is_sprinting else 1.0)
		velocity.x = move_dir.x * eff_speed
		velocity.z = move_dir.z * eff_speed
	move_and_slide()

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var limp_asym: float = b.get_limp_asymmetry() if b != null else 0.0
	if head_bob_enabled and is_on_floor() and horiz_speed > 0.25:
		var bob_freq: float = bob_frequency * (1.28 if _is_sprinting else 1.0)
		_bob_phase += delta * bob_freq
		var bob_sin: float = sin(_bob_phase)
		var amp: float = bob_amplitude * (1.0 + absf(limp_asym) * 0.75)
		head.position.y = _base_head_y + bob_sin * amp
		head.rotation.z = lerpf(head.rotation.z, limp_asym * 0.045 + bob_sin * limp_asym * 0.035, clampf(delta * 10.0, 0.0, 1.0))
		if _last_sin_sign >= 0.0 and bob_sin < 0.0:
			stepped.emit()
		_last_sin_sign = bob_sin
	else:
		head.position.y = lerpf(head.position.y, _base_head_y, clampf(delta * 10.0, 0.0, 1.0))
		head.rotation.z = lerpf(head.rotation.z, limp_asym * 0.025, clampf(delta * 8.0, 0.0, 1.0))


func is_sprinting() -> bool:
	return _is_sprinting


func is_dashing_invuln() -> bool:
	return _dash_invuln_timer > 0.0


func perform_dash() -> bool:
	if static_mode or _dash_timer > 0.0:
		return false
	var b: BodySystem = GameState.body if has_node("/root/GameState") else null
	if b != null and not b.spend_stamina(22.0):
		return false
	var forward_input: float = Input.get_axis("move_forward", "move_back")
	var strafe_input: float = Input.get_axis("move_left", "move_right") if strafe_enabled else 0.0
	var raw_dir := Vector3(strafe_input, 0.0, forward_input)
	if raw_dir.length_squared() > 0.01:
		_dash_dir = (transform.basis * raw_dir).normalized()
	else:
		_dash_dir = (transform.basis * Vector3.BACK).normalized()
	_dash_timer = 0.2
	_dash_invuln_timer = 0.28
	return true


func set_static_mode(enabled: bool, allow_look: bool = true) -> void:
	static_look_enabled = allow_look
	static_mode = enabled


func set_mouse_captured(captured: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func get_hand_anchor() -> Node3D:
	return hand_anchor


func set_camera_fov(fov_deg: float) -> void:
	camera.fov = fov_deg


func apply_recoil(pitch_delta: float, yaw_delta: float = 0.0) -> void:
	_pitch = clampf(_pitch + pitch_delta, deg_to_rad(-80.0), deg_to_rad(80.0))
	camera.rotation.x = _pitch
	if not is_zero_approx(yaw_delta):
		rotate_y(yaw_delta)


func _apply_static_mode_state() -> void:
	if static_mode:
		velocity = Vector3.ZERO
		collision_shape.disabled = true
		head.rotation.y = 0.0
		camera.rotation.x = 0.0
		_static_target_yaw = 0.0
		_static_target_pitch = 0.0
		set_mouse_captured(false)
	else:
		collision_shape.disabled = false
		head.rotation.y = 0.0
		_pitch = camera.rotation.x
