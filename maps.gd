extends RefCounted
# карты: всё строится кодом
const FX = preload("res://fx.gd")
const Barrel = preload("res://barrel.gd")
const NAMES = {bunker = "Бункер", city = "Город", sandbox = "Песочница"}

static func surface(c: Color, scale := 0.6, rough := 0.9) -> StandardMaterial3D:
	var m := FX.mat(c, rough)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.65, 0.65, 0.65))
	ramp.set_color(1, Color(1.15, 1.15, 1.15))
	tex.color_ramp = ramp
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m

static func box(level: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	FX.mesh(body, FX.box(size), m)
	body.position = pos
	body.rotation = rot
	level.add_child(body)
	return body

# возвращает {bound, sky, sun}
static func build(level: Node3D, name: String) -> Dictionary:
	match name:
		"city":
			box(level, Vector3(30, 0.2, 30), Vector3(0, -0.1, 0), surface(Color(0.3, 0.3, 0.31)))
			box(level, Vector3(5, 0.02, 30), Vector3(0, 0.005, 0), surface(Color(0.11, 0.11, 0.12), 1.5))
			for i in 12:
				FX.mesh(level, FX.box(Vector3(0.15, 0.01, 1.2)), FX.mat(Color(0.9, 0.85, 0.5)), Vector3(0, 0.022, -13.5 + i * 2.5))
			var glass := FX.mat(Color(0.12, 0.2, 0.3), 0.08, 0.7)
			for side in [-1.0, 1.0]:
				for i in 5:
					var h := 5.0 + fmod(i * 2.7 + side, 4.0)
					var z := -10.0 + i * 5.0
					box(level, Vector3(4, h, 4.6), Vector3(side * 8.5, h / 2.0, z), surface(Color.from_hsv(0.05 + i * 0.13, 0.25, 0.5), 0.8))
					for floor_i in int(h / 1.4):
						for w in 3:
							FX.mesh(level, FX.box(Vector3(0.05, 0.8, 0.8)), glass, Vector3(side * 6.48, 1.3 + floor_i * 1.3, z - 1.3 + w * 1.3))
				for z in [-6.0, 4.0]:
					box(level, Vector3(0.12, 3.2, 0.12), Vector3(side * 3.0, 1.6, z), FX.mat(Color(0.08, 0.08, 0.08), 0.4, 0.8))
					FX.mesh(level, FX.ball(0.15), FX.mat(Color(1.0, 0.9, 0.6)), Vector3(side * 3.0, 3.3, z))
				var paint := FX.mat(Color(0.5, 0.05, 0.05) if side > 0 else Color(0.05, 0.15, 0.4), 0.2, 0.6)
				var cz: float = side * 3.5 - 2.0
				box(level, Vector3(1.7, 0.6, 3.8), Vector3(side * 1.9, 0.55, cz), paint)
				box(level, Vector3(1.55, 0.55, 1.9), Vector3(side * 1.9, 1.1, cz + 0.2), glass)
				for wx in [-0.85, 0.85]:
					for wz in [-1.25, 1.25]:
						var wheel := CylinderMesh.new()
						wheel.top_radius = 0.33
						wheel.bottom_radius = 0.33
						wheel.height = 0.22
						FX.mesh(level, wheel, FX.mat(Color(0.02, 0.02, 0.02)), Vector3(side * 1.9 + wx, 0.33, cz + wz)).rotation.z = PI / 2.0
			for z in [-15.0, 15.0]:
				box(level, Vector3(30, 4, 0.3), Vector3(0, 2, z), surface(Color(0.35, 0.18, 0.12)))
			return {bound = 6.0, sky = Color(0.45, 0.62, 0.85), sun = 1.1}
		"sandbox":
			box(level, Vector3(30, 0.2, 30), Vector3(0, -0.1, 0), surface(Color(0.25, 0.45, 0.2), 0.3))
			var white := surface(Color(0.75, 0.75, 0.72))
			for s in [-12.0, 12.0]:
				box(level, Vector3(24, 3, 0.4), Vector3(0, 1.5, s), white)
				box(level, Vector3(0.4, 3, 24), Vector3(s, 1.5, 0), white)
			box(level, Vector3(5, 0.3, 5), Vector3(-8, 2.5, -8), white)
			for p in [Vector2(-10, -10), Vector2(-6, -10), Vector2(-10, -6), Vector2(-6, -6)]:
				box(level, Vector3(0.3, 2.5, 0.3), Vector3(p.x, 1.25, p.y), white)
			box(level, Vector3(2, 0.2, 6), Vector3(-4.2, 1.2, -8), surface(Color(0.8, 0.45, 0.1)), Vector3(0, -PI / 2.0, 0.42))
			for i in 7:
				var b = Barrel.new()
				b.build()
				b.position = Vector3(5.0 + (i % 3) * 0.8, 0.45, -6.0 + i * 0.7)
				level.add_child(b)
			for i in 6:
				box(level, Vector3.ONE * 0.8, Vector3(-6.0 + (i % 3) * 0.85, 0.4 + (i / 3) * 0.8, 4.0), surface(Color(0.45, 0.28, 0.12), 2.0))
			return {bound = 10.0, sky = Color(0.55, 0.75, 0.95), sun = 1.2}
		_:
			var concrete := surface(Color(0.32, 0.31, 0.3))
			box(level, Vector3(10, 0.2, 10), Vector3(0, -0.1, 0), concrete)
			for s in [-5.0, 5.0]:
				box(level, Vector3(10, 3.5, 0.2), Vector3(0, 1.75, s), concrete)
				box(level, Vector3(0.2, 3.5, 10), Vector3(s, 1.75, 0), concrete)
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(0, 3, -1)
			lamp.omni_range = 9.0
			lamp.light_energy = 1.6
			lamp.shadow_enabled = true
			level.add_child(lamp)
			var barrel = Barrel.new()
			barrel.build()
			barrel.position = Vector3(3.8, 0.45, -3.8)
			level.add_child(barrel)
			return {bound = 4.5, sky = Color(0.02, 0.02, 0.025), sun = 0.4}
