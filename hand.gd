extends XRController3D
const FX = preload("res://fx.gd")
const Part = preload("res://part.gd")
const Weapon = preload("res://weapon.gd")
const Gun = preload("res://gun.gd")
const Mag = preload("res://mag.gd")
var other: XRController3D
var racking: Node3D
var rack_start := 0.0
var button := false
var mode_button := false
signal switch_camera
const HandTrack = preload("res://handtrack.gd")
var tracked: Variant = null
var grip_value := 0.0
var trigger_value := 0.0
signal toggle_menu
var menu_button := false
var menu: Node3D
var held: RigidBody3D
var gripping := false
var triggering := false

func _ready() -> void:
	pass

func buzz(strength: float) -> void:
	trigger_haptic_pulse("haptic", 0.0, clampf(strength, 0.0, 1.0), 0.03, 0.0)

func grab(body: RigidBody3D) -> void:
	if body == null or body.holder:
		return
	held = body
	body.holder = self
	body.freeze = false
	if body is Part:
		body.npc.grab(body)

# вторая рука на оружии: вынуть магазин, взяться за затвор/помпу или взять новый с пояса
func interact() -> bool:
	var g = other.held if other else null
	if g is Gun:
		if g.mag and global_position.distance_to(g.to_global(g.well())) < 0.09:
			grab(g.eject())
			return true
		if global_position.distance_to(g.to_global(g.slide_rest())) < 0.12:
			racking = g
			g.support = self
			rack_start = g.to_local(global_position).z
			return true
		var cam := get_viewport().get_camera_3d()
		if cam and global_position.y < cam.global_position.y - 0.5 and nearest() == null:
			var m = Mag.new()
			m.build(g.kind)
			g.get_parent().add_child(m)
			m.global_position = global_position
			grab(m)
			return true
	return false

func release() -> void:
	if is_instance_valid(racking):
		racking.let_go()
		racking.support = null
	racking = null
	if not is_instance_valid(held):
		held = null
		return
	if held is Part:
		held.npc.release(held)
	else:
		if held is Weapon:
			held.use(false)
		if held is Gun:
			held.support = null
			held.freeze = false
	held.holder = null
	held = null

func nearest() -> RigidBody3D:
	var best: RigidBody3D = null
	var dist := 0.25
	for b in get_tree().get_nodes_in_group("grab"):
		var d: float = global_position.distance_to(b.global_position)
		if d < dist and b.visible and not b.holder:
			best = b
			dist = d
	return best

func _physics_process(dt: float) -> void:
	tracked = HandTrack.read(tracker == &"left_hand", self)
	grip_value = get_float("grip")
	trigger_value = get_float("trigger")
	if tracked != null:
		transform = tracked.transform
		grip_value = tracked.grip
		trigger_value = tracked.trigger
	var grip := grip_value > ((0.35 if tracked != null else 0.3) if gripping else (0.6 if tracked != null else 0.7))
	if grip != gripping:
		gripping = grip
		if grip:
			if not interact():
				grab(nearest())
		else:
			release()
	var trigger := trigger_value > 0.6
	# голой рукой по меню кликают щипком
	if tracked != null and menu and menu.visible and tracker == &"right_hand":
		trigger = tracked.pinch
	var menu_press: bool = is_button_pressed("menu_button") or (tracker == &"left_hand" and held == null and is_button_pressed("ax_button")) or (tracker == &"left_hand" and held == null and tracked != null and tracked.menu)
	if menu_press and not menu_button:
		toggle_menu.emit()
	menu_button = menu_press
	if menu and menu.visible and tracker == &"right_hand" and menu.point(self, trigger and not triggering):
		triggering = trigger
		trigger = false
	if held is Weapon and trigger != triggering:
		held.use(trigger)
	triggering = trigger
	var press := is_button_pressed("ax_button")
	if press and not button and held is Gun:
		held.eject()
	button = press
	var mode_press := is_button_pressed("by_button")
	if mode_press and not mode_button:
		switch_camera.emit()
	mode_button = mode_press
	if is_instance_valid(racking):
		racking.pull(racking.to_local(global_position).z - rack_start)
	if held is Mag:
		held.global_transform = global_transform
		var g = other.held if other else null
		if g is Gun and g.can_take(held) and held.global_position.distance_to(g.to_global(g.well())) < 0.07:
			g.insert(held)
	elif held and not held is Gun:
		var speed := 25.0 if held is Weapon else 10.0
		held.linear_velocity = ((global_position - held.global_position) * speed).limit_length(8.0)
		if held is Weapon:
			var q := (global_basis.get_rotation_quaternion() * held.global_basis.get_rotation_quaternion().inverse()).normalized()
			if q.w < 0.0:
				q = -q
			held.angular_velocity = q.get_axis() * q.get_angle() * 20.0 if q.get_angle() > 0.001 else Vector3.ZERO
