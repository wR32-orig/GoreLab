extends MeshInstance3D
# рука с пальцами: позы через blend shapes, плавные переходы
const FX = preload("res://fx.gd")
const Damage = preload("res://damage.gd")
const Sfx = preload("res://sfx.gd")
const Body = preload("res://body.gd")
var hand: XRController3D
var mount: Node3D
var curl := [0.1, 0.15, 0.15, 0.15, 0.15]
var rest_offset := Vector3.ZERO
var palm_local := Vector3.ZERO
var side := -1.0
var tip := Vector3.ZERO
var inside: Node3D
var dirt := 0.0
var glove: StandardMaterial3D

func setup(n: String, controller: XRController3D) -> void:
	hand = controller
	side = -1.0 if n == "handl" else 1.0
	var d: Dictionary = Body.get_data()[n]
	mesh = Body.hand_mesh(n)
	glove = FX.mat(Color(0.055, 0.06, 0.055), 0.7)
	material_override = glove
	mount = Node3D.new()
	hand.add_child(mount)
	mount.add_child(self)
	# пальцы смотрят вперёд, ладонь внутрь
	var dir := (Body.vec(d.b) - Body.vec(d.a)).normalized()
	var q := Basis(Quaternion(dir, Vector3.FORWARD))
	var normal: Vector3 = q * Body.vec(d.palm_n)
	var roll := atan2(0.0, -side) - atan2(normal.y, normal.x)
	mount.basis = Basis(Vector3.BACK, roll) * q
	palm_local = Body.vec(d.palm) - Body.vec(d.c)
	tip = Body.vec(d.tip) - Body.vec(d.c)

# куда поставить ладонь: сбоку от рукояти того, что держим
func _palm_target() -> Vector3:
	var held = hand.held
	var grip_y := -0.04 if held != null and "chambered" in held else 0.0
	return Vector3(side * 0.028, grip_y, 0.015)

func targets() -> Array:
	var held = hand.held if is_instance_valid(hand.held) else null
	var grip := clampf(hand.grip_value, 0.0, 1.0)
	var trigger := clampf(hand.trigger_value, 0.0, 1.0)
	if is_instance_valid(hand.racking):
		return [0.55, 0.7, 0.8, 0.9, 0.9]
	if held == null:
		if hand.tracked != null:
			return hand.tracked.curls
		var thumb := 0.55 if hand.is_button_pressed("ax_button") or hand.is_button_pressed("primary_click") else 0.1
		return [thumb, maxf(0.08, trigger), maxf(0.12, grip), maxf(0.16, grip), maxf(0.2, grip)]
	if "chambered" in held:  # огнестрел: палец на спуске
		return [0.5, lerpf(0.18, 0.62, trigger), 0.85, 0.9, 0.95]
	if "ammo" in held:       # магазин: щепотью
		return [0.6, 0.45, 0.55, 0.7, 0.75]
	if "part_name" in held:  # схватил человека
		return [0.45, 0.6, 0.65, 0.65, 0.6]
	if held.kind == "pencil":
		return [0.75, 0.65, 0.8, 0.95, 1.0]
	return [0.7, 0.9, 0.95, 0.95, 0.95]

func _process(dt: float) -> void:
	var want := targets()
	var k := 1.0 - exp(-dt * 18.0)
	for i in 5:
		curl[i] = lerpf(curl[i], want[i], k)
		set_blend_shape_value(i, curl[i])
	var offset := _palm_target() - mount.basis * palm_local
	mount.position = mount.position.lerp(offset, k)
	_probe()
	var held = hand.held if is_instance_valid(hand.held) else null
	if inside or (held and "wounds" in held and not held.wounds.is_empty()) or (held and "cuts" in held and not held.cuts.is_empty()):
		dirt = minf(1.0, dirt + dt * 0.6)
		glove.albedo_color = Color(0.055, 0.06, 0.055).lerp(Color(0.2, 0.008, 0.008), dirt)
		glove.roughness = lerpf(0.7, 0.2, dirt)

# кончик указательного пальца в отверстии: идёт только по каналу и упирается в пулю
func _probe() -> void:
	position = Vector3.ZERO
	if held_something():
		inside = null
		return
	var at := global_transform * tip
	for part in get_tree().get_nodes_in_group("grab"):
		if not "wounds" in part or part.wounds.is_empty() or part.global_position.distance_to(at) > 0.4:
			continue
		var hit: Dictionary = Damage.probe(part, at)
		if hit.is_empty():
			continue
		if inside != part:
			inside = part
			Sfx.play(part.npc.get_parent(), "wet", at)
			FX.blood(part.npc.get_parent(), at, 14)
		hand.buzz(0.25 + minf(hit.depth * 4.0, 0.5))
		var push: Vector3 = hit.tip - at
		if push.length() < 0.05:
			global_position += push
		return
	inside = null

func held_something() -> bool:
	return is_instance_valid(hand.held)
