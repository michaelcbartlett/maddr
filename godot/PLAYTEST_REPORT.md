# Difficulty and progression playtest — 29 November 2026

Captain Ironclad is the clear first-run wall. In this automated sample, 31 of 40
fresh runs died on wave 5; all 40 reached that wave. No fresh run cleared all 20
waves. This is consistent with a difficult opening boss, but **77.5% bot failure
does not establish an 80% human failure rate**.

Progression is less reliable than the currency balance suggests. Two profiles
still lost to Ironclad on all six attempts despite permanent funding and some
actual upgrade purchases. The third first beat him on attempt six and then
completed the full run. The most concrete bottleneck is access to funded modules.

## Sample and controls

- 40 independent fresh attempts: eight seeds under each of five settings.
- Three retained profiles, six actual attempts per profile: 18 further attempts.
- 348 measured waves, approximately 4.55 hours of simulated combat.
- Six additional validation runs: three independent repeated-seed pairs matched
  their complete wave telemetry and outcomes exactly.
- Normal HP, damage, collisions, cooldowns, spawns, shops, prices and rewards.
  No healing overrides, invulnerability, granted combat money or free modules.
- The Bionic Arm fix described below was present throughout this sample.
- All wave-label, scrap and campaign Intel conservation checks passed. Probe
  time limits were classified separately; none occurred in the final cohorts.
- During the run, the user requested the description “+60° push width.” A saved
  before/after comparison verifies this was the only source difference: no
  catalog order, stats, prices, rarity, unlock or runtime behavior changed.

The default 15-wave demo limit was bypassed explicitly with `--full-game`.
The final wave can be cleared by surviving optional Overdrive Ironclad, so a full
clear is distinct from killing that boss.

## Fresh-run difficulty

All cells used the same eight initial seeds. Offense, defense and economy mean
shopping priorities. Navigation and defense intervals are simulated input polling
intervals, not measured player reaction times.

| Aim assumption | Navigation / defense polling | Shopping | Ironclad defeated | Died at Ironclad | Cleared wave 10 | Cleared wave 15 | Full clear |
|---|---|---|---:|---:|---:|---:|---:|
| Reference | 0.13s / every frame | Defense | 3 / 8 | 5 / 8 | 1 / 8 | 1 / 8 | 0 / 8 |
| Reference | 0.13s / every frame | Offense | 2 / 8 | 6 / 8 | 0 / 8 | 0 / 8 | 0 / 8 |
| Reference | 0.13s / every frame | Economy | 3 / 8 | 5 / 8 | 1 / 8 | 0 / 8 | 0 / 8 |
| Reference | 0.30s / 0.25s | Defense | 1 / 8 | 7 / 8 | 0 / 8 | 0 / 8 | 0 / 8 |
| Slower | 0.30s / 0.25s | Defense | 0 / 8 | 8 / 8 | 0 / 8 | 0 / 8 | 0 / 8 |

The responsive comparison isolates shopping priorities under the same aim and
movement settings. The delayed-defense comparison holds aim and shopping fixed;
the last row then changes aim. Each group is small, and policies diverge in both
combat and later random draws, so these are sensitivity results rather than
proof of a best build.

Successful first-Ironclad fights had group median elapsed times of roughly
84–108 seconds, including the arrival and opening spawns. Some fights continued
past the 100-second clock. Slower-aim losses removed a median of only about 15%
of his HP. A pure HP increase would lengthen an already long encounter without
fixing that execution gap.

## Economy

The eight responsive-defense fresh runs averaged:

| Completed wave | Scrap earned | Purchases | Scrap left after shopping |
|---|---:|---:|---:|
| 1 | 39.4 | 2.9 | 3.8 |
| 2 | 44.9 | 2.8 | 8.4 |
| 3 | 58.3 | 3.0 | 8.3 |
| 4 | 68.9 | 2.8 | 11.1 |

Opening income permits several real choices rather than forcing empty shops.
There is no clear reason in this sample to increase global income. Late-wave
averages are conditioned on the few surviving builds and should not be treated
as the typical player's earnings. Boss-wave seizure/collection telemetry has a
known limitation around early boss kills; conclusions above use actual income
and spend, not that fraction.

## Six-attempt progression

These profiles started empty and retained only discoveries, banked Intel and
actual partial investments from their preceding attempts. They spent Intel in
Reinforced Clone → Focused Emitter → Stabilized Clone order. Every body began
with 30 HP, 8 damage, the default gun, zero items and zero scrap. No alternate
starting parts or Intel rigging were used. Funded modules still had to appear and
be purchased with earned scrap.

| Profile | First funded Reinforced Clone | First funded Focused Emitter | First funded Stabilized Clone | First Ironclad win | First full clear |
|---|---:|---:|---:|---:|---:|
| 411 | Attempt 2 | Attempt 3 | Attempt 5 | None in 6 | None in 6 |
| 682 | Attempt 2 | Attempt 3 | Not discovered | None in 6 | None in 6 |
| 937 | Attempt 2 | Attempt 5 | Discovered on attempt 6 | Attempt 6 | Attempt 6 |

Reinforced Clone was actually purchased by attempts 2–3 in all profiles. Focused
Emitter was purchased on attempt 4 in profile 411, never in profile 682, and on
attempt 6 in profile 937. Stabilized Clone was never purchased in this sample.
Profile 411 earned 25 Intel, spent 16 and retained 9; profile 682 earned 26,
spent 8 and retained 18; profile 937 earned 58, spent 8 and retained 50. All of
those balances reconcile. The final profile's success cannot be attributed to
one module: its whole build and encounter sequence also changed.

## Why funding can feel unrewarding

A separate shop-only experiment sampled 1,000 opening-shop sequences with all
three projects funded, the unchanged starter build, no Luck and no Intel rigging.
It recorded whether each module appeared at least once in completed shops 1–4.
Extra shelves were rolled directly; this measures availability, not affordability
or a playable shopping policy.

| Funded module | Four normal shelves | Two extra shelves per shop |
|---|---:|---:|
| Reinforced Clone | 34.9% | 74.3% |
| Focused Emitter | 2.1% | 7.9% |
| Stabilized Clone | 2.3% | 8.0% |

The current rare pool makes a funded rare module unlikely to influence the next
Ironclad attempt. This is stronger evidence for improving the delivery of a
newly funded upgrade than for granting extra permanent HP or increasing scrap.

## Recommended next tuning pass

1. Offer a newly funded project once in the next run's first three shops, at its
   normal scrap price. Let players decline or lock it. Keep ordinary offers
   afterward random. This preserves the requested purchasable-unlock design.
2. Keep the 3 / 5 / 8 Intel prices initially: the first project is funded by
   attempt two in all three observed profiles. Revisit costs after measuring
   whether funded upgrades are actually seen and bought.
3. Keep Ironclad's HP unchanged for now. Check charge/slam readability and pressure
   on players with slower responses before increasing his durability.
4. Measure uncoached first attempts on empty slots. Track pre-boss deaths,
   conditional Ironclad losses, remaining boss HP, purchases, funded offers and
   time to first boss victory separately. The bot result is not a published
   human difficulty benchmark.

These are recommendations; the study did not change enemy tuning, income,
funding costs or offer guarantees.

## Bionic Arm fix

The reported stationary-dog failure reproduced in the real game. The setting
that disabled optional player melee weapons also disabled the common arm's bare
fist. A second issue measured a dog's feet from the raised arm, making the
below-player approach unreachable despite visible body contact. Both are fixed.
The empty arm now auto-punches reachable enemies without firing input; solid
cover blocks acquisition; mounted guns/utilities replace the fist. Existing fist
damage, range, cooldown and price remain unchanged. New regression: 68 checks
passed; Freeze 17, Shrink 21 and Sell 18 also passed. The archived melee suite
retains two unrelated stale price/refund assertions; a full clean suite is not
claimed.

## Artifacts and limits

The subsequent Pulse Blaster, Recall Disc and Revolver prototypes passed 36
mechanic checks covering trigger presses, damage on both disc passes, cover and
return paths, magazines, Reload and required X/Y slots. Adjacent loadout,
capacitor, checkpoint, shop and unlock suites passed 26, 26, 22, 84 and 41 checks.
These results verify behavior, not weapon balance or human enjoyment.

- `tools/balance_study.py`: independent process orchestration and repeatability.
- `game/tests/progression_campaign_playtest.gd`: retained-profile actual attempts.
- `.local/difficulty-study/isolated-v2/`: 40 full-run reports, logs and manifest.
- `.local/difficulty-study/campaign-final-{411,682,937}.json`: retained campaigns.
- `.local/difficulty-study/study-summary.json`, CSV tables and blueprint-access JSON.
- `.local/difficulty-study/copy-change-verification.json`: description-only change proof.
- `.local/difficulty-study/baseline-runtime.zip`: runtime source archive before the
  subsequently requested new weapon mechanics.

Fitts's law supplies an assumed angular acquisition delay. The bot still has
exact nearby threat knowledge, a collision-aware planner and automatic defensive
actions. It does not model human learning, visibility or boss-pattern strategy.
The rhythm trigger, gameplay corpse ticking and frame processing were corrected
before these trials. Earlier pilot results used a weaker harness and a disabled
bare arm and should not be pooled with this sample. New weapon mechanics added
after this baseline require their own follow-up balance sample.
