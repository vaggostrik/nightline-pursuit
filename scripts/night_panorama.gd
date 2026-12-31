extends RefCounted

## Procedural sky panoramas for the three stages, used as both the backdrop and
## the image-based ambient light. Built once per stage at runtime (small,
## 256x128 equirectangular) so no HDRI file is shipped.

const WIDTH := 256
const HEIGHT := 128
const SEED := 2026

static var _cache := {}


static func texture(theme_id: int) -> ImageTexture:
	if not _cache.has(theme_id):
		_cache[theme_id] = ImageTexture.create_from_image(_build(_palette(theme_id)))
	return _cache[theme_id]


static func _palette(theme_id: int) -> Dictionary:
	match theme_id:
		1:
			# Sunset: warm horizon fading into a violet zenith.
			return {
				"zenith": Color(0.18, 0.1, 0.36),
				"horizon": Color(1.0, 0.5, 0.28),
				"glow": Color(1.0, 0.6, 0.35),
				"glow_strength": 0.45,
				"ground": Color(0.12, 0.16, 0.12),
				"lights": 0,
				"stars": 0,
			}
		3:
			# Mountain Rally: bright daytime sky with a pale haze at the horizon.
			return {
				"zenith": Color(0.25, 0.42, 0.58),
				"horizon": Color(0.67, 0.76, 0.78),
				"glow": Color(0.9, 0.92, 0.9),
				"glow_strength": 0.15,
				"ground": Color(0.2, 0.23, 0.18),
				"lights": 0,
				"stars": 0,
			}
		_:
			# Midnight Neon: dark blue zenith, lit city haze at the horizon.
			return {
				"zenith": Color(0.07, 0.1, 0.18),
				"horizon": Color(0.26, 0.3, 0.38),
				"glow": Color(0.55, 0.42, 0.28),
				"glow_strength": 0.6,
				"ground": Color(0.03, 0.035, 0.045),
				"lights": 130,
				"stars": 90,
			}


static func _build(palette: Dictionary) -> Image:
	var img := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
	var zenith: Color = palette["zenith"]
	var horizon: Color = palette["horizon"]
	var glow: Color = palette["glow"]
	var glow_strength: float = palette["glow_strength"]
	var ground: Color = palette["ground"]
	# Equirectangular rows: row 0 is the zenith, the middle row is the horizon.
	for y in HEIGHT:
		var elevation := (0.5 - float(y) / (HEIGHT - 1)) * PI
		var colour: Color
		if elevation >= 0.0:
			var t := clampf(elevation / (PI * 0.5), 0.0, 1.0)
			colour = horizon.lerp(zenith, pow(t, 0.6))
			# Glow that hugs the horizon.
			var band := pow(clampf(1.0 - elevation / 0.35, 0.0, 1.0), 2.0)
			colour = colour.lerp(glow, band * glow_strength)
		else:
			colour = ground
		for x in WIDTH:
			img.set_pixel(x, y, colour)

	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	# Distant lit windows near the horizon band.
	var lights: int = palette["lights"]
	for i in lights:
		var x := rng.randi_range(0, WIDTH - 1)
		var y := rng.randi_range(HEIGHT / 2 - 6, HEIGHT / 2 + 2)
		img.set_pixel(x, y, glow * rng.randf_range(0.5, 1.0))
	# A sparse star field in the upper hemisphere.
	var stars: int = palette["stars"]
	for i in stars:
		var x := rng.randi_range(0, WIDTH - 1)
		var y := rng.randi_range(0, HEIGHT / 3)
		img.set_pixel(x, y, Color(0.6, 0.65, 0.8) * rng.randf_range(0.4, 0.9))
	return img
