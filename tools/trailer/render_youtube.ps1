param(
    [string]$GodotPath = $env:GODOT_PATH,
    [switch]$FinishOnly,
    [switch]$ActionCut,
    [switch]$NoText
)

$ErrorActionPreference = 'Stop'
$trailerRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$trailerWork = Join-Path $trailerRoot $(if ($ActionCut) { '.local/youtube-trailer-action' } else { '.local/youtube-trailer' })
$trailerProject = Join-Path $trailerRoot 'godot'
$trailerCapture = Join-Path $trailerWork 'gameplay.avi'
New-Item -ItemType Directory -Path $trailerWork -Force | Out-Null

if (-not $FinishOnly) {
    if (-not $GodotPath) {
        $GodotPath = Join-Path $env:USERPROFILE 'Tools/Godot/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe'
    }
    if (-not (Test-Path -LiteralPath $GodotPath)) { throw "Godot executable not found: $GodotPath" }
    $trailerLog = Join-Path $trailerWork 'render.log'
    $trailerErrors = Join-Path $trailerWork 'render-errors.log'
    $trailerDirector = if ($ActionCut) { 'youtube_action_capture.gd' } else { 'youtube_capture.gd' }
    $trailerFrameCap = if ($ActionCut) { 2100 } else { 1800 }
    $trailerArguments = '--path "{0}" --resolution 1920x1080 --fixed-fps 30 --quit-after {1} --write-movie "{2}" --script res://tools/trailer/{3} -- --character-studio' -f $trailerProject, $trailerFrameCap, $trailerCapture, $trailerDirector
    Write-Host 'Capturing current gameplay at 1920 x 1080, 30 fps...'
    $trailerProcess = Start-Process -FilePath $GodotPath -ArgumentList $trailerArguments -WorkingDirectory $trailerProject -WindowStyle Hidden -RedirectStandardOutput $trailerLog -RedirectStandardError $trailerErrors -PassThru
    $trailerProcess.WaitForExit()
    if ($trailerProcess.ExitCode -ne 0) { throw "Capture failed. See $trailerErrors" }
    if ((Get-Content -LiteralPath $trailerErrors -Raw) -match 'SCRIPT ERROR:|Parse Error:') { throw "Director reported a script error. See $trailerErrors" }
    if (-not (Select-String -LiteralPath $trailerLog -Pattern 'YOUTUBE CAPTURE COMPLETE' -Quiet)) { throw "Capture did not finish. See $trailerLog" }
}

Write-Host 'Finishing the trailer with its soundtrack and sound effects...'
$trailerFinishArguments = @((Join-Path $PSScriptRoot 'finish_youtube.py'), '--input', $trailerCapture)
if ($ActionCut) { $trailerFinishArguments += '--gameplay-only' }
elseif ($NoText) { $trailerFinishArguments += '--no-text' }
& python @trailerFinishArguments
if ($LASTEXITCODE -ne 0) { throw 'Trailer finishing failed.' }
