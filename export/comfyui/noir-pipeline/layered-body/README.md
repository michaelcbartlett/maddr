# Illustrated doctor: first modular assembly

Launch `Open Illustrated Doctor Test.bat` from the repository root.

The first southeast pilot now combines an armless head/coat layer, paired legs,
an illustrated gripping arm, an illustrated empty palm arm, and an ink-shaded
modular 3D blaster. The visible hands and arms are illustrated H3 output.
The older geometry-arm prototype is separate and remains an experiment.

The torso and both arm layers lean around a waist pivot. The legs do not inherit
that rotation. The blaster follows the calibrated illustrated grip while shots
remain on the horizontal game plane. The goggles have a dedicated reflective
material mask and curved lens normals.

Controls: WASD/left stick move, mouse/right stick aim, left mouse/RT fire,
Shift/B dash, right mouse/LT force push, 1–4 lighting colors, F1–F3 gun parts.

## Reproducible sources

- `tools/pixelstudio/build_noir_layered_doctor.py`: assembly transforms,
  semantic lens masks, exact MoGe collection and animation export.
- `tools/pixelstudio/build_noir_isolated_arms.py`: isolated illustrated-arm
  H3 jobs, reduced-range legacy elbow guides, 12 steps, combat LoRA disabled.
- `tools/pixelstudio/build_noir_lower_body.py`: first paired-leg walking pilot.
- `godot/art/noir-layered-doctor/assembly.json`: authored waist/shoulder alignment.
- `godot/art/noir-layered-doctor/clips.json`: exact source hashes and frame keys.

The clean grip retake contains firing contamination at source frames 21 and 22.
Those frames are excluded; the missing delivery sample holds the preceding
clean frame, preserving 12 fps timing. Calibration green is removed from the
export, including prop contours, while keeping neutral fingers and outlines.
Raw videos and exact-source normal caches are preserved.

## Remaining work

This is a single-facing test, not the finished eight-direction character.
Full directional locomotion, backpedal/strafe combinations, stronger palm-push
motion, per-facing grip occlusion and body equipment still need review and
installation. Aim micro-rotation is limited to six degrees either side of
southeast so the gun cannot rotate backwards through a forward-facing hand.
The separate mechanics prototype retains unrestricted 3D aiming. This is not
completed directional art.

The approved static lighting lab remains available separately.
