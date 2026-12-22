extends Node
class_name BodySystem
## Sistema anatómico global estilo Casualties: Unknown + SS14: extremidades, sangrado, fracturas, dolor y estamina.

signal vitals_changed
signal limb_damaged(limb_id: int, fractured: bool)
signal item_applied(action_name: String, message: String)
signal target_zone_changed(zone_id: int)
signal collapsed(cause: String)

enum Limb { HEAD, TORSO, LEFT_ARM, RIGHT_ARM, LEFT_LEG, RIGHT_LEG }
enum TargetZone { HEAD, TORSO, ARMS, LEGS }

const LIMB_META: Dictionary = {
	Limb.HEAD: {"name": "Cabeza", "short": "CAB", "max_hp": 65.0},
	Limb.TORSO: {"name": "Torso", "short": "TOR", "max_hp": 100.0},
	Limb.LEFT_ARM: {"name": "Brazo Izq.", "short": "BI", "max_hp": 70.0},
	Limb.RIGHT_ARM: {"name": "Brazo Der.", "short": "BD", "max_hp": 70.0},
	Limb.LEFT_LEG: {"name": "Pierna Izq.", "short": "PI", "max_hp": 75.0},
	Limb.RIGHT_LEG: {"name": "Pierna Der.", "short": "PD", "max_hp": 75.0}
}

const TARGET_ZONE_NAMES: Dictionary = {
	TargetZone.HEAD: "CABEZA",
	TargetZone.TORSO: "TORSO",
	TargetZone.ARMS: "BRAZOS",
	TargetZone.LEGS: "PIERNAS"
}

var simulation_active: bool = false
var blood: float = 100.0
var pain: float = 0.0
var stamina: float = 100.0
var target_zone: int = TargetZone.TORSO

var bandages: int = 2
var splints: int = 1
var painkillers: int = 1

var limbs: Dictionary = {}
var _is_collapsed: bool = false
var _heartbeat_timer: float = 0.0
var _ui_sync_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	reset_body()


func _process(delta: float) -> void:
	if not simulation_active or _is_collapsed:
		return

	var dirty: bool = false
	var bleed_rate: float = get_total_bleed()
	if bleed_rate > 0.0:
		blood = maxf(0.0, blood - bleed_rate * 0.42 * delta)
		dirty = true
	elif blood < 100.0:
		blood = minf(100.0, blood + 0.55 * delta)
		dirty = true

	if pain > 0.0:
		pain = maxf(0.0, pain - 1.8 * delta)
		dirty = true

	if blood <= 35.0 or pain >= 68.0:
		_heartbeat_timer -= delta
		if _heartbeat_timer <= 0.0:
			_heartbeat_timer = 0.58 if blood <= 25.0 else 0.92
			var sm: Node = get_node_or_null("/root/SoundManager")
			if sm != null and sm.has_method("play_heartbeat"):
				sm.play_heartbeat()

	if blood <= 0.0:
		_trigger_collapse("Desangramiento total")
		return

	if dirty:
		_ui_sync_timer -= delta
		if _ui_sync_timer <= 0.0:
			_ui_sync_timer = 0.12
			vitals_changed.emit()


func reset_body() -> void:
	_is_collapsed = false
	blood = 100.0
	pain = 0.0
	stamina = 100.0
	target_zone = TargetZone.TORSO
	bandages = 2
	splints = 1
	painkillers = 1
	limbs.clear()
	for limb_id: int in LIMB_META:
		var meta: Dictionary = LIMB_META[limb_id]
		var max_v: float = float(meta["max_hp"])
		limbs[limb_id] = {
			"hp": max_v,
			"max_hp": max_v,
			"bleed": 0.0,
			"fractured": false,
			"splinted": false
		}
	vitals_changed.emit()
	target_zone_changed.emit(target_zone)


func recover_for_retry() -> void:
	# Estabiliza al reintentar un acto sin borrar todo el inventario ni dejar al jugador moribundo.
	_is_collapsed = false
	blood = maxf(blood, 75.0)
	pain = minf(pain, 20.0)
	stamina = 100.0
	bandages = maxi(bandages, 2)
	splints = maxi(splints, 1)
	painkillers = maxi(painkillers, 1)
	for limb_id: int in limbs:
		var d: Dictionary = limbs[limb_id]
		d["hp"] = maxf(float(d["hp"]), float(d["max_hp"]) * 0.65)
		d["bleed"] = 0.0
		if limb_id == Limb.HEAD or limb_id == Limb.TORSO:
			d["fractured"] = false
			d["splinted"] = false
	vitals_changed.emit()


func stabilize_in_hospital() -> void:
	# El hospital detiene el sangrado agudo pero conserva secuelas visibles en las extremidades.
	_is_collapsed = false
	simulation_active = false
	blood = clampf(blood, 42.0, 95.0)
	for limb_id: int in limbs:
		var d: Dictionary = limbs[limb_id]
		d["bleed"] = 0.0
		if bool(d["fractured"]):
			d["splinted"] = true
	vitals_changed.emit()


func apply_trauma(limb_id: int, brute_dmg: float, bleed_add: float = 0.0, fracture_chance: float = 0.0, pain_add: float = 10.0) -> void:
	if _is_collapsed or not limbs.has(limb_id):
		return
	var d: Dictionary = limbs[limb_id]
	var max_v: float = float(d["max_hp"])
	d["hp"] = clampf(float(d["hp"]) - brute_dmg, 0.0, max_v)
	d["bleed"] = clampf(float(d["bleed"]) + bleed_add, 0.0, 8.0)

	var fractured_now: bool = false
	var can_fracture: bool = limb_id in [Limb.LEFT_ARM, Limb.RIGHT_ARM, Limb.LEFT_LEG, Limb.RIGHT_LEG]
	if can_fracture and (not bool(d["fractured"]) or bool(d["splinted"])):
		var low_hp_break: bool = float(d["hp"]) <= max_v * 0.35 and brute_dmg >= 14.0
		if low_hp_break or (_rng.randf() < fracture_chance):
			d["fractured"] = true
			d["splinted"] = false
			fractured_now = true

	var extra_pain: float = 18.0 if fractured_now else 0.0
	pain = clampf(pain + pain_add + extra_pain, 0.0, 100.0)

	limb_damaged.emit(limb_id, fractured_now)
	vitals_changed.emit()

	if (limb_id == Limb.HEAD or limb_id == Limb.TORSO) and float(d["hp"]) <= 0.0:
		_trigger_collapse("Trauma letal en %s" % str(LIMB_META[limb_id]["name"]))


func apply_random_limb_trauma(brute_dmg: float, bleed_add: float = 0.0, fracture_chance: float = 0.0, pain_add: float = 12.0) -> int:
	var pool: Array[int] = [Limb.TORSO, Limb.LEFT_ARM, Limb.RIGHT_ARM, Limb.LEFT_LEG, Limb.RIGHT_LEG, Limb.HEAD]
	var weights: PackedFloat32Array = PackedFloat32Array([0.28, 0.19, 0.19, 0.14, 0.14, 0.06])
	var r: float = _rng.randf()
	var acc: float = 0.0
	var chosen: int = Limb.TORSO
	for i: int in pool.size():
		acc += weights[i]
		if r <= acc:
			chosen = pool[i]
			break
	apply_trauma(chosen, brute_dmg, bleed_add, fracture_chance, pain_add)
	return chosen


func cycle_target_zone() -> int:
	target_zone = (target_zone + 1) % 4
	target_zone_changed.emit(target_zone)
	return target_zone


func set_target_zone(zone_id: int) -> void:
	var clamped: int = clampi(zone_id, 0, 3)
	if target_zone == clamped:
		return
	target_zone = clamped
	target_zone_changed.emit(target_zone)


func get_target_zone_name() -> String:
	return str(TARGET_ZONE_NAMES.get(target_zone, "TORSO"))


func spend_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina = maxf(0.0, stamina - amount)
	vitals_changed.emit()
	return true


func update_stamina(sprinting: bool, moving: bool, delta: float) -> void:
	var prev: float = stamina
	if sprinting and moving and stamina > 0.0:
		stamina = maxf(0.0, stamina - 21.0 * delta)
	else:
		var regen_scale: float = clampf((blood / 100.0) * (1.0 - pain * 0.0035), 0.35, 1.0)
		var rate: float = (13.0 if moving else 22.0) * regen_scale
		stamina = minf(100.0, stamina + rate * delta)
	if absf(stamina - prev) >= 0.4:
		vitals_changed.emit()


func add_supplies(add_bandages: int, add_splints: int, add_painkillers: int) -> void:
	bandages += maxi(add_bandages, 0)
	splints += maxi(add_splints, 0)
	painkillers += maxi(add_painkillers, 0)
	vitals_changed.emit()


func use_bandage() -> Dictionary:
	if bandages <= 0:
		var fail := {"ok": false, "msg": "Sin vendas"}
		item_applied.emit("bandage", str(fail["msg"]))
		return fail
	var target_limb: int = _pick_most_damaged_limb(true)
	if target_limb == -1:
		var none := {"ok": false, "msg": "Sin heridas"}
		item_applied.emit("bandage", str(none["msg"]))
		return none
	bandages -= 1
	var d: Dictionary = limbs[target_limb]
	d["bleed"] = maxf(0.0, float(d["bleed"]) - 4.0)
	d["hp"] = minf(float(d["max_hp"]), float(d["hp"]) + 18.0)
	blood = minf(100.0, blood + 6.0)
	_play_heal_sfx()
	vitals_changed.emit()
	var msg: String = "Vendado: %s" % str(LIMB_META[target_limb]["name"])
	item_applied.emit("bandage", msg)
	return {"ok": true, "msg": msg}


func use_splint() -> Dictionary:
	if splints <= 0:
		var fail := {"ok": false, "msg": "Sin férulas"}
		item_applied.emit("splint", str(fail["msg"]))
		return fail
	var order: Array[int] = [Limb.LEFT_LEG, Limb.RIGHT_LEG, Limb.RIGHT_ARM, Limb.LEFT_ARM]
	var chosen: int = -1
	for l_id: int in order:
		var d: Dictionary = limbs[l_id]
		if bool(d["fractured"]) and not bool(d["splinted"]):
			chosen = l_id
			break
	if chosen == -1:
		var none := {"ok": false, "msg": "Sin fracturas"}
		item_applied.emit("splint", str(none["msg"]))
		return none
	splints -= 1
	var d_sel: Dictionary = limbs[chosen]
	d_sel["splinted"] = true
	d_sel["hp"] = minf(float(d_sel["max_hp"]), float(d_sel["hp"]) + 10.0)
	pain = maxf(0.0, pain - 12.0)
	_play_heal_sfx()
	vitals_changed.emit()
	var msg: String = "Entablillado: %s" % str(LIMB_META[chosen]["name"])
	item_applied.emit("splint", msg)
	return {"ok": true, "msg": msg}


func use_painkiller() -> Dictionary:
	if painkillers <= 0:
		var fail := {"ok": false, "msg": "Sin calmantes"}
		item_applied.emit("painkiller", str(fail["msg"]))
		return fail
	painkillers -= 1
	pain = maxf(0.0, pain - 48.0)
	stamina = minf(100.0, stamina + 16.0)
	_play_heal_sfx()
	vitals_changed.emit()
	var msg: String = "Calmante: -dolor"
	item_applied.emit("painkiller", msg)
	return {"ok": true, "msg": msg}


func use_gatorade(gs: Node) -> Dictionary:
	if gs == null or not bool(gs.has_gatorade):
		var fail := {"ok": false, "msg": "Sin Gatorade"}
		item_applied.emit("gatorade", str(fail["msg"]))
		return fail
	gs.has_gatorade = false
	stamina = minf(100.0, stamina + 58.0)
	blood = minf(100.0, blood + 18.0)
	pain = maxf(0.0, pain - 24.0)
	_play_heal_sfx()
	vitals_changed.emit()
	var msg: String = "Gatorade: +estamina +sangre"
	item_applied.emit("gatorade", msg)
	return {"ok": true, "msg": msg}


func smart_heal(gs: Node) -> Dictionary:
	# Cura automáticamente según la necesidad más urgente: sangrado -> fractura -> dolor/sangre -> dolor.
	if get_total_bleed() > 0.05 and bandages > 0:
		return use_bandage()
	for l_id: int in [Limb.LEFT_LEG, Limb.RIGHT_LEG, Limb.RIGHT_ARM, Limb.LEFT_ARM]:
		if is_limb_fractured(l_id) and not is_limb_splinted(l_id) and splints > 0:
			return use_splint()
	if pain >= 25.0 and painkillers > 0:
		return use_painkiller()
	if gs != null and bool(gs.has_gatorade) and (stamina < 65.0 or blood < 90.0 or pain > 15.0):
		return use_gatorade(gs)
	if _pick_most_damaged_limb(false) != -1 and bandages > 0:
		return use_bandage()
	var none := {"ok": false, "msg": "Nada que curar"}
	item_applied.emit("smart_heal", str(none["msg"]))
	return none


func is_healthy() -> bool:
	if blood < 94.0 or pain >= 22.0 or stamina < 40.0 or get_total_bleed() > 0.05:
		return false
	for l_id: int in limbs:
		if get_limb_ratio(l_id) < 0.85:
			return false
		if is_limb_fractured(l_id) and not is_limb_splinted(l_id):
			return false
	return true


func get_total_heal_charges(gs: Node) -> int:
	return bandages + splints + painkillers + (1 if (gs != null and bool(gs.has_gatorade)) else 0)


func get_total_bleed() -> float:
	var total: float = 0.0
	for limb_id: int in limbs:
		total += float(limbs[limb_id]["bleed"])
	return total


func get_limb_ratio(limb_id: int) -> float:
	if not limbs.has(limb_id):
		return 1.0
	var d: Dictionary = limbs[limb_id]
	return clampf(float(d["hp"]) / maxf(float(d["max_hp"]), 1.0), 0.0, 1.0)


func is_limb_fractured(limb_id: int) -> bool:
	return limbs.has(limb_id) and bool(limbs[limb_id]["fractured"])


func is_limb_splinted(limb_id: int) -> bool:
	return limbs.has(limb_id) and bool(limbs[limb_id]["splinted"])


func is_limb_bleeding(limb_id: int) -> bool:
	return limbs.has(limb_id) and float(limbs[limb_id]["bleed"]) > 0.05


func get_move_speed_multiplier() -> float:
	var mult: float = 1.0
	for leg: int in [Limb.LEFT_LEG, Limb.RIGHT_LEG]:
		var d: Dictionary = limbs.get(leg, {})
		if bool(d.get("fractured", false)):
			mult *= 0.86 if bool(d.get("splinted", false)) else 0.62
		elif get_limb_ratio(leg) < 0.5:
			mult *= 0.85
	mult *= clampf(1.0 - (pain / 100.0) * 0.18, 0.78, 1.0)
	return clampf(mult, 0.4, 1.0)


func get_limp_asymmetry() -> float:
	var l_pen: float = 0.0
	var r_pen: float = 0.0
	if is_limb_fractured(Limb.LEFT_LEG) and not is_limb_splinted(Limb.LEFT_LEG):
		l_pen = 1.0
	elif get_limb_ratio(Limb.LEFT_LEG) < 0.55:
		l_pen = 0.5
	if is_limb_fractured(Limb.RIGHT_LEG) and not is_limb_splinted(Limb.RIGHT_LEG):
		r_pen = 1.0
	elif get_limb_ratio(Limb.RIGHT_LEG) < 0.55:
		r_pen = 0.5
	return clampf(r_pen - l_pen, -1.0, 1.0)


func get_arm_tremor() -> float:
	var t: float = (pain / 100.0) * 0.45
	for arm: int in [Limb.LEFT_ARM, Limb.RIGHT_ARM]:
		if is_limb_fractured(arm) and not is_limb_splinted(arm):
			t += 0.28
		elif is_limb_bleeding(arm):
			t += 0.12
	return clampf(t, 0.0, 1.0)


func get_melee_damage_multiplier() -> float:
	var mult: float = 1.0
	if is_limb_fractured(Limb.RIGHT_ARM) and not is_limb_splinted(Limb.RIGHT_ARM):
		mult *= 0.64
	elif get_limb_ratio(Limb.RIGHT_ARM) < 0.5:
		mult *= 0.84
	if is_limb_fractured(Limb.LEFT_ARM) and not is_limb_splinted(Limb.LEFT_ARM):
		mult *= 0.84
	return clampf(mult, 0.5, 1.0)


func get_melee_cooldown_multiplier() -> float:
	if is_limb_fractured(Limb.RIGHT_ARM) and not is_limb_splinted(Limb.RIGHT_ARM):
		return 1.32
	if pain >= 65.0:
		return 1.15
	return 1.0


func _pick_most_damaged_limb(prefer_bleed: bool) -> int:
	var best_id: int = -1
	var best_score: float = 0.0
	for limb_id: int in limbs:
		var d: Dictionary = limbs[limb_id]
		var missing: float = float(d["max_hp"]) - float(d["hp"])
		var b: float = float(d["bleed"])
		var score: float = (b * 25.0 if prefer_bleed else 0.0) + missing
		if score > best_score:
			best_score = score
			best_id = limb_id
	return best_id


func _play_heal_sfx() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_heal"):
		sm.play_heal()


func _trigger_collapse(cause: String) -> void:
	if _is_collapsed:
		return
	_is_collapsed = true
	vitals_changed.emit()
	collapsed.emit(cause)
