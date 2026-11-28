#!/usr/bin/env bash
# Called by .github/workflows/build-ios.yml before `flutter pub get` (Claude, 2026-11-28).
# 1) Rebuild the web game from source (apps/cozy-days) so the package matches the committed source, then run its
#    tests; a failing test stops the build. pnpm 10.28 matches the workspace file (allowBuilds) and README.
# 2) Copy only the files the game loads at runtime into assets/www.
# 3) List every asset folder in pubspec.yaml (Flutter asset folders are not recursive).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="$HERE/../cozy-days"

echo "== web build"
if [ "${SKIP_WEB_BUILD:-}" != "1" ]; then ( cd "$GAME" && npx --yes pnpm@10.28.0 install --frozen-lockfile --ignore-scripts && node web/build.mjs && node --test test/*.test.js ); fi

echo "== copy runtime files"
rm -rf "$HERE/assets/www" && mkdir -p "$HERE/assets/www"
node -e '
  const fs = require("fs"), path = require("path");
  const [src, dst] = process.argv.slice(1);
  const skip = new Set(["node_modules", "qa", "test", "verification", "release", "src", "web", "tools", "lab.html",
    "presentation/american-v1/source", "presentation/american-v1/revisions", "presentation/american-v1/prompts",
    "build/metafile.json", "package.json", "pnpm-lock.yaml", "pnpm-workspace.yaml", ".gitignore"]);
  const walk = rel => {
    for (const e of fs.readdirSync(path.join(src, rel), { withFileTypes: true })) {
      const r = rel ? rel + "/" + e.name : e.name;
      if (skip.has(r) || skip.has(e.name) && !r.includes("/") || e.name.endsWith(".md")) continue;
      if (e.isDirectory()) { fs.mkdirSync(path.join(dst, r), { recursive: true }); walk(r); }
      else fs.copyFileSync(path.join(src, r), path.join(dst, r));
    }
  };
  walk("");
' "$GAME" "$HERE/assets/www"
test -f "$HERE/assets/www/index.html"
grep -o 'build/game-[A-Z0-9]*\.js' "$HERE/assets/www/index.html"
du -sh "$HERE/assets/www"

echo "== pubspec asset folders"
LIST=$(cd "$HERE" && find assets/www -type d | sort | sed 's|$|/|; s|^|    - |')
node -e '
  const fs = require("fs"), p = process.argv[1];
  const t = fs.readFileSync(p, "utf8");
  const a = t.indexOf("    # WWW_ASSETS_BEGIN\n"), b = t.indexOf("    # WWW_ASSETS_END");
  if (a < 0 || b < 0) throw new Error("pubspec markers missing");
  fs.writeFileSync(p, t.slice(0, a) + "    # WWW_ASSETS_BEGIN\n" + process.argv[2] + "\n" + t.slice(b));
' "$HERE/pubspec.yaml" "$LIST"
grep -c 'assets/www' "$HERE/pubspec.yaml"
