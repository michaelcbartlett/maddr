# Scientist equipment pipeline

The illustrated game now has physical scrap drops and a purchase break after each
45-second wave. Launch `Open Illustrated Game.bat`. Nearby gold scrap flies to the
Scientist; wave clear collects the remainder. Combat freezes until **Next Wave**.
The depot sells two barrel levels, two capacitor levels, one impact rail and field
repairs. Parts and unspent scrap carry across waves; returning to a fresh clone
starts a fresh run. This standalone loop does not yet save its runs to disk.

## What is ready

The existing ink-shaded 3D blaster has independent barrel, capacitor and side-part
variants. These three prototype modules are connected to the illustrated hand,
purchase prices and real damage, firing rate and knockback. They use
`godot/noir/depot_catalog.json`; they are not substitutes for the named legacy items.

The older game's 118 item definitions and renderer do not constitute finished
equipment for the illustrated Scientist. `readiness.json` records all 118 as needing
a noir gameplay/art port, preserving each item's exact visual description. Routing
suggestions distinguish illustrated body layers, weapon geometry, mixed modules
and props/effects; review those suggestions before production. Weapon-only pieces
can use the shared weapon rig. Body pieces need the actual Scientist drawings and
pose-specific attachment/occlusion work. The rejected geometric body kit stays hidden.

## Repeatable first batch

Run `Build Equipment Pipeline.bat` to rebuild the inventory and nine static
integration pilots: Scrap Magnet, Electrode Helmet and Bionic Arm, each facing
southeast, east and northwest. This covers back, head and arm attachments before
commissioning the full item set. It only prepares files and prints a dry run.

Each pilot uses the **current installed Scientist body** for that facing, with
source and pose SHA-256 hashes. It holds the pose for five seconds at 24 fps and
12 sampling steps. The first output is a fitted design reference, from which an
illustrated equipment layer must subsequently be isolated and registered. It is
not ready to install as a replacement character. Do not animate all items at once.

```powershell
python tools/pixelstudio/noir_equipment_pipeline.py audit
python tools/pixelstudio/noir_equipment_pipeline.py prepare
python tools/pixelstudio/noir_equipment_pipeline.py queue --check
python tools/pixelstudio/noir_equipment_pipeline.py queue --shots 129-magnet-southeast --submit
```

`Queue Scientist Equipment.bat` also submits one pilot by default. The existing
queue client checks the server, retains source hashes, logs jobs, and avoids
duplicate submissions. It never clears other jobs. Rebuilding against a changed
Scientist requires new visual review; queueing refuses stale reference hashes.

## Review, normals and installation

1. Copy `review-template.json` to `review.json`. Inspect the exact output at game
   scale. For each accepted clip, record `status: approved`, the absolute video
   path, its SHA-256, explicit alternate source frame numbers for 12 fps delivery,
   and a visual review reason. Keep rejected clips pending or rejected.
2. Plan exact-frame normals with the command below. Add `--check` to validate the
   server, `--submit` to generate, then `--collect` to collect completed maps.
   This reuses the established hash-bound H3/MoGe frame-selection pipeline.
3. Isolate the approved equipment with clean alpha and aligned normals. Preserve
   hidden coat/skin surfaces. Author front/back occlusion masks and socket offsets
   for the current Scientist pose; never use background removal as reconstruction
   of fingers or anatomy. Keep goggles/lens masks separate.
4. After the pilot review, prepare all eight views explicitly with `--views`, then
   produce equipment layers for the installed walk, run, palm push, dash and turn
   poses. Drive motion from the corresponding approved Scientist clips. These
   motion jobs and their layer importer remain follow-on art work, not generated
   by the static pilot command.
5. Port each module's actual gameplay effect, install its layers/geometry and
   test grip, muzzle height, lighting, stacking and occlusion in game before adding
   that module to the depot catalog. `readiness.json` is an inventory, not an
   approval record; store completed art reviews separately.

```powershell
python tools/pixelstudio/noir_equipment_pipeline.py moge --review export/comfyui/noir-pipeline/equipment/review.json
```

Nothing from this pack is automatically installed or marked visually approved.
Generated pilots have not been submitted as part of this setup.
