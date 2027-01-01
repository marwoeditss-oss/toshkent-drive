extends Node3D
# Shahar: yo'llar, binolar, daraxtlar, chiroqlar, svetoforlar.

const BLOCK := 60.0
const ROAD := 14.0
const GRID := 3
const HALF := GRID * BLOCK

var rng := RandomNumberGenerator.new()
var asphalt: StandardMaterial3D
var ground_mat: StandardMaterial3D
var walls: Array[StandardMaterial3D] = []
var lamp_mat: StandardMaterial3D
var pool_mat: StandardMaterial3D
var lights := {}
var clock := 0.0
var batches := {}

func mat(color: Color, rough := 0.8, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

func _noise(freq: float, normal := false, ramp: Gradient = null) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	var t := NoiseTexture2D.new()
	t.noise = n
	t.seamless = true
	t.as_normal_map = normal
	t.bump_strength = 4.0
	t.color_ramp = ramp
	return t

func _tri(m: StandardMaterial3D, meters: float) -> void:
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / meters

func _facade(base: Color, glass: Color) -> StandardMaterial3D:
	var alb := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var emi := Image.create(128, 128, false, Image.FORMAT_RGB8)
	alb.fill(base)
	emi.fill(Color.BLACK)
	for x in 8:
		for y in 8:
			var r := Rect2i(x * 16 + 3, y * 16 + 3, 10, 10)
			alb.fill_rect(r, glass)
			if rng.randf() < 0.3:
				var warm := Color(1.0, rng.randf_range(0.6, 0.85), 0.4)
				alb.fill_rect(r, warm)
				emi.fill_rect(r, warm)
	alb.generate_mipmaps()
	emi.generate_mipmaps()
	var m := mat(Color.WHITE, 0.35, 0.2)
	m.albedo_texture = ImageTexture.create_from_image(alb)
	m.emission_enabled = true
	m.emission = Color.BLACK
	m.emission_texture = ImageTexture.create_from_image(emi)
	_tri(m, 24.0)
	return m

func box(size: Vector3, pos: Vector3, m: Material, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	mi.mesh = b
	mi.position = pos
	add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		col.shape = s
		body.add_child(col)
		mi.add_child(body)
	return mi

func _add(mesh: Mesh, xf: Transform3D) -> void:
	if not batches.has(mesh):
		batches[mesh] = []
	batches[mesh].append(xf)

func _flush() -> void:
	for mesh in batches:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		var list: Array = batches[mesh]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		add_child(n)

func _cyl(top: float, bottom: float, h: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c

func _part(target: ArrayMesh, src: Mesh, xf: Transform3D, m: Material) -> void:
	var st := SurfaceTool.new()
	st.append_from(src, 0, xf)
	st.set_material(m)
	st.commit(target)

func _pine() -> ArrayMesh:
	var a := ArrayMesh.new()
	var green := mat(Color(0.07, 0.17, 0.12), 1.0)
	var snow := mat(Color(0.85, 0.88, 0.93), 0.9)
	_part(a, _cyl(0.15, 0.22, 1.5), Transform3D(Basis(), Vector3(0, 0.75, 0)), mat(Color(0.2, 0.13, 0.08)))
	for i in 5:
		var r := 2.0 - i * 0.32
		var y := 1.6 + i * 0.95
		_part(a, _cyl(0.0, r, 1.5, 9), Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(0, y, 0)), green)
		_part(a, _cyl(0.0, r * 0.62, 0.8, 9), Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(0, y + 0.4, 0)), snow)
	return a

func build() -> void:
	rng.seed = 11
	var size := HALF * 2.0 + BLOCK
	var wet := Gradient.new()
	wet.offsets = PackedFloat32Array([0.38, 0.62])
	wet.colors = PackedColorArray([Color(0.06, 0.06, 0.06), Color(0.65, 0.65, 0.65)])
	asphalt = mat(Color(0.07, 0.072, 0.08), 1.0, 0.25)
	asphalt.roughness_texture = _noise(0.012, false, wet)
	asphalt.normal_enabled = true
	asphalt.normal_texture = _noise(0.12, true)
	asphalt.normal_scale = 0.04
	_tri(asphalt, 12.0)
	ground_mat = mat(Color(0.82, 0.85, 0.92), 0.85)
	ground_mat.normal_enabled = true
	ground_mat.normal_texture = _noise(0.03, true)
	ground_mat.normal_scale = 0.35
	_tri(ground_mat, 9.0)
	box(Vector3(size, 1, size), Vector3(0, -0.5, 0), ground_mat, true)

	var paint := BoxMesh.new()
	paint.size = Vector3(0.18, 0.012, 3.0)
	paint.material = mat(Color(0.8, 0.8, 0.78), 0.4)
	for i in range(-GRID, GRID + 1):
		var p := i * BLOCK
		box(Vector3(ROAD, 0.02, size), Vector3(p, 0.01, 0), asphalt)
		box(Vector3(size, 0.02, ROAD), Vector3(0, 0.014, p), asphalt)
		var d := -HALF
		while d < HALF:
			if absf(d - roundf(d / BLOCK) * BLOCK) > ROAD:
				_add(paint, Transform3D(Basis(), Vector3(p, 0.03, d)))
				_add(paint, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(d, 0.034, p)))
			d += 6.5

	walls = [_facade(Color(0.55, 0.5, 0.46), Color(0.16, 0.2, 0.27)),
		_facade(Color(0.2, 0.26, 0.34), Color(0.32, 0.46, 0.6)),
		_facade(Color(0.72, 0.7, 0.68), Color(0.2, 0.22, 0.25)),
		_facade(Color(0.42, 0.2, 0.14), Color(0.15, 0.17, 0.2)),
		_facade(Color(0.1, 0.22, 0.2), Color(0.2, 0.45, 0.4))]
	var snowcap := mat(Color(0.88, 0.9, 0.95), 0.9)
	var shop := _facade(Color(0.06, 0.06, 0.07), Color(0.42, 0.3, 0.2))
	shop.uv1_scale = Vector3.ONE / 12.0
	walls.append(shop)
	var pine := _pine()
	var pole := _cyl(0.08, 0.12, 7.0, 8)
	pole.material = mat(Color(0.08, 0.09, 0.1), 0.4, 0.7)
	var arm := BoxMesh.new()
	arm.size = Vector3(1.8, 0.1, 0.1)
	arm.material = pole.material
	var head := BoxMesh.new()
	head.size = Vector3(0.6, 0.15, 0.35)
	lamp_mat = mat(Color(1.0, 0.82, 0.55), 0.5, 0.0, 3.0)
	head.material = lamp_mat
	var bank := SphereMesh.new()
	bank.radius = 1.0
	bank.height = 2.0
	bank.radial_segments = 10
	bank.rings = 5
	bank.material = ground_mat
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 0.75, 0.45, 0.35), Color(1, 0.75, 0.45, 0)])
	grad.gradient = g
	pool_mat = StandardMaterial3D.new()
	pool_mat.albedo_texture = grad
	pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var pool := PlaneMesh.new()
	pool.size = Vector2(11, 11)
	pool.material = pool_mat

	# yo'l chetidagi chiroqlar, qor uyumlari va daraxtlar
	for i in range(-GRID, GRID + 1):
		for axis in 2:
			var basis := Basis(Vector3.UP, axis * PI / 2)
			for side in [-1.0, 1.0]:
				var d := -HALF
				while d < HALF:
					d += 4.0
					if absf(d - roundf(d / BLOCK) * BLOCK) < ROAD / 2.0 + 3.0:
						continue
					var at := Vector3(i * BLOCK, 0, i * BLOCK)
					var off: Vector3 = basis * Vector3(side * (ROAD / 2.0 + 0.5), 0, 0)
					var along: Vector3 = basis * Vector3(0, 0, d)
					var base := along + Vector3(at.x if axis == 0 else 0.0, 0, at.z if axis == 1 else 0.0)
					_add(bank, Transform3D(basis * Basis.from_scale(Vector3(rng.randf_range(0.5, 0.9), rng.randf_range(0.18, 0.35), 2.6)), base + off))
					if int(roundf(d)) % 24 == 0:
						_add(pole, Transform3D(basis, base + off * 1.15 + Vector3(0, 3.5, 0)))
						_add(arm, Transform3D(basis, base + off * 0.95 + Vector3(0, 7.0, 0)))
						_add(head, Transform3D(basis, base + off * 0.75 + Vector3(0, 6.95, 0)))
						_add(pool, Transform3D(Basis(), base + off * 0.6 + Vector3(0, 0.05, 0)))
					elif int(roundf(d)) % 12 == 4:
						var s := rng.randf_range(0.8, 1.35)
						_add(pine, Transform3D(Basis().scaled(Vector3.ONE * s), base + off * 1.45))

	# binolar: qavatli, pastida yoritilgan do'konlar
	for x in range(-GRID, GRID):
		for z in range(-GRID, GRID):
			for ox in [-11.5, 11.5]:
				for oz in [-11.5, 11.5]:
					var tall := rng.randf() < 0.2
					var h := rng.randf_range(48, 80) if tall else rng.randf_range(14, 32)
					var w := rng.randf_range(13, 17)
					var c := Vector3((x + 0.5) * BLOCK + ox, 0, (z + 0.5) * BLOCK + oz)
					var m := walls[rng.randi() % 5]
					box(Vector3(w, h, w), c + Vector3(0, h / 2.0, 0), m, true)
					box(Vector3(w + 0.6, 0.5, w + 0.6), c + Vector3(0, h + 0.25, 0), snowcap)
					box(Vector3(w + 0.1, 2.6, w + 0.1), c + Vector3(0, 1.5, 0), shop)
					box(Vector3(w + 1.0, 0.4, w + 1.0), c + Vector3(0, 3.1, 0), pole.material)
					if tall:
						box(Vector3(w * 0.6, 9, w * 0.6), c + Vector3(0, h + 4.5, 0), m)
						box(Vector3(0.3, 10, 0.3), c + Vector3(0, h + 14, 0), pole.material)

	# svetoforlar
	for k in ["ns_r", "ns_y", "ns_g", "ew_r", "ew_y", "ew_g"]:
		var col := Color(1, 0.1, 0.05) if k.ends_with("r") else (Color(1, 0.7, 0.05) if k.ends_with("y") else Color(0.1, 1, 0.35))
		lights[k] = mat(col, 0.4, 0.0, 0.0)
		lights[k].emission_enabled = true
		lights[k].emission = col
	for i in range(-GRID + 1, GRID):
		for j in range(-GRID + 1, GRID):
			for c in [[-1, -1, "ns"], [1, 1, "ns"], [-1, 1, "ew"], [1, -1, "ew"]]:
				var at := Vector3(i * BLOCK + c[0] * 7.6, 0, j * BLOCK + c[1] * 7.6)
				_add(pole, Transform3D(Basis().scaled(Vector3(1, 0.65, 1)), at + Vector3(0, 2.3, 0)))
				box(Vector3(0.45, 1.25, 0.45), at + Vector3(0, 5.0, 0), pole.material)
				var n := 0
				for state in ["_r", "_y", "_g"]:
					var lamp := box(Vector3(0.5, 0.28, 0.5), at + Vector3(0, 5.38 - n * 0.38, 0), lights[c[2] + state])
					lamp.visibility_range_end = 150.0
					n += 1
	_flush()

# "g" yashil, "y" sariq, "r" qizil
func state_of(ns: bool) -> String:
	var t := fmod(clock + (0.0 if ns else 9.0), 18.0)
	if t < 7.0:
		return "g"
	return "y" if t < 9.0 else "r"

func _process(delta: float) -> void:
	clock += delta
	for axis in ["ns", "ew"]:
		var s := state_of(axis == "ns")
		for k in ["r", "y", "g"]:
			var m: StandardMaterial3D = lights[axis + "_" + k]
			m.emission_energy_multiplier = 4.0 if k == s else 0.0
			m.albedo_color.a = 1.0
			m.albedo_color = m.emission if k == s else m.emission * 0.12
