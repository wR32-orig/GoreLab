extends "res://weapon.gd"
const Mag = preload("res://mag.gd")
const TUBE := 6
var chambered := true
var mag: Node3D = null      # вставленный магазин (пистолет, автомат)
var rounds := 0             # патроны в трубке дробовика
var slide: MeshInstance3D
var pulled := 0.0
var racked := false
var kick := 0.0
var support: Node3D = null  # вторая рука на цевье

func setup(k: String) -> void:
	build(k)
	slide = MeshInstance3D.new()
	add_child(slide)
	slide.position = slide_rest()
	if k == "pistol":
		Models.prism(slide, [[0.1, 0.022], [-0.092, 0.022], [-0.092, -0.01], [-0.075, -0.018], [0.1, -0.018]], 0.032, Models.black)
		Models.block(slide, Vector3(0.006, 0.01, 0.008), Vector3(0, 0.026, -0.082), Models.black)
		Models.block(slide, Vector3(0.02, 0.01, 0.01), Vector3(0, 0.026, 0.09), Models.black)
		for i in 5:
			Models.block(slide, Vector3(0.034, 0.03, 0.003), Vector3(0, 0.003, 0.055 + i * 0.008), Models.poly)
	elif k == "rifle":
		Models.block(slide, Vector3(0.05, 0.012, 0.05), Vector3.ZERO, Models.steel)
	else:
		Models.rod(slide, 0.027, 0.15, Vector3.ZERO, Models.wood)
		for i in 7:
			Models.rod(slide, 0.029, 0.006, Vector3(0, 0, -0.06 + i * 0.02), Models.wood)
	if k == "shotgun":
		rounds = TUBE
	else:
		insert(_new_mag(), true)

func slide_rest() -> Vector3:
	return {pistol = Vector3(0, 0.04, -0.07), rifle = Vector3(0, 0.048, 0.07), shotgun = Vector3(0, -0.004, -0.38)}[kind]

func well() -> Vector3:
	return {pistol = Vector3(0, -0.05, 0), rifle = Vector3(0, -0.1, -0.18), shotgun = Vector3(0, -0.04, -0.1)}[kind]

func _new_mag() -> Node3D:
	var m = Mag.new()
	m.build(kind)
	get_parent().add_child(m)
	return m

func can_take(m) -> bool:
	if m.kind != kind:
		return false
	return rounds < TUBE if kind == "shotgun" else mag == null

func insert(m, instant := false) -> void:
	if m.holder:
		m.holder.release()
	if kind == "shotgun":
		rounds += 1
		m.queue_free()
		Sfx.play(get_parent(), "click", to_global(well()))
		return
	mag = m
	m.freeze = true
	m.remove_from_group("grab")
	m.collision_layer = 0
	m.collision_mask = 0
	m.reparent(self)
	m.basis = Basis()
	m.position = well() + Vector3(0, -0.09, 0)
	if instant:
		m.position = well()
		return
	m.create_tween().tween_property(m, "position", well(), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	Sfx.play(get_parent(), "click", to_global(well()))

# вынуть магазин: в руку или на пол
func eject() -> Node3D:
	if mag == null:
		return null
	var m := mag
	mag = null
	m.reparent(get_parent())
	m.collision_layer = 1
	m.collision_mask = 1
	m.freeze = false
	m.add_to_group("grab")
	m.linear_velocity = -global_basis.y * 0.8
	Sfx.play(get_parent(), "click", to_global(well()))
	return m

func pull(distance: float) -> void:
	pulled = clampf(distance, 0.0, 0.08)
	if pulled > 0.06 and not racked:
		racked = true
		chambered = false
		Sfx.play(get_parent(), "rack", slide.global_position)
	elif pulled < 0.02 and racked:
		let_go()

func let_go() -> void:
	pulled = 0.0
	if not racked:
		return
	racked = false
	if kind == "shotgun":
		if rounds > 0:
			rounds -= 1
			chambered = true
	elif mag and mag.ammo > 0:
		mag.ammo -= 1
		chambered = true
	Sfx.play(get_parent(), "rack", slide.global_position)

func use(on: bool) -> void:
	using = on
	if on and wait <= 0.0:
		shoot()

func shoot() -> void:
	if not chambered:
		wait = 0.25
		Sfx.play(get_parent(), "click", global_position)
		return
	super.shoot()
	kick = 1.0
	Sfx.play(get_parent(), "shot", global_position)
	if kind == "shotgun":
		chambered = false
	elif mag and mag.ammo > 0:
		mag.ammo -= 1
	else:
		chambered = false

func _process(dt: float) -> void:
	kick = move_toward(kick, 0.0, dt * 8.0)
	var back := pulled
	if not racked and kind == "pistol":
		back = maxf(back, kick * 0.04 if chambered else 0.04)
	slide.position = slide.position.lerp(slide_rest() + Vector3(0, 0, back), minf(1.0, dt * 40.0))
	if not holder:
		return
	freeze = true
	var aim: Basis = holder.global_basis.orthonormalized()
	if support and kind != "pistol":
		var dir: Vector3 = support.global_position - holder.global_position
		if dir.length() > 0.15:
			aim = Basis.looking_at(dir.normalized(), aim.y)
	var k := kick * (0.5 if support else 1.0)
	global_transform = Transform3D(aim * Basis(Vector3.RIGHT, k * 0.18), holder.global_position + aim.z * k * 0.05)
