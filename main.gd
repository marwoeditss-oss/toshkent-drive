extends Node3D
# 1-bosqich: sinov ko'chalari, bitta mashina, ekran tugmalari.

const BLOCK := 60.0
const ROAD := 14.0
const GRID := 4

var car: VehicleBody3D
var cam: Camera3D
var speed_label: Label
var buttons := {}
var touches := {}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 7
	_make_sky()
	_make_city()
	_make_car()
	cam = Camera3D.new()
	cam.position = Vector3(0, 4, -9)
	cam.far = 500.0
	add_child(cam)
	_make_ui()

func _mat(color: Color, rough := 0.9, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, solid := false) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	mesh.mesh = box
	mesh.position = pos
	parent.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		mesh.add_child(body)

func _make_sky() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.4, 0.55)
	sky_mat.sky_horizon_color = Color(0.95, 0.7, 0.55)
	sky_mat.ground_horizon_color = Color(0.7, 0.6, 0.6)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.65, 0.65)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-18, 35, 0)
	sun.light_color = Color(1.0, 0.8, 0.6)
	sun.shadow_enabled = true
	add_child(sun)

func _make_city() -> void:
	var half := GRID * BLOCK
	var size := half * 2.0 + BLOCK
	_box(self, Vector3(size, 1, size), Vector3(0, -0.5, 0), _mat(Color(0.86, 0.88, 0.92)), true)
	var asphalt := _mat(Color(0.09, 0.09, 0.11), 0.25)
	var paint := _mat(Color(0.9, 0.9, 0.9))
	for i in range(-GRID, GRID + 1):
		var p := i * BLOCK
		_box(self, Vector3(ROAD, 0.02, size), Vector3(p, 0.01, 0), asphalt)
		_box(self, Vector3(size, 0.02, ROAD), Vector3(0, 0.015, p), asphalt)
		var d := -half
		while d < half:
			if absf(d - roundf(d / BLOCK) * BLOCK) > ROAD / 2.0:
				_box(self, Vector3(0.2, 0.01, 3), Vector3(p, 0.03, d), paint)
				_box(self, Vector3(3, 0.01, 0.2), Vector3(d, 0.035, p), paint)
			d += 7.0
	var walls := [_mat(Color(0.35, 0.4, 0.5), 0.4), _mat(Color(0.75, 0.68, 0.6)), _mat(Color(0.2, 0.28, 0.35), 0.2)]
	var window_light := _mat(Color(1.0, 0.75, 0.4), 0.5, 1.5)
	for x in range(-GRID, GRID):
		for z in range(-GRID, GRID):
			for ox in [-11.0, 11.0]:
				for oz in [-11.0, 11.0]:
					var h := rng.randf_range(10, 45)
					var pos := Vector3((x + 0.5) * BLOCK + ox, h / 2.0, (z + 0.5) * BLOCK + oz)
					_box(self, Vector3(16, h, 16), pos, walls[rng.randi() % walls.size()], true)
					var y := 3.0
					while y < h - 2.0:
						_box(self, Vector3(16.1, 0.5, 12), Vector3(pos.x, y, pos.z), window_light)
						y += 5.0

func _make_car() -> void:
	car = VehicleBody3D.new()
	car.mass = 1400.0
	car.position = Vector3(-3.5, 1.0, -20)
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0, -0.1, 0)
	add_child(car)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 0.8, 4.4)
	col.shape = shape
	col.position.y = 0.45
	car.add_child(col)
	var paint := _mat(Color(0.05, 0.06, 0.08), 0.2)
	_box(car, Vector3(1.9, 0.6, 4.4), Vector3(0, 0.4, 0), paint)
	_box(car, Vector3(1.7, 0.55, 2.2), Vector3(0, 0.95, -0.3), paint)
	_box(car, Vector3(1.7, 0.1, 0.05), Vector3(0, 0.55, -2.22), _mat(Color(1, 0.05, 0.05), 0.3, 3.0))
	_box(car, Vector3(0.6, 0.18, 0.04), Vector3(0, 0.32, -2.22), _mat(Color.WHITE))
	var plate := Label3D.new()
	plate.text = "01 T 027 DA"
	plate.modulate = Color.BLACK
	plate.outline_size = 0
	plate.font_size = 48
	plate.pixel_size = 0.0018
	plate.position = Vector3(0, 0.32, -2.25)
	plate.rotation_degrees.y = 180
	car.add_child(plate)
	var tyre := _mat(Color(0.02, 0.02, 0.02))
	for x in [-0.95, 0.95]:
		for z in [1.45, -1.45]:
			var w := VehicleWheel3D.new()
			w.position = Vector3(x, 0.25, z)
			w.wheel_radius = 0.36
			w.wheel_rest_length = 0.15
			w.suspension_travel = 0.2
			w.suspension_stiffness = 40.0
			w.damping_compression = 2.0
			w.damping_relaxation = 2.5
			w.wheel_friction_slip = 2.2
			w.wheel_roll_influence = 0.2
			w.use_as_steering = z > 0
			w.use_as_traction = z < 0
			var mi := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.36
			cyl.bottom_radius = 0.36
			cyl.height = 0.25
			cyl.material = tyre
			mi.mesh = cyl
			mi.rotation_degrees.z = 90
			w.add_child(mi)
			car.add_child(w)

func _make_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	_button(root, "left", "<", Control.PRESET_BOTTOM_LEFT, Vector2(30, -190))
	_button(root, "right", ">", Control.PRESET_BOTTOM_LEFT, Vector2(210, -190))
	_button(root, "brake", "TORMOZ", Control.PRESET_BOTTOM_RIGHT, Vector2(-370, -190))
	_button(root, "gas", "GAZ", Control.PRESET_BOTTOM_RIGHT, Vector2(-190, -190))
	_button(root, "reset", "QAYTA", Control.PRESET_TOP_RIGHT, Vector2(-190, 30))
	speed_label = Label.new()
	speed_label.position = Vector2(30, 20)
	speed_label.add_theme_font_size_override("font_size", 48)
	root.add_child(speed_label)
	var credit := Label.new()
	credit.text = "Toshkent Drive - sinov versiyasi"
	credit.position = Vector2(30, 85)
	root.add_child(credit)

func _button(root: Control, id: String, text: String, preset: int, offset: Vector2) -> void:
	var b := Label.new()
	b.text = text
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 36)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.4)
	style.set_corner_radius_all(30)
	b.add_theme_stylebox_override("normal", style)
	root.add_child(b)
	b.set_anchors_preset(preset)
	b.offset_left = offset.x
	b.offset_top = offset.y
	b.offset_right = offset.x + 160
	b.offset_bottom = offset.y + 160
	buttons[id] = b

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
		else:
			touches.erase(event.index)
	elif event is InputEventScreenDrag:
		touches[event.index] = event.position

func _held(id: String) -> bool:
	var rect: Rect2 = buttons[id].get_global_rect()
	for p in touches.values():
		if rect.has_point(p):
			return true
	return false

func _physics_process(delta: float) -> void:
	var speed := car.linear_velocity.length() * 3.6
	var forward := car.linear_velocity.dot(car.global_transform.basis.z)
	var steer := 0.0
	if _held("left"):
		steer += 1.0
	if _held("right"):
		steer -= 1.0
	var limit := lerpf(0.55, 0.15, clampf(speed / 120.0, 0.0, 1.0))
	car.steering = move_toward(car.steering, steer * limit, 1.5 * delta)
	car.engine_force = 0.0
	car.brake = 0.0
	if _held("gas"):
		car.engine_force = 3500.0 if speed < 140.0 else 0.0
	elif _held("brake"):
		if forward > 1.0:
			car.brake = 40.0
		else:
			car.engine_force = -1800.0 if speed < 30.0 else 0.0
	else:
		car.brake = 4.0
	if _held("reset") or car.position.y < -10.0:
		car.global_transform = Transform3D(Basis(), Vector3(-3.5, 1.0, -20))
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
	speed_label.text = "%d km/soat" % roundi(speed)
	var back := car.global_transform.basis.z
	back.y = 0
	back = back.normalized()
	cam.position = cam.position.lerp(car.position - back * 8.0 + Vector3(0, 3.5, 0), 1.0 - exp(-6.0 * delta))
	cam.look_at(car.position + Vector3(0, 1.0, 0))
