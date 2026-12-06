# Research annex props

The six prop pairs cover a chemistry bench, analyzer, containment pod, specimen cart, equipment cabinet, and shipping crate. Godot uses each cropped RGBA sprite as the diffuse texture and the matching `_n.png` as its OpenGL normal map. The maps were generated in local ComfyUI with MoGe-2 from the individual sprite images and have matching dimensions and alpha.

## ImageGen prompt

Generated as one transparent atlas with the built-in ImageGen tool.

```text
Use case: stylized-concept. Create a transparent-background 3-column by 2-row game sprite sheet containing exactly six separate, isolated equipment props for a comic-noir top-down action game's fictional research lab. Fixed orthographic top-down three-quarter camera, looking slightly downward from the south, straight horizontal front edges aligned with the screen, top surfaces and front faces visible, no diagonal rotation. This is production gameplay art. Style: hand-painted 2D game sprites with compact chunky shapes, subtle dark contour, blocky pixel-friendly texture and controlled highlights, serious retrofuturist public-health lab. First row left to right: wide steel chemistry workbench with drawers, small monitor and glassware; broad industrial isotope analysis workstation with two big instrument housings and a cyan readout; tall cylindrical containment pod of turquoise glass and dark steel cradle. Second row left to right: low wheeled specimen cart with two secured glass cases; tall double-door cleanroom equipment cabinet in off-white steel, cyan electronic latches; low square amber and steel shipping crate with reinforced corners and lid. All props sit with their front edge on the same relative baseline inside their individual cell and fill about 60-75% of their cell, with generous fully transparent gaps around them. Six props in six equal non-overlapping grid cells, entire silhouettes visible. Use slate gray, teal, creamy alloy and restrained amber safety details. Neutral studio albedo, modest local form shading so engine lights can relight the art. No shadows outside the silhouettes. No floor, rooms, backdrop, people, text, logos, borders, grids or labels. Transparent PNG sprite atlas.
```


## Expanded chapter

The side-on bench and analyzer sprites use the last frames of two MiniMax H3 90-degree turns. Follow-up MoGe-2 maps match the cut-out side views. The coolant manifold, transfer cabinet, and shielded workstation use a second ImageGen atlas and individually matched MoGe-2 normals.

### Containment equipment prompt

```text
Use case: stylized concept. Make a transparent 3-column single-row gameplay sprite atlas with exactly three isolated assets for a fictional retrofuturist facility. Same game camera across all three: orthographic top-down three-quarter, front horizontal edges parallel to the screen, visible front and tops, feet straight. Keep them distinctly separated with generously transparent gaps around silhouettes. Left: compact dark steel cold coolant manifold with two stubby cylinders, thick bent silver tubes and a teal indicator. Middle: an off-white armored transfer cabinet with separate lockbox compartments, small tinted window and amber latches. Right: a wide heavy shielded observation workstation with neutral teal viewing window, integrated electronic controls, lower steel cabinets and a pair of dark sealed glove ports. Chunky and utilitarian, hand-painted 2D art with crisp dark ink-contoured silhouettes and gentle controlled texture that stays readable as sprites at 120-220 px. Palette of slate steel, neutral cream, cyan and muted amber, neutral diffuse lighting. Only three equipment objects, no backdrop or floor shadow, humans, text, logos, grids, labels or invented symbols. Fully transparent background.
```
