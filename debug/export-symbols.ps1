$ErrorActionPreference = "Stop"
$dest = Join-Path $env:USERPROFILE "hello-debug"
New-Item -ItemType Directory -Force -Path (Join-Path $dest "scripts"), (Join-Path $dest "module") | Out-Null

$cid = (docker create hello-kdebug).Trim()
try {
	docker cp "${cid}:/usr/src/linux/vmlinux" (Join-Path $dest "vmlinux")
	docker cp "${cid}:/usr/src/linux/vmlinux-gdb.py" (Join-Path $dest "vmlinux-gdb.py")
	docker cp "${cid}:/usr/src/linux/scripts/gdb" (Join-Path $dest "scripts\gdb")
}
finally {
	docker rm $cid | Out-Null
}

$running = docker ps -q -f "name=^hello-debug$"
if ($running) {
	docker cp "hello-debug:/opt/debug/modbuild/module/hello.ko" (Join-Path $dest "module\hello.ko")
}

$drive = $dest.Substring(0, 1).ToLower()
$rest = $dest.Substring(2) -replace '\\', '/'
$wsl = "/mnt/$drive$rest"
Write-Host "Symbols: $dest"
Write-Host "WSL path: $wsl"
if (-not $running) {
	Write-Host "hello.ko is copied after QEMU is running: repeat this script"
}
