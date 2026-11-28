# Female base-cop animation pack

Same 18 animation slots and action timing as the male base cop: idle, walk, run,
start/stop, alert, strike, combo, hurt, knockback, two deaths, stunned, frozen,
sick, hypnotized, tazed, burning and fooled. Each clip is five seconds at 24 fps,
768x768. The default is **8 steps**. Review the finished batch and retake bad seeds individually; a 16-step walk comparison is also queued.

Double-click **Queue Female Cop.bat** from the repository root with ComfyUI open.
It appends jobs and remembers submissions in `.local/h3-female-cop-queue`.
**Preview Female Cop Queue.bat** prints the plan without submitting anything.

Try the walk and strike first:

```powershell
& '.\Queue Female Cop.bat' --shots '232,236'
```

To compare at 16 steps with the same default seed:

```powershell
& '.\Queue Female Cop.bat' --shots '232,236' --steps 16
```

Different step counts have different job keys, so this comparison queues without
`--force`. Repeating an identical submitted job is skipped. Outputs use distinct
`231-female-cop-idle` through `248-female-cop-disguised-fooled` folders.

`references/source.png` preserves the supplied artwork unchanged. Conditioning
references retain her face, beauty mark, auburn hair, earrings and equipment.
The baton remains in her original near/screen-left hand; her free hand is the
far/screen-right one. Deaths use smaller references for falling room. The tazed
prompt derives the body-only X-ray from her reference; it does not reuse the
male cop's transformed appearance. All animations need review before normals
and game import. Creating this pack does not submit jobs or install an enemy.

Rebuild the pack from its preserved source:

```powershell
python tools/pixelstudio/build_h3_female_cop.py
```
