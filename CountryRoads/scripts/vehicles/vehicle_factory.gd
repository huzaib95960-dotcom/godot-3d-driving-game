class_name VehicleFactory
## Builds complete VehicleBody3D vehicles procedurally from VehicleDefs data.
## Every vehicle gets a shaped chassis, cabin/glass, lights, bumpers and four
## properly tuned VehicleWheel3D nodes, so no external model files are needed.

static var _shared_mats := {}


static func _mat(key: String, color: Color, metallic: float = 0.2, rough: float = 0.45, emissive: float = 0.0) -> StandardMaterial3D:
	var cache_key := "%s|%s|%s|%s|%.2f" % [key, color, metallic, rough, emissive]
	if _shared_mats.has(cache_key):
		return _shared_mats[cache_key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	_shared_mats[cache_key] = m
	return m


static func create(id: String) -> VehicleBody3D:
	var def := VehicleDefs.get_def(id)
	var body := VehicleBody3D.new()
	body.name = "Vehicle_%s" % id
	body.mass = def.mass
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector3(0, -0.15, 0)
	body.linear_damp = 0.05
	body.angular_damp = 1.2

	var w: float = def.dims.x
	var h: float = def.dims.y
	var l: float = def.dims.z
	var paint := _mat("paint_" + id, def.body_color, 0.55, 0.35)
	var glass := _mat("glass", Color(0.12, 0.16, 0.2, 0.85), 0.6, 0.15)
	var trim := _mat("trim", Color(0.16, 0.16, 0.17), 0.5, 0.5)
	var chrome := _mat("chrome", Color(0.75, 0.77, 0.8), 0.9, 0.2)
	var headlight := _mat("headlight", Color(1.0, 0.97, 0.85), 0.3, 0.2, 1.6)
	var taillight := _mat("taillight", Color(0.9, 0.08, 0.05), 0.3, 0.2, 1.2)

	var parts := Node3D.new()
	parts.name = "Visuals"
	body.add_child(parts)

	var half_h := h * 0.5
	var body_y := 0.0

	_add_box(parts, Vector3(w, h, l), Vector3(0, body_y, 0), paint)

	var style: String = def.style
	var cabin_len: float = def.cabin_len
	var cabin_h: float = h * 0.72
	var cabin_z := 0.0
	# cabin_z is a rear-shift offset; actual center = cabin_z + (l - cabin_len) / 2.
	match style:
		"hatchback":
			cabin_z = l * 0.1
		"sedan", "classic":
			cabin_z = l * 0.05
		"coupe", "performance":
			cabin_z = l * 0.12
		"pickup":
			cabin_z = l * 0.03
		"suv", "offroad", "van":
			cabin_z = 0.0
		"luxury":
			cabin_z = l * 0.04
	# Cabin glass sits on top of the body, slightly inset, positioned toward the rear.
	var cabin_y := body_y + half_h + cabin_h * 0.5 - 0.02
	var cabin_cz := cabin_z + (l * 0.5 - cabin_len * 0.5)
	var glass_len := cabin_len
	var glass_z := cabin_cz
	if style == "van":
		glass_len = l * 0.78
		glass_z = l * 0.02
	_add_box(parts, Vector3(w * 0.88, cabin_h, glass_len), Vector3(0, cabin_y, glass_z), glass)
	_add_box(parts, Vector3(w * 0.86, 0.07, cabin_len * 0.92), Vector3(0, cabin_y + cabin_h * 0.5 + 0.03, cabin_cz), _mat("roof_" + id, def.roof_color, 0.5, 0.4))

	match style:
		"pickup":
			var bed_len := l * 0.34
			var bed_z := l * 0.5 - bed_len * 0.5 - 0.08
			var bed_y := body_y + h * 0.5 + h * 0.12
			_add_box(parts, Vector3(w * 0.96, h * 0.4, 0.06), Vector3(0, bed_y, bed_z - bed_len * 0.5 + 0.03), trim)
			_add_box(parts, Vector3(0.06, h * 0.4, bed_len), Vector3(w * 0.47, bed_y, bed_z), trim)
			_add_box(parts, Vector3(0.06, h * 0.4, bed_len), Vector3(-w * 0.47, bed_y, bed_z), trim)
			_add_box(parts, Vector3(w * 0.96, 0.04, bed_len), Vector3(0, body_y + half_h + 0.02, bed_z), trim)
			_add_box(parts, Vector3(w, h * 0.35, 0.08), Vector3(0, body_y + h * 0.15, -l * 0.5 - 0.04), trim)
			_add_box(parts, Vector3(w, h * 0.35, 0.08), Vector3(0, body_y + h * 0.15, l * 0.5 + 0.04), trim)
		"van":
			_add_box(parts, Vector3(w * 0.9, cabin_h * 0.9, 0.06), Vector3(0, body_y + h * 0.25, -l * 0.5 + 0.02), glass)
		"offroad":
			_add_box(parts, Vector3(w * 0.8, 0.05, cabin_len * 0.7), Vector3(0, cabin_y + cabin_h * 0.5 + 0.12, cabin_z + (l * 0.5 - cabin_len * 0.5)), trim)
			_add_box(parts, Vector3(w * 0.9, h * 0.3, 0.1), Vector3(0, body_y - h * 0.2, -l * 0.5 - 0.05), trim)
			for i in 2:
				var x := w * 0.28 if i == 0 else -w * 0.28
				_add_box(parts, Vector3(0.18, 0.1, 0.06), Vector3(x, cabin_y + cabin_h * 0.5 + 0.2, cabin_z + (l * 0.5 - cabin_len * 0.5) - cabin_len * 0.3), headlight)
		"coupe", "performance":
			var spoiler_z := l * 0.5 - 0.12
			_add_box(parts, Vector3(w * 0.85, 0.05, 0.3), Vector3(0, body_y + half_h + 0.16, spoiler_z), trim)
			_add_box(parts, Vector3(0.08, 0.16, 0.08), Vector3(w * 0.38, body_y + half_h + 0.08, spoiler_z), trim)
			_add_box(parts, Vector3(0.08, 0.16, 0.08), Vector3(-w * 0.38, body_y + half_h + 0.08, spoiler_z), trim)
			_add_box(parts, Vector3(w * 0.95, h * 0.22, 0.1), Vector3(0, body_y - half_h * 0.4, -l * 0.5 - 0.04), trim)
		"luxury":
			_add_box(parts, Vector3(w * 1.01, 0.05, l * 0.8), Vector3(0, body_y - half_h * 0.55, 0), chrome)
			_add_box(parts, Vector3(w, h * 0.3, 0.1), Vector3(0, body_y + h * 0.05, -l * 0.5 - 0.04), chrome)
		"classic":
			_add_box(parts, Vector3(w * 1.02, h * 0.28, 0.14), Vector3(0, body_y + h * 0.1, -l * 0.5 - 0.06), chrome)
			_add_box(parts, Vector3(w * 1.02, h * 0.28, 0.14), Vector3(0, body_y + h * 0.1, l * 0.5 + 0.06), chrome)
			_add_box(parts, Vector3(w * 0.9, h * 0.4, l * 0.3), Vector3(0, body_y + half_h * 0.9, -l * 0.3), paint)

	# Bumpers for every car.
	_add_box(parts, Vector3(w * 0.98, h * 0.3, 0.12), Vector3(0, body_y - h * 0.2, -l * 0.5 - 0.02), trim)
	_add_box(parts, Vector3(w * 0.98, h * 0.3, 0.12), Vector3(0, body_y - h * 0.2, l * 0.5 + 0.02), trim)

	# Headlights and taillights.
	for i in 2:
		var x := w * 0.32 if i == 0 else -w * 0.32
		_add_box(parts, Vector3(0.24, 0.12, 0.05), Vector3(x, body_y + h * 0.1, -l * 0.5 - 0.03), headlight)
		_add_box(parts, Vector3(0.22, 0.1, 0.05), Vector3(x, body_y + h * 0.12, l * 0.5 + 0.03), taillight)

	# Collision shape: single box covering chassis plus cabin.
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, h + cabin_h, l)
	col.shape = shape
	col.position = Vector3(0, body_y + cabin_h * 0.35, 0)
	body.add_child(col)

	# Wheels.
	var r: float = def.wheel_radius
	var wheel_mat := _mat("tyre", Color(0.1, 0.1, 0.1), 0.0, 0.9)
	var hub_mat := _mat("hub", Color(0.62, 0.63, 0.66), 0.8, 0.3)
	var positions := [
		Vector3(def.track_width * 0.5, 0, -def.wheel_base * 0.5),
		Vector3(-def.track_width * 0.5, 0, -def.wheel_base * 0.5),
		Vector3(def.track_width * 0.5, 0, def.wheel_base * 0.5),
		Vector3(-def.track_width * 0.5, 0, def.wheel_base * 0.5),
	]
	for i in 4:
		var wheel := VehicleWheel3D.new()
		wheel.name = "Wheel%d" % i
		wheel.position = positions[i]
		wheel.wheel_radius = r
		wheel.wheel_rest_length = 0.12
		wheel.suspension_travel = def.suspension_travel
		wheel.suspension_stiffness = def.suspension_stiffness
		wheel.suspension_max_force = def.mass * 25.0
		wheel.damping_compression = def.damping_compression
		wheel.damping_relaxation = def.damping_relaxation
		wheel.friction_slip = def.friction_slip
		wheel.wheel_roll_influence = def.roll_influence
		wheel.use_as_steering = i < 2
		wheel.use_as_traction = def.all_wheel_drive or i >= 2
		body.add_child(wheel)

		var tyre := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = def.wheel_width
		cyl.radial_segments = 12
		cyl.rings = 1
		tyre.mesh = cyl
		tyre.material_override = wheel_mat
		tyre.rotation_degrees = Vector3(0, 0, 90)
		wheel.add_child(tyre)

		var hub := MeshInstance3D.new()
		var hub_cyl := CylinderMesh.new()
		hub_cyl.top_radius = r * 0.45
		hub_cyl.bottom_radius = r * 0.45
		hub_cyl.height = def.wheel_width + 0.02
		hub_cyl.radial_segments = 8
		hub_cyl.rings = 1
		hub.mesh = hub_cyl
		hub.material_override = hub_mat
		hub.rotation_degrees = Vector3(0, 0, 90)
		wheel.add_child(hub)

	return body


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
