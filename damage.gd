extends RefCounted
# раны на модели: отверстия вырезает шейдер, стенки каналов собраны в один меш на часть тела
const Body = preload("res://body.gd")
const FX = preload("res://fx.gd")
const MAX := 8

static var shader: Shader
static var probes := {}
static var flesh: StandardMaterial3D
static var lead: StandardMaterial3D

static func material(tint: Color) -> ShaderMaterial:
	if shader == null:
		shader = Shader.new()
		shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint = vec3(1.0);
uniform int count = 0;
uniform vec4 from[8];
uniform vec4 to[8];
uniform int cut_count = 0;
uniform vec4 cut_a[3];
uniform vec4 cut_b[3];
uniform vec3 cut_seed;
uniform bool is_piece = false;
uniform float bleed = 0.0;
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void fragment() {
	float wet = 0.0;
	for (int i = 0; i < cut_count; i++) {
		vec3 q = lp - cut_a[i].xyz;
		float jag = (noise(lp * 22.0 + cut_seed[i]) - 0.5) * 0.085 + (noise(lp * 75.0 + cut_seed[i]) - 0.5) * 0.028 + (noise(lp * 220.0) - 0.5) * 0.008;
		float side = max(dot(q, cut_b[i].xyz) - cut_b[i].w + jag, length(q) - cut_a[i].w - jag);
		bool wanted = is_piece && i == cut_count - 1;
		if (wanted ? side >= 0.0 : side < 0.0) discard;
		wet = max(wet, 1.0 - smoothstep(0.004, 0.022, abs(side)));
	}
	for (int i = 0; i < count; i++) {
		vec3 a = from[i].xyz; vec3 ab = to[i].xyz - a;
		float t = clamp(dot(lp - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
		float r = from[i].w;
		float rough = 1.0 + (noise(lp * (r > 0.05 ? 28.0 : 260.0) + to[i].w) - 0.5) * (r > 0.05 ? 0.7 : 0.45);
		float d = length(lp - a - ab * t) / (r * rough);
		if (d < 1.0) discard;
		wet = max(wet, 1.0 - smoothstep(1.05, r > 0.05 ? 1.35 : 2.4, d));
		// потёк вниз от раны и расползающееся пятно
		vec3 hole = r > 0.05 ? a : a + normalize(ab + vec3(1e-5)) * 0.03;
		vec3 rel = lp - hole;
		float down = -rel.y;
		float run = (r * 1.1 + 0.006) * (0.4 + noise(lp * 55.0 + to[i].w));
		if (down > 0.0 && down < bleed * (0.14 + r) && length(rel.xz) < run) wet = max(wet, 0.85);
		wet = max(wet, (1.0 - smoothstep(0.0, r + bleed * 0.045, length(rel) - r)) * noise(lp * 70.0 + to[i].w) * 1.4 * bleed);
	}
	vec3 c = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	if (COLOR.r < 0.4) c *= tint;
	vec3 meat = vec3(0.10, 0.002, 0.002) * (0.5 + noise(lp * 90.0));
	wet = clamp(wet, 0.0, 1.0);
	ALBEDO = mix(c, meat, wet);
	ROUGHNESS = mix(0.65, 0.5, wet);
	SPECULAR = mix(0.5, 0.08, wet);
	if (!FRONT_FACING) { ALBEDO = meat; ROUGHNESS = 0.5; SPECULAR = 0.08; NORMAL = -NORMAL; }
}"""
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	return m

# невидимые копии частей тела далеко под картой: по ним ищем точный вход и выход пули
static func prepare(world: Node3D) -> void:
	probes.clear()
	var k := 0
	for n in Body.get_data():
		var body := StaticBody3D.new()
		body.collision_layer = 1 << 19
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var mesh: ConcavePolygonShape3D = Body.skin_mesh(n).create_trimesh_shape()
		mesh.backface_collision = true
		shape.shape = mesh
		body.add_child(shape)
		body.position = Vector3(k * 4.0, -200.0, 0)
		world.add_child(body)
		probes[n] = body
		k += 1

static func _cast(world: World3D, at: Vector3, a: Vector3, b: Vector3) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(a + at, b + at, 1 << 19)
	var r := world.direct_space_state.intersect_ray(q)
	return null if r.is_empty() else r.position - at

# вид раны по оружию; true - рана появилась
static func wound(part: Node3D, weapon: String, point: Vector3, dir: Vector3) -> bool:
	var at: Vector3 = probes[part.part_name].position
	var d: Vector3 = (part.global_basis.inverse() * dir).normalized()
	var p: Vector3 = part.to_local(point)
	var world := part.get_world_3d()
	var entry = _cast(world, at, p - d * 0.2, p + d * 0.6)
	if entry == null:
		return false
	var exit = _cast(world, at, entry + d * 0.004, entry + d * 0.8)
	var thick: float = entry.distance_to(exit) if exit != null else 0.12
	match weapon:
		"pistol":   # узкий слепой канал, пуля почти у другой стороны
			_add(part, entry - d * 0.03, entry + d * maxf(thick - 0.015, 0.02), 0.008, true)
		"rifle":    # сквозная, с сосиску
			_add(part, entry - d * 0.03, entry + d * (thick + 0.04), 0.0135, false)
		"crater":   # дробовик в упор: дыра с футбольный мяч
			_add(part, entry + d * 0.04, entry + d * 0.045, 0.11, false)
		"pellet":
			_add(part, entry - d * 0.02, entry + d * 0.03, 0.005, false)
		"knife":
			var side := d.cross(Vector3.UP).normalized() * 0.035
			_add(part, entry - side, entry + side, 0.006, false)
		_:
			return false
	return true

static func _add(part: Node3D, a: Vector3, b: Vector3, r: float, bullet: bool) -> void:
	var list: Array = part.wounds
	if list.size() >= MAX:
		list.pop_front()
	list.append({a = a, b = b, r = r, bullet = bullet, seed = randf() * 50.0})
	var from := PackedVector4Array()
	var to := PackedVector4Array()
	for w in list:
		from.append(Vector4(w.a.x, w.a.y, w.a.z, w.r))
		to.append(Vector4(w.b.x, w.b.y, w.b.z, w.seed))
	from.resize(MAX)
	to.resize(MAX)
	part.skin.set_shader_parameter("count", list.size())
	part.skin.set_shader_parameter("from", from)
	part.skin.set_shader_parameter("to", to)
	_channels(part)
	part.npc.get_parent().gore.soak(part)

# стенки всех узких каналов части тела - один меш
static func _channels(part: Node3D) -> void:
	if flesh == null:
		flesh = FX.mat(Color(0.16, 0.004, 0.004), 0.15)
		flesh.cull_mode = BaseMaterial3D.CULL_DISABLED
		lead = FX.mat(Color(0.55, 0.32, 0.14), 0.25, 0.9)
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slugs := SurfaceTool.new()
	slugs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_wall := false
	var has_slug := false
	for w in part.wounds:
		if w.r > 0.03 or w.r < 0.007 or w.a.distance_to(w.b) < 0.05:
			continue
		var axis: Vector3 = (w.b - w.a).normalized()
		var x := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := axis.cross(x)
		var start: Vector3 = w.a + axis * 0.033
		var end: Vector3 = w.b if w.bullet else w.b - axis * 0.043
		for i in 10:
			var u: Vector3 = (x * cos(TAU * i / 10.0) + y * sin(TAU * i / 10.0)) * w.r * 1.05
			var v: Vector3 = (x * cos(TAU * (i + 1) / 10.0) + y * sin(TAU * (i + 1) / 10.0)) * w.r * 1.05
			for q in [start + u, end + u, end + v, start + u, end + v, start + v]:
				walls.add_vertex(q)
			if w.bullet:
				for q in [end + u, end + v, end]:
					walls.add_vertex(q)
				for q in [end + u * 0.8 - axis * 0.002, end + v * 0.8 - axis * 0.002, end - axis * 0.012]:
					slugs.add_vertex(q)
				has_slug = true
		has_wall = true
	var mesh := ArrayMesh.new()
	if has_wall:
		walls.generate_normals()
		walls.set_material(flesh)
		walls.commit(mesh)
	if has_slug:
		slugs.generate_normals()
		slugs.set_material(lead)
		slugs.commit(mesh)
	part.channels.mesh = mesh

# палец в ране: возвращает {tip - куда пустить кончик пальца} или пусто
static func probe(part: Node3D, tip: Vector3) -> Dictionary:
	var p: Vector3 = part.to_local(tip)
	for w in part.wounds:
		if w.r > 0.03 or w.r < 0.007:
			continue
		var ab: Vector3 = w.b - w.a
		var length := ab.length()
		var axis := ab / length
		var depth: float = (p - w.a).dot(axis) - 0.03
		if depth < 0.0 or depth > length or (p - w.a).slide(axis).length() > w.r + 0.012:
			continue
		var stop: float = minf(depth, length - 0.042 if w.bullet else length)
		return {tip = part.to_global(w.a + axis * (stop + 0.03)), depth = depth}
	return {}

# обрубок: несколько готовых вариантов на всех, вместо восьми объектов на каждый разрыв
static var stumps: Array = []
static func stump() -> ArrayMesh:
	while stumps.size() < 6:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 9:
			var ball := FX.ball(randf_range(0.007, 0.022))
			ball.radial_segments = 7
			ball.rings = 4
			st.append_from(ball, 0, Transform3D(Basis(), Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.055))
		stumps.append(st.commit())
	return stumps.pick_random()
