#!/usr/bin/env bash
# Encode captured gameplay frames and push everything under ./evidence to the evidence branch.
# usage: publish-evidence.sh <source sha> <run url>   (run from the folder that contains ./evidence)
set -euo pipefail
command -v ffmpeg >/dev/null || { sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null; }
for d in evidence/*/*/video-frames; do
  [ -f "$d/frames.json" ] || continue
  ( cd "$d"
    node -e '
      const {frames}=require("./frames.json"); const lines=[];
      frames.forEach(([f,t],i)=>{ lines.push(`file ${f}`); const next=frames[i+1]; lines.push(`duration ${next?Math.max(0.001,next[1]-t).toFixed(4):0.5}`); });
      lines.push(`file ${frames.at(-1)[0]}`); require("fs").writeFileSync("list.txt", lines.join("\n"));'
    ffmpeg -loglevel error -y -f concat -safe 0 -i list.txt \
      -vf "fps=30,scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2,format=yuv420p" \
      -c:v libx264 -preset slow -crf 18 ../gameplay-capture.mp4
    cp frames.json ../gameplay-frames.json
    ffprobe -v error -show_entries stream=width,height,nb_frames -of csv=p=0 ../gameplay-capture.mp4 )
  rm -rf "$d"
done
cd evidence
printf '# Cozy Days desktop CI evidence\nSource: %s\nRun: %s\nBuilds are in the run artifacts, not here.\n' "$1" "$2" > README.md
git init -q -b evidence && git add -A
git -c user.name="github-actions" -c user.email="github-actions@users.noreply.github.com" commit -qm "Cozy Days desktop evidence for ${1:0:7}"
git push -f "https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" evidence:claude/cozy-days-steam-evidence
