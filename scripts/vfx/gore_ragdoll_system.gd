class_name GoreRagdollSystem
extends Node3D
## Sistema visceral de ragdolls articulados sobre Skeleton3D, desmembramiento, charcos de sangre, casquillos e impactos balísticos.

const MAX_POOLS: int = 54
const MAX_DROPS: int = 90
const MAX_GIBS: int = 38
const MAX_SHELLS: int = 24
const MAX_HOLES: int = 44

var active_ragdolls: Array[Dictionary] = []

var _drops: Array[Dictionary] = []
var _pools: Array[Dictionary] = []
var _gibs: Array[RigidBody3D] = []
var _shells: Array[RigidBody3D] = []
var _holes: Array[Node3D] = []

var _blood_dark_mat: StandardMaterial3D
var _blood_wet_mat: StandardMaterial3D
var _meat_mat: StandardMaterial3D
var _bone_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _shotgun_hull_mat: StandardMaterial3D
var _hole_mat: StandardMaterial3D
var _ragdoll_phys_mat: PhysicsMaterial

var _drop_mesh: SphereMesh
var _pool_mesh: CylinderMesh
var _gib_mesh: BoxMesh
var _hole_mesh: QuadMesh
var _shell_mesh: CylinderMesh
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_blood_dark_mat = StandardMaterial3D.new()
	_blood_dark_mat.albedo_color = Color(0.14, 0.006, 0.01, 1.0)
	_blood_dark_mat.roughness = 0.14
	_blood_dark_mat.metallic = 0.18

	_blood_wet_mat = StandardMaterial3D.new()
	_blood_wet_mat.albedo_color = Color(0.32, 0.012, 0.018, 1.0)
	_blood_wet_mat.roughness = 0.1
	_blood_wet_mat.metallic = 0.2

	_meat_mat = StandardMaterial3D.new()
	_meat_mat.albedo_color = Color(0.42, 0.04, 0.045, 1.0)
	_meat_mat.roughness = 0.25

	_bone_mat = StandardMaterial3D.new()
	_bone_mat.albedo_color = Color(0.76, 0.72, 0.62, 1.0)
	_bone_mat.roughness = 0.55

	_brass_mat = StandardMaterial3D.new()
	_brass_mat.albedo_color = Color(0.82, 0.66, 0.22, 1.0)
	_brass_mat.metallic = 0.85
	_brass_mat.roughness = 0.25

	_shotgun_hull_mat = StandardMaterial3D.new()
	_shotgun_hull_mat.albedo_color = Color(0.72, 0.09, 0.09, 1.0)
	_shotgun_hull_mat.roughness = 0.35

	_hole_mat = StandardMaterial3D.new()
	_hole_mat.albedo_color = Color(0.03, 0.025, 0.025, 0.94)
	_hole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hole_mat.roughness = 0.95

	_ragdoll_phys_mat = PhysicsMaterial.new()
	_ragdoll_phys_mat.friction = 0.82
	_ragdoll_phys_mat.bounce = 0.05

	_drop_mesh = SphereMesh.new()
	_drop_mesh.radius = 0.045
	_drop_mesh.height = 0.09
	_drop_mesh.radial_segments = 5
	_drop_mesh.rings = 3

	_pool_mesh = CylinderMesh.new()
	_pool_mesh.top_radius = 0.5
	_pool_mesh.bottom_radius = 0.5
	_pool_mesh.height = 0.012
	_pool_mesh.radial_segments = 10

	_gib_mesh = BoxMesh.new()
	_gib_mesh.size = Vector3(0.11, 0.08, 0.13)

	_hole_mesh = QuadMesh.new()
	_hole_mesh.size = Vector2(0.14, 0.14)

	_shell_mesh = CylinderMesh.new()
	_shell_mesh.top_radius = 0.014
	_shell_mesh.bottom_radius = 0.014
	_shell_mesh.height = 0.052
	_shell_mesh.radial_segments = 6


func _process(delta: float) -> void:
	for i: int in range(_drops.size() - 1, -1, -1):
		var d: Dictionary = _drops[i]
		var node: MeshInstance3D = d["node"]
		if not is_instance_valid(node):
			_drops.remove_at(i)
			continue
		var vel: Vector3 = d["vel"]
		vel.y -= 17.5 * delta
		d["vel"] = vel
		node.global_position += vel * delta
		d["life"] = float(d["life"]) - delta
		if node.global_position.y <= 0.02:
			if bool(d["leave_pool"]):
				spawn_blood_pool(Vector3(node.global_position.x, 0.012, node.global_position.z), _rng.randf_range(0.14, 0.34), false)
			node.queue_free()
			_drops.remove_at(i)
		elif float(d["life"]) <= 0.0:
			node.queue_free()
			_drops.remove_at(i)

	for p: Dictionary in _pools:
		var node: MeshInstance3D = p["node"]
		if not is_instance_valid(node):
			continue
		var target_s: float = float(p["target_scale"])
		var cur_s: float = node.scale.x
		if cur_s < target_s:
			var next_s: float = lerpf(cur_s, target_s, clampf(delta * 2.4, 0.0, 1.0))
			node.scale = Vector3(next_s, 1.0, next_s * float(p["aspect"]))


func _physics_process(delta: float) -> void:
	for r: Dictionary in active_ragdolls:
		_step_ragdoll(r, delta)


func spawn_blood_burst(origin: Vector3, dir: Vector3, count: int, power: float, pool_chance: float = 0.45) -> void:
	var base_dir: Vector3 = dir.normalized() if dir.length_squared() > 0.001 else Vector3.BACK
	for i: int in count:
		if _drops.size() >= MAX_DROPS:
			var old: Dictionary = _drops.pop_front()
			if is_instance_valid(old["node"]):
				(old["node"] as Node).queue_free()
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = _drop_mesh
		mesh_inst.material_override = _blood_wet_mat if i % 2 == 0 else _blood_dark_mat
		var s: float = _rng.randf_range(0.45, 1.45)
		mesh_inst.scale = Vector3(s, s * 1.25, s)
		add_child(mesh_inst)
		mesh_inst.global_position = origin + Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.1, 0.12), _rng.randf_range(-0.12, 0.12))
		var spread := Vector3(_rng.randf_range(-0.65, 0.65), _rng.randf_range(0.15, 0.85), _rng.randf_range(-0.65, 0.65))
		var vel: Vector3 = (base_dir + spread).normalized() * _rng.randf_range(power * 0.45, power * 1.2)
		_drops.append({
			"node": mesh_inst,
			"vel": vel,
			"life": 1.6,
			"leave_pool": _rng.randf() <= pool_chance
		})


func spawn_blood_pool(pos: Vector3, target_radius: float, large: bool = true) -> void:
	if _pools.size() >= MAX_POOLS:
		var old: Dictionary = _pools.pop_front()
		if is_instance_valid(old["node"]):
			(old["node"] as Node).queue_free()
	var pool := MeshInstance3D.new()
	pool.mesh = _pool_mesh
	pool.material_override = _blood_dark_mat if large else _blood_wet_mat
	add_child(pool)
	pool.global_position = Vector3(pos.x, 0.012 + _rng.randf_range(0.0, 0.004), pos.z)
	pool.rotation.y = _rng.randf_range(0.0, TAU)
	var init_s: float = maxf(0.14, target_radius * 0.35)
	var aspect: float = _rng.randf_range(0.72, 1.32)
	pool.scale = Vector3(init_s, 1.0, init_s * aspect)
	_pools.append({
		"node": pool,
		"target_scale": target_radius * 2.0,
		"aspect": aspect
	})


func spawn_bullet_hole(hit_pos: Vector3, hit_normal: Vector3) -> void:
	if hit_normal.length_squared() < 0.01:
		return
	if _holes.size() >= MAX_HOLES:
		var old := _holes.pop_front() as Node3D
		if is_instance_valid(old):
			old.queue_free()
	var n: Vector3 = hit_normal.normalized()
	var hole := MeshInstance3D.new()
	hole.mesh = _hole_mesh
	hole.material_override = _hole_mat
	add_child(hole)
	hole.global_position = hit_pos + n * 0.015
	var up_ref: Vector3 = Vector3.FORWARD if absf(n.y) > 0.9 else Vector3.UP
	hole.look_at(hole.global_position - n, up_ref)
	hole.rotate_object_local(Vector3.FORWARD, _rng.randf_range(0.0, TAU))
	var sc: float = _rng.randf_range(0.65, 1.25)
	hole.scale = Vector3(sc, sc, 1.0)
	_holes.append(hole)


func spawn_shell_casing(cam: Camera3D, is_shotgun_shell: bool) -> void:
	if _shells.size() >= MAX_SHELLS:
		var old := _shells.pop_front() as RigidBody3D
		if is_instance_valid(old):
			old.queue_free()
	var rb := RigidBody3D.new()
	rb.collision_layer = 4
	rb.collision_mask = 1
	rb.mass = 0.08
	rb.physics_material_override = _ragdoll_phys_mat
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.015
	shape.height = 0.055
	col.shape = shape
	rb.add_child(col)

	var mesh := MeshInstance3D.new()
	mesh.mesh = _shell_mesh
	mesh.material_override = _shotgun_hull_mat if is_shotgun_shell else _brass_mat
	if is_shotgun_shell:
		mesh.scale = Vector3(1.35, 1.2, 1.35)
	rb.add_child(mesh)
	add_child(rb)

	var basis: Basis = cam.global_transform.basis
	rb.global_position = cam.global_position + basis.x * 0.25 - basis.y * 0.14 - basis.z * 0.34
	rb.linear_velocity = basis.x * _rng.randf_range(2.2, 3.3) + basis.y * _rng.randf_range(1.6, 2.5) + basis.z * _rng.randf_range(-0.4, 0.7)
	rb.angular_velocity = Vector3(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-18.0, 18.0), _rng.randf_range(-24.0, 24.0))
	_shells.append(rb)


func spawn_viscera_gibs(origin: Vector3, dir: Vector3, count: int, power: float, include_bone: bool = true) -> void:
	var base_dir: Vector3 = dir.normalized() if dir.length_squared() > 0.001 else Vector3.BACK
	for i: int in count:
		if _gibs.size() >= MAX_GIBS:
			var old := _gibs.pop_front() as RigidBody3D
			if is_instance_valid(old):
				old.queue_free()
		var rb := RigidBody3D.new()
		rb.collision_layer = 4
		rb.collision_mask = 1
		rb.mass = 0.55
		rb.physics_material_override = _ragdoll_phys_mat
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.11, 0.09, 0.12)
		col.shape = box
		rb.add_child(col)

		var mesh := MeshInstance3D.new()
		mesh.mesh = _gib_mesh
		mesh.material_override = _bone_mat if (include_bone and i % 3 == 0) else _meat_mat
		mesh.scale = Vector3(_rng.randf_range(0.7, 1.5), _rng.randf_range(0.6, 1.3), _rng.randf_range(0.8, 1.6))
		rb.add_child(mesh)
		add_child(rb)

		rb.global_position = origin + Vector3(_rng.randf_range(-0.18, 0.18), _rng.randf_range(-0.1, 0.2), _rng.randf_range(-0.18, 0.18))
		var impulse := (base_dir + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.2, 0.9), _rng.randf_range(-0.6, 0.6))).normalized() * _rng.randf_range(power * 0.5, power * 1.15)
		rb.linear_velocity = impulse
		rb.angular_velocity = Vector3(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-16.0, 16.0), _rng.randf_range(-16.0, 16.0))
		_gibs.append(rb)


func kill_with_ragdoll(
		demon_root: Node3D,
		model: Node3D,
		hit_zone: String,
		shot_dir: Vector3,
		force: float,
		decapitate: bool = false,
		sever_arm: bool = false
) -> void:
	# Detener animación viva y preparar ragdoll articulado sobre el esqueleto real del .glb.
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.stop()

	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var origin: Vector3 = demon_root.global_position
	var impulse_dir: Vector3 = Vector3(shot_dir.x, maxf(0.18, shot_dir.y + 0.22), shot_dir.z).normalized()

	spawn_blood_pool(origin, _rng.randf_range(0.95, 1.55), true)
	spawn_blood_burst(origin + Vector3(0.0, 1.35 if hit_zone == "head" else 1.05, 0.0), impulse_dir, 14 if decapitate else 10, force * 0.85, 0.65)
	spawn_viscera_gibs(origin + Vector3(0.0, 1.25, 0.0), impulse_dir, 7 if decapitate else 4, force * 0.72)

	if skel == null:
		# Fallback rígido si no hubiera Skeleton3D.
		var tw := create_tween()
		tw.tween_property(demon_root, "rotation:x", deg_to_rad(-88.0), 0.28)
		return

	var buckets: Dictionary = _classify_skeleton_bones(skel)
	var rag_root := Node3D.new()
	rag_root.name = "RagdollInstance"
	add_child(rag_root)

	var part_specs: Array[Dictionary] = [
		{"name": "pelvis", "default_off": Vector3(0.0, 0.92, 0.0), "size": Vector3(0.32, 0.26, 0.24), "mass": 24.0},
		{"name": "chest", "default_off": Vector3(0.0, 1.32, 0.0), "size": Vector3(0.36, 0.42, 0.26), "mass": 30.0},
		{"name": "head", "default_off": Vector3(0.0, 1.66, 0.0), "size": Vector3(0.24, 0.26, 0.24), "mass": 7.0},
		{"name": "arm_l", "default_off": Vector3(-0.34, 1.28, 0.0), "size": Vector3(0.16, 0.56, 0.16), "mass": 6.5},
		{"name": "arm_r", "default_off": Vector3(0.34, 1.28, 0.0), "size": Vector3(0.16, 0.56, 0.16), "mass": 6.5},
		{"name": "leg_l", "default_off": Vector3(-0.16, 0.46, 0.0), "size": Vector3(0.18, 0.72, 0.18), "mass": 14.0},
		{"name": "leg_r", "default_off": Vector3(0.16, 0.46, 0.0), "size": Vector3(0.18, 0.72, 0.18), "mass": 14.0}
	]

	var bodies: Dictionary = {}
	var init_xforms: Dictionary = {}
	var skel_global: Transform3D = skel.global_transform
	var bone_init_world: Dictionary = {}

	for spec: Dictionary in part_specs:
		var pname: String = spec["name"]
		var list: Array = buckets.get(pname, [])
		var center_world: Vector3 = origin + (spec["default_off"] as Vector3)
		if not list.is_empty():
			var accum := Vector3.ZERO
			var used: int = 0
			for b_idx: int in list:
				var bw: Transform3D = skel_global * skel.get_bone_global_pose(b_idx)
				bone_init_world[b_idx] = bw
				if not is_zero_approx(bw.origin.distance_squared_to(origin)):
					accum += bw.origin
					used += 1
			if used > 0:
				center_world = accum / float(used)
		center_world.y = maxf(center_world.y, 0.22)

		var rb := RigidBody3D.new()
		rb.name = "Rag_%s" % pname
		rb.collision_layer = 4
		rb.collision_mask = 1
		rb.mass = float(spec["mass"])
		rb.linear_damp = 0.65
		rb.angular_damp = 2.4
		rb.physics_material_override = _ragdoll_phys_mat

		var col := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		var sz: Vector3 = spec["size"]
		capsule.radius = maxf(sz.x, sz.z) * 0.5
		capsule.height = maxf(sz.y, capsule.radius * 2.1)
		col.shape = capsule
		rb.add_child(col)
		rb.position = center_world
		rag_root.add_child(rb)
		bodies[pname] = rb
		init_xforms[pname] = rb.global_transform

	# Unir articulaciones físicas (omitir cabeza o brazo izquierdo si fueron volados).
	_join_bodies(rag_root, bodies["pelvis"], bodies["chest"], 0.65, 0.45)
	if not decapitate:
		_join_bodies(rag_root, bodies["chest"], bodies["head"], 0.75, 0.6)
	if not sever_arm:
		_join_bodies(rag_root, bodies["chest"], bodies["arm_l"], 1.15, 0.7)
	_join_bodies(rag_root, bodies["chest"], bodies["arm_r"], 1.15, 0.7)
	_join_bodies(rag_root, bodies["pelvis"], bodies["leg_l"], 0.9, 0.4)
	_join_bodies(rag_root, bodies["pelvis"], bodies["leg_r"], 0.9, 0.4)

	# Muñones sangrientos y cráneo / miembro volando si hubo desmembramiento.
	if decapitate:
		_attach_meat_stump(bodies["chest"], Vector3(0.0, 0.22, 0.0))
		_turn_into_severed_chunk(bodies["head"], Vector3(0.18, 0.2, 0.2), impulse_dir * force * 1.45 + Vector3(0.0, 4.2, 0.0))
	if sever_arm:
		_attach_meat_stump(bodies["chest"], Vector3(-0.22, 0.1, 0.0))
		_turn_into_severed_chunk(bodies["arm_l"], Vector3(0.12, 0.36, 0.12), (impulse_dir + Vector3(-0.55, 0.35, 0.0)).normalized() * force * 1.2)

	# Velocidad balística cruda y realista según zona del disparo (sin multiplicar por masa).
	var impulse_speed: float = clampf(force * 0.45, 2.2, 6.2)
	var hit_body: RigidBody3D = bodies["chest"]
	if hit_zone == "head" and not decapitate:
		hit_body = bodies["head"]
	elif hit_zone == "legs":
		hit_body = bodies["leg_l"] if _rng.randf() < 0.5 else bodies["leg_r"]

	var flat_dir: Vector3 = Vector3(shot_dir.x, 0.16, shot_dir.z).normalized()
	hit_body.linear_velocity = flat_dir * impulse_speed
	(bodies["chest"] as RigidBody3D).linear_velocity += flat_dir * (impulse_speed * 0.55)
	(bodies["chest"] as RigidBody3D).angular_velocity = Vector3(
		_rng.randf_range(-5.5, 5.5),
		_rng.randf_range(-3.5, 3.5),
		_rng.randf_range(-5.5, 5.5)
	)
	(bodies["pelvis"] as RigidBody3D).linear_velocity = flat_dir * (impulse_speed * 0.42)

	# Capturar huesos sin bucket al torso o pelvis para que nada flote al desactivar AnimationPlayer.
	var skel_inv_rest: Dictionary = {}
	for b_idx: int in skel.get_bone_count():
		if not bone_init_world.has(b_idx):
			bone_init_world[b_idx] = skel_global * skel.get_bone_global_pose(b_idx)
		skel_inv_rest[b_idx] = true

	var unassigned: Array = []
	var assigned_set: Dictionary = {}
	for k: String in buckets.keys():
		for idx: int in buckets[k]:
			assigned_set[idx] = true
	for b_idx: int in skel.get_bone_count():
		if not assigned_set.has(b_idx):
			unassigned.append(b_idx)
	buckets["unassigned"] = unassigned

	var entry: Dictionary = {
		"demon_root": demon_root,
		"skel": skel,
		"rag_root": rag_root,
		"bodies": bodies,
		"init_xforms": init_xforms,
		"buckets": buckets,
		"bone_init_world": bone_init_world,
		"decapitated": decapitate,
		"severed_arm": sever_arm,
		"age": 0.0,
		"spasm_left": 1.35,
		"leak_timer": 0.08
	}
	active_ragdolls.append(entry)


func _step_ragdoll(r: Dictionary, delta: float) -> void:
	var skel: Skeleton3D = r["skel"]
	var demon_root: Node3D = r["demon_root"]
	if not is_instance_valid(skel) or not is_instance_valid(demon_root):
		return

	r["age"] = float(r["age"]) + delta
	var bodies: Dictionary = r["bodies"]
	var pelvis: RigidBody3D = bodies["pelvis"]
	var chest: RigidBody3D = bodies["chest"]

	# Espasmos agónicos breves y reguero de sangre al rodar sobre el asfalto.
	if float(r["spasm_left"]) > 0.0:
		r["spasm_left"] = float(r["spasm_left"]) - delta
		if _rng.randf() < 0.25:
			chest.angular_velocity += Vector3(_rng.randf_range(-1.4, 1.4), _rng.randf_range(-0.8, 0.8), _rng.randf_range(-1.4, 1.4))
			(bodies["leg_l"] as RigidBody3D).angular_velocity += Vector3(_rng.randf_range(-1.2, 1.2), 0.0, _rng.randf_range(-1.2, 1.2))

	r["leak_timer"] = float(r["leak_timer"]) - delta
	if float(r["leak_timer"]) <= 0.0 and float(r["age"]) < 2.2:
		r["leak_timer"] = 0.26
		spawn_blood_pool(Vector3(chest.global_position.x, 0.012, chest.global_position.z), _rng.randf_range(0.55, 1.05), true)
		if bool(r["decapitated"]):
			spawn_blood_burst(chest.global_position + Vector3(0.0, 0.14, 0.0), Vector3(0.0, 0.6, 0.0), 2, 2.2, 0.7)

	# Congelar físicamente cuerpos viejos cuando ya asentaron (~5s) para ahorrar CPU.
	if float(r["age"]) > 5.0:
		return

	var init_xforms: Dictionary = r["init_xforms"]
	var buckets: Dictionary = r["buckets"]
	var bone_init_world: Dictionary = r["bone_init_world"]
	var skel_inv: Transform3D = skel.global_transform.affine_inverse()

	var part_to_body: Dictionary = {
		"pelvis": pelvis,
		"chest": chest,
		"unassigned": chest,
		"head": chest if bool(r["decapitated"]) else bodies["head"],
		"arm_l": chest if bool(r["severed_arm"]) else bodies["arm_l"],
		"arm_r": bodies["arm_r"],
		"leg_l": bodies["leg_l"],
		"leg_r": bodies["leg_r"]
	}

	for part_key: String in part_to_body.keys():
		var rb: RigidBody3D = part_to_body[part_key]
		var init_key: String = "chest" if (part_key == "unassigned" or (part_key == "head" and bool(r["decapitated"])) or (part_key == "arm_l" and bool(r["severed_arm"]))) else part_key
		var delta_world: Transform3D = rb.global_transform * (init_xforms[init_key] as Transform3D).affine_inverse()
		var list: Array = buckets.get(part_key, [])
		var shrink: bool = (part_key == "head" and bool(r["decapitated"])) or (part_key == "arm_l" and bool(r["severed_arm"]))
		for b_idx: int in list:
			var new_world: Transform3D = delta_world * (bone_init_world[b_idx] as Transform3D)
			var local_pose: Transform3D = skel_inv * new_world
			if shrink:
				local_pose.basis = local_pose.basis.scaled(Vector3(0.0005, 0.0005, 0.0005))
			skel.set_bone_global_pose_override(b_idx, local_pose, 1.0, true)


func _join_bodies(parent: Node3D, a: RigidBody3D, b: RigidBody3D, _swing_rad: float, _twist_rad: float) -> void:
	var j := PinJoint3D.new()
	j.position = (a.position + b.position) * 0.5
	j.set_param(PinJoint3D.PARAM_BIAS, 0.28)
	j.set_param(PinJoint3D.PARAM_DAMPING, 1.2)
	parent.add_child(j)
	j.node_a = a.get_path()
	j.node_b = b.get_path()


func _attach_meat_stump(rb: RigidBody3D, offset: Vector3) -> void:
	var meat := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.1
	cyl.bottom_radius = 0.13
	cyl.height = 0.09
	cyl.radial_segments = 7
	meat.mesh = cyl
	meat.material_override = _meat_mat
	meat.position = offset
	rb.add_child(meat)

	var bone := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.035
	bc.bottom_radius = 0.04
	bc.height = 0.13
	bc.radial_segments = 6
	bone.mesh = bc
	bone.material_override = _bone_mat
	bone.position = offset + Vector3(0.0, 0.04, 0.0)
	rb.add_child(bone)


func _turn_into_severed_chunk(rb: RigidBody3D, sz: Vector3, velocity_vec: Vector3) -> void:
	var meat := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = maxf(sz.x, sz.z) * 0.55
	sph.height = sz.y * 1.15
	sph.radial_segments = 7
	sph.rings = 4
	meat.mesh = sph
	meat.material_override = _meat_mat
	rb.add_child(meat)

	var bone := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = sz * 0.55
	bone.mesh = bx
	bone.material_override = _bone_mat
	bone.position = Vector3(0.0, -sz.y * 0.2, 0.0)
	rb.add_child(bone)

	rb.linear_velocity = velocity_vec
	rb.angular_velocity = Vector3(_rng.randf_range(-18.0, 18.0), _rng.randf_range(-18.0, 18.0), _rng.randf_range(-18.0, 18.0))


func _classify_skeleton_bones(skel: Skeleton3D) -> Dictionary:
	var out: Dictionary = {
		"pelvis": [],
		"chest": [],
		"head": [],
		"arm_l": [],
		"arm_r": [],
		"leg_l": [],
		"leg_r": []
	}
	for i: int in skel.get_bone_count():
		var bn: String = skel.get_bone_name(i).to_lower()
		var is_left: bool = (".l" in bn or "_l" in bn or "left" in bn)
		var is_right: bool = (".r" in bn or "_r" in bn or "right" in bn)

		if "head" in bn or "neck" in bn or "jaw" in bn or "eye" in bn or "brow" in bn or "chin" in bn or "lip" in bn or "tongue" in bn or "forehead" in bn or "chick" in bn or "hair" in bn or "ribbon" in bn or "ear" in bn:
			(out["head"] as Array).append(i)
		elif "arm" in bn or "hand" in bn or "palm" in bn or "thumb" in bn or "index" in bn or "mid" in bn or "ring" in bn or "pinky" in bn or "shoulder" in bn or "clavicle" in bn or "wrist" in bn:
			if is_right:
				(out["arm_r"] as Array).append(i)
			else:
				(out["arm_l"] as Array).append(i)
		elif "thigh" in bn or "calf" in bn or "shin" in bn or "foot" in bn or "toe" in bn or "ball" in bn or "leg" in bn:
			if is_right or "leg.004" in bn or "leg.005" in bn or "leg.006" in bn or "leg.007" in bn or "leg.012" in bn or "leg.013" in bn or "leg.014" in bn or "leg.015" in bn:
				(out["leg_r"] as Array).append(i)
			else:
				(out["leg_l"] as Array).append(i)
		elif "pelvis" in bn or "hips" in bn or "spine_01" in bn or "def-spine" == bn or "org-spine" == bn or "butt" in bn:
			(out["pelvis"] as Array).append(i)
		elif "spine" in bn or "chest" in bn or "breast" in bn or "belly" in bn or "side" in bn or "body" in bn or "tail" in bn:
			(out["chest"] as Array).append(i)
	return out
