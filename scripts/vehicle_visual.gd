class_name VehicleVisual
extends Node3D

const MODEL_SPECS: Array[Dictionary] = [
	{
		"name": "FIAT PUNTO GT",
		"path": "res://assets/models/free_1995_fiat_punto_gt.glb",
		"scale": Vector3(0.8, 0.8, 0.8),
		"offset": Vector3(0.032, -0.653, 0.034),
		"yaw": 180.0,
		"dimensions": Vector3(1.8, 1.0, 3.6),
		"wheel_x": 0.8,
		"wheel_z": 1.2,
		"wheel_radius": 0.3,
		"engine": "inline4"
	},
	{
		"name": "FORD MUSTANG 1965",
		"path": "res://assets/models/ford_mustang_1965.glb",
		"scale": Vector3(2.2, 2.2, 2.2),
		"offset": Vector3(0.0, -0.681, 0.0),
		"yaw": 180.0,
		"dimensions": Vector3(1.7, 1.05, 4.2),
		"wheel_x": 0.72,
		"wheel_z": 1.35,
		"wheel_radius": 0.31,
		"engine": "v8"
	},
	{
		"name": "BMW M3 E30",
		"path": "res://assets/models/free_bmw_m3_e30.glb",
		"scale": Vector3(1.0, 1.0, 1.0),
		"offset": Vector3(0.0, -0.66, 0.06),
		"yaw": 180.0,
		"dimensions": Vector3(1.9, 1.15, 4.36),
		"wheel_x": 0.78,
		"wheel_z": 1.35,
		"wheel_radius": 0.32,
		"engine": "inline6"
	},
	{
		"name": "POLICE CRUISER",
		"path": "res://assets/models/police_car.glb",
		"scale": Vector3(0.75, 0.75, 0.75),
		"offset": Vector3(0.327, -0.677, 0.062),
		"yaw": 180.0,
		"dimensions": Vector3(1.85, 1.4, 5.0),
		"wheel_x": 0.8,
		"wheel_z": 1.72,
		"wheel_radius": 0.34,
		"engine": "v8"
	},
	{
		"name": "LAMBORGHINI AVENTADOR",
		"path": "res://assets/models/lamborghini_aventador_svj_sdc__free.glb",
		"scale": Vector3(1.0, 1.0, 1.0),
		"offset": Vector3(0.0, -0.658, 0.0),
		"yaw": 180.0,
		"dimensions": Vector3(2.0, 0.95, 4.85),
		"wheel_x": 0.85,
		"wheel_z": 1.45,
		"wheel_radius": 0.34,
		"engine": "v12"
	},
	{
		"name": "TESLA MODEL 3",
		"path": "res://assets/models/tesla_2018_model_3.glb",
		"scale": Vector3(0.0089, 0.0089, 0.0089),
		"offset": Vector3(0.0, 0.009, -0.009),
		"yaw": 0.0,
		"dimensions": Vector3(1.85, 1.05, 4.69),
		"wheel_x": 0.8,
		"wheel_z": 1.45,
		"wheel_radius": 0.34,
		"engine": "ev"
	},
	{
		"name": "SUZUKI SWIFT",
		"path": "res://assets/models/suzuki_swift.glb",
		"scale": Vector3(0.032, 0.032, 0.032),
		"offset": Vector3(-0.051, 0.131, -0.045),
		"yaw": 0.0,
		"dimensions": Vector3(1.7, 1.0, 3.85),
		"wheel_x": 0.75,
		"wheel_z": 1.2,
		"wheel_radius": 0.3,
		"engine": "inline4"
	},
	{
		"name": "CROWN VICTORIA TAXI",
		"path": "res://assets/models/crown_victoria_taxi_game_prop.glb",
		"scale": Vector3(0.825, 0.825, 0.825),
		"offset": Vector3(0.0, 0.086, 0.206),
		"yaw": 0.0,
		"dimensions": Vector3(2.0, 1.1, 5.38),
		"wheel_x": 0.85,
		"wheel_z": 1.6,
		"wheel_radius": 0.34,
		# The taxi shell is split: main_frame is only the roof/doors, while the
		# hood, trunk and rear quarters use interior_bottom. Name both so the
		# whole car takes the swatch; the name heuristic cannot find them.
		"paint_materials": ["main_frame", "interior_bottom"],
		"engine": "v8"
	},
	{
		"name": "GMC SIERRA WORK TRUCK",
		"path": "res://assets/models/gmc_sierra_work_truck.glb",
		"scale": Vector3(0.026, 0.026, 0.026),
		"offset": Vector3(0.0, -0.737, 0.129),
		"yaw": 180.0,
		"dimensions": Vector3(2.2, 1.3, 5.4),
		"wheel_x": 0.95,
		"wheel_z": 1.75,
		"wheel_radius": 0.38,
		"engine": "truck"
	},
	{
		"name": "MERCEDES-BENZ A45 AMG",
		"path": "res://assets/models/mercedes_benz_a45_amg_2018.glb",
		"scale": Vector3(0.2, 0.2, 0.2),
		"offset": Vector3(0.0, -0.69, 0.206),
		"yaw": 0.0,
		"dimensions": Vector3(1.9, 1.5, 4.7),
		"wheel_x": 0.8,
		"wheel_z": 1.4,
		"wheel_radius": 0.35,
		"engine": "inline4"
	},
	{
		"name": "HYUNDAI i20 WRC",
		"path": "res://assets/models/hyundai_i20_wrc.glb",
		"scale": Vector3(1.0, 1.0, 1.0),
		"offset": Vector3(0.0, -0.658, 0.094),
		"yaw": 180.0,
		"dimensions": Vector3(1.94, 1.77, 4.11),
		"wheel_x": 0.81,
		"wheel_z": 1.27,
		"wheel_radius": 0.32,
		"engine": "inline4"
	}
]

const PAINT_COLORS: Array[Color] = [
	Color(0.0, 0.0, 0.0, 0.0),
	Color(0.75, 0.06, 0.05),
	Color(0.05, 0.25, 0.8),
	Color(0.95, 0.75, 0.1),
	Color(0.06, 0.55, 0.2),
	Color(0.14, 0.14, 0.15)
]

## "The Midnight League" unlocks. Any model missing from this table is a
## starter car (0 RP). The Sierra tier uses the GMC Sierra work truck asset.
const UNLOCK_RP: Dictionary = {
	1: 0,     # Fiat Punto GT - starter
	7: 500,   # Suzuki Swift
	9: 1500,  # GMC Sierra work truck
	10: 2000, # Mercedes-Benz A45 AMG
	11: 1000, # Hyundai i20 WRC
}

var model_id: int = 1
var is_ghost: bool = false
var _model_instance: Node3D
var _body_material: StandardMaterial3D
var _body_base_color: Color = Color.WHITE
# Some GLBs split the shell across several paint materials (the Suzuki Swift
# has body_color0..7). Every one of them must receive the selected colour or
# the car ends up two-tone.
var _paint_materials: Array[StandardMaterial3D] = []
var _paint_bases: Array[Color] = []
var _kit_material: StandardMaterial3D
var _wheel_visual_root: Node3D
var _wheel_pivots: Array[Node3D] = []
var _wheel_front: Array[bool] = []


static func get_model_count() -> int:
	return MODEL_SPECS.size()


static func get_model_name(id: int) -> String:
	var safe_id := clampi(id, 1, MODEL_SPECS.size())
	return str(MODEL_SPECS[safe_id - 1]["name"])


static func get_unlock_rp(id: int) -> int:
	var safe_id := clampi(id, 1, MODEL_SPECS.size())
	return int(UNLOCK_RP.get(safe_id, 0))


static func is_unlocked(id: int, respect_points: int) -> bool:
	return respect_points >= get_unlock_rp(id)


static func get_model_spec(id: int) -> Dictionary:
	var safe_id := clampi(id, 1, MODEL_SPECS.size())
	return MODEL_SPECS[safe_id - 1]


func set_model(id: int, ghost_mode: bool = false) -> void:
	var safe_id := clampi(id, 1, MODEL_SPECS.size())
	if _model_instance != null and safe_id == model_id and ghost_mode == is_ghost:
		return
	model_id = safe_id
	is_ghost = ghost_mode
	if _model_instance != null:
		if is_instance_valid(_model_instance) and _model_instance.get_parent() == self:
			remove_child(_model_instance)
		if is_instance_valid(_model_instance):
			_model_instance.queue_free()
		_model_instance = null
	if _wheel_visual_root != null:
		# Models without extractable wheels leave no wheel root behind; the
		# reference must be cleared so the next switch does not remove a stale
		# node that was already freed in a previous frame.
		if is_instance_valid(_wheel_visual_root) and _wheel_visual_root.get_parent() == self:
			remove_child(_wheel_visual_root)
		if is_instance_valid(_wheel_visual_root):
			_wheel_visual_root.queue_free()
		_wheel_visual_root = null
	_wheel_pivots.clear()
	_wheel_front.clear()

	var spec := get_model_spec(model_id)
	var packed_scene := load(str(spec["path"])) as PackedScene
	if packed_scene == null:
		push_error("Unable to load vehicle model: %s" % spec["path"])
		return

	_model_instance = packed_scene.instantiate() as Node3D
	_model_instance.name = "ImportedVehicleModel"
	_model_instance.scale = spec["scale"]
	_model_instance.rotation_degrees = Vector3(0.0, float(spec.get("yaw", 180.0)), 0.0)
	_model_instance.position = spec["offset"]
	add_child(_model_instance)
	_hide_ground_plates(_model_instance)

	# Bake the model's own wheel geometry into VehicleVisual space before the
	# body merge, then split it into four rotatable clusters. This keeps the
	# stock wheels (which line up with the arches) while still letting them spin.
	var wheel_data := _extract_wheel_geometry(_model_instance)

	var merged := MeshMerge.merge_visible(_model_instance, self)
	merged.name = "ImportedVehicleModel"
	remove_child(_model_instance)
	_model_instance.queue_free()
	_model_instance = merged
	add_child(_model_instance)
	_find_body_material()

	_attach_wheel_nodes(wheel_data)

	if is_ghost:
		_set_ghost_transparency(_model_instance)


func set_paint(color: Color) -> void:
	if _body_material == null:
		return
	if color.a <= 0.01:
		for index in range(_paint_materials.size()):
			_paint_materials[index].albedo_color = _paint_bases[index]
		if _kit_material != null:
			_kit_material.albedo_color = Color(0.05, 0.05, 0.06)
	else:
		var tint := Color(color, 1.0)
		for material in _paint_materials:
			material.albedo_color = tint
		if _kit_material != null:
			_kit_material.albedo_color = tint.darkened(0.3)


func set_kit_material(material: StandardMaterial3D) -> void:
	_kit_material = material


func animate_wheels(speed_meters_per_second: float, steering_angle: float, delta: float) -> void:
	var radius: float = maxf(float(get_model_spec(model_id)["wheel_radius"]), 0.12)
	var spin := speed_meters_per_second / radius * delta
	for index in range(_wheel_pivots.size()):
		var wheel := _wheel_pivots[index]
		wheel.rotation.x = wrapf(wheel.rotation.x - spin, -PI, PI)
		if index < _wheel_front.size() and _wheel_front[index]:
			wheel.rotation.y = steering_angle


func _extract_wheel_geometry(root: Node3D) -> Array:
	## Bakes the model's own wheel meshes into VehicleVisual space, splits them
	## into four quadrant clusters and hides the originals from the body merge.
	var wheel_meshes: Array[MeshInstance3D] = []
	_scan_for_wheels(root, wheel_meshes)
	if wheel_meshes.is_empty():
		return []

	var to_base: Transform3D = global_transform.affine_inverse()
	var triangles: Array = []
	var min_pos := Vector3(1e20, 1e20, 1e20)
	var max_pos := Vector3(-1e20, -1e20, -1e20)

	for mesh_instance in wheel_meshes:
		var xf: Transform3D = to_base * mesh_instance.global_transform
		var normal_basis: Basis = Basis.IDENTITY
		if absf(xf.basis.determinant()) > 0.000001:
			normal_basis = xf.basis.inverse().transposed()
		else:
			# Degenerate basis (zero scale on an axis). Build a safe fallback per
			# axis; Basis.orthonormalized() itself errors out on det == 0.
			var bx := xf.basis.x
			var by := xf.basis.y
			var bz := xf.basis.z
			normal_basis = Basis(
				bx.normalized() if bx.length_squared() > 0.000001 else Vector3.RIGHT,
				by.normalized() if by.length_squared() > 0.000001 else Vector3.UP,
				bz.normalized() if bz.length_squared() > 0.000001 else Vector3.BACK
			)
		for surface in range(mesh_instance.mesh.get_surface_count()):
			if mesh_instance.mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface)
			var verts = arrays[Mesh.ARRAY_VERTEX]
			if verts == null or (verts as PackedVector3Array).is_empty():
				continue
			var verts_p: PackedVector3Array = verts
			var norms = arrays[Mesh.ARRAY_NORMAL]
			var normals_p := PackedVector3Array()
			if norms != null:
				normals_p = norms
			var uvs = arrays[Mesh.ARRAY_TEX_UV]
			var uvs_p := PackedVector2Array()
			if uvs != null:
				uvs_p = uvs
			var idx = arrays[Mesh.ARRAY_INDEX]
			var indices := PackedInt32Array()
			if idx != null:
				indices = idx
			var material: Material = mesh_instance.get_active_material(surface)
			var indexed := not indices.is_empty()
			var tri_count: int = indices.size() / 3 if indexed else verts_p.size() / 3
			for tri_index in range(tri_count):
				var i0 := indices[tri_index * 3] if indexed else tri_index * 3
				var i1 := indices[tri_index * 3 + 1] if indexed else tri_index * 3 + 1
				var i2 := indices[tri_index * 3 + 2] if indexed else tri_index * 3 + 2
				if i0 >= verts_p.size() or i1 >= verts_p.size() or i2 >= verts_p.size():
					continue
				var p0: Vector3 = xf * verts_p[i0]
				var p1: Vector3 = xf * verts_p[i1]
				var p2: Vector3 = xf * verts_p[i2]
				var n0 := Vector3.ZERO
				var n1 := Vector3.ZERO
				var n2 := Vector3.ZERO
				if i2 < normals_p.size():
					n0 = (normal_basis * normals_p[i0]).normalized()
					n1 = (normal_basis * normals_p[i1]).normalized()
					n2 = (normal_basis * normals_p[i2]).normalized()
				var uv0 := Vector2.ZERO
				var uv1 := Vector2.ZERO
				var uv2 := Vector2.ZERO
				if i2 < uvs_p.size():
					uv0 = uvs_p[i0]
					uv1 = uvs_p[i1]
					uv2 = uvs_p[i2]
				triangles.append({
					"p0": p0, "p1": p1, "p2": p2,
					"n0": n0, "n1": n1, "n2": n2,
					"uv0": uv0, "uv1": uv1, "uv2": uv2,
					"material": material
				})
				min_pos = min_pos.min(p0).min(p1).min(p2)
				max_pos = max_pos.max(p0).max(p1).max(p2)
		mesh_instance.visible = false

	if triangles.is_empty():
		return []

	var overall_center := (min_pos + max_pos) * 0.5
	var quad_bounds: Dictionary = {}
	var quad_tris: Dictionary = {}
	for tri in triangles:
		var centroid: Vector3 = (tri["p0"] + tri["p1"] + tri["p2"]) / 3.0
		var qx: int = 0 if centroid.x < overall_center.x else 1
		var qz: int = 2 if centroid.z > overall_center.z else 0
		var q: int = qx + qz
		if not quad_bounds.has(q):
			quad_bounds[q] = [Vector3(1e20, 1e20, 1e20), Vector3(-1e20, -1e20, -1e20)]
			quad_tris[q] = []
		var bounds: Array = quad_bounds[q]
		bounds[0] = bounds[0].min(tri["p0"]).min(tri["p1"]).min(tri["p2"])
		bounds[1] = bounds[1].max(tri["p0"]).max(tri["p1"]).max(tri["p2"])
		quad_tris[q].append(tri)

	var result: Array = []
	for q in quad_tris.keys():
		var bounds: Array = quad_bounds[q]
		var pivot_position: Vector3 = (bounds[0] + bounds[1]) * 0.5
		var buckets: Dictionary = {}
		for tri in quad_tris[q]:
			var mat: Material = tri["material"]
			var key: int = mat.get_instance_id() if mat != null else 0
			if not buckets.has(key):
				buckets[key] = {"material": mat, "tris": []}
			buckets[key]["tris"].append(tri)
		var mesh_entries: Array = []
		for key in buckets.keys():
			var bucket: Dictionary = buckets[key]
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for tri in bucket["tris"]:
				tool.set_normal(tri["n0"])
				tool.set_uv(tri["uv0"])
				tool.add_vertex(tri["p0"] - pivot_position)
				tool.set_normal(tri["n1"])
				tool.set_uv(tri["uv1"])
				tool.add_vertex(tri["p1"] - pivot_position)
				tool.set_normal(tri["n2"])
				tool.set_uv(tri["uv2"])
				tool.add_vertex(tri["p2"] - pivot_position)
			var generated: ArrayMesh = tool.commit()
			if generated != null:
				mesh_entries.append({"mesh": generated, "material": bucket["material"]})
		if mesh_entries.is_empty():
			continue
		result.append({
			"position": pivot_position,
			"front": pivot_position.z < overall_center.z,
			"meshes": mesh_entries
		})
	return result


func _attach_wheel_nodes(wheel_data: Array) -> void:
	_wheel_pivots.clear()
	_wheel_front.clear()
	if wheel_data.is_empty():
		return
	_wheel_visual_root = Node3D.new()
	_wheel_visual_root.name = "RotatingWheels"
	add_child(_wheel_visual_root)
	for data in wheel_data:
		var pivot := Node3D.new()
		pivot.name = "Wheel_%d" % _wheel_pivots.size()
		pivot.position = data["position"]
		_wheel_visual_root.add_child(pivot)
		for entry in data["meshes"]:
			var mesh_instance := MeshInstance3D.new()
			mesh_instance.mesh = entry["mesh"]
			mesh_instance.material_override = entry["material"]
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if is_ghost:
				mesh_instance.transparency = 0.38
			pivot.add_child(mesh_instance)
		_wheel_pivots.append(pivot)
		_wheel_front.append(bool(data["front"]))


func _scan_for_wheels(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and node.mesh != null:
		if _looks_like_wheel(node as MeshInstance3D):
			result.append(node as MeshInstance3D)
	for child in node.get_children():
		_scan_for_wheels(child, result)


func _looks_like_wheel(mesh_instance: MeshInstance3D) -> bool:
	if _token_matches_wheel(str(mesh_instance.name)):
		return true
	for surface in range(mesh_instance.mesh.get_surface_count()):
		var material: Material = mesh_instance.get_active_material(surface)
		if material != null and _token_matches_wheel(str(material.resource_name)):
			return true
	return false


static func _token_matches_wheel(source: String) -> bool:
	var tokens := source.to_lower().replace("-", "_").replace(".", "_").replace(" ", "_").split("_", false)
	for token in tokens:
		if token == "tire" or token == "tires" or token == "tyre" or token == "tyres":
			return true
		if token == "rim" or token == "rims" or token == "wheel" or token == "wheels":
			return true
		if token.begins_with("wheel") or token.begins_with("tire") or token.begins_with("tyre"):
			return true
		if token.begins_with("rim"):
			return true
	return false


func _find_body_material() -> void:
	# Must reset, otherwise models that rely on the fallback would keep the
	# previous car's paint material and ignore the colour swatches.
	_body_material = null
	_body_base_color = Color.WHITE
	_paint_materials.clear()
	_paint_bases.clear()
	var best_volume := 0.0
	var fallback: MeshInstance3D = null
	var fallback_volume := 0.0
	var candidates: Array[StandardMaterial3D] = []
	var explicit_paint: Array = get_model_spec(model_id).get("paint_materials", [])
	for child in _model_instance.get_children():
		if not child is MeshInstance3D:
			continue
		var mesh_instance := child as MeshInstance3D
		var box := mesh_instance.mesh.get_aabb()
		var volume := box.size.x * box.size.y * box.size.z
		var material := mesh_instance.material_override as StandardMaterial3D
		if material == null:
			continue
		if not explicit_paint.is_empty():
			# Spec-named paint materials bypass the name heuristic entirely.
			if explicit_paint.has(material.resource_name):
				var owned_named := _assign_body_material(mesh_instance)
				if owned_named != null:
					_paint_materials.append(owned_named)
					_paint_bases.append(owned_named.albedo_color)
					if volume > best_volume:
						best_volume = volume
						_body_material = owned_named
						_body_base_color = owned_named.albedo_color
			continue
		if volume > fallback_volume:
			fallback_volume = volume
			fallback = mesh_instance
		var material_name := material.resource_name.to_lower()
		# Carbon panels and trim share the body volume on some models; never
		# treat them as the painted surface or swatches stop working.
		if material_name.contains("carbon") or material_name.contains("carbone"):
			continue
		var looks_like_paint := (
			material_name.contains("body")
			or material_name.contains("color")
			or material_name.contains("paint")
			or material_name.contains("carrosserie")
			or material_name.contains("material_3")
		)
		if not looks_like_paint:
			continue
		var owned := _assign_body_material(mesh_instance)
		if owned == null:
			continue
		candidates.append(owned)
		if volume > best_volume:
			best_volume = volume
			_body_material = owned
			_body_base_color = owned.albedo_color
	# Keep only materials that share the primary paint colour. Styling parts
	# (white racing stripes, black trim) also match the paint name pattern on
	# some GLBs and must keep their own colour.
	for index in range(candidates.size()):
		var candidate := candidates[index]
		if _body_material != null and not _colors_close(candidate.albedo_color, _body_base_color):
			continue
		_paint_materials.append(candidate)
		_paint_bases.append(candidate.albedo_color)
	if _paint_materials.is_empty() and fallback != null:
		var owned_fallback := _assign_body_material(fallback)
		if owned_fallback != null:
			_paint_materials.append(owned_fallback)
			_paint_bases.append(owned_fallback.albedo_color)
			_body_material = owned_fallback
			_body_base_color = owned_fallback.albedo_color


func _assign_body_material(mesh_instance: MeshInstance3D) -> StandardMaterial3D:
	var material := mesh_instance.material_override as StandardMaterial3D
	if material == null:
		return null
	var owned := material.duplicate() as StandardMaterial3D
	owned.metallic = clampf(owned.metallic, 0.0, 0.22)
	owned.roughness = maxf(owned.roughness, 0.35)
	owned.metallic_specular = 0.7
	mesh_instance.material_override = owned
	return owned


func _colors_close(a: Color, b: Color, tolerance: float = 0.08) -> bool:
	return (
		absf(a.r - b.r) <= tolerance
		and absf(a.g - b.g) <= tolerance
		and absf(a.b - b.b) <= tolerance
	)


func _hide_ground_plates(node: Node) -> void:
	var lower_name := str(node.name).to_lower()
	if node is MeshInstance3D:
		var material: Material = node.get_active_material(0)
		var material_name: String = material.resource_name.to_lower() if material != null else ""
		if lower_name.contains("plane001") or material_name.contains("gt_shadow"):
			node.visible = false
	for child in node.get_children():
		_hide_ground_plates(child)


func _set_ghost_transparency(node: Node) -> void:
	if node is GeometryInstance3D:
		node.transparency = 0.38
	for child in node.get_children():
		_set_ghost_transparency(child)
