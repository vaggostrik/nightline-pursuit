class_name Weather
extends Node3D

var _rain: GPUParticles3D


func _ready() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 360
	_rain.lifetime = 1.1
	_rain.fixed_fps = 24
	_rain.emitting = false
	_rain.visible = false
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-40.0, -30.0, -40.0), Vector3(80.0, 60.0, 80.0))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(30.0, 2.0, 30.0)
	process.direction = Vector3(0.0, -1.0, 0.0)
	process.spread = 4.0
	process.initial_velocity_min = 26.0
	process.initial_velocity_max = 34.0
	process.gravity = Vector3(0.0, -30.0, 0.0)
	process.scale_min = 0.6
	process.scale_max = 1.1
	process.color = Color(0.62, 0.78, 1.0, 0.5)
	_rain.process_material = process

	var streak := BoxMesh.new()
	streak.size = Vector3(0.03, 0.55, 0.03)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.62, 0.78, 1.0, 0.45)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak.material = material
	_rain.draw_pass_1 = streak
	add_child(_rain)


func set_rain(enabled: bool) -> void:
	_rain.emitting = enabled
	_rain.visible = enabled


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		global_position = camera.global_position + Vector3.UP * 12.0
