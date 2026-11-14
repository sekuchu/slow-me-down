param(
	[Parameter(Mandatory = $true)]
	[string]$File,
	[string]$PfxPath = $env:SMD_SIGN_PFX,
	[string]$PfxPassword = $env:SMD_SIGN_PFX_PASSWORD,
	[string]$Thumbprint = $env:SMD_SIGN_THUMBPRINT,
	[string]$TimestampUrl = "http://timestamp.digicert.com",
	[string]$Signtool = $env:SMD_SIGNTOOL
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $File)) {
	throw "File to sign not found: $File"
}

function Find-Signtool {
	param([string]$Explicit)
	if ($Explicit -and (Test-Path $Explicit)) { return $Explicit }
	$cmd = Get-Command signtool.exe -ErrorAction SilentlyContinue
	if ($cmd) { return $cmd.Source }
	$roots = @(
		"${env:ProgramFiles(x86)}\Windows Kits\10\bin",
		"${env:ProgramFiles}\Windows Kits\10\bin"
	)
	$found = @()
	foreach ($root in $roots) {
		if (Test-Path $root) {
			$found += Get-ChildItem $root -Recurse -Filter signtool.exe -ErrorAction SilentlyContinue |
				Where-Object { $_.FullName -match '\\x64\\signtool\.exe$' }
		}
	}
	if ($found.Count -eq 0) {
		throw "signtool.exe was not found. Install the Windows SDK Signing Tools (Windows SDK -> Modify -> Windows SDK Signing Tools for Desktop Apps)."
	}
	return ($found | Sort-Object FullName -Descending | Select-Object -First 1).FullName
}

$signtoolPath = Find-Signtool -Explicit $Signtool
$signArgs = @("sign", "/fd", "SHA256", "/tr", $TimestampUrl, "/td", "SHA256")
$signArgs += @("/d", "SLOW ME DOWN")

if ($Thumbprint) {
	$signArgs += @("/sha1", $Thumbprint)
} elseif ($PfxPath) {
	if (-not (Test-Path $PfxPath)) {
		throw "PFX file not found: $PfxPath"
	}
	$signArgs += @("/f", $PfxPath)
	if ($PfxPassword) {
		$signArgs += @("/p", $PfxPassword)
	}
} else {
	throw "No signing identity. Set SMD_SIGN_PFX (+ SMD_SIGN_PFX_PASSWORD) or SMD_SIGN_THUMBPRINT, or pass -PfxPath / -Thumbprint."
}

$signArgs += $File
Write-Host "Signing $File ..." -ForegroundColor Cyan
& $signtoolPath @signArgs
if ($LASTEXITCODE -ne 0) {
	throw "signtool failed with exit code $LASTEXITCODE."
}

$signature = Get-AuthenticodeSignature $File
if ($signature.Status -ne "Valid") {
	throw "Signature verification failed: $($signature.Status) — $($signature.StatusMessage)"
}
Write-Host "Signature OK: $($signature.SignerCertificate.Subject)" -ForegroundColor Green
