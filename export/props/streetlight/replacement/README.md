# Replacement streetlight

`source.png` is the supplied artwork. `cutout.png` is the approved design with
its backdrop and painted floor shadow removed using imagegen. `moge-input.png`
composites that cutout on a neutral gray background. `normal-full.png` is the
actual MoGe-2 OpenGL normal-map output from the local ComfyUI job recorded in
`.local/streetlight-moge/job.json`.

`tools/art/import_streetlight.py` applies one identical crop, scale and alpha
to art and normals and packages `godot/art/street/streetlight.png` and
`streetlight_n.png`. `metadata.json` records those operations and measured base
and bulb anchors. `godot/levels/streetlight_art.gd` shares the runtime anchors
and footprint across drawing, collision and lighting.

Every existing `lamp_post` prop now uses the new shared CanvasTexture, a lit
bulb region, and the same Sprite2D reflection system as the characters. The
ground remains at the metal base, independent of the tall pole and lamp arm.
