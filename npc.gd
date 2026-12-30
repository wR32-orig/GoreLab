extends Node3D
const FX = preload("res://fx.gd")
const Part = preload("res://part.gd")
const Tear = preload("res://tear.gd")
var dead := false
var parts := {}
var grabbed: Array = []
var tear := Tear.new()
var start := 0.0

func build(at: Vector3) -> void:
	var skin := FX.mat(Color.from_hsv(0.07, randf_range(0.3, 0.55), randf_range(0.55, 0.85)), 0.55)
	var shirt := FX.mat(Color.from_hsv(randf(), 0.4, 0.35), 0.9)
	var jeans := FX.mat(Color(0.08, 0.12, 0.22), 0.9)
	_part("pelvis", "", at + Vector3(0, 0.98, 0), 0.13, 0.28, 0.0, jeans)
	var chest = _part("chest", "pelvis", at + Vector3(0, 1.3, 0), 0.16, 0.42, 1.11, shirt)
	chest.is_waist = true
	chest.health = 250.0
	var head = _part("head", "chest", at + Vector3(0, 1.67, 0), 0.11, 0.27, 1.53, skin)
	head.is_head = true
	for x in [-0.035, 0.035]:
		FX.mesh(head, FX.ball(0.012), FX.mat(Color.BLACK, 0.1), Vector3(x, 0.02, 0.105))
	FX.mesh(head, FX.ball(0.112), FX.mat(Color(0.08, 0.05, 0.03), 0.9), Vector3(0, 0.035, -0.015))
	FX.mesh(head, FX.ball(0.02), skin, Vector3(0, -0.015, 0.11))
	for s in [-1, 1]:
		var n := "l" if s < 0 else "r"
		_part("arm" + n, "chest", at + Vector3(s * 0.23, 1.31, 0), 0.055, 0.32, 1.47, shirt)
		_part("hand" + n, "arm" + n, at + Vector3(s * 0.23, 0.98, 0), 0.042, 0.33, 1.15, skin)
		_part("thigh" + n, "pelvis", at + Vector3(s * 0.095, 0.67, 0), 0.082, 0.42, 0.89, jeans)
		_part("shin" + n, "thigh" + n, at + Vector3(s * 0.095, 0.24, 0), 0.062, 0.46, 0.47, jeans)

func _part(n: String, to: String, pos: Vector3, r: float, h: float, joint_y: float, m: Material):
	var p = Part.new()
	p.npc = self
	p.mass = r * 50.0
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.freeze = true
	p.position = pos
	var shape := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	shape.shape = c
	p.add_child(shape)
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = c.height
	cm.radial_segments = 16
	FX.mesh(p, cm, m)
	add_child(p)
	parts[n] = p
	if to != "":
		var parent = parts[to]
		p.parent_part = parent
		var j := ConeTwistJoint3D.new()
		j.position = Vector3(pos.x, pos.y + joint_y - pos.y, pos.z)
		j.rotation.z = -PI / 2.0
		j.swing_span = 0.8
		j.twist_span = 0.4
		add_child(j)
		j.node_a = j.get_path_to(parent)
		j.node_b = j.get_path_to(p)
		p.joint = j
	return p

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
