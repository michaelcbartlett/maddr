# Brute Cop — Bruiser reference pack

Double-click **Queue Brute Cop.bat** in the repository root with ComfyUI open.
It uses 8 steps, five seconds per clip, 24 fps, 768x768. **Preview Brute Cop
Queue.bat** prints the plan without queueing. A `--steps 16` override remains available.

The pack matches the male base cop's 18 core animations and adds brace, charge
and recovery, for 21 clips total. Neutral artwork is the model's appearance reference;
the earlier running artwork is retained for artist review rather than conditioning. Both
originals are preserved unchanged in `references`. Keep the single baton in its
original far/screen-right hand; do not add a shield.

Start with idle and charge:

```powershell
& '.\Queue Brute Cop.bat' --shots '251,270'
```

The source pictures still contain a painted floor shadow. Reference conditioning
sizes the artwork and flattens its connected blue background; it does not erase
black shapes attached to the boots. Prompts prohibit ground shadows and dust,
but generation is not guaranteed to obey. Review the clips and their foreground
masks before MoGe or import. Do not treat a source shadow as part of the character.

Shot IDs are `251-brute-cop-idle` through `268-brute-cop-disguised-fooled`, then
`269-brute-cop-brace`, `270-brute-cop-charge`, `271-brute-cop-recovery`.
Submission records are isolated in `.local/h3-brute-cop-queue`.
The launchers append jobs and skip identical prior submissions.
Creating the pack does not submit jobs, install sprites or activate the proposed
wave-8 Bruiser behavior. Shield SWAT takes the weaker wave-3 Charger role; male/female brutes are the stronger charging enemies.

Rebuild from the preserved references:

```powershell
python tools/pixelstudio/build_h3_brute_cop.py
```

The neutral source now has the corrected closed visor covering the face and a blank chest plate.
