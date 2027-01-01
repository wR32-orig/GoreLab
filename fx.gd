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

static func blood(world: Node, pos: Vector3, amount: int, dir := Vector3.ZERO) -> void:
	world.gore.spray(pos, dir, clampi(amount / 3, 3, 45), 2.4, 0.7 if dir != Vector3.ZERO else 1.0)
