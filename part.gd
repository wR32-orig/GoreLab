extends RigidBody3D
const FX = preload("res://fx.gd")
const TearCut = preload("res://tear_cut.gd")
const Damage = preload("res://damage.gd")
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
var skin: ShaderMaterial
var channels: MeshInstance3D
var wounds: Array = []
var last_crater := -1000
var cuts: Array = []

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

static var flesh: StandardMaterial3D
static var bone_material: StandardMaterial3D
static var bone: SphereMesh
static func bone_mesh() -> SphereMesh:
	if bone == null:
		bone = FX.ball(0.016)
	return bone

# рана от оружия; дробовик в упор делает одну большую на залп
func shot(weapon: String, point: Vector3, dir: Vector3, distance: float) -> void:
	if weapon == "shotgun":
		if distance < 4.0:
			if Time.get_ticks_msec() - last_crater < 60:
				return
			last_crater = Time.get_ticks_msec()
			Damage.wound(self, "crater", point, dir)
		elif randf() < 0.5:
			Damage.wound(self, "pellet", point, dir)
	else:
		if Damage.wound(self, weapon, point, dir):
			bleed_from(point, -dir, 0.5 if weapon == "pistol" else 0.8, 7.0)
	var gore: Node3D = npc.get_parent().gore
	var amount := 6 if weapon == "pistol" else 12
	gore.spray(point, -dir, amount / 2, 1.5, 0.5)
	if weapon == "rifle":  # сквозная: больше вылетает со спины
		gore.spray(point + dir * 0.18, dir, amount * 2, 3.5, 0.5)

func bleed_from(point: Vector3, out: Vector3, strength: float, seconds: float) -> void:
	npc.get_parent().gore.stream(self, to_local(point), (global_basis.inverse() * out).normalized(), strength, seconds)

func parts_neck() -> Node3D:
	return npc.parts.get("chest")

func sever(impulse: Vector3) -> void:
	if joint == null:
		return
	npc.die()
	var wound: Vector3 = to_global(anchor)
	joint.queue_free()
	joint = null
	if flesh == null:
		flesh = FX.mat(Color(0.32, 0.008, 0.008), 0.12)
		flesh.cull_mode = BaseMaterial3D.CULL_DISABLED
		bone_material = FX.mat(Color(0.82, 0.76, 0.62), 0.4)
	# заготовленные срезы прячем: линия разрыва каждый раз новая
	for pair in [[self, parent_part], [parent_part, self]]:
		var cap: MeshInstance3D = pair[0].caps.get(pair[1].part_name)
		if cap:
			cap.visible = false
	var other: Node3D = parent_part
	for pair in [[self, other], [other, self]]:
		var out: Vector3 = (pair[1].global_position - pair[0].global_position).normalized()
		pair[0].bleed_from(wound, out, 1.6, randf_range(6.0, 11.0))
	var pull: Vector3 = npc.last_pull if npc.last_pull != Vector3.ZERO else impulse
	var cut := TearCut.split(self, other, wound, pull)
	var bits: Node3D = npc.get_parent().bits
	bits.burst(wound, impulse * 0.4, randi_range(25, 55))
	if not cut.is_empty():
		var edge: Array = cut.edge
		for i in mini(edge.size(), randi_range(10, 18)):
			# клочья мяса по краю, свисают с обеих сторон
			var holder: Node3D = cut.donor if i % 2 == 0 else cut.receiver
			var inward: Vector3 = edge[i].lerp(wound, randf_range(0.1, 0.45))
			var meat := FX.mesh(holder, Damage.stump(), flesh, holder.to_local(inward))
			meat.rotation = Vector3(randf(), randf(), randf()) * TAU
			meat.scale = Vector3(randf_range(0.3, 0.8), randf_range(0.5, 1.6), randf_range(0.3, 0.8))
		for i in mini(edge.size(), randi_range(4, 9)):
			bits.strand(cut.donor, edge[-1 - i], cut.receiver, edge[-1 - i].lerp(wound, 0.5))
		var at: Vector3 = wound.lerp(cut.donor.global_position, 0.25)
		var bone := FX.mesh(cut.receiver, bone_mesh(), bone_material, cut.receiver.to_local(at))
		bone.scale = Vector3(randf_range(0.6, 1.0), randf_range(1.5, 3.5), randf_range(0.6, 1.0))
		bone.look_at_from_position(bone.global_position, wound + Vector3(0.001, 0, 0))
		bone.rotate_object_local(Vector3.RIGHT, PI / 2.0 + randf() * 0.4)
	parent_part = null
	Sfx.play(npc.get_parent(), "wet", wound)
	apply_central_impulse(impulse)
	FX.blood(npc.get_parent(), wound, 120)

func burst_head(dir: Vector3) -> void:
	npc.die()
	if parts_neck():
		parts_neck().bleed_from(global_position + Vector3.DOWN * 0.1, Vector3.UP, 1.8, 9.0)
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
