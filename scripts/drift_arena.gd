class_name DriftArena
extends Node3D

const DRIFT_TRACK_PATH: String = "res://assets/tracks/drift_race_track_free.glb"

signal arena_ready

var active: bool = false
var _drift_scene: Node3D
var _road_collision: StaticBody3D
var _ground_collision: StaticBody3D
var _safety_floor: StaticBody3D
var _loaded: bool = false
var _spawn_transform := Transform3D()
var _obstacle_bodies: Array[StaticBody3D] = []
## Props sitting in the middle of the asphalt: hidden so the racing surface reads clearly.
var _hidden_props: Array[MeshInstance3D] = []
## 1 m grid over the asphalt: 1 = road, 0 = off road.
var _road_grid := PackedByteArray()
var _road_origin := Vector2.ZERO
var _road_cols: int = 0
var _road_rows: int = 0
const ROAD_CELL: float = 1.0
## Props closer than this to the road edge stay visible, so the route is still outlined.
const EDGE_KEEP_RADIUS: float = 2.5


func _ready() -> void:
	visible = false


func set_active(value: bool) -> void:
	if value and not _loaded:
		_load_drift_track()
	active = value
	visible = value
	if _road_collision != null:
		_road_collision.collision_layer = 1 if value else 0
		_road_collision.collision_mask = 1 if value else 0
	if _ground_collision != null:
		_ground_collision.collision_layer = 1 if value else 0
		_ground_collision.collision_mask = 1 if value else 0
	if _safety_floor != null:
		_safety_floor.collision_layer = 1 if value else 0
		_safety_floor.collision_mask = 1 if value else 0
	for body in _obstacle_bodies:
		body.collision_layer = 1 if value else 0
		body.collision_mask = 1 if value else 0


func get_start_transform() -> Transform3D:
	if not _loaded:
		_load_drift_track()
	if _spawn_transform != Transform3D():
		return _spawn_transform
	return Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.67, 30.0))


func _find_clear_spawn(asphalt: MeshInstance3D, scene_root: Node3D) -> void:
	var surface := _surface_world_points(asphalt, 24)
	if surface.is_empty():
		return
	# Every solid thing that is not road or ground: barriers, fences, trees, banners.
	var obstacles := _obstacle_world_points(scene_root, asphalt, 12)
	var best_index := 0
	var best_clearance := -1.0
	for index in range(surface.size()):
		var point: Vector3 = surface[index]
		var clearance := 9999.0
		for obstacle in obstacles:
			clearance = minf(clearance, Vector2(point.x - obstacle.x, point.z - obstacle.z).length())
			if clearance <= best_clearance:
				break
		if clearance > best_clearance:
			best_clearance = clearance
			best_index = index

	var spawn: Vector3 = surface[best_index]
	var forward := _local_road_direction(surface, spawn)
	_spawn_transform = Transform3D(
		Basis.looking_at(forward, Vector3.UP),
		spawn + Vector3.UP * 0.67
	)
	print("DRIFT SPAWN ", _spawn_transform.origin, " clearance=", snapped(best_clearance, 0.1))
	arena_ready.emit()


## Main direction of the road around `spawn`: the principal axis of nearby asphalt points.
func _local_road_direction(surface: Array[Vector3], spawn: Vector3) -> Vector3:
	var count := 0
	var mean := Vector2.ZERO
	var near: Array[Vector2] = []
	for point in surface:
		var flat := Vector2(point.x - spawn.x, point.z - spawn.z)
		if flat.length() < 16.0:
			near.append(flat)
			mean += flat
			count += 1
	if count < 3:
		return Vector3(0.0, 0.0, -1.0)
	mean /= count
	var xx := 0.0
	var xz := 0.0
	var zz := 0.0
	for flat in near:
		var d := flat - mean
		xx += d.x * d.x
		xz += d.x * d.y
		zz += d.y * d.y
	var angle := 0.5 * atan2(2.0 * xz, xx - zz)
	var axis := Vector3(cos(angle), 0.0, sin(angle))
	# Sign: point the same way as the first asphalt point 18-40 m ahead, as before.
	for point in surface:
		var delta: Vector3 = point - spawn
		delta.y = 0.0
		if delta.length() > 18.0 and delta.length() < 40.0:
			if delta.dot(axis) < 0.0:
				axis = -axis
			break
	return axis.normalized()


func _surface_world_points(mesh_instance: MeshInstance3D, stride: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var transform := mesh_instance.global_transform
	var faces := mesh_instance.mesh.get_faces()
	var index := 0
	while index < faces.size():
		result.append(transform * faces[index])
		index += stride
	return result


func _obstacle_world_points(scene_root: Node3D, asphalt: MeshInstance3D, stride: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	_collect_obstacles(scene_root, asphalt, stride, result)
	return result


func _collect_obstacles(node: Node, asphalt: MeshInstance3D, stride: int, result: Array[Vector3]) -> void:
	if node is MeshInstance3D and node.mesh != null and node != asphalt:
		var mesh_instance := node as MeshInstance3D
		var material: Material = mesh_instance.get_active_material(0)
		var material_name := material.resource_name.to_lower() if material != null else ""
		if material_name != "ground" and not material_name.contains("asphalt"):
			var transform := mesh_instance.global_transform
			var faces := mesh_instance.mesh.get_faces()
			var index := 0
			while index < faces.size():
				result.append(transform * faces[index])
				index += stride
	for child in node.get_children():
		_collect_obstacles(child, asphalt, stride, result)


func _load_drift_track() -> void:
	# Mark as loaded first: arena_ready is emitted during the load, and a listener
	# calling get_start_transform() must not start a second load.
	_loaded = true
	var packed_scene := load(DRIFT_TRACK_PATH) as PackedScene
	if packed_scene == null:
		push_error("Unable to load drift circuit: %s" % DRIFT_TRACK_PATH)
		return
	_drift_scene = packed_scene.instantiate() as Node3D
	_drift_scene.name = "ImportedDriftCircuit"
	add_child(_drift_scene)
	_disable_asset_shadows(_drift_scene)

	var asphalt := _find_asphalt_mesh(_drift_scene)
	if asphalt == null:
		push_error("The drift circuit GLB has no mesh with the Asphalt material.")
		return
	_find_clear_spawn(asphalt, _drift_scene)

	var ground_mesh := _find_mesh_by_material_name(_drift_scene, "ground")
	if ground_mesh != null:
		_ground_collision = StaticBody3D.new()
		_ground_collision.name = "ImportedDriftGroundCollision"
		_ground_collision.collision_layer = 0
		_ground_collision.collision_mask = 0
		var ground_bounds: AABB = ground_mesh.global_transform * ground_mesh.mesh.get_aabb()
		var ground_top := ground_bounds.end.y
		_ground_collision.position = Vector3(
			ground_bounds.get_center().x,
			ground_top - 0.25,
			ground_bounds.get_center().z
		)
		add_child(_ground_collision)
		var ground_shape := CollisionShape3D.new()
		var ground_box := BoxShape3D.new()
		ground_box.size = Vector3(ground_bounds.size.x, 0.5, ground_bounds.size.z)
		ground_shape.shape = ground_box
		_ground_collision.add_child(ground_shape)

	_road_collision = StaticBody3D.new()
	_road_collision.name = "ImportedDriftRoadCollision"
	_road_collision.collision_layer = 0
	_road_collision.collision_mask = 0
	_road_collision.global_transform = asphalt.global_transform
	add_child(_road_collision)

	var road_shape := ConcavePolygonShape3D.new()
	road_shape.set_faces(asphalt.mesh.get_faces())
	var road_collision_shape := CollisionShape3D.new()
	road_collision_shape.shape = road_shape
	_road_collision.add_child(road_collision_shape)

	_safety_floor = StaticBody3D.new()
	_safety_floor.name = "DriftArenaSafetyFloor"
	_safety_floor.position = Vector3(0.0, -13.5, 0.0)
	_safety_floor.collision_layer = 0
	_safety_floor.collision_mask = 0
	add_child(_safety_floor)
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(600.0, 1.0, 600.0)
	floor_shape.shape = floor_box
	_safety_floor.add_child(floor_shape)

	_build_obstacle_collision(_drift_scene, asphalt)
	_batch_drift_visuals(_drift_scene)
	_drift_scene.visible = false
	_drift_scene.free()
	_drift_scene = null


## Cones, barriers, posts, trees and bushes get their own convex collision,
## so the car stops at them instead of driving through.
func _build_obstacle_collision(scene_root: Node3D, asphalt: MeshInstance3D) -> void:
	_build_road_grid(asphalt)
	var meshes: Array[MeshInstance3D] = []
	_collect_solid_meshes(scene_root, asphalt, meshes)
	for mesh_instance in meshes:
		var centre := mesh_instance.global_transform * mesh_instance.mesh.get_aabb().get_center()
		if _is_road(centre) and not _road_edge_within(centre, EDGE_KEEP_RADIUS):
			_hidden_props.append(mesh_instance)
			continue
		var faces := mesh_instance.mesh.get_faces()
		if faces.size() < 4:
			continue
		var aabb := mesh_instance.mesh.get_aabb()
		# Flat cards (banners, flag cloth) have no volume for a convex hull; skip them.
		if minf(aabb.size.x, minf(aabb.size.y, aabb.size.z)) < 0.05:
			continue
		var stride := maxi(1, faces.size() / 120)
		var points := PackedVector3Array()
		var index := 0
		while index < faces.size():
			points.append(faces[index])
			index += stride
		var body := StaticBody3D.new()
		body.name = "DriftObstacle"
		body.collision_layer = 0
		body.collision_mask = 0
		add_child(body)
		body.global_transform = mesh_instance.global_transform
		var convex := ConvexPolygonShape3D.new()
		convex.points = points
		var shape := CollisionShape3D.new()
		shape.shape = convex
		body.add_child(shape)
		_obstacle_bodies.append(body)


func _build_road_grid(asphalt: MeshInstance3D) -> void:
	var faces := asphalt.mesh.get_faces()
	var t := asphalt.global_transform
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for f in faces:
		var w := t * f
		min_p = min_p.min(Vector2(w.x, w.z))
		max_p = max_p.max(Vector2(w.x, w.z))
	_road_origin = min_p - Vector2(ROAD_CELL, ROAD_CELL)
	_road_cols = int((max_p.x - _road_origin.x) / ROAD_CELL) + 3
	_road_rows = int((max_p.y - _road_origin.y) / ROAD_CELL) + 3
	_road_grid = PackedByteArray()
	_road_grid.resize(_road_cols * _road_rows)
	var i := 0
	while i + 2 < faces.size():
		var a := t * faces[i]
		var b := t * faces[i + 1]
		var c := t * faces[i + 2]
		_fill_road_triangle(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z))
		i += 3


func _fill_road_triangle(a: Vector2, b: Vector2, c: Vector2) -> void:
	var c0 := Vector2i(int((minf(a.x, minf(b.x, c.x)) - _road_origin.x) / ROAD_CELL), int((minf(a.y, minf(b.y, c.y)) - _road_origin.y) / ROAD_CELL))
	var c1 := Vector2i(int((maxf(a.x, maxf(b.x, c.x)) - _road_origin.x) / ROAD_CELL), int((maxf(a.y, maxf(b.y, c.y)) - _road_origin.y) / ROAD_CELL))
	var v0 := c - a
	var v1 := b - a
	var d00 := v0.dot(v0)
	var d01 := v0.dot(v1)
	var d11 := v1.dot(v1)
	var denom := d00 * d11 - d01 * d01
	if absf(denom) < 0.000001:
		return
	for col in range(c0.x, c1.x + 1):
		for row in range(c0.y, c1.y + 1):
			if col < 0 or row < 0 or col >= _road_cols or row >= _road_rows:
				continue
			var p := _road_origin + Vector2((col + 0.5) * ROAD_CELL, (row + 0.5) * ROAD_CELL)
			var v2 := p - a
			var d02 := v0.dot(v2)
			var d12 := v1.dot(v2)
			var u := (d11 * d02 - d01 * d12) / denom
			var v := (d00 * d12 - d01 * d02) / denom
			if u >= 0.0 and v >= 0.0 and u + v <= 1.0:
				_road_grid[row * _road_cols + col] = 1


func _road_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x - _road_origin.x) / ROAD_CELL)), int(floor((p.z - _road_origin.y) / ROAD_CELL)))


func _is_road(p: Vector3) -> bool:
	var c := _road_cell(p)
	if c.x < 0 or c.y < 0 or c.x >= _road_cols or c.y >= _road_rows:
		return false
	return _road_grid[c.y * _road_cols + c.x] == 1


## True when any off-road cell lies within `radius` metres of `p`.
func _road_edge_within(p: Vector3, radius: float) -> bool:
	var reach := int(ceil(radius / ROAD_CELL))
	var c := _road_cell(p)
	for dc in range(-reach, reach + 1):
		for dr in range(-reach, reach + 1):
			var col := c.x + dc
			var row := c.y + dr
			if col < 0 or row < 0 or col >= _road_cols or row >= _road_rows:
				return true
			if _road_grid[row * _road_cols + col] == 0:
				return true
	return false


func _collect_solid_meshes(node: Node, asphalt: MeshInstance3D, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and node.mesh != null and node != asphalt:
		var material: Material = (node as MeshInstance3D).get_active_material(0)
		var material_name := material.resource_name.to_lower() if material != null else ""
		if material_name != "ground" and not material_name.contains("asphalt"):
			result.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_solid_meshes(child, asphalt, result)


func _batch_drift_visuals(source_root: Node3D) -> void:
	var builders: Dictionary = {}
	var materials: Dictionary = {}
	var source_to_arena := global_transform.affine_inverse()
	_collect_mesh_surfaces(source_root, source_to_arena, builders, materials)

	for material_key in builders.keys():
		var surface_tool: SurfaceTool = builders[material_key]
		var combined_mesh := surface_tool.commit()
		if combined_mesh == null or combined_mesh.get_surface_count() == 0:
			continue
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "BatchedDrift_" + str(material_key)
		mesh_instance.mesh = combined_mesh
		mesh_instance.material_override = materials[material_key]
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh_instance)


func _collect_mesh_surfaces(
	node: Node,
	source_to_arena: Transform3D,
	builders: Dictionary,
	materials: Dictionary
) -> void:
	if node is MeshInstance3D and node.mesh != null and not _hidden_props.has(node):
		var mesh_instance := node as MeshInstance3D
		var transform_to_arena := source_to_arena * mesh_instance.global_transform
		for surface in range(mesh_instance.mesh.get_surface_count()):
			if mesh_instance.mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var material: Material = mesh_instance.get_active_material(surface)
			if material == null:
				continue
			var material_key := material.resource_name
			if material_key.is_empty():
				material_key = str(material.get_instance_id())
			if material_key.to_lower() == "ground":
				var ground_material := (material as StandardMaterial3D).duplicate() as StandardMaterial3D
				ground_material.albedo_color = Color(0.13, 0.13, 0.14)
				ground_material.roughness = 1.0
				material = ground_material
			if not builders.has(material_key):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				tool.set_material(material)
				builders[material_key] = tool
				materials[material_key] = material
			var surface_tool: SurfaceTool = builders[material_key]
			surface_tool.append_from(mesh_instance.mesh, surface, transform_to_arena)
	for child in node.get_children():
		_collect_mesh_surfaces(child, source_to_arena, builders, materials)


func _find_asphalt_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and node.mesh != null:
		for surface in range(node.mesh.get_surface_count()):
			var material: Material = node.get_active_material(surface)
			if material != null and material.resource_name.to_lower().contains("asphalt"):
				return node
	for child in node.get_children():
		var found := _find_asphalt_mesh(child)
		if found != null:
			return found
	return null


func _find_mesh_by_material_name(node: Node, wanted_name: String) -> MeshInstance3D:
	if node is MeshInstance3D and node.mesh != null:
		for surface in range(node.mesh.get_surface_count()):
			var material: Material = node.get_active_material(surface)
			if material != null and material.resource_name.to_lower() == wanted_name:
				return node
	for child in node.get_children():
		var found := _find_mesh_by_material_name(child, wanted_name)
		if found != null:
			return found
	return null


func _disable_asset_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_asset_shadows(child)
