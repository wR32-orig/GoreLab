extends Node3D
const FX = preload("res://fx.gd")
const Part = preload("res://part.gd")
const Damage = preload("res://damage.gd")
const Body = preload("res://body.gd")
const Brain = preload("res://brain.gd")
const Tear = preload("res://tear.gd")
var dead := false
var parts := {}
var grabbed: Array = []
var tear := Tear.new()
var start := 0.0
var brain := Brain.new()
var ai := true
var hp := 100.0
var limp := 1.0
var blood := 1.0
var last_pull := Vector3.ZERO
var rest := {}
var pivot := {}
signal punched

func build(at: Vector3) -> void:
	brain.pos = at
	var tint := Color.from_hsv(randf(), randf_range(0.0, 0.35), randf_range(0.8, 1.3))
	for n in ["pelvis", "chest", "head", "armr", "arml", "handr", "handl", "thighr", "thighl", "shinr", "shinl"]:
		_part(n, at, tint)
	parts.chest.is_waist = true
	parts.chest.health = 250.0
	parts.head.is_head = true
	var white := FX.mat(Color(0.85, 0.83, 0.8), 0.15)
	var iris := FX.mat(Color(0.09, 0.05, 0.02), 0.05)
	var d: Dictionary = Body.get_data().head
	for e in d.eyes:
		var at_eye: Vector3 = Body.vec(e) - Body.vec(d.c)
		FX.mesh(parts.head, FX.ball(0.0125), white, at_eye)
		FX.mesh(parts.head, FX.ball(0.0055), iris, at_eye + Vector3(0, 0, 0.0095))

func _part(n: String, at: Vector3, tint: Color) -> void:
	var d: Dictionary = Body.get_data()[n]
	var centre := Body.vec(d.c)
	var p = Part.new()
	p.npc = self
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.freeze = true
	p.position = at + centre
	rest[n] = Transform3D(Basis(), centre)
	var shape := CollisionShape3D.new()
	shape.shape = Body.hull(n)
	p.mass = Body.radius(n) * 50.0
	p.add_child(shape)
	var view := FX.mesh(p, Body.hull_lines(n), Body.hitbox_material())
	view.add_to_group("hitbox")
	view.visible = get_parent().show_hitboxes
	for other in parts.values():
		p.add_collision_exception_with(other)
	p.skin = Damage.material(tint)
	FX.mesh(p, Body.skin_mesh(n), p.skin)
	p.channels = MeshInstance3D.new()
	p.add_child(p.channels)
	var cloth := Color(d.col[0][0], d.col[0][1], d.col[0][2]) * 0.8
	for other in d.caps:
		var mat := FX.mat(cloth, 0.8)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		p.caps[other] = FX.mesh(p, Body.cap_mesh(n, other), mat)
	add_child(p)
	p.part_name = n
	parts[n] = p
	var to := ""
	if n == "head" or n.begins_with("arm"):
		to = "chest"
	elif n == "chest" or n.begins_with("thigh"):
		to = "pelvis"
	elif n.begins_with("hand"):
		to = "arm" + n.right(1)
	elif n.begins_with("shin"):
		to = "thigh" + n.right(1)
	if to != "":
		var parent = parts[to]
		p.parent_part = parent
		var j := ConeTwistJoint3D.new()
		j.position = at + Body.vec(d.caps[to].c)
		j.basis = Basis(Quaternion(Vector3.RIGHT, (centre - Body.vec(d.caps[to].c)).normalized()))
		j.swing_span = 0.7
		j.twist_span = 0.35
		add_child(j)
		j.node_a = j.get_path_to(parent)
		j.node_b = j.get_path_to(p)
		p.joint = j
		p.anchor = Body.vec(d.caps[to].c) - centre
		pivot[n] = Body.vec(d.caps[to].c)

# зоны урона: голова смертельна, конечности ранят, ноги замедляют
func damage(amount: float, part: String) -> void:
	if dead:
		return
	var zone := 3.0 if part == "head" else (1.2 if part in ["chest", "pelvis"] else 0.45)
	hp -= amount * zone
	if part.begins_with("thigh") or part.begins_with("shin"):
		limp = 0.4
	if hp <= 0.0:
		die()

func die() -> void:
	if dead:
		return
	dead = true
	for p in parts.values():
		if p.visible:
			p.freeze = false

func grab(p) -> void:
	die()
	grabbed.append(p)
	if grabbed.size() == 2:
		tear.progress = 0.0
		start = p.holder.global_position.distance_to(grabbed[0].holder.global_position)

func release(p) -> void:
	grabbed.erase(p)
	tear.progress = 0.0

func _chain(p) -> Array:
	var a := []
	while p:
		a.append(p)
		p = p.parent_part
	return a

func _physics_process(dt: float) -> void:
	if not dead:
		if ai:
			_live(dt)
		return
	if grabbed.size() < 2:
		return
	var a := _chain(grabbed[0])
	var b := _chain(grabbed[1])
	var path := a.filter(func(x): return not x in b) + b.filter(func(x): return not x in a)
	var cut = null
	for x in path:
		if x.joint and (cut == null or x.is_waist):
			cut = x
	if cut == null:
		return
	var stretch: float = grabbed[0].holder.global_position.distance_to(grabbed[1].holder.global_position) - start
	var torn: bool = tear.step(stretch, dt, cut.is_waist)
	for p in grabbed:
		p.holder.buzz(tear.progress)
	if tear.progress > 0.4 and randf() < 0.1:
		FX.blood(get_parent(), cut.to_global(cut.anchor), 6)
	if torn:
		last_pull = grabbed[1].holder.global_position - grabbed[0].holder.global_position
		cut.sever(Vector3.ZERO)
		last_pull = Vector3.ZERO
		tear.progress = 0.0

func _blocked(dir: Vector3) -> bool:
	var from := brain.pos + Vector3(0, 0.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 0.6)
	q.exclude = parts.values().map(func(p): return p.get_rid())
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return not r.is_empty() and r.collider is StaticBody3D

func _live(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var main := get_parent()
	var speed := brain.think(dt, cam.global_position, main.player_armed()) * limp
	var forward := Vector3(sin(brain.yaw), 0, cos(brain.yaw))
	if speed > 0.0:
		if _blocked(forward):
			brain.yaw += 2.0 + randf()
			brain.target = brain.pos - forward * 3.0 if brain.state == "walk" else brain.target
		else:
			brain.pos += forward * speed * dt
			brain.pos.x = clampf(brain.pos.x, -brain.bound, brain.bound)
			brain.pos.z = clampf(brain.pos.z, -brain.bound, brain.bound)
	brain.phase += dt * (3.0 + speed * 3.5) if speed > 0.0 else dt
	var flat := Vector2(cam.global_position.x - brain.pos.x, cam.global_position.z - brain.pos.z)
	if brain.state == "angry" and flat.length() < 1.0 and brain.punch_wait <= 0.0:
		brain.punch_wait = 1.0
		punched.emit()
	pose(speed)

func pose(speed: float) -> void:
	var root := Transform3D(Basis(Vector3.UP, brain.yaw), brain.pos + Vector3(0, absf(sin(brain.phase)) * speed * 0.02, 0))
	var delta := {pelvis = Transform3D()}
	for n in ["pelvis", "chest", "head", "armr", "arml", "handr", "handl", "thighr", "thighl", "shinr", "shinl"]:
		var p = parts[n]
		if n != "pelvis":
			var at: Vector3 = pivot[n]
			delta[n] = delta[p.parent_part.part_name] * Transform3D(Basis(), at) * Transform3D(Basis.from_euler(brain.angles(n, speed)), Vector3.ZERO) * Transform3D(Basis(), -at)
		p.global_transform = root * delta[n] * rest[n]
