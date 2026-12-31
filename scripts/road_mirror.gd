extends Node3D

## Planar mirror for the wet road. A second camera renders the world reflected
## about the car's contact height into a small SubViewport; the road shader
## samples that image at the screen position. Runs only while `wanted` is true.

const MIRROR_SIZE := Vector2i(320, 180)
const WET_SHADER := preload("res://shaders/wet_road.gdshader")
const CONTACT_OFFSET := 0.25

## Set by the race manager each frame: night stage, GRAPHICS on, not drift, not garage.
var wanted := false

var _viewport: SubViewport
var _camera: Camera3D
var _wet_material: ShaderMaterial
var _track: Node
var _car: Node3D
var _road: MeshInstance3D
var _enabled := false


func setup(track_builder: Node, car: Node3D) -> void:
	_track = track_builder
	_car = car


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "RoadMirrorViewport"
	_viewport.size = MIRROR_SIZE
	_viewport.own_world_3d = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.name = "RoadMirrorCamera"
	_viewport.add_child(_camera)
	_wet_material = ShaderMaterial.new()
	_wet_material.shader = WET_SHADER
	_wet_material.set_shader_parameter("mirror_tex", _viewport.get_texture())


func _process(_delta: float) -> void:
	if _road == null and _track != null:
		_road = _track.get("_road_instance") as MeshInstance3D
	_set_enabled(wanted and _road != null and _car != null)
	if not _enabled:
		return
	var main_camera := get_viewport().get_camera_3d()
	if main_camera == null:
		return
	_camera.fov = main_camera.fov
	_camera.keep_aspect = main_camera.keep_aspect
	_camera.near = main_camera.near
	_camera.far = main_camera.far
	# Reflect the camera about the horizontal plane through the car's contact height.
	var plane_y := _car.global_position.y - CONTACT_OFFSET
	var mirror := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3(0, 2.0 * plane_y, 0))
	_camera.global_transform = mirror * main_camera.global_transform


func _set_enabled(value: bool) -> void:
	if value == _enabled:
		return
	_enabled = value
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if value else SubViewport.UPDATE_DISABLED
	if value:
		var base := _road.material_override as StandardMaterial3D
		if base != null:
			_wet_material.set_shader_parameter("asphalt_color", base.albedo_color)
		_road.material_override = _wet_material
	else:
		_road.material_override = _track.get("_road_material") as Material
