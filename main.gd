extends Node3D

const World := preload("res://world.gd")
const CAR := preload("res://car/CarConcept.gltf")
const SAVE := "user://save.cfg"

const T := {
	"start": ["BOSHLASH", "СТАРТ", "START"],
	"mode0": ["Rejim: Erkin", "Режим: Свободный", "Mode: Free"],
	"mode1": ["Rejim: Qoidali", "Режим: По правилам", "Mode: Rules"],
	"settings": ["Sozlamalar", "Настройки", "Settings"],
	"garage": ["Garaj: rang", "Гараж: цвет", "Garage: paint"],
	"quit": ["Chiqish", "Выход", "Quit"],
	"back": ["Orqaga", "Назад", "Back"],
	"gfx": ["Grafika", "Графика", "Graphics"],
	"g0": ["Past", "Низкая", "Low"],
	"g1": ["O'rtacha", "Средняя", "Medium"],
	"g2": ["Yuqori", "Высокая", "High"],
	"fps": ["FPS chegarasi", "Лимит FPS", "FPS limit"],
	"showfps": ["FPS ko'rsatish", "Показывать FPS", "Show FPS"],
	"weather": ["Ob-havo", "Погода", "Weather"],
	"w0": ["Qishki oqshom", "Зимний вечер", "Winter evening"],
	"w1": ["Kunduz", "День", "Day"],
	"w2": ["Yomg'ir", "Дождь", "Rain"],
	"w3": ["Tun", "Ночь", "Night"],
	"volume": ["Ovoz", "Звук", "Sound"],
	"lang": ["Til: O'zbekcha", "Язык: Русский", "Language: English"],
	"gas": ["GAZ", "ГАЗ", "GAS"],
	"brake": ["TORMOZ", "ТОРМОЗ", "BRAKE"],
	"horn": ["SIGNAL", "СИГНАЛ", "HORN"],
	"cam": ["KAMERA", "КАМЕРА", "CAMERA"],
	"menu": ["MENYU", "МЕНЮ", "MENU"],
	"reset": ["QAYTA", "СБРОС", "RESET"],
	"kmh": ["km/soat", "км/ч", "km/h"],
	"sum": ["so'm", "сум", "UZS"],
	"pick": ["Yo'lovchini oling: sariq ustunga boring va to'xtang", "Заберите пассажира: остановитесь у жёлтого столба", "Pick up: stop at the yellow beam"],
	"drop": ["Manzil: yashil ustunga boring va to'xtang", "Доставьте: остановитесь у зелёного столба", "Drop off: stop at the green beam"],
	"paid": ["To'landi", "Оплачено", "Paid"],
	"red": ["Qizil chiroq! Jarima -50 000", "Красный свет! Штраф -50 000", "Red light! Fine -50 000"],
	"speeding": ["Tezlik 60 dan oshdi! Jarima -30 000", "Превышение 60! Штраф -30 000", "Over 60! Fine -30 000"],
	"damage": ["Shikast", "Урон", "Damage"],
}

var cfg := {"lang": 0, "gfx": 1, "fps": 60, "showfps": true, "weather": 0, "volume": true, "mode": 0, "color": 0, "money": 0, "rating": 5.0}
var world: World
var env: Environment
var sun: DirectionalLight3D
var car: VehicleBody3D
var body_paint: Array[BaseMaterial3D] = []
var cam: Camera3D
var cam_mode := 0
var eye := Vector3(0.36, 1.18, 0.0)
var glass: Array[Node] = []
var snow: CPUParticles3D
var spray: CPUParticles3D
var headlight: SpotLight3D
var signal_mats: Array[StandardMaterial3D] = []
var blink := 0
var blink_t := 0.0
var engine: AudioStreamPlayer
var horn: AudioStreamPlayer
var ui: CanvasLayer
var hud: Control
var menu: Control
var playing := false
var buttons := {}
var touches := {}
var info: Label
var fps_label: Label
var msg: Label
var toast: Label
var toast_t := 0.0
var minimap: Control
var traffic: Array = []
var target: MeshInstance3D
var target_pos := Vector3.ZERO
var carrying := false
var ride_time := 0.0
var ride_dist := 0.0
var damage := 0.0
var last_vel := Vector3.ZERO
var last_pos := Vector3.ZERO
var speed_cooldown := 0.0

const PAINTS := [Color(0.015, 0.018, 0.025), Color(0.85, 0.86, 0.88), Color(0.45, 0.02, 0.02), Color(0.02, 0.09, 0.3), Color(0.25, 0.27, 0.3)]

func tr_(k: String) -> String:
	return T[k][cfg.lang]

func _ready() -> void:
	var f := ConfigFile.new()
	if f.load(SAVE) == OK:
		for k in cfg:
			cfg[k] = f.get_value("s", k, cfg[k])
	world = World.new()
	add_child(world)
	world.build()
	_make_environment()
	_make_car()
	_make_traffic()
	_make_target()
	cam = Camera3D.new()
	cam.far = 420.0
	add_child(cam)
	engine = AudioStreamPlayer.new()
	engine.stream = _tone([60.0, 120.0, 180.0, 240.0], 0.1, true)
	add_child(engine)
	horn = AudioStreamPlayer.new()
	horn.stream = _tone([400.0, 500.0, 800.0], 0.5, false)
	add_child(horn)
	ui = CanvasLayer.new()
	add_child(ui)
	_apply_settings()
	_show_menu()
	if OS.get_environment("SHOT") != "":
		_screenshots(OS.get_environment("SHOT"))

func _save() -> void:
	var f := ConfigFile.new()
	for k in cfg:
		f.set_value("s", k, cfg[k])
	f.save(SAVE)

func _tone(freqs: Array, seconds: float, loop: bool) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * seconds)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := 0.0
		for j in freqs.size():
			v += sin(TAU * freqs[j] * i / rate) / (j + 1.0)
		data.encode_s16(i * 2, int(clampf(v * 0.4, -1, 1) * 12000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w

func _make_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_sky_affect = 0.25
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)

func _apply_settings() -> void:
	var w: int = cfg.weather
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sky.sky_top_color = [Color(0.22, 0.28, 0.46), Color(0.25, 0.48, 0.85), Color(0.25, 0.28, 0.33), Color(0.005, 0.008, 0.025)][w]
	sky.sky_horizon_color = [Color(1.0, 0.62, 0.42), Color(0.72, 0.82, 0.95), Color(0.52, 0.55, 0.6), Color(0.06, 0.07, 0.13)][w]
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = sky.sky_horizon_color * 0.4
	env.fog_light_color = sky.sky_horizon_color * 0.85
	env.fog_density = [0.005, 0.002, 0.009, 0.005][w]
	env.ambient_light_energy = [0.75, 1.0, 0.8, 0.9][w]
	sun.rotation_degrees = Vector3([-14.0, -45.0, -55.0, -40.0][w], [25.0, 40.0, 30.0, -30.0][w], 0)
	sun.light_color = [Color(1.0, 0.65, 0.4), Color(1.0, 0.96, 0.9), Color(0.65, 0.7, 0.8), Color(0.4, 0.5, 0.8)][w]
	sun.light_energy = [1.3, 1.2, 0.5, 0.15][w]
	var night: float = [1.4, 0.15, 0.9, 2.2][w]
	for m in world.walls:
		m.emission_energy_multiplier = night
	world.lamp_mat.emission_energy_multiplier = night * 2.5
	world.pool_mat.albedo_color = Color(1, 1, 1, 0.0 if w == 1 else 1.0)
	world.ground_mat.albedo_color = Color(0.4, 0.38, 0.36) if w == 2 else Color(0.82, 0.85, 0.92)
	headlight.visible = w != 1
	var q: int = cfg.gfx
	sun.shadow_enabled = q > 0
	env.glow_enabled = q > 0
	get_viewport().scaling_3d_scale = [0.6, 0.8, 1.0][q]
	get_viewport().msaa_3d = Viewport.MSAA_2X if q == 2 else Viewport.MSAA_DISABLED
	Engine.max_fps = cfg.fps
	snow.amount = [150, 500, 900][q]
	snow.emitting = w != 1
	var flake: QuadMesh = snow.mesh
	flake.size = Vector2(0.015, 0.4) if w == 2 else Vector2(0.05, 0.05)
	snow.gravity = Vector3(0, -18.0 if w == 2 else -1.2, 0)
	AudioServer.set_bus_mute(0, not cfg.volume)
	for m in body_paint:
		m.albedo_color = PAINTS[cfg.color]

func _bounds(node: Node, xf := Transform3D()) -> AABB:
	var out := AABB()
	if node is Node3D:
		xf = xf * node.transform
	if node is MeshInstance3D:
		out = xf * node.mesh.get_aabb()
	for c in node.get_children():
		var b := _bounds(c, xf)
		if b.size != Vector3.ZERO:
			out = b if out.size == Vector3.ZERO else out.merge(b)
	return out

# Modelni o'rtaga, oldini +Z ga qaratib beradi
func _car_model() -> Node3D:
	var model: Node3D = CAR.instantiate()
	var holder := Node3D.new()
	var turn := Node3D.new()
	var all := _bounds(model)
	var s := 4.6 / maxf(all.size.x, all.size.z)
	# modelning oldi allaqachon +Z tomonda
	turn.scale = Vector3.ONE * s
	model.position -= Vector3(all.get_center().x, all.position.y, all.get_center().z)
	turn.add_child(model)
	holder.add_child(turn)
	return holder

func _make_car() -> void:
	car = VehicleBody3D.new()
	car.mass = 1400.0
	car.position = Vector3(-3.5, 0.8, -30)
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0, 0.25, 0)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 0.8, 4.4)
	col.shape = shape
	col.position.y = 0.8
	car.add_child(col)
	var model := _car_model()
	var wheels := {}
	for n in ["WheelFrontL", "WheelFrontR", "WheelRearL", "WheelRearR"]:
		var node: Node3D = model.find_child(n, true, false)
		var xf := Transform3D()
		var p: Node = node.get_parent()
		while p != model:
			xf = p.transform * xf
			p = p.get_parent()
		var full := xf * node.transform
		# o'lcham g'ildirakning o'z o'qlarida o'lchanadi (burilgani hisobga kirmaydi)
		var local := _bounds(node, node.transform.affine_inverse())
		var k := full.basis.get_scale().x
		var radius := maxf(local.size.y, local.size.z) / 2.0 * k
		wheels[n] = [node, full, full * local.get_center(), radius]
	for n in wheels:
		var node: Node3D = wheels[n][0]
		var c: Vector3 = wheels[n][2]
		var radius: float = wheels[n][3]
		var wheel := VehicleWheel3D.new()
		wheel.wheel_radius = radius
		wheel.wheel_rest_length = 0.12
		wheel.suspension_travel = 0.18
		wheel.suspension_stiffness = 45.0
		wheel.damping_compression = 2.5
		wheel.damping_relaxation = 3.0
		wheel.wheel_roll_influence = 0.15
		wheel.wheel_friction_slip = 2.4
		wheel.position = c + Vector3(0, 0.1, 0)
		wheel.use_as_steering = c.z > 0
		wheel.use_as_traction = c.z < 0
		node.get_parent().remove_child(node)
		node.owner = null
		node.transform = Transform3D(Basis(), -c) * wheels[n][1]
		wheel.add_child(node)
		car.add_child(wheel)
	car.add_child(model)
	add_child(car)
	for n in wheels:
		print("WHEEL ", n, " ", wheels[n][2], " r=", wheels[n][3])
	# salon kamerasi rul o'rniga qarab joylashadi
	var rul: Node3D = model.find_child("InteriorSteeringWheel01", true, false)
	if rul:
		var xf := Transform3D()
		var n: Node = rul.get_parent()
		while n != car:
			xf = n.transform * xf
			n = n.get_parent()
		var c := _bounds(rul, xf).get_center()
		eye = Vector3(c.x, c.y + 0.27, c.z - 0.42)
	glass = model.find_children("*Window*", "", true, false) + model.find_children("BodyWindshield", "", true, false) + model.find_children("BodyRearwindow", "", true, false)
	for mi in car.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(i)
			if m is BaseMaterial3D and "paint" in m.resource_name.to_lower() and not m in body_paint:
				body_paint.append(m)
	var red := world.mat(Color(1, 0.03, 0.02), 0.3, 0.0, 2.5)
	for x in [-0.62, 0.62]:
		var tail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 0.04, 0.03)
		bm.material = red
		tail.mesh = bm
		tail.position = Vector3(x, 0.82, -2.27)
		car.add_child(tail)
		var sig := world.mat(Color(1, 0.55, 0.02), 0.3, 0.0, 0.0)
		sig.emission_enabled = true
		sig.emission = Color(1, 0.55, 0.02)
		signal_mats.append(sig)
		for z in [-2.28, 2.28]:
			var lamp := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.22, 0.07, 0.03)
			lm.material = sig
			lamp.mesh = lm
			# +X chap tomon
			lamp.position = Vector3(-x * 1.25, 0.68, z)
			car.add_child(lamp)
	var plate := Label3D.new()
	plate.text = " 01 T 027 DA "
	plate.modulate = Color.BLACK
	plate.outline_modulate = Color.WHITE
	plate.outline_size = 40
	plate.font_size = 40
	plate.pixel_size = 0.0022
	plate.position = Vector3(0, 0.6, -2.32)
	plate.rotation.y = PI
	car.add_child(plate)
	headlight = SpotLight3D.new()
	headlight.position = Vector3(0, 0.8, 2.3)
	headlight.rotation_degrees = Vector3(-6, 180, 0)
	headlight.spot_range = 28.0
	headlight.spot_angle = 32.0
	headlight.light_energy = 6.0
	headlight.light_color = Color(1.0, 0.93, 0.8)
	car.add_child(headlight)
	snow = _particles(500, 4.0, Vector3(25, 1, 25), Vector2(0.05, 0.05), Color(1, 1, 1, 0.8))
	add_child(snow)
	spray = _particles(90, 0.5, Vector3(0.9, 0.05, 0.1), Vector2(0.14, 0.14), Color(0.8, 0.82, 0.9, 0.12))
	spray.position = Vector3(0, 0.25, -2.2)
	spray.direction = Vector3(0, 0.4, -1)
	spray.initial_velocity_min = 2.0
	spray.initial_velocity_max = 5.0
	spray.gravity = Vector3(0, -3, 0)
	spray.local_coords = false
	car.add_child(spray)

func _particles(amount: int, life: float, area: Vector3, size: Vector2, color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = area
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	var dot := GradientTexture2D.new()
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	dot.gradient = g
	m.albedo_texture = dot
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	q.material = m
	p.mesh = q
	return p

func _make_traffic() -> void:
	# [o'q (true = shimol-janub), yo'l raqami, yo'nalish, boshlanish]
	for d in [[true, 0, 1.0, 10.0], [true, 0, -1.0, 45.0], [false, 0, 1.0, -90.0], [true, 1, -1.0, 100.0]]:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		var col := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(1.9, 1.1, 4.4)
		col.shape = s
		col.position.y = 0.75
		body.add_child(col)
		var model := _car_model()
		for n in model.find_children("Interior*", "", true, false) + model.find_children("Engine*", "", true, false):
			n.visible = false
		body.add_child(model)
		add_child(body)
		traffic.append({"body": body, "ns": d[0], "road": d[1] * World.BLOCK, "dir": d[2], "at": d[3], "v": 9.0})

func _move_traffic(delta: float) -> void:
	for c in traffic:
		var next := roundf((c.at + c.dir * 11.0) / World.BLOCK) * World.BLOCK
		var gap: float = (next - c.at) * c.dir
		var want := 9.0
		if gap > 9.0 and gap < 16.0 and world.state_of(c.ns) != "g" and absf(next) < World.HALF:
			want = 0.0
		var ahead: Vector3 = car.position - c.body.position
		var fwd := Vector3(0, 0, c.dir) if c.ns else Vector3(c.dir, 0, 0)
		if ahead.dot(fwd) > 0.0 and ahead.dot(fwd) < 10.0 and absf(ahead.dot(fwd.cross(Vector3.UP))) < 2.2:
			want = 0.0
		c.v = move_toward(c.v, want, 12.0 * delta)
		c.at = wrapf(c.at + c.dir * c.v * delta, -World.HALF, World.HALF)
		var lane: float = c.road + (-3.5 if c.ns else 3.5) * c.dir
		c.body.position = Vector3(lane, 0, c.at) if c.ns else Vector3(c.at, 0, lane)
		c.body.rotation.y = (0.0 if c.dir > 0 else PI) if c.ns else c.dir * PI / 2

func _make_target() -> void:
	target = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.6
	c.bottom_radius = 1.6
	c.height = 30.0
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	c.material = m
	target.mesh = c
	add_child(target)
	_new_target()

func _new_target() -> void:
	var road := randi_range(-World.GRID + 1, World.GRID - 1) * World.BLOCK
	var at := (randi_range(-World.GRID, World.GRID - 1) + 0.5) * World.BLOCK
	var side := -5.0 if randf() < 0.5 else 5.0
	target_pos = Vector3(road + side, 0, at) if randf() < 0.5 else Vector3(at, 0, road + side)
	if target_pos.distance_to(car.position) < 50.0:
		_new_target()
		return
	target.position = target_pos + Vector3(0, 15, 0)
	var m: StandardMaterial3D = target.mesh.material
	m.albedo_color = Color(0.2, 1, 0.4, 0.22) if carrying else Color(1, 0.8, 0.1, 0.22)
	ride_dist = car.position.distance_to(target_pos)

func _say(text: String) -> void:
	if toast:
		toast.text = text
		toast_t = 3.5

func _pay(amount: int) -> void:
	cfg.money = maxi(0, cfg.money + amount)
	_save()

func _taxi(delta: float, speed: float) -> void:
	ride_time += delta
	if Vector2(car.position.x - target_pos.x, car.position.z - target_pos.z).length() < 5.0 and speed < 3.0:
		if carrying:
			var quick := ride_time < ride_dist / 8.0 + 10.0
			var stars := 5.0 - damage / 25.0 - (0.0 if quick else 1.0)
			cfg.rating = clampf(cfg.rating * 0.8 + stars * 0.2, 1.0, 5.0)
			var fare := 5000 + int(ride_dist) * 100
			var tip := 5000 if stars > 4.5 else 0
			_pay(fare + tip)
			_say("%s: %d %s  (+%d)" % [tr_("paid"), fare, tr_("sum"), tip])
		carrying = not carrying
		ride_time = 0.0
		_new_target()

func _rules(delta: float, speed: float) -> void:
	speed_cooldown -= delta
	if cfg.mode == 0:
		return
	if speed > 62.0 and speed_cooldown <= 0.0:
		speed_cooldown = 10.0
		_pay(-30000)
		_say(tr_("speeding"))
	for axis in [2, 0]:
		var across := 0 if axis == 2 else 2
		var dir := signf(car.position[axis] - last_pos[axis])
		var node := roundf((last_pos[axis] + dir * 9.0) / World.BLOCK) * World.BLOCK
		var line := node - dir * 9.0
		var on_road := absf(car.position[across] - roundf(car.position[across] / World.BLOCK) * World.BLOCK) < World.ROAD / 2.0
		if on_road and absf(node) < World.HALF and (last_pos[axis] - line) * dir < 0.0 and (car.position[axis] - line) * dir >= 0.0:
			if world.state_of(axis == 2) == "r":
				_pay(-50000)
				_say(tr_("red"))

func _physics_process(delta: float) -> void:
	_move_traffic(delta)
	if not playing:
		car.brake = 30.0
		return
	var speed := car.linear_velocity.length() * 3.6
	var forward := car.linear_velocity.dot(car.global_transform.basis.z)
	var steer := 0.0
	if _held("left"):
		steer += 1.0
	if _held("right"):
		steer -= 1.0
	var limit := lerpf(0.55, 0.13, clampf(speed / 110.0, 0.0, 1.0))
	car.steering = move_toward(car.steering, steer * limit, 1.4 * delta)
	car.engine_force = 0.0
	car.brake = 0.0
	var power := 1.0 - damage / 160.0
	if _held("gas") or OS.get_environment("SHOT") != "":
		car.engine_force = 3800.0 * power if speed < 150.0 else 0.0
	elif _held("brake"):
		if forward > 1.0:
			car.brake = 35.0
		else:
			car.engine_force = -2000.0 if speed < 30.0 else 0.0
	else:
		car.brake = 3.0
	var grip: float = [2.0, 3.2, 2.3, 2.0][cfg.weather]
	for w in car.get_children():
		if w is VehicleWheel3D:
			w.wheel_friction_slip = grip
	if (last_vel - car.linear_velocity).length() > 3.0:
		damage = minf(100.0, damage + (last_vel - car.linear_velocity).length() * 2.0)
	last_vel = car.linear_velocity
	_rules(delta, speed)
	_taxi(delta, speed)
	last_pos = car.position
	if car.position.y < -5.0 or absf(car.position.x) > World.HALF + 25.0 or absf(car.position.z) > World.HALF + 25.0:
		_reset_car()
	spray.emitting = speed > 12.0
	engine.pitch_scale = 0.8 + fmod(speed, 45.0) / 45.0 * 0.9 + speed / 150.0
	info.text = "%d %s\n%d %s  ★%.1f\n%s %d%%" % [roundi(speed), tr_("kmh"), cfg.money, tr_("sum"), cfg.rating, tr_("damage"), int(damage)]

func _reset_car() -> void:
	var road := roundf(car.position.x / World.BLOCK)
	road = clampf(road, -World.GRID, World.GRID)
	var z := clampf(car.position.z, -World.HALF + 5.0, World.HALF - 5.0)
	car.global_transform = Transform3D(Basis(), Vector3(road * World.BLOCK - 3.5, 0.8, z))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	last_vel = Vector3.ZERO
	last_pos = car.position
	damage = 0.0

func _process(delta: float) -> void:
	var b := car.global_transform
	var fwd := b.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var p := b.origin
	cam.fov = 58.0
	if not playing:
		var a := Time.get_ticks_msec() / 9000.0
		cam.position = p + Vector3(sin(a + 2.4) * 6.5, 1.8, cos(a + 2.4) * 6.5)
		cam.look_at(p + Vector3(0, 0.8, 0))
	elif cam_mode == 0:
		cam.position = cam.position.lerp(p - fwd * 5.8 + Vector3(0, 2.1, 0), 1.0 - exp(-8.0 * delta))
		cam.look_at(p + fwd * 3.0 + Vector3(0, 0.9, 0))
	elif cam_mode == 1:
		cam.fov = 68.0
		cam.position = b * eye
		cam.look_at(b * (eye + Vector3(0, -0.22, 4.0)))
	elif cam_mode == 2:
		cam.position = b * Vector3(0, 1.35, 0.9)
		cam.look_at(b * Vector3(0, 0.9, 8.0))
	else:
		var a := Time.get_ticks_msec() / 5000.0
		cam.position = p + Vector3(sin(a) * 7.0, 1.6 + sin(a * 0.7), cos(a) * 7.0)
		cam.look_at(p + Vector3(0, 0.8, 0))
	cam.near = 0.08 if cam_mode == 1 else 0.3
	for n in glass:
		n.visible = not (playing and cam_mode == 1)
	snow.position = cam.position + Vector3(0, 7, 0) - cam.global_transform.basis.z * 12.0
	blink_t += delta
	var on := fmod(blink_t, 0.8) < 0.4
	# signal_mats[0] o'ng, [1] chap
	signal_mats[1].emission_energy_multiplier = 4.0 if on and blink == -1 else 0.0
	signal_mats[0].emission_energy_multiplier = 4.0 if on and blink == 1 else 0.0
	if playing:
		toast_t -= delta
		toast.visible = toast_t > 0.0
		msg.text = tr_("drop") if carrying else tr_("pick")
		fps_label.visible = cfg.showfps
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()
		minimap.queue_redraw()

# ---------- interfeys ----------

func _style(alpha: float, radius := 24) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.05, 0.08, alpha)
	s.set_corner_radius_all(radius)
	s.set_border_width_all(2)
	s.border_color = Color(1, 1, 1, 0.22)
	s.set_content_margin_all(10)
	return s

func _clear_ui() -> void:
	for c in ui.get_children():
		c.queue_free()
	buttons.clear()
	touches.clear()
	toast = null

func _panel(title: String) -> VBoxContainer:
	_clear_ui()
	playing = false
	engine.stop()
	var v := VBoxContainer.new()
	v.position = Vector2(60, 30)
	v.custom_minimum_size = Vector2(460, 0)
	v.add_theme_constant_override("separation", 10)
	ui.add_child(v)
	var head := Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 52)
	head.add_theme_constant_override("outline_size", 10)
	head.add_theme_color_override("font_outline_color", Color.BLACK)
	v.add_child(head)
	return v

func _item(v: VBoxContainer, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 62
	b.add_theme_font_size_override("font_size", 28)
	for s in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s, _style(0.85 if s == "pressed" else 0.65, 16))
	b.pressed.connect(action)
	v.add_child(b)

func _cycle(key: String, values: Array, again: Callable) -> void:
	cfg[key] = values[(values.find(cfg[key]) + 1) % values.size()]
	_save()
	_apply_settings()
	again.call()

func _show_menu() -> void:
	var v := _panel("TOSHKENT DRIVE")
	_item(v, tr_("start"), _start)
	_item(v, tr_("mode%d" % cfg.mode), _cycle.bind("mode", [0, 1], _show_menu))
	_item(v, tr_("garage"), _cycle.bind("color", [0, 1, 2, 3, 4], _show_menu))
	_item(v, tr_("settings"), _show_settings)
	_item(v, tr_("lang"), _cycle.bind("lang", [0, 1, 2], _show_menu))
	_item(v, tr_("quit"), get_tree().quit)
	var credit := Label.new()
	credit.text = "Car Concept 3D model: Khronos glTF Sample Assets, CC BY 4.0"
	credit.position = Vector2(60, 680)
	ui.add_child(credit)

func _show_settings() -> void:
	var v := _panel(tr_("settings"))
	var yes := ["—", "✓"]
	_item(v, "%s: %s" % [tr_("gfx"), tr_("g%d" % cfg.gfx)], _cycle.bind("gfx", [0, 1, 2], _show_settings))
	_item(v, "%s: %d" % [tr_("fps"), cfg.fps], _cycle.bind("fps", [30, 45, 60], _show_settings))
	_item(v, "%s: %s" % [tr_("showfps"), yes[int(cfg.showfps)]], _cycle.bind("showfps", [true, false], _show_settings))
	_item(v, "%s: %s" % [tr_("weather"), tr_("w%d" % cfg.weather)], _cycle.bind("weather", [0, 1, 2, 3], _show_settings))
	_item(v, "%s: %s" % [tr_("volume"), yes[int(cfg.volume)]], _cycle.bind("volume", [true, false], _show_settings))
	_item(v, tr_("back"), _show_menu)

func _label(parent: Control, size: int, preset: int, x: float, y: float, w: float) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.set_anchors_preset(preset)
	l.offset_left = x
	l.offset_right = x + w
	l.offset_top = y
	l.offset_bottom = y + size * 1.4
	return l

func _touch_button(id: String, text: String, preset: int, x: float, y: float, w: float, h: float, font := 28) -> void:
	var b := _label(hud, font, preset, x, y, w)
	b.text = text
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.offset_bottom = y + h
	b.add_theme_stylebox_override("normal", _style(0.4, int(minf(w, h) / 2)))
	buttons[id] = b

func _start() -> void:
	_clear_ui()
	playing = true
	engine.play()
	last_pos = car.position
	last_vel = car.linear_velocity
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var BL := Control.PRESET_BOTTOM_LEFT
	var BR := Control.PRESET_BOTTOM_RIGHT
	var TR := Control.PRESET_TOP_RIGHT
	_touch_button("left", "◀", BL, 30, -190, 160, 160, 56)
	_touch_button("right", "▶", BL, 210, -190, 160, 160, 56)
	_touch_button("sig_l", "⬅", BL, 70, -280, 80, 70)
	_touch_button("sig_r", "➡", BL, 250, -280, 80, 70)
	_touch_button("brake", tr_("brake"), BR, -370, -190, 160, 160)
	_touch_button("gas", tr_("gas"), BR, -190, -210, 160, 180, 40)
	_touch_button("horn", tr_("horn"), BR, -190, -310, 160, 80, 24)
	_touch_button("menu", tr_("menu"), TR, -180, 20, 150, 70, 24)
	_touch_button("cam", tr_("cam"), TR, -180, 105, 150, 70, 24)
	_touch_button("reset", tr_("reset"), TR, -180, 190, 150, 70, 24)
	info = _label(hud, 34, Control.PRESET_TOP_LEFT, 250, 20, 500)
	info.offset_bottom = 180
	fps_label = _label(hud, 20, Control.PRESET_TOP_LEFT, 30, 245, 160)
	msg = _label(hud, 22, Control.PRESET_CENTER_BOTTOM, -250, -50, 500)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD
	msg.offset_top = -90
	toast = _label(hud, 34, Control.PRESET_CENTER_TOP, -450, 230, 900)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.visible = false
	minimap = Control.new()
	minimap.position = Vector2(30, 30)
	minimap.size = Vector2(200, 200)
	minimap.clip_contents = true
	minimap.draw.connect(_draw_map)
	hud.add_child(minimap)

func _draw_map() -> void:
	var mid := Vector2(100, 100)
	var k := 0.9
	var here := Vector2(car.position.x, car.position.z)
	# harakat yo'nalishi yuqoriga
	var ang := -PI / 2 - Vector2(car.global_transform.basis.z.x, car.global_transform.basis.z.z).angle()
	var to := func(w: Vector2) -> Vector2: return mid + (w - here).rotated(ang) * k
	minimap.draw_rect(Rect2(0, 0, 200, 200), Color(0, 0, 0, 0.55))
	for i in range(-World.GRID, World.GRID + 1):
		var p := i * World.BLOCK
		minimap.draw_line(to.call(Vector2(p, -World.HALF)), to.call(Vector2(p, World.HALF)), Color(0.55, 0.57, 0.62), 9.0)
		minimap.draw_line(to.call(Vector2(-World.HALF, p)), to.call(Vector2(World.HALF, p)), Color(0.55, 0.57, 0.62), 9.0)
	var t: Vector2 = to.call(Vector2(target_pos.x, target_pos.z))
	minimap.draw_circle(t.clamp(Vector2(10, 10), Vector2(190, 190)), 8.0, Color.GREEN if carrying else Color.YELLOW)
	minimap.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -11), mid + Vector2(8, 9), mid + Vector2(-8, 9)]), Color(1, 0.3, 0.2))

func _input(event: InputEvent) -> void:
	if not playing:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
			_tap(event.position)
		else:
			touches.erase(event.index)
	elif event is InputEventScreenDrag:
		touches[event.index] = event.position

func _tap(pos: Vector2) -> void:
	for id in buttons:
		if not buttons[id].get_global_rect().has_point(pos):
			continue
		match id:
			"menu":
				_show_menu.call_deferred()
			"cam":
				cam_mode = (cam_mode + 1) % 4
			"reset":
				_reset_car()
			"horn":
				horn.play()
			"sig_l":
				blink = 0 if blink == -1 else -1
			"sig_r":
				blink = 0 if blink == 1 else 1

func _held(id: String) -> bool:
	if not buttons.has(id):
		return false
	var rect: Rect2 = buttons[id].get_global_rect()
	for p in touches.values():
		if rect.has_point(p):
			return true
	return false

# Bulutda o'yinni suratga olish (faqat tekshiruv uchun)
func _shot(dir: String, name: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, name], 0.88)

func _screenshots(dir: String) -> void:
	cfg.gfx = 2
	cfg.weather = 0
	cfg.lang = 0
	_apply_settings()
	_show_menu()
	await _shot(dir, "1_menu", 30)
	_start()
	await _shot(dir, "2_drive", 90)
	cam_mode = 1
	await _shot(dir, "3_inside", 10)
	cam_mode = 0
	cfg.weather = 3
	_apply_settings()
	await _shot(dir, "4_night", 30)
	cfg.weather = 1
	_apply_settings()
	await _shot(dir, "5_day", 30)
	get_tree().quit()
