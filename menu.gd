extends Node3D
# меню: наводишь правой рукой и жмёшь курок
const FX = preload("res://fx.gd")
signal chosen(action: String, value: String)
const ITEMS = [
	["СПАВН: любопытный", "spawn", "curious"], ["СПАВН: трус", "spawn", "coward"],
	["СПАВН: агрессивный", "spawn", "angry"], ["СПАВН: спокойный", "spawn", "calm"],
	["Убрать всех NPC", "clear", ""], ["Вернуть оружие", "weapons", ""],
	["Карта: Бункер", "map", "bunker"], ["Карта: Город", "map", "city"],
	["Карта: Песочница", "map", "sandbox"], ["Камера: обычная", "camera", "0"],
	["Камера: headcam", "camera", "1"], ["Камера: bodycam", "camera", "2"],
	["Хитбоксы: вкл/выкл", "hitbox", ""]]
var rows: Array = []

func _ready() -> void:
	for i in ITEMS.size():
		var at := Vector3(-0.23 if i < 7 else 0.23, 0.24 - (i % 7) * 0.08, 0)
		var quad := QuadMesh.new()
		quad.size = Vector2(0.44, 0.07)
		var m := FX.mat(Color(0.08, 0.08, 0.1))
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		FX.mesh(self, quad, m, at)
		var label := Label3D.new()
		label.text = ITEMS[i][0]
		label.pixel_size = 0.00085
		label.font_size = 42
		label.position = at + Vector3(0, 0, 0.003)
		add_child(label)
		rows.append({at = at, mat = m})
	visible = false

func toggle(camera: Camera3D) -> void:
	visible = not visible
	if visible:
		var f := -camera.global_basis.z
		f.y = 0.0
		f = f.normalized()
		global_position = camera.global_position + f * 0.9 + Vector3(0, -0.15, 0)
		global_basis = Basis.looking_at(f)

# луч из руки; true, если рука смотрит в меню
func point(hand: Node3D, click: bool) -> bool:
	var o := to_local(hand.global_position)
	var d := global_basis.inverse() * -hand.global_basis.z
	if absf(d.z) < 0.05 or -o.z / d.z < 0.0:
		return false
	var at := o + d * (-o.z / d.z)
	var found := false
	for i in rows.size():
		var over: bool = absf(at.x - rows[i].at.x) < 0.22 and absf(at.y - rows[i].at.y) < 0.035
		rows[i].mat.albedo_color = Color(0.5, 0.08, 0.06) if over else Color(0.08, 0.08, 0.1)
		if over:
			found = true
			if click:
				chosen.emit(ITEMS[i][1], ITEMS[i][2])
	return found
