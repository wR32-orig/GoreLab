extends RefCounted
static func mat(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

static func mesh(parent: Node, m: Mesh, material: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = material
	i.position = pos
	parent.add_child(i)
	return i

static func ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func blood(world: Node, pos: Vector3, amount: int) -> void:
	var p := CPUParticles3D.new()
	var drop := ball(0.012)
	drop.material = mat(Color(0.3, 0.0, 0.0), 0.15)
	p.mesh = drop
	p.amount = clampi(amount, 4, 120)
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 0.8
	p.spread = 180.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 3.0
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	world.get_tree().create_timer(1.2).timeout.connect(p.queue_free)
	if pos.y < 1.8:
		var disc := CylinderMesh.new()
		disc.top_radius = randf_range(0.03, 0.04) + amount * 0.0008
		disc.bottom_radius = disc.top_radius
		disc.height = 0.002
		var stain := mesh(world, disc, drop.material)
		stain.global_position = Vector3(pos.x + randf_range(-0.2, 0.2), randf_range(0.002, 0.006), pos.z + randf_range(-0.2, 0.2))
		world.get_tree().create_timer(30.0).timeout.connect(stain.queue_free)
