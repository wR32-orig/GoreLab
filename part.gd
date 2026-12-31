extends RigidBody3D
const FX = preload("res://fx.gd")
const Sfx = preload("res://sfx.gd")
var npc
var parent_part
var joint: Joint3D
var is_head := false
var is_waist := false
var health := 100.0
var holder: Node3D
var part_name := ""
var caps := {}
var anchor := Vector3.ZERO

func hurt(amount: float, point: Vector3, dir: Vector3, burst := false, can_sever := true) -> void:
	npc.damage(amount, part_name)
	npc.get_parent().alarm(point)
	health -= amount
	FX.blood(npc.get_parent(), point, int(amount / 2.0))
	apply_impulse(dir * minf(amount * 0.05, 4.0), point - global_position)
	if health > 0.0:
		return
	if is_head and burst:
		burst_head(dir)
	elif can_sever:
		sever(dir * 2.0)

func sever(impulse: Vector3) -> void:
	if joint == null:
		return
	npc.die()
	var wound: Vector3 = to_global(anchor)
	joint.queue_free()
	joint = null
	var flesh := FX.mat(Color(0.32, 0.008, 0.008), 0.12)
	flesh.cull_mode = BaseMaterial3D.CULL_DISABLED
	for pair in [[self, parent_part], [parent_part, self]]:
		var body = pair[0]
		var cap: MeshInstance3D = body.caps.get(pair[1].part_name)
		if cap:
			cap.material_override = flesh
		var at: Vector3 = body.to_local(wound)
		FX.mesh(body, FX.ball(0.016), FX.mat(Color(0.82, 0.76, 0.62), 0.4), at)
		for i in 7:
			FX.mesh(body, FX.ball(randf_range(0.008, 0.02)), flesh, at + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.05)
	parent_part = null
	Sfx.play(npc.get_parent(), "wet", wound)
	apply_central_impulse(impulse)
	FX.blood(npc.get_parent(), wound, 120)

func burst_head(dir: Vector3) -> void:
	npc.die()
	var world: Node = npc.get_parent()
	FX.blood(world, global_position, 120)
	Sfx.play(world, "wet", global_position)
	for i in 14:
		var c := RigidBody3D.new()
		var s := randf_range(0.02, 0.05)
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(s, s * 0.6, s)
		shape.shape = b
		c.add_child(shape)
		FX.mesh(c, FX.box(b.size), FX.mat(Color(0.8, 0.75, 0.6) if i < 5 else Color(0.35, 0.02, 0.02)))
		c.mass = 0.05
		world.add_child(c)
		c.global_position = global_position + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.12
		c.linear_velocity = dir * 2.0 + Vector3(randf() - 0.5, randf(), randf() - 0.5) * 3.0
		world.get_tree().create_timer(10.0).timeout.connect(c.queue_free)
	if joint:
		joint.queue_free()
		joint = null
	visible = false
	collision_layer = 0
	collision_mask = 0
	freeze = true
