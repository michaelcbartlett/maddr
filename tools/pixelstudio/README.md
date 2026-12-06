# PixelStudio Godot character bridge

## Unified negative-space rebuild

### Perspective street prototype

**Art-direction correction:** the geometry-arm experiment below was rejected.
Keep the perspective movement/collision work, but replace visible limbs with illustrated
H3 output from stick-figure motion videos and exact reviewed MoGe normals. The approved
scene remains the static lighting lab. `Open Blaster Ink Study.bat` separately compares
the illustrated reference against the 3D blaster's dedicated cel/ink material; it does
not display procedural character hands or imply that grip art has been integrated.

`build_noir_guided_arms.py` prepares the near-hand holding/micro-motion study and the
far-hand palm push, with colored shoulder/elbow/wrist videos and the established green
grip proxy. Review the holding study before extracting grip coordinates and commissioning
recoil from its accepted ready pose. Never substitute runtime cylinders for visible limbs.
The full-body palm test (951) was rejected for a green mechanical forearm and sparks;
its review is recorded in `guided-arms/review.json` and it must not enter MoGe/import.
`build_noir_isolated_arms.py` corrects that experiment with actual isolated sleeve/hand
references and arm-only joint videos. It reuses `arm_pose(elbow)` from the established
guide tooling at reduced range, and preserves the four user-supplied legacy videos
with hashes for elbow/shoulder/behind-head reference. New arm tests default to **12
steps**, separate from 24 source fps and 12 delivery fps. Previously submitted batches
are not silently rewritten or restarted when the default changes.
`build_noir_walks.py` now supplies a motion video for every locomotion shot. Existing
prompt-only pilot outputs are separate experiments, not approval of the new guided pack.
The generated `locomotion/coverage.json` and `coverage.csv` enumerate 32 initial cases
(8 waist facings x 4 relative movement gaits) using 20 original clips and mirrored reuse.
Diagonal travel is explicitly not yet covered. Equipment combinations do not multiply
that locomotion matrix: grip, recoil, weapon parts and body additions are separate layers.

**Open Noir Street Playtest.bat** launches `godot/noir_street_playtest.tscn`.
It uses a perspective Camera3D and upright sprite planes. Movement, projectiles and
dash collisions are in world XZ; distant figures become smaller through projection.
Left stick moves, right stick independently faces/aims, RT fires, B dashes, LT pushes.
Keyboard: WASD/mouse, left click fire, Shift dash, right click push. Keys 1–4 change
lighting. F1–F3 swap prototype barrel/capacitor/side parts; F4 toggles a body kit.

Five authored standing views plus three mirrors supply eight facings, with normal X
inverted on mirrored maps. `build_noir_directions.py` aligns their foot origins and
builds exact MoGe maps; `noir_normal_filter.py` smooths within connected ink regions,
renormalizes vectors and preserves the raw cache. Goggles use pose-specific masks;
rear views have no lens pixels. Forearm cutouts, 3D hands and component meshes are
prototype art needing refinement, not the completed upgrade catalogue.

The scene is playable with **standing poses**. It does not pretend that the generated
locomotion has been reviewed or installed. `build_noir_walks.py` prepares 20 walk,
backpedal and strafe clips across five original views; mirrored views reuse these.
Wrist aiming, recoil and the independent off-arm push are procedural. After review,
clips need exact-frame MoGe, the same smoothing derivative, per-frame masks/sockets
and import before replacing standing poses. The original lighting lab remains separate.

Validation: `godot/game/tests/noir_street_test.gd` checks eight-way quantization,
normal availability, perspective scaling, independent movement/facing, the firing
plane, dash distance/cooldown, and directional force push. `noir_material_test.gd`
checks front/side/rear lens response. `test_noir_normals.py` checks noise reduction,
ink-edge preservation and unit-length normals.
The primary hand is parented to the gun's explicit `GRIP_POINT`: palm, fingers and
thumb surround the handle. Forearms connect from authored pose-specific cuff anchors
in `directions.json` to that grip. Mirrored views swap anatomical arm anchors. The
test checks grip continuity and muzzle height in all eight facings; changing gun
parts preserves the hand node and its attachment.

### Static interactive lighting study

Open **Open Noir Lighting Lab.bat** at the repo root. This launches the independent
`godot/noir_light_lab.tscn` scene at the project's 1920x1080 window size. It uses one
still scientist, newly generated grayscale street scenery, and exact-source MoGe
normals for both. The gameplay scene and animation queue are separate.

Keys **1/2/3/4** select streetlight/red/green/white. **Space** pauses/resumes orbit;
**M** switches between orbit and mouse-controlled lighting; **Esc** closes the lab.
The panel also has an ink-shadow toggle and light-strength slider. The scientist's
body uses diffuse normal lighting; opaque goggles have their own authored mask and
curved lens normals for highlights. Those lens maps are valid only for this static pose.
Lens highlights use a projected head-facing gate: rear lights are blocked at the
lenses, grazing lights are reduced, and body lighting remains independent. A mirrored
or differently oriented head must supply the corresponding `lens_facing` vector.

The user-approved visual target is this static scene's character size and 1920x1080
presentation, with hard near-black shadows. The next proposed layout is a street with
lateral and depth movement (toward camera and back toward buildings), using front and
rear character views. That lane movement is not implemented by the lighting study.

Rebuild with `python tools/pixelstudio/build_noir_light_lab.py --scenery PATH --normals doctor scenery`.
It appends MoGe work and records prompt IDs before submission; reruns collect existing
work rather than guessing normals. Generated assets and normal provenance are in
`godot/art/noir-light-lab`. Capture a preset with:
`Godot --path godot res://noir_light_lab.tscn -- --light green --angle -0.9 --capture ABSOLUTE_PATH.png`.

The canonical scene style is `export/comfyui/noir-pipeline/references/style-master.png`.
The separate scientist identity reference defines his compact proportions. Body albedo
is strictly grayscale: pale-gray skin, brighter hair/coat, black goggles and shirt.
Keep arms and equipment modular. No baked muzzle flashes, lens highlights or rim light.

`python tools/pixelstudio/noir_pipeline.py inventory` writes the rebuild inventory
without touching legacy packs or review state. `prepare scientist --reference PATH`
creates three H3 pilot clips, framed at 768 square, 24 source fps, 16 inference steps
when queued. `queue scientist --check` checks the local server; `--submit` uses the
existing deduplicating queue ledger. The default is a dry run. Reference hashes prevent
silently replacing a prepared pack with a new design.

Review the pilot before enabling more characters. Select delivery frames at 12 fps
before calling `queue_h3_moge.py` (24 fps sources can use `--stride 2`). Use its
source-hash-bound framing review for any edits. Normals must correspond to the exact
chosen frames, not an older animation. Final output is a 256-square canvas with one
fixed whole-clip scale and foot origin; effects remain render-frame animated.

The pipeline now wraps that handoff: `moge scientist --review review.json --submit`
queues only approved, SHA-bound selections; `--collect` retrieves finished normals.
The review schema has a `clips` list with `id`, `status: "approved"`, `source`,
`source_sha256`, `selected_frames` and `reason`. Selected frames must be consecutive
alternate source frames for 12 fps playback. Then `export scientist --review review.json`
stages 256px albedo/normal atlases in `.local/noir-staged/scientist`. Missing or mismatched
normals block export. It does not install unreviewed anatomy or guess equipment anchors.

The live `fx/noir_grade.gdshader` is a transition grade, not a replacement for authored
silhouettes. `--original-art` disables it for comparison. It affects world/effects below
the HUD, preserves strong signal colors, and leaves menus/HUD on their own canvas.
The separate `character/noir_material.gdshader` implements diffuse body lighting and
strong lens highlights. It requires a registered **lens mask per animation frame**;
black clothing must never be used as a lens detector. This material is staged until
the matching albedo, MoGe normal, mask atlas and equipment anchors are ready.

The inventory covers characters, street surfaces/buildings/props, bank rooms and
the gothic lab. It is not a claim that these replacements have been generated or
installed. Review and import complete sets without deleting the original source art.

## Quadruped H3 references

The police attack-dog batch and reusable organic/mechanical motion guides are in
[attack-dog](../../export/comfyui/attack-dog/README.md) and
[quadruped-guides](../../export/comfyui/quadruped-guides/README.md).
Root launchers: **Queue Attack Dog.bat**, **Build Attack Dog MoGe.bat**, and
**Build Quadruped Guides.bat** (prepares guides only). Four independent canine
leg chains, paw contacts, jaw, neck and tail replace the humanoid mannequin.
Robot guides await a separate robot-dog character reference.

## Native 128px sprite replacements

The new base cop comes from `export/pixelstudio/base-cop/BASE_COP_frames.zip`.
Reinstall with `python tools/pixelstudio/import_base_cop.py` (or pass the ZIP path).
Its twenty 128x96 frames play at 24 fps: 1–3 start running, 4–17 loop,
18–20 stop running, installed as `run_start`, `run`, and `run_stop`.
The first standing frame supplies idle until a dedicated idle arrives.
The separate walking export is preserved in `export/pixelstudio/base-cop-walking/`.
Install it with `python tools/pixelstudio/import_base_cop.py PATH_TO_BASE_COP_WALKING_frames.zip`:
frames 1–3 are `walk_start`, 4–31 are the 28-frame `walk` loop, and 32–34 are `walk_stop`.
The full 33-frame strike is in `export/pixelstudio/base-cop-strike/`; install with
`python tools/pixelstudio/import_base_cop.py PATH_TO_BASE_COP_STRIKE_frames.zip`.
It replaces `attack`, plays once at 24 fps, and contacts on frames 13 and 25 (zero-based
`hit_frames: [12, 24]` in the clip metadata). Enemy attack timing and drawing share that
1.375 second clock, including recovery. Base attack damage is divided between the two
contacts, each checked for range. The supplied artwork, including its edge clipping, is retained.
Normal movement uses walking; rendering can select the retained running sequence with
`enemy.gfx.move_gait = "run"`. Both sequences remain at 24 fps regardless of movement speed.
The atlas keeps the native pixels and each clip's foot origin, allowing 128px replacements
alongside the older 66px placeholder clips. No half scaling is applied. Gameplay movement
and hitboxes are unchanged. This ZIP has no authored maps or sockets: it uses neutral normals
and approximate effect anchors until those are supplied. Reactions remain placeholders.

Double-click [Open PixelStudio.bat](../../Open%20PixelStudio.bat) in the repository root.
The helper serves the existing PixelStudio editor on loopback and opens the basic cop walk.
See [the editor workflow](EDITOR-README.md) for posing, supported clips, maps and limitations.

For the scientist, use [Open Doctor Melee.bat](../../Open%20Doctor%20Melee.bat). The same Video to Frames
editor opens an editable doctor with separate upper arms, forearms, hands and weapons. Its character
picker offers primary sword, primary knife, dual swords and dual knives. The body remains paintable;
each weapon is parented to the corresponding hand, and its rotation pivot is the fist grip.
Projects and instructions are in `export/pixelstudio/doctor-melee/`. The doctor helper uses port 8767,
so an existing cop editing session on 8766 can stay open.

**Every character in `godot/enemies/enemy_painter.gd`** opens from the *Open Godot character*
picker: all 25 kinds (police, civilians, heroes, dogs, drones, vehicles) and every state they
bake (walk, idle, attack, panic, hurt, stunned, frozen, death, plus hero moves). The list is read
from the painter itself, so new kinds/states appear automatically. Open one directly with
`http://127.0.0.1:8766/?godot=hero_vex&animation=attack`.

Humanoid clips open as linked puppets: up to 20 full-canvas layers (cape, back hair, arms,
legs, torso, head, hair, face, hat, held prop) with joint pivots and parent links, retaining
occluded artwork. Each puppet is checked against the original painter; if the parts can't
reproduce the game pixel-for-pixel (dogs, drones, machines, death tumbles, frozen poses,
the riot cop's translucent shield, Surge's blink streak) the clip opens instead as one flat,
fully paintable layer. The normal game scripts remain untouched.

### Putting an edit into the game

Save the project in PixelStudio, then:

```powershell
python tools/pixelstudio/match_cop_normals.py PATH_TO_SAVED.pixelstudio
```

It works for any character (the name is historical); the character and animation are read from
the project (override with `--character` / `--animation`). It writes
`godot/art/enemies/<kind>/<kind>_<state>.png`, `_n.png` (normal map) and `.json` (anchors, fps),
and lists the clip in `godot/art/enemies/edited.json`, which `enemies/edited_art.gd` reads when
baking sprite sheets. Reopening that character in the picker then loads your edited project.
Moved parts carry their original relief; repainted pixels keep the relief at that spot; newly
painted pixels borrow the nearest original relief in the same layer. Keep frame count, canvas
size and hold=1 per frame, and paint on the character layers (not base/overlay).
To revert a clip, delete its files and its entry in `edited.json`.

`bridge.py` copies the required drawing dependencies into a temporary Godot project.
`instrument()` adds named capture boundaries to that copy. `capture_canvas.gd` records
per-part pixels while preserving the combined original canvas, assigning outer outline
pixels to their originating part. `export_character.gd` writes PixelStudio v2 projects.
The editor imports them through its normal project loader. The small editor extension
adds the dialog and keeps weapon anchors attached to transformed baton layers.

```powershell
python tools/pixelstudio/bridge.py --open
python tools/pixelstudio/bridge.py --export walk
python -m unittest discover -s tools/pixelstudio -p test_bridge.py -v
```

`--godot PATH`, `--editor FOLDER`, `--project FOLDER`, and `--port PORT` override defaults.
Exports are written under `export/pixelstudio/`. The HTTP service binds only to loopback,
checks request host/origin and uses a session token for export requests. It serves only
the editor and its extension; project files are not exposed as a general file server.

`prepare_editor.py` stages the small changes to the sibling editor: source metadata
round-tripping, validated attachment angles on layer poses, and the extension script.
The installer checks hashes of the source files and keeps backups before copying.
Additional character systems require an adapter; arbitrary GDScript is not interpreted
by the browser. Saving back into gameplay is outside this import workflow.

## Match physical normals to an edited cop

`match_cop_normals.py` uses NumPy and Pillow. It re-exports the original per-part physical
height fields, verifies that the source drawings still match, applies the saved PixelStudio
poses with the editor's nearest-neighbor rasterization, and derives OpenGL normals with the
game's clamped Sobel filter. It writes a new layered project with per-frame normal overrides,
leaves the supplied file untouched, and writes the selected game clip to `godot/art/enemies/cop/`.

```powershell
python tools/pixelstudio/match_cop_normals.py PATH_TO_PROJECT --animation walk
```

Every character clip is supported. Heights are never guessed from color: new pixels take the
nearest original relief in their layer (see above). The delivered normal maps are matched to
the saved poses. After further puppet transforms, rerun the command to match them again.
The original artist file is preserved alongside the corrected project. The bridge follows
the game's `source_project` metadata to reopen the current edited layered source instead of
returning to the original procedural pose. Regenerating relief still uses the procedural source.

## Scientist body skin

`python tools/pixelstudio/import_scientist.py` turns `export/pixelstudio/scientist/scientist.pixelstudio` into
`godot/character/art/scientist/` (body sheet, height map, anchors). The game swaps the villain's body pixels for
these while the gun arms, effects and x-ray still come from the renderer. After re-running, import the PNGs
(`Godot --headless --path godot --import`). Set `body_skin = ""` in `art_renderer.gd` to return to the procedural villain.

## Reuse approved motion across characters

Once one character's clip for a state is approved, the other characters' clips for
that state copy its motion, so the roster moves the same way and only the
character differs.

```
python tools/pixelstudio/approved_motion.py approve 741-illustrated-medic-death-melt
python tools/pixelstudio/approved_motion.py apply export/comfyui/illustrated-officers          # dry run
python tools/pixelstudio/approved_motion.py apply export/comfyui/illustrated-officers --write
python tools/pixelstudio/queue_h3_animations.py --pack export/comfyui/illustrated-officers --shots 720,765 --submit
```

`approve` copies the clip's newest render into `export/comfyui/approved-motion/` and
records it under its manifest `state` (override with `--state`, or give a file with
`--video`). `apply` sets that video as `<Video 1>` for every row in the pack with the
same state (except the source clip itself, so an older take of the same
character can drive its redraw), matches its length (capped at 5 seconds, the
workflow's motion limit), and adds wording to copy only motion, timing and framing.
Appearance and held items still come from each character's own reference. Running
`apply` again replaces that wording instead of stacking it. The first `--write`
saves `animation-queue-manifest.before-motion.json`.

Check the first retargeted render of every state before queueing it for the whole roster.
A source with a very distinctive look can override the target (a paramedic burning source
turned the captain into the paramedic), and the source's backdrop carries over, so `approve`
refuses sources whose backdrop is not the standard dark blue-gray. Characters with a clearly
different silhouette or held prop are the riskiest targets.
