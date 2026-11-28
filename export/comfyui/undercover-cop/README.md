# Undercover cop

`Queue Undercover Cop.bat` submits 24 five-second clips at 8 steps and 24fps. `Preview Undercover Cop Queue.bat` validates without submitting. The actual batch has been appended to ComfyUI; identical submissions are skipped. Retake one bad clip through `Remake Animation.bat`.

IDs 381–404 include idle/walk/fast run/start-stop, aiming, a three-shot pistol recoil sequence, backpedal/flee/cornered poses, roundhouse preparation/extension/recovery, hurt/stagger/status loops, search and four death variants. Bullets, muzzle flash, smoke and impact FX belong to the game, not the body clips.

The preserved original reference has a revolver and smoke (`references/source-original-revolver.png`). The cleaned `references/source.png` uses a compact semi-automatic pistol with no smoke and conditions the batch. Face, clothing, cap and badge remain recognizable.

Planned first wave: **15**, occupying the Fin Alien slot in the chosen normal/default [Brotato schedule](https://brotato.wiki.spellsandguns.com/Enemies). Brotato brings Fin Alien in at wave 9 on Danger 1+, but this game's current plan keeps this officer at wave 15. The officer's custom behavior differs from Fin Alien: faster detective-like running, faster bullets, exactly three rapid semi-auto shots per burst, and a telegraphed/dodgeable roundhouse when approached. Initial relative-speed and timing targets are in `behavior-plan.json`.

This queue does not enable the legacy undercover enemy or install unfinished art. Review, MoGe, import and gameplay integration remain before activation.
