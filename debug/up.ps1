$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

docker build -f debug/Dockerfile -t hello-kdebug .
docker rm -f hello-debug 2>$null | Out-Null
docker run --name hello-debug --rm -it -p 1234:1234 `
	-v "${root}/module:/src/module" `
	-v "${root}/include:/src/include" `
	-v "${root}/userspace:/src/userspace" `
	hello-kdebug
