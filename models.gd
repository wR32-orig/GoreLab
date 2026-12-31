extends RefCounted
const FX = preload("res://fx.gd")
static var steel := FX.mat(Color(0.42, 0.43, 0.46), 0.28, 0.95)
static var black := FX.mat(Color(0.035, 0.037, 0.04), 0.42, 0.55)
static var poly := FX.mat(Color(0.05, 0.05, 0.052), 0.8)
static var wood := FX.mat(Color(0.25, 0.11, 0.04), 0.5)
static var orange := FX.mat(Color(0.75, 0.22, 0.01), 0.45, 0.2)
static var tan_mat := FX.mat(Color(0.35, 0.27, 0.15), 0.85)

# профиль (z, y) выдавливается по ширине с фаской
static func prism(parent: Node, pts: Array, width: float, m: Material) -> MeshInstance3D:
	var p := PackedVector2Array()
	var centre := Vector2.ZERO
	for q in pts:
		p.append(Vector2(q[0], q[1]))
		centre += p[-1] / pts.size()
	var tris := Geometry2D.triangulate_polygon(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var h := width / 2.0
	var bevel := minf(width * 0.18, 0.004)
	var inner := PackedVector2Array()
	for q in p:
		inner.append(q.move_toward(centre, bevel * 1.4))
	var v := func(q: Vector2, x: float): st.add_vertex(Vector3(x, q.y, q.x))
	var tri := func(a: Vector3, b: Vector3, c: Vector3):
		for q in [a, b, c]:
			st.add_vertex(q)
	for side in [-1.0, 1.0]:
		for i in range(0, tris.size(), 3):
			for k in ([0, 1, 2] if side > 0 else [0, 2, 1]):
				v.call(inner[tris[i + k]], side * h)
	var n := p.size()
	for i in n:
		var j := (i + 1) % n
		for seg in [[inner[i], -h, p[i], -h + bevel, inner[j], p[j]], [p[i], -h + bevel, p[i], h - bevel, p[j], p[j]], [p[i], h - bevel, inner[i], h, p[j], inner[j]]]:
			var a := Vector3(seg[1], seg[0].y, seg[0].x)
			var b := Vector3(seg[3], seg[2].y, seg[2].x)
			var c := Vector3(seg[1], seg[4].y, seg[4].x)
			var d := Vector3(seg[3], seg[5].y, seg[5].x)
			tri.call(a, b, d)
			tri.call(a, d, c)
	st.generate_normals()
	var mat := m.duplicate()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return FX.mesh(parent, st.commit(), mat)

static func rod(parent: Node, r: float, length: float, pos: Vector3, m: Material, axis := "z") -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = length
	c.radial_segments = 20
	var i := FX.mesh(parent, c, m, pos)
	if axis == "z":
		i.rotation.x = PI / 2.0
	elif axis == "x":
		i.rotation.z = PI / 2.0
	return i

static func block(parent: Node, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var r := prism(parent, [[-size.z / 2, -size.y / 2], [size.z / 2, -size.y / 2], [size.z / 2, size.y / 2], [-size.z / 2, size.y / 2]], size.x, m)
	r.position = pos
	return r

static func build(w: Node3D, kind: String) -> void:
	match kind:
		"pistol":
			prism(w, [[0.012, 0.015], [0.05, -0.095], [0.006, -0.103], [-0.022, -0.01], [-0.075, -0.004], [-0.08, 0.018], [0.03, 0.02]], 0.03, poly)
			prism(w, [[-0.022, -0.012], [-0.062, -0.012], [-0.064, -0.038], [-0.02, -0.042], [-0.018, -0.036], [-0.056, -0.033], [-0.055, -0.018], [-0.022, -0.018]], 0.008, poly)
			block(w, Vector3(0.008, 0.022, 0.006), Vector3(0, -0.02, -0.03), black)
			rod(w, 0.008, 0.02, Vector3(0, 0.042, -0.165), black)
		"rifle":
			prism(w, [[0.08, 0.045], [-0.17, 0.045], [-0.17, -0.02], [-0.06, -0.025], [-0.03, -0.012], [0.08, -0.01]], 0.045, black)
			prism(w, [[0.02, -0.01], [0.055, -0.11], [0.018, -0.117], [-0.015, -0.015]], 0.03, poly)
			prism(w, [[0.08, 0.035], [0.27, 0.035], [0.275, -0.08], [0.245, -0.085], [0.17, -0.02], [0.08, -0.005]], 0.035, poly)
			rod(w, 0.027, 0.24, Vector3(0, 0.022, -0.29), poly)
			for i in 6:
				rod(w, 0.029, 0.012, Vector3(0, 0.022, -0.2 - i * 0.035), black)
			rod(w, 0.009, 0.16, Vector3(0, 0.025, -0.48), steel)
			rod(w, 0.014, 0.05, Vector3(0, 0.025, -0.56), black)
			block(w, Vector3(0.022, 0.012, 0.42), Vector3(0, 0.052, -0.17), black)
			rod(w, 0.024, 0.09, Vector3(0, 0.092, -0.04), black)
			block(w, Vector3(0.012, 0.022, 0.05), Vector3(0, 0.065, -0.04), black)
			rod(w, 0.019, 0.004, Vector3(0, 0.092, -0.087), FX.mat(Color(0.3, 0.05, 0.05), 0.05, 0.8))
		"shotgun":
			prism(w, [[0.02, 0.045], [-0.17, 0.045], [-0.17, -0.02], [0.01, -0.028]], 0.045, black)
			prism(w, [[0.01, 0.035], [0.09, 0.012], [0.3, 0.0], [0.31, -0.105], [0.27, -0.11], [0.09, -0.045], [0.06, -0.085], [0.025, -0.08], [0.0, -0.02]], 0.038, wood)
			rod(w, 0.013, 0.46, Vector3(0, 0.028, -0.39), black)
			rod(w, 0.012, 0.36, Vector3(0, -0.004, -0.35), black)
			rod(w, 0.004, 0.012, Vector3(0, 0.046, -0.6), steel, "y")
		"knife":
			prism(w, [[-0.058, 0.018], [-0.2, 0.016], [-0.265, 0.002], [-0.21, -0.018], [-0.058, -0.018]], 0.004, steel)
			prism(w, [[0.055, 0.014], [-0.05, 0.016], [-0.05, -0.02], [-0.025, -0.012], [0.0, -0.018], [0.025, -0.012], [0.055, -0.017]], 0.024, poly)
			block(w, Vector3(0.012, 0.055, 0.012), Vector3(0, 0, -0.055), black)
		"chainsaw":
			prism(w, [[0.13, 0.06], [0.05, 0.095], [-0.1, 0.085], [-0.13, 0.01], [-0.11, -0.09], [0.09, -0.09], [0.14, -0.02]], 0.14, orange)
			prism(w, [[0.13, 0.07], [0.22, 0.055], [0.22, -0.05], [0.11, -0.07], [0.12, -0.045], [0.19, -0.03], [0.19, 0.03], [0.12, 0.04]], 0.04, poly)
			for x in [-0.085, 0.085]:
				rod(w, 0.011, 0.14, Vector3(x, 0.08, -0.07), black, "y")
			rod(w, 0.012, 0.19, Vector3(0, 0.15, -0.07), black, "x")
			rod(w, 0.045, 0.012, Vector3(0.075, -0.01, 0.03), black, "x")
			prism(w, [[-0.1, 0.045], [-0.62, 0.04], [-0.665, 0.0], [-0.62, -0.04], [-0.1, -0.045]], 0.008, steel)
			for i in 24:
				var z := -0.14 - i * 0.02
				for y in [-0.05, 0.05]:
					prism(w, [[z, y * 0.86], [z - 0.014, y * 0.86], [z - 0.004, y * 1.1]], 0.012, black)
		"pan":
			rod(w, 0.015, 0.2, Vector3(0, 0, -0.01), black)
			rod(w, 0.13, 0.008, Vector3(0, -0.018, -0.23), black, "y")
			var rim := TorusMesh.new()
			rim.inner_radius = 0.127
			rim.outer_radius = 0.142
			FX.mesh(w, rim, black, Vector3(0, 0.006, -0.23))
			var wall := rod(w, 0.135, 0.045, Vector3(0, 0.0, -0.23), black.duplicate(), "y")
			wall.mesh.cap_top = false
			wall.mesh.cap_bottom = false
			wall.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		"pencil":
			rod(w, 0.0042, 0.16, Vector3.ZERO, FX.mat(Color(0.95, 0.68, 0.03), 0.35))
			var tip := rod(w, 0.0042, 0.018, Vector3(0, 0, -0.089), FX.mat(Color(0.75, 0.55, 0.35)))
			tip.mesh.top_radius = 0.0008
			tip.rotation.x = -PI / 2.0
			rod(w, 0.0045, 0.012, Vector3(0, 0, 0.086), steel)
			rod(w, 0.0043, 0.01, Vector3(0, 0, 0.097), FX.mat(Color(0.8, 0.35, 0.35)))
