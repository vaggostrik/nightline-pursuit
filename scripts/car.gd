class_name PlayerCar
extends VehicleBody3D

@export var max_engine_force: float = 2800.0
@export var reverse_engine_force: float = 1600.0
@export var nitro_force_multiplier: float = 1.65
@export var max_steering_angle: float = 0.55
@export var max_speed_kmh: float = 220.0
## Below these wheel grip values (1.0 = full grip) ABS and traction control act.
@export var abs_grip_threshold: float = 0.7
@export var traction_grip_threshold: float = 0.6
## Traction control stays off below this speed so pull-away from a standstill is not cut.
@export var traction_control_min_kmh: float = 25.0
@export var steering_response: float = 3.5
@export var camera_follow_speed: float = 5.0
## Seconds of full throttle at (almost) standstill before the car is put back on the road.
@export var stuck_rescue_seconds: float = 3.0
@export var nitro_capacity: float = 100.0
@export var nitro_drain_per_second: float = 32.0
@export var drift_charge_per_second: float = 24.0

@onready var follow_camera: Camera3D = get_node("../Camera3D")
@onready var speed_label: Label = get_node("../HUD/SpeedLabel")
@onready var track_builder: CurvedTrackBuilder = get_node("../CurvedTrackBuilder")
@onready var theme_manager: TrackThemeManager = get_node("../TrackThemeManager")
@onready var drift_arena: DriftArena = get_node("../DriftArena")
@onready var sound_manager: SoundManager = get_node("../SoundManager")
@onready var nitro_bar: ProgressBar = get_node("../HUD/NitroBar")
@onready var _all_wheels: Array[VehicleWheel3D] = [
	get_node("FrontLeftWheel") as VehicleWheel3D,
	get_node("FrontRightWheel") as VehicleWheel3D,
	get_node("RearLeftWheel") as VehicleWheel3D,
	get_node("RearRightWheel") as VehicleWheel3D,
]
@onready var _rear_wheels: Array[VehicleWheel3D] = [_all_wheels[2], _all_wheels[3]]
@onready var rear_wheels: Array[VehicleWheel3D] = [
	$RearLeftWheel,
	$RearRightWheel
]
@onready var headlight_nodes: Array[SpotLight3D] = [
	$LeftHeadlightSpot,
	$RightHeadlightSpot
]
@onready var brake_lights: Array[OmniLight3D] = [
	$LeftBrakeLight,
	$RightBrakeLight
]
@onready var body_collision: CollisionShape3D = $CollisionShape3D

var nitro_charge: float = 100.0
var controls_enabled: bool = false
var _finish_locked: bool = false
var _steering_input: float = 0.0
var _course_distance: float = 0.0
var _stuck_time: float = 0.0
var _base_rear_grip: float = 1.35
var _headlights_on: bool = false
var _is_drifting: bool = false
var _is_boosting: bool = false
var _is_braking: bool = false
var _was_boosting: bool = false
var _hud_accumulator: float = 0.0
var _drift_emitters: Array[GPUParticles3D] = []
var _spray_emitters: Array[GPUParticles3D] = []
var _flame_emitters: Array[GPUParticles3D] = []
var _is_spraying: bool = false
var _drift_materials: Array[ParticleProcessMaterial] = []
var _camera_time: float = 0.0
var _vehicle_visual: VehicleVisual
var _selected_model_id: int = 0
var _paint_id: int = 0
var _sport_kit: Node3D
var _sport_kit_enabled: bool = false
var _reset_key_held: bool = false
var _underglow_light: OmniLight3D
var _fill_light: OmniLight3D
var _underglow_disc: MeshInstance3D
var _underglow_material: StandardMaterial3D
var _garage_light: OmniLight3D
# Baked once while the menus are open so the car body reflects the neon city.
var _menu_reflection_probe: ReflectionProbe
var garage_view: bool = false
var garage_h_offset: float = 0.0
var camera_mode: int = 0
var _garage_angle: float = 0.6
var _garage_stage: Node3D
var _garage_stage_enabled: bool = false
var _garage_spin: float = 0.0

## Dedicated light layer so the soft car fill never illuminates the road.
const CAR_FILL_LIGHT_LAYER: int = 20
## Height (m, above the car origin) the garage camera aims at. Lower than the
## car's centre so the car sits in the upper part of the frame, clear of the
## swatch and button row along the bottom of the menu.
const GARAGE_LOOK_HEIGHT: float = -0.25

const CAMERA_PRESETS: Array[Vector3] = [
	Vector3(0.0, 3.4, 7.0),
	Vector3(0.0, 2.4, 6.0),
	Vector3(0.0, 1.15, -1.6)
]


func _ready() -> void:
	nitro_charge = nitro_capacity
	_create_underglow()
	_hide_prototype_meshes()
	_vehicle_visual = VehicleVisual.new()
	_vehicle_visual.name = "ImportedVehicle"
	add_child(_vehicle_visual)
	set_vehicle_model(1)
	_create_particle_effects()
	theme_manager.theme_changed.connect(_on_theme_changed)
	_on_theme_changed(theme_manager.active_theme_id, theme_manager.get_theme_name())
	_update_headlights()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("lights"):
		_headlights_on = not _headlights_on
		_update_headlights()
	elif event.is_action_pressed("camera"):
		camera_mode = (camera_mode + 1) % CAMERA_PRESETS.size()



func _physics_process(delta: float) -> void:
	if not theme_manager.drift_mode:
		_course_distance = maxf(
			_course_distance,
			track_builder.get_nearest_course_distance(global_position, _course_distance)
		)
	var reset_key_down := Input.is_action_pressed("recover")
	if reset_key_down and not _reset_key_held:
		_reset_upright()
	_reset_key_held = reset_key_down
	var throttle := _get_throttle_input() if controls_enabled else 0.0
	var steer_input := _get_steering_input() if controls_enabled else 0.0
	var speed_kmh := Vector2(linear_velocity.x, linear_velocity.z).length() * 3.6
	var forward_speed := linear_velocity.dot(-global_basis.z)
	var reversing_input := throttle < 0.0

	_is_braking = controls_enabled and reversing_input and forward_speed > 2.0
	_is_drifting = (
		controls_enabled
		and Input.is_action_pressed("drift")
		and absf(steer_input) > 0.12
		and speed_kmh > 18.0
	)
	_is_boosting = (
		controls_enabled
		and Input.is_action_pressed("nitro")
		and throttle > 0.0
		and nitro_charge > 0.0
	)
	_is_spraying = (
		controls_enabled
		and speed_kmh > 25.0
		and not _is_drifting
		and theme_manager.active_theme_id == 2
	)
	if _is_boosting and not _was_boosting:
		sound_manager.play_turbo()
	_was_boosting = _is_boosting

	if _is_boosting:
		nitro_charge = maxf(nitro_charge - nitro_drain_per_second * delta, 0.0)
	elif _is_drifting:
		nitro_charge = minf(nitro_charge + drift_charge_per_second * delta, nitro_capacity)

	if _finish_locked:
		engine_force = 0.0
		brake = 42.0
	elif _is_braking:
		engine_force = 0.0
		brake = 26.0
	elif controls_enabled:
		brake = 0.0
		var force := max_engine_force if throttle > 0.0 else reverse_engine_force
		if _is_boosting:
			force *= nitro_force_multiplier
		engine_force = -throttle * force
	else:
		engine_force = 0.0
		brake = 3.0

	# Top speed, traction control (not while drifting) and ABS (only while braking).
	if controls_enabled and throttle > 0.0 and speed_kmh >= max_speed_kmh:
		engine_force = 0.0
	elif not _finish_locked and throttle > 0.0 and not _is_drifting and not _is_braking and speed_kmh >= traction_control_min_kmh:
		engine_force = _traction_limited(engine_force)
	if _is_braking:
		brake = _abs_limited(brake)

	var speed_steer_factor := clampf(1.0 - speed_kmh / 210.0, 0.42, 1.0)
	var steer_rate := steering_response * (1.6 if absf(steer_input) < 0.05 else 1.0)
	_steering_input = move_toward(_steering_input, steer_input, steer_rate * delta)
	steering = _steering_input * max_steering_angle * speed_steer_factor
	if _vehicle_visual != null:
		var forward_speed_now := linear_velocity.dot(-global_basis.z)
		_vehicle_visual.animate_wheels(forward_speed_now, steering, delta)
	for wheel in rear_wheels:
		wheel.wheel_friction_slip = 0.52 if _is_drifting else _base_rear_grip

	for light in brake_lights:
		light.visible = _is_braking
	if _finish_locked and speed_kmh < 0.8:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO

	# Wedged against the barrier with the throttle held: put the car back on the road.
	if controls_enabled and not _finish_locked and not garage_view and throttle > 0.5 and speed_kmh < 2.0:
		_stuck_time += delta
		if _stuck_time >= stuck_rescue_seconds:
			_stuck_time = 0.0
			_reset_upright()
	else:
		_stuck_time = 0.0
	_update_particles()
	if not garage_view:
		_update_follow_camera(delta)
	sound_manager.set_vehicle_state(speed_kmh, throttle, _is_drifting, _is_boosting, _is_braking)
	_hud_accumulator += delta
	if _hud_accumulator >= 0.08:
		_hud_accumulator = 0.0
		nitro_bar.value = nitro_charge
		speed_label.text = "SPEED %03d km/h" % roundi(speed_kmh)


func _process(delta: float) -> void:
	_camera_time += delta
	if garage_view:
		_update_garage_camera(delta)


## The follow camera runs in the physics step, next to the car it follows, so both
## move on the same tick. Updating it per rendered frame made the close view judder.
func _update_follow_camera(delta: float) -> void:
	var yaw_basis := Basis(Vector3.UP, rotation.y)
	var shake := sin(_camera_time * 39.0) * 0.055 if _is_boosting else 0.0
	var look_ahead := Vector3(linear_velocity.x, 0.0, linear_velocity.z) * 0.16
	var preset := CAMERA_PRESETS[camera_mode]
	var target_position := global_position + yaw_basis * (preset + Vector3.UP * shake)
	var blend := 1.0 - exp(-camera_follow_speed * delta)
	follow_camera.global_position = follow_camera.global_position.lerp(target_position, blend)
	follow_camera.h_offset = 0.0
	var look_target := global_position + Vector3.UP * 0.8
	if camera_mode == 2:
		look_target = global_position + yaw_basis * Vector3(0.0, 1.0, -20.0)
	follow_camera.look_at(look_target + look_ahead, Vector3.UP)
	var target_fov := 70.0 + (14.0 if _is_boosting else 0.0) + clampf(
		Vector2(linear_velocity.x, linear_velocity.z).length() * 0.09,
		0.0,
		8.0
	)
	if camera_mode == 2:
		target_fov += 6.0
	follow_camera.fov = lerpf(follow_camera.fov, target_fov, blend)


func set_garage_view(enabled: bool) -> void:
	garage_view = enabled
	if enabled:
		_camera_time = 0.0
	else:
		set_garage_stage(false)
	if _garage_light != null:
		_garage_light.visible = enabled
		_garage_light.light_energy = 2.6 if enabled else 0.0


func set_garage_stage(enabled: bool) -> void:
	_garage_stage_enabled = enabled
	_build_garage_stage()
	if _garage_stage != null:
		_garage_stage.visible = enabled
	if track_builder != null:
		track_builder.set_garage_mode(enabled)
		# The garage stage sits where the car is, so hide the course around it:
		# barriers, pillars and road would otherwise cut through the car.
		track_builder.visible = not enabled
	if not enabled:
		_garage_spin = 0.0
		if _vehicle_visual != null:
			_vehicle_visual.rotation.y = 0.0
		if _sport_kit != null:
			_sport_kit.rotation.y = 0.0


func _build_garage_stage() -> void:
	if _garage_stage != null:
		return
	_garage_stage = Node3D.new()
	_garage_stage.name = "GarageStage"
	_garage_stage.visible = false
	add_child(_garage_stage)

	# Dark circular display platform under the car.
	var platform := MeshInstance3D.new()
	platform.name = "GaragePlatform"
	var platform_mesh := CylinderMesh.new()
	platform_mesh.top_radius = 3.5
	platform_mesh.bottom_radius = 3.7
	platform_mesh.height = 0.12
	platform_mesh.radial_segments = 48
	platform.mesh = platform_mesh
	platform.position = Vector3(0.0, -0.7, 0.0)
	platform.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var platform_material := StandardMaterial3D.new()
	platform_material.albedo_color = Color(0.045, 0.05, 0.065)
	platform_material.metallic = 0.35
	platform_material.roughness = 0.45
	platform.material_override = platform_material
	_garage_stage.add_child(platform)

	# Warm edge ring so the platform reads as a lit stage, not a black hole.
	var ring := MeshInstance3D.new()
	ring.name = "GaragePlatformRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 3.44
	ring_mesh.outer_radius = 3.58
	ring_mesh.rings = 48
	ring_mesh.ring_segments = 6
	ring.mesh = ring_mesh
	ring.position = Vector3(0.0, -0.637, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.albedo_color = Color(0.55, 0.35, 0.1)
	ring.material_override = ring_material
	_garage_stage.add_child(ring)

	# Wide dark floor that hides the asphalt, lines and start gate around us.
	var floor_disc := MeshInstance3D.new()
	floor_disc.name = "GarageFloor"
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 8.0
	floor_mesh.bottom_radius = 8.0
	floor_mesh.height = 0.04
	floor_mesh.radial_segments = 48
	floor_disc.mesh = floor_mesh
	floor_disc.position = Vector3(0.0, -0.665, 0.0)
	floor_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.022, 0.026, 0.036)
	floor_material.roughness = 0.8
	floor_disc.material_override = floor_material
	_garage_stage.add_child(floor_disc)

	# Enclosing wall: an inward-facing cylinder that hides the track/spectators.
	var wall := MeshInstance3D.new()
	wall.name = "GarageWall"
	var wall_mesh := CylinderMesh.new()
	wall_mesh.top_radius = 6.5
	wall_mesh.bottom_radius = 6.5
	wall_mesh.height = 11.0
	wall_mesh.radial_segments = 40
	wall_mesh.cap_top = false
	wall_mesh.cap_bottom = false
	wall.mesh = wall_mesh
	wall.position = Vector3(0.0, 4.4, 0.0)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wall_material := StandardMaterial3D.new()
	wall_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wall_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	wall_material.albedo_color = Color(0.012, 0.016, 0.026)
	wall.material_override = wall_material
	_garage_stage.add_child(wall)

	# Ceiling disc closes the top opening above the camera.
	var ceiling := MeshInstance3D.new()
	ceiling.name = "GarageCeiling"
	var ceiling_mesh := CylinderMesh.new()
	ceiling_mesh.top_radius = 6.5
	ceiling_mesh.bottom_radius = 6.5
	ceiling_mesh.height = 0.1
	ceiling_mesh.radial_segments = 40
	ceiling.mesh = ceiling_mesh
	ceiling.position = Vector3(0.0, 9.9, 0.0)
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ceiling_material := StandardMaterial3D.new()
	ceiling_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ceiling_material.albedo_color = Color(0.008, 0.01, 0.018)
	ceiling.material_override = ceiling_material
	_garage_stage.add_child(ceiling)


func _update_garage_camera(delta: float) -> void:
	if _garage_stage_enabled:
		# Fixed 3/4 front view; the car itself turns slowly on the platform.
		_garage_spin += delta * 0.35
		if _vehicle_visual != null:
			_vehicle_visual.rotation.y = _garage_spin
		if _sport_kit != null:
			_sport_kit.rotation.y = _garage_spin
		var stage_basis := Basis(Vector3.UP, rotation.y)
		follow_camera.global_position = global_position + stage_basis * Vector3(3.4, 2.05, -4.6)
		# Aiming below the car's centre lifts it above the bottom swatch and
		# button row; aiming at the centre left the car sitting too low.
		follow_camera.look_at(global_position + Vector3.UP * GARAGE_LOOK_HEIGHT, Vector3.UP)
		follow_camera.fov = 43.0
		follow_camera.h_offset = 0.0
		return

	_garage_angle += delta * 0.34
	var spec := VehicleVisual.get_model_spec(maxi(_selected_model_id, 1))
	var length: float = float(spec["dimensions"].z)
	var radius := 4.6 + length * 0.82
	var height := 1.0 + length * 0.16
	var offset := Vector3(cos(_garage_angle) * radius, height, sin(_garage_angle) * radius)
	follow_camera.global_position = global_position + offset
	follow_camera.look_at(global_position + Vector3.UP * (0.35 + length * 0.05), Vector3.UP)
	follow_camera.fov = 42.0
	follow_camera.h_offset = garage_h_offset * (radius / 6.4)


func set_garage_framing(offset: float) -> void:
	garage_h_offset = offset


func set_menu_reflections(enabled: bool) -> void:
	if enabled and _menu_reflection_probe == null:
		_menu_reflection_probe = ReflectionProbe.new()
		_menu_reflection_probe.name = "MenuReflectionProbe"
		# Baked once per menu entry (UPDATE_ONCE): no per-frame cost on
		# integrated GPUs, but the car paint still catches the neon around it.
		_menu_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		_menu_reflection_probe.size = Vector3(18.0, 10.0, 18.0)
		_menu_reflection_probe.position = Vector3(0.0, 2.2, 0.0)
		_menu_reflection_probe.box_projection = true
		_menu_reflection_probe.intensity = 1.0
		_menu_reflection_probe.enable_shadows = false
		add_child(_menu_reflection_probe)
	if _menu_reflection_probe == null:
		return
	_menu_reflection_probe.visible = enabled


func get_slip_angle() -> float:
	var body_basis := global_basis
	if absf(body_basis.determinant()) < 0.000001:
		return 0.0
	var local_velocity := body_basis.inverse() * linear_velocity
	return atan2(local_velocity.x, absf(local_velocity.z) + 0.001)


func set_race_control(enabled: bool) -> void:
	controls_enabled = enabled


## Called by Traffic when the player touches a traffic car. Bleeds speed and
## spins the chassis in the direction the car was hit from; the spin side is
## picked from which way the push points so the car turns away from the hit.
func apply_traffic_hit(push_direction: Vector3) -> void:
	if not controls_enabled:
		return
	var flat_push := Vector3(push_direction.x, 0.0, push_direction.z)
	if flat_push.length_squared() < 0.0001:
		return
	flat_push = flat_push.normalized()
	linear_velocity *= 0.65
	apply_central_impulse(flat_push * mass * 1.2)
	var spin_sign := 1.0 if flat_push.cross(-global_basis.z).y > 0.0 else -1.0
	apply_torque_impulse(Vector3.UP * spin_sign * mass * 0.9)


func set_paint(paint_id: int) -> void:
	_paint_id = clampi(paint_id, 0, VehicleVisual.PAINT_COLORS.size() - 1)
	if _vehicle_visual != null:
		_vehicle_visual.set_paint(VehicleVisual.PAINT_COLORS[_paint_id])

func set_vehicle_model(model_id: int) -> void:
	if _vehicle_visual == null:
		return
	var safe_id := clampi(model_id, 1, VehicleVisual.get_model_count())
	if safe_id == _selected_model_id:
		return
	_selected_model_id = safe_id
	_vehicle_visual.set_model(safe_id, false)
	_vehicle_visual.set_paint(VehicleVisual.PAINT_COLORS[_paint_id])
	var spec := VehicleVisual.get_model_spec(safe_id)
	sound_manager.set_engine_profile(str(spec["engine"]))
	_build_sport_kit()
	_apply_fill_light_layer()
	var dimensions: Vector3 = spec["dimensions"]
	var wheel_x: float = spec["wheel_x"]
	var wheel_z: float = spec["wheel_z"]
	var collision := BoxShape3D.new()
	collision.size = Vector3(dimensions.x, dimensions.y, dimensions.z)
	body_collision.shape = collision
	body_collision.position = Vector3(0.0, dimensions.y * 0.5 - 0.25, 0.0)
	$FrontLeftWheel.position = Vector3(-wheel_x, -0.22, -wheel_z)
	$FrontRightWheel.position = Vector3(wheel_x, -0.22, -wheel_z)
	$RearLeftWheel.position = Vector3(-wheel_x, -0.22, wheel_z)
	$RearRightWheel.position = Vector3(wheel_x, -0.22, wheel_z)


func set_sport_kit(enabled: bool) -> void:
	_sport_kit_enabled = enabled
	if _sport_kit != null:
		_sport_kit.visible = enabled


func _apply_fill_light_layer() -> void:
	if _vehicle_visual != null:
		_mark_fill_light_layer(_vehicle_visual)
	if _sport_kit != null:
		_mark_fill_light_layer(_sport_kit)


func _mark_fill_light_layer(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).layers |= 1 << (CAR_FILL_LIGHT_LAYER - 1)
	for child in node.get_children():
		_mark_fill_light_layer(child)


func _build_sport_kit() -> void:
	if _sport_kit != null:
		remove_child(_sport_kit)
		_sport_kit.queue_free()
	_sport_kit = Node3D.new()
	_sport_kit.name = "SportKit"
	add_child(_sport_kit)

	var spec := VehicleVisual.get_model_spec(maxi(_selected_model_id, 1))
	var length: float = float(spec["dimensions"].z)
	var width: float = float(spec["dimensions"].x)

	# Kit material matches the car's paint so the wing looks factory-fitted.
	var kit_material := StandardMaterial3D.new()
	kit_material.albedo_color = Color(0.05, 0.05, 0.06)
	kit_material.metallic = 0.3
	kit_material.roughness = 0.4
	kit_material.metallic_specular = 0.5
	_sport_kit.set_meta("material", kit_material)
	_vehicle_visual.set_kit_material(kit_material)

	# Angled rear wing using a custom surface (airfoil profile, not a flat box).
	var wing := MeshInstance3D.new()
	wing.name = "RearWing"
	var wing_mesh := _make_wing_mesh(width * 0.92, 0.34)
	wing.mesh = wing_mesh
	wing.position = Vector3(0.0, 0.66, length * 0.5 - 0.32)
	wing.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	wing.material_override = kit_material
	wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sport_kit.add_child(wing)

	# Sculpted wing mounts.
	for side in [-1.0, 1.0]:
		var mount := MeshInstance3D.new()
		var mount_mesh := BoxMesh.new()
		mount_mesh.size = Vector3(0.05, 0.32, 0.1)
		mount.mesh = mount_mesh
		mount.position = Vector3(side * width * 0.28, 0.5, length * 0.5 - 0.32)
		mount.rotation_degrees = Vector3(8.0, 0.0, 0.0)
		mount.material_override = kit_material
		_sport_kit.add_child(mount)

	# Front splitter: a thin angled plate under the nose.
	var splitter := MeshInstance3D.new()
	var splitter_mesh := BoxMesh.new()
	splitter_mesh.size = Vector3(width * 0.94, 0.035, 0.18)
	splitter.mesh = splitter_mesh
	splitter.position = Vector3(0.0, -0.3, -length * 0.5 + 0.08)
	splitter.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	splitter.material_override = kit_material
	_sport_kit.add_child(splitter)

	_sport_kit.visible = _sport_kit_enabled


func _make_wing_mesh(span: float, chord: float) -> ArrayMesh:
	# Simple airfoil: a tapered plate that is thicker at the leading edge.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_span := span * 0.5
	var leading := chord * 0.5
	var trailing := chord * 0.5
	var front_thickness := 0.045
	var rear_thickness := 0.012
	# Top surface
	surface.add_vertex(Vector3(-half_span, front_thickness, -leading))
	surface.add_vertex(Vector3(half_span, front_thickness, -leading))
	surface.add_vertex(Vector3(half_span, rear_thickness, trailing))
	surface.add_vertex(Vector3(-half_span, front_thickness, -leading))
	surface.add_vertex(Vector3(half_span, rear_thickness, trailing))
	surface.add_vertex(Vector3(-half_span, rear_thickness, trailing))
	# Bottom surface (reversed winding)
	surface.add_vertex(Vector3(-half_span, 0.0, -leading))
	surface.add_vertex(Vector3(half_span, rear_thickness, trailing))
	surface.add_vertex(Vector3(half_span, 0.0, -leading))
	surface.add_vertex(Vector3(-half_span, 0.0, -leading))
	surface.add_vertex(Vector3(-half_span, rear_thickness, trailing))
	surface.add_vertex(Vector3(half_span, rear_thickness, trailing))
	surface.generate_normals()
	return surface.commit()


func stop_after_finish() -> void:
	_finish_locked = true
	controls_enabled = false
	engine_force = 0.0
	brake = 42.0
	linear_velocity *= 0.25
	angular_velocity = Vector3.ZERO


func reset_for_race() -> void:
	global_transform = track_builder.get_course_transform(0.0)
	_reset_dynamic_state()


func reset_for_drift() -> void:
	global_transform = drift_arena.get_start_transform()
	_reset_dynamic_state()


func _reset_dynamic_state() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	engine_force = 0.0
	brake = 0.0
	_steering_input = 0.0
	_course_distance = 0.0
	nitro_charge = nitro_capacity
	_is_drifting = false
	_is_boosting = false
	_is_braking = false
	_was_boosting = false
	_update_particles()
	controls_enabled = false
	_finish_locked = false


func _hide_prototype_meshes() -> void:
	for node_name in [
		"BodyMesh",
		"Cabin",
		"Spoiler",
		"Hood",
		"FrontBumper",
		"RearBumper",
		"FrontGrille",
		"LeftMirror",
		"RightMirror",
		"LeftHeadlamp",
		"RightHeadlamp",
		"LeftTailLamp",
		"RightTailLamp"
	]:
		var visual := get_node_or_null(node_name) as GeometryInstance3D
		if visual != null:
			visual.visible = false
	for wheel_name in ["FrontLeftWheel", "FrontRightWheel", "RearLeftWheel", "RearRightWheel"]:
		for visual_name in ["WheelVisual", "RimVisual"]:
			var visual := get_node_or_null("%s/%s" % [wheel_name, visual_name]) as GeometryInstance3D
			if visual != null:
				visual.visible = false


func _traction_limited(force: float) -> float:
	var grip := minf(_rear_wheels[0].get_skidinfo(), _rear_wheels[1].get_skidinfo())
	if grip >= traction_grip_threshold:
		return force
	return force * clampf(grip / traction_grip_threshold, 0.25, 1.0)


func _abs_limited(requested: float) -> float:
	for wheel in _all_wheels:
		if wheel.get_skidinfo() < abs_grip_threshold:
			return requested * 0.25
	return requested


func _get_throttle_input() -> float:
	var forward := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var reverse := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	return float(forward) - float(reverse)


func _get_steering_input() -> float:
	var left := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	return float(left) - float(right)


func _nearest_road_distance() -> float:
	var best_distance := _course_distance
	var best_squared := INF
	var sample := 0.0
	while sample < 1000.0:
		var point: Vector3 = track_builder.get_course_transform(sample).origin
		var squared := Vector2(point.x - global_position.x, point.z - global_position.z).length_squared()
		if squared < best_squared:
			best_squared = squared
			best_distance = sample
		sample += 5.0
	return best_distance


func _reset_upright() -> void:
	if theme_manager.drift_mode:
		reset_for_drift()
		return
	# Use the road point nearest the car. _course_distance does not wrap on later laps,
	# so reusing it would put the car at the end of the course.
	_course_distance = _nearest_road_distance()
	var recovery_transform := track_builder.get_course_transform(_course_distance)
	var forward := -recovery_transform.basis.z
	var flat_forward := Vector3(forward.x, 0.0, forward.z).normalized()
	global_transform = Transform3D(
		Basis.looking_at(flat_forward, Vector3.UP),
		recovery_transform.origin + Vector3.UP * 0.3
	)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	engine_force = 0.0
	brake = 0.0
	_steering_input = 0.0


func _on_theme_changed(theme_id: int, _theme_name: String) -> void:
	match theme_id:
		1:
			_base_rear_grip = 1.95
			_set_drift_particle_color(Color(0.72, 0.78, 0.8, 0.58))
			_set_underglow(Color(1.0, 0.5, 0.15), 0.16)
		2:
			# Realistic night: cool white underglow and tyre smoke, no neon tint.
			_base_rear_grip = 1.8
			_set_drift_particle_color(Color(0.72, 0.76, 0.8, 0.6))
			_set_underglow(Color(0.7, 0.76, 0.84), 0.2)
		3:
			_base_rear_grip = 1.8
			_set_drift_particle_color(Color(0.48, 0.34, 0.19, 0.8))
			_set_underglow(Color(0.9, 0.9, 1.0), 0.0)
	_headlights_on = theme_id == 2
	_update_headlights()


func _update_headlights() -> void:
	for light in headlight_nodes:
		light.visible = _headlights_on


func _create_underglow() -> void:
	_underglow_light = OmniLight3D.new()
	_underglow_light.name = "UnderglowLight"
	_underglow_light.position = Vector3(0.0, -0.42, 0.0)
	_underglow_light.light_energy = 0.35
	_underglow_light.omni_range = 2.8
	_underglow_light.shadow_enabled = false
	add_child(_underglow_light)

	var disc := MeshInstance3D.new()
	disc.name = "UnderglowDisc"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.2
	mesh.bottom_radius = 1.2
	mesh.height = 0.02
	mesh.radial_segments = 18
	disc.mesh = mesh
	disc.position = Vector3(0.0, -0.62, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_underglow_material = StandardMaterial3D.new()
	_underglow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_underglow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_underglow_material.albedo_color = Color(0.1, 0.85, 1.0, 0.24)
	_underglow_material.albedo_texture = _radial_texture()
	_underglow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc.material_override = _underglow_material
	add_child(disc)
	_underglow_disc = disc
	_create_blob_shadow()

	_garage_light = OmniLight3D.new()
	_garage_light.name = "GarageKeyLight"
	_garage_light.position = Vector3(-2.0, 4.2, 1.5)
	_garage_light.light_color = Color(1.0, 0.94, 0.86)
	_garage_light.light_energy = 0.0
	_garage_light.omni_range = 14.0
	_garage_light.shadow_enabled = false
	_garage_light.visible = false
	add_child(_garage_light)

	# Soft fill so the body never reads as a black silhouette at night. It is
	# restricted to a dedicated layer that only the car meshes use, so it can
	# never burn a white pool into the asphalt behind the car.
	_fill_light = OmniLight3D.new()
	_fill_light.name = "CarFillLight"
	_fill_light.position = Vector3(0.0, 3.0, 0.3)
	_fill_light.light_color = Color(0.95, 0.96, 1.0)
	_fill_light.light_energy = 0.9
	_fill_light.omni_range = 9.0
	_fill_light.shadow_enabled = false
	_fill_light.light_cull_mask = 1 << (CAR_FILL_LIGHT_LAYER - 1)
	add_child(_fill_light)


func _create_blob_shadow() -> void:
	# Cheap contact shadow: a soft dark ellipse under the chassis.
	var shadow := MeshInstance3D.new()
	shadow.name = "BlobShadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.4, 4.8)
	shadow.mesh = plane
	shadow.position = Vector3(0.0, -0.635, 0.0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.0, 0.0, 0.0, 0.4)
	material.albedo_texture = _radial_texture()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shadow.material_override = material
	add_child(shadow)


static func _radial_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	return texture


func _set_underglow(color: Color, alpha: float) -> void:
	_underglow_light.light_color = color
	_underglow_light.light_energy = 0.35 if alpha > 0.01 else 0.0
	_underglow_light.visible = alpha > 0.01
	_underglow_disc.visible = alpha > 0.01
	_underglow_material.albedo_color = Color(color, alpha)


func _create_particle_effects() -> void:
	_drift_emitters.append(_make_particle_emitter(
		"LeftDriftParticles",
		Vector3(-0.88, -0.08, 1.5),
		Color(0.72, 0.78, 0.8, 0.58),
		18,
		0.72,
		2.0
	))
	_drift_emitters.append(_make_particle_emitter(
		"RightDriftParticles",
		Vector3(0.88, -0.08, 1.5),
		Color(0.72, 0.78, 0.8, 0.58),
		18,
		0.72,
		2.0
	))
	_flame_emitters.append(_make_particle_emitter(
		"BlueNitroFlame",
		Vector3(-0.42, -0.03, 2.03),
		Color(0.08, 0.48, 1.0, 0.9),
		10,
		0.24,
		6.5
	))
	_flame_emitters.append(_make_particle_emitter(
		"OrangeNitroFlame",
		Vector3(0.42, -0.03, 2.03),
		Color(1.0, 0.33, 0.05, 0.9),
		10,
		0.24,
		6.5
	))
	_spray_emitters.append(_make_particle_emitter(
		"LeftSprayParticles",
		Vector3(-0.8, -0.32, 1.6),
		Color(0.7, 0.86, 1.0, 0.45),
		12,
		0.5,
		2.4
	))
	_spray_emitters.append(_make_particle_emitter(
		"RightSprayParticles",
		Vector3(0.8, -0.32, 1.6),
		Color(0.7, 0.86, 1.0, 0.45),
		12,
		0.5,
		2.4
	))
	for emitter in _drift_emitters:
		emitter.emitting = false
	for emitter in _spray_emitters:
		emitter.emitting = false
	for emitter in _flame_emitters:
		emitter.emitting = false


func _make_particle_emitter(
	emitter_name: String,
	emitter_position: Vector3,
	color: Color,
	particle_count: int,
	particle_lifetime: float,
	initial_velocity: float
) -> GPUParticles3D:
	var emitter := GPUParticles3D.new()
	emitter.name = emitter_name
	emitter.position = emitter_position
	emitter.amount = particle_count
	emitter.lifetime = particle_lifetime
	emitter.emitting = false
	emitter.local_coords = false
	emitter.visibility_aabb = AABB(Vector3(-4, -3, -6), Vector3(8, 6, 10))

	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3(0.0, 0.35, 1.0)
	process_material.spread = 32.0
	process_material.initial_velocity_min = initial_velocity * 0.45
	process_material.initial_velocity_max = initial_velocity
	process_material.gravity = Vector3(0.0, 1.1, 0.0)
	process_material.scale_min = 0.12
	process_material.scale_max = 0.32
	process_material.color = color
	emitter.process_material = process_material

	var particle_mesh := SphereMesh.new()
	particle_mesh.radial_segments = 6
	particle_mesh.rings = 3
	particle_mesh.radius = 0.2
	particle_mesh.height = 0.4
	var particle_material := StandardMaterial3D.new()
	particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_material.albedo_color = Color.WHITE
	particle_mesh.material = particle_material
	emitter.draw_pass_1 = particle_mesh
	add_child(emitter)
	if emitter_name.begins_with("LeftDrift") or emitter_name.begins_with("RightDrift"):
		_drift_materials.append(process_material)
	return emitter


func _update_particles() -> void:
	for emitter in _drift_emitters:
		emitter.emitting = _is_drifting
	for emitter in _spray_emitters:
		emitter.emitting = _is_spraying
	for emitter in _flame_emitters:
		emitter.emitting = _is_boosting


func _set_drift_particle_color(color: Color) -> void:
	for material in _drift_materials:
		material.color = color
