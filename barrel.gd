extends StaticBody3D
# взрывная бочка: стреляешь - рвёт всех рядом
const FX = preload("res://fx.gd")
const Sfx = preload("res://sfx.gd")

func build() -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.28
	c.bottom_radius = 0.28
	c.height = 0.9
	FX.mesh(self, c, FX.mat(Color(0.6, 0.05, 0.02), 0.4, 0.6))
	var s := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.28
	cs.height = 0.9
	s.shape = cs
	add_child(s)

func shot() -> void:
	if is_queued_for_deletion():
		return
	var main := get_tree().current_scene
	for n in main.npcs:
		for p in n.parts.values():
			var away: Vector3 = p.global_position - global_position
			if away.length() < 2.5 and p.visible:
				p.hurt(150.0, p.global_position, away.normalized(), away.length() < 1.2)
				p.apply_central_impulse(away.normalized() * 8.0 + Vector3.UP * 4.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.5, 0.1)
	light.light_energy = 8.0
	light.omni_range = 8.0
	main.add_child(light)
	light.global_position = global_position + Vector3.UP
	main.get_tree().create_timer(0.15).timeout.connect(light.queue_free)
	Sfx.play(main, "shot", global_position)
	queue_free()
