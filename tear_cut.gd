extends RefCounted
# случайная линия разрыва: кусок одной части тела переходит к соседней.
# Обе стороны рисуют один и тот же меш, шейдер делит его по рваной границе - без расчётов на процессоре
const Body = preload("res://body.gd")

# возвращает {donor, receiver, piece, edge} в мировых координатах
static func split(child: Node3D, parent: Node3D, wound: Vector3, pull: Vector3) -> Dictionary:
	var donor: Node3D = child if randf() < 0.5 else parent
	if donor.is_head or donor.cuts.size() >= 3 or not donor.visible:
		donor = parent if donor == child else child
	if donor.cuts.size() >= 3:
		return {}
	var receiver: Node3D = parent if donor == child else child
	var joint: Vector3 = donor.to_local(wound)
	var n := -joint.normalized()
	n = -n if n.dot(-joint) < 0.0 else n
	# направление рывка и случай наклоняют линию
	var tilt: Vector3 = donor.global_basis.inverse() * pull.normalized()
	if tilt.dot(n) < 0.0:
		tilt = -tilt
	n = (n + tilt * randf_range(0.1, 0.6) + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.7).normalized()
	var radius := Body.radius(donor.part_name)
	var offset := randf_range(0.025, minf(0.11, radius * 1.2))
	var reach := offset + radius * randf_range(1.2, 1.8)
	var cut := {joint = joint, n = n, offset = offset, reach = reach, seed = randf() * 100.0}
	donor.cuts.append(cut)
	_apply(donor.skin, donor.cuts, false)
	var material: ShaderMaterial = donor.skin.duplicate()
	_apply(material, donor.cuts, true)
	var piece := MeshInstance3D.new()
	piece.mesh = Body.skin_mesh(donor.part_name)
	piece.material_override = material
	receiver.add_child(piece)
	piece.global_transform = donor.global_transform
	# точки кожи вдоль новой границы - к ним крепятся мясо и жилы
	var edge: Array = []
	var verts: PackedVector3Array = piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var start := randi() % 7
	for i in range(start, verts.size(), 3):
		var d := verts[i] - joint
		if d.length() < reach and absf(d.dot(n) - offset) < 0.014:
			edge.append(donor.to_global(verts[i]))
	edge.shuffle()
	return {donor = donor, receiver = receiver, piece = piece, edge = edge}

static func _apply(m: ShaderMaterial, cuts: Array, piece: bool) -> void:
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var seeds := Vector3.ZERO
	for i in cuts.size():
		var c = cuts[i]
		a.append(Vector4(c.joint.x, c.joint.y, c.joint.z, c.reach))
		b.append(Vector4(c.n.x, c.n.y, c.n.z, c.offset))
		seeds[i] = c.seed
	a.resize(3)
	b.resize(3)
	m.set_shader_parameter("cut_count", cuts.size())
	m.set_shader_parameter("cut_a", a)
	m.set_shader_parameter("cut_b", b)
	m.set_shader_parameter("cut_seed", seeds)
	m.set_shader_parameter("is_piece", piece)
