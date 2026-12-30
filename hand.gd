extends XRController3D
const FX = preload("res://fx.gd")
const Part = preload("res://part.gd")
const Weapon = preload("res://weapon.gd")
var held: RigidBody3D
var gripping := false
var triggering := false

func _ready() -> void:
	FX.mesh(self, FX.ball(0.04), FX.mat(Color(0.7, 0.5, 0.4)))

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

func release() -> void:
	if not is_instance_valid(held):
		held = null
		return
	if held is Part:
		held.npc.release(held)
	else:
		held.use(false)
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
	var grip := get_float("grip") > (0.3 if gripping else 0.7)
	if grip != gripping:
		gripping = grip
		if grip:
			grab(nearest())
		else:
			release()
	var trigger := get_float("trigger") > 0.6
	if held is Weapon and trigger != triggering:
		held.use(trigger)
	triggering = trigger
	if held:
		var speed := 25.0 if held is Weapon else 10.0
		held.linear_velocity = ((global_position - held.global_position) * speed).limit_length(8.0)
		if held is Weapon:
			var q := (global_basis.get_rotation_quaternion() * held.global_basis.get_rotation_quaternion().inverse()).normalized()
			if q.w < 0.0:
				q = -q
			held.angular_velocity = q.get_axis() * q.get_angle() * 20.0 if q.get_angle() > 0.001 else Vector3.ZERO
