extends RefCounted
# трекинг рук: поза кисти, сгибы пальцев и щипки из XRHandTracker

static func joint(t: XRHandTracker, j: int) -> Vector3:
	return t.get_hand_joint_transform(j).origin

# null, если руками сейчас не управляют (в них контроллер или их не видно)
static func read(left: bool, controller: XRController3D) -> Variant:
	var t := XRServer.get_tracker(&"/user/hand_tracker/left" if left else &"/user/hand_tracker/right") as XRHandTracker
	if t == null or not t.has_tracking_data:
		return null
	var src := t.hand_tracking_source
	if src != XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED and not (src == XRHandTracker.HAND_TRACKING_SOURCE_UNKNOWN and not controller.get_has_tracking_data()):
		return null
	var side := -1.0 if left else 1.0
	var wrist := joint(t, XRHandTracker.HAND_JOINT_WRIST)
	var middle := joint(t, XRHandTracker.HAND_JOINT_MIDDLE_FINGER_PHALANX_PROXIMAL)
	var n := (joint(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_PHALANX_PROXIMAL) - wrist).cross(joint(t, XRHandTracker.HAND_JOINT_PINKY_FINGER_PHALANX_PROXIMAL) - wrist).normalized() * side
	var z := -(middle - wrist).normalized()
	var x := (-n * side).slide(z).normalized()
	var basis := Basis(x, z.cross(x), z)
	var origin := (wrist + middle) / 2.0 - basis * Vector3(side * 0.028, 0.0, 0.015)
	var thumb := joint(t, XRHandTracker.HAND_JOINT_THUMB_TIP)
	var curls := [_bend(t, [XRHandTracker.HAND_JOINT_THUMB_METACARPAL, XRHandTracker.HAND_JOINT_THUMB_PHALANX_PROXIMAL, XRHandTracker.HAND_JOINT_THUMB_PHALANX_DISTAL, XRHandTracker.HAND_JOINT_THUMB_TIP], 1.3)]
	# у каждого пальца 5 суставов подряд: пястный, три фаланги, кончик
	for first in [XRHandTracker.HAND_JOINT_INDEX_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_MIDDLE_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_RING_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_PINKY_FINGER_METACARPAL]:
		curls.append(_bend(t, range(first, first + 5), 3.4))
	return {
		transform = Transform3D(basis, origin),
		curls = curls,
		grip = (curls[2] + curls[3] + curls[4]) / 3.0,
		trigger = curls[1],
		pinch = thumb.distance_to(joint(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP)) < 0.02,
		menu = thumb.distance_to(joint(t, XRHandTracker.HAND_JOINT_MIDDLE_FINGER_TIP)) < 0.02,
	}

static func _bend(t: XRHandTracker, ids: Array, full: float) -> float:
	var total := 0.0
	for i in ids.size() - 2:
		var a := joint(t, ids[i + 1]) - joint(t, ids[i])
		var b := joint(t, ids[i + 2]) - joint(t, ids[i + 1])
		total += a.angle_to(b)
	return clampf(total / full, 0.0, 1.0)
