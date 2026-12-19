class_name Traffic
extends Node3D

## Ambient traffic for the standard race. Each car is a non-physical GhostCar
## (like the rivals and the police) that loops the course on a fixed lane.
## Touching one costs the player speed and spins the chassis. There is no
## physics between traffic and the car, so it stays cheap on the HD 630.

const GHOST_SCENE: PackedScene = preload("res://scenes/ghost_car.tscn")
const CAR_COUNT: int = 6
## Four lanes across the 14 m road. Traffic is spaced along the course, so it
## does not stack on top of the rivals (who race at ±3.6).
const LANES: Array[float] = [-4.5, -1.5, 1.5, 4.5]
## Every selectable car except the police cruiser (model 4), which is pursuit only.
const MODEL_IDS: Array[int] = [1, 2, 3, 5, 6, 7, 8, 9]
const MIN_SPEED: float = 24.0   # m/s, about 86 km/h
const MAX_SPEED: float = 34.0   # m/s, about 122 km/h
const HIT_RADIUS: float = 2.4
const HIT_HEIGHT: float = 1.6
const HIT_COOLDOWN: float = 1.5
## First car sits just past the grid so traffic is visible from the first seconds.
const FIRST_SPAWN_DISTANCE: float = 60.0

var _player: PlayerCar
var _track: CurvedTrackBuilder
var _cars: Array[GhostCar] = []
var _distance: PackedFloat32Array = PackedFloat32Array()
var _speed: PackedFloat32Array = PackedFloat32Array()
var _lane: PackedFloat32Array = PackedFloat32Array()
var _cooldown: PackedFloat32Array = PackedFloat32Array()
var _active: bool = false


func setup(player: PlayerCar, track: CurvedTrackBuilder) -> void:
	_player = player
	_track = track
	for index in range(CAR_COUNT):
		var ghost := GHOST_SCENE.instantiate() as GhostCar
		ghost.name = "Traffic%d" % (index + 1)
		ghost.model_id = MODEL_IDS[index % MODEL_IDS.size()]
		ghost.underglow_light_enabled = false
		add_child(ghost)
		ghost.visible = false
		_cars.append(ghost)
		_distance.append(0.0)
		_speed.append(MIN_SPEED)
		_lane.append(0.0)
		_cooldown.append(0.0)
	stop()


func start() -> void:
	## Called when the race clock starts. Spreads the cars around the course.
	_active = true
	var spacing := (CurvedTrackBuilder.COURSE_LENGTH - FIRST_SPAWN_DISTANCE) / float(CAR_COUNT)
	for index in range(CAR_COUNT):
		_distance[index] = FIRST_SPAWN_DISTANCE + spacing * float(index)
		_speed[index] = randf_range(MIN_SPEED, MAX_SPEED)
		_lane[index] = LANES[index % LANES.size()]
		_cooldown[index] = 0.0
		_cars[index].visible = true


func stop() -> void:
	_active = false
	for ghost in _cars:
		ghost.visible = false


func _process(delta: float) -> void:
	if not _active or _track == null or _player == null:
		return
	for index in range(_cars.size()):
		_distance[index] = fposmod(_distance[index] + _speed[index] * delta, CurvedTrackBuilder.COURSE_LENGTH)
		var ghost := _cars[index]
		ghost.set_race_pose(_track.get_course_transform(_distance[index], _lane[index]), _speed[index])
		_cooldown[index] = maxf(_cooldown[index] - delta, 0.0)
		if _cooldown[index] <= 0.0 and _touches_player(ghost):
			_cooldown[index] = HIT_COOLDOWN
			var push := _player.global_position - ghost.global_position
			_player.apply_traffic_hit(push)


func _touches_player(ghost: GhostCar) -> bool:
	var offset := _player.global_position - ghost.global_position
	var flat := Vector2(offset.x, offset.z)
	return flat.length() < HIT_RADIUS and absf(offset.y) < HIT_HEIGHT
