# CarGame (working title)

A Roblox driving game in flat low-poly color (the look of NOCTURNE's guns and Oasis map). You drive; the faster you go, the more cash each second pays. The plan: a mod shop selling paint, rims, underglow, body kits, suspension (ride height, camber) and a drift kit, then more cars. Everything is built in code and synced to Studio with Rojo; meshes are made in Blender.

- Place: "vehicle experience", placeId 106396451120192 (universe 10782262007). Owner: hqydeu, userId 1548584680. Rojo serves on port **34880** (NOCTURNE is 34872).
- Repo: github.com/2hqydeu/cargame (branch main). Commit and push after each piece of work.
- Uploaded: starter car 132611236173633, track 84095112937932 (both Models, turned 180° on upload: `MeshRotation` { 0, 180, 0 }), cash icon 81846925515362, tire skid 120591681453054, engine loop 77215244922157 (the user's recording).
- This file is the current truth. Keep it short and correct: when something here changes, update it in the same change.

## Where things are

| Path | What |
|---|---|
| `src/shared/CarConfig.lua` | Every car's numbers (engine, gearbox, springs, tires, steering, brakes, aero), the mods and their limits, the drift kit, and `Tuned(carId, mods)`. Start here |
| `src/shared/CarBuilder.lua` | Builds a car model: collision chassis, seat, body meshes, four wheel hubs on Motor6Ds |
| `src/shared/CarModels/StarterCar.lua` | The starter car's mesh manifest (from `CarArt/build_starter_car.py`) |
| `src/shared/Controls.lua` | Every bindable action, its default key and label (W/S/A/D, Space, T, E, Q, F) |
| `src/shared/Economy.lua` | Cash a second by speed |
| `src/shared/UIAssets.lua` | Uploaded UI image ids (nil falls back to code-drawn) |
| `src/client/CarController.client.lua` | Your car: input from your keys, `CarPhysics` each `PreSimulation` (driving or parked), getting in and out, flip and fall recovery |
| `src/client/Modules/CarPhysics.lua` | The raycast car: springs, tires, gearbox, engine |
| `src/client/CarVisuals.client.lua` | Every car's wheels (suspension, steer, spin, camber), brake lights and sounds |
| `src/client/Modules/ChaseCam.lua` | The chase camera |
| `src/client/Modules/Settings.lua` | The player's settings (units, key bindings), loaded from and saved to their save |
| `src/client/Hud.client.lua` | The HUD: `Speedometer`, `Keybinds`, `CashDisplay`, `SideButtons`, `SpawnMenu`, `SettingsMenu` in `Modules/` (helpers in `UI.lua`) |
| `src/server/CarService.server.lua` | Spawning, getting in and out, parking, network ownership, cash payouts, collision groups, the Studio drift switch |
| `src/server/SettingsService.server.lua` | Stores each player's settings in their save |
| `src/server/Progress.lua` | The save: cash, cars, each car's mods, settings, stats |
| `SoundArt/build_car_sounds.py` | Synthesized sounds (the tire skid) |
| `src/server/Track/` | The test track: `init.lua` loads the art and builds collision; `Layout.lua` is generated |
| `CarArt/build_starter_car.py` | The starter car in Blender |
| `TrackArt/track_build.py` | The track in Blender: writes `Track/Layout.lua` and `out/TrackPack.fbx` |
| `UIArt/` | HTML/SVG art rendered to PNG by `render.sh` (`cash.html`) |

Rojo maps `src/client` to StarterPlayerScripts, `src/server` to ServerScriptService and `src/shared` to ReplicatedStorage.Shared.

## How it works

- **Driving:** the driver's screen owns the car's physics. `CarPhysics` casts four rays from the spring tops (`Suspension.MountY` in car space), pushes the one chassis part up with springs and dampers, and pushes it along and across the road from each tire. Sideways grip rises with slip angle to the front's `PeakSlip` or the rear's `RearPeakSlip`, then falls to `Slide` of itself. The throttle and brakes come first and eat into the sideways grip by `Combined` (0.3 on the stock car, 1 = a full friction circle with the drift kit, so power swings the tail). Handbrake: rear grip times `Brakes.Handbrake`, rear wheels locked. Anti-roll bars and downforce keep it planted. Pushes are accelerations times mass, so mass never matters.
- **Feel** (2026-12-07, after the user's first drive: "so god awfully slippery... almost like I'm on drift mode already", and 100 km/h "in 2 seconds"): the stock car is grippy and stable. The rear grips harder than the front (108 vs 96) and is stiffer (5° peak vs 7°), so a car pushed too hard runs wide instead of spinning. Steering lock falls fast with speed (34° standing, half gone by 45 km/h, 4° flat out) because a keyboard steers all or nothing; turn-in slows with speed too. `Stability` takes away any turning that would grow a slide past 14°, so it can't spin. Keep it planted: the user wants drifting only from the drift kit. Speed: the user found 0-60 in 7.5 s "freakishly long" to get going (and 100 km/h in 2 s unreal before that), so it's now about 5.5 s and 115 mph, with strong low-end torque and a short first gear (`Power` 1.9, `Drag` 0.00017); the clutch only slips to 1500 rpm at a standing start, so the revs climb with the car.
- **Drift kit** is an arcade drift, the third try (2026-12-08). A slippery rear was "dog shit"; counter-steer helpers on the tire model were "too stiff at times, then way too sharp, not flowy". Now a drift is a state (`CarPhysics:_driftState`): it starts from the handbrake at speed (with a kick of turn toward your steering), from full throttle and full lock held a moment, or once the car slides past 12°, and ends under 6°. In a drift the tires stop pushing sideways (blended out fast, back in slowly) and the drift block steers the car directly: where it's going swings toward its nose (faster when you lift, so lifting straightens you), its turning holds the angle (a little more on the throttle) plus your steering, never past 48°, all eased in so nothing snaps; the slide scrubs speed and the throttle pushes it back. The front wheels are drawn counter-steering. Every number is in `CarConfig.DriftKit.Drift`. Rear tires smoke while sliding (`CarVisuals`). The user also floated a ready-made chassis (A-Chassis, NGChassis); we kept our own, as it carries the HUD, mods, gearbox and ownership.
- **Units:** 1 stud = 0.28 m, so 1 stud/s = 1.008 km/h (0.626 mph). Speeds show in MPH by default; KM/H is a setting. Car space: origin on the ground midway between the axles, -Z forward, +X right.
- **Gearbox:** 5 speeds, `Auto` by default. T switches auto/manual; E/Q shift in manual (R, N, 1-5; no reverse while rolling forward, no downshift that over-revs). In auto, S brakes, then reverses once stopped. The gear box beside the speedometer pulses red when it's time to shift up in manual.
- **Wheels** are only drawn: each hub is a Motor6D at its spring's top, and `CarVisuals` sets its `Transform` every frame. Other players' cars cast their own rays and read the `Steer`, `Brake`, `Rpm` and `Throttle` attributes their drivers share (`CarState` remote, 10 a second at most). Brake lights and the engine only run while the car's `Driven` attribute is true.
- **On foot and in cars:** players appear on foot on the paddock (a concrete pad beside the start straight, `Layout.Lobby`), and the CARS menu opens by itself. SPAWN builds the car 15 studs in front of you (or beside or behind you, on clear flat ground, else a free grid slot), or in place of the car you're driving, and seats you. The EnterExit key (F) gets you out by the driver's door (else the other door, front, back, or the roof) and back in within 16 studs. Seated, the character is hidden, massless and in collision group `Drivers` (hidden only once seated, or it would fall through the world); leaving the seat any other way re-seats you. A parked car: your screen keeps it on its springs with the brakes on until it stops, then the server anchors it until you get back in. Space is the handbrake and is sunk before Roblox's jump while driving (jumping is off in the car, on on foot).
- **Sounds** (`CarConfig.Sounds`): the engine is one steady recording (the user's idle loop) pitched from `IdleSpeed` at idle to `RedlineSpeed` at the redline by the smoothed revs, its loudness mostly following the revs too (the user heard the first version jump straight to the middle when pulling away); getting in winds it up from a low growl over about a second. The tire skid is synthesized and follows sideways sliding, wheelspin and a locked handbrake. Keep them quiet.
- **Settings** (SETTINGS button): speed units and every key binding, saved in `Progress` (`Settings`). A key another action had moves to the old key. Everything that shows or uses a key reads `Settings.Key(action)`.
- **Collision groups:** `Cars` (chassis and cabin boxes), `Drivers` (collide with nothing), `WheelRay` (the suspension's rays: see only the world, not cars).
- **Recovery:** on its side or roof and nearly still for 1.6 s, the car is set back on its wheels; 120 studs below its spawn, it goes back there. No key for it.
- **Camera:** behind the car, swinging after it a moment late and leaning toward where it's going. Right-drag looks round (drag down to look down, like Roblox's own camera: the first version was inverted), from about 40° below the car (the camera stops at the ground and aims at the car's belly: the user wanted to see the underside) to 80° above; it holds 0.9 s after you stop, then eases back (the user likes the snap-back, just not instant, and asked for it a little quicker than 1.4 s).
- **Cash:** the server pays every second from the car's flat speed (`Economy.PerSecond`: nothing under 25 km/h, 10 at 100, about 30 at 180, capped at 320). `Cash` and `EarnRate` are Player attributes; the HUD counts up and shows `+$N /s` while earning.
- **Save:** DataStore `CarGame_Progress_v1`, key `u<userId>`. A save that failed to load is never written over. Unpublished places can't save, and that's fine.
- **Mods** (`CarConfig.Mods`, ready for a shop): Paint, RimColor, Underglow, BodyKit, Rims, RideHeight, Camber, WheelSize, DriftKit. Saved per car in `Progress`, put on the car model as `Mod_<Name>` attributes, and every screen tunes the car with `CarConfig.Tuned`. Ride height moves the spring tops, wheel size scales the wheels and their rays, camber tilts the drawn wheels. Changing a `Mod_` attribute mid-drive retunes the physics; changing the look needs a fresh car (spawn it again). In Studio only, a DRIFT button (left, under SETTINGS) flips the drift kit on your car (`StudioDrift` remote).
- **HUD:** dark glass panels with a hairline white edge, Builder Sans, white text, red only for the needle, hub, rev ring past the redline and shift cue. Bottom right: the speedometer (after the user's reference: a red needle, the speed in big digits; MPH ticks every 5 and 10 with numbers every 20 to 160, KM/H every 10 and 20 to 260) with a rev ring inside, and the gear box beside it. Bottom left: small keybinds while driving; the shift rows only show in manual. Top middle: cash with the bill-stack icon (the player list covers the top right). Left middle: CARS and SETTINGS.
- **Track:** a figure-8 about 3,100 studs round, 34 wide, with an overpass (deck 14 up, 50 span), curbs on corners tighter than 170, tire walls on the three tightest, a white fence and a lake past it. Art never collides: invisible boxes do (`Road`, `Ground`, `Wall`, `Prop`). Without the art pack the boxes are shown in plain colors. The grid is 8 slots behind the start line on the west straight.

## Working on it

- Start the sync from this folder with `rojo serve` (in the background). The user clicks Connect in the Rojo plugin, on port 34880 (the plugin remembers the last port typed: check Studio's log, `%LOCALAPPDATA%/Roblox/logs`, for the URL it really tried). Reopening the place disconnects it; if Studio's scripts don't change after an edit, that's why.
- While the plugin is disconnected, `tools/studio_patch.py` patches Studio from the git diff (see its header). Python isn't on PATH: use Blender's, `"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe"`.
- **Rojo can silently miss edits.** After a sync, compare each script's size in Studio with disk.
- The Studio assistant can't read or write `Lighting.Technology` (it's `Future`, set by the project file).
- Don't run routine Studio playtests: the user tests the feel. Ask first, and only for big changes. Studio only renders while its window is in front.
- Client scripts load at Play: stop and restart Play to test changes.

**Assets**
- Upload through the Studio MCP's `open_cloud_invoke` (`/assets/v1/assets`), `assetType` Image, Audio or Model, creator userId 1548584680. The file's folder must be approved in Studio's Assistant Settings → MCP Permissions. Never put an API key in this folder or print it.
- Meshes: upload the FBX as a Model; the game loads it with `InsertService:LoadAsset`, which only works in a published place owned by the same user. Uploads come in turned 180° about Y (`MeshRotation` { 0, 180, 0 }); check a new pack by loading it in Edit and comparing two parts' positions with the manifest. To see a car or the track without playing, build them in Edit with `execute_luau` (load the pack into a temporary `ReplicatedStorage.CarMeshes`, `require` Track and CarBuilder), take a screen capture, then delete what you made.
- Blender: build in the user's live Blender through the MCP (`exec(open(path).read(), {"__file__": path})`, then `build()` and `export()`), each in its own scene. Headless also works: `blender -b --factory-startup --python <script>`. 1 Blender unit = 1 stud; Roblox (x, y, z) is Blender (x, z, -y). Export with `global_scale=0.01`.
- Roblox draws only a face's front: build faces wound outward. Keep any one mesh under about 1,700 studs wide (Roblox shrinks bigger packs) and 18,000 triangles.
