class_name RaceHud
extends Control

## In-race HUD: round speedometer with rev arc, gear and nitro ring (bottom
## right), live standings with gaps (top left), time/lap (top right) and a
## course minimap (bottom left). In the Drift Arena the standings and minimap
## are replaced by a drift score panel.
##
## Everything is plain 2D Controls drawn with draw_arc/draw_line: no textures,
## no shaders, nothing the integrated GPU will notice. The legacy HUD labels
## in main.tscn stay in the scene (other scripts write to them) but are hidden
## by RaceManager.

const GOLD := Color(1.0, 0.77, 0.34)
const CYAN := Color(0.35, 0.82, 1.0)
const RED := Color(1.0, 0.32, 0.3)
const TEXT := Color(0.93, 0.96, 1.0)
const DIM := Color(0.62, 0.7, 0.84)

const SLOW_UPDATE_SECONDS: float = 0.1
# Same shift points the engine audio uses (SoundManager.GEAR_LIMITS).
const GEAR_LIMITS: Array[float] = [22.0, 45.0, 75.0, 110.0, 150.0, 200.0]

var _rm: Node
var _player: PlayerCar
var _track: CurvedTrackBuilder
var _pursuit: Pursuit

var _dial: Dial
var _map: MiniMap
var _board: PanelContainer
var _position_big: Label
var _position_total: Label
var _rows: Array[Dictionary] = []
var _time_panel: PanelContainer
var _time_label: Label
var _lap_label: Label
var _drift_chip: Label
var _drift_panel: PanelContainer
var _drift_title: Label
var _drift_score: Label
var _drift_combo: Label
var _drift_time: Label
var _accumulator: float = 0.0
var _map_ready: bool = false


func setup(race_manager: Node, player: PlayerCar, track: CurvedTrackBuilder, pursuit: Pursuit) -> void:
	_rm = race_manager
	_player = player
	_track = track
	_pursuit = pursuit
	name = "RaceHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_dial()
	_build_map()
	_build_board()
	_build_time_panel()
	_build_drift_panel()
	rebuild_map()
	_refresh_slow()


## Samples the course once so the minimap matches the current track.
func rebuild_map() -> void:
	var points: Array[Vector2] = []
	var distance := 0.0
	while distance <= CurvedTrackBuilder.COURSE_LENGTH:
		var origin := _track.get_course_transform(distance, 0.0).origin
		points.append(Vector2(origin.x, origin.z))
		distance += 20.0
	_map.set_course(points)
	_map_ready = true


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	_update_dial()
	_accumulator += _delta
	if _accumulator >= SLOW_UPDATE_SECONDS:
		_accumulator = 0.0
		_refresh_slow()


# ------------------------------------------------------------------- building

func _build_dial() -> void:
	_dial = Dial.new()
	_dial.name = "Dial"
	_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dial.anchor_left = 1.0
	_dial.anchor_right = 1.0
	_dial.anchor_top = 1.0
	_dial.anchor_bottom = 1.0
	_dial.offset_left = -258.0
	_dial.offset_right = -14.0
	_dial.offset_top = -300.0
	_dial.offset_bottom = -56.0
	add_child(_dial)


func _build_map() -> void:
	_map = MiniMap.new()
	_map.name = "MiniMap"
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.anchor_top = 1.0
	_map.anchor_bottom = 1.0
	_map.offset_left = 16.0
	_map.offset_right = 196.0
	_map.offset_top = -240.0
	_map.offset_bottom = -60.0
	add_child(_map)


func _make_panel(border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.03, 0.06, 0.74)
	style.border_color = border
	style.border_width_left = 4
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _make_label(text: String, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align as HorizontalAlignment
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build_board() -> void:
	_board = _make_panel(GOLD)
	_board.name = "Standings"
	_board.offset_left = 14.0
	_board.offset_top = 12.0
	add_child(_board)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(header)
	_position_big = _make_label("1", 52, GOLD)
	header.add_child(_position_big)
	_position_total = _make_label("/3", 24, DIM)
	_position_total.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(_position_total)

	for index in range(3):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		var place := _make_label("%d" % (index + 1), 16, DIM)
		place.custom_minimum_size = Vector2(16, 0)
		row.add_child(place)
		var racer := _make_label("", 16, TEXT)
		racer.custom_minimum_size = Vector2(118, 0)
		row.add_child(racer)
		var gap := _make_label("", 14, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		gap.custom_minimum_size = Vector2(74, 0)
		row.add_child(gap)
		_rows.append({"row": row, "place": place, "name": racer, "gap": gap})


func _build_time_panel() -> void:
	_time_panel = _make_panel(CYAN)
	_time_panel.name = "TimePanel"
	_time_panel.anchor_left = 1.0
	_time_panel.anchor_right = 1.0
	_time_panel.offset_left = -214.0
	_time_panel.offset_right = -14.0
	_time_panel.offset_top = 12.0
	add_child(_time_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_panel.add_child(box)
	_time_label = _make_label("00:00.0", 36, TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	box.add_child(_time_label)
	_lap_label = _make_label("LAP 1/3", 16, CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	box.add_child(_lap_label)
	_drift_chip = _make_label("", 15, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	box.add_child(_drift_chip)


func _build_drift_panel() -> void:
	_drift_panel = _make_panel(CYAN)
	_drift_panel.name = "DriftPanel"
	_drift_panel.offset_left = 14.0
	_drift_panel.offset_top = 12.0
	_drift_panel.visible = false
	add_child(_drift_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drift_panel.add_child(box)
	_drift_title = _make_label("DRIFT ARENA", 15, CYAN)
	box.add_child(_drift_title)
	_drift_score = _make_label("000000", 46, GOLD)
	box.add_child(_drift_score)
	_drift_combo = _make_label("COMBO x1.0", 18, TEXT)
	box.add_child(_drift_combo)
	_drift_time = _make_label("120 s LEFT", 14, DIM)
	box.add_child(_drift_time)


# -------------------------------------------------------------------- updating

func _update_dial() -> void:
	var velocity := _player.linear_velocity
	var speed_kmh := Vector2(velocity.x, velocity.z).length() * 3.6
	var forward := velocity.dot(-_player.global_basis.z)
	var gear := 1
	for limit in GEAR_LIMITS:
		if speed_kmh >= limit:
			gear += 1
	gear = mini(gear, GEAR_LIMITS.size())
	var gear_text := str(gear)
	var rpm := 0.18
	if forward < -1.0:
		gear_text = "R"
		rpm = clampf(0.2 + speed_kmh / 80.0, 0.2, 0.7)
	elif speed_kmh < 1.5:
		gear_text = "N"
	else:
		var lower := 0.0 if gear == 1 else GEAR_LIMITS[gear - 2]
		var upper := GEAR_LIMITS[gear - 1]
		rpm = 0.3 + 0.7 * clampf((speed_kmh - lower) / maxf(upper - lower, 1.0), 0.0, 1.0)
	_dial.set_state(
		speed_kmh,
		gear_text,
		rpm,
		_player.nitro_charge / maxf(_player.nitro_capacity, 1.0),
		_player._is_boosting
	)


func _refresh_slow() -> void:
	var drift_mode := bool(_rm.get("_drift_mode"))
	_board.visible = not drift_mode
	_map.visible = not drift_mode
	_drift_panel.visible = drift_mode
	_time_panel.visible = true
	var elapsed := float(_rm.get("elapsed_time"))
	var total_laps := int(_rm.get("total_laps"))
	var current_lap := int(_rm.get("current_lap"))

	if drift_mode:
		var left: int = _rm.get_drift_seconds_left()
		_drift_score.text = "%06d" % roundi(float(_rm.get("_drift_score")))
		_drift_combo.text = "COMBO  x%.1f" % float(_rm.get("_drift_combo"))
		_drift_time.text = "%d s LEFT" % left
		_time_label.text = _rm._format_time(elapsed)
		_lap_label.text = "PRACTICE"
		_drift_chip.text = ""
		return

	_time_label.text = _rm._format_time(elapsed)
	_lap_label.text = "LAP %d/%d" % [current_lap, total_laps]
	var combo := float(_rm.get("_drift_combo"))
	_drift_chip.text = "DRIFT x%.1f" % combo if combo > 1.05 else ""

	var standings: Array = _rm.get_standings()
	var player_total := 0.0
	var player_place := 1
	for index in range(standings.size()):
		var entry: Dictionary = standings[index]
		if bool(entry["player"]):
			player_total = float(entry["total"])
			player_place = index + 1
	_position_big.text = str(player_place)
	_position_total.text = "/%d" % standings.size()
	for index in range(_rows.size()):
		var row: Dictionary = _rows[index]
		if index >= standings.size():
			(row["row"] as Control).visible = false
			continue
		(row["row"] as Control).visible = true
		var entry: Dictionary = standings[index]
		var is_player := bool(entry["player"])
		var name_label := row["name"] as Label
		var gap_label := row["gap"] as Label
		name_label.text = str(entry["name"])
		var color := CYAN if is_player else TEXT
		name_label.add_theme_color_override("font_color", color)
		(row["place"] as Label).add_theme_color_override("font_color", CYAN if is_player else DIM)
		if is_player:
			gap_label.text = ""
		else:
			var delta := float(entry["total"]) - player_total
			gap_label.text = "%s %d m" % ["+" if delta >= 0.0 else "-", roundi(absf(delta))]
			gap_label.add_theme_color_override("font_color", RED if delta >= 0.0 else DIM)

	_update_map_dots()


func _update_map_dots() -> void:
	if not _map_ready:
		return
	var dots: Array[Dictionary] = []
	var rivals: Array = _rm.get("_rivals")
	for rival in rivals:
		var ghost := rival["car"] as Node3D
		if ghost != null and ghost.visible:
			dots.append({"pos": Vector2(ghost.global_position.x, ghost.global_position.z), "color": CYAN, "size": 3.5})
	if _pursuit != null and _pursuit.active and _pursuit.joined:
		var police_node := _pursuit.get_node_or_null("PolicePursuer") as Node3D
		if police_node != null:
			var blink := int(Time.get_ticks_msec() / 220) % 2 == 0
			dots.append({
				"pos": Vector2(police_node.global_position.x, police_node.global_position.z),
				"color": RED if blink else Color(0.25, 0.45, 1.0),
				"size": 4.5
			})
	var heading3 := -_player.global_basis.z
	_map.set_actors(
		Vector2(_player.global_position.x, _player.global_position.z),
		Vector2(heading3.x, heading3.z).normalized(),
		dots
	)


# ----------------------------------------------------------------- dial class

class Dial extends Control:
	const START: float = 2.35619449  # 135 degrees: lower-left
	const SWEEP: float = 4.71238898  # 270 degrees, clockwise over the top
	const MAX_KMH: float = 280.0

	var speed_kmh: float = 0.0
	var gear_text: String = "N"
	var rpm: float = 0.0
	var nitro: float = 1.0
	var boosting: bool = false
	var _shown_speed: float = 0.0

	func set_state(new_speed: float, new_gear: String, new_rpm: float, new_nitro: float, new_boost: bool) -> void:
		var new_nitro_clamped := clampf(new_nitro, 0.0, 1.0)
		var changed := (
			absf(new_speed - _shown_speed) > 0.3
			or new_gear != gear_text
			or absf(new_rpm - rpm) > 0.004
			or absf(new_nitro_clamped - nitro) > 0.004
			or new_boost != boosting
		)
		speed_kmh = new_speed
		gear_text = new_gear
		rpm = new_rpm
		nitro = new_nitro_clamped
		boosting = new_boost
		_shown_speed = lerpf(_shown_speed, speed_kmh, 0.35)
		# Only redraw when something visible changed (cheaper on integrated GPUs).
		if changed:
			queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.5 - 24.0
		var font := ThemeDB.fallback_font
		draw_circle(center, radius + 14.0, Color(0.015, 0.025, 0.055, 0.66))

		# Nitro ring (outer).
		var nitro_color := Color(1.0, 0.62, 0.2) if boosting else Color(0.35, 0.82, 1.0)
		draw_arc(center, radius + 12.0, START, START + SWEEP, 64, Color(1, 1, 1, 0.1), 5.0, true)
		if nitro > 0.01:
			draw_arc(center, radius + 12.0, START, START + SWEEP * nitro, maxi(8, int(64.0 * nitro)), nitro_color, 5.0, true)

		# Speed arc with a redline zone.
		draw_arc(center, radius, START, START + SWEEP, 96, Color(1, 1, 1, 0.1), 12.0, true)
		draw_arc(center, radius, START + SWEEP * 0.86, START + SWEEP, 24, Color(1.0, 0.25, 0.2, 0.32), 12.0, true)
		var ratio := clampf(_shown_speed / MAX_KMH, 0.0, 1.0)
		if ratio > 0.004:
			var fill := Color(0.35, 0.82, 1.0).lerp(Color(1.0, 0.77, 0.34), clampf(ratio * 1.6 - 0.2, 0.0, 1.0))
			if ratio > 0.86:
				fill = Color(1.0, 0.3, 0.26)
			draw_arc(center, radius, START, START + SWEEP * ratio, maxi(8, int(96.0 * ratio)), fill, 12.0, true)

		# Tick marks every 28 km/h.
		for tick in range(11):
			var angle := START + SWEEP * float(tick) / 10.0
			var direction := Vector2(cos(angle), sin(angle))
			draw_line(
				center + direction * (radius - 13.0),
				center + direction * (radius - (22.0 if tick % 5 == 0 else 18.0)),
				Color(1, 1, 1, 0.55 if tick % 5 == 0 else 0.3),
				2.0
			)

		# Rev arc (inner).
		var rev_radius := radius - 32.0
		draw_arc(center, rev_radius, START, START + SWEEP, 64, Color(1, 1, 1, 0.08), 5.0, true)
		var rev_color := Color(1.0, 0.7, 0.25).lerp(Color(1.0, 0.25, 0.2), clampf((rpm - 0.8) / 0.2, 0.0, 1.0))
		draw_arc(center, rev_radius, START, START + SWEEP * clampf(rpm, 0.0, 1.0), maxi(8, int(64.0 * rpm)), rev_color, 5.0, true)

		# Readouts.
		draw_string(font, center + Vector2(-70.0, 12.0), "%03d" % roundi(_shown_speed), HORIZONTAL_ALIGNMENT_CENTER, 140.0, 54, Color(0.95, 0.97, 1.0))
		draw_string(font, center + Vector2(-40.0, 34.0), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 14, Color(0.62, 0.7, 0.84))
		draw_string(font, center + Vector2(-30.0, radius * 0.78), gear_text, HORIZONTAL_ALIGNMENT_CENTER, 60.0, 34, Color(1.0, 0.77, 0.34))


# -------------------------------------------------------------- minimap class

class MiniMap extends Control:
	var _course: Array[Vector2] = []
	var _world_center: Vector2 = Vector2.ZERO
	var _scale: float = 1.0
	var _player_pos: Vector2 = Vector2.ZERO
	var _player_heading: Vector2 = Vector2(0.0, -1.0)
	var _dots: Array[Dictionary] = []

	func set_course(points: Array[Vector2]) -> void:
		_course = points
		if points.is_empty():
			return
		var low := points[0]
		var high := points[0]
		for point in points:
			low = Vector2(minf(low.x, point.x), minf(low.y, point.y))
			high = Vector2(maxf(high.x, point.x), maxf(high.y, point.y))
		_world_center = (low + high) * 0.5
		var extent := maxf(maxf(high.x - low.x, high.y - low.y), 1.0)
		_scale = (minf(size.x, size.y) - 44.0) / extent
		queue_redraw()

	func set_actors(player_pos: Vector2, heading: Vector2, dots: Array[Dictionary]) -> void:
		_player_pos = player_pos
		_player_heading = heading
		_dots = dots
		queue_redraw()

	func _to_map(world: Vector2) -> Vector2:
		return size * 0.5 + (world - _world_center) * _scale

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(center, radius, Color(0.015, 0.025, 0.055, 0.7))
		draw_arc(center, radius, 0.0, TAU, 48, Color(0.35, 0.82, 1.0, 0.45), 2.0, true)
		if _course.size() < 2:
			return
		var path := PackedVector2Array()
		for point in _course:
			path.append(_to_map(point))
		draw_polyline(path, Color(0.0, 0.0, 0.0, 0.55), 8.0, true)
		draw_polyline(path, Color(0.55, 0.78, 0.95, 0.9), 4.0, true)
		draw_circle(path[0], 4.0, Color(1, 1, 1, 0.95))
		draw_circle(path[path.size() - 1], 4.0, Color(1.0, 0.77, 0.34))
		for dot in _dots:
			draw_circle(_to_map(dot["pos"]), float(dot["size"]), dot["color"])
		var at := _to_map(_player_pos)
		var side := Vector2(-_player_heading.y, _player_heading.x)
		draw_colored_polygon(
			PackedVector2Array([
				at + _player_heading * 9.0,
				at - _player_heading * 5.0 + side * 5.5,
				at - _player_heading * 5.0 - side * 5.5
			]),
			Color(1.0, 1.0, 1.0)
		)
