extends RigidBody3D
const FX = preload("res://fx.gd")
const Part = preload("res://part.gd")
const Models = preload("res://models.gd")
const Sfx = preload("res://sfx.gd")
var holder: Node3D
var kind := ""
var gun := {}
var power := 20.0
var using := false
var wait := 0.0
var last_velocity := Vector3.ZERO

func build(k: String) -> void:
	kind = k
	var steel := FX.mat(Color(0.55, 0.56, 0.6), 0.3, 0.9)
	var dark := FX.mat(Color(0.06, 0.06, 0.07), 0.45, 0.6)
	var wood := FX.mat(Color(0.28, 0.14, 0.05), 0.7)
	match k:
		"shotgun":
			mass = 3.0
			_box(Vector3(0.05, 0.11, 0.06), Vector3(0, -0.04, 0.05), wood)
			_box(Vector3(0.05, 0.07, 0.65), Vector3(0, 0.02, -0.28), dark)
			gun = {n = 10, spread = 0.07, delay = 0.8, dmg = 28.0}
		"pistol":
			mass = 1.0
			_box(Vector3(0.03, 0.11, 0.045), Vector3(0, -0.04, 0), dark)
			_box(Vector3(0.035, 0.045, 0.2), Vector3(0, 0.03, -0.07), steel)
			gun = {n = 1, spread = 0.01, delay = 0.25, dmg = 40.0}
		"rifle":
			mass = 3.5
			_box(Vector3(0.035, 0.12, 0.05), Vector3(0, -0.05, 0.03), dark)
			_box(Vector3(0.05, 0.09, 0.6), Vector3(0, 0.02, -0.23), dark)
			_box(Vector3(0.03, 0.18, 0.06), Vector3(0, -0.11, -0.18), steel)
			gun = {n = 1, spread = 0.025, delay = 0.1, dmg = 25.0, auto = true}
		"chainsaw":
			mass = 4.0
			_box(Vector3(0.16, 0.18, 0.26), Vector3.ZERO, FX.mat(Color(0.8, 0.25, 0.02)))
			_box(Vector3(0.015, 0.1, 0.55), Vector3(0, 0, -0.4), steel)
		"knife":
			mass = 0.4
			power = 34.0
			_box(Vector3(0.03, 0.03, 0.11), Vector3.ZERO, wood)
			_box(Vector3(0.006, 0.04, 0.2), Vector3(0, 0, -0.155), steel)
		"pan":
			mass = 1.8
			power = 40.0
			_box(Vector3(0.03, 0.02, 0.22), Vector3.ZERO, dark)
			var disc := CylinderMesh.new()
			disc.top_radius = 0.14
			disc.bottom_radius = 0.11
			disc.height = 0.05
			_box(Vector3(0.25, 0.05, 0.25), Vector3(0, 0, -0.23), dark, disc)
		"pencil":
			mass = 0.1
			power = 8.0
			_box(Vector3(0.009, 0.009, 0.16), Vector3.ZERO, FX.mat(Color(0.95, 0.7, 0.05)))
			_box(Vector3(0.007, 0.007, 0.02), Vector3(0, 0, -0.09), dark)
	Models.build(self, k)
	contact_monitor = true
	max_contacts_reported = 6
	continuous_cd = true
	body_entered.connect(hit)

func _box(size: Vector3, pos: Vector3, m: Material, visual: Mesh = null) -> void:
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	shape.position = pos
	add_child(shape)

func hit(body: Node) -> void:
	var speed := last_velocity.length()
	if not holder or not gun.is_empty() or speed < 1.5 or not body is Part:
		return
	var point: Vector3 = body.global_position.lerp(global_position, 0.3)
	if kind == "knife":
		body.shot(kind, point, last_velocity.normalized(), 0.0)
	body.hurt(power * speed / 1.5, point, last_velocity.normalized(), kind == "pan" and speed > 4.0, not kind in ["pan", "pencil"])
	holder.buzz(0.8)

func shoot() -> void:
	wait = gun.delay
	get_parent().alarm(global_position)
	var from := global_position - global_basis.z * 0.1 + global_basis.y * 0.03
	for i in gun.n:
		var dir: Vector3 = (-global_basis.z + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * gun.spread * 0.6).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 30.0)
		q.exclude = [get_rid()]
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if r and r.collider is Part:
			var d: float = from.distance_to(r.position)
			r.collider.shot(kind, r.position, dir, d)
			var torso: bool = kind == "shotgun" and r.collider.part_name in ["chest", "pelvis"]
			r.collider.hurt(gun.dmg if d < 6.0 else gun.dmg * 0.4, r.position, dir, kind == "shotgun" and d < 4.0, not torso)
		elif r and r.collider.has_method("shot"):
			r.collider.shot()
	var flash := OmniLight3D.new()
	flash.light_color = Color(1, 0.7, 0.3)
	flash.light_energy = 3.0
	add_child(flash)
	flash.position = Vector3(0, 0.03, -0.65 if kind != "pistol" else -0.2)
	get_tree().create_timer(0.05).timeout.connect(flash.queue_free)
	if holder:
		holder.buzz(1.0)

var motor: AudioStreamPlayer3D

func use(on: bool) -> void:
	using = on
	if kind == "chainsaw":
		if motor == null:
			motor = AudioStreamPlayer3D.new()
			motor.stream = Sfx.stream("saw")
			add_child(motor)
		motor.playing = on

func _physics_process(dt: float) -> void:
	last_velocity = linear_velocity
	wait -= dt
	if not using:
		return
	if gun.get("auto", false) and wait <= 0.0:
		shoot()
	if kind == "chainsaw" and holder:
		holder.buzz(0.4)
		for body in get_colliding_bodies():
			if body is Part:
				body.hurt(90.0 * dt, body.global_position.lerp(global_position, 0.3), -global_basis.z)
