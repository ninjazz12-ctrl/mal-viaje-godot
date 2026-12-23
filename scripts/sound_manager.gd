extends Node
## Autoload de audio procedural (sin archivos externos) y cola de voces usando AudioStreamPlayer.

signal voice_clip_started(index: int)
signal voice_queue_finished

const MIX_RATE: float = 22050.0
const BUFFER_SECONDS: float = 0.22
const SHOTGUN_BLAST_STREAM: AudioStream = preload("res://assets/audio/escopeta/shotgun_blast.ogg")
const SHOTGUN_PUMP_STREAM: AudioStream = preload("res://assets/audio/escopeta/shotgun_pump.ogg")
const BARK_VOICE_STREAM: AudioStream = preload("res://assets/audio/voces/otras voces/ladrido.ogg")
const HAUNT_VOICE_STREAMS: Array[AudioStream] = [
	preload("res://assets/audio/voces/otras voces/ay ay.ogg"),
	preload("res://assets/audio/voces/otras voces/es comun.ogg"),
	preload("res://assets/audio/voces/otras voces/i_hate_people.ogg"),
	BARK_VOICE_STREAM,
	preload("res://assets/audio/voces/otras voces/me_encanta6.ogg"),
	preload("res://assets/audio/voces/otras voces/mira.ogg"),
	preload("res://assets/audio/voces/otras voces/random.ogg"),
	preload("res://assets/audio/voces/otras voces/risita.ogg")
]

enum AmbientMode { NONE, BUS, STREET, HORROR, FLUORESCENT, SIREN, EKG }

var muted: bool = false:
	set(value):
		muted = value
		if _ambient_player != null:
			_ambient_player.volume_db = -80.0 if muted else 0.0
		if _sfx_player != null:
			_sfx_player.volume_db = -80.0 if muted else 0.0
		if _voice_player != null:
			_voice_player.volume_db = -80.0 if muted else 0.0
		if _demon_player != null:
			_demon_player.volume_db = -80.0 if muted else _demon_target_db
		if _haunt_player != null:
			_haunt_player.volume_db = -80.0 if muted else _haunt_target_db
		if _weapon_player != null:
			_weapon_player.volume_db = -80.0 if muted else 1.5
		if _pump_player != null:
			_pump_player.volume_db = -80.0 if muted else -1.5

var _ambient_mode: AmbientMode = AmbientMode.NONE
var _horror_intensity: float = 0.2
var _ambient_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _voice_bus_idx: int = -1
var _voice_distort_fx: AudioEffectDistortion
var _voice_pitch_fx: AudioEffectPitchShift
var _voice_reverb_fx: AudioEffectReverb
var _voice_distortion_amount: float = 0.0
var _voice_fx_enabled: bool = false
var _voice_queue: Array[AudioStream] = []
var _voice_index: int = -1
var _voice_gap: float = 0.2
var _voice_queue_id: int = 0

var _demon_player: AudioStreamPlayer
var _demon_bus_idx: int = -1
var _demon_pitch_fx: AudioEffectPitchShift
var _demon_delay_fx: AudioEffectDelay
var _demon_reverb_fx: AudioEffectReverb
var _demon_distort_fx: AudioEffectDistortion
var _demon_lp_fx: AudioEffectLowPassFilter
var _demon_loop_stream: AudioStream = null
var _demon_loop_active: bool = false
var _demon_pause_timer: float = 0.0
var _demon_mod_timer: float = 0.0
var _demon_garble_timer: float = 0.0
var _demon_garbled: bool = false
var _demon_target_db: float = -2.0
var _haunt_player: AudioStreamPlayer
var _weapon_player: AudioStreamPlayer
var _pump_player: AudioStreamPlayer
var _haunt_active: bool = false
var _haunt_min_gap: float = 4.2
var _haunt_max_gap: float = 10.5
var _haunt_timer: float = 2.0
var _haunt_target_db: float = -4.5
var _last_haunt_idx: int = -1
var _ambient_phase_a: float = 0.0
var _ambient_phase_b: float = 0.0
var _ambient_lp_state: float = 0.0
var _active_sfx: Array[Dictionary] = []
var _zero_frames: PackedVector2Array = PackedVector2Array()
var _ambient_frames: PackedVector2Array = PackedVector2Array()
var _sfx_frames: PackedVector2Array = PackedVector2Array()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ambient_player = _create_generator_player("AmbientGenerator")
	_sfx_player = _create_generator_player("SfxGenerator")
	_setup_voice_bus()
	_setup_demon_bus()
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoicePlayer"
	_voice_player.bus = &"Voice"
	_voice_player.finished.connect(_on_voice_finished)
	_demon_player = AudioStreamPlayer.new()
	_demon_player.name = "DemonVoicePlayer"
	_demon_player.bus = &"DemonVoice"
	_demon_player.finished.connect(_on_demon_voice_finished)
	_haunt_player = AudioStreamPlayer.new()
	_haunt_player.name = "RandomHauntVoicePlayer"
	_haunt_player.bus = &"Voice"
	_weapon_player = AudioStreamPlayer.new()
	_weapon_player.name = "ShotgunBlastPlayer"
	_pump_player = AudioStreamPlayer.new()
	_pump_player.name = "ShotgunPumpPlayer"
	add_child(_ambient_player)
	add_child(_sfx_player)
	add_child(_voice_player)
	add_child(_demon_player)
	add_child(_haunt_player)
	add_child(_weapon_player)
	add_child(_pump_player)
	_ambient_player.play()
	_sfx_player.play()


func _exit_tree() -> void:
	stop_voice()
	stop_demon_voice()
	stop_random_haunt_voices()
	for bus_name: StringName in [&"DemonVoice", &"Voice"]:
		var idx: int = AudioServer.get_bus_index(bus_name)
		if idx != -1:
			AudioServer.remove_bus(idx)
	_voice_bus_idx = -1
	_demon_bus_idx = -1
	_voice_distort_fx = null
	_voice_pitch_fx = null
	_voice_reverb_fx = null
	_demon_pitch_fx = null
	_demon_delay_fx = null
	_demon_reverb_fx = null
	_demon_distort_fx = null
	_demon_lp_fx = null
	if _ambient_player != null:
		_ambient_player.stop()
		_ambient_player.stream = null
	if _sfx_player != null:
		_sfx_player.stop()
		_sfx_player.stream = null


func _process(delta: float) -> void:
	_fill_ambient_buffer()
	_fill_sfx_buffer()
	_update_demon_voice(delta)
	_update_haunt_voices(delta)


func toggle_mute() -> bool:
	muted = not muted
	return muted


func start_bus_engine() -> void:
	_ambient_mode = AmbientMode.BUS


func start_street_ambient() -> void:
	_ambient_mode = AmbientMode.STREET


func start_horror_drone(intensity: float = 0.3) -> void:
	_horror_intensity = clampf(intensity, 0.0, 1.0)
	_ambient_mode = AmbientMode.HORROR


func start_backrooms_buzz(flicker_intensity: float = 0.25) -> void:
	_horror_intensity = clampf(flicker_intensity, 0.0, 1.0)
	_ambient_phase_a = 0.0
	_ambient_phase_b = 0.0
	_ambient_mode = AmbientMode.FLUORESCENT


func start_police_siren() -> void:
	_ambient_phase_a = 0.0
	_ambient_phase_b = 0.0
	_ambient_mode = AmbientMode.SIREN


func start_hospital_ekg() -> void:
	_ambient_phase_a = 0.0
	_ambient_phase_b = 0.0
	_ambient_mode = AmbientMode.EKG


func stop_loops() -> void:
	_ambient_mode = AmbientMode.NONE
	stop_voice()
	stop_demon_voice()
	stop_random_haunt_voices()


func start_random_haunt_voices(min_gap: float = 4.2, max_gap: float = 10.5, base_db: float = -4.5, initial_delay: float = 2.0) -> void:
	_haunt_active = true
	_haunt_min_gap = maxf(0.8, min_gap)
	_haunt_max_gap = maxf(_haunt_min_gap, max_gap)
	_haunt_target_db = base_db
	_haunt_timer = maxf(0.05, initial_delay)


func stop_random_haunt_voices() -> void:
	_haunt_active = false
	_haunt_timer = 0.0
	if _haunt_player != null:
		_haunt_player.stop()
		_haunt_player.stream = null


func play_random_haunt_voice(specific_stream: AudioStream = null, base_db: float = -4.5) -> void:
	if _haunt_player == null or HAUNT_VOICE_STREAMS.is_empty():
		return
	var stream: AudioStream = specific_stream
	if stream == null:
		var idx: int = _rng.randi_range(0, HAUNT_VOICE_STREAMS.size() - 1)
		if HAUNT_VOICE_STREAMS.size() > 1 and idx == _last_haunt_idx:
			idx = (idx + _rng.randi_range(1, HAUNT_VOICE_STREAMS.size() - 1)) % HAUNT_VOICE_STREAMS.size()
		_last_haunt_idx = idx
		stream = HAUNT_VOICE_STREAMS[idx]
	_haunt_target_db = base_db + _rng.randf_range(-1.8, 1.4)
	_haunt_player.stream = stream
	_haunt_player.volume_db = -80.0 if muted else _haunt_target_db
	_haunt_player.pitch_scale = _rng.randf_range(0.86, 1.14)
	_haunt_player.play()


func _update_haunt_voices(delta: float) -> void:
	if not _haunt_active or _haunt_player == null or _haunt_player.playing:
		return
	_haunt_timer -= delta
	if _haunt_timer <= 0.0:
		play_random_haunt_voice(null, _haunt_target_db)
		_haunt_timer = _rng.randf_range(_haunt_min_gap, _haunt_max_gap)


func play_voice(stream: AudioStream, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if stream == null:
		return
	_voice_queue.clear()
	_voice_index = 0
	_voice_player.stream = stream
	_voice_player.volume_db = -80.0 if muted else volume_db
	_voice_player.pitch_scale = pitch_scale
	_voice_player.play()
	voice_clip_started.emit(0)


func play_voice_queue(streams: Array, gap_seconds: float = 0.2) -> void:
	stop_voice()
	_voice_gap = maxf(gap_seconds, 0.0)
	for raw: Variant in streams:
		if raw is AudioStream:
			_voice_queue.append(raw as AudioStream)
	if _voice_queue.is_empty():
		voice_queue_finished.emit()
		return
	_voice_queue_id += 1
	_voice_index = 0
	_play_current_queued_voice()


func stop_voice() -> void:
	_voice_queue_id += 1
	_voice_queue.clear()
	_voice_index = -1
	set_voice_distortion(0.0)
	if _voice_player != null:
		_voice_player.stop()
		_voice_player.stream = null


func set_voice_distortion(amount: float, wobble_phase: float = 0.0) -> void:
	_voice_distortion_amount = clampf(amount, 0.0, 1.0)
	if _voice_bus_idx < 0:
		return
	var active: bool = _voice_distortion_amount > 0.01
	if active != _voice_fx_enabled:
		_voice_fx_enabled = active
		AudioServer.set_bus_effect_enabled(_voice_bus_idx, 0, active)
		AudioServer.set_bus_effect_enabled(_voice_bus_idx, 1, active)
		AudioServer.set_bus_effect_enabled(_voice_bus_idx, 2, active)
	if not active:
		if _voice_player != null:
			_voice_player.pitch_scale = 1.0
		return

	_voice_distort_fx.drive = lerpf(0.08, 0.88, _voice_distortion_amount)
	_voice_distort_fx.pre_gain = lerpf(0.0, 7.0, _voice_distortion_amount)
	_voice_distort_fx.post_gain = lerpf(0.0, -5.0, _voice_distortion_amount)

	var wobble: float = sin(wobble_phase) * 0.06 * _voice_distortion_amount
	_voice_pitch_fx.pitch_scale = clampf(lerpf(1.0, 0.72, _voice_distortion_amount) + wobble, 0.5, 1.2)
	_voice_reverb_fx.wet = lerpf(0.0, 0.42, _voice_distortion_amount)
	_voice_reverb_fx.dry = lerpf(1.0, 0.68, _voice_distortion_amount)

	if _voice_player != null:
		_voice_player.pitch_scale = lerpf(1.0, 0.88, _voice_distortion_amount)


func _setup_voice_bus() -> void:
	_voice_bus_idx = AudioServer.get_bus_index(&"Voice")
	if _voice_bus_idx == -1:
		AudioServer.add_bus()
		_voice_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_voice_bus_idx, &"Voice")
		AudioServer.set_bus_send(_voice_bus_idx, &"Master")

	while AudioServer.get_bus_effect_count(_voice_bus_idx) > 0:
		AudioServer.remove_bus_effect(_voice_bus_idx, 0)

	_voice_distort_fx = AudioEffectDistortion.new()
	_voice_distort_fx.mode = AudioEffectDistortion.MODE_OVERDRIVE
	_voice_pitch_fx = AudioEffectPitchShift.new()
	_voice_reverb_fx = AudioEffectReverb.new()
	_voice_reverb_fx.room_size = 0.68
	_voice_reverb_fx.damping = 0.35

	AudioServer.add_bus_effect(_voice_bus_idx, _voice_distort_fx)
	AudioServer.add_bus_effect(_voice_bus_idx, _voice_pitch_fx)
	AudioServer.add_bus_effect(_voice_bus_idx, _voice_reverb_fx)
	_voice_fx_enabled = true
	set_voice_distortion(0.0)


func start_demon_voice_loop(stream: AudioStream, base_db: float = -1.0) -> void:
	if stream == null:
		return
	_demon_loop_stream = stream
	_demon_loop_active = true
	_demon_target_db = base_db
	_demon_pause_timer = 0.0
	_play_demon_clip(stream)


func play_demon_burst(stream: AudioStream, base_db: float = 2.0) -> void:
	if stream == null:
		return
	_demon_loop_active = false
	_demon_target_db = base_db
	_demon_garbled = true
	_apply_demon_fx_state(0.62, 1.0)
	_play_demon_clip(stream, true)


func set_demon_voice_proximity(proximity: float) -> void:
	# proximity en [0.0, 1.0]: aumenta volumen y cercanía conforme se acerca el demonio.
	var p: float = clampf(proximity, 0.0, 1.0)
	_demon_target_db = lerpf(-9.0, 3.0, p)
	if _demon_player != null:
		_demon_player.volume_db = -80.0 if muted else _demon_target_db


func stop_demon_voice() -> void:
	_demon_loop_active = false
	_demon_loop_stream = null
	_demon_pause_timer = 0.0
	if _demon_player != null:
		_demon_player.stop()
		_demon_player.stream = null


func _setup_demon_bus() -> void:
	_demon_bus_idx = AudioServer.get_bus_index(&"DemonVoice")
	if _demon_bus_idx == -1:
		AudioServer.add_bus()
		_demon_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_demon_bus_idx, &"DemonVoice")
		AudioServer.set_bus_send(_demon_bus_idx, &"Master")

	while AudioServer.get_bus_effect_count(_demon_bus_idx) > 0:
		AudioServer.remove_bus_effect(_demon_bus_idx, 0)

	_demon_pitch_fx = AudioEffectPitchShift.new()
	_demon_delay_fx = AudioEffectDelay.new()
	_demon_delay_fx.dry = 0.82
	_demon_delay_fx.tap1_active = true
	_demon_delay_fx.tap1_delay_ms = 210.0
	_demon_delay_fx.tap1_level_db = -5.5
	_demon_delay_fx.tap2_active = true
	_demon_delay_fx.tap2_delay_ms = 430.0
	_demon_delay_fx.tap2_level_db = -10.5
	_demon_delay_fx.feedback_active = true
	_demon_delay_fx.feedback_delay_ms = 340.0
	_demon_delay_fx.feedback_level_db = -8.5

	_demon_reverb_fx = AudioEffectReverb.new()
	_demon_reverb_fx.room_size = 0.84
	_demon_reverb_fx.damping = 0.25
	_demon_reverb_fx.wet = 0.44
	_demon_reverb_fx.dry = 0.68

	_demon_distort_fx = AudioEffectDistortion.new()
	_demon_distort_fx.mode = AudioEffectDistortion.MODE_WAVESHAPE
	_demon_lp_fx = AudioEffectLowPassFilter.new()
	_demon_lp_fx.resonance = 0.8

	AudioServer.add_bus_effect(_demon_bus_idx, _demon_pitch_fx)
	AudioServer.add_bus_effect(_demon_bus_idx, _demon_delay_fx)
	AudioServer.add_bus_effect(_demon_bus_idx, _demon_reverb_fx)
	AudioServer.add_bus_effect(_demon_bus_idx, _demon_distort_fx)
	AudioServer.add_bus_effect(_demon_bus_idx, _demon_lp_fx)
	_apply_demon_fx_state(0.85, 0.0)


func _play_demon_clip(stream: AudioStream, force_garbled: bool = false) -> void:
	if _demon_player == null or stream == null:
		return
	_demon_player.stream = stream
	_demon_player.volume_db = -80.0 if muted else _demon_target_db
	_demon_player.pitch_scale = _rng.randf_range(0.76, 1.06)
	_demon_garbled = force_garbled or (_rng.randf() < 0.4)
	_demon_garble_timer = _rng.randf_range(0.45, 1.05)
	_demon_mod_timer = 0.0
	_demon_player.play()


func _on_demon_voice_finished() -> void:
	if _demon_loop_active and _demon_loop_stream != null:
		_demon_pause_timer = _rng.randf_range(0.55, 1.35)


func _update_demon_voice(delta: float) -> void:
	if _demon_player == null or _demon_bus_idx < 0:
		return
	if _demon_loop_active and not _demon_player.playing and _demon_pause_timer > 0.0:
		_demon_pause_timer -= delta
		if _demon_pause_timer <= 0.0 and _demon_loop_stream != null:
			_play_demon_clip(_demon_loop_stream)
		return

	if not _demon_player.playing:
		return

	# Cambia aleatoriamente entre voz entendible con pitch variable/eco y ráfagas inentendibles.
	_demon_garble_timer -= delta
	if _demon_garble_timer <= 0.0:
		_demon_garbled = not _demon_garbled if _rng.randf() < 0.65 else (_rng.randf() < 0.42)
		_demon_garble_timer = _rng.randf_range(0.35, 0.95)

	_demon_mod_timer -= delta
	if _demon_mod_timer <= 0.0:
		_demon_mod_timer = _rng.randf_range(0.12, 0.28)
		var base_pitch: float = _rng.randf_range(0.54, 1.18) if _demon_garbled else _rng.randf_range(0.72, 1.02)
		var player_pitch: float = _rng.randf_range(0.74, 1.12) if _demon_garbled else _rng.randf_range(0.84, 1.04)
		_demon_player.pitch_scale = player_pitch
		_apply_demon_fx_state(base_pitch, 1.0 if _demon_garbled else 0.22)


func _apply_demon_fx_state(pitch_val: float, garble_amt: float) -> void:
	if _demon_bus_idx < 0:
		return
	_demon_pitch_fx.pitch_scale = clampf(pitch_val, 0.5, 1.35)
	_demon_distort_fx.drive = lerpf(0.18, 0.94, garble_amt)
	_demon_distort_fx.pre_gain = lerpf(0.0, 9.0, garble_amt)
	_demon_distort_fx.post_gain = lerpf(0.0, -6.5, garble_amt)
	_demon_lp_fx.cutoff_hz = lerpf(5800.0, 480.0, garble_amt)


func _play_current_queued_voice() -> void:
	if _voice_index < 0 or _voice_index >= _voice_queue.size():
		_voice_queue.clear()
		_voice_index = -1
		voice_queue_finished.emit()
		return
	_voice_player.stream = _voice_queue[_voice_index]
	_voice_player.volume_db = -80.0 if muted else 2.0
	_voice_player.pitch_scale = 1.0
	_voice_player.play()
	voice_clip_started.emit(_voice_index)


func _on_voice_finished() -> void:
	if _voice_queue.is_empty():
		return
	var expected_idx: int = _voice_index + 1
	if expected_idx >= _voice_queue.size():
		_voice_queue.clear()
		_voice_index = -1
		voice_queue_finished.emit()
		return
	var q_id: int = _voice_queue_id
	if _voice_gap > 0.0:
		await get_tree().create_timer(_voice_gap).timeout
		if not is_inside_tree() or q_id != _voice_queue_id or _voice_queue.is_empty():
			return
	_voice_index = expected_idx
	_play_current_queued_voice()


func play_beep(freq_a: float = 880.0, freq_b: float = 1175.0) -> void:
	_active_sfx.append({
		"type": "beep",
		"duration": 0.19,
		"elapsed": 0.0,
		"phase": 0.0,
		"freq_a": freq_a,
		"freq_b": freq_b,
		"amp": 0.18
	})


func play_step() -> void:
	_active_sfx.append({
		"type": "step",
		"duration": 0.085,
		"elapsed": 0.0,
		"lp": 0.0,
		"cutoff": _rng.randf_range(0.18, 0.28),
		"amp": 0.22
	})


func play_hurt() -> void:
	_active_sfx.append({
		"type": "hurt",
		"duration": 0.26,
		"elapsed": 0.0,
		"phase": 0.0,
		"amp": 0.34
	})


func play_shoot() -> void:
	play_weapon_shot("shotgun")


func play_weapon_shot(kind: String) -> void:
	if kind == "mace":
		_active_sfx.append({
			"type": "mace_swing",
			"duration": 0.22,
			"elapsed": 0.0,
			"phase": 0.0,
			"lp": 0.0,
			"amp": 0.42
		})
		return
	if kind == "shotgun":
		if _weapon_player != null and SHOTGUN_BLAST_STREAM != null:
			_weapon_player.stream = SHOTGUN_BLAST_STREAM
			_weapon_player.volume_db = -80.0 if muted else 1.5
			_weapon_player.pitch_scale = _rng.randf_range(0.95, 1.05)
			_weapon_player.play()
		return
	var dur: float = 0.24 if kind == "rifle" else 0.26
	var amp: float = 0.62 if kind == "shotgun" else (0.46 if kind == "rifle" else 0.48)
	var sub_start: float = 140.0 if kind == "shotgun" else 185.0
	var tail_cutoff: float = 0.22 if kind == "shotgun" else 0.32
	_active_sfx.append({
		"type": "gunshot",
		"weapon": kind,
		"duration": dur,
		"elapsed": 0.0,
		"phase": 0.0,
		"phase_rack": 0.0,
		"lp": 0.0,
		"sub_start": sub_start,
		"tail_cutoff": tail_cutoff,
		"amp": amp
	})


func play_shotgun_pump() -> void:
	if _pump_player == null or SHOTGUN_PUMP_STREAM == null:
		return
	_pump_player.stream = SHOTGUN_PUMP_STREAM
	_pump_player.volume_db = -80.0 if muted else -1.5
	_pump_player.pitch_scale = _rng.randf_range(0.96, 1.04)
	_pump_player.play()


func play_gore_impact(is_lethal: bool = false) -> void:
	_active_sfx.append({
		"type": "gore",
		"lethal": is_lethal,
		"duration": 0.36 if is_lethal else 0.2,
		"elapsed": 0.0,
		"phase": 0.0,
		"lp": 0.0,
		"prev_n": 0.0,
		"amp": 0.56 if is_lethal else 0.38
	})


func play_shell_clink() -> void:
	_active_sfx.append({
		"type": "clink",
		"duration": 0.14,
		"elapsed": 0.0,
		"phase": 0.0,
		"amp": 0.16
	})


func play_phone_ring() -> void:
	_active_sfx.append({
		"type": "ring",
		"duration": 0.78,
		"elapsed": 0.0,
		"phase": 0.0,
		"vib_phase": 0.0,
		"amp": 0.22
	})


func play_glass_shatter() -> void:
	_active_sfx.append({
		"type": "glass",
		"duration": 0.44,
		"elapsed": 0.0,
		"phase": 0.0,
		"prev_noise": 0.0,
		"amp": 0.42
	})


func play_heal() -> void:
	_active_sfx.append({
		"type": "beep",
		"duration": 0.22,
		"elapsed": 0.0,
		"phase": 0.0,
		"freq_a": 480.0,
		"freq_b": 720.0,
		"amp": 0.16
	})


func play_heartbeat() -> void:
	_active_sfx.append({
		"type": "hurt",
		"duration": 0.15,
		"elapsed": 0.0,
		"phase": 0.0,
		"amp": 0.2
	})


func _create_generator_player(node_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = BUFFER_SECONDS
	player.stream = gen
	return player


func _push_silence(playback: AudioStreamGeneratorPlayback, count: int) -> void:
	if _zero_frames.size() != count:
		_zero_frames.resize(count)
		_zero_frames.fill(Vector2.ZERO)
	playback.push_buffer(_zero_frames)


func _fill_ambient_buffer() -> void:
	var playback := _ambient_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	var avail: int = playback.get_frames_available()
	if avail <= 0:
		return

	if _ambient_mode == AmbientMode.NONE or muted:
		_push_silence(playback, avail)
		return

	if _ambient_frames.size() != avail:
		_ambient_frames.resize(avail)
	var frames: PackedVector2Array = _ambient_frames

	var inv_rate: float = 1.0 / MIX_RATE
	for i: int in avail:
		var sample: float = 0.0
		if _ambient_mode == AmbientMode.BUS:
			_ambient_phase_a = fmod(_ambient_phase_a + 46.0 * inv_rate, 1.0)
			_ambient_phase_b = fmod(_ambient_phase_b + 6.5 * inv_rate, 1.0)
			var saw: float = _ambient_phase_a * 2.0 - 1.0
			var rattle: float = 0.85 + 0.15 * sin(_ambient_phase_b * TAU)
			_ambient_lp_state = lerpf(_ambient_lp_state, saw * rattle, 0.08)
			sample = _ambient_lp_state * 0.24
		elif _ambient_mode == AmbientMode.STREET:
			_ambient_phase_a = fmod(_ambient_phase_a + 52.0 * inv_rate, 1.0)
			_ambient_phase_b = fmod(_ambient_phase_b + 0.22 * inv_rate, 1.0)
			var wind_noise: float = _rng.randf_range(-1.0, 1.0)
			_ambient_lp_state = lerpf(_ambient_lp_state, wind_noise, 0.025)
			var hum: float = sin(_ambient_phase_a * TAU) * 0.06
			var swell: float = 0.55 + 0.45 * sin(_ambient_phase_b * TAU)
			sample = _ambient_lp_state * 0.22 * swell + hum
		elif _ambient_mode == AmbientMode.HORROR:
			_ambient_phase_a = fmod(_ambient_phase_a + 48.0 * inv_rate, 1.0)
			_ambient_phase_b = fmod(_ambient_phase_b + (51.5 + _horror_intensity * 9.0) * inv_rate, 1.0)
			var raw: float = (_ambient_phase_a * 2.0 - 1.0) * 0.5 + sin(_ambient_phase_b * TAU) * 0.5
			_ambient_lp_state = lerpf(_ambient_lp_state, raw, 0.06 + _horror_intensity * 0.08)
			sample = _ambient_lp_state * (0.14 + _horror_intensity * 0.18)
		elif _ambient_mode == AmbientMode.FLUORESCENT:
			# Zumbido eléctrico de tubos fluorescentes (60 Hz + armónico 120 Hz + chisporroteo leve).
			_ambient_phase_a = fmod(_ambient_phase_a + 60.0 * inv_rate, 1.0)
			_ambient_phase_b = fmod(_ambient_phase_b + 120.0 * inv_rate, 1.0)
			var hum60: float = sin(_ambient_phase_a * TAU) * 0.52 + sin(_ambient_phase_b * TAU) * 0.34
			var buzz_noise: float = _rng.randf_range(-1.0, 1.0) * (0.08 + _horror_intensity * 0.18)
			_ambient_lp_state = lerpf(_ambient_lp_state, hum60 + buzz_noise, 0.18)
			sample = _ambient_lp_state * 0.22
		elif _ambient_mode == AmbientMode.SIREN:
			_ambient_phase_b = fmod(_ambient_phase_b + 1.65 * inv_rate, 1.0)
			var siren_f: float = 920.0 if _ambient_phase_b < 0.5 else 640.0
			_ambient_phase_a = fmod(_ambient_phase_a + siren_f * inv_rate, 1.0)
			var saw_s: float = _ambient_phase_a * 2.0 - 1.0
			_ambient_lp_state = lerpf(_ambient_lp_state, saw_s, 0.22)
			sample = _ambient_lp_state * 0.18
		elif _ambient_mode == AmbientMode.EKG:
			_ambient_phase_b = fmod(_ambient_phase_b + (1.0 / 1.28) * inv_rate, 1.0)
			if _ambient_phase_b < 0.11:
				_ambient_phase_a = fmod(_ambient_phase_a + 980.0 * inv_rate, 1.0)
				var ekg_env: float = 1.0 - (_ambient_phase_b / 0.11)
				sample = sin(_ambient_phase_a * TAU) * ekg_env * 0.16
			else:
				sample = 0.0
		frames[i] = Vector2(sample, sample)

	playback.push_buffer(frames)


func _fill_sfx_buffer() -> void:
	var playback := _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	var avail: int = playback.get_frames_available()
	if avail <= 0:
		return

	if _active_sfx.is_empty() or muted:
		_push_silence(playback, avail)
		return

	if _sfx_frames.size() != avail:
		_sfx_frames.resize(avail)
	var frames: PackedVector2Array = _sfx_frames

	var inv_rate: float = 1.0 / MIX_RATE
	for i: int in avail:
		var mix: float = 0.0
		for s_idx: int in range(_active_sfx.size() - 1, -1, -1):
			var sfx: Dictionary = _active_sfx[s_idx]
			var t: float = float(sfx["elapsed"])
			var dur: float = float(sfx["duration"])
			if t >= dur:
				_active_sfx.remove_at(s_idx)
				continue
			var env: float = 1.0 - (t / dur)
			var val: float = 0.0
			var kind: String = str(sfx["type"])
			if kind == "beep":
				var freq: float = float(sfx["freq_a"]) if t < 0.07 else float(sfx["freq_b"])
				sfx["phase"] = fmod(float(sfx["phase"]) + freq * inv_rate, 1.0)
				val = sin(float(sfx["phase"]) * TAU) * env * float(sfx["amp"])
			elif kind == "step":
				var n: float = _rng.randf_range(-1.0, 1.0)
				var lp: float = lerpf(float(sfx["lp"]), n, float(sfx["cutoff"]))
				sfx["lp"] = lp
				val = lp * (env * env) * float(sfx["amp"])
			elif kind == "hurt":
				var h_freq: float = lerpf(185.0, 48.0, t / dur)
				sfx["phase"] = fmod(float(sfx["phase"]) + h_freq * inv_rate, 1.0)
				var saw_h: float = float(sfx["phase"]) * 2.0 - 1.0
				val = saw_h * env * float(sfx["amp"])
			elif kind == "gunshot":
				var n_gun: float = _rng.randf_range(-1.0, 1.0)
				var crack_env: float = exp(-t * (22.0 if str(sfx["weapon"]) == "shotgun" else 34.0))
				var sub_end: float = 34.0 if str(sfx["weapon"]) == "shotgun" else 52.0
				var sub_f: float = lerpf(float(sfx["sub_start"]), sub_end, minf(t / 0.09, 1.0))
				sfx["phase"] = fmod(float(sfx["phase"]) + sub_f * inv_rate, 1.0)
				var sub_body: float = sin(float(sfx["phase"]) * TAU) * exp(-t * 16.0)
				var lp_gun: float = lerpf(float(sfx["lp"]), n_gun, float(sfx["tail_cutoff"]))
				sfx["lp"] = lp_gun
				var echo_tail: float = lp_gun * maxf(0.0, 1.0 - t / dur) * 0.42
				var raw_blast: float = clampf((n_gun * crack_env * 1.45 + sub_body * 1.15 + echo_tail) * 1.35, -1.0, 1.0)
				var pump_click: float = 0.0
				if str(sfx["weapon"]) == "shotgun" and t > 0.24 and t < 0.33:
					sfx["phase_rack"] = fmod(float(sfx["phase_rack"]) + 940.0 * inv_rate, 1.0)
					pump_click = sin(float(sfx["phase_rack"]) * TAU) * 0.14 * _rng.randf_range(0.5, 1.0)
				val = (raw_blast + pump_click) * float(sfx["amp"])
			elif kind == "mace_swing":
				var n_sw: float = _rng.randf_range(-1.0, 1.0)
				var lp_sw: float = lerpf(float(sfx["lp"]), n_sw, 0.09)
				sfx["lp"] = lp_sw
				var whoosh_env: float = sin(clampf(t / dur, 0.0, 1.0) * PI)
				val = lp_sw * whoosh_env * float(sfx["amp"])
			elif kind == "gore":
				var n_gr: float = _rng.randf_range(-1.0, 1.0)
				var hp_crunch: float = n_gr - float(sfx["prev_n"]) * 0.88
				sfx["prev_n"] = n_gr
				var squelch_f: float = lerpf(240.0, 48.0, minf(t / 0.14, 1.0)) + sin(t * 95.0) * 35.0
				sfx["phase"] = fmod(float(sfx["phase"]) + squelch_f * inv_rate, 1.0)
				var meat_thud: float = sin(float(sfx["phase"]) * TAU) * exp(-t * 11.0)
				var bone_snap: float = hp_crunch * (1.0 if bool(sfx["lethal"]) else 0.45) * exp(-t * 28.0)
				var lp_wet: float = lerpf(float(sfx["lp"]), n_gr, 0.18)
				sfx["lp"] = lp_wet
				val = clampf((meat_thud * 0.72 + bone_snap * 0.8 + lp_wet * 0.55 * env) * 1.25, -1.0, 1.0) * float(sfx["amp"])
			elif kind == "clink":
				var cf: float = 3150.0 if t < 0.06 else 2740.0
				sfx["phase"] = fmod(float(sfx["phase"]) + cf * inv_rate, 1.0)
				var pulse_c: float = 1.0 if (t < 0.035 or (t > 0.075 and t < 0.115)) else 0.0
				val = sin(float(sfx["phase"]) * TAU) * pulse_c * env * float(sfx["amp"])
			elif kind == "ring":
				# Timbre retro de 4 tonos + zumbido grave de vibración.
				var step_idx: int = mini(int(t / 0.11) % 4, 3)
				var ring_freqs: PackedFloat32Array = PackedFloat32Array([1318.5, 1568.0, 1318.5, 1975.5])
				var note_freq: float = ring_freqs[step_idx]
				var pulse_gate: float = 1.0 if fmod(t, 0.42) < 0.34 else 0.15
				sfx["phase"] = fmod(float(sfx["phase"]) + note_freq * inv_rate, 1.0)
				sfx["vib_phase"] = fmod(float(sfx["vib_phase"]) + 92.0 * inv_rate, 1.0)
				var tone: float = sin(float(sfx["phase"]) * TAU) * 0.75
				var buzz: float = sin(float(sfx["vib_phase"]) * TAU) * 0.25
				val = (tone + buzz) * pulse_gate * env * float(sfx["amp"])
			elif kind == "glass":
				# Estallido agudo de cristal + golpe seco grave.
				var raw_n: float = _rng.randf_range(-1.0, 1.0)
				var hp_n: float = raw_n - float(sfx["prev_noise"]) * 0.85
				sfx["prev_noise"] = raw_n
				var thud_f: float = lerpf(165.0, 38.0, minf(t / 0.18, 1.0))
				sfx["phase"] = fmod(float(sfx["phase"]) + thud_f * inv_rate, 1.0)
				var thud_env: float = maxf(0.0, 1.0 - t / 0.19)
				var thud: float = sin(float(sfx["phase"]) * TAU) * thud_env * 0.55
				val = (hp_n * 0.55 * env + thud) * float(sfx["amp"])
			sfx["elapsed"] = t + inv_rate
			mix += val
		mix = clampf(mix, -0.85, 0.85)
		frames[i] = Vector2(mix, mix)

	playback.push_buffer(frames)
