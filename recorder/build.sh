#!/usr/bin/env bash
# Build the recorder image straight into k3s's containerd (no registry).
# For security updates run it with NO_CACHE=1: a cached apt-get upgrade layer
# keeps the old packages.
# After a rebuild: kubectl rollout restart deployment/voice-bench
set -euo pipefail
cd "$(dirname "$0")/.."
sudo -n "${NERDCTL:-$HOME/.local/bin/nerdctl-k3s}" build ${NO_CACHE:+--no-cache} \
  --label "org.opencontainers.image.source=https://github.com/jeks313/voice-bridge" \
  -f recorder/Dockerfile -t voice-bench:current .
echo "built voice-bench:current"
