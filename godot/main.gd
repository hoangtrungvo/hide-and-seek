extends Node3D
## Hide And Seek - man 1: Nha ga. Goc nhin thu nhat, dong gia quai de den cong ra.

enum St { TITLE, PLAY, SCARE, WIN }

const EXIT_Z := -54.0
const CHECK_Z := -28.0
const WALK := 1.2
const RUN := 3.2
const LANES := [-2.4, -1.2, 0.0, 1.2, 2.4]
const KINDS := ["longneck", "cyclops", "horned", "blank", "grin", "deer"]

var st: St = St.TITLE
var cam: Camera3D
var hands_l: Node3D
var hands_r: Node3D
var pos := Vector3(0, 0, 0)
var yaw := 0.0
var pitch := 0.0
var moving := false
var running := false
var vel := Vector3.ZERO
var head_down := false
var bowing := false
var breathing := false
var heart := 70.0
var beat_t := 0.0
var pulse := 0.0
var checkpoint := Vector3.ZERO
var crowd: Array = []
var guards: Array = []
var title_nodes: Array = []
var t := 0.0
var bow_timer := 9.0
var bow_left := 0.0
var count_timer := 6.0
var count_left := 0.0
var scare_t := 0.0
var scare_guard: Dictionary = {}
var scare_node: Node3D
var face_light: OmniLight3D
var caught_times := 0

var vhs: ShaderMaterial
var lbl_msg: Label
var lbl_hint: Label
var lbl_heart: Label
var lbl_big: Label
var lbl_sub: Label
var bars: Array = []
var snd := {}
var test_mode := ""


func _ready() -> void:
	seed(7)
	_build_sounds()
	_build_station()
	_build_crowd()
	_build_guards()
	_build_player()
	_build_ui()
	_show_title()
	for a in OS.get_cmdline_user_args():
		if a == "--shot" or a == "--test":
			test_mode = a
	if test_mode == "--shot":
		_shots()
	elif test_mode == "--test":
		_test()


# ------------------------------------------------------------------ dung canh
func _mat(c: Color, glow := 0.0, tiles := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(c)
	for y in 32:
		for x in 32:
			var k := 1.0 + rng.randf_range(-0.12, 0.12)
			if tiles > 0.0 and (x % 16 == 0 or y % 16 == 0):
				k *= 0.55
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k))
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * (tiles if tiles > 0.0 else 0.7)
	m.roughness = 1.0
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


func _box(p: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = p
	add_child(mi)
	return mi


func _model(n: String, p := Vector3.ZERO, ry := 0.0) -> Node3D:
	var node: Node3D = load("res://models/%s.glb" % n).instantiate()
	node.position = p
	node.rotation.y = ry
	add_child(node)
	return node


func _sign(text: String, p: Vector3, ry: float, size := 36, col := Color(0.95, 0.9, 0.7)) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.008
	l.modulate = col
	l.position = p
	l.rotation.y = ry
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(l)


func _build_station() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.46, 0.55)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.07, 0.09)
	env.fog_density = 0.028
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var floor_m := _mat(Color(0.40, 0.38, 0.34), 0.0, 1.0)
	var wall_m := _mat(Color(0.36, 0.46, 0.40), 0.0, 1.6)
	var low_m := _mat(Color(0.34, 0.18, 0.14), 0.0, 1.0)
	var ceil_m := _mat(Color(0.16, 0.16, 0.18))
	var rail_m := _mat(Color(0.35, 0.36, 0.40))
	var gravel := _mat(Color(0.14, 0.12, 0.11))
	var wood := _mat(Color(0.22, 0.14, 0.09))
	var yellow := _mat(Color(0.85, 0.66, 0.10), 0.25)

	# San ga, vach vang, duong ray, tuong, tran
	_box(Vector3(0, -0.25, -26), Vector3(8.4, 0.5, 68), floor_m)
	_box(Vector3(3.75, 0.01, -26), Vector3(0.25, 0.02, 68), yellow)
	_box(Vector3(6.2, -1.1, -26), Vector3(4.0, 0.4, 68), gravel)
	for x in [5.0, 6.5]:
		_box(Vector3(x, -0.8, -26), Vector3(0.1, 0.16, 68), rail_m)
	for i in 68:
		_box(Vector3(5.75, -0.88, 7.0 - i), Vector3(2.3, 0.1, 0.28), wood)
	_box(Vector3(-4.35, 2.1, -26), Vector3(0.3, 4.2, 68), wall_m)
	_box(Vector3(-4.17, 0.55, -26), Vector3(0.08, 1.1, 68), low_m)
	_box(Vector3(8.4, 1.5, -26), Vector3(0.3, 6.0, 68), _mat(Color(0.18, 0.2, 0.24), 0.0, 1.0))
	_box(Vector3(0, 4.3, -26), Vector3(9.0, 0.2, 68), ceil_m)
	_box(Vector3(2.0, 2.1, 7.0), Vector3(13, 4.2, 0.3), wall_m)

	# Doan tau do ben canh
	for z in [-3.0, -18.0, -33.0, -48.0]:
		_model("train", Vector3(5.75, -0.75, z))

	for i in 8:
		var z := -3.0 - i * 7.0
		_model("pillar", Vector3(3.35, 0, z), -PI / 2)
		# Den huynh quang
		var lamp := _box(Vector3(0, 4.14, z - 3.0), Vector3(1.8, 0.06, 0.25), _mat(Color(0.8, 0.95, 0.85), 2.0))
		var o := OmniLight3D.new()
		o.position = lamp.position + Vector3(0, -0.5, 0)
		o.light_color = Color(0.75, 0.92, 0.82)
		o.omni_range = 7.5
		o.light_energy = 1.1
		add_child(o)

	for z in [-8.0, -22.0, -36.0, -46.0]:
		_model("bench", Vector3(-3.8, 0, z), -PI / 2)
	for z in [-13.0, -40.0]:
		_model("vending", Vector3(-3.82, 0, z), -PI / 2)
	for z in [-6.0, -30.0]:
		_model("clock", Vector3(0, 3.0, z - 4.0))

	for z in [-4.0, -18.0, -31.0, -44.0]:
		_box(Vector3(-4.15, 2.45, z), Vector3(0.06, 0.7, 2.6), _mat(Color(0.05, 0.1, 0.2)))
		_sign("GA QUÁI ĐÊM  →", Vector3(-4.1, 2.45, z), PI / 2, 34)
	_sign("GIỮ HÀNG · ĐI CHẬM · CÚI CHÀO KHI LOA KÊU", Vector3(-4.1, 1.75, -10.0), PI / 2, 26, Color(1.0, 0.55, 0.4))
	_sign("PHÁT HIỆN NGƯỜI SỐNG: BÁO LÍNH", Vector3(-4.1, 1.75, -25.0), PI / 2, 26, Color(1.0, 0.4, 0.35))

	# Moc checkpoint va cong ra
	_box(Vector3(0, 0.012, CHECK_Z), Vector3(8.2, 0.02, 0.18), _mat(Color(0.2, 0.8, 0.7), 0.8))
	_model("gate", Vector3(0, 0, EXIT_Z))
	_sign("CỬA RA", Vector3(0, 2.95, EXIT_Z + 0.22), 0.0, 52, Color(0.5, 1.0, 0.65))
	_box(Vector3(0, 2.1, EXIT_Z - 5.0), Vector3(8.4, 4.2, 0.2), _mat(Color(0.75, 0.95, 0.85), 0.9))


func _limbs(node: Node3D) -> Dictionary:
	var d := {}
	for n in ["Torso", "LegL", "LegR", "ArmL", "ArmR", "Head"]:
		d[n] = node.find_child(n, true, false)
	return d


func _build_crowd() -> void:
	for i in 20:
		var kind: String = KINDS[i % KINDS.size()]
		var node := _model(kind)
		var c := {"node": node, "limbs": _limbs(node), "phase": randf() * TAU, "lane": 0.0, "home_z": 0.0}
		c.lane = LANES[(i * 2) % LANES.size()] + randf_range(-0.2, 0.2)
		c.home_z = 1.5 - i * 2.8 - randf_range(0.0, 0.8)
		# de cho trong ngay truoc mat nguoi choi
		if absf(c.lane) < 0.6 and absf(c.home_z) < 2.0:
			c.lane = 1.2
		node.position = Vector3(c.lane, 0, c.home_z)
		crowd.append(c)


func _build_guards() -> void:
	_add_guard("lamp", "guard_lamp", Vector3(-2.8, 0, -14.0))
	_add_guard("count", "guard_count", Vector3(-3.3, 0, -37.0))
	_add_guard("lamp", "guard_lamp", Vector3(2.6, 0, -45.0))


func _add_guard(kind: String, model: String, p: Vector3) -> void:
	var node := _model(model, p)
	var g := {"kind": kind, "node": node, "limbs": _limbs(node), "home": p, "sus": 0.0,
		"dir": 1.0, "phase": randf() * TAU, "sees": false, "why": ""}
	var mark := Label3D.new()
	mark.font_size = 96
	mark.pixel_size = 0.006
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.position = Vector3(0, 2.75, 0)
	mark.outline_size = 16
	node.add_child(mark)
	g["mark"] = mark
	var sp := SpotLight3D.new()
	sp.light_color = Color(1.0, 0.92, 0.62) if kind == "lamp" else Color(1.0, 0.25, 0.2)
	sp.light_energy = 7.0 if kind == "lamp" else 0.0
	sp.spot_range = 10.0
	sp.spot_angle = 32.0
	sp.position = Vector3(0.3, 1.5, -0.45)
	sp.rotation.x = -0.14
	node.add_child(sp)
	g["light"] = sp
	guards.append(g)


func _build_player() -> void:
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	add_child(cam)
	face_light = OmniLight3D.new()
	face_light.light_color = Color(1.0, 0.85, 0.7)
	face_light.light_energy = 1.6
	face_light.omni_range = 3.5
	face_light.visible = false
	add_child(face_light)
	var h: Node3D = load("res://models/hands.glb").instantiate()
	h.position = Vector3(0, -0.34, -0.42)
	h.scale = Vector3.ONE * 0.8
	cam.add_child(h)
	hands_l = h.find_child("HandL", true, false)
	hands_r = h.find_child("HandR", true, false)


func _label(layer: CanvasLayer, p: Vector2, size: Vector2, fs: int, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.position = p
	l.size = size
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	layer.add_child(l)
	return l


func _build_ui() -> void:
	var fx := CanvasLayer.new()
	add_child(fx)
	var r := ColorRect.new()
	r.size = Vector2(640, 360)
	vhs = ShaderMaterial.new()
	vhs.shader = load("res://vhs.gdshader")
	r.material = vhs
	fx.add_child(r)

	var ui := CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	lbl_msg = _label(ui, Vector2(0, 66), Vector2(640, 24), 17)
	lbl_hint = _label(ui, Vector2(0, 336), Vector2(640, 18), 11)
	lbl_heart = _label(ui, Vector2(12, 312), Vector2(140, 20), 14, HORIZONTAL_ALIGNMENT_LEFT)
	lbl_big = _label(ui, Vector2(0, 40), Vector2(640, 60), 40)
	lbl_sub = _label(ui, Vector2(0, 268), Vector2(640, 60), 13)
	_label(ui, Vector2(316, 171), Vector2(8, 12), 9).text = "·"
	for i in guards.size():
		var name_l := _label(ui, Vector2(440, 10 + i * 18), Vector2(80, 14), 10, HORIZONTAL_ALIGNMENT_RIGHT)
		name_l.text = "Đèn pin" if guards[i].kind == "lamp" else "Đếm đầu"
		var bg := ColorRect.new()
		bg.position = Vector2(526, 14 + i * 18)
		bg.size = Vector2(102, 8)
		bg.color = Color(0, 0, 0, 0.7)
		ui.add_child(bg)
		var fg := ColorRect.new()
		fg.position = Vector2(527, 15 + i * 18)
		fg.size = Vector2(0, 6)
		ui.add_child(fg)
		bars.append([name_l, bg, fg])


# ------------------------------------------------------------------ am thanh
func _wav(seconds: float, fn: Callable) -> AudioStreamPlayer:
	var rate := 22050
	var n := int(seconds * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var x := float(i) / rate
		data.encode_s16(i * 2, int(clampf(fn.call(x), -1.0, 1.0) * 32000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	var p := AudioStreamPlayer.new()
	p.stream = s
	add_child(p)
	return p


func _build_sounds() -> void:
	snd.beat = _wav(0.3, func(x): return sin(TAU * 52.0 * x) * exp(-x * 22.0) + 0.7 * sin(TAU * 46.0 * x) * exp(-absf(x - 0.16) * 40.0))
	snd.chime = _wav(1.1, func(x): return 0.3 * (sin(TAU * (660.0 if x < 0.4 else 495.0) * x)) * exp(-fmod(x, 0.4) * 4.0))
	snd.tick = _wav(0.12, func(x): return 0.5 * sin(TAU * 1200.0 * x) * exp(-x * 60.0))
	snd.scream = _wav(1.3, func(x): return (randf_range(-0.6, 0.6) + 0.6 * signf(sin(TAU * (380.0 + 220.0 * sin(x * 31.0)) * x))) * (1.0 - x / 1.3))
	snd.hum = _wav(2.0, func(x): return 0.05 * sin(TAU * 60.0 * x) + 0.03 * sin(TAU * 121.0 * x) + randf_range(-0.012, 0.012))
	var s: AudioStreamWAV = snd.hum.stream
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = 44100
	snd.hum.play()


# ------------------------------------------------------------------ trang thai
func _show_title() -> void:
	st = St.TITLE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for c in crowd:
		c.node.visible = false
	var line := ["deer", "cyclops", "longneck", "human", "horned", "blank", "grin"]
	for i in line.size():
		var x := (i - 3) * 0.92
		var n := _model(line[i], Vector3(x, 0, -4.6 - absf(x) * 0.12), PI)
		title_nodes.append(n)
	face_light.position = Vector3(0, 2.2, -2.6)
	face_light.visible = true
	_show_bars(false)
	cam.position = Vector3(0, 1.4, -1.55)
	cam.rotation = Vector3(-0.02, 0, 0)
	cam.get_child(0).visible = false
	lbl_big.text = "HIDE AND SEEK"
	lbl_sub.text = "Bạn là con người duy nhất ở đây. Đóng giả quái, đi đến CỬA RA.\nW đi · Shift chạy · C cúi đầu · Q cúi chào · Space nín thở · Chuột nhìn\nBấm ENTER để bắt đầu"


func _start() -> void:
	for n in title_nodes:
		n.queue_free()
	title_nodes.clear()
	for c in crowd:
		c.node.visible = true
	cam.get_child(0).visible = true
	face_light.visible = false
	checkpoint = Vector3.ZERO
	caught_times = 0
	lbl_big.text = ""
	lbl_sub.text = ""
	if test_mode == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_respawn()


func _respawn() -> void:
	st = St.PLAY
	pos = checkpoint
	yaw = 0.0
	pitch = 0.0
	heart = 72.0
	bow_timer = 9.0
	bow_left = 0.0
	count_timer = 6.0
	count_left = 0.0
	for c in crowd:
		c.node.position = Vector3(c.lane, 0, c.home_z)
	for g in guards:
		g.sus = 0.0
		g.node.position = g.home
		g.dir = 1.0
	if scare_node:
		scare_node.queue_free()
		scare_node = null
	face_light.visible = false
	vhs.set_shader_parameter("flash", 0.0)
	lbl_big.text = ""
	lbl_sub.text = ""


func _catch(g: Dictionary) -> void:
	st = St.SCARE
	scare_t = 0.0
	scare_guard = g
	caught_times += 1
	snd.scream.play()
	g.node.visible = false
	var model := "guard_lamp" if g.kind == "lamp" else "guard_count"
	scare_node = load("res://models/%s.glb" % model).instantiate()
	add_child(scare_node)
	cam.get_child(0).visible = false
	lbl_msg.text = ""
	lbl_hint.text = ""
	lbl_heart.text = ""
	_show_bars(false)


func _show_bars(on: bool) -> void:
	for b in bars:
		for node in b:
			node.visible = on


func _scare(delta: float) -> void:
	scare_t += delta
	var k := clampf(scare_t / 0.22, 0.0, 1.0)
	var lamp: bool = scare_guard.kind == "lamp"
	# Den pin: mat lao thang vao may quay. Dem dau: nhieu mat truot qua vai.
	cam.rotation = Vector3(0, yaw, 0)
	var fwd := -cam.global_transform.basis.z
	var right := cam.global_transform.basis.x
	var head_h := (1.93 if lamp else 2.34)
	var dist := lerpf(2.4, 0.78 if lamp else 0.72, k)
	var side := 0.0 if lamp else lerpf(1.1, 0.04, clampf(scare_t / 0.5, 0.0, 1.0))
	var shake := Vector3(randf() - 0.5, randf() - 0.5, 0) * 0.05 * float(scare_t < 1.1)
	# xoay quanh dau de khuon mat luon nam giua khung hinh
	var b := Basis(Vector3.UP, yaw + PI) * Basis(Vector3.BACK, 0.0 if lamp else -0.25)
	scare_node.global_transform = Transform3D(b, cam.position + fwd * dist + right * side + shake - b * Vector3(0, head_h, 0))
	face_light.position = cam.position + fwd * 0.1 + Vector3(0, -0.25, 0)
	face_light.visible = true
	vhs.set_shader_parameter("danger", 1.0)
	vhs.set_shader_parameter("flash_color", Color(1.0, 0.95, 0.75) if lamp else Color(0.6, 0.0, 0.0))
	vhs.set_shader_parameter("flash", maxf(0.0, 0.7 - scare_t * 3.0))
	if scare_t > 1.3:
		snd.scream.stop()
		vhs.set_shader_parameter("flash_color", Color.BLACK)
		vhs.set_shader_parameter("flash", 1.0)
		lbl_big.text = "BẠN LỘ RỒI"
		lbl_sub.text = "%s\nBấm ENTER để làm lại từ %s" % [scare_guard.why, "vạch xanh" if checkpoint.z < -1.0 else "đầu ga"]


func _end_scare() -> void:
	if scare_guard.has("node"):
		scare_guard.node.visible = true
	cam.get_child(0).visible = true
	vhs.set_shader_parameter("danger", 0.0)
	_respawn()


func _win() -> void:
	st = St.WIN
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	lbl_big.text = "THOÁT KHỎI GA!"
	lbl_sub.text = "Số lần bị lộ: %d\nBấm ENTER để chơi lại" % caught_times
	lbl_msg.text = ""
	lbl_hint.text = ""


# ------------------------------------------------------------------ vong lap
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and st == St.PLAY and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.004
		pitch = clampf(pitch - e.relative.y * 0.004, -1.2, 1.0)
	elif e is InputEventMouseButton and e.pressed and st == St.PLAY:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			if st == St.TITLE:
				_start()
			elif st == St.SCARE and scare_t > 1.3:
				_end_scare()
			elif st == St.WIN:
				_respawn_from_start()


func _respawn_from_start() -> void:
	_start()


func _read_input() -> Dictionary:
	var k := func(code): return Input.is_physical_key_pressed(code)
	return {
		"fwd": float(k.call(KEY_W) or k.call(KEY_UP)) - float(k.call(KEY_S) or k.call(KEY_DOWN)),
		"side": float(k.call(KEY_D) or k.call(KEY_RIGHT)) - float(k.call(KEY_A) or k.call(KEY_LEFT)),
		"run": k.call(KEY_SHIFT), "down": k.call(KEY_C) or k.call(KEY_CTRL),
		"bow": k.call(KEY_Q), "breath": k.call(KEY_SPACE),
	}


func _process(delta: float) -> void:
	t += delta
	if test_mode == "--test":
		return
	if st == St.TITLE:
		for i in title_nodes.size():
			_animate(_limbs(title_nodes[i]), t * 1.4 + i, 0.0, 0.0)
	elif st == St.PLAY and test_mode == "":
		step(delta, _read_input())
	elif st == St.SCARE:
		_scare(delta)
	pulse = maxf(0.0, pulse - delta * 3.0)
	vhs.set_shader_parameter("pulse", pulse)


func _animate(l: Dictionary, phase: float, swing: float, bow: float) -> void:
	var s := sin(phase)
	l.LegL.rotation.x = s * 0.45 * swing
	l.LegR.rotation.x = -s * 0.45 * swing
	l.ArmL.rotation.x = -s * 0.35 * swing
	l.ArmR.rotation.x = s * 0.35 * swing
	l.Torso.rotation.x = -bow * 0.75 + sin(phase * 0.5) * 0.02
	l.Head.rotation.z = sin(phase * 0.37) * 0.06


## Mot buoc mo phong (dung chung cho choi that va tu kiem tra).
func step(delta: float, inp: Dictionary) -> void:
	breathing = inp.breath
	head_down = inp.down
	bowing = inp.bow
	var dir := Vector3(inp.side, 0, -inp.fwd)
	if breathing or bowing:
		dir = Vector3.ZERO
	moving = dir.length() > 0.1
	running = moving and inp.run and not head_down
	var speed := RUN if running else (WALK * 0.7 if head_down else WALK)
	vel = dir.normalized().rotated(Vector3.UP, yaw) * speed if moving else Vector3.ZERO
	pos += vel * delta
	# khong di xuyen qua quai va linh
	for c in crowd + guards:
		var d: Vector3 = pos - c.node.position
		d.y = 0
		if d.length() < 0.6 and d.length() > 0.001:
			pos += d.normalized() * (0.6 - d.length())
	pos.x = clampf(pos.x, -3.6, 3.6)
	pos.z = clampf(pos.z, -58.0, 4.0)

	_step_events(delta)
	_step_crowd(delta)
	_step_guards(delta)
	if st != St.PLAY:
		return
	_step_heart(delta)

	if checkpoint.z > CHECK_Z and pos.z < CHECK_Z:
		checkpoint = Vector3(0, 0, CHECK_Z)
		snd.tick.play()
	if pos.z < EXIT_Z:
		_win()
		return

	var bob := sin(t * (11.0 if running else 6.0)) * (0.05 if running else 0.025) * float(moving)
	var eye := 1.55 - (0.18 if head_down else 0.0) - (0.35 if bowing else 0.0)
	cam.position = pos + Vector3(0, eye + bob, 0)
	var look := pitch
	if head_down:
		look = minf(pitch, -0.6)
	elif bowing:
		look = -0.9
	cam.rotation = Vector3(look, yaw, 0)
	var up := 0.12 if bowing else 0.0
	hands_l.position.y = up + bob * 1.5 + (0.05 if breathing else 0.0)
	hands_r.position.y = up - bob * 1.5 + (0.05 if breathing else 0.0)
	_update_ui()


func _step_events(delta: float) -> void:
	if bow_left > 0.0:
		bow_left -= delta
	else:
		bow_timer -= delta
		if bow_timer <= 0.0 and count_left <= 0.0:
			bow_left = 3.2
			bow_timer = randf_range(12.0, 17.0)
			snd.chime.play()
	var counter_near := false
	for g in guards:
		if g.kind == "count" and absf(g.node.position.z - pos.z) < 11.0:
			counter_near = true
	if count_left > 0.0:
		count_left -= delta
	elif counter_near and bow_left <= 0.0:
		count_timer -= delta
		if count_timer <= 0.0:
			count_left = 5.0
			count_timer = 7.0
			snd.tick.play()


func _step_crowd(delta: float) -> void:
	var halt := bow_left > 0.0 or count_left > 0.0
	var bow := 1.0 if (bow_left > 0.0 and bow_left < 2.7) else 0.0
	for c in crowd:
		var n: Node3D = c.node
		var go := not halt
		# nhuong duong neu nguoi choi dung ngay truoc mat
		var ahead: Vector3 = pos - n.position
		if ahead.z < 0.0 and ahead.z > -0.9 and absf(ahead.x) < 0.5:
			go = false
		if go:
			n.position.z -= WALK * delta
			c.phase += delta * 5.0
		if n.position.z < EXIT_Z - 2.0:
			n.position.z += 58.0
		_animate(c.limbs, c.phase, 1.0 if go else 0.0, bow)


func neighbors() -> int:
	var n := 0
	for c in crowd:
		if Vector2(c.node.position.x - pos.x, c.node.position.z - pos.z).length() < 1.9:
			n += 1
	return n


## Quai dung chan giua linh va nguoi choi thi che duoc.
func _hidden(from: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(pos.x, pos.z)
	for c in crowd:
		var p := Vector2(c.node.position.x, c.node.position.z)
		if p.distance_to(b) < 0.5:
			continue
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_to(q) < 0.32 and q.distance_to(a) > 0.5:
			return true
	return false


func _step_guards(delta: float) -> void:
	var group := neighbors()
	for g in guards:
		var n: Node3D = g.node
		var to := pos - n.position
		to.y = 0
		var dist := to.length()
		var face: float
		var walking := 0.0
		if g.kind == "lamp":
			# di tuan ngang/doc quanh vi tri goc, quet den
			if count_left <= 0.0:
				n.position.z += g.dir * 0.7 * delta
				walking = 1.0
			if n.position.z > g.home.z + 4.0:
				g.dir = -1.0
			elif n.position.z < g.home.z - 4.0:
				g.dir = 1.0
			g.phase += delta * 4.0
			var inward := -signf(g.home.x)
			# rotation.y = 0 nhin ve -Z; PI nhin ve +Z (phia dong nguoi den)
			var base := PI if g.dir > 0.0 else 0.0
			var turn := (0.75 + 0.55 * sin(t * 0.8 + g.home.z)) * inward
			face = base + (turn if base > 1.0 else -turn)
		else:
			face = -PI / 2 + 0.35 * sin(t * 0.5)
			if count_left > 0.0:
				face = -PI / 2 + 1.1 * sin((5.0 - count_left) * 1.3)
		if g.sus > 45.0:
			face = atan2(-to.x, -to.z)
		n.rotation.y = lerp_angle(n.rotation.y, face, minf(1.0, delta * 5.0))
		_animate(g.limbs, g.phase, walking, 0.0)
		if g.kind == "lamp":
			g.limbs.ArmR.rotation.x = 1.15

		var forward := -n.global_transform.basis.z
		var reach := 9.0
		var cone := cos(deg_to_rad(36.0))
		var sees: bool = dist < reach and forward.dot(to.normalized()) > cone and not _hidden(n.position)
		if g.kind == "count" and count_left > 0.0:
			sees = dist < 11.0
		if dist < 1.1:
			sees = true
		g.sees = sees

		var rise := 0.0
		var why := ""
		var reasons: Array = []
		if sees:
			if running:
				reasons.append([45.0, "Quái không chạy."])
			if vel.z > 0.3:
				reasons.append([22.0, "Bạn đi ngược dòng."])
			if group == 0:
				reasons.append([15.0, "Bạn đi lẻ một mình."])
			var eye_dir := -cam.global_transform.basis.z
			var head := n.position + Vector3(0, 1.9, 0) - cam.position
			if not head_down and not bowing and dist < 9.0 and eye_dir.dot(head.normalized()) > 0.985:
				reasons.append([28.0, "Bạn nhìn thẳng vào mắt lính."])
			if heart > 128.0:
				reasons.append([12.0, "Tim bạn đập quá to."])
			if bow_left > 0.0 and bow_left < 2.0 and not bowing:
				reasons.append([45.0, "Bạn không cúi chào."])
			if g.kind == "count" and count_left > 0.0 and count_left < 4.0:
				if moving:
					reasons.append([55.0, "Bạn nhúc nhích lúc đang đếm."])
				if group == 0:
					reasons.append([40.0, "Bạn đứng lẻ ngoài hàng lúc đang đếm."])
			if dist < 1.1:
				reasons.append([60.0, "Bạn đụng vào lính."])
		var worst := 0.0
		for r in reasons:
			rise += r[0]
			if r[0] > worst:
				worst = r[0]
				why = r[1]
		if rise > 0.0:
			g.sus += rise * delta
			g.why = why
		else:
			var fall := 9.0
			if group > 0 and not moving:
				fall = 16.0
			if head_down:
				fall += 10.0
			g.sus -= fall * delta
		g.sus = clampf(g.sus, 0.0, 100.0)
		g.mark.text = "!" if g.sus > 55.0 else ("?" if g.sus > 18.0 else "")
		g.mark.modulate = Color(1, 0.2, 0.15) if g.sus > 55.0 else Color(1, 0.85, 0.2)
		if g.kind == "count":
			g.light.light_energy = 6.0 if count_left > 0.0 else 0.0
		if g.sus >= 100.0:
			_catch(g)
			return


func _step_heart(delta: float) -> void:
	var target := 70.0
	for g in guards:
		var d: float = g.node.position.distance_to(pos)
		target = maxf(target, 70.0 + g.sus * 0.8 + maxf(0.0, 7.0 - d) * 6.0)
	if running:
		target += 45.0
	if breathing:
		target -= 45.0
	heart = move_toward(heart, maxf(60.0, target), (34.0 if breathing else 18.0) * delta)
	beat_t -= delta
	if beat_t <= 0.0:
		beat_t = 60.0 / heart
		snd.beat.volume_db = lerpf(-20.0, 4.0, clampf((heart - 70.0) / 70.0, 0.0, 1.0))
		snd.beat.play()
		pulse = clampf((heart - 80.0) / 70.0, 0.0, 1.0)


func _update_ui() -> void:
	var top := 0.0
	for i in guards.size():
		var g = guards[i]
		top = maxf(top, g.sus)
		var show: bool = g.sus > 1.0 or g.node.position.distance_to(pos) < 12.0
		for node in bars[i]:
			node.visible = show
		bars[i][2].size.x = g.sus
		bars[i][2].color = Color(0.9, 0.8, 0.2).lerp(Color(0.95, 0.15, 0.1), g.sus / 100.0)
	vhs.set_shader_parameter("danger", top / 100.0)
	lbl_heart.text = "♥ %d" % int(heart)
	lbl_heart.modulate = Color(1, 0.35, 0.35) if heart > 128.0 else Color.WHITE
	if bow_left > 0.0:
		lbl_msg.text = "📢 LOA: CÚI CHÀO!  (giữ Q)"
		lbl_msg.modulate = Color(0.5, 1, 0.6) if bowing else Color(1, 0.9, 0.3)
	elif count_left > 0.0:
		lbl_msg.text = "ĐẾM ĐẦU! Đứng im cạnh quái khác"
		lbl_msg.modulate = Color(0.5, 1, 0.6) if (not moving and neighbors() > 0) else Color(1, 0.4, 0.3)
	else:
		lbl_msg.text = ""
	var n := neighbors()
	lbl_hint.text = "Cửa ra còn %d m  ·  %s" % [int(maxf(0.0, pos.z - EXIT_Z)), "Đang trong nhóm" if n > 0 else "ĐI LẺ!"]


# ------------------------------------------------------------------ tu kiem tra
func _snap(n: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://../shots/%s.png" % n)


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../shots"))
	await _snap("1_title")
	_start()
	var idle := {"fwd": 0.0, "side": 0.0, "run": false, "down": false, "bow": false, "breath": false}
	step(0.05, idle)
	await _snap("2_platform")
	pos = Vector3(0.3, 0, -8.0)
	yaw = 0.3
	for i in 20:
		step(0.05, idle)
	await _snap("3_guard")
	checkpoint = Vector3(0, 0, CHECK_Z)
	pos = Vector3(0.0, 0, -32.0)
	yaw = 0.55
	count_left = 3.0
	step(0.05, idle)
	await _snap("4_count")
	_catch(guards[0])
	_scare(0.6)
	await _snap("5_scare_lamp")
	_end_scare()
	_catch(guards[1])
	_scare(0.8)
	await _snap("6_scare_count")
	_end_scare()
	pos = Vector3(0, 0, -48.0)
	step(0.05, idle)
	await _snap("7_exit")
	get_tree().quit()


## Bot choi: di theo dong, cui chao khi loa keu, dung im luc dem. In ket qua.
func _test() -> void:
	for mode in ["can_than", "chay_au"]:
		var wins := 0
		var runs := 6
		for r in runs:
			seed(100 + r)
			_start()
			var time := 0.0
			while time < 150.0 and st == St.PLAY:
				var careful: bool = mode == "can_than"
				var inp := {"fwd": 1.0, "side": 0.0, "run": not careful, "down": careful, "bow": false, "breath": false}
				if careful:
					if bow_left > 0.0:
						inp.bow = true
					if count_left > 0.0 and neighbors() > 0:
						inp.fwd = 0.0
				step(0.05, inp)
				t += 0.05
				time += 0.05
			if st == St.WIN:
				wins += 1
			var why: String = scare_guard.get("why", "") if st == St.SCARE else ""
			print("%s #%d: %s sau %.0fs, z=%.0f %s" % [mode, r, St.keys()[st], time, pos.z, why])
			if st == St.SCARE:
				_end_scare()
		print("KET QUA %s: thang %d/%d" % [mode, wins, runs])
	get_tree().quit()
