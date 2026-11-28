# Game progression plan

## Current milestone: arena combat first

Normal play is a 20-wave arena run with imported male/female cops, dogs, detectives, shield Chargers, male/female brute Bruisers, pursuer drones, FBI agents, undercover officers, police captains and male/female paramedic healers. New sprites use reviewed footage and exact-frame MoGe normals. The remaining milestone is full-run balance and presentation playtesting.

Art backlog: retain the current male base cop for now. Replace his simpler, blockier reference and animations in a later art pass to match the newer female cop, brutes, dog and scientist. This is a deferred style update, not a request to redraw or replace his current assets now.

Defer scrolling routes, bank rooms, campaign transitions and further level design until that combat milestone is fun and stable. The street-to-bank prototype remains available through `--mission`. The clone lab now uses the supplied gothic reference as a layered, walkable room with a storm window, machinery and reflective tiles; future dedicated sessions can refine its layout and interactions.

New Game teleports directly into world one and skips the lab. Death uploads brainwaves to the orbital satellite, then downlinks them to a back vat in the lab. Every occupied vat contains a clone of the same male scientist. The return sequence transfers memories, drains the selected vat, slides its front halves sideways, and lets the clone fall onto the floor. It fades fully to black, then back to the dressed scientist in his lab coat. The sequence lasts 6.4 seconds and blocks movement and chamber launch until dressing completes. The player can then use the weapon bench and walk into the teleport chamber. Continue restores an active arena checkpoint or a living clone in the lab. The room and separate clone sprite have exact-source MoGe normals, while the fall and wet-floor reflections animate in-engine. The earlier 362/363 body-clip plan is superseded by this sequence; the arena upload still uses the existing scientist rig. The lover's photograph, preserved rose, portrait studies and unfinished cell research quietly foreshadow the difficulty-5 resurrection ending.


The campaign begins with a mission, reveals the clone lab after the first death, and uses repeated runs to move from villainous ambition toward bringing back the doctor's lost lover. The rainy street remains the opening mission. The lab becomes the place for preparation, trophies, changing dialogue and departure by teleporter.

## Enemy introduction reference

Reference: https://brotato.wiki.spellsandguns.com/Enemies

| Wave | Role | Character | Readiness |
|---|---|---|---|
| 1 | Basic close-range pursuer | Male and female base cop | Both active; same class/stats, random appearance |
| 2 | Fast grouped chaser | Attack dog | Core movement, bite, statuses and deaths imported with matching MoGe normals; active |
| 3 | Charger: telegraph, committed rush, recovery | Riot-shield SWAT with baton | Active with reviewed core clips and matched MoGe normals |
| 4 | Ranged pressure | Detective | Active from this wave |
| 7 | Healer | Male and female paramedic | Both active with complete reviewed MoGe sets |
| 8 | Bruiser: stronger charging enemy | Male and female brute cop | Active with authored combos, charge, greater health and knockback resistance |
| 11 | Pursuit that accelerates with time alive | Four-rotor pursuer drone | Active; poison/radiation immune, fire vulnerable and electrically weak |
| 14 | Ranged fan volleys | FBI agent | Active, imported native sprites and MoGe |
| 15 | Fast mobile marksman; three-shot semi-auto burst; close-range roundhouse | Undercover cop (Fin Alien slot) | Active with faster bullets and kick |
| 16 | Buffer | Police captain | Active; nearby allies gain speed, damage and damage resistance |

Detective groups are guaranteed from wave 4. Dog groups join from wave 2 with `art/attack_dog_ready=true`; only the replacement dog art is used. Female cops are a roughly equal cosmetic mix of base-cop spawns with identical class/stats, enabled by `art/female_cop_ready=true`. The dog uses its approved contact bite and a short section of clean stagger footage for hurt; rejected projectile-bearing hurt footage is excluded. The optional dog pounce and female start/stop normal maps are complete but not yet integrated. The latest dog hurt retry passed screening and still needs normals. The core imported female walk retains the approved 16-step source. Shield SWAT is active from wave 3 with `art/swat_shield_ready=true`: 0.55-second brace, locked-direction rush, swept wall collision, recovery and a 2.5–3.5-second cooldown. Its reviewed clean guarded gait and held status poses exclude bad grenade/tazed footage. Male/female brutes fill the tougher Bruiser role from wave 8 once ready: more health, higher contact damage, slower approach and greater knockback resistance than the Charger. Both charge on a cooldown with a readable wind-up, locked direction and recovery after missing. Brute art, matched normals, charging and combo behavior are now active. Captain Ironclad's full 15-clip batch, both launchers and individual retakes now default to 16 steps; the canceled 8-step batch was replaced with a new 16-step submission.

## Starting a game

The current arena menu has Continue, Select Game and a disabled Settings placeholder. Continue resumes the live session directly, or the latest wave/shop checkpoint after reopening. Select Game loads an occupied slot or starts in an empty slot. Y/Delete opens a Yes/No deletion confirmation with No selected by default. Loading displays an animated energy relay while sprites prepare on a worker. Settings work is deferred until closer to release. The campaign opening below remains a future design.


A basic title screen leads to four independent game slots. A fresh slot starts the first mission with the existing Laser and Ray Pistol. Weapon design and difficulty selection belong after the first mission, through the lab rather than before the opening. Save selection must not reveal the cloning twist.

The doctor teleports onto the map in a vertical green beam, inspired by Mega Man. He never walks there from the lab; the police must not learn where the lab is. The current first implementation can use the existing scientist rig, a beam, materialization and a brief input lock. More elaborate arrival details can be added after the timing works.

## Hybrid mission formats

The campaign will mix horizontally scrolling stages, connected room maps and dedicated boss arenas. Keep the current 2.5D perspective, twin-stick movement and aiming, combat rules and character rig consistent across all three. Change the level layout, camera boundaries and encounter pacing to suit the location.

| Format | Locations | Purpose |
|---|---|---|
| Streets of Rage inspired scrolling | Streets, trains, bridges and escape routes | A wide, shallow walkable floor with horizontal camera progression, ambushes and fights toward a destination. Preserve movement through the floor's depth. |
| Binding of Isaac inspired room maps | Banks, laboratories, museums and police headquarters | Connected rooms, branching routes, optional loot, keys and security objectives. Extra rewards can cost another fight and more health. |
| Boss arenas | Vaults, rooftops and superhero confrontations | Deliberate combat spaces with room to read attacks, maneuver and finish the mission. |

Use the format that serves each location. Some missions can use a single format; others can link several formats within one heist. Health, weapon build, carried supplies and upgrades persist across a mission's transitions.

The first prototype is **teleport onto the rainy street → fight through police-car barricades toward the bank → explore three to five connected rooms with an optional branch → reach a vault boss arena**. This gives the transitions a small, playable test before expanding the campaign.

Reuse the long train stage and existing bank objective as foundations. New work includes room connections and clear conditions, camera boundaries, transition handling and encounters balanced for each space. Introduce exploration pauses between fights rather than applying a continuous survival-wave timer to every section. Keep exact room counts and mission lengths adjustable after playtesting.

### Opening street stage

The first stage is a horizontally scrolling street with walkable depth, using the existing 2.5D perspective and twin-stick controls. The doctor teleports into the street and advances along the road toward the next location.

Some police encounters form roadblocks with police-car barricades. The player must get through these barricades to continue along the route. Their collision and layout must make them actual obstacles rather than decorative parked cars. The exact method of clearing each barricade, its durability and the police deployment remain to be designed.

Street movement follows the train heist: keep advancing through a continuous route, with patrols deploying as the doctor passes through each area. Do not hold the player inside a street block until a timer, patrol quota or enemy-clear condition is met. The player can fight, evade or push past patrols; parked vehicles remain physical obstacles to navigate or destroy.

Parallax city scenery frames both the **top and bottom of the screen**, with the playable street between them. Upper city layers and lower foreground layers scroll at different rates to give the route depth. Keep the road, enemies, projectiles and barricade openings readable as the camera progresses; foreground scenery must leave the combat area visible.

Retain rain, sparse puddles, streetlights and applicable sprite/light reflections as the street's visual foundation. Stage advancement and barricade encounters replace the current opening's stationary survival-wave structure.

## Death and the lab

The first death cuts from the street to silence/black, without an arrest or conventional game-over screen. The player wakes through the doctor's eyes: two black eyelids open on blurred green, blink, look around and focus. A cat is looking through the vat glass. A wider shot reveals the vat and other vats, followed by a quick black transition to the doctor standing in his lab coat, ready to control.

The first wake-up is approximately 12 seconds and skippable. Later deaths use a short version of roughly two seconds, with lines that can reflect the cause of death. Run statistics can move onto a lab monitor instead of interrupting the return.

The lab is a walkable room. The player approaches objects and interacts to see short inner-monologue popups. It includes evil cats, clone vats, trophies from earlier jobs, a wanted poster, a heist board and a phone. Objects and their lines change with deaths and accomplishments. Weapon preparation opens from a workbench; the teleporter starts the next mission.

Keep the cold and uncanny familiarity from the opening prose, with a vain, annoyed, funny doctor inside an unsettling room. A secret, enclosed lab and a vat fit this premise better than the draft's city-view windows and operating bench. “Dr. Aris Thorne” remains a provisional name.

## Successive campaign goals

The working order is a ladder of endings, with the lover's resurrection as the final emotional ending. Completing a goal creates a reason for another run.

| Order | Goal | Direction and replay reward |
|---|---|---|
| 1 | Steal the crystal | Gain the power source for an ultimate weapon. The weapon becomes purchasable on later runs. Power does not fix the empty lab. |
| 2 | Defeat the arch-nemesis superhero | Pursue revenge. The proposed reveal is that the hero recognizes previous loops. Hero equipment can become a trophy and wearable reward. |
| 3 | Steal the moon | The most extravagant, comic expression of his ego. Foreshadow it with an empty pedestal and “Soon.” The moon becomes a lab trophy. |
| Final | Bring back the lost lover | Resolve the real motive behind the earlier goals. The final vat wake-up mirrors the doctor's first death, through the lover's eyes, with him looking in through the glass. |

The proposed personal history links the hero to the lover's death. Cloning himself is possible because his memories were recorded; reproducing the lover's face does not restore the person without their memories. Recurring phone calls can become a puzzle in which the player learns the right response across runs, eventually recovering the missing record.

The suggested final sacrifice is enough power for one last rebirth: his or theirs. Giving up his own return would make the final run uniquely consequential. This sacrifice, the precise phone-call puzzle, the hero's connection to the loss and post-finale replay still need their final gameplay rules.

## Her face throughout the city

Billboards, advertisements and public-facing screens are the main recurring image. Early runs make her seem to be an ordinary celebrity: perfume ads, bus stops and toothpaste billboards. Later she advertises increasingly unlikely things, and slogans become personal, such as “You're late again,” “Call me” and “Still you?” Her face eventually reaches police recruitment posters and signs that appear to watch him.

The phone/hostage thread connects that familiar face to the lost lover. Slogans may hint at the response the player is trying to learn. Rain and puddle reflections carry the signs' presence into the street.

The plan favors the pervasive advertising motif over routinely giving every female NPC the same face. A rare encounter in which he sees her in an actual person remains a possible extension. Any forced hesitation that overrides shooting is a separate gameplay decision, not a requirement of this motif.

## The single perception break

The one-time break occurs during a death wake-up, replacing the earlier blackout/transformer proposal.

As the billboard imagery grows stranger, the player becomes accustomed to seeing her on a screen opposite the vat whenever the doctor's eyelids open. Once, midway through progression:

1. The lids open onto familiar blurry green.
2. Focus reveals an ordinary advertisement with a stranger's face.
3. He blinks, and the stranger is still there.
4. A slower second blink restores the lover's face.
5. The usual black transition returns him to the lab. He says nothing immediately.

The intended cause is that a new clone's eyes work before the copied memories finish loading. For an instant he sees the real world, then his perception returns. The cat gains the line, “You saw it too, didn't you.”

Persist a flag so this scene happens exactly once per game slot, even after a death, reload or replay. The working direction makes this particular short wake-up unskippable and only about two seconds longer than the normal short version. Do not add a second reveal through a lab security monitor, torn billboard or street blackout.

After the final ending, ordinary advertisements and distinct strangers return permanently. That is the resolution of the distortion. The lover's final wake-up shows the doctor clearly through their eyes, completing the visual reversal.

## Rules still to settle

The proposed teleporter limits are open sky for arrival and a traceable return beam that makes escape to the lab dangerous. These explain landing outside protected targets and returning through death, but successful mission extraction still needs a consistent rule. Do not make “death is the only way home” an absolute that contradicts successful heists.

Final character names, exact campaign lengths, ending unlock conditions, the lover's identity, the resurrection cost and post-finale replay remain design choices. The existing five-wave street prototype and preserved 20-wave combat rules are development structures, not a locked campaign layout.

## Implementation order

1. Basic title and four save slots, followed by the teleport arrival into the existing map.
2. First death to black, eyelids and a placeholder lab return, replacing the arrest screen.
3. Walkable placeholder lab with four interactables, short monologue popups and teleporter departure.
4. Persistent per-slot deaths, causes, dialogue history, goals, trophies and the once-only wake-up flag.
5. Prototype the hybrid street-to-bank mission: a scrolling street with police-car barricades and upper/lower parallax city scenery, connected interior rooms and a vault boss arena, sharing one build and control scheme.
6. Crystal objective and reward, then the later endings and evolving advertisement imagery. Expand mission formats after the first hybrid route plays well.

Current scope starts with menus, isolated slot progression and teleport arrival. Clone wake-ups, the walkable lab, hybrid missions, billboards and campaign endings require later work.


Ironclad entrance: drop from above into a three-point superhero pose, impact screen shake, then a lower-screen CAPTAIN IRONCLAD splat using the supplied Bangers font. The one-time entrance is separate from combat slams. His reviewed 16-step action set is imported with real MoGe normals, including a trimmed punch timed to its contact pose. The clone relay uses the supplied replacement satellite cutout.

## Expanded roster implementation (November 25)

Starting-difficulty bosses are Captain Ironclad on wave 5, Surge on wave 10, and stronger Overdrive Ironclad on wave 20. The witch is reserved for later difficulties. Ironclad's waves have double time and allow passage on timeout; a defeat within the timer records a persistent achievement and guarantees his item unlocks, alongside the existing boss weapon reward. Surge and the witch retain required-defeat gates. Killing a boss ends that arena early.

The witch keeps her distance, throws bottles into lingering poison clouds, fires purple magic volleys, and channels slowly tracking purple beams. Her imported art and logic are ready; she does not appear on the starting difficulty.

Ten independent shop coatings apply fire, poison, frost, shock or radiation through shove or a 1.5-second dash trail. A trail applies each coating once per target per dash, respects walls and immunities, and is cleared between waves. Bosses resist shove displacement but receive coatings. Fatal physical contact remains a normal death; status fatalities use their own cause.

All 15 clean launch-death sets, including both paramedics, are installed with exact-frame MoGe normals, using 27 selected poses per character. Runtime separates recoil, airborne hold and landing; special status deaths retain their own cause and animation.

Both complete paramedic sets are installed with MoGe and active from wave 7. The resumed female batch completed all 198 exact-frame normal jobs and imported successfully. Both additional body-only knockback deaths (621/622, 16 steps) passed review, completed 54 selected normal jobs, and are installed. Completed batches are not resubmitted.

Shrink Ray bolts now create a 120-unit area pulse, applying shrink buildup to nearby enemies without damage and respecting cover, allies and vehicle exclusions. Ironclad jumps clear intervening cars, chooses a valid landing footprint and emits damage at his actual landing point. Car shots use the visible upper body as well as the ground footprint; walking keeps the original footprint.
