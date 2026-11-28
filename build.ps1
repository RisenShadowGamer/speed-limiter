# Builds speed_limiter.zip from the mod folder (the zip's root = the mod folder's contents).
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$zip = Join-Path $root 'speed_limiter.zip'
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path (Join-Path $root 'mod\*') -DestinationPath $zip
Write-Host "Built speed_limiter.zip"
