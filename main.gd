extends Node3D
const FX = preload("res://fx.gd")
const Npc = preload("res://npc.gd")
const Weapon = preload("res://weapon.gd")
const Hand = preload("res://hand.gd")
var origin := XROrigin3D.new()
var camera := XRCamera3D.new()
var hands: Array = []
var npcs: Array = []
var respawn := 0.0

func _ready() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
	add_child(origin)
	origin.add_child(camera)
	camera.position.y = 1.6
	for side in ["left_hand", "right_hand"]:
		var h = Hand.new()
		h.tracker = side
		h.pose = "grip"
		origin.add_child(h)
		hands.append(h)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.02, 0.025)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.3, 0.3, 0.35)
	add_child(env)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3, -1)
	lamp.omni_range = 9.0
	lamp.light_energy = 1.8
	lamp.shadow_enabled = true
	add_child(lamp)
	var concrete := FX.mat(Color(0.25, 0.24, 0.23), 0.95)
	_static(Vector3(10, 0.2, 10), Vector3(0, -0.1, 0), concrete)
	for s in [-5.0, 5.0]:
		_static(Vector3(10, 3.5, 0.2), Vector3(0, 1.75, s), concrete)
		_static(Vector3(0.2, 3.5, 10), Vector3(s, 1.75, 0), concrete)
	_static(Vector3(2.4, 0.9, 0.5), Vector3(0, 0.45, -0.8), FX.mat(Color(0.2, 0.12, 0.06)))
	var names := ["shotgun", "pistol", "rifle", "chainsaw", "knife", "pan", "pencil"]
	for i in names.size():
		var w = Weapon.new()
		w.build(names[i])
		w.position = Vector3(-1.05 + i * 0.35, 1.05, -0.8)
		w.add_to_group("grab")
		add_child(w)
	spawn()
	if "--selftest" in OS.get_cmdline_user_args():
		selftest()

func _static(size: Vector3, pos: Vector3, m: Material) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	FX.mesh(body, FX.box(size), m)
	body.position = pos
	add_child(body)

func spawn() -> void:
	for n in npcs:
		n.queue_free()
	npcs.clear()
	for h in hands:
		h.release()
	for i in 3:
		var n = Npc.new()
		add_child(n)
		n.build(Vector3((i - 1) * 1.4, 0, -2.3))
		for p in n.parts.values():
			p.add_to_group("grab")
		npcs.append(n)

func _physics_process(dt: float) -> void:
	var stick: Vector2 = hands[0].get_vector2("primary")
	if stick.length() > 0.2:
		var move := camera.global_basis * Vector3(stick.x, 0, -stick.y)
		move.y = 0.0
		origin.position += move * dt * 1.5
		origin.position.x = clampf(origin.position.x, -4.0, 4.0)
		origin.position.z = clampf(origin.position.z, -4.0, 4.0)
	# все мертвы - новая волна через 15 секунд
	respawn = respawn + dt if npcs.all(func(n): return n.dead) else 0.0
	if respawn > 15.0:
		spawn()

func check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		set_meta("failed", true)

func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await get_tree().physics_frame

func pull(n, gap: float, seconds: float) -> void:
	var a = hands[0]
	var b = hands[1]
	a.global_position = n.parts.pelvis.global_position
	b.global_position = n.parts.chest.global_position
	a.grab(n.parts.pelvis)
	b.grab(n.parts.chest)
	a.position.y -= gap / 2.0
	b.position.y += gap / 2.0
	await wait(seconds)

func selftest() -> void:
	await wait(0.5)
	check("npc alive and intact", not npcs[0].dead and npcs[0].parts.chest.joint != null)
	await pull(npcs[0], 0.15, 3.0)
	check("weak pull does not tear", npcs[0].parts.chest.joint != null)
	hands[0].release()
	hands[1].release()
	await pull(npcs[1], 0.5, 0.5)
	check("strong pull needs time", npcs[1].parts.chest.joint != null)
	await wait(1.5)
	check("held strong pull tears in half", npcs[1].parts.chest.joint == null)
	hands[0].release()
	hands[1].release()
	var head = npcs[2].parts.head
	for i in 4:
		head.hurt(28.0, head.global_position, Vector3.FORWARD, true)
	check("shotgun pellets burst head", not head.visible)
	spawn()
	await wait(0.5)
	var gun = get_children().filter(func(c): return c is Weapon and c.kind == "shotgun")[0]
	var target = npcs[1].parts.head
	gun.freeze = true
	gun.global_position = target.global_position + Vector3(0, -0.03, 1.0)
	gun.global_basis = Basis()
	await wait(0.1)
	gun.shoot()
	await wait(0.2)
	check("real shotgun shot kills", npcs[1].dead)
	get_tree().quit(1 if has_meta("failed") else 0)
