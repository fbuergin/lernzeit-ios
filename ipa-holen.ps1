# Lädt die neueste Lernzeit.ipa aus den GitHub Releases in diesen Ordner.
# Kein Login nötig (öffentliches Repository).
$ErrorActionPreference = 'Stop'
$repo = 'fbuergin/lernzeit-ios'
$ziel = Join-Path $PSScriptRoot 'Lernzeit.ipa'

$release = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'lernzeit-ipa-holen' }
$asset = $release.assets | Where-Object { $_.name -eq 'Lernzeit.ipa' } | Select-Object -First 1
if (-not $asset) { throw "Im neuesten Release ($($release.tag_name)) gibt es keine Lernzeit.ipa." }

Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $ziel -Headers @{ 'User-Agent' = 'lernzeit-ipa-holen' }
Write-Host "Geladen: $($release.name) -> $ziel ($([math]::Round((Get-Item $ziel).Length / 1MB, 1)) MB)"
