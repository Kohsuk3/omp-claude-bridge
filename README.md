# omp-claude-bridge

[![Original](https://img.shields.io/badge/fork%20of-pi--claude--bridge-blue)](https://github.com/elidickinson/pi-claude-bridge)

OMP ([oh-my-pi](https://github.com/can1357/oh-my-pi)) port of [`pi-claude-bridge`](https://github.com/elidickinson/pi-claude-bridge) by Eli Dickinson.

Uses Claude Code (via [Agent SDK](https://github.com/anthropics/claude-agent-sdk-typescript)) as a model provider in omp, and provides an `AskClaude` tool for delegating tasks to Claude.

1. **Provider** — Use Opus/Sonnet/Haiku as models in omp, with tool calls flowing through omp's TUI. Routes through your **Claude Max/Pro subscription**.
2. **AskClaude tool** — Delegate tasks/questions to Claude Code from other providers.

## Why a fork?

omp [renamed several packages](https://github.com/can1357/oh-my-pi/blob/main/packages/coding-agent/src/extensibility/plugins/legacy-pi-compat.ts) and changed API surface from the upstream pi-mono (`@mariozechner/*` → `@oh-my-pi/*`, `getModels` → `getBundledModels`). omp ships a legacy compat shim, but it can't fully run pi-claude-bridge because:

1. omp's `loadLegacyPiModule` rewrites bare imports via `Bun.resolveSync`, which trips a bun bug on `@oh-my-pi/*` packages that declare `main: "./src/index.ts"`.
2. Native module duplication (`@oh-my-pi/pi-natives`) causes segfaults if both omp's global and the plugin host have a copy.

This fork sidesteps both via a pre-built bundle with absolute paths baked in.

## Install

Requires [bun](https://bun.sh) ≥ 1.3.7 and omp installed via `bun install -g @oh-my-pi/pi-coding-agent`.

```bash
git clone https://github.com/Kohsuk3/omp-claude-bridge.git
cd omp-claude-bridge
./scripts/build.sh
cd ~/.omp/plugins
npm install /path/to/omp-claude-bridge
```

The build script:
1. installs build-time deps
2. bundles all runtime deps into `dist/index.js` (`@oh-my-pi/*` are externalised)
3. rewrites bare imports to `node:` prefix and `@oh-my-pi/*` to absolute paths
4. cleans up the build's `node_modules`

The absolute path rewriting is the load-bearing trick: it makes legacy-pi-compat's `shouldPreserveImportSpecifier` short-circuit, bypassing the bun resolver bug.

## Configuration

Config: `~/.omp/agent/claude-bridge.json` (global) or `.omp/claude-bridge.json` (project; merged over global).

```json
{
  "askClaude": {
    "enabled": true,
    "allowFullMode": true
  },
  "provider": {
    "pathToClaudeCodeExecutable": "/path/to/claude"
  }
}
```

**`pathToClaudeCodeExecutable`** is required if the SDK's bundled binary can't run on your system (NixOS, non-FHS, prebuilt omp on macOS with Nix-installed Claude Code). Set it to your `claude` binary (e.g. `~/.local/bin/claude`, `~/.npm-global/bin/claude`, etc.).

See the [upstream pi-claude-bridge README](https://github.com/elidickinson/pi-claude-bridge) for the full configuration reference.

## Usage

```bash
omp --model claude-bridge/claude-opus-4-7
# or
omp --model claude-bridge/claude-sonnet-4-6
omp --model claude-bridge/claude-haiku-4-5
```

## Differences from upstream `pi-claude-bridge`

| Aspect | upstream | this fork |
|---|---|---|
| Target | pi-mono | oh-my-pi (omp) |
| Imports | `@mariozechner/*` | `@oh-my-pi/*` |
| Config path | `~/.pi/agent/claude-bridge.json` | `~/.omp/agent/claude-bridge.json` |
| Distribution | npm `pi-claude-bridge` | git, build locally with `scripts/build.sh` |
| `getModels` API | `pi-ai` re-exports | switched to `getBundledModels` |

## License

MIT — same as upstream. See [LICENSE](./LICENSE).

Original: © Eli Dickinson, 2024–2026.
Fork: © Kohsuke Saito, 2026.
