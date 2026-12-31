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

static func skin_material() -> StandardMaterial3D:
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
	return m

static func cap_mesh(n: String, other: String) -> ArrayMesh:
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
	return st.commit()
