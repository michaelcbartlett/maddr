param(
    [string]$GodotPath = $env:GODOT_PATH,
    [switch]$FinishOnly,
    [switch]$HookCut
)

$ErrorActionPreference = 'Stop'
$shortsRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$shortsWork = Join-Path $shortsRoot $(if ($HookCut) { '.local/youtube-shorts-hook' } else { '.local/youtube-shorts' })
$shortsProject = Join-Path $shortsRoot 'godot'
$shortsCapture = Join-Path $shortsWork 'gameplay.avi'
$shortsOutputName = if ($HookCut) { 'The-Diabolical-Doctor-Shorts-30s-Effects-First-No-Text.mp4' } else { 'The-Diabolical-Doctor-Shorts-30s-Vertical-No-Text.mp4' }
$shortsOutput = Join-Path $shortsProject "build/trailer/$shortsOutputName"
New-Item -ItemType Directory -Path $shortsWork -Force | Out-Null

if (-not $FinishOnly) {
    if (-not $GodotPath) {
        $GodotPath = Join-Path $env:USERPROFILE 'Tools/Godot/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
    }
    if (-not (Test-Path -LiteralPath $GodotPath)) { throw "Godot executable not found: $GodotPath" }
    $shortsLog = Join-Path $shortsWork 'render.log'
    $shortsErrors = Join-Path $shortsWork 'render-errors.log'
    $shortsDirector = if ($HookCut) { 'youtube_hook_capture.gd' } else { 'youtube_shorts_capture.gd' }
    $shortsArguments = '--path "{0}" --resolution 1080x1920 --fixed-fps 30 --quit-after 1050 --write-movie "{1}" --script res://tools/trailer/{2} -- --character-studio' -f $shortsProject, $shortsCapture, $shortsDirector
    Write-Host 'Capturing 30 seconds of native vertical gameplay at 1080 x 1920...'
    # Movie Maker fixes its dimensions before the director's setup runs.
    # Set the initial project viewport too, then restore the exact original file.
    $shortsOverride = Join-Path $shortsProject 'override.cfg'
    $shortsHadOverride = Test-Path -LiteralPath $shortsOverride
    $shortsOriginalBytes = if ($shortsHadOverride) { [System.IO.File]::ReadAllBytes($shortsOverride) } else { $null }
    $shortsExistingText = if ($shortsHadOverride) { [System.IO.File]::ReadAllText($shortsOverride) } else { '' }
    $shortsOtherSettings = [regex]::Replace($shortsExistingText, '(?ms)^\[display\]\r?\n.*?(?=^\[|\z)', '')
    $shortsDisplaySettings = @'
[display]
window/size/viewport_width=1080
window/size/viewport_height=1920
window/size/window_width_override=1080
window/size/window_height_override=1920
window/stretch/mode="viewport"
'@
    try {
        [System.IO.File]::WriteAllText($shortsOverride, $shortsOtherSettings + "`n" + $shortsDisplaySettings, [System.Text.UTF8Encoding]::new($false))
        $shortsProcess = Start-Process -FilePath $GodotPath -ArgumentList $shortsArguments -WorkingDirectory $shortsProject -WindowStyle Hidden -RedirectStandardOutput $shortsLog -RedirectStandardError $shortsErrors -PassThru
        $shortsProcess.WaitForExit()
    }
    finally {
        if ($shortsHadOverride) { [System.IO.File]::WriteAllBytes($shortsOverride, $shortsOriginalBytes) }
        else { Remove-Item -LiteralPath $shortsOverride -ErrorAction SilentlyContinue }
    }
    if ($shortsProcess.ExitCode -ne 0) { throw "Capture failed. See $shortsErrors" }
    if ((Get-Content -LiteralPath $shortsErrors -Raw) -match 'SCRIPT ERROR:|Parse Error:') { throw "Director reported a script error. See $shortsErrors" }
    if (-not (Select-String -LiteralPath $shortsLog -Pattern 'YOUTUBE CAPTURE COMPLETE' -Quiet)) { throw "Capture did not finish. See $shortsLog" }
}

Write-Host 'Finishing the text-free Short with music and sound effects...'
& python (Join-Path $PSScriptRoot 'finish_shorts.py') --input $shortsCapture --output $shortsOutput
if ($LASTEXITCODE -ne 0) { throw 'Shorts export failed.' }
