class_name GhostCar
extends Node3D

var model_id: int = 2
var underglow_light_enabled: bool = true
var _speed_meters_per_second: float = 0.0
var _vehicle_visual: VehicleVisual
var _previous_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
var _steering_angle: float = 0.0


func _ready() -> void:
	_vehicle_visual = VehicleVisual.new()
	_vehicle_visual.name = "ImportedGhostVehicle"
	add_child(_vehicle_visual)
	_vehicle_visual.set_model(model_id, true)
	_create_underglow()


func _create_underglow() -> void:
	var color := Color(0.12, 0.9, 1.0) if model_id % 2 == 0 else Color(1.0, 0.15, 0.75)

	# Traffic turns this off: each extra OmniLight costs GL Compatibility a light slot.
	if underglow_light_enabled:
		var light := OmniLight3D.new()
		light.name = "GhostUnderglow"
		light.position = Vector3(0.0, -0.42, 0.0)
		light.light_color = color
		light.light_energy = 0.35
		light.omni_range = 2.8
		light.shadow_enabled = false
		add_child(light)

	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.15
	mesh.bottom_radius = 1.15
	mesh.height = 0.02
	mesh.radial_segments = 16
	disc.mesh = mesh
	disc.position = Vector3(0.0, -0.62, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color, 0.22)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc.material_override = material
	add_child(disc)

	var shadow := MeshInstance3D.new()
	shadow.name = "GhostBlobShadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.4, 4.8)
	shadow.mesh = plane
	shadow.position = Vector3(0.0, -0.635, 0.0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow_material := StandardMaterial3D.new()
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.albedo_color = Color(0.0, 0.0, 0.0, 0.32)
	shadow_material.albedo_texture = PlayerCar._radial_texture()
	shadow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shadow.material_override = shadow_material
	add_child(shadow)


func set_vehicle_model(id: int) -> void:
	model_id = id
	if _vehicle_visual != null:
		_vehicle_visual.set_model(model_id, true)


func set_race_pose(course_transform: Transform3D, speed_meters_per_second: float) -> void:
	var new_forward := -course_transform.basis.z.normalized()
	var heading_delta := atan2(
		_previous_forward.cross(new_forward).y,
		_previous_forward.dot(new_forward)
	)
	_steering_angle = clampf(heading_delta * 2.5, -0.32, 0.32)
	_previous_forward = new_forward
	global_transform = course_transform
	_speed_meters_per_second = speed_meters_per_second


func _process(delta: float) -> void:
	if _vehicle_visual != null:
		_vehicle_visual.animate_wheels(_speed_meters_per_second, _steering_angle, delta)
