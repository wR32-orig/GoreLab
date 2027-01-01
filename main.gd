extends Node3D
const FX = preload("res://fx.gd")
const Npc = preload("res://npc.gd")
const Weapon = preload("res://weapon.gd")
const Hand = preload("res://hand.gd")
const Player = preload("res://player.gd")
var player
const Maps = preload("res://maps.gd")
const Menu = preload("res://menu.gd")
const Mag = preload("res://mag.gd")
const Part = preload("res://part.gd")
const Damage = preload("res://damage.gd")
const Blood = preload("res://blood.gd")
const Bits = preload("res://bits.gd")
const Body = preload("res://body.gd")
const Gun = preload("res://gun.gd")
var origin := XROrigin3D.new()
var camera := XRCamera3D.new()
var hands: Array = []
var npcs: Array = []
var environment := Environment.new()
var sun := DirectionalLight3D.new()
var menu = Menu.new()
var red := ColorRect.new()
var level: Node3D
var bound := 4.5
var weapons: Array = []
var show_hitboxes := false
var bits = Bits.new()
var gore = Blood.new()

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
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.45, 0.5)
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	add_child(env)
	add_child(sun)
	sun.rotation = Vector3(-0.9, 0.6, 0)
	add_child(menu)
	menu.chosen.connect(on_menu)
	for h in hands:
		h.toggle_menu.connect(func(): menu.toggle(camera))
		h.menu = menu
	red.color = Color(0.6, 0, 0, 0.0)
	add_child(bits)
	add_child(gore)
	Damage.prepare(self)
	load_map("bunker")
	if "--shots" in OS.get_cmdline_user_args():
		shots()
	if "--selftest" in OS.get_cmdline_user_args():
		selftest()

func load_map(name: String) -> void:
	for h in hands:
		h.release()
	if level:
		level.queue_free()
	level = Node3D.new()
	bits.clear()
	gore.clear()
	add_child(level)
	var info := Maps.build(level, name)
	bound = info.bound
	environment.background_color = info.sky
	sun.light_energy = info.sun
	Maps.box(level, Vector3(2.6, 0.9, 0.5), Vector3(0, 0.45, -0.8), Maps.surface(Color(0.25, 0.15, 0.07), 2.0))
	origin.position = Vector3.ZERO
	spawn_weapons()
	spawn()

func spawn_weapons() -> void:
	for w in weapons:
		if is_instance_valid(w):
			if w.holder:
				w.holder.release()
			if w is Gun and w.mag:
				w.mag = null
			w.queue_free()
	weapons.clear()
	for m in get_children():
		if m is Mag:
			m.queue_free()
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
		weapons.append(w)

func add_npc(at: Vector3, kind := "") -> void:
	var n = Npc.new()
	add_child(n)
	if kind != "":
		n.brain.kind = kind
	n.brain.bound = bound
	n.build(at)
	n.punched.connect(on_punched)
	for p in n.parts.values():
		p.add_to_group("grab")
	npcs.append(n)

func clear_npcs() -> void:
	bits.clear()
	gore.clear()
	for h in hands:
		if is_instance_valid(h.held) and h.held is Part:
			h.release()
	for n in npcs:
		n.queue_free()
	npcs.clear()

func spawn() -> void:
	clear_npcs()
	for i in 3:
		add_npc(Vector3((i - 1) * 1.4, 0, -2.6))

func on_menu(action: String, value: String) -> void:
	match action:
		"spawn":
			if npcs.size() >= 8:
				npcs.pop_front().queue_free()
			var f := -camera.global_basis.z
			var at := camera.global_position + Vector3(f.x, 0, f.z).normalized() * 2.5
			add_npc(Vector3(clampf(at.x, -bound, bound), 0, clampf(at.z, -bound, bound)), value)
		"hitbox":
			show_hitboxes = not show_hitboxes
			for m in get_tree().get_nodes_in_group("hitbox"):
				m.visible = show_hitboxes
		"clear":
			clear_npcs()
		"weapons":
			spawn_weapons()
		"map":
			load_map.call_deferred(value)
		"camera":
			while player.mode != int(value):
				player.next_mode()

func alarm(at: Vector3) -> void:
	for n in npcs:
		n.brain.alarm(at)

func player_armed() -> bool:
	return hands.any(func(h): return is_instance_valid(h.held) and h.held is Weapon)

func on_punched() -> void:
	for h in hands:
		h.buzz(1.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(4, 4)
	var m := FX.mat(Color(0.5, 0, 0, 0.35))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	var flash := FX.mesh(camera, quad, m, Vector3(0, 0, -0.5))
	get_tree().create_timer(0.15).timeout.connect(flash.queue_free)

func _physics_process(dt: float) -> void:
	var stick: Vector2 = hands[0].get_vector2("primary")
	if stick.length() > 0.2:
		var move := camera.global_basis * Vector3(stick.x, 0, -stick.y)
		move.y = 0.0
		origin.position += move * dt * 2.0
		origin.position.x = clampf(origin.position.x, -bound, bound)
		origin.position.z = clampf(origin.position.z, -bound, bound)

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
	for n in npcs:
		n.ai = false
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
	for n in npcs:
		n.ai = false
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
	spawn()
	camera.position = Vector3(0, 1.6, 0.5)
	var who = npcs[0]
	who.brain.kind = "coward"
	var before: Vector3 = who.brain.pos
	who.brain.alarm(Vector3(0, 0, 0))
	await wait(1.0)
	check("scared npc runs away", who.brain.pos.distance_to(Vector3.ZERO) > before.distance_to(Vector3.ZERO) + 0.5)
	var mad = npcs[1]
	mad.brain.kind = "angry"
	before = mad.brain.pos
	mad.brain.alarm(Vector3.ZERO)
	await wait(1.0)
	check("angry npc approaches", mad.brain.pos.z > before.z + 0.5)
	on_menu("spawn", "curious")
	check("menu spawns npc", npcs.size() == 4 and npcs[3].brain.kind == "curious")
	for m in ["city", "sandbox", "bunker"]:
		load_map(m)
		await wait(1.0)
		check("map " + m, npcs.size() == 3 and npcs.all(func(n): return not n.dead))
	await pull(npcs[0], 0.5, 2.5)
	check("walking npc can still be torn", npcs[0].parts.chest.joint == null)
	var f = player.fingers[1]
	hands[1].release()
	await wait(0.6)
	var open_curl: float = f.curl[1]
	var gun2 = weapons.filter(func(w): return w.kind == "pistol")[0]
	hands[1].global_position = gun2.global_position
	hands[1].grab(gun2)
	await wait(0.6)
	check("fingers wrap the pistol", f.get_blend_shape_count() == 5 and f.curl[3] > 0.8 and f.curl[1] < 0.4 and open_curl < 0.2)
	spawn()
	for n in npcs:
		n.ai = false
	await wait(0.3)
	var victim = npcs[0]
	victim.parts.handr.hurt(40.0, victim.parts.handr.global_position, Vector3.FORWARD)
	check("arm hit wounds, does not kill", not victim.dead and victim.hp < 100.0)
	victim.parts.shinl.hurt(20.0, victim.parts.shinl.global_position, Vector3.FORWARD)
	check("leg hit slows", victim.limp < 1.0 and not victim.dead)
	victim.parts.head.hurt(40.0, victim.parts.head.global_position, Vector3.FORWARD)
	check("head hit kills", victim.dead)
	var target3 = npcs[1].parts.chest
	var from: Vector3 = target3.global_position + Vector3(0, 0, 2)
	var space := get_world_3d().direct_space_state
	var on: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, target3.global_position))
	var off := Vector3(0.45, 0, 0)
	var miss: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from + off, target3.global_position + off))
	check("hitbox follows body shape", on.get("collider") == target3 and miss.get("collider") != target3)
	var t := XRHandTracker.new()
	t.name = &"/user/hand_tracker/right"
	XRServer.add_tracker(t)
	load_map("bunker")
	clear_npcs()
	await wait(0.3)
	var knife2 = weapons.filter(func(w): return w.kind == "knife")[0]
	fake_hand(t, knife2.global_position, 0.0)
	await wait(0.3)
	check("open hand does not grab", hands[1].tracked != null and hands[1].held == null)
	fake_hand(t, knife2.global_position, 1.2)
	await wait(0.5)
	check("fist grabs with hand tracking", hands[1].held == knife2)
	fake_hand(t, knife2.global_position, 0.0)
	await wait(0.3)
	check("opening hand releases", hands[1].held == null)
	load_map("bunker")
	await wait(0.3)
	for n in npcs:
		n.ai = false
	var chest = npcs[0].parts.chest
	var aim: Vector3 = chest.global_position + Vector3(0.05, 0, 0)
	chest.shot("pistol", aim, Vector3.FORWARD, 2.0)
	check("pistol leaves blind hole", chest.wounds.size() == 1 and chest.wounds[0].bullet and chest.channels.mesh.get_surface_count() == 2)
	var thigh = npcs[0].parts.thighl
	thigh.shot("rifle", thigh.global_position, Vector3.FORWARD, 2.0)
	check("rifle leaves through hole", thigh.wounds.size() == 1 and thigh.wounds[0].r > 0.012 and not thigh.wounds[0].bullet)
	var w: Dictionary = chest.wounds[0]
	var mouth: Vector3 = chest.to_global(w.a + (w.b - w.a).normalized() * 0.045)
	check("finger fits in wound", not Damage.probe(chest, mouth).is_empty() and Damage.probe(chest, mouth + Vector3(0.1, 0, 0)).is_empty())
	var gun3 = weapons.filter(func(x): return x.kind == "shotgun")[0]
	var body2 = npcs[1].parts.chest
	gun3.freeze = true
	gun3.global_position = body2.global_position + Vector3(0, -0.03, 1.2)
	gun3.global_basis = Basis()
	await wait(0.1)
	gun3.shoot()
	await wait(0.2)
	check("shotgun blows a crater, torso stays", body2.wounds.any(func(x): return x.r > 0.1) and body2.joint != null and npcs[1].dead)
	for i in 12:
		chest.shot("pistol", aim, Vector3.FORWARD, 2.0)
	check("wound count is limited", chest.wounds.size() == 8)
	load_map("bunker")
	await wait(0.3)
	for n in npcs:
		n.ai = false
	var seen: Array = []
	var pieces := 0
	for k in 3:
		var c = npcs[k].parts.chest
		var p = npcs[k].parts.pelvis
		npcs[k].last_pull = Vector3.UP
		c.sever(Vector3.ZERO)
		var donor = c if c.cuts.size() > 0 else p
		var other = p if donor == c else c
		seen.append([donor.cuts[0].offset, donor.cuts[0].n, donor.cuts[0].seed])
		pieces += other.get_children().filter(func(x): return x is MeshInstance3D and x.mesh == Body.skin_mesh(donor.part_name)).size()
	check("every tear is different", seen[0] != seen[1] and seen[1] != seen[2] and seen[0] != seen[2])
	check("torn piece moves to the other side", pieces == 3)
	check("tear throws bits and sinews", bits.items.size() >= 75 and bits.strands.size() >= 8)
	for i in 30:
		bits.burst(Vector3(0, 1, 0), Vector3.ZERO, 40)
	await wait(1.5)
	check("bits are limited and fall", bits.items.size() == 320 and bits.items.all(func(x): return x.pos.y < 0.05))
	load_map("bunker")
	await wait(0.3)
	for n in npcs:
		n.ai = false
	gore.spray(Vector3(0, 1.5, -4.6), Vector3.FORWARD, 30, 3.0, 0.2)
	await wait(1.0)
	var on_wall := 0
	for i in gore.used:
		if absf(gore.log[i].normal.z) > 0.9:
			on_wall += 1
	check("drops stain the wall", on_wall > 5)
	npcs[0].parts.handr.sever(Vector3.ZERO)
	check("stump pumps blood", gore.streams.size() == 2)
	await wait(0.5)
	var limb = npcs[0].parts.handr
	limb.freeze = true
	limb.set_physics_process(false)
	limb.global_position = Vector3(2.0, 0.1, 2.0)
	await wait(0.5)
	var marks_before: int = gore.used
	for i in 12:
		limb.global_position += Vector3(0.09, 0, 0)
		await wait(0.1)
	var smears := 0
	for i in gore.used:
		if gore.log[i].smear:
			smears += 1
	check("dragging leaves a trail", gore.used > marks_before and smears >= 8)
	var pool: float = gore.bleeding[limb].size
	await wait(1.5)
	check("pool grows under a resting limb", gore.bleeding[limb].size > pool + 0.05)
	npcs[0].blood = 0.0
	await wait(0.3)
	var empty: int = gore.used
	limb.global_position += Vector3(0.5, 0, 0)
	await wait(0.3)
	check("blood runs out", gore.used <= empty + 3 and gore.streams.is_empty())
	for i in 40:
		gore.spray(Vector3(0, 1, 0), Vector3.ZERO, 40)
	await wait(1.5)
	check("blood is limited", gore.used <= 520 and gore.drops.size() <= 220)
	if "--keep" not in OS.get_cmdline_user_args():
		clear_npcs()
	get_tree().quit(1 if has_meta("failed") else 0)

func snap(name: String, pos: Vector3, at: Vector3) -> void:
	camera.look_at_from_position(pos, at)
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("/home/claude/%s.png" % name)

func shots() -> void:
	hands[0].position = Vector3(-0.3, 1.1, -0.2)
	hands[1].position = Vector3(0.3, 1.1, -0.2)
	for m in ["bunker", "city", "sandbox"]:
		load_map(m)
		await get_tree().create_timer(2.0).timeout
		await snap("s_" + m, Vector3(0.3, 1.9, 1.2), Vector3(0, 1.0, -3.0))
	load_map("bunker")
	clear_npcs()
	var pistol = weapons.filter(func(w): return w.kind == "pistol")[0]
	var knife = weapons.filter(func(w): return w.kind == "knife")[0]
	hands[0].global_position = Vector3(-0.12, 1.45, -0.25)
	hands[1].global_position = Vector3(0.12, 1.45, -0.25)
	await snap("s_open", Vector3(0, 1.62, 0.12), Vector3(0, 1.42, -0.3))
	hands[1].grab(pistol)
	hands[0].grab(knife)
	await get_tree().create_timer(1.0).timeout
	await snap("s_front", Vector3(0, 1.62, 0.12), Vector3(0, 1.42, -0.3))
	await snap("s_side", Vector3(0.5, 1.5, -0.25), Vector3(0.12, 1.42, -0.28))
	await snap("s_left", Vector3(-0.5, 1.5, -0.25), Vector3(-0.12, 1.42, -0.28))
	spawn()
	for n in npcs:
		n.ai = false
	on_menu("hitbox", "")
	await snap("s_hit", Vector3(0, 1.4, -0.6), Vector3(0, 1.1, -2.6))
	menu.toggle(camera)
	await snap("s_menu", menu.global_position + menu.global_basis.z * 0.75, menu.global_position)
	get_tree().quit()

# правая рука из суставов: ладонь вниз, пальцы вперёд, bend - сгиб каждого сустава
func fake_hand(t: XRHandTracker, palm: Vector3, bend: float) -> void:
	var at: Vector3 = origin.to_local(palm + Vector3(-0.028, 0, -0.015))
	var put := func(j: int, p: Vector3): t.set_hand_joint_transform(j, Transform3D(Basis(), at + p))
	put.call(XRHandTracker.HAND_JOINT_WRIST, Vector3(0, 0, 0.045))
	var chains := [[XRHandTracker.HAND_JOINT_INDEX_FINGER_METACARPAL, -0.025], [XRHandTracker.HAND_JOINT_MIDDLE_FINGER_METACARPAL, 0.0], [XRHandTracker.HAND_JOINT_RING_FINGER_METACARPAL, 0.018], [XRHandTracker.HAND_JOINT_PINKY_FINGER_METACARPAL, 0.034]]
	for c in chains:
		var p := Vector3(c[1] * 0.5, 0, 0.02)
		var dir := Vector3(0, 0, -1)
		for i in 5:
			put.call(c[0] + i, p)
			if i == 0:
				p = Vector3(c[1], 0, -0.045)
			else:
				if i > 0:
					dir = dir.rotated(Vector3.RIGHT, -bend)
				p += dir * 0.028
	for i in 4:
		put.call([XRHandTracker.HAND_JOINT_THUMB_METACARPAL, XRHandTracker.HAND_JOINT_THUMB_PHALANX_PROXIMAL, XRHandTracker.HAND_JOINT_THUMB_PHALANX_DISTAL, XRHandTracker.HAND_JOINT_THUMB_TIP][i], Vector3(-0.04 - i * 0.02, 0, 0.02 - i * 0.02))
	t.has_tracking_data = true
	t.hand_tracking_source = XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED
