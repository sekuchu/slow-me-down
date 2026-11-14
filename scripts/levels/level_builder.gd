class_name LevelBuilder
extends Node3D
## Large-scale pixel-art 3D level construction.
##
## Layout: a huge motherboard avenue, a 30 m unallocated-sector jump, a 340 m
## CPU SOCKET // ARENA, and a 1.4 km shutdown tunnel. Everything is built from blocky
## primitives and a deliberately small flat colour palette.

const SPAWN_Z := 220.0
const CORRIDOR_HALF := 22.0
const CORRIDOR_START_Z := 190.0
const CORRIDOR_END_Z := -30.0
const ARENA_HALF_X := 170.0
const ARENA_START_Z := -60.0
const ARENA_END_Z := -440.0
const ESCAPE_ORIGIN := Vector3(0, 0, -3200)

var mat_wall: StandardMaterial3D
var mat_wall_dark: StandardMaterial3D
var mat_black: StandardMaterial3D
var mat_floor: ShaderMaterial
var mat_floor_arena: ShaderMaterial
var mat_floor_escape: ShaderMaterial
var mat_cyan: StandardMaterial3D
var mat_magenta: StandardMaterial3D
var mat_amber: StandardMaterial3D
var mat_red: StandardMaterial3D
var mat_white: StandardMaterial3D
var mat_green: StandardMaterial3D
var mat_blue_soft: StandardMaterial3D
var mat_magenta_soft: StandardMaterial3D

var _name_counter := 0
var _lights: Array[OmniLight3D] = []
var _arena_trigger: Area3D
var _health_pickups: Array[HealthPickup] = []
var _steam_vents: Array[SteamVent] = []
var _gates: Array[CorruptedGate] = []


func _ready() -> void:
	_build_materials()


func _build_materials() -> void:
	mat_wall = _make_wall(Color("#123a27"), Color("#04130b"))
	mat_wall_dark = _make_wall(Color("#081d14"), Color("#020805"))
	mat_black = StandardMaterial3D.new()
	mat_black.albedo_color = Color("#020805")
	mat_black.roughness = 1.0
	mat_black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_cyan = _flat(Color("#e2aa4e"), 2.8)       # copper trace / gold pin
	mat_magenta = _flat(Color("#d4563e"), 2.6)    # solder / capacitor accent
	mat_amber = _flat(Color("#f6d27a"), 2.4)      # silkscreen gold
	mat_red = _flat(Color("#e03d35"), 2.8)        # capacitor sleeve
	mat_white = _flat(Color("#eef6dc"), 2.8)      # silkscreen
	mat_green = _flat(Color("#63d66b"), 2.4)      # PCB solder mask
	mat_blue_soft = _flat(Color("#1d5a36"), 1.35) # dark PCB green
	mat_magenta_soft = _flat(Color("#55331a"), 1.35) # copper shadow

	mat_floor = _make_floor_material(Color("#061c11"), Color("#c99a4a"), Color("#3e9d57"), 5.0, 1.65)
	mat_floor_arena = _make_floor_material(Color("#082318"), Color("#e0ae55"), Color("#51b967"), 7.5, 1.9)
	mat_floor_escape = _make_floor_material(Color("#1b1208"), Color("#d99b3e"), Color("#eef6dc"), 5.0, 1.35)


func _make_wall(albedo: Color, emission: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.82
	m.metallic = 0.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = 1.0
	return m


func _flat(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.disable_receive_shadows = true
	return m


func _make_floor_material(base: Color, line: Color, accent: Color, spacing: float, strength: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/pixel_floor.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("line_color", line)
	m.set_shader_parameter("accent_color", accent)
	m.set_shader_parameter("spacing", spacing)
	m.set_shader_parameter("emission_strength", strength)
	return m


# ---------------------------------------------------------------------------
# World and lighting
# ---------------------------------------------------------------------------

func build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://assets/shaders/pixel_sky.gdshader")
	sky_mat.set_shader_parameter("top_color", Color("#020a06"))
	sky_mat.set_shader_parameter("horizon_color", Color("#245536"))
	sky_mat.set_shader_parameter("star_color", Color("#e8c47a"))
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8d3a4")
	env.ambient_light_energy = 2.35
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.15
	env.glow_enabled = false
	env.fog_enabled = true
	env.fog_light_color = Color("#071a10")
	env.fog_light_energy = 0.5
	env.fog_density = 0.0018
	env.fog_aerial_perspective = 0.12
	env.adjustment_enabled = false
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#d9e8bd")
	sun.light_energy = 0.55
	sun.rotation_degrees = Vector3(-58, -28, 0)
	sun.shadow_enabled = false
	add_child(sun)


func _add_world_light(pos: Vector3, color: Color, energy: float, range_m: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_m
	light.omni_attenuation = 1.1
	light.shadow_enabled = false
	add_child(light)
	_lights.append(light)
	return light


# ---------------------------------------------------------------------------
# Base run
# ---------------------------------------------------------------------------

func build_base() -> Dictionary:
	build_environment()
	_build_spawn()
	_build_corridor()
	_build_arena()
	return {
		"player_spawn": Vector3(0, 0.15, SPAWN_Z),
		"arena_center": Vector3(0, 0, -300),
		"boss_spawn": Vector3(0, 6.0, -330),
		"arena_trigger": _arena_trigger,
		"enemy_spawn_points": [
			Vector3(-105, 3, -140), Vector3(105, 3, -140),
			Vector3(-120, 3, -250), Vector3(120, 3, -250),
			Vector3(-90, 3, -380), Vector3(90, 3, -380),
			Vector3(0, 3, -405),
		],
		"health_pickups": _health_pickups,
		"steam_vents": _steam_vents,
		"gates": _gates,
	}


func build_wave_arena() -> Dictionary:
	# A completely separate circular "silicon coliseum" for WAVE mode. It is not
	# the campaign CPU-socket arena: radial gold traces, a central die, eight
	# capacitor pylons, a raised outer cache ring and a circular wall.
	build_environment()
	var radius := 150.0
	var wave_floor := _make_floor_material(Color("#1a1207"), Color("#e0ae55"), Color("#d2573f"), 9.0, 2.0)
	_add_floor(Vector3(0, -0.5, 0), Vector3(320, 1, 320), wave_floor)
	# Circular wall assembled from overlapping copper-PCB monolith segments.
	var segments := 18
	var segment_length := TAU * radius / float(segments) * 1.08
	for i in segments:
		var a := TAU * float(i) / float(segments)
		var wall := _add_box(Vector3(cos(a) * radius, 18.0, sin(a) * radius), Vector3(segment_length, 36.0, 2.4), mat_magenta_soft)
		wall.rotation_degrees.y = rad_to_deg(-a - PI * 0.5)
		_add_neon(Vector3(cos(a) * (radius - 1.5), 0.15, sin(a) * (radius - 1.5)), Vector3(2.0, 0.18, 2.0), mat_amber)
		_add_neon(Vector3(cos(a) * (radius - 1.4), 33.0, sin(a) * (radius - 1.4)), Vector3(segment_length * 0.85, 0.25, 0.25), mat_cyan)
	# Concentric die rings and eight radial gold traces.
	for r in [38.0, 78.0, 118.0]:
		_add_floor_ring(Vector3(0, 0.07, 0), r, mat_cyan if r != 78.0 else mat_magenta)
	for i in 8:
		var a := TAU * float(i) / 8.0 + PI / 8.0
		_add_trace(Vector3(0, 0.05, 0), Vector3(cos(a) * 136.0, 0.05, sin(a) * 136.0), 0.22)
	# Central silicon die / pin field.
	_add_cpu_socket(Vector3(0, 0.03, 0), 17.0)
	_add_chip(Vector3(0, 0.22, 0), Vector3(26.0, 0.42, 26.0), mat_cyan)
	# Distinct wave-arena centerpiece: a sealed silicon core tower.
	_add_box(Vector3(0, 11.0, 0), Vector3(13.0, 22.0, 13.0), mat_wall_dark)
	for side in [-1, 1]:
		_add_neon(Vector3(float(side) * 6.6, 11.0, 0), Vector3(0.22, 21.0, 0.35), mat_amber)
		_add_neon(Vector3(0, 11.0, float(side) * 6.6), Vector3(0.35, 21.0, 0.22), mat_amber)
	_add_chip(Vector3(0, 23.0, 0), Vector3(10.0, 2.6, 10.0), mat_cyan)
	_add_capacitor(Vector3(4.2, 23.5, 0), 4.0, 1.2, mat_red)
	_add_label("SILICON CORE", Vector3(0, 29.0, 0), 38, Color("#f6d27a"), 0.0)
	_add_floor_ring(Vector3(0, 0.10, 0), 22.0, mat_red)
	_add_label("SILICON COLISEUM", Vector3(0, 23.0, 88.0), 54, Color("#f6d27a"), 0.0)
	_add_label("CACHE RING // NO EXIT", Vector3(0, 17.0, 88.0), 30, Color("#d2573f"), 0.0)
	# Eight cover pylons with capacitor/chip crowns.
	for i in 8:
		var a := TAU * float(i) / 8.0 + PI / 8.0
		var p := Vector3(cos(a) * 82.0, 6.0, sin(a) * 82.0)
		_add_box(p, Vector3(11.0, 12.0, 11.0), mat_wall_dark)
		_add_chip(p + Vector3(0, 6.4, 0), Vector3(9.0, 2.0, 9.0), mat_cyan if i % 2 == 0 else mat_magenta)
		_add_capacitor(p + Vector3(3.2, 6.2, 0), 4.0, 1.2, mat_red if i % 2 == 0 else mat_amber)
		_add_neon(p + Vector3(0, -5.8, 0), Vector3(11.2, 0.4, 11.2), mat_white)
	# Outer capacitor columns and RAM-slot barriers.
	for i in 12:
		var a := TAU * float(i) / 12.0 + 0.12
		var p := Vector3(cos(a) * 116.0, 8.0, sin(a) * 116.0)
		_add_box(p, Vector3(4.0, 16.0, 4.0), mat_wall_dark)
		_add_capacitor(p + Vector3(0, 8.0, 0), 6.0, 3.0, mat_red if i % 3 == 0 else mat_magenta)
		_add_neon(p + Vector3(0, 15.8, 0), Vector3(4.4, 0.4, 4.4), mat_amber)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI / 4.0
		var p := Vector3(cos(a) * 54.0, 0.35, sin(a) * 54.0)
		_add_ram_slot(p, 24.0)
	# Red warning strips and practical lighting.
	for i in 16:
		var a := TAU * float(i) / 16.0
		_add_neon(Vector3(cos(a) * 143.0, 0.22, sin(a) * 143.0), Vector3(12.0, 0.25, 0.55), mat_red if i % 4 == 0 else mat_amber)
	for i in 8:
		var a := TAU * float(i) / 8.0
		_add_world_light(Vector3(cos(a) * 100.0, 20.0, sin(a) * 100.0), Color("#73a85f") if i % 2 == 0 else Color("#d8a14a"), 5.0, 75)
	_add_world_light(Vector3(0, 24, 0), Color("#e3ad4f"), 7.0, 90)
	return {
		"player_spawn": Vector3(0, 0.2, 108.0),
		"arena_center": Vector3.ZERO,
		"arena_radius": radius,
		"enemy_spawn_points": [],
		"health_pickups": [],
		"steam_vents": [],
		"gates": [],
	}


func _build_spawn() -> void:
	# 70 x 70 m hangar. The player can find Gear 1 before entering the avenue.
	_add_floor(Vector3(0, -0.5, 225), Vector3(70, 1, 70), mat_floor)
	_add_box(Vector3(-35.3, 16, 225), Vector3(0.8, 32, 70), mat_wall)
	_add_box(Vector3(35.3, 16, 225), Vector3(0.8, 32, 70), mat_wall)
	_add_box(Vector3(0, 16, 260.3), Vector3(70.6, 32, 0.8), mat_wall)
	_add_box(Vector3(-28.6, 16, 190.0), Vector3(13.0, 32, 0.8), mat_wall)
	_add_box(Vector3(28.6, 16, 190.0), Vector3(13.0, 32, 0.8), mat_wall)
	# Floor runway lines.
	for x in [-10.0, 10.0]:
		_add_neon(Vector3(x, 0.08, 218), Vector3(0.35, 0.08, 64), mat_cyan)
	_add_lane_dashes(0.0, 188.0, 258.0, mat_cyan, 0.24, 5.0, 7.0)
	# Big pixel border frames.
	for side in [-1, 1]:
		_add_outlined_panel(Vector3(float(side) * 34.7, 12.0, 225.0), Vector3(0.3, 14, 42), mat_blue_soft, mat_cyan)
		_add_outlined_panel(Vector3(float(side) * 34.7, 22.0, 225.0), Vector3(0.3, 6, 42), mat_magenta_soft, mat_magenta)
	# Modern-looking server racks are deliberately replaced by raw pixel slabs.
	for side in [-1, 1]:
		for i in 3:
			var tower_pos := Vector3(float(side) * 28.0, 8.0, 205.0 - float(i) * 10.0)
			_add_box(tower_pos, Vector3(6, 16, 6), mat_wall_dark)
			_add_outlined_panel(tower_pos + Vector3(0, 3, -3.05), Vector3(4.0, 8.0, 0.1), mat_blue_soft, mat_cyan)
			_add_outlined_panel(tower_pos + Vector3(0, -5, -3.05), Vector3(4.0, 3.0, 0.1), mat_magenta_soft, mat_magenta)
	# Motherboard component language: CPU socket, chips, capacitors, heatsinks.
	_add_cpu_socket(Vector3(0, 0.06, 245.0), 7.0)
	for side in [-1, 1]:
		_add_chip(Vector3(float(side) * 17.0, 0.7, 208.0), Vector3(9.0, 1.4, 7.0), mat_cyan)
		_add_chip(Vector3(float(side) * 17.0, 0.5, 242.0), Vector3(7.0, 1.0, 6.0), mat_magenta)
		_add_heatsink(Vector3(float(side) * 25.0, 2.4, 232.0), Vector3(7.0, 4.0, 9.0), 8)
		for i in 6:
			_add_capacitor(Vector3(float(side) * 20.5, 0.0, 197.0 + float(i) * 6.0), 2.2 + float(i % 3) * 0.7, 1.0, mat_red if i % 2 == 0 else mat_magenta)
		_add_trace(Vector3(0, 0.04, 190.0), Vector3(float(side) * 17.0, 0.04, 208.0), 0.18)
		_add_trace(Vector3(float(side) * 17.0, 0.04, 208.0), Vector3(float(side) * 20.5, 0.04, 215.0), 0.12)
	# Server racks become component towers with exposed capacitor rows.
	for side in [-1, 1]:
		for i in 3:
			var tower_pos := Vector3(float(side) * 28.0, 8.0, 205.0 - float(i) * 10.0)
			_add_capacitor(tower_pos + Vector3(-3, 8.0, 0), 4.0, 1.4, mat_red)
			_add_capacitor(tower_pos + Vector3(3, 8.0, 0), 5.0, 1.2, mat_amber)
			_add_chip(tower_pos + Vector3(0, 0.6, -3.2), Vector3(4.4, 1.2, 0.5), mat_cyan)
	_add_label("SYSTEM BUS", Vector3(0, 20, 259.2), 104, Color("#eef6dc"), 180.0)
	_add_label("MOTHERBOARD AVENUE", Vector3(0, 14.0, 189.2), 46, Color("#e3ad4f"), 0.0)
	_add_label("SECTOR 01 // SHIFT + W // SPAM L / R", Vector3(0, 10.2, 189.2), 25, Color("#f6d27a"), 0.0)
	_add_label("W RUN  //  S BRAKE + REVERSE", Vector3(0, 7.0, 189.2), 18, Color("#d2573f"), 0.0)
	_add_world_light(Vector3(0, 18, 220), Color("#73a85f"), 5.0, 60)
	_add_world_light(Vector3(0, 8, 196), Color("#d8a14a"), 3.0, 34)


func _build_corridor() -> void:
	var length := CORRIDOR_START_Z - CORRIDOR_END_Z
	var center_z := (CORRIDOR_START_Z + CORRIDOR_END_Z) * 0.5
	_add_floor(Vector3(0, -0.5, center_z), Vector3(CORRIDOR_HALF * 2.0, 1, length), mat_floor)
	# Tall side walls, open to the pixel sky.
	_add_box(Vector3(-CORRIDOR_HALF - 0.4, 15, center_z), Vector3(0.8, 30, length), mat_wall)
	_add_box(Vector3(CORRIDOR_HALF + 0.4, 15, center_z), Vector3(0.8, 30, length), mat_wall)
	# PCB trace grid on the solder-mask walls.
	for side in [-1, 1]:
		for y in [4.0, 9.5, 15.0, 20.5]:
			for i in 9:
				var tz := 168.0 - float(i) * 22.0
				_add_neon(Vector3(float(side) * (CORRIDOR_HALF - 0.22), y, tz), Vector3(0.08, 0.08, 18.0), mat_cyan if y != 15.0 else mat_white)
		for i in 10:
			var vz := 179.0 - float(i) * 21.0
			_add_neon(Vector3(float(side) * (CORRIDOR_HALF - 0.24), 12.0, vz), Vector3(0.08, 22.0, 0.08), mat_cyan)
	# Long lane guides.
	for x in [-16.0, -8.0, 8.0, 16.0]:
		_add_neon(Vector3(x, 0.08, center_z), Vector3(0.28, 0.08, length), mat_cyan)
	_add_lane_dashes(0.0, CORRIDOR_END_Z, CORRIDOR_START_Z, mat_cyan, 0.28, 7.0, 11.0)
	# Overhead frame rhythm.
	for i in 6:
		var z := 180.0 - float(i) * 42.0
		_add_box(Vector3(0, 25.0, z), Vector3(CORRIDOR_HALF * 2.0 + 2.0, 0.9, 1.2), mat_wall_dark, false)
		_add_box(Vector3(-CORRIDOR_HALF - 0.2, 12.5, z), Vector3(1.0, 25, 1.2), mat_wall_dark, false)
		_add_box(Vector3(CORRIDOR_HALF + 0.2, 12.5, z), Vector3(1.0, 25, 1.2), mat_wall_dark, false)
		_add_neon(Vector3(0, 24.4, z), Vector3(31, 0.14, 0.2), mat_magenta)
	# Giant circuit panels become exposed PCB component rows.
	for side in [-1, 1]:
		for i in 9:
			var z := 168.0 - float(i) * 22.0
			var tone := mat_blue_soft if i % 2 == 0 else mat_magenta_soft
			var edge := mat_cyan if i % 2 == 0 else mat_magenta
			_add_outlined_panel(Vector3(float(side) * (CORRIDOR_HALF - 0.15), 11.0, z), Vector3(0.2, 12.0, 14.0), tone, edge)
			_add_box(Vector3(float(side) * (CORRIDOR_HALF - 0.3), 18.0, z), Vector3(0.12, 0.5, 15.0), mat_cyan if i % 3 == 0 else mat_magenta, false)
			_add_chip(Vector3(float(side) * (CORRIDOR_HALF - 1.0), 3.0, z), Vector3(0.6, 3.4, 8.0), edge)
			for c in 3:
				_add_capacitor(Vector3(float(side) * (CORRIDOR_HALF - 1.4), 0.0, z - 5.0 + float(c) * 5.0), 2.0 + float(c) * 0.8, 0.85, mat_red if c != 1 else mat_amber)
	_add_ram_slot(Vector3(-19.2, 0.28, 120.0), 26.0)
	_add_ram_slot(Vector3(19.2, 0.28, 120.0), 26.0)
	_add_label("DIMM BANK // 0x7F", Vector3(-19.2, 4.0, 120.0), 24, Color("#eef6dc"), 0.0)
	_add_label("PCIe BUS // SLIDE OR ROUTE", Vector3(0, 11.0, 89.5), 42, Color("#f6d27a"), 0.0)
	var blocks := [
		{"p": Vector3(-14.0, 6.0, 145.0), "s": Vector3(10, 12, 8)},
		{"p": Vector3(14.0, 7.0, 70.0), "s": Vector3(10, 14, 9)},
		{"p": Vector3(-13.0, 5.0, -3.0), "s": Vector3(9, 10, 7)},
	]
	for b in blocks:
		var p: Vector3 = b["p"]
		var s: Vector3 = b["s"]
		_add_box(p, s, mat_wall_dark)
		_add_chip(p + Vector3(0, s.y * 0.5 + 1.2, 0), Vector3(s.x * 0.8, 2.4, s.z * 0.8), mat_cyan)
		for c in 4:
			_add_capacitor(p + Vector3(-s.x * 0.3 + float(c) * s.x * 0.2, s.y * 0.5, -s.z * 0.5), 1.8 + float(c % 2), 0.7, mat_red if c % 2 == 0 else mat_amber)
		_add_box(p + Vector3(0, 0, -s.z * 0.51), Vector3(s.x * 0.7, s.y * 0.6, 0.12), mat_blue_soft, false)
		_add_neon(p + Vector3(0, s.y * 0.45, -s.z * 0.52), Vector3(s.x * 0.8, 0.16, 0.18), mat_cyan)
		_add_neon(p + Vector3(0, -s.y * 0.45, -s.z * 0.52), Vector3(s.x * 0.8, 0.12, 0.18), mat_magenta)
	# A low pixel gate that can be slid under or steered around.
	_add_box(Vector3(0, 5.6, 88.0), Vector3(16.0, 9.0, 4.0), mat_wall_dark)
	_add_box(Vector3(0, 1.15, 88.0), Vector3(16.0, 0.35, 4.1), mat_amber, false)
	_add_neon(Vector3(-8.1, 5.6, 88.0), Vector3(0.25, 9.0, 4.1), mat_magenta)
	_add_neon(Vector3(8.1, 5.6, 88.0), Vector3(0.25, 9.0, 4.1), mat_magenta)
	# The unallocated sector: 30 m of void. G1/G2 cannot clear it.
	_add_box(Vector3(-CORRIDOR_HALF - 0.4, 15, -45), Vector3(0.8, 30, 30), mat_wall)
	_add_box(Vector3(CORRIDOR_HALF + 0.4, 15, -45), Vector3(0.8, 30, 30), mat_wall)
	_add_neon(Vector3(0, 0.10, -30.2), Vector3(CORRIDOR_HALF * 2.0 - 2.0, 0.22, 0.35), mat_red)
	_add_neon(Vector3(0, 0.10, -59.8), Vector3(CORRIDOR_HALF * 2.0 - 2.0, 0.22, 0.35), mat_cyan)
	_add_label("OPEN TRACE GAP // 30m", Vector3(0, 10.0, -24.0), 44, Color("#d53b3b"), 0.0)
	_add_label("HIT GEAR 6 // JUMP", Vector3(0, 6.0, -24.0), 28, Color("#f6d27a"), 0.0)
	for side in [-1, 1]:
		_add_box(Vector3(float(side) * (CORRIDOR_HALF - 1.0), 7.0, -45.0), Vector3(0.25, 14.0, 29.0), mat_magenta_soft, false)
	# Arena entrance arch.
	_add_box(Vector3(-(CORRIDOR_HALF + 4.0), 18.0, -60.0), Vector3(8.0, 36.0, 1.2), mat_wall)
	_add_box(Vector3(CORRIDOR_HALF + 4.0, 18.0, -60.0), Vector3(8.0, 36.0, 1.2), mat_wall)
	_add_box(Vector3(0, 34.0, -60.0), Vector3(CORRIDOR_HALF * 2.0, 4.0, 1.2), mat_wall_dark)
	_add_neon(Vector3(0, 31.5, -59.4), Vector3(35, 0.35, 0.22), mat_cyan)
	_add_label("CPU SOCKET // ARENA", Vector3(0, 27.5, -59.2), 64, Color("#e3ad4f"), 0.0)
	_add_label("OPEN STRETCH // G6", Vector3(0, 23.5, -59.2), 30, Color("#f6d27a"), 0.0)
	# Corridor practicals.
	for z in [165.0, 110.0, 55.0, 0.0, -25.0]:
		_add_world_light(Vector3(0, 20, z), Color("#5c9a62") if int(z) % 2 == 0 else Color("#b06b3f"), 4.0, 48)
	# Arena entry trigger.
	_arena_trigger = _add_trigger(Vector3(0, 10.0, -64.0), Vector3(60, 24, 10), "ArenaTrigger")


func _build_arena() -> void:
	var center_z := (ARENA_START_Z + ARENA_END_Z) * 0.5
	var length := ARENA_START_Z - ARENA_END_Z
	var width := ARENA_HALF_X * 2.0
	_add_floor(Vector3(0, -0.5, center_z), Vector3(width, 1, length), mat_floor_arena)
	# Outer walls.
	_add_box(Vector3(-ARENA_HALF_X - 0.8, 40, center_z), Vector3(1.6, 80, length), mat_wall)
	_add_box(Vector3(ARENA_HALF_X + 0.8, 40, center_z), Vector3(1.6, 80, length), mat_wall)
	_add_box(Vector3(0, 40, ARENA_END_Z - 0.8), Vector3(width + 4, 80, 1.6), mat_wall)
	# PCB trace grid on the arena solder mask.
	for side in [-1, 1]:
		for y in [6.0, 14.0, 22.0, 30.0]:
			for i in 9:
				var tz := -75.0 - float(i) * 42.0
				_add_neon(Vector3(float(side) * (ARENA_HALF_X - 0.35), y, tz), Vector3(0.12, 0.10, 34.0), mat_cyan if y != 22.0 else mat_white)
		for i in 9:
			var vz := -75.0 - float(i) * 42.0
			_add_neon(Vector3(float(side) * (ARENA_HALF_X - 0.37), 22.0, vz), Vector3(0.12, 35.0, 0.12), mat_cyan)
	# Front wall around the avenue mouth.
	_add_box(Vector3(-(ARENA_HALF_X + CORRIDOR_HALF) * 0.5, 35, ARENA_START_Z), Vector3(ARENA_HALF_X - CORRIDOR_HALF, 70, 1.2), mat_wall)
	_add_box(Vector3((ARENA_HALF_X + CORRIDOR_HALF) * 0.5, 35, ARENA_START_Z), Vector3(ARENA_HALF_X - CORRIDOR_HALF, 70, 1.2), mat_wall)
	_add_box(Vector3(0, 60, ARENA_START_Z), Vector3(CORRIDOR_HALF * 2.0, 20, 1.2), mat_wall)
	# Huge perimeter circuit panels.
	for side in [-1, 1]:
		for i in 9:
			var z := -75.0 - float(i) * 42.0
			var p := Vector3(float(side) * (ARENA_HALF_X - 0.1), 22.0, z)
			var tone := mat_blue_soft if i % 2 == 0 else mat_magenta_soft
			var edge := mat_cyan if i % 2 == 0 else mat_magenta
			_add_outlined_panel(p, Vector3(0.3, 26.0, 30.0), tone, edge)
			_add_neon(p + Vector3(0, 17, 0), Vector3(0.14, 0.55, 28), mat_amber if i % 3 == 0 else mat_white)
		for i in 8:
			var z := -80.0 - float(i) * 48.0
			_add_box(Vector3(float(side) * 155.0, 3.0, z), Vector3(20, 6, 26), mat_wall_dark, false)
			_add_neon(Vector3(float(side) * 144.9, 6.2, z), Vector3(0.2, 0.2, 24), mat_cyan)
	# Wall-run monoliths: 140 m long, 60 m tall, 30 m thick.
	for side in [-1, 1]:
		var x := float(side) * 68.0
		_add_box(Vector3(x, 30.0, -250.0), Vector3(30, 60, 140), mat_wall_dark)
		_add_outlined_panel(Vector3(x - float(side) * 15.15, 25.0, -250.0), Vector3(0.3, 38.0, 126.0), mat_magenta_soft, mat_magenta)
		# Black pixel bands break the huge wall-run surface into panels.
		for band in 5:
			_add_box(Vector3(x - float(side) * 15.45, 8.0 + float(band) * 9.0, -250.0), Vector3(0.42, 1.0, 126.0), mat_black, false)
		for divider in 4:
			_add_box(Vector3(x - float(side) * 15.45, 25.0, -302.0 + float(divider) * 34.0), Vector3(0.42, 38.0, 1.1), mat_black, false)
		_add_neon(Vector3(x - float(side) * 15.35, 2.0, -250.0), Vector3(0.4, 2.0, 138.0), mat_amber)
		_add_neon(Vector3(x - float(side) * 15.35, 56.0, -250.0), Vector3(0.3, 0.4, 138.0), mat_white)
		for j in 5:
			_add_neon(Vector3(x - float(side) * 15.35, 12.0 + float(j) * 8.0, -310.0 + float(j) * 25.0), Vector3(0.2, 0.35, 20.0), mat_cyan)
		_add_label("CACHE WALL", Vector3(x - float(side) * 15.55, 35.0, -250.0), 54, Color("#f6d27a"), -float(side) * 90.0)
		_add_world_light(Vector3(x - float(side) * 8.0, 25.0, -250.0), Color("#d2573f"), 7.0, 90)
	# A giant mid-arena gate gives the eye a destination at Gear 3.
	for side in [-1, 1]:
		_add_box(Vector3(float(side) * 30.0, 15.0, -155.0), Vector3(9, 30, 9), mat_wall_dark)
		_add_outlined_panel(Vector3(float(side) * 25.35, 15.0, -155.0), Vector3(0.3, 22.0, 8.0), mat_blue_soft, mat_cyan)
		_add_neon(Vector3(float(side) * 30.0, 30.1, -155.0), Vector3(9.5, 0.5, 9.5), mat_magenta)
	_add_box(Vector3(0, 33.0, -155.0), Vector3(72, 6, 9), mat_wall_dark, false)
	_add_outlined_panel(Vector3(0, 33.0, -150.3), Vector3(62, 4.2, 0.2), mat_magenta_soft, mat_magenta)
	_add_neon(Vector3(0, 30.2, -155.0), Vector3(62, 0.45, 0.35), mat_cyan)
	_add_label("GATE 02 // FULL SPEED", Vector3(0, 26.0, -154.4), 48, Color("#f6d27a"), 0.0)
	# Bright pixel pylons at the entry threshold.
	for side in [-1, 1]:
		_add_box(Vector3(float(side) * 32.0, 14.0, -120.0), Vector3(10, 28, 10), mat_wall_dark)
		_add_outlined_panel(Vector3(float(side) * 27.0, 14.0, -120.0), Vector3(0.2, 18.0, 8.8), mat_magenta_soft, mat_magenta)
		_add_neon(Vector3(float(side) * 32.0, 28.1, -120.0), Vector3(10.5, 0.5, 10.5), mat_cyan)
	# Light columns frame the runway and keep the huge arena readable.
	for side in [-1, 1]:
		for i in 4:
			var lz := -100.0 - float(i) * 80.0
			_add_neon(Vector3(float(side) * 41.0, 13.0, lz), Vector3(0.7, 26.0, 0.7), mat_cyan if i % 2 == 0 else mat_magenta)
			_add_neon(Vector3(float(side) * 41.0, 26.2, lz), Vector3(2.2, 0.35, 2.2), mat_white)
	# Continuous perimeter bands establish the arena boundary at speed.
	for side in [-1, 1]:
		_add_neon(Vector3(float(side) * 169.1, 9.0, -250.0), Vector3(0.35, 0.45, 370.0), mat_cyan)
		_add_neon(Vector3(float(side) * 169.1, 20.0, -250.0), Vector3(0.3, 0.35, 370.0), mat_magenta)
		_add_neon(Vector3(float(side) * 169.1, 34.0, -250.0), Vector3(0.3, 0.3, 370.0), mat_white)
	# Runway chevrons.
	# (Floor arrows are intentionally omitted: at Gear 3 they pass under the
	# camera and read as screen-wide bars. Lane dashes do the job cleanly.)
	# Central arch and beam at the far end of the runway.
	_add_box(Vector3(-24.0, 32.0, -365.0), Vector3(10, 64, 10), mat_wall_dark)
	_add_box(Vector3(24.0, 32.0, -365.0), Vector3(10, 64, 10), mat_wall_dark)
	_add_box(Vector3(0, 64.0, -365.0), Vector3(58, 8, 10), mat_wall_dark)
	_add_outlined_panel(Vector3(0, 64.0, -360.4), Vector3(48, 6.0, 0.2), mat_magenta_soft, mat_magenta)
	_add_neon(Vector3(0, 59.6, -365.0), Vector3(48, 0.5, 0.3), mat_magenta)
	_add_label("ROOTKIT", Vector3(0, 53.0, -364.4), 58, Color("#d2573f"), 0.0)
	# Center floor rings around the Warden.
	for radius in [52.0, 96.0, 148.0]:
		_add_floor_ring(Vector3(0, 0.08, -300), radius, mat_cyan if radius != 96.0 else mat_magenta)
	# Giant pixel data core.
	var core := MeshInstance3D.new()
	var core_mesh := BoxMesh.new()
	core_mesh.size = Vector3(18, 18, 18)
	core.mesh = core_mesh
	core.material_override = mat_magenta
	core.position = Vector3(118, 52, -300)
	core.rotation_degrees = Vector3(28, 35, 14)
	add_child(core)
	_add_world_light(Vector3(118, 40, -300), Color("#d2573f"), 7.0, 90)
	# Sky-scale rings.
	for spec in [[150.0, 58.0, mat_cyan], [105.0, 46.0, mat_magenta], [58.0, 34.0, mat_amber]]:
		_add_sky_ring(Vector3(0, float(spec[1]), -300), float(spec[0]), spec[2])
	# Back-wall megasign and big pixel panels.
	_add_box(Vector3(0, 22, ARENA_END_Z - 0.1), Vector3(74, 26, 0.2), mat_black, false)
	_add_label("ROOTKIT DIE", Vector3(0, 28, ARENA_END_Z + 0.3), 88, Color("#d2573f"), 0.0)
	_add_label("NO EXIT // NO MERCY", Vector3(0, 18, ARENA_END_Z + 0.3), 36, Color("#f6d27a"), 0.0)
	for side in [-1, 1]:
		for i in 2:
			_add_outlined_panel(Vector3(float(side) * (36.0 + float(i) * 30.0), 25.0, ARENA_END_Z + 0.4), Vector3(24.0, 30.0, 0.2), mat_blue_soft if i == 0 else mat_magenta_soft, mat_cyan if i == 0 else mat_magenta)
	# Center runway dashes through the whole arena.
	_add_lane_dashes(0.0, ARENA_END_Z + 8.0, ARENA_START_Z - 6.0, mat_cyan, 0.28, 8.0, 12.0)
	# Boss beacon.
	_add_neon(Vector3(0, 58.0, -330.0), Vector3(1.8, 50.0, 1.8), mat_magenta)
	_add_sky_ring(Vector3(0, 55.0, -330.0), 18.0, mat_magenta)
	# Pixel cover pylons.
	for p in [Vector3(-55, 12, -155), Vector3(55, 12, -155), Vector3(-55, 12, -390), Vector3(55, 12, -390)]:
		_add_box(p, Vector3(18, 24, 18), mat_wall_dark)
		_add_chip(p + Vector3(0, 12.5, 0), Vector3(14, 3.0, 14), mat_cyan)
		for c in 3:
			_add_capacitor(p + Vector3(-6.0 + float(c) * 6.0, 12.0, -9.0), 3.0 + float(c), 1.4, mat_red if c != 1 else mat_amber)
		_add_neon(p + Vector3(0, 10, -9.1), Vector3(14, 0.3, 0.2), mat_cyan)
		_add_neon(p + Vector3(0, -10, -9.1), Vector3(14, 0.3, 0.2), mat_magenta)
	# The arena floor is the CPU package: a huge gold socket and pin grid.
	_add_cpu_socket(Vector3(0, 0.05, -300.0), 30.0)
	for side in [-1, 1]:
		for i in 6:
			var rz := -100.0 - float(i) * 58.0
			_add_ram_slot(Vector3(float(side) * 146.0, 0.3, rz), 34.0)
			_add_capacitor(Vector3(float(side) * 158.0, 0.0, rz - 9.0), 7.0 + float(i % 3) * 2.0, 2.6, mat_red if i % 2 == 0 else mat_magenta)
			_add_heatsink(Vector3(float(side) * 132.0, 2.0, rz + 12.0), Vector3(10.0, 6.0, 16.0), 7)
		_add_trace(Vector3(float(side) * 146.0, 0.05, -100.0), Vector3(float(side) * 146.0, 0.05, -390.0), 0.22)
	_add_label("L2 CACHE // FULL SPEED", Vector3(0, 26.0, -154.4), 48, Color("#f6d27a"), 0.0)
	_add_label("SILICON DIE", Vector3(0, 34.0, -299.0), 34, Color("#eef6dc"), 0.0)
	# Health caches.
	for p in [Vector3(-128, 1.4, -145), Vector3(128, 1.4, -145), Vector3(0, 1.4, -405), Vector3(-128, 1.4, -365), Vector3(128, 1.4, -365)]:
		var pickup := HealthPickup.new()
		add_child(pickup)
		pickup.global_position = p
		_health_pickups.append(pickup)
	# Vents for phase-two pressure.
	for p in [Vector3(-75, 0, -110), Vector3(75, 0, -410)]:
		var vent := SteamVent.new()
		add_child(vent)
		vent.global_position = p
		_steam_vents.append(vent)
	# Perimeter practicals.
	for p in [Vector3(0, 24, -140), Vector3(0, 24, -250), Vector3(0, 24, -360), Vector3(-140, 24, -300), Vector3(140, 24, -300)]:
		_add_world_light(p, Color("#2a9ec9") if int(p.z) % 2 == 0 else Color("#c83d83"), 6.0, 110)


func add_corridor_hazards(player: PlayerController) -> void:
	var vent_a := SteamVent.new()
	add_child(vent_a)
	vent_a.global_position = Vector3(-9.0, 0, 155.0)
	vent_a.setup(player)
	_steam_vents.append(vent_a)
	var vent_b := SteamVent.new()
	add_child(vent_b)
	vent_b.global_position = Vector3(9.0, 0, 30.0)
	vent_b.setup(player)
	_steam_vents.append(vent_b)
	var gate := CorruptedGate.new()
	gate.width = 14.0
	gate.height = 7.0
	add_child(gate)
	gate.global_position = Vector3(10.0, 0, 12.0)
	gate.setup(player)
	_gates.append(gate)
	for vent in _steam_vents:
		if vent.player == null:
			vent.setup(player)


# ---------------------------------------------------------------------------
# Shutdown escape
# ---------------------------------------------------------------------------

func build_escape() -> Dictionary:
	var portal := EscapePortal.new()
	add_child(portal)
	portal.global_position = ESCAPE_ORIGIN + Vector3(0, 0.1, -1390)
	portal.scale = Vector3(2.4, 2.4, 2.4)
	_build_escape_track()
	return {
		"origin": ESCAPE_ORIGIN,
		"player_spawn": ESCAPE_ORIGIN + Vector3(0, 0.2, 0),
		"portal": portal,
		"wave_start": ESCAPE_ORIGIN + Vector3(0, 0, 180),
		"end_z": ESCAPE_ORIGIN.z - 1420.0,
	}


func _build_escape_track() -> void:
	var origin := ESCAPE_ORIGIN
	var tunnel_width := 60.0
	var tunnel_height := 32.0
	# Floor runs. Three deliberately oversized gaps; G3 turns them into jumps.
	var runs := [
		Vector2(220.0, -260.0),
		Vector2(-292.0, -680.0),
		Vector2(-714.0, -1080.0),
		Vector2(-1114.0, -1420.0),
	]
	for run in runs:
		var start: float = run.x
		var end: float = run.y
		var length := absf(end - start)
		var center := (start + end) * 0.5
		_add_floor(origin + Vector3(0, -0.5, center), Vector3(tunnel_width, 1, length), mat_floor_escape, "EscapeFloor")
	# Gap warning lips.
	for z in [-260.0, -292.0, -680.0, -714.0, -1080.0, -1114.0]:
		_add_neon(origin + Vector3(0, 0.12, z), Vector3(tunnel_width - 4, 0.25, 0.4), mat_amber)
	# Big red floating warnings before each shutdown gap.
	for warning in [
		{"z": -260.0, "gap": 32.0},
		{"z": -680.0, "gap": 34.0},
		{"z": -1080.0, "gap": 34.0},
	]:
		var wz: float = warning["z"]
		var gap: float = warning["gap"]
		_add_label("!! JUMP !!", origin + Vector3(0, 13.0, wz + 16.0), 66, Color("#ff2020"), 0.0)
		_add_label("RED GAP // %d m" % int(gap), origin + Vector3(0, 8.0, wz + 16.0), 34, Color("#ff4a3d"), 0.0)
		_add_neon(origin + Vector3(0, 0.18, wz + 1.2), Vector3(tunnel_width - 2, 0.28, 1.0), mat_red)
		_add_chevron(origin + Vector3(0, 0.2, wz + 8.0), mat_red, 30.0)
	# Tunnel shell.
	_add_box(origin + Vector3(-tunnel_width * 0.5 - 0.8, tunnel_height * 0.5, -600.0), Vector3(1.6, tunnel_height, 1640.0), mat_wall)
	_add_box(origin + Vector3(tunnel_width * 0.5 + 0.8, tunnel_height * 0.5, -600.0), Vector3(1.6, tunnel_height, 1640.0), mat_wall)
	_add_box(origin + Vector3(0, tunnel_height + 0.8, -600.0), Vector3(tunnel_width + 4, 1.6, 1640.0), mat_wall_dark)
	# Lane guides.
	for x in [-20.0, -10.0, 10.0, 20.0]:
		_add_neon(origin + Vector3(x, 0.08, -600.0), Vector3(0.28, 0.08, 1640.0), mat_cyan)
	_add_lane_dashes(0.0, -1420.0, 220.0, mat_amber, 0.3, 8.0, 12.0, origin)
	# Side circuit bands and ribs.
	for side in [-1, 1]:
		for i in 16:
			var z := 200.0 - float(i) * 100.0
			_add_outlined_panel(origin + Vector3(float(side) * (tunnel_width * 0.5 - 0.2), 12.0, z), Vector3(0.2, 14.0, 38.0), mat_magenta_soft, mat_magenta)
			_add_neon(origin + Vector3(float(side) * (tunnel_width * 0.5 - 0.35), 21.0, z), Vector3(0.18, 0.35, 40.0), mat_cyan)
	for i in 28:
		var z := 200.0 - float(i) * 58.0
		_add_box(origin + Vector3(-tunnel_width * 0.5 + 0.8, tunnel_height * 0.5, z), Vector3(1.2, tunnel_height, 0.8), mat_wall_dark, false)
		_add_box(origin + Vector3(tunnel_width * 0.5 - 0.8, tunnel_height * 0.5, z), Vector3(1.2, tunnel_height, 0.8), mat_wall_dark, false)
		_add_box(origin + Vector3(0, tunnel_height - 0.8, z), Vector3(tunnel_width, 1.2, 0.8), mat_wall_dark, false)
		_add_neon(origin + Vector3(0, tunnel_height - 1.5, z), Vector3(tunnel_width - 4, 0.2, 0.2), mat_cyan)
	# Obstacle slabs with generous safe lanes.
	var obstacles := [
		{"z": -120.0, "x": -12.0, "w": 24.0},
		{"z": -400.0, "x": 14.0, "w": 26.0},
		{"z": -560.0, "x": 0.0, "w": 22.0},
		{"z": -820.0, "x": -15.0, "w": 24.0},
		{"z": -980.0, "x": 16.0, "w": 26.0},
		{"z": -1230.0, "x": -8.0, "w": 20.0},
		{"z": -1330.0, "x": 12.0, "w": 22.0},
	]
	for o in obstacles:
		var z: float = o["z"]
		var x: float = o["x"]
		var w: float = o["w"]
		_add_box(origin + Vector3(x, 6.0, z), Vector3(w, 12.0, 6.0), mat_wall_dark)
		_add_outlined_panel(origin + Vector3(x, 6.0, z + 3.15), Vector3(w - 2.0, 9.0, 0.25), mat_magenta_soft, mat_red)
		_add_neon(origin + Vector3(x, 12.4, z + 3.2), Vector3(w - 1.0, 0.3, 0.2), mat_amber)
	# Distance markers.
	for i in 13:
		var z := 160.0 - float(i) * 100.0
		_add_neon(origin + Vector3(0, 0.11, z), Vector3(tunnel_width - 8, 0.16, 0.45), mat_amber)
	# Escape signage.
	_add_label("SHUTDOWN BUS", origin + Vector3(0, 22, -8), 72, Color("#d2573f"), 0.0)
	_add_label("DO NOT SLOW DOWN", origin + Vector3(0, 15, -8), 34, Color("#f6d27a"), 0.0)
	_add_label("TRACE VECTOR // 1400m", origin + Vector3(0, 20, -620), 58, Color("#e3ad4f"), 0.0)
	_add_label("KEEP MOVING", origin + Vector3(0, 13, -620), 32, Color("#f6d27a"), 0.0)
	# Component debris along the escape bus.
	for i in 8:
		var ex := -tunnel_width * 0.5 + 10.0 + float(i) * (tunnel_width - 20.0) / 7.0
		var ez := -80.0 - float(i) * 150.0
		_add_chip(origin + Vector3(ex, 0.8, ez), Vector3(5.0, 1.6, 8.0), mat_cyan if i % 2 == 0 else mat_magenta)
		_add_capacitor(origin + Vector3(ex + 4.0, 0.0, ez + 5.0), 3.0 + float(i % 3), 1.2, mat_red if i % 3 != 0 else mat_amber)
		_add_trace(origin + Vector3(0, 0.05, 0.0), origin + Vector3(ex, 0.05, ez), 0.18)
	# Practicals.
	for i in 13:
		_add_world_light(origin + Vector3(0, 24, 160.0 - float(i) * 118.0), Color("#5c9a62") if i % 2 == 0 else Color("#b06b3f"), 5.0, 80)
	_add_world_light(origin + Vector3(0, 22, -1380), Color("#e3ad4f"), 8.0, 90)


# ---------------------------------------------------------------------------
# Primitive helpers
# ---------------------------------------------------------------------------

func _add_floor(center: Vector3, size: Vector3, material: Material, name_prefix: String = "Floor") -> StaticBody3D:
	return _add_box(center, size, material, true, name_prefix)


func _add_box(center: Vector3, size: Vector3, material: Material, collide: bool = true, name_prefix: String = "Box") -> Node3D:
	_name_counter += 1
	if collide:
		var body := StaticBody3D.new()
		body.name = "%s_%d" % [name_prefix, _name_counter]
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = center
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mi.mesh = mesh
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		add_child(body)
		return body
	var mi := MeshInstance3D.new()
	mi.name = "%s_%d" % [name_prefix, _name_counter]
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = material
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _add_neon(center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	return _add_box(center, size, material, false, "Neon") as MeshInstance3D


func _add_outlined_panel(center: Vector3, size: Vector3, fill: Material, outline: Material) -> void:
	# Pixel-art panels need a readable fill, not a black backing that swallows it.
	# A thin box denotes a wall-mounted panel; its fill is pushed into the room.
	var thin_x := size.x < 0.5
	var inward := Vector3(-signf(center.x) if absf(center.x) > 1.0 else 0.0, 0, 0) if thin_x else Vector3(0, 0, 1)
	if thin_x and absf(center.x) < 1.0:
		inward = Vector3.FORWARD
	var backing_center := center - inward * 0.15
	_add_box(backing_center, size + Vector3(0.32, 0.45, 0.45), mat_black, false, "PanelBacking")
	_add_box(center + inward * 0.25, size, fill, false, "PanelFill")
	# Hard pixel border.
	if thin_x:
		_add_neon(center + inward * 0.40 + Vector3(0, size.y * 0.5, 0), Vector3(0.16, 0.24, size.z + 0.2), outline)
		_add_neon(center + inward * 0.40 - Vector3(0, size.y * 0.5, 0), Vector3(0.16, 0.24, size.z + 0.2), outline)
		_add_neon(center + inward * 0.40 + Vector3(0, 0, size.z * 0.5), Vector3(0.16, size.y + 0.2, 0.24), outline)
		_add_neon(center + inward * 0.40 - Vector3(0, 0, size.z * 0.5), Vector3(0.16, size.y + 0.2, 0.24), outline)
	else:
		_add_neon(center + inward * 0.40 + Vector3(0, size.y * 0.5, 0), Vector3(size.x + 0.2, 0.24, 0.16), outline)
		_add_neon(center + inward * 0.40 - Vector3(0, size.y * 0.5, 0), Vector3(size.x + 0.2, 0.24, 0.16), outline)
		_add_neon(center + inward * 0.40 + Vector3(size.x * 0.5, 0, 0), Vector3(0.24, size.y + 0.2, 0.16), outline)
		_add_neon(center + inward * 0.40 - Vector3(size.x * 0.5, 0, 0), Vector3(0.24, size.y + 0.2, 0.16), outline)


func _add_lane_dashes(x: float, z_start: float, z_end: float, material: Material, width: float = 0.35, dash: float = 7.0, gap: float = 11.0, origin: Vector3 = Vector3.ZERO) -> void:
	var lo := minf(z_start, z_end)
	var hi := maxf(z_start, z_end)
	var z := lo
	while z < hi:
		var seg := minf(dash, hi - z)
		if seg > 0.2:
			_add_neon(origin + Vector3(x, 0.09, z + seg * 0.5), Vector3(width, 0.06, seg), material)
		z += dash + gap


func _add_chevron(center: Vector3, material: Material, width: float = 16.0) -> void:
	# A V-shaped floor arrow pointing down -Z.
	var arm_len := width * 0.62
	for side in [-1, 1]:
		var arm := _add_neon(center + Vector3(float(side) * width * 0.24, 0, 0), Vector3(0.55, 0.07, arm_len), material)
		arm.rotation_degrees.y = float(side) * 35.0


func _add_label(text: String, pos: Vector3, font_size: int, color: Color, yaw_degrees: float = 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = SMDTheme.display_font()
	label.font_size = font_size
	label.pixel_size = 0.035
	label.modulate = color
	label.outline_size = 8
	label.outline_modulate = Color(0, 0, 0, 0.95)
	label.position = pos
	label.rotation_degrees.y = yaw_degrees
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.double_sided = true
	label.shaded = false
	label.no_depth_test = false
	add_child(label)
	return label


func _add_trigger(center: Vector3, size: Vector3, trigger_name: String) -> Area3D:
	var area := Area3D.new()
	area.name = trigger_name
	area.collision_layer = 16
	area.collision_mask = 2
	area.position = center
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	area.add_child(col)
	add_child(area)
	return area


func _add_floor_ring(center: Vector3, radius: float, material: Material) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.55
	torus.outer_radius = radius
	torus.rings = 96
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = material
	ring.position = center
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _add_sky_ring(center: Vector3, radius: float, material: Material) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.7
	torus.outer_radius = radius
	torus.rings = 96
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = material
	ring.position = center
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


# ---------------------------------------------------------------------------
# Motherboard props
# ---------------------------------------------------------------------------

func _add_chip(center: Vector3, size: Vector3, accent: Material = null) -> void:
	var edge := accent if accent != null else mat_cyan
	_add_box(center, size, mat_black, false)
	var pin_count := maxi(4, int(size.x / 0.9))
	for i in pin_count:
		var x := center.x - size.x * 0.5 + size.x * (float(i) + 0.5) / float(pin_count)
		_add_box(Vector3(x, center.y + size.y * 0.51, center.z - size.z * 0.5), Vector3(size.x / float(pin_count) * 0.55, 0.06, 0.22), edge, false)
		_add_box(Vector3(x, center.y + size.y * 0.51, center.z + size.z * 0.5), Vector3(size.x / float(pin_count) * 0.55, 0.06, 0.22), edge, false)
	_add_box(center + Vector3(-size.x * 0.36, size.y * 0.52, -size.z * 0.36), Vector3(0.20, 0.03, 0.20), mat_white, false)
	_add_box(center + Vector3(0, size.y * 0.52, size.z * 0.40), Vector3(size.x * 0.34, 0.03, 0.18), mat_black, false)


func _add_capacitor(center: Vector3, height: float, width: float, sleeve: Material = null) -> void:
	var can := sleeve if sleeve != null else mat_red
	_add_box(center + Vector3(0, height * 0.5, 0), Vector3(width, height, width), can, false)
	_add_box(center + Vector3(0, height + 0.04, 0), Vector3(width * 1.08, 0.08, width * 1.08), mat_white, false)
	_add_box(center + Vector3(0, height * 0.18, 0), Vector3(width * 1.06, 0.06, width * 1.06), mat_black, false)


func _add_heatsink(center: Vector3, size: Vector3, fins: int = 7) -> void:
	_add_box(center, Vector3(size.x, 0.18, size.z), mat_black, false)
	for i in fins:
		var x := center.x - size.x * 0.42 + size.x * 0.84 * float(i) / float(maxi(fins - 1, 1))
		_add_box(Vector3(x, center.y + size.y * 0.5, center.z), Vector3(maxf(size.x / float(fins) * 0.32, 0.08), size.y, size.z), mat_white, false)


func _add_ram_slot(center: Vector3, length: float) -> void:
	_add_box(center, Vector3(0.45, 0.55, length), mat_black, false)
	_add_box(center + Vector3(0, 0.30, 0), Vector3(0.14, 0.06, length * 0.86), mat_amber, false)
	for side in [-1, 1]:
		_add_box(center + Vector3(0, 0.42, float(side) * length * 0.5), Vector3(0.6, 0.72, 0.55), mat_white, false)


func _add_cpu_socket(center: Vector3, radius: float) -> void:
	for side in [-1, 1]:
		_add_box(center + Vector3(float(side) * radius, 0.16, 0), Vector3(0.55, 0.32, radius * 2.0), mat_amber, false)
		_add_box(center + Vector3(0, 0.16, float(side) * radius), Vector3(radius * 2.0, 0.32, 0.55), mat_amber, false)
	for x in range(-3, 4):
		for z in range(-3, 4):
			_add_box(center + Vector3(float(x) * radius * 0.22, 0.34, float(z) * radius * 0.22), Vector3(0.10, 0.08, 0.10), mat_white, false)
	_add_box(center + Vector3(0, 0.30, 0), Vector3(radius * 0.9, 0.16, radius * 0.9), mat_black, false)
	_add_box(center + Vector3(0, 0.40, 0), Vector3(radius * 0.55, 0.12, radius * 0.55), mat_green, false)


func _add_trace(start: Vector3, finish: Vector3, width: float = 0.12) -> void:
	var mid := (start + finish) * 0.5
	var length := start.distance_to(finish)
	var line := _add_box(mid, Vector3(width, 0.035, length), mat_cyan, false)
	if absf(finish.x - start.x) > 0.1:
		line.rotation_degrees.y = rad_to_deg(atan2(finish.x - start.x, finish.z - start.z))


