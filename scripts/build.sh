#!/usr/bin/env bash
# Build omp-claude-bridge into a self-contained dist/index.js.
#
# omp's legacy-pi-compat loader rewrites bare imports via Bun.resolveSync,
# which trips a bun bug on @oh-my-pi packages that use `main: "./src/index.ts"`.
# We sidestep this by:
#   1. bundling all deps with `bun build` (externalising @oh-my-pi/*)
#   2. rewriting `from "..."` to `from "node:..."` for node builtins
#   3. rewriting `@oh-my-pi/<pkg>` to the absolute path of its bun-global install
#      (absolute paths bypass the resolver in legacy-pi-compat)

set -euo pipefail

cd "$(dirname "$0")/.."

# Locate bun-global @oh-my-pi packages.
BUN_GLOBAL_PKGS="${BUN_INSTALL:-$HOME/.bun}/install/global/node_modules"
for pkg in pi-ai pi-coding-agent pi-tui; do
  if [ ! -f "$BUN_GLOBAL_PKGS/@oh-my-pi/$pkg/src/index.ts" ]; then
    echo "error: $BUN_GLOBAL_PKGS/@oh-my-pi/$pkg/src/index.ts not found" >&2
    echo "       run: bun install -g @oh-my-pi/pi-coding-agent" >&2
    exit 1
  fi
done

echo "[1/4] bun install (peer deps for build)"
bun install >/dev/null

echo "[2/4] bun build"
bun build src/index.ts \
  --outdir dist \
  --target=node \
  --format=esm \
  --external '@oh-my-pi/pi-ai' \
  --external '@oh-my-pi/pi-coding-agent' \
  --external '@oh-my-pi/pi-tui' \
  --external '@oh-my-pi/pi-natives' \
  --external '@oh-my-pi/pi-agent-core' \
  --external '@oh-my-pi/omp-stats' \
  --external '@oh-my-pi/pi-utils'

echo "[3/4] post-process dist/index.js"
BUN_GLOBAL_PKGS="$BUN_GLOBAL_PKGS" python3 - <<'PY'
import os, pathlib, re

p = pathlib.Path("dist/index.js")
s = p.read_text()

# 1) node builtins → node: prefix
mods = ["fs", "fs/promises", "path", "os", "crypto", "child_process",
        "events", "util", "url", "module", "process", "readline",
        "stream", "http", "https", "net", "tls", "zlib", "buffer",
        "querystring", "assert", "tty", "worker_threads"]
for m in mods:
    s = re.sub(rf'from\s*(["\'])({re.escape(m)})\1',
               rf'from \1node:\2\1', s)

# 2) @oh-my-pi/* → absolute path (bypass legacy-pi-compat resolver)
root = os.environ["BUN_GLOBAL_PKGS"]
for name in ("pi-ai", "pi-coding-agent", "pi-tui"):
    src = f"@oh-my-pi/{name}"
    dst = f"{root}/@oh-my-pi/{name}/src/index.ts"
    s = s.replace(f'"{src}"', f'"{dst}"').replace(f"'{src}'", f"'{dst}'")

p.write_text(s)
print(f"  bundled with @oh-my-pi/* paths -> {root}")
PY

echo "[4/4] cleanup build-only node_modules"
rm -rf node_modules bun.lock

echo "done: dist/index.js ($(wc -c < dist/index.js) bytes)"
