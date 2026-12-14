# Nightline Pursuit

Arcade night racer built with **Godot 4** on the **GL Compatibility** renderer,
tuned for a locked 60 FPS at 1280×720 on integrated GPUs (Intel HD Graphics 630
class hardware).

## Features

- **1 km night time trial (1/3/5 laps)** against two timed rivals with live
  split/rank updates.
- **Three stages**: Sunset Coast, Midnight Neon (default, NFS Underground-style
  wet streets, neon ribbons and underglow) and Mountain Rally.
- **Nine imported cars** with a per-model scale/orientation spec, procedural
  paint tinting that respects two-tone liveries, and the stock wheels of each
  GLB.
- **The Midnight League** career layer: respect points, wins and driver ranks
  (Rookie → Street Racer → Apex Chaser → Night King), car unlocks, pre-race
  mission briefings and post-race reward breakdowns. Progress is stored in
  `user://savegame.cfg`, separately from best times (`user://records.cfg`).
- **Police pursuit (Heat system)**: a cruiser joins the race and chases you.
  Heat climbs every 18 s (★ → ★★★★★) and the cruiser gets faster with it; it
  rubber-bands on your speed, so crashes, wall scrapes and slow corners let it
  close in. Stay on its bumper-range for 1.6 s and the run ends with **BUSTED**.
  Finish with the police behind you for an **ESCAPE bonus** (more RP the higher
  the heat you survived). Siren audio, red/blue screen-edge flashes and a gap
  meter warn you as it closes. Toggle it with **POLICE: ON/OFF** on the stage
  screen; the plain time trial is still there with it off.
- **Drift scoring** with a combo multiplier, plus the optional imported Drift
  Arena practice mode.
- **Procedural audio**: engine, tire, countdown and turbo sounds are
  synthesized at runtime; the soundtrack streams `music/menu.ogg` and
  `music/race.ogg` with a volume slider in SETTINGS.
- **Closed circuit**: the 1 km course is now a proper closed loop that rejoins
  the start straight heading the same way, so laps chain seamlessly (the old
  layout forked into two roads right after the start and sent you back head-on).
  The start line is also the finish line (`START / FINISH` gate).
- **Racing rivals**: the two rivals drive their own pace per stage and adapt to
  you (they push when you pull away and ease off when far ahead), over any
  number of laps. Positions are decided by whole-race distance and finish order.
- **Race HUD**: round speedometer with rev arc, gear and nitro ring, live
  standings with gaps, lap/time panel and a course minimap that also tracks
  the rivals and the police cruiser. Drift Arena swaps the standings and map
  for a drift score panel.
- **Speed feel**: radial speed streaks that grow with speed and nitro (gated by
  the GRAPHICS switch) and a warm golden-hour haze on Sunset Coast.
- **Menu-only cinematic pass**: a baked-once reflection probe so the car paint
  catches the neon, film grain + vignette shader and teal depth fog — all gated
  behind the in-game GRAPHICS switch and disabled during gameplay.

## Controls

`WASD` / arrows drive · `SPACE` drift · `SHIFT` nitro · `L` headlights ·
`C` camera (chase / close / hood) · `R` recover · `ESC` pause

Menu: `↑`/`↓` + `ENTER`, or mouse.

## Running

Open `project.godot` in **Godot 4.x** and press **F5**. The project targets the
GL Compatibility renderer with a 60 FPS cap and a 1280×720 window; no additional
dependencies are required.

## Performance notes

Designed for integrated GPUs: no SSAO, SSR, volumetric fog or dynamic shadows;
low-poly meshes merged by material to cut draw calls; MultiMesh scenery;
small runtime-generated textures; restrained glow on the neon stage only.
SETTINGS → QUALITY/PERFORMANCE toggles glow, rain and the grain/vignette pass.
