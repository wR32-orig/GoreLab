extends RefCounted
# характер и анимация живого NPC
const KINDS = ["curious", "coward", "angry", "calm"]
var kind: String = KINDS[randi() % 4]
var state := "idle"
var timer := 1.0
var target := Vector3.ZERO
var phase := 0.0
var yaw := 0.0
var pos := Vector3.ZERO
var bound := 4.5
var punch_wait := 0.0

func alarm(from: Vector3) -> void:
	if pos.distance_to(from) > 8.0:
		return
	if kind == "angry":
		state = "angry"
		timer = 6.0
	else:
		state = "scared"
		timer = randf_range(4.0, 7.0)
		target = from

func think(dt: float, player: Vector3, armed: bool) -> float:
	timer -= dt
	punch_wait -= dt
	var to_player := player - pos
	to_player.y = 0.0
	var d := to_player.length()
	if armed and d < 3.0 and state not in ["scared", "angry"]:
		alarm(player)
	if timer <= 0.0:
		if kind == "curious" and d < 6.0 and not armed:
			state = "curious"
			timer = 6.0
		else:
			state = "walk" if state == "idle" else "idle"
			timer = randf_range(2.0, 5.0)
			target = Vector3(randf_range(-bound, bound), 0, randf_range(-bound, bound))
	var dir := Vector3.ZERO
	var speed := 0.0
	match state:
		"walk":
			dir = target - pos
			speed = 0.7 if dir.length() > 0.3 else 0.0
		"curious":
			dir = to_player
			speed = 0.5 if d > 1.3 else 0.0
		"angry":
			dir = to_player
			speed = 1.6 if d > 0.8 else 0.0
		"scared":
			dir = pos - target
			speed = 2.2
	dir.y = 0.0
	if dir.length() > 0.01:
		yaw = lerp_angle(yaw, atan2(dir.x, dir.z), minf(1.0, dt * 6.0))
	return speed

func angles(n: String, speed: float) -> Vector3:
	var side := 1.0 if n.ends_with("l") else -1.0
	var swing := sin(phase) * side * clampf(speed * 0.45, 0.0, 0.8)
	var breath := sin(Time.get_ticks_msec() * 0.002) * 0.02
	if n.begins_with("thigh"):
		return Vector3(-swing, 0, 0)
	if n.begins_with("shin"):
		return Vector3(maxf(0.0, cos(phase) * side) * minf(speed, 1.6), 0, 0)
	if n.begins_with("arm"):
		if state == "angry":
			var hit := 1.0 if punch_wait > 0.7 and side > 0.0 else 0.0
			return Vector3(-0.7 - hit * 0.8, 0, -side * 0.5)
		if state == "scared" and speed < 0.3:
			return Vector3(-0.4, 0, side * 1.1)
		return Vector3(swing * 0.8, 0, -side * 0.62)
	if n.begins_with("hand"):
		return Vector3(-1.2 if state == "angry" else -0.15, 0, 0)
	if n == "head":
		return Vector3(breath, sin(phase * 0.3) * 0.3 if state == "scared" else 0.0, 0.18 if state == "curious" else 0.0)
	if n == "chest":
		return Vector3(0.22 if state == "scared" else breath, 0, 0)
	return Vector3.ZERO
