#!/usr/bin/env bash
# Build the recorder image straight into k3s's containerd (no registry).
#
#   ./recorder/build.sh            # -> voice-bench:current, what k3s/voice-bench.yaml runs
#
# fleet rebuilds and redeploys it itself when recorder/ or bench/ changes, when it has
# fixable CVEs, and weekly for its base's OS packages (fleet.hyde.ca/* on the
# Deployment): fleet-deploy runs this with IMPORT=1 TAG=current
# IMAGE=voice-bench NO_CACHE=1. nerdctl builds into the store kubelet reads, so
# IMPORT has nothing to do. By hand, set NO_CACHE=1 for security updates: a
# cached apt-get upgrade layer keeps the old packages.
# After a rebuild by hand: kubectl rollout restart deployment/voice-bench
set -euo pipefail
cd "$(dirname "$0")/.."

TAG="${TAG:-current}"
IMAGE="${IMAGE:-voice-bench}"
IMAGE="${IMAGE#docker.io/library/}"
if [[ -z "${NERDCTL:-}" ]]; then
    if [[ $EUID -eq 0 ]]; then
        NERDCTL="nerdctl --address /run/k3s/containerd/containerd.sock --namespace k8s.io"
    else
        NERDCTL="sudo -n $HOME/.local/bin/nerdctl-k3s"
    fi
fi

# Provenance: the commit this was built from. A dirty tree is marked, not hidden.
REV="$(git rev-parse HEAD)"
DIRTY=""; [[ -z "$(git status --porcelain recorder bench)" ]] || DIRTY="-dirty"

$NERDCTL build ${NO_CACHE:+--no-cache} \
  --label "org.opencontainers.image.revision=${REV}${DIRTY}" \
  --label "org.opencontainers.image.source=https://github.com/jeks313/voice-bridge" \
  -f recorder/Dockerfile -t "${IMAGE}:${TAG}" .

sudo -n k3s ctr --namespace k8s.io images ls -q | grep -Fx "docker.io/library/${IMAGE}:${TAG}" \
  || { echo "build reported success but ${IMAGE}:${TAG} is not in k3s containerd" >&2; exit 1; }
# Pinned, or kubelet's image GC can delete it while nothing runs it, and
# nothing can pull it back: it exists only on this node. book-recs lost its
# image that way on 2026-12-20. Every import drops the label, so set it each build.
sudo -n k3s ctr --namespace k8s.io images label "docker.io/library/${IMAGE}:${TAG}" io.cri-containerd.pinned=pinned >/dev/null
echo "Built ${IMAGE}:${TAG} (revision ${REV:0:12}${DIRTY})"
