class_name SpeedFx
extends CanvasLayer

## Speed/nitro streaks drawn over the 3D view during a race (below the HUD).
## Intensity follows the car's speed and nitro; the GRAPHICS switch can turn
## the whole pass off, and it never runs in the menus.

const START_KMH: float = 110.0
const FULL_KMH: float = 230.0

var enabled: bool = true

var _player: PlayerCar
var _material: ShaderMaterial
var _rect: ColorRect
var _level: float = 0.0
var _boost_tint := Color(1.0, 0.72, 0.3)
var _cruise_tint := Color(0.6, 0.85, 1.0)


func setup(player: PlayerCar) -> void:
	_player = player
	layer = 0
	name = "SpeedFx"
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/speed_lines.gdshader")
	_rect.material = _material
	add_child(_rect)
	visible = false


func _process(delta: float) -> void:
	if _player == null:
		return
	var racing := enabled and not _player.garage_view and _player.controls_enabled
	var target := 0.0
	if racing:
		var speed_kmh := Vector2(_player.linear_velocity.x, _player.linear_velocity.z).length() * 3.6
		target = clampf((speed_kmh - START_KMH) / (FULL_KMH - START_KMH), 0.0, 1.0) * 0.55
		if _player._is_boosting:
			target = minf(target + 0.55, 1.0)
	_level = lerpf(_level, target, clampf(delta * 4.0, 0.0, 1.0))
	visible = _level > 0.02
	if visible:
		_material.set_shader_parameter("intensity", _level)
		var tint := _cruise_tint.lerp(_boost_tint, 1.0 if _player._is_boosting else 0.0)
		_material.set_shader_parameter("tint", tint)
