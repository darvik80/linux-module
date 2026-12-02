$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

$running = docker ps -q -f "name=^hello-debug$"
if (-not $running) {
	Write-Error "hello-debug is not running. Start it with debug\up.ps1"
}

docker cp (Join-Path $PSScriptRoot "rebuild-module.sh") "hello-debug:/opt/debug/rebuild-module.sh"
docker exec hello-debug bash /opt/debug/rebuild-module.sh

$destDir = Join-Path $env:USERPROFILE "hello-debug\module"
New-Item -ItemType Directory -Force -Path $destDir | Out-Null
docker cp "hello-debug:/opt/debug/share/hello.ko" (Join-Path $destDir "hello.ko")

Write-Host "gdb will read $destDir\hello.ko"
Write-Host "In the guest: rmmod hello"
Write-Host "In the guest: insmod /mnt/hello.ko"
