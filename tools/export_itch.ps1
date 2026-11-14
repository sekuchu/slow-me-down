param(
	[string]$Godot = "C:\Program Files\GoDot\Godot_v4.7.2-stable_win64_console.exe",
	[switch]$AllowUnsigned
)

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $project "build\windows"
$exe = Join-Path $outDir "SLOW_ME_DOWN.exe"
$zip = Join-Path $project "build\SLOW_ME_DOWN_windows.zip"
$hashFile = Join-Path $project "build\SHA256SUMS.txt"

if (-not (Test-Path $Godot)) {
	throw "Godot executable not found: $Godot"
}
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
if (Test-Path $exe) { Remove-Item $exe -Force }
if (Test-Path $zip) { Remove-Item $zip -Force }

& $Godot --headless --path $project --export-release "Windows Desktop" $exe
if ($LASTEXITCODE -ne 0) {
	throw "Godot export failed (exit $LASTEXITCODE). Install the Godot 4.7.2 export templates first: Editor > Manage Export Templates."
}

# Sign the executable BEFORE zipping it. The ZIP itself cannot carry an
# Authenticode signature; SmartScreen evaluates the EXE inside it.
$signingConfigured = $env:SMD_SIGN_PFX -or $env:SMD_SIGN_THUMBPRINT
if ($signingConfigured) {
	& (Join-Path $PSScriptRoot "sign_windows.ps1") -File $exe
	if ($LASTEXITCODE -ne 0) {
		throw "Code signing failed. The build was not packaged."
	}
} elseif (-not $AllowUnsigned) {
	Write-Warning "No code-signing identity configured. Windows SmartScreen will flag this build as an unrecognized app."
	Write-Warning "Set SMD_SIGN_PFX + SMD_SIGN_PFX_PASSWORD (or SMD_SIGN_THUMBPRINT), then run this script again."
	Write-Warning "To intentionally create a test-only unsigned ZIP, pass -AllowUnsigned."
	throw "Refusing to package an unsigned public release."
}

$signature = Get-AuthenticodeSignature $exe
Compress-Archive -Path (Join-Path $outDir "*") -DestinationPath $zip -Force
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
"$hash  SLOW_ME_DOWN_windows.zip" | Set-Content $hashFile -Encoding ascii

Write-Host ""
Write-Host "Export complete:" -ForegroundColor Green
Write-Host "  EXE:  $exe"
Write-Host "  ZIP:  $zip"
Write-Host "  SHA:  $hashFile"
Write-Host "  Sign: $($signature.Status)"
Write-Host ""
if ($signature.Status -eq "Valid") {
	Write-Host "Upload the signed ZIP to itch.io as a Windows project." -ForegroundColor Green
} else {
	Write-Host "This is an UNSIGNED test build. Do not publish it if you want to avoid SmartScreen warnings." -ForegroundColor Yellow
}
Write-Host "Set the launch executable to SLOW_ME_DOWN.exe and enable 'This file will be launched on play'."
