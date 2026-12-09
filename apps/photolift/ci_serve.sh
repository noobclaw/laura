#!/bin/bash
# Serves the published model packs (and a test portrait) on 127.0.0.1:8765
# for integration_test/packs_test.dart. The simulator shares the host's
# loopback, so the app downloads through exactly the code path users get.
set -euo pipefail
SRV="$RUNNER_TEMP/srv"
mkdir -p "$SRV/test"
gh release download "${PACKS_RELEASE:-pixellift-packs-1}" -R "$GITHUB_REPOSITORY" -p 'pixellift-packs-v1.tar' -D "$RUNNER_TEMP"
tar -xf "$RUNNER_TEMP/pixellift-packs-v1.tar" -C "$SRV"
curl -fsSL --retry 3 -o "$SRV/test/face.png" https://raw.githubusercontent.com/TencentARC/GFPGAN/master/inputs/whole_imgs/10045.png \
  || curl -fsSL --retry 3 -o "$SRV/test/face.png" https://raw.githubusercontent.com/TencentARC/GFPGAN/master/inputs/cropped_faces/Adele_crop.png
find "$SRV" -maxdepth 6 | head -40
nohup python3 -m http.server 8765 --bind 127.0.0.1 --directory "$SRV" > "$RUNNER_TEMP/srv.log" 2>&1 &
# Python can take a few seconds to bind on a busy runner: wait up to 30 s.
for i in $(seq 1 30); do
  curl -fsS -o /dev/null -w "manifest %{http_code}\n" http://127.0.0.1:8765/pixellift/packs/v1/manifest.json && exit 0
  sleep 1
done
cat "$RUNNER_TEMP/srv.log"
exit 1
