extends Node3D
# вся кровь: капли и пятна (два MultiMesh), струи из ран, лужи и шлейфы
const DROPS := 220
const MARKS := 520

var drops: Array = []
var marks := MultiMesh.new()
var flying := MultiMesh.new()
var used := 0
var log: Array = []  # копия пятен на процессоре: {t, normal, smear}
var next := 0
var streams: Array = []
var bleeding := {}   # часть тела -> {pos, pool, size, soak}
var frame := 0

func _ready() -> void:
	log.resize(MARKS)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
varying flat vec4 info;
void vertex() { info = INSTANCE_CUSTOM; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = (noise(p * 2.5 + info.x) - 0.5) * 0.7 + (noise(p * 7.0 + info.x) - 0.5) * 0.3;
	float d = length(p) + edge;
	if (d > 0.85) discard;
	if (info.z > 0.5 && noise(vec2(p.x * 9.0 + info.x, p.y * 1.3)) < 0.3) discard;  // мазок полосами
	float dry = clamp((TIME - info.y) / 90.0, 0.0, 1.0);
	ALBEDO = mix(vec3(0.13, 0.002, 0.002), vec3(0.035, 0.004, 0.002), dry) * (1.0 - 0.35 * smoothstep(0.55, 0.85, d));
	ROUGHNESS = mix(0.08, 0.75, dry);
	SPECULAR = mix(0.55, 0.15, dry);
}"""
	var m := ShaderMaterial.new()
	m.shader = shader
	quad.material = m
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.use_custom_data = true
	marks.mesh = quad
	marks.instance_count = MARKS
	marks.visible_instance_count = 0
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.0
	drop.radial_segments = 5
	drop.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.2, 0.0, 0.0)
	dm.roughness = 0.1
	drop.material = dm
	flying.transform_format = MultiMesh.TRANSFORM_3D
	flying.mesh = drop
	flying.instance_count = DROPS
	flying.visible_instance_count = 0
	for mm in [marks, flying]:
		var i := MultiMeshInstance3D.new()
		i.multimesh = mm
		i.custom_aabb = AABB(Vector3(-30, -2, -30), Vector3(60, 12, 60))
		add_child(i)

func clear() -> void:
	drops.clear()
	streams.clear()
	bleeding.clear()
	used = 0
	next = 0
	marks.visible_instance_count = 0
	flying.visible_instance_count = 0

# пятно на любой поверхности; along - куда вытянуто
func mark(at: Vector3, normal: Vector3, width: float, length: float, along := Vector3.ZERO, smear := false) -> int:
	var k := used
	if used < MARKS:
		used += 1
	else:
		k = next
		next = (next + 1) % MARKS
		for key in bleeding:  # слот отдан новому пятну - старая лужа больше не растёт
			if bleeding[key].pool == k:
				bleeding[key].pool = -1
	var z := along.slide(normal)
	if z.length() < 0.001:
		z = normal.cross(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5))
	z = z.normalized()
	var x := normal.cross(z).normalized()
	log[k] = {t = Transform3D(Basis(x * width, normal, z * length), at + normal * randf_range(0.002, 0.006)), normal = normal, smear = smear}
	marks.set_instance_transform(k, log[k].t)
	marks.set_instance_custom_data(k, Color(randf() * 40.0, Time.get_ticks_msec() / 1000.0, 1.0 if smear else 0.0, 0.0))
	marks.visible_instance_count = used
	return k

func spray(at: Vector3, dir: Vector3, count: int, speed := 2.0, spread := 1.0) -> void:
	for i in count:
		if drops.size() >= DROPS:
			drops.pop_front()
		var v := dir * speed * randf_range(0.4, 1.3) + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 2.0 * spread
		drops.append({p = at, last = at, v = v, s = randf_range(0.004, 0.014)})

# рана кровоточит: струя толчками, слабеет со временем
func stream(part: Node3D, local: Vector3, out: Vector3, strength: float, seconds: float) -> void:
	if streams.size() >= 24:
		streams.pop_front()
	streams.append({part = part, local = local, out = out, strength = strength, left = seconds, total = seconds, wait = 0.0})
	soak(part)

# часть тела теперь пачкает пол: лужа под ней и шлейф при перетаскивании
func soak(part: Node3D) -> void:
	if part not in bleeding:
		bleeding[part] = {pos = part.global_position, pool = -1, size = 0.0, soak = 0.0}

func _physics_process(dt: float) -> void:
	frame += 1
	var space := get_world_3d().direct_space_state
	for i in range(drops.size() - 1, -1, -1):
		var d = drops[i]
		d.v.y -= 9.8 * dt
		d.p += d.v * dt
		# стены и пол проверяем по очереди, чтобы не грузить шлем
		if (frame + i) % 3 == 0 or d.p.y < 0.0:
			var q := PhysicsRayQueryParameters3D.create(d.last, d.p + d.v * dt, 1)
			var r := space.intersect_ray(q)
			if r and r.collider is StaticBody3D:
				var size: float = d.s * randf_range(3.0, 8.0)
				mark(r.position, r.normal, size, size * clampf(d.v.slide(r.normal).length(), 1.0, 3.5), d.v)
				drops.remove_at(i)
				continue
			if d.p.y < -1.0:
				drops.remove_at(i)
				continue
			d.last = d.p
	for i in drops.size():
		var d = drops[i]
		var z: Vector3 = d.v.normalized() if d.v.length() > 0.1 else Vector3.DOWN
		var x := z.cross(Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).normalized()
		var long: float = d.s * clampf(d.v.length() * 1.4, 1.0, 5.0)
		flying.set_instance_transform(i, Transform3D(Basis(x * d.s, z.cross(x) * d.s, z * long), d.p))
	flying.visible_instance_count = drops.size()
	for s in streams.duplicate():
		s.left -= dt
		s.wait -= dt
		if s.left <= 0.0 or not is_instance_valid(s.part) or not s.part.visible or s.part.npc.blood <= 0.0:
			streams.erase(s)
			continue
		if s.wait <= 0.0:
			var power: float = s.strength * s.left / s.total
			var pulse := maxf(0.15, pow(sin(s.left * 7.0), 2.0))
			s.wait = 0.05
			s.part.npc.blood -= 0.0015 * power
			spray(s.part.to_global(s.local), (s.part.global_basis * s.out).normalized(), 1 + int(power * pulse * 2.0), power * pulse * 2.2, 0.12)
	for part in bleeding.keys():
		if not is_instance_valid(part):
			bleeding.erase(part)
			continue
		_floor(part, bleeding[part], dt)

func _floor(part: Node3D, b: Dictionary, dt: float) -> void:
	if b.soak < 1.0:
		b.soak = minf(1.0, b.soak + dt / 8.0)
		part.skin.set_shader_parameter("bleed", b.soak)
	if not part.visible or part.npc.blood <= 0.0 or frame % 4 != 0:
		return
	var at: Vector3 = part.global_position
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 0.3, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r or not r.collider is StaticBody3D:
		b.pos = at
		b.pool = -1
		return
	var moved: Vector3 = at - b.pos
	moved.y = 0.0
	var width: float = lerpf(0.06, 0.2, randf()) * clampf(part.npc.blood + 0.3, 0.3, 1.0)
	if moved.length() > 0.05:  # тащат - остаётся шлейф
		if moved.length() < 1.0:
			mark((r.position + Vector3(b.pos.x, r.position.y, b.pos.z)) / 2.0, r.normal, width, moved.length() + width * 0.7, moved, true)
			part.npc.blood -= moved.length() * 0.03
		b.pos = at
		b.pool = -1
		b.size = 0.0
	elif b.size < 0.75:  # лежит - растекается лужа
		if b.pool < 0:
			b.pool = mark(r.position, r.normal, 0.05, 0.05)
		b.size += 0.006 * (1.0 - b.size)
		part.npc.blood -= 0.0012
		var t: Transform3D = log[b.pool].t
		t.basis = Basis(t.basis.x.normalized() * b.size, t.basis.y.normalized(), t.basis.z.normalized() * b.size * 0.85)
		marks.set_instance_transform(b.pool, t)
