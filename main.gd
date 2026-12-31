extends Node3D
const FX = preload("res://fx.gd")
const Npc = preload("res://npc.gd")
const Weapon = preload("res://weapon.gd")
const Hand = preload("res://hand.gd")
const Player = preload("res://player.gd")
var player
const Gun = preload("res://gun.gd")
var origin := XROrigin3D.new()
var camera := XRCamera3D.new()
var hands: Array = []
var npcs: Array = []
var respawn := 0.0

func _ready() -> void:
	var xr := XRServer.find_interface("OpenXR")
	print("GoreLab start, OpenXR ready: ", xr != null and xr.is_initialized())
	if xr and xr.is_initialized():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		if xr.get_display_refresh_rate() > 0.0:
			Engine.physics_ticks_per_second = int(xr.get_display_refresh_rate())
	add_child(origin)
	origin.add_child(camera)
	camera.position.y = 1.6
	for side in ["left_hand", "right_hand"]:
		var h = Hand.new()
		h.tracker = side
		h.pose = "aim"
		origin.add_child(h)
		hands.append(h)
	hands[0].other = hands[1]
	hands[1].other = hands[0]
	player = Player.new()
	origin.add_child(player)
	player.setup(camera, hands)
	for h in hands:
		h.switch_camera.connect(player.next_mode)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.02, 0.025)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.42, 0.42, 0.46)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(-0.7, 0.5, 0)
	fill.light_energy = 0.45
	add_child(fill)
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
		var is_gun: bool = names[i] in ["shotgun", "pistol", "rifle"]
		var w = Gun.new() if is_gun else Weapon.new()
		w.position = Vector3(-1.05 + i * 0.35, 1.05, -0.8)
		w.add_to_group("grab")
		add_child(w)
		if is_gun:
			w.setup(names[i])
		else:
			w.build(names[i])
	spawn()
	if "--shots" in OS.get_cmdline_user_args():
		shots()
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
	var pistol = get_children().filter(func(c): return c is Gun and c.kind == "pistol")[0]
	pistol.freeze = true
	pistol.global_position = Vector3(3, 1.5, 3)
	var mag = pistol.eject()
	check("magazine ejects", pistol.mag == null and mag != null)
	pistol.shoot()
	pistol.wait = 0.0
	pistol.shoot()
	check("empty pistol stops firing", not pistol.chambered)
	mag.ammo = 15
	pistol.insert(mag)
	await wait(0.3)
	check("magazine inserts", pistol.mag == mag and mag.position.distance_to(pistol.well()) < 0.01)
	pistol.pull(0.07)
	pistol.let_go()
	check("slide chambers round", pistol.chambered and mag.ammo == 14)
	gun.chambered = false
	gun.pull(0.07)
	gun.let_go()
	check("shotgun pump chambers", gun.chambered and gun.rounds == 5)
	get_tree().quit(1 if has_meta("failed") else 0)

func snap(name: String, pos: Vector3, at: Vector3) -> void:
	camera.look_at_from_position(pos, at)
	await get_tree().create_timer(0.4).timeout
	get_viewport().get_texture().get_image().save_png("/home/claude/%s.png" % name)

func shots() -> void:
	hands[0].position = Vector3(-0.25, 1.2, -0.4)
	hands[1].position = Vector3(0.25, 1.2, -0.4)
	await snap("s_npc", Vector3(0.3, 1.55, -0.5), Vector3(0, 1.25, -2.3))
	await snap("s_weapons", Vector3(0, 1.75, -0.25), Vector3(0, 0.95, -0.85))
	camera.look_at_from_position(Vector3(0, 1.65, 0.1), Vector3(0, 1.2, -2.0))
	player.next_mode()
	player.next_mode()
	await get_tree().create_timer(1.0).timeout
	player.view.get_texture().get_image().save_png("/home/claude/s_feed.png")
	await snap("s_bodycam", Vector3(0, 1.65, 0.1), Vector3(0, 1.2, -2.0))
	get_tree().quit()
