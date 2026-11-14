param(
	[string]$Godot = "C:\Program Files\GoDot\Godot_v4.7.2-stable_win64_console.exe",
	[string]$OutDir = "build\web"
)

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $project $OutDir
$zip = Join-Path $project "build\SLOW_ME_DOWN_web.zip"
$hashFile = Join-Path $project "build\SHA256SUMS_web.txt"

if (-not (Test-Path $Godot)) {
	throw "Godot executable not found: $Godot"
}
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
if (Test-Path $zip) { Remove-Item $zip -Force }

& $Godot --headless --path $project --export-release "Web" (Join-Path $outDir "index.html")
if ($LASTEXITCODE -ne 0) {
	throw "Godot Web export failed (exit $LASTEXITCODE). Install the Godot 4.7.2 export templates first."
}
if (-not (Test-Path (Join-Path $outDir "index.html"))) {
	throw "Web export did not produce index.html."
}

# Godot may leave editor-only .import sidecars in the export folder after a
# scan. They are not part of the playable web build.
Get-ChildItem $outDir -Filter "*.import" -File -ErrorAction SilentlyContinue | Remove-Item -Force

# itch.io expects index.html at the archive root, not inside a folder.
Compress-Archive -Path (Join-Path $outDir "*") -DestinationPath $zip -Force
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
"$hash  SLOW_ME_DOWN_web.zip" | Set-Content $hashFile -Encoding ascii

Write-Host ""
Write-Host "Web export complete:" -ForegroundColor Green
Write-Host "  Folder: $outDir"
Write-Host "  ZIP:    $zip"
Write-Host "  SHA:    $hashFile"
Write-Host ""
Write-Host "On itch.io choose 'HTML' as the project kind, upload the ZIP, and enable 'This file will be played in the browser'."
