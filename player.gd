extends Node3D
# персонаж игрока: тело, шлем и бронежилет с камерами, режимы HEADCAM и BODYCAM
const FX = preload("res://fx.gd")
const Body = preload("res://body.gd")
const Models = preload("res://models.gd")
var xr_camera: Camera3D
var torso := Node3D.new()
var head := Node3D.new()
var head_lens := Node3D.new()
var chest_lens := Node3D.new()
var view := SubViewport.new()
var lens_camera := Camera3D.new()
var screen: MeshInstance3D
var label := Label.new()
var mode := 0

func setup(camera: Camera3D, hands: Array) -> void:
	xr_camera = camera
	var skin := Body.skin_material()
	add_child(torso)
	for n in ["pelvis", "chest", "thighr", "thighl", "shinr", "shinl"]:
		var holder := Node3D.new()
		holder.position = Body.vec(Body.get_data()[n].c)
		holder.rotation.y = 0.0
		torso.add_child(holder)
		FX.mesh(holder, Body.skin_mesh(n, Color(0.55, 0.55, 0.6)), skin)
	_vest()
	add_child(head)
	_helmet()
	for i in 2:
		var n: String = ["handl", "handr"][i]
		var d: Dictionary = Body.get_data()[n]
		var glove := FX.mat(Color(0.06, 0.065, 0.06), 0.75)
		var mount := Node3D.new()
		hands[i].add_child(mount)
		var dir := (Body.vec(d.b) - Body.vec(d.a)).normalized()
		mount.basis = Basis(Vector3.BACK, (1.0 if i == 0 else -1.0) * PI / 2.0) * Basis(Quaternion(dir, Vector3.FORWARD))
		mount.position = Vector3(0, 0, 0.08) - mount.basis * (Body.vec(d.b) - Body.vec(d.c))
		FX.mesh(mount, Body.skin_mesh(n), glove)
	camera.cull_mask &= ~2
	_screen()

func _vest() -> void:
	var y := 1.32
	Models.prism(torso, [[-0.17, y - 0.2], [-0.19, y + 0.02], [-0.15, y + 0.14], [-0.11, y + 0.14], [-0.11, y - 0.2]], 0.3, Models.tan_mat)
	Models.prism(torso, [[0.12, y - 0.2], [0.11, y + 0.16], [0.16, y + 0.12], [0.17, y - 0.2]], 0.3, Models.tan_mat)
	for x in [-0.11, 0.11]:
		Models.block(torso, Vector3(0.06, 0.03, 0.27), Vector3(x, y + 0.17, 0), Models.tan_mat)
	for x in [-0.09, 0.0, 0.09]:
		Models.block(torso, Vector3(0.075, 0.13, 0.05), Vector3(x, y - 0.13, -0.205), Models.tan_mat)
	for i in 3:
		Models.block(torso, Vector3(0.28, 0.018, 0.01), Vector3(0, y - 0.05 + i * 0.045, -0.19), Models.poly)
	Models.block(torso, Vector3(0.075, 0.095, 0.04), Vector3(0.07, y + 0.05, -0.215), Models.black)
	Models.rod(torso, 0.024, 0.02, Vector3(0.07, y + 0.06, -0.242), Models.steel)
	Models.rod(torso, 0.016, 0.022, Vector3(0.07, y + 0.06, -0.244), FX.mat(Color(0.02, 0.03, 0.08), 0.02, 0.9))
	torso.add_child(chest_lens)
	chest_lens.position = Vector3(0.07, y + 0.06, -0.27)

func _helmet() -> void:
	var dome := SphereMesh.new()
	dome.radius = 0.14
	dome.height = 0.15
	dome.is_hemisphere = true
	FX.mesh(head, dome, Models.tan_mat, Vector3(0, 0.03, 0.02))
	for x in [-0.135, 0.135]:
		Models.block(head, Vector3(0.015, 0.03, 0.16), Vector3(x, 0.045, 0.02), Models.black)
		Models.block(head, Vector3(0.01, 0.13, 0.012), Vector3(x * 0.8, -0.05, -0.02), Models.poly)
	Models.block(head, Vector3(0.065, 0.05, 0.05), Vector3(0.07, 0.15, -0.09), Models.black)
	Models.rod(head, 0.017, 0.016, Vector3(0.07, 0.15, -0.12), Models.steel)
	head.add_child(head_lens)
	head_lens.position = Vector3(0.07, 0.15, -0.15)
	for c in head.find_children("*", "VisualInstance3D", true, false):
		c.layers = 2

func _screen() -> void:
	view.size = Vector2i(960, 720)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	lens_camera.fov = 108.0
	lens_camera.cull_mask = 1
	lens_camera.near = 0.03
	view.add_child(lens_camera)
	label.position = Vector2(150, 110)
	label.add_theme_font_size_override("font_size", 24)
	view.add_child(label)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, fog_disabled;
uniform sampler2D feed : source_color, filter_linear;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	vec2 q = p * (1.0 + 0.32 * r2) / 1.32;
	vec2 uv = q * 0.5 + 0.5;
	vec2 ca = q * r2 * 0.004;
	vec3 c = vec3(texture(feed, uv + ca).r, texture(feed, uv).g, texture(feed, uv - ca).b);
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.8);
	c *= 1.0 - 0.6 * smoothstep(0.55, 1.6, r2);
	c += (rnd(UV * 700.0 + fract(TIME)) - 0.5) * 0.06;
	if (abs(q.x) > 1.0 || abs(q.y) > 1.0) c = vec3(0.0);
	ALBEDO = c;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("feed", view.get_texture())
	mat.render_priority = 100
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.2)
	screen = FX.mesh(xr_camera, quad, mat, Vector3(0, 0, -0.75))
	screen.layers = 4
	screen.visible = false

func next_mode() -> void:
	mode = (mode + 1) % 3
	screen.visible = mode > 0
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mode > 0 else SubViewport.UPDATE_DISABLED

func _process(dt: float) -> void:
	var look := xr_camera.global_basis
	var yaw := look.get_euler().y
	torso.rotation.y = lerp_angle(torso.rotation.y, yaw, minf(1.0, dt * 6.0))
	var p := xr_camera.global_position
	torso.global_position = Vector3(p.x, p.y - 1.66, p.z) + torso.basis.z * 0.05
	head.global_transform = Transform3D(look, p)
	if mode == 0:
		return
	if mode == 1:
		lens_camera.global_transform = Transform3D(look, head_lens.global_position)
	else:
		lens_camera.global_transform = Transform3D(torso.global_basis * Basis(Vector3.RIGHT, -0.22), chest_lens.global_position)
	var t := Time.get_datetime_string_from_system(false, true)
	label.text = "● REC  %s\n%s  CAM-01" % [t, "HEADCAM" if mode == 1 else "BODYCAM"]
