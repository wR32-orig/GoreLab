extends RefCounted
# меши тела из body.json (модель MakeHuman, CC0), разрезанной по суставам
static var data := {}
static var meshes := {}
const RADIUS = {head = 0.11, chest = 0.155, pelvis = 0.14, arm = 0.05, hand = 0.04, thigh = 0.085, shin = 0.058}

static func get_data() -> Dictionary:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string("res://body.json"))
	return data

static func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func radius(n: String) -> float:
	return RADIUS[n] if n in RADIUS else RADIUS[n.left(-1)]

static func skin_mesh(n: String, tint := Color.WHITE) -> ArrayMesh:
	var key := n + str(tint)
	if key in meshes:
		return meshes[key]
	var d: Dictionary = get_data()[n]
	var centre := vec(d.c)
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i in d.v.size():
		v.append(vec(d.v[i]) - centre)
		nr.append(vec(d.n[i]))
		var col := Color(d.col[i][0], d.col[i][1], d.col[i][2])
		c.append(col * tint if col.r < 0.4 else col)
	for i in d.i:
		idx.append(int(i))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	meshes[key] = m
	return m

static var lines := {}
static var line_material: StandardMaterial3D
static func hull_lines(n: String) -> Mesh:
	if n not in lines:
		lines[n] = hull(n).get_debug_mesh()
	return lines[n]

static func hitbox_material() -> StandardMaterial3D:
	if line_material == null:
		line_material = StandardMaterial3D.new()
		line_material.albedo_color = Color(0.1, 1.0, 0.2, 0.12)
		line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return line_material

static var hulls := {}
static func hull(n: String) -> ConvexPolygonShape3D:
	if n not in hulls:
		hulls[n] = skin_mesh(n).create_convex_shape(true, true)
	return hulls[n]

static var shared_skin: StandardMaterial3D
static func skin_material() -> StandardMaterial3D:
	if shared_skin:
		return shared_skin
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.62
	m.rim_enabled = true
	m.rim = 0.15
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(14, 14, 14)
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.as_normal_map = true
	noise.noise = FastNoiseLite.new()
	m.normal_enabled = true
	m.normal_scale = 0.35
	m.normal_texture = noise
	shared_skin = m
	return m

static var cap_cache := {}
static func cap_mesh(n: String, other: String) -> ArrayMesh:
	var key := n + "/" + other
	if key in cap_cache:
		return cap_cache[key]
	var d: Dictionary = get_data()[n]
	var centre := vec(d.c)
	var v := PackedVector3Array()
	for p in d.caps[other].v:
		v.append(vec(p) - centre)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in v:
		st.add_vertex(p)
	st.generate_normals()
	cap_cache[key] = st.commit()
	return cap_cache[key]

static func _arrays(d: Dictionary, v_src: Array, n_src: Array) -> Array:
	var centre := vec(d.c)
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	for i in v_src.size():
		v.append(vec(v_src[i]) - centre)
		nr.append(vec(n_src[i]))
	return [v, nr]

# кисть с пятью формами сгибания (по одной на палец)
static func hand_mesh(n: String) -> ArrayMesh:
	var d: Dictionary = get_data()[n]
	var m := ArrayMesh.new()
	m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes := []
	for f in 5:
		m.add_blend_shape("finger%d" % f)
		var vn := _arrays(d, d.shapes[f].v, d.shapes[f].n)
		var s := []
		s.resize(Mesh.ARRAY_MAX)
		s[Mesh.ARRAY_VERTEX] = vn[0]
		s[Mesh.ARRAY_NORMAL] = vn[1]
		s = s.slice(0, 3)
		shapes.append(s)
	var base := _arrays(d, d.v, d.n)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = base[0]
	arr[Mesh.ARRAY_NORMAL] = base[1]
	var idx := PackedInt32Array()
	for i in d.i:
		idx.append(int(i))
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, shapes)
	return m
