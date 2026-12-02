#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
docker build -f debug/Dockerfile -t hello-kdebug .
docker rm -f hello-debug >/dev/null 2>&1 || true
exec docker run --name hello-debug --rm -it -p 1234:1234 \
	-v "$PWD/module:/src/module" \
	-v "$PWD/include:/src/include" \
	-v "$PWD/userspace:/src/userspace" \
	hello-kdebug
