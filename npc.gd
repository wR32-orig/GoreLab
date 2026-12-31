extends Node3D
const FX = preload("res://fx.gd")
const Part = preload("res://part.gd")
const Body = preload("res://body.gd")
const Tear = preload("res://tear.gd")
var dead := false
var parts := {}
var grabbed: Array = []
var tear := Tear.new()
var start := 0.0

func build(at: Vector3) -> void:
	var tint := Color.from_hsv(randf(), randf_range(0.0, 0.35), randf_range(0.8, 1.3))
	var skin := Body.skin_material()
	for n in ["pelvis", "chest", "head", "armr", "arml", "handr", "handl", "thighr", "thighl", "shinr", "shinl"]:
		_part(n, at, skin, tint)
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

func _part(n: String, at: Vector3, skin: Material, tint: Color) -> void:
	var d: Dictionary = Body.get_data()[n]
	var centre := Body.vec(d.c)
	var p = Part.new()
	p.npc = self
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.freeze = true
	p.position = at + centre
	var shape := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = Body.radius(n)
	var a := Body.vec(d.a)
	var b := Body.vec(d.b)
	var length := a.distance_to(b)
	if n == "head":
		length = 0.24
	elif n.begins_with("hand"):
		length *= 1.5
	c.height = maxf(length, c.radius * 2.0)
	shape.shape = c
	if n != "head" and n != "pelvis" and n != "chest":
		shape.basis = Basis(Quaternion(Vector3.UP, (a - b).normalized()))
	p.mass = c.radius * 50.0
	p.add_child(shape)
	FX.mesh(p, Body.skin_mesh(n, tint), skin)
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
		var cam := get_viewport().get_camera_3d()
		if cam:
			var away: Vector3 = parts.pelvis.global_position - cam.global_position
			away.y = 0.0
			if away.length() < 2.5:
				var move := away.normalized() * dt
				var next: Vector3 = parts.pelvis.global_position + move
				if absf(next.x) < 4.5 and absf(next.z) < 4.5:
					position += move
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
		FX.blood(get_parent(), cut.joint.global_position, 6)
	if torn:
		cut.sever(Vector3.ZERO)
		tear.progress = 0.0
