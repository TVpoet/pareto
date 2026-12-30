$ErrorActionPreference = "Stop"

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$MoonCmd = Get-Command moon -ErrorAction SilentlyContinue
if ($null -ne $MoonCmd) {
  $MoonExe = $MoonCmd.Source
} else {
  $FallbackMoon = Join-Path $env:USERPROFILE ".moon\bin\moon.exe"
  if (Test-Path $FallbackMoon) {
    $MoonExe = $FallbackMoon
  } else {
    throw "Could not find moon executable on PATH or at $FallbackMoon"
  }
}

Write-Host "[build-web] Compiling cmd/studio_wasm for JS release target..."
& $MoonExe -C $RepoRoot build --target js --release cmd/studio_wasm
if ($LASTEXITCODE -ne 0) {
  throw "moon build failed with exit code $LASTEXITCODE"
}

$BuildDir = Join-Path $RepoRoot "_build\js\release\build\cmd\studio_wasm"
$SrcJs = Join-Path $BuildDir "studio_wasm.js"
$SrcMjs = Join-Path $BuildDir "studio_wasm.mjs"
$WebDir = Join-Path $RepoRoot "web"
$DestJs = Join-Path $WebDir "pareto_engine.js"

if (-not (Test-Path $WebDir)) {
  New-Item -ItemType Directory -Path $WebDir | Out-Null
}

if (Test-Path $SrcJs) {
  Copy-Item -Path $SrcJs -Destination $DestJs -Force
} elseif (Test-Path $SrcMjs) {
  Copy-Item -Path $SrcMjs -Destination $DestJs -Force
} else {
  if (Test-Path $BuildDir) {
    Get-ChildItem -Path $BuildDir | Format-Table Name, Length
  }
  throw "Compiled JS artifact not found at $SrcJs or $SrcMjs"
}

$FileInfo = Get-Item -Path $DestJs
Write-Host "[build-web] Ready: $DestJs ($($FileInfo.Length) bytes)"
