class_name CurvedTrackBuilder
extends Node3D

const TUNNEL_LENGTH: float = 120.0

const COURSE_LENGTH: float = 1000.0
const START_Z: float = 10.0
const STRAIGHT_LENGTH: float = 100.0
const EXTENSION_LENGTH: float = COURSE_LENGTH - STRAIGHT_LENGTH
const TERRAIN_CELL: float = 20.0
const TERRAIN_MIN_X: float = -400.0
const TERRAIN_MAX_X: float = 400.0
const TERRAIN_MIN_Z: float = -700.0
const TERRAIN_MAX_Z: float = 220.0
const TERRAIN_STAMP_RADIUS: float = 110.0
const TERRAIN_BLEND_START: float = 8.0
const TERRAIN_BLEND_END: float = 100.0
const TERRAIN_MOUNTAIN_HEIGHT: float = 110.0
## Road banking: tilt into corners. Slope = gain * curvature, capped at ROAD_BANK_MAX.
const ROAD_BANK_GAIN: float = 3.0
const ROAD_BANK_MAX: float = 0.08
## How far the lowest road edge can drop below the centre line (used by the terrain stamp).
const ROAD_BANK_EDGE_DROP: float = 7.0 * ROAD_BANK_MAX
const TERRAIN_SAMPLE_STEP: float = 6.0

@export var road_width: float = 14.0

var route_curve: Curve3D
var _road_material: StandardMaterial3D
var _road_instance: MeshInstance3D
var _edge_material: StandardMaterial3D
var _center_material: StandardMaterial3D
var _bridge_material: StandardMaterial3D
var _mountain_material: StandardMaterial3D
var _guardrail_material: StandardMaterial3D
var _curb_a_material: StandardMaterial3D
var _curb_b_material: StandardMaterial3D
var _reflection_left: MeshInstance3D
var _puddles: MeshInstance3D
var _reflection_right: MeshInstance3D
var _edge_markings: MeshInstance3D
var _center_markings: MeshInstance3D
var _garage_mode: bool = false
var _real_reflections: bool = false
var _last_theme: int = 1
var _terrain_material: StandardMaterial3D
var _tunnel_start: float = 400.0
var _tunnel_end: float = 560.0
var _terrain_noise: FastNoiseLite
var _terrain_cols: int = 0
var _terrain_rows: int = 0
var _terrain_heights: PackedFloat32Array


func _ready() -> void:
	_create_materials()
	route_curve = _make_track_curve()
	_build_curved_road()
	_build_puddles()
	_build_neon_reflections()
	_build_terrain()
	_build_curbs()
	_build_guardrails()
	_find_tunnel_range()
	_build_forest()
	_build_tunnel()
	_build_finish_gate()


func _create_materials() -> void:
	_road_material = StandardMaterial3D.new()
	_road_material.albedo_color = Color(0.19, 0.21, 0.23, 1.0)
	_road_material.roughness = 1.0

	_edge_material = StandardMaterial3D.new()
	_edge_material.albedo_color = Color(0.88, 0.88, 0.78, 1.0)
	_edge_material.roughness = 1.0

	_center_material = StandardMaterial3D.new()
	_center_material.albedo_color = Color(1.0, 0.72, 0.16, 1.0)
	_center_material.roughness = 1.0

	_bridge_material = StandardMaterial3D.new()
	_bridge_material.albedo_color = Color(0.72, 0.76, 0.78, 1.0)
	_bridge_material.roughness = 0.85

	_guardrail_material = StandardMaterial3D.new()
	_guardrail_material.albedo_color = Color(0.72, 0.76, 0.8, 1.0)
	_guardrail_material.roughness = 0.76

	_curb_a_material = StandardMaterial3D.new()
	_curb_a_material.albedo_color = Color(0.9, 0.93, 0.96, 1.0)
	_curb_a_material.roughness = 0.82
	_curb_b_material = StandardMaterial3D.new()
	# Realistic night: muted red kerb, like a real city road, not a cyan neon strip.
	_curb_b_material.albedo_color = Color(0.5, 0.15, 0.13, 1.0)
	_curb_b_material.roughness = 0.82


	_mountain_material = StandardMaterial3D.new()
	_mountain_material.albedo_color = Color(0.28, 0.39, 0.3, 1.0)
	_mountain_material.roughness = 1.0


func _make_track_curve() -> Curve3D:
	# A closed circuit shaped like a rounded rectangle. Its west edge is the
	# start straight (x = 0): the course leaves it heading north, loops
	# clockwise (east, south, west) and rejoins the same straight from the
	# south, heading north again. The end of a lap is exactly the start of the
	# next one, and no part of the road overlaps another (no fork, no U-turn).
	# The loop width is bisected so the whole circuit is COURSE_LENGTH long.
	var low := 60.0
	var high := 400.0
	for _iteration in range(40):
		var middle := (low + high) * 0.5
		if _loop_curve(middle).get_baked_length() < EXTENSION_LENGTH:
			low = middle
		else:
			high = middle
	return _loop_curve((low + high) * 0.5)


func _loop_curve(width: float) -> Curve3D:
	const NORTH_Z := -215.0
	const SOUTH_Z := 105.0
	const R_NW := 55.0
	const R_NE := 70.0
	const R_SE := 60.0
	const R_SW := 55.0
	var diagonal := 0.70710678
	var points: Array[Vector3] = [
		Vector3(0.0, -0.25, START_Z - STRAIGHT_LENGTH),
		# north-west corner
		Vector3(0.0, 2.0, NORTH_Z + R_NW),
		Vector3(R_NW - R_NW * diagonal, 7.0, NORTH_Z + R_NW - R_NW * diagonal),
		Vector3(R_NW, 12.0, NORTH_Z),
		# north edge (slight bow)
		Vector3((R_NW + width - R_NE) * 0.5, 18.0, NORTH_Z - 8.0),
		# north-east corner
		Vector3(width - R_NE, 22.0, NORTH_Z),
		Vector3(width - R_NE + R_NE * diagonal, 22.0, NORTH_Z + R_NE - R_NE * diagonal),
		Vector3(width, 19.0, NORTH_Z + R_NE),
		# east edge (the tunnel stretch), bowing outwards
		Vector3(width + 12.0, 14.0, (NORTH_Z + R_NE + SOUTH_Z - R_SE) * 0.5),
		# south-east corner
		Vector3(width, 8.0, SOUTH_Z - R_SE),
		Vector3(width - R_SE + R_SE * diagonal, 3.0, SOUTH_Z - R_SE + R_SE * diagonal),
		Vector3(width - R_SE, 0.0, SOUTH_Z),
		# south edge
		Vector3((R_SW + width - R_SE) * 0.5, -0.25, SOUTH_Z + 6.0),
		# south-west corner, back onto the start straight
		Vector3(R_SW, -0.25, SOUTH_Z),
		Vector3(R_SW - R_SW * diagonal, -0.25, SOUTH_Z - R_SW + R_SW * diagonal),
		Vector3(0.0, -0.25, SOUTH_Z - R_SW),
		Vector3(0.0, -0.25, START_Z)
	]
	return _curve_from_points(points)


func _curve_from_points(points: Array[Vector3]) -> Curve3D:
	var curve := Curve3D.new()
	curve.bake_interval = 1.5

	for index in range(points.size()):
		var point := points[index]
		var in_handle := Vector3.ZERO
		var out_handle := Vector3.ZERO
		if index > 0 and index < points.size() - 1:
			var tangent := (points[index + 1] - points[index - 1]).normalized()
			var handle_length := minf(
				point.distance_to(points[index - 1]),
				point.distance_to(points[index + 1])
			) * 0.32
			in_handle = -tangent * handle_length
			out_handle = tangent * handle_length
		elif index == 0:
			out_handle = (points[index + 1] - point) / 3.0
		else:
			in_handle = (points[index - 1] - point) / 3.0
		curve.add_point(point, in_handle, out_handle)

	return curve


func _scale_curve(source: Curve3D, factor: float) -> Curve3D:
	var scaled := Curve3D.new()
	scaled.bake_interval = source.bake_interval
	var origin := source.get_point_position(0)
	for index in range(source.point_count):
		var point := origin + (source.get_point_position(index) - origin) * factor
		scaled.add_point(
			point,
			source.get_point_in(index) * factor,
			source.get_point_out(index) * factor
		)
	return scaled


func _build_curved_road() -> void:
	var road_mesh := _make_road_mesh(route_curve)
	var road_instance := MeshInstance3D.new()
	_road_instance = road_instance
	road_instance.name = "ThreeKilometerRoadMesh"
	road_instance.mesh = road_mesh
	road_instance.material_override = _road_material
	road_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road_instance)

	var road_body := StaticBody3D.new()
	road_body.name = "MountainRoadCollision"
	add_child(road_body)
	# Exact road surface: no chord steps between the old 18 m boxes.
	var road_shape := ConcavePolygonShape3D.new()
	road_shape.backface_collision = true
	road_shape.set_faces(road_mesh.get_faces())
	var road_collision := CollisionShape3D.new()
	road_collision.shape = road_shape
	road_body.add_child(road_collision)

	var edge_markings := MeshInstance3D.new()
	edge_markings.name = "MountainRoadEdgeMarkings"
	edge_markings.mesh = _make_markings_mesh(route_curve, true)
	edge_markings.material_override = _edge_material
	add_child(edge_markings)
	_edge_markings = edge_markings

	var center_markings := MeshInstance3D.new()
	center_markings.name = "MountainRoadCenterMarkings"
	center_markings.mesh = _make_markings_mesh(route_curve, false)
	center_markings.material_override = _center_material
	add_child(center_markings)
	_center_markings = center_markings


func _build_puddles() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for index in range(70):
		var distance := rng.randf_range(30.0, route_curve.get_baked_length() - 30.0)
		var lateral := rng.randf_range(-3.6, 3.6)
		var center := _road_surface_point(route_curve.sample_baked(distance, true))
		var side := _road_side(route_curve, distance)
		var forward := _curve_tangent(distance)
		center += side * lateral + _road_bank_offset(route_curve, distance, lateral)
		center.y += 0.012
		var radius := rng.randf_range(0.7, 1.7)
		for segment in range(12):
			var angle_a := TAU * float(segment) / 12.0
			var angle_b := TAU * float(segment + 1) / 12.0
			var edge_a := center + side * (cos(angle_a) * radius) + forward * (sin(angle_a) * radius)
			var edge_b := center + side * (cos(angle_b) * radius) + forward * (sin(angle_b) * radius)
			for corner in [
				[center, Vector2(0.5, 0.5)],
				[edge_a, Vector2(0.5 + 0.5 * cos(angle_a), 0.5 + 0.5 * sin(angle_a))],
				[edge_b, Vector2(0.5 + 0.5 * cos(angle_b), 0.5 + 0.5 * sin(angle_b))]
			]:
				surface.set_uv(corner[1])
				surface.add_vertex(corner[0])
	surface.generate_normals()
	_puddles = MeshInstance3D.new()
	_puddles.name = "WetPuddles"
	_puddles.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = _make_puddle_reflection_texture()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_puddles.material_override = material
	_puddles.visible = false
	add_child(_puddles)


func _make_puddle_reflection_texture() -> ImageTexture:
	# Fake sky reflection: radial soft mask over a night-sky vertical ramp.
	var image := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var horizon := Color(0.34, 0.12, 0.42)
	var zenith := Color(0.05, 0.06, 0.16)
	for y in range(96):
		for x in range(96):
			var dx := (float(x) + 0.5) / 96.0 - 0.5
			var dy := (float(y) + 0.5) / 96.0 - 0.5
			var mask := smoothstep(0.62, 0.2, Vector2(dx, dy).length() * 2.0)
			var color := horizon.lerp(zenith, float(y) / 95.0)
			image.set_pixel(x, y, Color(color.r, color.g, color.b, mask * 0.85))
	return ImageTexture.create_from_image(image)


func _build_neon_reflections() -> void:
	# Fake wet-road reflections: glowing ribbons inside the lane edges.
	# Realistic night: wet-road sheen in cool neutral tones instead of arcade neon.
	_reflection_left = _make_reflection_ribbon(-5.9, Color(0.55, 0.68, 0.8))
	_reflection_right = _make_reflection_ribbon(5.9, Color(0.62, 0.66, 0.72))
	_reflection_left.visible = false
	_reflection_right.visible = false


func _make_reflection_ribbon(lane_offset: float, color: Color) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var distance := 0.0
	var length := route_curve.get_baked_length()
	while distance < length:
		var next_distance := minf(distance + 3.0, length)
		_add_quad(
			surface,
			_reflection_point(distance, lane_offset - 0.28),
			_reflection_point(distance, lane_offset + 0.28),
			_reflection_point(next_distance, lane_offset - 0.28),
			_reflection_point(next_distance, lane_offset + 0.28)
		)
		distance = next_distance
	surface.generate_normals()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(color, 0.22)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.25
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var instance := MeshInstance3D.new()
	instance.name = "NeonReflection"
	instance.mesh = surface.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


func _reflection_point(distance: float, lane_offset: float) -> Vector3:
	var center := _road_surface_point(route_curve.sample_baked(distance, true))
	var side := _road_side(route_curve, distance)
	return center + side * lane_offset + _road_bank_offset(route_curve, distance, lane_offset) + Vector3.UP * 0.012


func _build_terrain() -> void:
	_terrain_noise = FastNoiseLite.new()
	_terrain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_terrain_noise.frequency = 0.0022
	_terrain_noise.fractal_octaves = 3
	_terrain_cols = ceili((TERRAIN_MAX_X - TERRAIN_MIN_X) / TERRAIN_CELL) + 1
	_terrain_rows = ceili((TERRAIN_MAX_Z - TERRAIN_MIN_Z) / TERRAIN_CELL) + 1
	var count := _terrain_cols * _terrain_rows

	# Mountain ridges: ridged noise, only where a slow mask says there are
	# mountains. It shapes the far field only; the road stamp still rules near
	# the asphalt because the stamp takes the max of the two.
	var ridge_noise := FastNoiseLite.new()
	ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge_noise.frequency = 0.0031
	ridge_noise.fractal_octaves = 4
	ridge_noise.seed = 7
	var mask_noise := FastNoiseLite.new()
	mask_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	mask_noise.frequency = 0.0011
	mask_noise.seed = 11

	var far_heights := PackedFloat32Array()
	far_heights.resize(count)
	for row in range(_terrain_rows):
		for col in range(_terrain_cols):
			var world_x := TERRAIN_MIN_X + col * TERRAIN_CELL
			var world_z := TERRAIN_MIN_Z + row * TERRAIN_CELL
			var noise_value := _terrain_noise.get_noise_2d(world_x, world_z) * 0.5 + 0.5
			var hills := pow(noise_value, 1.8) * 85.0 - 6.0
			var ridge := clampf(ridge_noise.get_noise_2d(world_x, world_z) * 0.5 + 0.5, 0.0, 1.0)
			var mountain_mask := smoothstep(0.5, 0.72, mask_noise.get_noise_2d(world_x, world_z) * 0.5 + 0.5)
			var peaks := pow(ridge, 2.2) * mountain_mask * TERRAIN_MOUNTAIN_HEIGHT
			far_heights[row * _terrain_cols + col] = maxf(-0.8, hills + peaks)

	var nearest := PackedFloat32Array()
	nearest.resize(count)
	nearest.fill(INF)
	var target_heights := PackedFloat32Array()
	target_heights.resize(count)
	# Lowest road height each cell touches. A flat cell under a sloped road
	# otherwise pokes through the asphalt (the road dips below the cell).
	var road_floor := PackedFloat32Array()
	road_floor.resize(count)
	road_floor.fill(INF)
	var sample_distance := 0.0
	while sample_distance <= COURSE_LENGTH:
		var point := _course_sample(sample_distance)
		var target_y := point.y - 0.3
		var col_min := maxi(0, floori((point.x - TERRAIN_STAMP_RADIUS - TERRAIN_MIN_X) / TERRAIN_CELL))
		var col_max := mini(_terrain_cols - 1, ceili((point.x + TERRAIN_STAMP_RADIUS - TERRAIN_MIN_X) / TERRAIN_CELL))
		var row_min := maxi(0, floori((point.z - TERRAIN_STAMP_RADIUS - TERRAIN_MIN_Z) / TERRAIN_CELL))
		var row_max := mini(_terrain_rows - 1, ceili((point.z + TERRAIN_STAMP_RADIUS - TERRAIN_MIN_Z) / TERRAIN_CELL))
		for row in range(row_min, row_max + 1):
			for col in range(col_min, col_max + 1):
				var index := row * _terrain_cols + col
				var cell_x := TERRAIN_MIN_X + col * TERRAIN_CELL
				var cell_z := TERRAIN_MIN_Z + row * TERRAIN_CELL
				var distance := Vector2(cell_x - point.x, cell_z - point.z).length()
				if distance < TERRAIN_STAMP_RADIUS and distance < nearest[index]:
					nearest[index] = distance
					target_heights[index] = target_y
				if distance < TERRAIN_CELL:
					road_floor[index] = minf(road_floor[index], point.y - ROAD_BANK_EDGE_DROP)
		sample_distance += TERRAIN_SAMPLE_STEP

	_terrain_heights = PackedFloat32Array()
	_terrain_heights.resize(count)
	for index in range(count):
		var far_height := far_heights[index]
		if nearest[index] == INF:
			_terrain_heights[index] = far_height
		else:
			# Sink the cell 0.3 m under the lowest road point it touches.
			var target := target_heights[index]
			if road_floor[index] != INF:
				target = minf(target, road_floor[index] - 0.3)
			var rise := clampf((target - 15.0) / 40.0, 0.0, 1.0)
			# Slope climbs away from the road; flat right next to the asphalt.
			var bank := smoothstep(12.0, 88.0, nearest[index])
			var mountain_mass := target + 32.0 * rise * bank
			far_height = maxf(far_height, mountain_mass)
			var weight := smoothstep(TERRAIN_BLEND_START, TERRAIN_BLEND_END, nearest[index])
			_terrain_heights[index] = lerpf(target, far_height, weight)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(_terrain_rows - 1):
		for col in range(_terrain_cols - 1):
			_add_terrain_vertex(surface, col, row)
			_add_terrain_vertex(surface, col, row + 1)
			_add_terrain_vertex(surface, col + 1, row)
			_add_terrain_vertex(surface, col + 1, row)
			_add_terrain_vertex(surface, col, row + 1)
			_add_terrain_vertex(surface, col + 1, row + 1)
	var terrain_mesh := surface.commit()

	_terrain_material = StandardMaterial3D.new()
	_terrain_material.vertex_color_use_as_albedo = true
	_terrain_material.roughness = 1.0
	_terrain_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var terrain_instance := MeshInstance3D.new()
	terrain_instance.name = "TerrainMesh"
	terrain_instance.mesh = terrain_mesh
	terrain_instance.material_override = _terrain_material
	terrain_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain_instance)

	var terrain_body := StaticBody3D.new()
	terrain_body.name = "TerrainCollision"
	add_child(terrain_body)
	var terrain_shape := ConcavePolygonShape3D.new()
	terrain_shape.backface_collision = true
	terrain_shape.set_faces(terrain_mesh.get_faces())
	var terrain_collision := CollisionShape3D.new()
	terrain_collision.shape = terrain_shape
	terrain_body.add_child(terrain_collision)


func _terrain_vertex(col: int, row: int) -> Vector3:
	var height := _terrain_heights[row * _terrain_cols + col]
	return Vector3(TERRAIN_MIN_X + col * TERRAIN_CELL, height, TERRAIN_MIN_Z + row * TERRAIN_CELL)


func _add_terrain_vertex(surface: SurfaceTool, col: int, row: int) -> void:
	var point := _terrain_vertex(col, row)
	var left := _terrain_heights[row * _terrain_cols + maxi(col - 1, 0)]
	var right := _terrain_heights[row * _terrain_cols + mini(col + 1, _terrain_cols - 1)]
	var back := _terrain_heights[maxi(row - 1, 0) * _terrain_cols + col]
	var front := _terrain_heights[mini(row + 1, _terrain_rows - 1) * _terrain_cols + col]
	surface.set_normal(Vector3(left - right, 2.0 * TERRAIN_CELL, back - front).normalized())
	var normal := Vector3(left - right, 2.0 * TERRAIN_CELL, back - front).normalized()
	var color := Color(0.3, 0.46, 0.22).lerp(Color(0.16, 0.32, 0.17), clampf(point.y / 40.0, 0.0, 1.0))
	color = color.lerp(Color(0.4, 0.31, 0.22), clampf((point.y - 35.0) / 35.0, 0.0, 1.0))
	var steep := clampf((0.82 - normal.y) / 0.2, 0.0, 1.0)
	var high_rock := clampf((point.y - 75.0) / 40.0, 0.0, 1.0)
	color = color.lerp(Color(0.44, 0.42, 0.39), maxf(steep, high_rock))
	surface.set_color(color)
	surface.add_vertex(point)


func get_ground_height(x: float, z: float) -> float:
	var fx := clampf((x - TERRAIN_MIN_X) / TERRAIN_CELL, 0.0, float(_terrain_cols - 1))
	var fz := clampf((z - TERRAIN_MIN_Z) / TERRAIN_CELL, 0.0, float(_terrain_rows - 1))
	var col := mini(floori(fx), _terrain_cols - 2)
	var row := mini(floori(fz), _terrain_rows - 2)
	var tx := fx - col
	var tz := fz - row
	var h00 := _terrain_heights[row * _terrain_cols + col]
	var h10 := _terrain_heights[row * _terrain_cols + col + 1]
	var h01 := _terrain_heights[(row + 1) * _terrain_cols + col]
	var h11 := _terrain_heights[(row + 1) * _terrain_cols + col + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func _build_curbs() -> void:
	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(0.45, 0.11, 8.2)
	var light_transforms: Array[Transform3D] = []
	var color_transforms: Array[Transform3D] = []
	var segment_index := 0

	for straight_distance in range(0, int(STRAIGHT_LENGTH), 8):
		var point := Vector3(0.0, -0.25, START_Z - float(straight_distance))
		var basis := Basis.IDENTITY
		for side_index in range(2):
			var side_sign := -1.0 if side_index == 0 else 1.0
			var curb_position := point + Vector3(side_sign * 6.62, 0.33, 0.0)
			var transform := Transform3D(basis, curb_position)
			if segment_index % 2 == 0:
				light_transforms.append(transform)
			else:
				color_transforms.append(transform)
		segment_index += 1

	var distance := 0.0
	while distance < route_curve.get_baked_length():
		var point := route_curve.sample_baked(distance, true)
		var basis := Basis.looking_at(_curve_tangent(distance), Vector3.UP)
		var side := _road_side(route_curve, distance)
		for side_index in range(2):
			var side_sign := -1.0 if side_index == 0 else 1.0
			var curb_position := point + side * (side_sign * 6.62) + _road_bank_offset(route_curve, distance, side_sign * 6.62)
			curb_position.y += 0.33
			var transform := Transform3D(basis, curb_position)
			if segment_index % 2 == 0:
				light_transforms.append(transform)
			else:
				color_transforms.append(transform)
		distance += 8.0
		segment_index += 1

	var light_curbs := MultiMesh.new()
	light_curbs.transform_format = MultiMesh.TRANSFORM_3D
	light_curbs.mesh = curb_mesh
	light_curbs.instance_count = light_transforms.size()
	for index in range(light_transforms.size()):
		light_curbs.set_instance_transform(index, light_transforms[index])
	var light_instance := MultiMeshInstance3D.new()
	light_instance.name = "LightCurbBlocks"
	light_instance.multimesh = light_curbs
	light_instance.material_override = _curb_a_material
	add_child(light_instance)

	var color_curbs := MultiMesh.new()
	color_curbs.transform_format = MultiMesh.TRANSFORM_3D
	color_curbs.mesh = curb_mesh
	color_curbs.instance_count = color_transforms.size()
	for index in range(color_transforms.size()):
		color_curbs.set_instance_transform(index, color_transforms[index])
	var color_instance := MultiMeshInstance3D.new()
	color_instance.name = "ColorCurbBlocks"
	color_instance.multimesh = color_curbs
	color_instance.material_override = _curb_b_material
	add_child(color_instance)


func _build_guardrails() -> void:
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.2, 0.5, 1.0)
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.24, 1.0, 0.24)
	var post_transforms: Array[Transform3D] = []
	var rail_body := StaticBody3D.new()
	rail_body.name = "GuardrailCollision"
	add_child(rail_body)
	var rail_shape := BoxShape3D.new()
	rail_shape.size = Vector3(0.3, 0.9, 6.0)
	var distance := 0.0
	while distance < route_curve.get_baked_length():
		var center := route_curve.sample_baked(distance, true)
		var tangent := _curve_tangent(distance)
		var basis := Basis.looking_at(tangent, Vector3.UP)
		var side := _road_side(route_curve, distance)
		for side_index in range(2):
			var side_sign := -1.0 if side_index == 0 else 1.0
			var rail_position := center + side * (side_sign * 7.55) + _road_bank_offset(route_curve, distance, side_sign * 7.55)
			rail_position.y += 0.73
			post_transforms.append(Transform3D(basis, rail_position))

			var rail_collision := CollisionShape3D.new()
			rail_collision.shape = rail_shape
			rail_collision.transform = Transform3D(basis, rail_position + Vector3.UP * 0.05)
			rail_body.add_child(rail_collision)
		distance += 18.0

	# Dense, curve-following barrier so the car cannot leave the road and get stuck.
	var guard_distance := 0.0
	var guard_length := route_curve.get_baked_length()
	while guard_distance < guard_length:
		var guard_center := route_curve.sample_baked(guard_distance, true)
		var guard_tangent := _curve_tangent(guard_distance)
		var guard_basis := Basis.looking_at(guard_tangent, Vector3.UP)
		var guard_side := _road_side(route_curve, guard_distance)
		for side_index in range(2):
			var side_sign := -1.0 if side_index == 0 else 1.0
			var guard_position := guard_center + guard_side * (side_sign * 7.55) + _road_bank_offset(route_curve, guard_distance, side_sign * 7.55)
			guard_position.y += 0.55
			var guard_collision := CollisionShape3D.new()
			guard_collision.shape = rail_shape
			guard_collision.transform = Transform3D(guard_basis, guard_position)
			rail_body.add_child(guard_collision)
		guard_distance += 6.0

	# Visual only: rail collision boxes used to snag the car on curves.
	_build_guardrail_ribbons()

	var posts := MultiMesh.new()
	posts.transform_format = MultiMesh.TRANSFORM_3D
	posts.mesh = post_mesh
	posts.instance_count = post_transforms.size()
	for index in range(post_transforms.size()):
		posts.set_instance_transform(index, post_transforms[index])
	var post_instance := MultiMeshInstance3D.new()
	post_instance.name = "RoadsideRailPosts"
	post_instance.multimesh = posts
	post_instance.material_override = _guardrail_material
	add_child(post_instance)

	_build_start_straight_guardrails()


func _build_guardrail_ribbons() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := route_curve.get_baked_length()
	for side_sign in [-1.0, 1.0]:
		var distance := 0.0
		while distance < length:
			var next_distance := minf(distance + 2.0, length)
			_add_quad(
				surface,
				_guardrail_point(distance, side_sign, 0.3),
				_guardrail_point(distance, side_sign, 0.8),
				_guardrail_point(next_distance, side_sign, 0.3),
				_guardrail_point(next_distance, side_sign, 0.8)
			)
			distance = next_distance
	surface.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = "ContinuousGuardrailRibbon"
	instance.mesh = surface.commit()
	instance.material_override = _guardrail_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _guardrail_point(distance: float, side_sign: float, height: float) -> Vector3:
	var center := route_curve.sample_baked(distance, true)
	var side := _road_side(route_curve, distance)
	var point := center + side * (side_sign * 7.55) + _road_bank_offset(route_curve, distance, side_sign * 7.55)
	point.y += height
	return point


func _build_start_straight_guardrails() -> void:
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(0.2, 0.5, 100.0)
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.24, 1.0, 0.24)
	var body := StaticBody3D.new()
	body.name = "StartStraightGuardrailCollision"
	add_child(body)
	var rail_shape := BoxShape3D.new()
	rail_shape.size = Vector3(0.3, 0.72, 100.0)
	var post_transforms: Array[Transform3D] = []
	for side_sign in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		beam.position = Vector3(side_sign * 7.55, 0.5, -40.0)
		beam.mesh = beam_mesh
		beam.material_override = _guardrail_material
		add_child(beam)

		var collision := CollisionShape3D.new()
		collision.position = Vector3(side_sign * 7.55, 0.5, -40.0)
		collision.shape = rail_shape
		body.add_child(collision)
		for post_index in range(6):
			post_transforms.append(
				Transform3D(
					Basis.IDENTITY,
					Vector3(side_sign * 7.55, 0.25, -81.0 + float(post_index) * 18.0)
				)
			)
	var posts := MultiMesh.new()
	posts.transform_format = MultiMesh.TRANSFORM_3D
	posts.mesh = post_mesh
	posts.instance_count = post_transforms.size()
	for index in range(post_transforms.size()):
		posts.set_instance_transform(index, post_transforms[index])
	var post_instance := MultiMeshInstance3D.new()
	post_instance.name = "StartStraightRailPosts"
	post_instance.multimesh = posts
	post_instance.material_override = _guardrail_material
	add_child(post_instance)


func _make_road_mesh(curve: Curve3D) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mesh_step := 2.0
	var sample_count := ceili(curve.get_baked_length() / mesh_step)

	for index in range(sample_count):
		var start_offset := float(index) * mesh_step
		var end_offset := minf(start_offset + mesh_step, curve.get_baked_length())
		var start_point := _road_surface_point(curve.sample_baked(start_offset, true))
		var end_point := _road_surface_point(curve.sample_baked(end_offset, true))
		var start_side := _road_side(curve, start_offset)
		var end_side := _road_side(curve, end_offset)
		var half_width := road_width * 0.5
		var start_left := start_point - start_side * half_width + _road_bank_offset(curve, start_offset, -half_width)
		var start_right := start_point + start_side * half_width + _road_bank_offset(curve, start_offset, half_width)
		var end_left := end_point - end_side * half_width + _road_bank_offset(curve, end_offset, -half_width)
		var end_right := end_point + end_side * half_width + _road_bank_offset(curve, end_offset, half_width)
		var bottom_start_left := start_left - Vector3.UP * 0.5
		var bottom_start_right := start_right - Vector3.UP * 0.5
		var bottom_end_left := end_left - Vector3.UP * 0.5
		var bottom_end_right := end_right - Vector3.UP * 0.5
		_add_road_quad(
			surface,
			start_left,
			start_right,
			end_left,
			end_right,
			start_offset / 20.0,
			end_offset / 20.0
		)
		_add_quad(
			surface,
			bottom_start_right,
			bottom_start_left,
			bottom_end_right,
			bottom_end_left
		)
		_add_quad(
			surface,
			bottom_start_left,
			start_left,
			bottom_end_left,
			end_left
		)
		_add_quad(
			surface,
			start_right,
			bottom_start_right,
			end_right,
			bottom_end_right
		)

	surface.generate_normals()
	return surface.commit()


func _make_markings_mesh(curve: Curve3D, edge_markings: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var track_length := curve.get_baked_length()
	if edge_markings:
		var distance := 0.0
		while distance < track_length:
			var next_distance := minf(distance + 2.0, track_length)
			_add_ribbon(surface, curve, distance, next_distance, 0.12, -6.55, 0.014)
			_add_ribbon(surface, curve, distance, next_distance, 0.12, 6.55, 0.014)
			distance += 2.0
	else:
		var distance := 3.0
		while distance < track_length:
			_add_ribbon(surface, curve, distance, minf(distance + 4.2, track_length), 0.16, 0.0, 0.018)
			distance += 10.0

	surface.generate_normals()
	return surface.commit()


func apply_theme(theme_id: int) -> void:
	_last_theme = theme_id
	var road_color := Color(0.19, 0.21, 0.23, 1.0)
	var edge_color := Color(0.9, 0.9, 0.84, 1.0)
	var center_color := Color(1.0, 0.72, 0.16, 1.0)
	var road_roughness := 0.92
	if theme_id == 1:
		road_color = Color(0.2, 0.2, 0.21, 1.0)
		edge_color = Color(0.22, 0.73, 0.96, 1.0)
		center_color = Color(1.0, 0.78, 0.18, 1.0)
		road_roughness = 0.72
	elif theme_id == 2:
		# Realistic night: wet asphalt, muted paint, no neon glow.
		road_color = Color(0.2, 0.21, 0.23, 1.0)
		edge_color = Color(0.62, 0.64, 0.62, 1.0)
		center_color = Color(0.78, 0.62, 0.28, 1.0)
		road_roughness = 0.4
	elif theme_id == 3:
		road_color = Color(0.2, 0.2, 0.22, 1.0)
		edge_color = Color(0.9, 0.9, 0.84, 1.0)
		center_color = Color(0.94, 0.69, 0.28, 1.0)
		road_roughness = 0.82
		_guardrail_material.albedo_color = Color(0.34, 0.2, 0.1, 1.0)
	if theme_id == 1:
		_guardrail_material.albedo_color = Color(0.68, 0.8, 0.84, 1.0)
	elif theme_id == 2:
		_guardrail_material.albedo_color = Color(0.4, 0.44, 0.48, 1.0)

	_set_surface_style(_road_material, road_color, road_roughness, false)
	_set_surface_style(_edge_material, edge_color, 0.8, false)
	_set_surface_style(_center_material, center_color, 0.8, false)
	# Wet night asphalt: glossy, slightly metallic so it catches the neon light.
	_road_material.metallic = 0.0
	_road_material.metallic_specular = 0.9 if theme_id == 2 else 0.5
	if _reflection_left != null:
		_reflection_left.visible = theme_id == 2 and not _real_reflections and not _garage_mode
		_reflection_right.visible = theme_id == 2 and not _real_reflections and not _garage_mode
	if _puddles != null:
		_puddles.visible = theme_id == 2 and not _garage_mode
	if _edge_markings != null:
		_edge_markings.visible = not _garage_mode
	if _center_markings != null:
		_center_markings.visible = not _garage_mode


	var curb_a := Color(0.9, 0.94, 1.0)
	var curb_b := Color(0.18, 0.62, 0.9)
	if theme_id == 2:
		# Realistic night: concrete and brick kerbs.
		curb_a = Color(0.5, 0.52, 0.55)
		curb_b = Color(0.42, 0.13, 0.11)
	elif theme_id == 3:
		curb_a = Color(0.86, 0.78, 0.59)
		curb_b = Color(0.68, 0.16, 0.1)
	_set_surface_style(_curb_a_material, curb_a, 0.75, false)
	_set_surface_style(_curb_b_material, curb_b, 0.75, false)
	if theme_id == 2:
		_curb_a_material.emission_enabled = false
		_curb_b_material.emission_enabled = false
	if _terrain_material != null:
		var terrain_tint := Color(1.0, 1.0, 1.0)
		if theme_id == 1:
			terrain_tint = Color(1.0, 0.86, 0.66)
		elif theme_id == 2:
			terrain_tint = Color(0.42, 0.4, 0.7)
		elif theme_id == 3:
			terrain_tint = Color(0.95, 0.8, 0.6)
		_terrain_material.albedo_color = terrain_tint

	var main_road := get_node_or_null("../Road/RoadMesh") as MeshInstance3D
	if main_road != null:
		var material := main_road.get_surface_override_material(0) as StandardMaterial3D
		if material != null:
			_set_surface_style(material, road_color, road_roughness, false)
			material.metallic = 0.0
			material.metallic_specular = 0.9 if theme_id == 2 else 0.5
	for line_name in ["LeftEdgeLine", "RightEdgeLine"]:
		var line := get_node_or_null("../" + line_name) as MeshInstance3D
		if line != null:
			var material := line.get_surface_override_material(0) as StandardMaterial3D
			if material != null:
				_set_surface_style(material, edge_color, 0.8, theme_id == 2)
	for index in range(1, 16):
		var dash := get_node_or_null("../CenterDash%02d" % index) as MeshInstance3D
		if dash != null:
			var material := dash.get_surface_override_material(0) as StandardMaterial3D
			if material != null:
				_set_surface_style(material, center_color, 0.8, theme_id == 2)


func set_real_reflections(enabled: bool) -> void:
	_real_reflections = enabled
	if _reflection_left == null:
		return
	_reflection_left.visible = not enabled and _last_theme == 2 and not _garage_mode
	_reflection_right.visible = not enabled and _last_theme == 2 and not _garage_mode


func set_garage_mode(enabled: bool) -> void:
	# Hide road-level markings and glow decals so the garage backdrop stays clean.
	_garage_mode = enabled
	if _reflection_left != null:
		_reflection_left.visible = not enabled and _last_theme == 2 and not _real_reflections
		_reflection_right.visible = not enabled and _last_theme == 2 and not _real_reflections
	if _puddles != null:
		_puddles.visible = not enabled and _last_theme == 2
	if _edge_markings != null:
		_edge_markings.visible = not enabled
	if _center_markings != null:
		_center_markings.visible = not enabled
	for curb_name in ["LightCurbBlocks", "ColorCurbBlocks"]:
		var curb := get_node_or_null(curb_name) as Node3D
		if curb != null:
			curb.visible = not enabled


func _set_surface_style(
	material: StandardMaterial3D,
	color: Color,
	roughness: float,
	glowing: bool
) -> void:
	material.albedo_color = color
	material.roughness = roughness
	material.emission_enabled = glowing
	if glowing:
		material.emission = color
		material.emission_energy_multiplier = 1.25




func _add_track_multimesh(
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D]
) -> void:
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
	add_child(instance)


const TREE_MODEL_PATH := "res://assets/models/mountain_trees.glb"
## The GLB is a CC-BY 4.0 Sketchfab export (Jagobo). Its units make the trees
## 15-50 m tall, so they are scaled to roadside pines about 10-20 m tall.
const TREE_MODEL_SCALE := 0.4
const TREE_VISIBILITY_RANGE := 400.0
## Trunk and foliage meshes that share a base position in the GLB. A trunk
## with an empty foliage name is a bare dead tree.
const TREE_VARIANTS := [
	["Object_4", "Object_6"],
	["Object_8", "Object_10"],
	["Object_14", "Object_16"],
	["Object_18", "Object_20"],
	["Object_24", "Object_26"],
	["Object_28", "Object_30"],
	["Object_32", "Object_34"],
	["Object_12", ""],
	["Object_22", ""],
]


func _build_forest() -> void:
	var tree_scene := load(TREE_MODEL_PATH) as PackedScene
	if tree_scene == null:
		push_warning("Mountain tree model is missing: %s" % TREE_MODEL_PATH)
		return
	var model := tree_scene.instantiate() as Node3D

	# Each part is one GLB mesh, positioned so its variant's trunk base sits at the origin.
	var parts: Array[Dictionary] = []
	var variant_parts: Array[Array] = []
	for variant in TREE_VARIANTS:
		var trunk_mi := _find_mesh_instance(model, variant[0])
		if trunk_mi == null:
			continue
		var trunk_bounds := _transformed_aabb(trunk_mi.mesh.get_aabb(), _relative_transform(trunk_mi, model))
		var base := Vector3(trunk_bounds.get_center().x, trunk_bounds.position.y, trunk_bounds.get_center().z)
		var indices: Array[int] = []
		for mesh_name in variant:
			var part_mi: MeshInstance3D = _find_mesh_instance(model, mesh_name) if mesh_name != "" else null
			if part_mi == null:
				continue
			parts.append({
				"mesh": part_mi.mesh,
				"to_base": Transform3D(Basis.IDENTITY, -base) * _relative_transform(part_mi, model),
				"transforms": [] as Array[Transform3D],
			})
			indices.append(parts.size() - 1)
		variant_parts.append(indices)
	model.free()
	if variant_parts.is_empty():
		return

	var tree_index := 0
	var course_distance := 60.0
	while course_distance < COURSE_LENGTH - 40.0:
		if not _is_in_tunnel(course_distance):
			for side_index in range(2):
				var side_sign := -1.0 if side_index == 0 else 1.0
				var seed_a := absf(sin(float(tree_index) * 12.9898 + side_index * 78.233))
				var seed_b := absf(sin(float(tree_index) * 39.3468 + side_index * 11.135))
				var seed_c := absf(sin(float(tree_index) * 91.7 + side_index * 3.1))
				var lateral := side_sign * (12.0 + seed_a * 15.0)
				var pose := get_course_transform(course_distance, lateral)
				var ground := Vector3(pose.origin.x, get_ground_height(pose.origin.x, pose.origin.z), pose.origin.z)
				var tree_scale := TREE_MODEL_SCALE * (0.85 + seed_b * 0.3)
				var placement := Transform3D(Basis(Vector3.UP, seed_c * TAU).scaled(Vector3.ONE * tree_scale), ground)
				var variant: int = int(seed_c * variant_parts.size() * 0.999)
				for part_index in variant_parts[variant]:
					var part_transforms: Array[Transform3D] = parts[part_index]["transforms"]
					part_transforms.append(placement * parts[part_index]["to_base"])
				tree_index += 1
		course_distance += 15.0

	for part_index in range(parts.size()):
		var part_transforms: Array[Transform3D] = parts[part_index]["transforms"]
		if part_transforms.is_empty():
			continue
		var instance := _make_tree_multimesh(parts[part_index]["mesh"], part_transforms)
		instance.name = "MountainTrees%d" % part_index
		add_child(instance)


func _find_mesh_instance(root: Node, mesh_name: String) -> MeshInstance3D:
	for node in root.find_children(mesh_name, "MeshInstance3D", true, false):
		return node as MeshInstance3D
	return null


## Transform from a mesh's local space to the model root, including every
## node transform on the way (the root's own transform is included).
func _relative_transform(node: Node3D, root: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current is Node3D:
		result = (current as Node3D).transform * result
		if current == root:
			break
		current = current.get_parent()
	return result


func _transformed_aabb(bounds: AABB, transform: Transform3D) -> AABB:
	var result := AABB(transform * bounds.get_endpoint(0), Vector3.ZERO)
	for corner in range(1, 8):
		result = result.expand(transform * bounds.get_endpoint(corner))
	return result


func _make_tree_multimesh(mesh: Mesh, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = TREE_VISIBILITY_RANGE
	instance.add_to_group("track_pines")
	return instance


func _make_multimesh_instance(node_name: String, mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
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
	return instance


func _find_tunnel_range() -> void:
	# Prefer a high, gently curving stretch so the arch reads clearly.
	var best_score := -INF
	var best_start := 400.0
	var start := 400.0
	while start + TUNNEL_LENGTH <= COURSE_LENGTH - 300.0:
		var low := INF
		var sample := start
		while sample <= start + TUNNEL_LENGTH:
			low = minf(low, _course_sample(sample).y)
			sample += 10.0
		var start_tangent := _course_tangent(start)
		var end_tangent := _course_tangent(start + TUNNEL_LENGTH)
		var straightness := start_tangent.dot(end_tangent)
		var score := low + straightness * 40.0
		if score > best_score:
			best_score = score
			best_start = start
		start += 20.0
	_tunnel_start = best_start
	_tunnel_end = best_start + TUNNEL_LENGTH


func _is_in_tunnel(course_distance: float) -> bool:
	return course_distance >= _tunnel_start - 10.0 and course_distance <= _tunnel_end + 10.0


func _build_tunnel() -> void:
	var ring_step := 4.0
	var segments := 10
	var half_width := 9.0
	var height := 8.5
	var rings: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []
	var ring_distances: Array[float] = []
	var distance := _tunnel_start
	while distance <= _tunnel_end + 0.01:
		ring_distances.append(minf(distance, _tunnel_end))
		distance += ring_step
	for ring_distance in ring_distances:
		var center := _course_sample(ring_distance)
		var flat := Vector3(_course_tangent(ring_distance).x, 0.0, _course_tangent(ring_distance).z).normalized()
		var side := flat.cross(Vector3.UP).normalized()
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		for step in range(segments + 1):
			var angle := PI * float(step) / float(segments)
			points.append(center + side * (-half_width * cos(angle)) + Vector3.UP * (height * sin(angle)))
			normals.append(-(side * (-cos(angle)) / half_width + Vector3.UP * sin(angle) / height).normalized())
		rings.append(points)
		ring_normals.append(normals)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring_index in range(rings.size() - 1):
		var current := rings[ring_index]
		var next := rings[ring_index + 1]
		var current_normals := ring_normals[ring_index]
		var next_normals := ring_normals[ring_index + 1]
		for step in range(segments):
			var corners: Array[int] = [step, step, step + 1, step + 1, step, step + 1]
			var use_next: Array[bool] = [false, true, false, false, true, true]
			for corner_index in range(6):
				var source := next if use_next[corner_index] else current
				var source_normals := next_normals if use_next[corner_index] else current_normals
				surface.set_normal(source_normals[corners[corner_index]])
				surface.add_vertex(source[corners[corner_index]])
	var shell_material := StandardMaterial3D.new()
	shell_material.albedo_color = Color(0.21, 0.2, 0.19)
	shell_material.roughness = 1.0
	shell_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shell := MeshInstance3D.new()
	shell.name = "TunnelShell"
	shell.mesh = surface.commit()
	shell.material_override = shell_material
	add_child(shell)



	var light_transforms: Array[Transform3D] = []
	var light_distance := _tunnel_start + 8.0
	while light_distance < _tunnel_end:
		var center := _course_sample(light_distance)
		var flat := Vector3(_course_tangent(light_distance).x, 0.0, _course_tangent(light_distance).z).normalized()
		light_transforms.append(Transform3D(Basis.looking_at(flat, Vector3.UP), center + Vector3.UP * (height - 0.3)))
		light_distance += 16.0
	var light_material := StandardMaterial3D.new()
	light_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light_material.albedo_color = Color(1.0, 0.86, 0.5)
	light_material.emission_enabled = true
	light_material.emission = Color(1.0, 0.8, 0.4)
	var light_mesh := BoxMesh.new()
	light_mesh.size = Vector3(0.6, 0.12, 2.2)
	add_child(_make_multimesh_instance("TunnelLights", light_mesh, light_material, light_transforms))


func _build_finish_gate() -> void:
	# The circuit is closed, so the start line is also the finish line. The
	# gate itself is the "GrandPrixGate" in main.tscn; this adds the painted line.
	var finish := _course_sample(COURSE_LENGTH)
	var line := Node3D.new()
	line.name = "FinishGate"
	line.position = finish
	add_child(line)

	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.9, 0.88, 0.78, 1.0)
	var finish_line_mesh := BoxMesh.new()
	finish_line_mesh.size = Vector3(road_width, 0.025, 1.2)
	var finish_line := MeshInstance3D.new()
	finish_line.name = "FinishLine"
	finish_line.position.y = 0.27
	finish_line.mesh = finish_line_mesh
	finish_line.material_override = white
	line.add_child(finish_line)


func get_course_transform(distance: float, lane_offset: float = 0.0) -> Transform3D:
	var clamped_distance := clampf(distance, 0.0, COURSE_LENGTH)
	var position := _course_sample(clamped_distance)
	var tangent := _course_tangent(clamped_distance)
	var side := tangent.cross(Vector3.UP).normalized()
	position += side * lane_offset
	var route_offset := clampf(clamped_distance - STRAIGHT_LENGTH, 0.0, route_curve.get_baked_length())
	position += _road_bank_offset(route_curve, route_offset, lane_offset)
	position.y += 0.9
	return Transform3D(Basis.looking_at(tangent, Vector3.UP), position)


func get_nearest_course_distance(position: Vector3, previous_distance: float) -> float:
	var search_start := maxf(previous_distance - 12.0, 0.0)
	var search_end := minf(previous_distance + 85.0, COURSE_LENGTH)
	var best_distance := previous_distance
	var best_squared_distance := INF
	var sample_distance := search_start
	while sample_distance <= search_end:
		var point := _course_sample(sample_distance)
		var delta := Vector2(point.x - position.x, point.z - position.z)
		var squared_distance := delta.length_squared()
		if squared_distance < best_squared_distance:
			best_squared_distance = squared_distance
			best_distance = sample_distance
		sample_distance += 5.0
	return best_distance


func _course_sample(distance: float) -> Vector3:
	if distance <= STRAIGHT_LENGTH:
		return Vector3(0.0, -0.25, START_Z - distance)
	return route_curve.sample_baked(
		clampf(distance - STRAIGHT_LENGTH, 0.0, route_curve.get_baked_length()),
		true
	)


func _course_tangent(distance: float) -> Vector3:
	if distance < STRAIGHT_LENGTH:
		return Vector3(0.0, 0.0, -1.0)
	var local_distance := clampf(distance - STRAIGHT_LENGTH, 0.0, route_curve.get_baked_length())
	var before := route_curve.sample_baked(maxf(local_distance - 1.0, 0.0), true)
	var after := route_curve.sample_baked(
		minf(local_distance + 1.0, route_curve.get_baked_length()),
		true
	)
	return (after - before).normalized()


func _road_surface_point(point: Vector3) -> Vector3:
	return Vector3(point.x, point.y + 0.252, point.z)


func _add_ribbon(
	surface: SurfaceTool,
	curve: Curve3D,
	start_offset: float,
	end_offset: float,
	width: float,
	side_offset: float,
	height_offset: float
) -> void:
	var start_point := _road_surface_point(curve.sample_baked(start_offset, true))
	var end_point := _road_surface_point(curve.sample_baked(end_offset, true))
	start_point.y += height_offset
	end_point.y += height_offset
	var start_side := _road_side(curve, start_offset)
	var end_side := _road_side(curve, end_offset)
	var start_center := start_point + start_side * side_offset + _road_bank_offset(curve, start_offset, side_offset)
	var end_center := end_point + end_side * side_offset + _road_bank_offset(curve, end_offset, side_offset)
	_add_quad(
		surface,
		start_center - start_side * (width * 0.5),
		start_center + start_side * (width * 0.5),
		end_center - end_side * (width * 0.5),
		end_center + end_side * (width * 0.5)
	)


func _add_quad(
	surface: SurfaceTool,
	start_left: Vector3,
	start_right: Vector3,
	end_left: Vector3,
	end_right: Vector3
) -> void:
	surface.add_vertex(start_left)
	surface.add_vertex(start_right)
	surface.add_vertex(end_left)
	surface.add_vertex(start_right)
	surface.add_vertex(end_right)
	surface.add_vertex(end_left)


func _add_road_quad(
	surface: SurfaceTool,
	start_left: Vector3,
	start_right: Vector3,
	end_left: Vector3,
	end_right: Vector3,
	start_v: float,
	end_v: float
) -> void:
	surface.set_uv(Vector2(0.0, start_v))
	surface.add_vertex(start_left)
	surface.set_uv(Vector2(1.0, start_v))
	surface.add_vertex(start_right)
	surface.set_uv(Vector2(0.0, end_v))
	surface.add_vertex(end_left)
	surface.set_uv(Vector2(1.0, start_v))
	surface.add_vertex(start_right)
	surface.set_uv(Vector2(1.0, end_v))
	surface.add_vertex(end_right)
	surface.set_uv(Vector2(0.0, end_v))
	surface.add_vertex(end_left)


## Height offset for a point `lateral` metres to the side of the centre line.
## Inner edge lower, outer edge higher, so the road banks into the corner.
func _road_bank_offset(curve: Curve3D, offset: float, lateral: float) -> Vector3:
	return Vector3.UP * (-lateral * _road_bank(curve, offset))


## Signed slope of the road cross-section at `offset` (positive: inside of the turn is +side).
func _road_bank(curve: Curve3D, offset: float) -> float:
	var length := curve.get_baked_length()
	var before_offset := maxf(offset - 8.0, 0.0)
	var after_offset := minf(offset + 8.0, length)
	var span := after_offset - before_offset
	if span <= 0.0:
		return 0.0
	var p0 := curve.sample_baked(before_offset, true)
	var p1 := curve.sample_baked(offset, true)
	var p2 := curve.sample_baked(after_offset, true)
	var d1 := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z).normalized()
	var d2 := Vector3(p2.x - p1.x, 0.0, p2.z - p1.z).normalized()
	var turn := (d2 - d1).dot(_road_side(curve, offset)) / (span * 0.5)
	return clampf(turn * ROAD_BANK_GAIN, -ROAD_BANK_MAX, ROAD_BANK_MAX)


func _road_side(curve: Curve3D, offset: float) -> Vector3:
	var delta := 1.0
	var before := curve.sample_baked(maxf(offset - delta, 0.0), true)
	var after := curve.sample_baked(minf(offset + delta, curve.get_baked_length()), true)
	return (after - before).normalized().cross(Vector3.UP).normalized()


func _curve_tangent(offset: float) -> Vector3:
	var delta := 1.0
	var before := route_curve.sample_baked(maxf(offset - delta, 0.0), true)
	var after := route_curve.sample_baked(minf(offset + delta, route_curve.get_baked_length()), true)
	return (after - before).normalized()
