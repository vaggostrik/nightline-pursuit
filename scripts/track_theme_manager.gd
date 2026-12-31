class_name TrackThemeManager
extends Node

signal theme_changed(theme_id: int, theme_name: String)

const THEME_NAMES: Array[String] = [
	"SUNSET COAST",
	"MIDNIGHT NEON",
	"MOUNTAIN RALLY"
]

@onready var track: CurvedTrackBuilder = get_node("../CurvedTrackBuilder")
@onready var world_environment: WorldEnvironment = get_node("../WorldEnvironment")
@onready var sun: DirectionalLight3D = get_node("../DirectionalLight3D")
@onready var ground: MeshInstance3D = get_node("../Ground")
@onready var drift_arena: DriftArena = get_node("../DriftArena")
@onready var weather: Weather = get_node("../Weather")

var active_theme_id: int = 2
# Sky-driven ambient energy per stage (image-based light from the panorama).
const HDRI_AMBIENT_ENERGY := {1: 1.2, 2: 4.0, 3: 1.2}
var drift_mode: bool = false
var _theme_scenery: Node3D


func _ready() -> void:
	_theme_scenery = Node3D.new()
	_theme_scenery.name = "ThemeScenery"
	add_child(_theme_scenery)
	apply_theme(active_theme_id, false)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed("theme_1"):
		apply_theme(1)
	elif event.is_action_pressed("theme_2"):
		apply_theme(2)
	elif event.is_action_pressed("theme_3"):
		apply_theme(3)


func apply_theme(theme_id: int, notify: bool = true) -> void:
	active_theme_id = clampi(theme_id, 1, 3)
	var environment := world_environment.environment
	var sky_material := ProceduralSkyMaterial.new()
	var ground_material := StandardMaterial3D.new()
	ground_material.roughness = 1.0
	environment.background_mode = Environment.BG_SKY
	environment.ssao_enabled = false
	environment.ssr_enabled = false
	environment.ssr_max_steps = 32
	environment.ssr_fade_in = 0.12
	environment.ssr_fade_out = 1.2
	environment.ssr_depth_tolerance = 0.3
	environment.volumetric_fog_enabled = false
	environment.glow_enabled = false
	environment.fog_enabled = false
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.45
	environment.tonemap_white = 0.9
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.06
	environment.adjustment_saturation = 1.08

	match active_theme_id:
		1:
			sky_material.sky_top_color = Color(0.18, 0.1, 0.36)
			sky_material.sky_horizon_color = Color(1.0, 0.43, 0.22)
			sky_material.ground_bottom_color = Color(0.15, 0.25, 0.3)
			sky_material.ground_horizon_color = Color(0.95, 0.56, 0.34)
			environment.ambient_light_color = Color(0.72, 0.62, 0.62)
			environment.ambient_light_energy = 0.72
			# Warm golden-hour haze: a depth cue plus a punchier grade (no glow
			# or extra lights, so the cost stays at the existing fog pass).
			environment.fog_enabled = true
			environment.fog_light_color = Color(1.0, 0.6, 0.42)
			environment.fog_density = 0.0016
			environment.fog_sky_affect = 0.25
			environment.adjustment_saturation = 1.2
			environment.adjustment_contrast = 1.12
			sun.light_color = Color(1.0, 0.72, 0.43)
			sun.light_energy = 1.35
			sun.rotation_degrees = Vector3(-12.0, -25.0, 0.0)
			ground_material.albedo_color = Color(0.22, 0.32, 0.23)
		2:
			# Realistic night: neutral blue sky and haze, natural colour, and a
			# softer neon glow, so the city reads as a real place and not an arcade.
			sky_material.sky_top_color = Color(0.02, 0.03, 0.06)
			sky_material.sky_horizon_color = Color(0.07, 0.09, 0.13)
			sky_material.ground_bottom_color = Color(0.02, 0.025, 0.035)
			sky_material.ground_horizon_color = Color(0.06, 0.07, 0.09)
			environment.ambient_light_color = Color(0.72, 0.78, 0.86)
			environment.ambient_light_energy = 1.3
			environment.glow_enabled = true
			environment.glow_intensity = 0.3
			environment.glow_strength = 0.6
			environment.glow_bloom = 0.05
			environment.adjustment_saturation = 0.92
			environment.adjustment_contrast = 1.04
			# Cool, neutral night haze.
			environment.fog_enabled = true
			environment.fog_light_color = Color(0.07, 0.09, 0.12)
			environment.fog_density = 0.0035
			environment.fog_sky_affect = 0.35
			sun.light_color = Color(0.7, 0.76, 0.9)
			sun.light_energy = 0.6
			sun.rotation_degrees = Vector3(-30.0, 15.0, 0.0)
			ground_material.albedo_color = Color(0.05, 0.055, 0.065)
		3:
			sky_material.sky_top_color = Color(0.25, 0.42, 0.58)
			sky_material.sky_horizon_color = Color(0.67, 0.76, 0.78)
			sky_material.ground_bottom_color = Color(0.28, 0.31, 0.27)
			sky_material.ground_horizon_color = Color(0.65, 0.7, 0.67)
			environment.ambient_light_color = Color(0.65, 0.72, 0.72)
			environment.ambient_light_energy = 0.82
			environment.fog_enabled = true
			environment.fog_light_color = Color(0.65, 0.75, 0.78)
			environment.fog_density = 0.0015
			sun.light_color = Color(0.9, 0.96, 1.0)
			sun.light_energy = 1.05
			sun.rotation_degrees = Vector3(-35.0, -20.0, 0.0)
			ground_material.albedo_color = Color(0.27, 0.3, 0.23)

	# Image-based lighting on every stage: a generated panorama is the backdrop
	# and also drives the ambient light, so the scene is lit by its own sky.
	var panorama_script = preload("res://scripts/night_panorama.gd")
	var panorama_sky := PanoramaSkyMaterial.new()
	panorama_sky.panorama = panorama_script.texture(active_theme_id)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 1.0
	environment.ambient_light_energy = HDRI_AMBIENT_ENERGY[active_theme_id]
	var sky := Sky.new()
	sky.sky_material = panorama_sky
	environment.sky = sky
	sun.shadow_enabled = false
	ground.material_override = ground_material
	weather.set_rain(active_theme_id == 2 and not drift_mode)
	track.apply_theme(active_theme_id)
	_update_existing_scenery_visibility()
	if drift_mode:
		_set_procedural_track_visible(false)
	_clear_theme_scenery()
	match active_theme_id:
		1:
			_build_ocean()
			_build_palms()
		2:
			_build_city()
		3:
			_build_rally_rocks()
	if notify:
		theme_changed.emit(active_theme_id, THEME_NAMES[active_theme_id - 1])


func get_theme_name(theme_id: int = active_theme_id) -> String:
	return THEME_NAMES[clampi(theme_id, 1, 3) - 1]


func set_drift_arena_active(active: bool) -> void:
	drift_mode = active
	drift_arena.set_active(active)
	weather.set_rain(not active and active_theme_id == 2)
	_set_procedural_track_visible(not active)
	_theme_scenery.visible = not active
	if not active:
		_update_existing_scenery_visibility()


func _set_procedural_track_visible(is_visible: bool) -> void:
	for node_name in [
		"CurvedTrackBuilder",
		"Ground",
		"GroundCollision",
		"Road",
		"LeftEdgeLine",
		"RightEdgeLine",
		"GrandPrixGate"
	]:
		var node := get_parent().get_node_or_null(node_name)
		if node != null:
			node.visible = is_visible
			_set_collision_tree_enabled(node, is_visible)
	for child in get_parent().get_children():
		if child.name.begins_with("Tree") or child.name.begins_with("Hill") or child.name.begins_with("CenterDash"):
			child.visible = is_visible


func _set_collision_tree_enabled(node: Node, enabled: bool) -> void:
	if node is CollisionObject3D:
		node.collision_layer = 1 if enabled else 0
		node.collision_mask = 1 if enabled else 0
	for child in node.get_children():
		_set_collision_tree_enabled(child, enabled)


func _update_existing_scenery_visibility() -> void:
	if drift_mode:
		_set_procedural_track_visible(false)
		return
	var show_mountain_scenery := active_theme_id == 3
	for node in get_tree().get_nodes_in_group("track_pines"):
		node.visible = show_mountain_scenery
	for node in get_tree().get_nodes_in_group("track_mountains"):
		node.visible = show_mountain_scenery
	for child in get_parent().get_children():
		if child.name.begins_with("Tree"):
			child.visible = show_mountain_scenery
		elif child.name.begins_with("Hill"):
			child.visible = show_mountain_scenery


func _clear_theme_scenery() -> void:
	for child in _theme_scenery.get_children():
		_theme_scenery.remove_child(child)
		child.queue_free()


func _build_ocean() -> void:
	var ocean := MeshInstance3D.new()
	ocean.name = "CoastalOcean"
	var plane := PlaneMesh.new()
	plane.size = Vector2(700.0, 3600.0)
	ocean.mesh = plane
	ocean.position = Vector3(430.0, -0.86, -1500.0)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.035, 0.34, 0.58)
	water.roughness = 0.28
	water.metallic = 0.18
	ocean.material_override = water
	_theme_scenery.add_child(ocean)

	var sun_mesh := SphereMesh.new()
	sun_mesh.radial_segments = 12
	sun_mesh.rings = 6
	sun_mesh.radius = 34.0
	sun_mesh.height = 68.0
	var sun_material := StandardMaterial3D.new()
	sun_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sun_material.albedo_color = Color(1.0, 0.56, 0.22)
	var sunset_sun := MeshInstance3D.new()
	sunset_sun.name = "LowSun"
	sunset_sun.mesh = sun_mesh
	sunset_sun.material_override = sun_material
	sunset_sun.position = Vector3(150.0, 150.0, -1350.0)
	_theme_scenery.add_child(sunset_sun)


func _build_palms() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.25
	trunk_mesh.height = 2.0
	trunk_mesh.radial_segments = 6
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.16, 0.12, 3.8)
	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color(0.38, 0.22, 0.12)
	var leaf_material := StandardMaterial3D.new()
	leaf_material.albedo_color = Color(0.12, 0.38, 0.23)
	var trunk_transforms: Array[Transform3D] = []
	var leaf_transforms: Array[Transform3D] = []

	var distance := 110.0
	var palm_index := 0
	while distance < track.route_curve.get_baked_length() - 70.0:
		var pose := track.get_course_transform(distance, 24.0)
		var base := pose.origin
		base.y = track.get_ground_height(base.x, base.z)
		var yaw := _yaw_from_basis(pose.basis)
		var height := 5.5 + float(palm_index % 3) * 0.65
		trunk_transforms.append(
			Transform3D(
				Basis(Vector3.UP, yaw).scaled(Vector3(1.0, height * 0.5, 1.0)),
				base + Vector3.UP * (height * 0.5)
			)
		)
		for frond in range(5):
			var leaf_basis := Basis(Vector3.UP, yaw)
			leaf_basis = leaf_basis.rotated(Vector3.RIGHT, 0.55)
			leaf_basis = leaf_basis.rotated(Vector3.UP, TAU * float(frond) / 5.0)
			leaf_transforms.append(
				Transform3D(
					leaf_basis.scaled(Vector3(1.0, 1.0, 1.0)),
					base + Vector3.UP * height
				)
			)
		distance += 230.0
		palm_index += 1

	_add_multimesh("PalmTrunks", trunk_mesh, trunk_material, trunk_transforms)
	_add_multimesh("PalmFronds", leaf_mesh, leaf_material, leaf_transforms)


## Kenney City Kit (Commercial) buildings. Each GLB is one mesh with one
## material, so each model type becomes one MultiMesh. Sizes are the measured
## bounds in GLB units (origin at the base, centred on the footprint).
## CITY_MODEL_SCALE turns units into metres: at 10 m per unit the models match
## the old box towers (22–88 m tall, 14–26 m wide).
const CITY_MODEL_DIR := "res://assets/city/kenney_commercial/GLB format/"
const CITY_MODEL_SCALE: float = 10.0
const CITY_AWNING_PATH := "res://assets/city/kenney_commercial/GLB format/detail-awning-wide.glb"
## Height of the awning above the street, in model units (2.5 m at 10 m per unit).
const CITY_AWNING_HEIGHT: float = 0.25
const CITY_MODELS: Array = [
	{"file": "building-skyscraper-b.glb", "size": Vector3(1.36, 4.48, 1.36)},
	{"file": "building-skyscraper-d.glb", "size": Vector3(1.28, 5.47, 1.39)},
	{"file": "building-m.glb", "size": Vector3(1.24, 3.15, 1.24)},
	{"file": "building-n.glb", "size": Vector3(2.32, 2.48, 1.82)},
	{"file": "building-l.glb", "size": Vector3(1.37, 2.27, 1.4)},
	{"file": "building-j.glb", "size": Vector3(2.08, 1.69, 1.34)},
]


func _build_city() -> void:
	var building_meshes := _load_city_meshes()
	var awning_mesh := _load_detail_mesh(CITY_AWNING_PATH)
	var building_transforms: Array = []
	for _model in CITY_MODELS:
		var bucket: Array[Transform3D] = []
		building_transforms.append(bucket)
	var awning_transforms: Array[Transform3D] = []

	var distance := 120.0
	var building_index := 0
	while distance < 2900.0:
		for side_index in range(2):
			var side_sign := -1.0 if side_index == 0 else 1.0
			var side_offset: float = side_sign * (34.0 + float(building_index % 4) * 9.0)
			var pose := track.get_course_transform(distance, side_offset)
			var yaw := _yaw_from_basis(pose.basis)
			var model_index := building_index % CITY_MODELS.size()
			var model_size: Vector3 = CITY_MODELS[model_index]["size"] * CITY_MODEL_SCALE
			var width := model_size.x
			var depth := model_size.z
			var height := model_size.y
			var base_y := track.get_ground_height(pose.origin.x, pose.origin.z)
			var building_basis := Basis(Vector3.UP, yaw)
			(building_transforms[model_index] as Array[Transform3D]).append(
				Transform3D(
					building_basis.scaled(Vector3.ONE * CITY_MODEL_SCALE),
					Vector3(pose.origin.x, base_y, pose.origin.z)
				)
			)
			# Street-level awning on the road-facing wall, kitbashed onto the building
			# model. Its width runs along the street and it projects toward the road.
			var toward_road: float = -signf(side_offset)
			var awning_yaw: float = PI * 0.5 if toward_road > 0.0 else -PI * 0.5
			var awning_basis := building_basis * Basis(Vector3.UP, awning_yaw)
			var awning_local := Vector3(toward_road * (width * 0.5 + 0.1), CITY_AWNING_HEIGHT, 0.0)
			awning_transforms.append(
				Transform3D(
					awning_basis.scaled(Vector3.ONE * CITY_MODEL_SCALE),
					Vector3(pose.origin.x, base_y, pose.origin.z) + building_basis * awning_local
				)
			)
			building_index += 1
		distance += 110.0

	for model_index in range(CITY_MODELS.size()):
		var city_mesh: Mesh = building_meshes[model_index]
		if city_mesh == null:
			continue
		_add_multimesh(
			"NeonBuildings%d" % model_index,
			city_mesh,
			null,
			building_transforms[model_index] as Array[Transform3D]
		)
	if awning_mesh != null:
		_add_multimesh("CityAwnings", awning_mesh, null, awning_transforms)

	var lamp_mesh := CylinderMesh.new()
	lamp_mesh.top_radius = 0.07
	lamp_mesh.bottom_radius = 0.13
	lamp_mesh.height = 2.0
	lamp_mesh.radial_segments = 5
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radial_segments = 6
	bulb_mesh.rings = 3
	bulb_mesh.radius = 0.35
	bulb_mesh.height = 0.7
	var lamp_material := StandardMaterial3D.new()
	lamp_material.albedo_color = Color(0.13, 0.15, 0.23)
	var bulb_material := StandardMaterial3D.new()
	bulb_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Realistic night: warm streetlamp heads instead of cyan neon.
	bulb_material.albedo_color = Color(1.0, 0.86, 0.6)
	bulb_material.emission_enabled = true
	bulb_material.emission = Color(1.0, 0.84, 0.56)
	bulb_material.emission_energy_multiplier = 1.2
	var lamp_transforms: Array[Transform3D] = []
	var bulb_transforms: Array[Transform3D] = []
	var pool_transforms: Array[Transform3D] = []
	distance = 60.0
	var lamp_index := 0
	while distance < 2900.0:
		for side_index in range(2):
			var side_sign := -1.0 if side_index == 0 else 1.0
			var pose := track.get_course_transform(distance, side_sign * 11.5)
			var base := pose.origin
			base.y = track.get_ground_height(base.x, base.z)
			var yaw := _yaw_from_basis(pose.basis)
			var lamp_basis := Basis(Vector3.UP, yaw)
			lamp_transforms.append(
				Transform3D(
					lamp_basis.scaled(Vector3(1.0, 4.0, 1.0)),
					base + Vector3.UP * 4.0
				)
			)
			bulb_transforms.append(
				Transform3D(Basis.IDENTITY, base + Vector3.UP * 8.0)
			)
			var road_pose := track.get_course_transform(distance, side_sign * 5.0)
			pool_transforms.append(
				Transform3D(
					Basis.IDENTITY.scaled(Vector3(2.6, 1.0, 2.6)),
					road_pose.origin - Vector3.UP * 0.645
				)
			)
		distance += 95.0
		lamp_index += 1
	_add_multimesh("NeonLampPosts", lamp_mesh, lamp_material, lamp_transforms)
	_add_multimesh("NeonLampBulbs", bulb_mesh, bulb_material, bulb_transforms)
	var pool_mesh := PlaneMesh.new()
	pool_mesh.size = Vector2(1.0, 1.0)
	var pool_material := _make_neon_material(Color(1.0, 0.84, 0.6), 0.35)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var pool_texture := GradientTexture2D.new()
	pool_texture.gradient = gradient
	pool_texture.fill = GradientTexture2D.FILL_RADIAL
	pool_texture.fill_from = Vector2(0.5, 0.5)
	pool_texture.fill_to = Vector2(1.0, 0.5)
	pool_texture.width = 64
	pool_texture.height = 64
	pool_material.albedo_texture = pool_texture
	pool_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_add_multimesh("NeonLightPools", pool_mesh, pool_material, pool_transforms)


func _make_neon_material(color: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(color, alpha)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.5
	if alpha < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _build_rally_rocks() -> void:
	var rock_mesh := CylinderMesh.new()
	rock_mesh.top_radius = 0.0
	rock_mesh.bottom_radius = 1.0
	rock_mesh.height = 2.0
	rock_mesh.radial_segments = 6
	var rock_material := StandardMaterial3D.new()
	rock_material.albedo_color = Color(0.32, 0.28, 0.21)
	rock_material.roughness = 1.0
	var transforms: Array[Transform3D] = []
	var distance := 75.0
	var index := 0
	while distance < track.route_curve.get_baked_length() - 25.0:
		var side_sign := -1.0 if index % 2 == 0 else 1.0
		var pose := track.get_course_transform(distance, side_sign * 19.0)
		var size := 3.0 + float(index % 4)
		var position := pose.origin
		position.y = track.get_ground_height(position.x, position.z)
		position.y += size * 0.5
		var yaw := _yaw_from_basis(pose.basis)
		transforms.append(
			Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(size, size * 0.65, size)), position)
		)
		distance += 85.0
		index += 1
	_add_multimesh("RallyRocks", rock_mesh, rock_material, transforms)




func _make_multimesh(
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D]
) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _add_multimesh(
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D]
) -> void:
	_theme_scenery.add_child(_make_multimesh(node_name, mesh, material, transforms))


## One mesh per CITY_MODELS entry, in the same order. A failed load leaves a
## null slot, which _build_city skips instead of aborting the theme.
func _load_detail_mesh(path: String) -> Mesh:
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Track city: could not load %s" % path)
		return null
	var instance := scene.instantiate()
	var mesh_node := _find_first_mesh(instance)
	var mesh: Mesh = mesh_node.mesh if mesh_node != null else null
	instance.free()
	return mesh


func _load_city_meshes() -> Array[Mesh]:
	var meshes: Array[Mesh] = []
	for model in CITY_MODELS:
		var mesh: Mesh = null
		var scene := load(CITY_MODEL_DIR + model["file"]) as PackedScene
		if scene != null:
			var instance := scene.instantiate()
			var mesh_node := _find_first_mesh(instance)
			if mesh_node != null:
				mesh = mesh_node.mesh
			instance.free()
		if mesh == null:
			push_warning("Track city: could not load %s" % model["file"])
		meshes.append(mesh)
	return meshes


static func _find_first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var found := _find_first_mesh(child)
		if found != null:
			return found
	return null


func _yaw_from_basis(basis: Basis) -> float:
	var forward := -basis.z
	return atan2(-forward.x, -forward.z)
