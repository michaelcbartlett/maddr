[CmdletBinding()]
param(
    [string]$GodotBinary = $env:GODOT_PATH,
    [switch]$Screenshots
)

$ErrorActionPreference = 'Stop'
if (-not $GodotBinary) {
    $godotCommand = Get-Command godot, godot4, godot_console -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($godotCommand) { $GodotBinary = $godotCommand.Source }
}
if (-not $GodotBinary) {
    $toolsDirectory = Join-Path $env:USERPROFILE 'Tools/Godot'
    $installedGodot = Get-ChildItem -LiteralPath $toolsDirectory -Recurse -Filter '*console.exe' -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1
    if ($installedGodot) { $GodotBinary = $installedGodot.FullName }
}
if (-not $GodotBinary -or -not (Test-Path -LiteralPath $GodotBinary -PathType Leaf)) {
    throw 'Supply -GodotBinary with a Godot 4.7 executable path, or set GODOT_PATH.'
}

$resultsDirectory = Join-Path $PSScriptRoot 'test-results'
New-Item -ItemType Directory -Force -Path $resultsDirectory | Out-Null
Set-Content -LiteralPath (Join-Path $resultsDirectory '.gdignore') -Value ''

function Invoke-GodotCheck([string]$Name, [string[]]$EngineArguments) {
    $logPath = Join-Path $resultsDirectory ($Name + '.log')
    $arguments = @('--path', $PSScriptRoot, '--audio-driver', 'Dummy', '--log-file', $logPath) + $EngineArguments
    & $GodotBinary @arguments
    if ($LASTEXITCODE -ne 0) { throw "$Name failed with exit code $LASTEXITCODE. See $logPath" }
    if (Select-String -LiteralPath $logPath -Pattern '^(SCRIPT ERROR:|ERROR:)' -Quiet) {
        throw "$Name reported an engine/runtime error. See $logPath"
    }
}

Invoke-GodotCheck 'import' @('--headless', '--editor', '--import', '--quit')
Invoke-GodotCheck 'topdown-refresh' @('--headless', '--script', 'res://game/tests/topdown_refresh_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'wave-supplies-medic' @('--headless', '--script', 'res://game/tests/wave_supply_medic_test.gd')
Invoke-GodotCheck 'bank-chapter' @('--headless', '--script', 'res://game/tests/bank_chapter_test.gd')
Invoke-GodotCheck 'campaign-bank-heist' @('--headless', '--script', 'res://game/tests/campaign_bank_heist_test.gd')
Invoke-GodotCheck 'finale-heists' @('--headless', '--script', 'res://game/tests/finale_heists_test.gd')
Invoke-GodotCheck 'city-corners' @('--headless', '--script', 'res://game/tests/city_corners_test.gd')
Invoke-GodotCheck 'site-heists' @('--headless', '--script', 'res://game/tests/site_heist_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'psychic-boss' @('--headless', '--script', 'res://game/tests/psychic_boss_test.gd')
Invoke-GodotCheck 'sandra-final' @('--headless', '--script', 'res://game/tests/sandra_final_test.gd')
Invoke-GodotCheck 'finale-chapter' @('--headless', '--script', 'res://game/tests/finale_chapter_test.gd')
Invoke-GodotCheck 'clay-rollout' @('--headless', '--script', 'res://game/tests/clay_rollout_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'wet-reflections' @('--headless', '--script', 'res://game/tests/wet_reflections_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'parked-vehicles' @('--headless', '--script', 'res://game/tests/parked_vehicle_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'city-districts-weather' @('--headless', '--script', 'res://game/tests/city_districts_test.gd')
if ($Screenshots) {
    Invoke-GodotCheck 'police-lenses' @('--script', 'res://game/tests/police_lens_alignment_test.gd', '--', '--render-check')
} else {
    Invoke-GodotCheck 'police-lenses' @('--headless', '--script', 'res://game/tests/police_lens_alignment_test.gd')
}
Invoke-GodotCheck 'streetlight-collision' @('--headless', '--script', 'res://game/tests/streetlight_collision_test.gd', '--', '--character-studio')
if ($Screenshots) {
    Invoke-GodotCheck 'character-ground' @('--script', 'res://game/tests/character_ground_test.gd', '--', '--character-studio', '--render-check')
} else {
    Invoke-GodotCheck 'character-ground' @('--headless', '--script', 'res://game/tests/character_ground_test.gd', '--', '--character-studio')
}
if ($Screenshots) {
    Invoke-GodotCheck 'police-lighting' @('--script', 'res://game/tests/police_lighting_test.gd', '--', '--character-studio')
}
Invoke-GodotCheck 'character' @('--headless', '--script', 'res://character/tests/art_test.gd')
Invoke-GodotCheck 'movement-lean' @('--headless', '--script', 'res://game/tests/movement_lean_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'arena' @('--headless', '--script', 'res://game/tests/arena_test.gd')
Invoke-GodotCheck 'selling' @('--headless', '--script', 'res://game/tests/sell_test.gd')
Invoke-GodotCheck 'part-swaps' @('--headless', '--script', 'res://game/tests/swap_test.gd')
Invoke-GodotCheck 'unlocks' @('--headless', '--script', 'res://game/tests/unlocks_test.gd')
Invoke-GodotCheck 'blueprints' @('--headless', '--script', 'res://game/tests/blueprints_test.gd')
Invoke-GodotCheck 'luck' @('--headless', '--script', 'res://game/tests/luck_test.gd')
Invoke-GodotCheck 'luck-ui' @('--headless', '--script', 'res://game/tests/luck_ui_test.gd')
Invoke-GodotCheck 'fresh-run-progression' @('--headless', '--script', 'res://game/tests/fresh_run_progression_test.gd')
Invoke-GodotCheck 'doctor-research' @('--headless', '--script', 'res://game/tests/doctor_research_test.gd')
Invoke-GodotCheck 'train-heist' @('--headless', '--script', 'res://game/tests/heist_test.gd')
Invoke-GodotCheck 'bank-robbery' @('--headless', '--script', 'res://game/tests/bank_test.gd')
Invoke-GodotCheck 'combat-rules' @('--headless', '--script', 'res://game/tests/combat_rules_test.gd')
Invoke-GodotCheck 'ironclad-punch' @('--headless', '--script', 'res://game/tests/ironclad_punch_test.gd')
Invoke-GodotCheck 'melee' @('--headless', '--script', 'res://game/tests/melee_test.gd')
Invoke-GodotCheck 'bionic-arm' @('--headless', '--script', 'res://game/tests/bionic_arm_test.gd')
Invoke-GodotCheck 'weapon-actions' @('--headless', '--script', 'res://game/tests/weapon_actions_test.gd')
Invoke-GodotCheck 'controller-ui' @('--headless', '--script', 'res://game/tests/controller_ui_test.gd')
Invoke-GodotCheck 'menu-nav' @('--headless', '--script', 'res://game/tests/menu_nav_test.gd')
Invoke-GodotCheck 'settings-controls' @('--headless', '--script', 'res://game/tests/settings_controls_test.gd')
Invoke-GodotCheck 'demo-ui' @('--headless', '--script', 'res://game/tests/demo_ui_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'game-menu-polish' @('--headless', '--script', 'res://game/tests/game_menu_polish_test.gd')
Invoke-GodotCheck 'grenade-upgrades' @('--headless', '--script', 'res://game/tests/grenade_upgrade_test.gd')
Invoke-GodotCheck 'game-select' @('--headless', '--script', 'res://game/tests/game_select_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'save-menu' @('--headless', '--script', 'res://game/tests/save_menu_test.gd')
Invoke-GodotCheck 'arena-progression' @('--headless', '--script', 'res://game/tests/arena_progression_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'expanded-roster' @('--headless', '--script', 'res://game/tests/expanded_roster_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'witch-boss' @('--headless', '--script', 'res://game/tests/witch_boss_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'mobility-status' @('--headless', '--script', 'res://game/tests/mobility_status_test.gd')
Invoke-GodotCheck 'continue' @('--headless', '--script', 'res://game/tests/continue_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'opening-mission' @('--headless', '--script', 'res://game/tests/opening_mission_test.gd', '--', '--character-studio', '--mission', '--wave', '1')
Invoke-GodotCheck 'opening-gore' @('--headless', '--script', 'res://game/tests/opening_gore_test.gd', '--', '--character-studio', '--mission')
Invoke-GodotCheck 'teleport-arrival' @('--headless', '--script', 'res://game/tests/teleport_arrival_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'ebola' @('--headless', '--script', 'res://game/tests/ebola_test.gd')
Invoke-GodotCheck 'shrink-ray' @('--headless', '--script', 'res://game/tests/shrink_test.gd')
Invoke-GodotCheck 'combat-feedback' @('--headless', '--script', 'res://game/tests/combat_feedback_test.gd')
Invoke-GodotCheck 'freeze-ray' @('--headless', '--script', 'res://game/tests/freeze_test.gd')
Invoke-GodotCheck 'loot' @('--headless', '--script', 'res://game/tests/loot_test.gd')
Invoke-GodotCheck 'intel' @('--headless', '--script', 'res://game/tests/intel_test.gd')
Invoke-GodotCheck 'intel-funding' @('--headless', '--script', 'res://game/tests/intel_funding_test.gd')
Invoke-GodotCheck 'depot-bans' @('--headless', '--script', 'res://game/tests/depot_ban_test.gd')
if ($Screenshots) {
    Invoke-GodotCheck 'rival-scientist' @('--rendering-method', 'gl_compatibility', '--script', 'res://game/tests/rival_scientist_test.gd', '--', '--screenshots')
} else {
    Invoke-GodotCheck 'rival-scientist' @('--headless', '--script', 'res://game/tests/rival_scientist_test.gd')
}
if ($Screenshots) {
    Invoke-GodotCheck 'viper' @('--rendering-method', 'gl_compatibility', '--script', 'res://game/tests/viper_test.gd', '--', '--screenshots')
} else {
    Invoke-GodotCheck 'viper' @('--headless', '--script', 'res://game/tests/viper_test.gd')
}
if ($Screenshots) {
    Invoke-GodotCheck 'reinforcements' @('--rendering-method', 'gl_compatibility', '--script', 'res://game/tests/reinforcements_test.gd', '--', '--screenshots')
} else {
    Invoke-GodotCheck 'reinforcements' @('--headless', '--script', 'res://game/tests/reinforcements_test.gd')
}
if ($Screenshots) {
    Invoke-GodotCheck 'grapple' @('--rendering-method', 'gl_compatibility', '--script', 'res://game/tests/grapple_test.gd', '--', '--screenshots')
} else {
    Invoke-GodotCheck 'grapple' @('--headless', '--script', 'res://game/tests/grapple_test.gd')
}
Invoke-GodotCheck 'cop-edited-art' @('--headless', '--script', 'res://enemies/tests/cop_edited_art_test.gd')
Invoke-GodotCheck 'cop-locomotion' @('--headless', '--script', 'res://enemies/tests/cop_locomotion_test.gd')
Invoke-GodotCheck 'scientist-gear' @('--headless', '--script', 'res://character/tests/scientist_gear_test.gd')
Invoke-GodotCheck 'aim-difficulty' @('--headless', '--script', 'res://game/tests/aim_difficulty_test.gd')
Invoke-GodotCheck 'hitbox' @('--headless', '--script', 'res://game/tests/hitbox_test.gd')
Invoke-GodotCheck 'shove' @('--headless', '--script', 'res://game/tests/shove_test.gd')
Invoke-GodotCheck 'radial-shove' @('--headless', '--script', 'res://game/tests/radial_shove_test.gd')
Invoke-GodotCheck 'parry-guard-ammo' @('--headless', '--script', 'res://game/tests/parry_guard_test.gd')
Invoke-GodotCheck 'reactions' @('--headless', '--script', 'res://game/tests/reaction_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'detective' @('--headless', '--script', 'res://game/tests/detective_test.gd')
Invoke-GodotCheck 'phase-dash' @('--headless', '--script', 'res://game/tests/phase_dash_test.gd', '--', '--character-studio')
Invoke-GodotCheck 'cop-strike' @('--headless', '--script', 'res://game/tests/cop_strike_test.gd')
Invoke-GodotCheck 'hit-protection' @('--headless', '--script', 'res://game/tests/hit_protection_test.gd')
Invoke-GodotCheck 'edited-art' @('--headless', '--script', 'res://enemies/tests/edited_art_test.gd')
if ($Screenshots) {
    Invoke-GodotCheck 'enemies' @('--rendering-method', 'gl_compatibility', '--script', 'res://enemies/tests/enemy_art_test.gd', '--', '--screenshots')
} else {
    Invoke-GodotCheck 'enemies' @('--headless', '--script', 'res://enemies/tests/enemy_art_test.gd')
}
Invoke-GodotCheck 'capacitor-choices' @('--headless', '--script', 'res://game/tests/capacitor_choices_test.gd')
if ($Screenshots) {
    Invoke-GodotCheck 'capacitor' @('--rendering-method', 'gl_compatibility', '--script', 'res://game/tests/capacitor_test.gd', '--', '--screenshots')
} else {
    Invoke-GodotCheck 'capacitor' @('--headless', '--script', 'res://game/tests/capacitor_test.gd')
}
if ($Screenshots) {
    Invoke-GodotCheck 'gun-effects' @('--rendering-method', 'gl_compatibility', '--script', 'res://game/tests/effects_test.gd', '--', '--screenshots')
    Invoke-GodotCheck 'gameplay' @('--rendering-method', 'gl_compatibility', '--script', 'res://game/tests/port_test.gd', '--', '--screenshots')
} else {
    Invoke-GodotCheck 'gun-effects' @('--headless', '--script', 'res://game/tests/effects_test.gd')
    Invoke-GodotCheck 'gameplay' @('--headless', '--script', 'res://game/tests/port_test.gd')
}
Invoke-GodotCheck 'clone-lab' @('--headless', '--script', 'res://game/tests/clone_lab_test.gd')
Invoke-GodotCheck 'disguise' @('--headless', '--script', 'res://game/tests/disguise_test.gd')
Invoke-GodotCheck 'ready-roster' @('--headless', '--script', 'res://game/tests/ready_roster_test.gd')
Invoke-GodotCheck 'shield-charger' @('--headless', '--script', 'res://game/tests/shield_charger_test.gd')
Invoke-GodotCheck 'enemy-spawn-spacing' @('--headless', '--script', 'res://game/tests/enemy_spawn_spacing_test.gd')
Invoke-GodotCheck 'hit-sounds' @('--headless', '--script', 'res://game/tests/hit_sound_test.gd')
Invoke-GodotCheck 'surge-fire' @('--headless', '--script', 'res://game/tests/surge_fire_test.gd')
Invoke-GodotCheck 'upgrade-death-rules' @('--headless', '--script', 'res://game/tests/upgrade_death_rules_test.gd')
Invoke-GodotCheck 'ironclad-arrival' @('--headless', '--script', 'res://game/tests/ironclad_arrival_test.gd')
Write-Host 'Godot port checks passed.'
