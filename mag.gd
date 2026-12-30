extends RigidBody3D
const FX = preload("res://fx.gd")
var holder: Node3D
var kind := ""
var ammo := 0

static func size_of(k: String) -> Vector3:
	return {pistol = Vector3(0.022, 0.11, 0.032), rifle = Vector3(0.026, 0.19, 0.055), shotgun = Vector3(0.022, 0.022, 0.065)}[k]

static func capacity(k: String) -> int:
	return {pistol = 15, rifle = 30, shotgun = 1}[k]

func build(k: String, rounds := -1) -> void:
	kind = k
	ammo = capacity(k) if rounds < 0 else rounds
	mass = 0.2
	var s := size_of(k)
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	shape.shape = b
	add_child(shape)
	var color := Color(0.6, 0.05, 0.03) if k == "shotgun" else Color(0.09, 0.09, 0.1)
	FX.mesh(self, FX.box(s), FX.mat(color, 0.4, 0.5))
	var brass := FX.mat(Color(0.8, 0.6, 0.2), 0.25, 0.9)
	FX.mesh(self, FX.box(Vector3(s.x * 0.7, 0.008, s.z * 0.8) if k != "shotgun" else Vector3(0.023, 0.023, 0.012)), brass,
		Vector3(0, s.y / 2.0, 0) if k != "shotgun" else Vector3(0, 0, s.z / 2.0))
	add_to_group("grab")
