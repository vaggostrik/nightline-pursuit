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


func get_start_transform() -> Transform3D:
	if _spawn_transform != Transform3D():
		return _spawn_transform
	return Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.67, 30.0))


func _find_clear_spawn(asphalt: MeshInstance3D, scene_root: Node3D) -> void:
	var surface := _surface_world_points(asphalt, 6)
	if surface.is_empty():
		return
	var barriers := _barrier_world_points(scene_root, 24)
	var best_index := 0
	var best_clearance := -1.0
	for index in range(surface.size()):
		var point: Vector3 = surface[index]
		var clearance := 9999.0
		for barrier in barriers:
			clearance = minf(clearance, Vector2(point.x - barrier.x, point.z - barrier.z).length())
			if clearance <= best_clearance:
				break
		if clearance > best_clearance:
			best_clearance = clearance
			best_index = index

	var spawn: Vector3 = surface[best_index]
	var forward := Vector3.ZERO
	for point in surface:
		var delta: Vector3 = point - spawn
		delta.y = 0.0
		if delta.length() > 18.0 and delta.length() < 40.0:
			forward = delta.normalized()
			break
	if forward == Vector3.ZERO:
		forward = Vector3(0.0, 0.0, -1.0)
	_spawn_transform = Transform3D(
		Basis.looking_at(forward, Vector3.UP),
		spawn + Vector3.UP * 0.67
	)
	print("DRIFT SPAWN ", _spawn_transform.origin, " clearance=", snapped(best_clearance, 0.1))
	arena_ready.emit()


func _surface_world_points(mesh_instance: MeshInstance3D, stride: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var transform := mesh_instance.global_transform
	var faces := mesh_instance.mesh.get_faces()
	var index := 0
	while index < faces.size():
		result.append(transform * faces[index])
		index += stride
	return result


func _barrier_world_points(scene_root: Node3D, stride: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	_collect_barriers(scene_root, stride, result)
	return result


func _collect_barriers(node: Node, stride: int, result: Array[Vector3]) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var mesh_instance := node as MeshInstance3D
		var material: Material = mesh_instance.get_active_material(0)
		var name := material.resource_name.to_lower() if material != null else ""
		if name == "metal" or name == "decals":
			var transform := mesh_instance.global_transform
			var faces := mesh_instance.mesh.get_faces()
			var index := 0
			while index < faces.size():
				result.append(transform * faces[index])
				index += stride
	for child in node.get_children():
		_collect_barriers(child, stride, result)


func _load_drift_track() -> void:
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

	_batch_drift_visuals(_drift_scene)
	_drift_scene.visible = false
	_drift_scene.free()
	_drift_scene = null
	_loaded = true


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
	if node is MeshInstance3D and node.mesh != null:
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
