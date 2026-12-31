extends Node3D
# ошмётки (один MultiMesh) и жилы (один меш) - два вызова отрисовки на всё
const FX = preload("res://fx.gd")
const MAX := 320
const STEPS := 7

var multi := MultiMesh.new()
var items: Array = []
var next := 0
var strands: Array = []
var lines := ImmediateMesh.new()

func _ready() -> void:
	var lump := FX.ball(0.5)
	lump.radial_segments = 6
	lump.rings = 3
	var m := FX.mat(Color.WHITE, 0.25)
	m.vertex_color_use_as_albedo = true
	lump.material = m
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = lump
	multi.instance_count = MAX
	multi.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = multi
	mi.custom_aabb = AABB(Vector3(-30, -2, -30), Vector3(60, 12, 60))
	add_child(mi)
	var red := FX.mat(Color(0.22, 0.008, 0.008), 0.2)
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sm := FX.mesh(self, lines, red)
	sm.custom_aabb = mi.custom_aabb

func clear() -> void:
	items.clear()
	strands.clear()
	next = 0
	multi.visible_instance_count = 0
	lines.clear_surfaces()

func burst(at: Vector3, push: Vector3, count: int) -> void:
	for i in count:
		var roll := randf()
		var color := Color(0.75, 0.68, 0.52) if roll < 0.08 else (Color(0.5, 0.3, 0.05) if roll < 0.16 else Color(randf_range(0.12, 0.4), 0.008, 0.008))
		var size := Vector3(randf_range(0.006, 0.035), randf_range(0.004, 0.018), randf_range(0.006, 0.05))
		var item := {pos = at + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.12,
			vel = push * randf_range(0.2, 1.0) + Vector3(randf() - 0.5, randf() - 0.2, randf() - 0.5) * 2.4,
			basis = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU) * Basis.from_scale(size), rest = false}
		var k := items.size()
		if k < MAX:
			items.append(item)
		else:
			k = next
			items[k] = item
			next = (next + 1) % MAX
		multi.set_instance_color(k, color)
		multi.set_instance_transform(k, Transform3D(item.basis, item.pos))
	multi.visible_instance_count = items.size()

# жила между двумя телами: тянется, потом лопается и свисает
func strand(a: Node3D, from: Vector3, b: Node3D, to: Vector3) -> void:
	if strands.size() >= 24:
		strands.pop_front()
	var pts := []
	for i in STEPS:
		pts.append(from.lerp(to, i / float(STEPS - 1)))
	strands.append({a = a, al = a.to_local(from), b = b, bl = b.to_local(to), p = pts, old = pts.duplicate(),
		limit = randf_range(0.12, 0.55), slack = randf_range(0.012, 0.04), width = randf_range(0.002, 0.009), held = true, age = 0.0})

func _physics_process(dt: float) -> void:
	for k in items.size():
		var it = items[k]
		if it.rest:
			continue
		it.vel.y -= 9.8 * dt
		it.pos += it.vel * dt
		if it.pos.y < 0.008:
			it.pos.y = 0.008
			it.rest = true
		multi.set_instance_transform(k, Transform3D(it.basis, it.pos))
	lines.clear_surfaces()
	for s in strands.duplicate():
		s.age += dt
		if s.age > 25.0 or not is_instance_valid(s.a) or not is_instance_valid(s.b) or not s.a.visible:
			strands.erase(s)
			continue
		var head: Vector3 = s.a.to_global(s.al)
		var tail: Vector3 = s.b.to_global(s.bl)
		if s.held and head.distance_to(tail) > s.limit:
			s.held = false
		for i in STEPS:
			var p: Vector3 = s.p[i]
			s.p[i] = p + (p - s.old[i]) * 0.94 + Vector3(0, -9.8, 0) * dt * dt
			s.old[i] = p
			s.p[i].y = maxf(s.p[i].y, 0.008)
		var seg: float = maxf(s.slack, head.distance_to(tail) / (STEPS - 1)) if s.held else s.slack
		for pass_i in 3:
			s.p[0] = head
			if s.held:
				s.p[STEPS - 1] = tail
			for i in STEPS - 1:
				var d: Vector3 = s.p[i + 1] - s.p[i]
				var fix: Vector3 = d * (1.0 - seg / maxf(d.length(), 0.001)) * 0.5
				s.p[i] += fix
				s.p[i + 1] -= fix
		s.p[0] = head
		lines.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in STEPS:
			var side := Vector3(s.width * (1.0 - 0.6 * i / STEPS), 0, s.width * 0.5)
			lines.surface_set_normal(Vector3.UP)
			lines.surface_add_vertex(s.p[i] - side)
			lines.surface_set_normal(Vector3.UP)
			lines.surface_add_vertex(s.p[i] + side)
		lines.surface_end()
