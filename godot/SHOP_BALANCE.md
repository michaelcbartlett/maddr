# Depot balance

The larger [difficulty and progression study](PLAYTEST_REPORT.md) supersedes the
earlier pilot results below. Its archived baseline predates Pulse Blaster,
Recall Disc and Revolver; those weapons have separate mechanic checks and still
need a balance sample.

## First-attempt progression and Intel, 2026-11-29

The target is about 80% of new players losing at the first Captain Ironclad,
followed by useful progress toward new purchasable builds. This is a human
playtest target, not a calibrated prediction from the bots below. A first-run
full clear should remain an exceptional achievement.

Wave 5 now requires defeating Ironclad: 1,800 base HP, or 1,530 on Petty Crook.
His 100-second wave clock can expire without advancing the run. He remains
dangerous in overtime, but ordinary kills stop paying scrap/Intel and new supply
crates stop spawning, so postponing victory cannot generate unlimited income.
Existing ground loot and the boss's victory rewards remain available. Wave-20
Overdrive retains its existing optional survival gate.

Intel collected during a round is carried at risk. Only a real round clear banks
it, together with one guaranteed Intel, in the selected game slot. Dying discards
the current round's carried Intel. Banked Intel can either rig module offers or
fund discovered blueprints; partial funding survives death and restarting the
app. A blueprint investment debits the bank and saves its funding in the same
Intel profile transaction. Funding never equips a module or adds starting stats.

| Discovered by | Blueprint | Intel to fund | Tier / base scrap | Run-only effect after purchase |
|---|---|---:|---|---|
| Reach wave 5 | Reinforced Clone | 3 | Common / 20 | +10 max HP, +2 armor; unique |
| Remove 25% of Ironclad's HP in one encounter | Focused Emitter | 5 | Rare / 24 | +3 base damage, +15% fire rate; unique |
| Remove 60% of Ironclad's HP in one encounter | Stabilized Clone | 8 | Rare / 22 | +0.5 HP regen/sec, +25% hit protection; unique |

Surviving the first four rounds guarantees four banked Intel, enough to fund
Reinforced Clone after discovering it, with one point left for another project.
Every new Doctor still starts with 30 HP and 8 damage. Funded modules obey normal
shop rarity, pricing and availability; they must be found and bought each run.
The current arena also now awards its reach-wave unlocks and ordinary Intel,
and preserves uncollected physical blueprints into the next round of the same run.

## Luck

Pocket Clover is a Common module: 12 base scrap for +10 Luck. Fortune Tonic is a
Common, single-use purchase: 8 base scrap for +30 Luck, active immediately through
the upcoming fight and its following shop. A dose cannot stack; buying another
at the following shop refreshes its duration. It is consumed rather than equipped
as a reusable ability. Checkpoints retain the correct dose duration.

For Luck `L` and a base probability `p`, reward chance is
`1 - (1 - p)^(1 + L/(100 + L))`. This preserves impossible/guaranteed rewards,
diminishes toward two effective rolls, and keeps cumulative shop thresholds in
order. It improves cop scrap-drop chances, random Intel and rare boss blueprint
drops, and eligible shop rarity. It never bypasses discovery/funding/rarity gates,
multiplies drop value again, or changes guaranteed boss/round-clear Intel rewards.
At 30 Luck, the base 65% scrap chance is about 72.5%; a base 20% rare blueprint
chance becomes about 24.0%. Shop rarity odds update visibly after consuming tonic;
existing offers retain their rolls until the next refresh.

## Push progression

Repulsor Rings are a stackable Common purchase at 12 base scrap. Each adds 60°
to the push arc, up to 360°; five copies reach full coverage from the base ~100°.
Existing area upgrades can reach that cap sooner, at which point further rings
are unavailable. Expanded arcs repel targets outward, including enemies behind
the Doctor. Full coverage draws a circular shockwave centered on him. Range,
cooldown, line of sight, heavy resistance, boss immunity to displacement and
purchased push coatings still apply. The shop stat panel shows the current arc.

## Automated experiment

`game/tests/first_run_playtest.gd` extends the real-combat economy harness. It
requires `--full-game`, because the default shipped demo ends at wave 15. It uses
normal movement, firing, collision, enemies, shops, dash/shove and owned abilities,
with no invulnerability, health top-ups, free modules or combat scrap grants.
It checks actual wave labels and scrap conservation and records pre-wave builds,
boss health, purchases and aim acquisition time. JSON/CSV artifacts and input
hashes are written under `.local/first-run-balance/`.

Fitts's law is used only as an angular target-acquisition sensitivity proxy:
`time = a + b*log2(1 + angle_change/angular_hit_width)`. The coefficients, tracking
lag and aim errors are assumptions, not measured mouse/controller parameters.
The same bot has exact threat knowledge and automatic defensive actions across
profiles. Recorded weapon sound variants are suppressed and automatic scene
processing disabled during explicit simulation, isolating gameplay from some
host-time cosmetic updates. Shopping uses value heuristics and misses some
synergies. Seeded streams can still diverge with actions and cache/lifecycle history,
including repeated seeds in a reused scene. These are not independent
human first-attempt win rates. See [MacKenzie's research review](https://www.yorku.ca/mack/hci1992.html)
for the distinction between target-acquisition models and empirical calibration.

Example fresh run:

```powershell
& $env:GODOT_PATH --headless --path godot --audio-driver Dummy --script res://game/tests/first_run_playtest.gd -- --full-game --seeds 77,178,902 --skills reference --profiles offense --tag fresh
```

Use `--progress funded` for the explicit comparison profile: the three blueprints
have been discovered and 16 previously banked Intel invested before the run.
It starts at the same 30 HP / 8 damage and still buys any offered modules with
earned scrap. The bot leaves new banked Intel unspent within each trial.

### Latest pilot results

Final catalog fingerprint: `1906cc16b1bd0fd54273e8f795ef2d8d068f856dbecfa73fd8c17c46c5cb77df`.
All groups used seeds 77, 178 and 902, difficulty 1, with the same movement
planner. Nine trials produced 61 wave samples and zero wave-label or scrap
conservation failures. Labels describe assumed aim settings, not measured player
skill. Aim settings and shopping priorities both differ in the defensive group.

| Profile | First Ironclad defeated | Endpoint |
|---|---:|---|
| Fresh, reference aim, offense shopping | 1 / 3 | Deaths on waves 5, 10, 5 |
| Fresh, expert aim, defense shopping | 3 / 3 | Tests deliberately stopped after wave 5 |
| Three blueprints funded, reference aim, offense shopping | 1 / 3 | Deaths on waves 16, 5, 5 |

These results do **not** validate 80% first-attempt human failure. They show that
the new gate can stop a weak fresh build, that a fresh clear of Ironclad remains
possible, and that defensive choices matter. Funding expanded the pool without
guaranteeing an offered or affordable upgrade. One funded run bought Focused
Emitter and reached wave 16; another bought Reinforced Clone and still lost to
Ironclad. This sample cannot establish a causal win-rate improvement from funding.
No full 20-wave victory occurred in the six trials that attempted a full run;
the three expert defensive trials ended early by design.

Fresh offense trials earned a mean 39, 42, 56 and 61 scrap on rounds 1–4, with
2.3, 2.7, 2.7 and 3.0 purchases respectively. Mean scrap carried after each shop
was 6, 8, 13 and 17. Early income supports useful purchases and a small reserve;
there is no evidence here for raising global income. First-Ironclad defeats in
this pilot took roughly 63–157 seconds including his arrival. Some builds turn
the fight into prolonged attrition, which should be checked for enjoyment with
fresh players before increasing his HP further.

Latest raw artifacts: `.local/first-run-balance/release-fresh.json`,
`release-defense.json`, `release-funded.json`, their CSVs, and `summary.json`.
Earlier files in that directory are superseded experiments from before the
final Intel funding, push and harness changes; do not combine their outcomes.

Validate the 80% target using uncoached first attempts on empty slots. Record
who reaches wave 5, who dies before it, who defeats Ironclad, what they bought,
the boss's remaining health at death, and how they spend their first banked Intel.
Keep boss losses separate from earlier deaths and later full-run victories.
Preserve fair telegraphs and adjust pressure from that evidence; do not force a
predetermined first-run loss.

Targeted checks cover Luck, consumed tonic UI, paid blueprint unlocks, Intel
banking/funding/save isolation and controller navigation, current-arena progression,
the mandatory boss gate and overtime rewards, and radial push/legacy shove/status
behavior. The repository's depot catalog suite also has three existing text-only
expectation mismatches (`do not use Intel`, `Weapon Bench`, `Locks`) outside these
changes; the full repository suite is not claimed clean.

The depot borrows the pacing and shopping decisions from [Brotato's shop](https://brotato.wiki.spellsandguns.com/Shop), while keeping the Doctor's modular gun, Bionic Arm, abilities and Intel. The [unlock reference](https://brotato-builds.com/unlocks) informs visible, specific progression requirements; this game's own milestone and blueprint requirements remain authoritative.

## Economy and rarity

- A shop belongs to the wave just completed. `Run.wave` identifies the upcoming fight; the first shop uses completed wave 1.
- Four offers create a choice between improving the build now, locking a purchase for later, and paying for another selection. Locks are free and retain the displayed price across rerolls and waves.
- Common modules provide the foundation. Rare modules introduce alternate firing behavior, abilities and useful combinations. Epic modules support an established build. Legendary modules provide substantial late-run power.
- Higher rarity begins at completed waves 2, 4 and 8. The cumulative chances rise by 6%, 2% and 0.23% per wave from their respective starting waves, capped at 60%, 25% and 8%. Subtract higher-tier thresholds to obtain each tier's actual probability. Intel weights the choices within an eligible tier; it does not bypass rarity or unlock requirements.
- Retain the project's 14% linear price growth per completed shop wave after the first: `max(1, round(base_cost * (1 + 0.14 * (shop_wave - 1))))`.
- Reroll increment is `max(1, floor(0.4 * shop_wave))`; the first reroll costs `floor(0.75 * shop_wave) + increment`. Reroll spending resets at the next shop. Buying every offer gives a fresh selection without charging a reroll fee.
- Each purchase discounts the current shelf's paid reroll by 25% of its full price, rounded up: `ceil(full_price * (4 - bought) / 4)`. A new selection clears that discount. The underlying paid-reroll escalation remains, so buying does not reset earlier paid rolls.
- Insider Hotline is a unique Rare module costing 24 base scrap. It grants one free reroll on purchase and renews one at each new shop; unused rerolls do not bank across waves. A free reroll consumes its charge without increasing the paid-reroll fee. Buying all four offers triggers its own automatic free restock and preserves Hotline charges.
- Recycling returns 25% of the current inflated value. This keeps selling a build decision and reduces profits from buying old locked prices solely to resell later.

## Item pass

This pass changes prices and three rarity assignments across 28 existing modules. IDs, effects and stacking behavior remain intact. The common damage, fire-rate, health and regeneration modules remain affordable foundations at their existing prices.

| Modules | Previous base price | New base price | Reason |
|---|---:|---:|---|
| Shock Buffer | 18 | 12 | Defensive timing utility should compete with basic health. |
| Telescoping Monocle | 14 | 8 | An aim guide should be an accessible quality-of-life purchase. |
| Monocle of Disdain | 26 | 14 | Ten points of crit are a modest scalable stat; now Common. |
| Blast Goggles | 28 | 16 | Basic armor belongs in the Common foundation. |
| Targeting Scope | 12 | 10 | Make range a reasonable alternative to direct damage. |
| Napalm Gel / Toxic Spores | 16 | 12 | Conditional support already requires investing in its status effect. |
| Hair Trigger | 32 | 24 | Two Cooling Fins cost 28 for the same fire rate without its damage penalty. |
| Greed Gland | 30 | 24 | The economy investment needs time to repay its cost. |
| Sustained Beam Emitter | 44 | 28 | Its 15% DPS increase already requires a laser and Focusing Lens. |
| Bionic Weapon Mount | 52 | 42 | Its rear-facing gun also requires buying the Bionic Arm. |
| Unstable Isotope / Stolen Car Battery | 34 | 24 | Price their single offensive bonus against common stat purchases; the isotope also loses 15 HP. |
| Hamster Wheel Pack | 34 | 28 | Movement and collection utility need an affordable combined price. |
| Freeze Ray / Portable Tesla Coil | 46 | 38 | Account for the ray's lack of damage and the coil's range/tether requirement. |
| Disguise Kit / Teleport Pads | 30 / 40 | 22 / 30 | Make utility abilities viable purchases alongside combat upgrades. |
| Disintegration Lens / Storm Generator | 68 / 64 | 52 | Their conditional damage and synergy should fit the Epic price band. |
| Doomsday Reactor / Mini Nuke Payload | 72 / 70 | 64 | Preserve powerful Epic combinations while making them reachable. |
| Pocket Singularity | 135 | 112 | A substantial late-run purchase with less saving required after it appears. |
| Exploding Dye Pack / Tumbler Lockpick Scope | 58 / 62 | 52 | These unlock rewards should compete with equivalent common-stat combinations. |
| Steam Piston Rings / Locomotive Firebox | 58 / 64 | 48 / 52 | Reward earned blueprints without adding a second large price premium. |
| Express Headlamp | 110 | 72 | Range, crit and damage fit an Epic combination; moved from Legendary to Epic. |

The earlier half-price dash/shove/coating pass, Overkill Charge's 16 base scrap and loot tradeoff, reduced pill prices, hidden size supplies and disabled melee content are preserved. Capacitor and conditional-power effects are unchanged.

## Playtest targets

Check that the first three shops usually allow a useful purchase plus an optional reroll; a player should also be able to save for an attractive locked offer. Track scrap carried between shops, items bought per wave, unused rerolls and whether players consistently ignore particular modules. Adjust income only after those observations: kill payouts already fall as enemy counts grow, and ordinary loot left on the battlefield pays half value. These are initial tuning values, not a claim that every build now has equal win rates.
