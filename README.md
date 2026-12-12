# SpireAdvisor MP

> Unofficial **co-op enabled** build of [SpireAdvisor](https://github.com/YuuLuo/spire-advisor) for **Slay the Spire 2 v0.115.0**.
> 中文说明见 [README.zh-CN.md](README.zh-CN.md)。

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Game](https://img.shields.io/badge/Slay%20the%20Spire%202-v0.115.0-informational)](https://store.steampowered.com/app/2868840/)
[![Status](https://img.shields.io/badge/co--op-experimental-orange)](#-status--stability)

**Upstream project / 原作者：[YuuLuo/spire-advisor](https://github.com/YuuLuo/spire-advisor) — author [@YuuLuo](https://github.com/YuuLuo).**
All credit for the mod itself, the observation encoder, the Python inference server and the models belongs to the
upstream author. This repository is an unofficial fork and is **not** affiliated with or endorsed by upstream.
多人能力移植自上游未合并的 [PR #9](https://github.com/YuuLuo/spire-advisor/pull/9)（作者 [@kongtou20070406](https://github.com/kongtou20070406)）。

SpireAdvisor MP is a fork of the open-source SpireAdvisor mod. It adds the **multiplayer (co-op) support** that
upstream has only prototyped in an unmerged pull request, and it lets the **local seat auto-play inside co-op runs**
while the teammate needs nothing installed.

Everything is local: the same bundled Python inference server, the same upstream `.pt` checkpoints, no account, no
network calls beyond the optional first-run Python/PyTorch bootstrap.

---

## Table of contents

- [Why this fork exists](#why-this-fork-exists)
- [Features](#features)
- [Status & stability](#-status--stability)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Configuration](#configuration)
- [How co-op mode works](#how-co-op-mode-works)
- [Build from source](#build-from-source)
- [Project layout](#project-layout)
- [Credits](#credits)
- [License](#license)

---

## Why this fork exists

Upstream SpireAdvisor v1.9.0 deliberately **stops in the scanner before any observation reaches the advisor** when
`run.Players.Count > 1`, and hard-disables auto-play (`F10`) in multiplayer. The capability exists as an unmerged
pull request:

| Upstream artifact | State |
| --- | --- |
| [PR #9](https://github.com/YuuLuo/spire-advisor/pull/9) — solo-seat projection | Open, unmerged, written against STS2 v0.114.0 |
| [PR #10](https://github.com/YuuLuo/spire-advisor/pull/10) — CoopVision bridge / dual HUD | Draft, stacked on #9 |

This fork ports PR #9 onto the v1.9.0 / v0.115.0 tree, and makes the co-op auto-play gate configurable instead of
hard-coded. Nothing else about the model, the server, or the observation encoder changes.

## Features

Everything upstream v1.9.0 does, plus:

- **Co-op advice** — in a 2–4 player run the advisor encodes a **solo-seat projection** for the local player and
  returns card / map / shop / rest / event / combat recommendations as usual.
- **Co-op local auto-play** — `F10` works inside a multiplayer run and only drives the **local** player's input.
- **Teammate needs nothing** — no mod, no account, no shared config. Teammate state is read from the game's own
  synchronizers and demoted to non-seat rows, so the checkpoint still sees the 1-seat frame it was trained on.
- **Co-op safe restart** — once a multiplayer run is observed, `Auto-Restart` refuses to hijack the main menu and
  start a solo run underneath your teammate.
- **Per-player isolation** — decision attribution, action ownership, `InputLog`, selection prompts and the server
  `game` key are all scoped to the local player.

Inherited from upstream v1.9.0: `v0.115.0` encoder adaptation, Windows save-file handle-lock fix, shop relic-flash
crash fix, port-47800 handshake probe, custom speed presets, HUD scale / Top-N / Top-P, single-language UI.

## Status & stability

| Area | State |
| --- | --- |
| Build | `dotnet build` — 0 warnings, 0 errors (net9.0, SDK 9.0.321) |
| Server tests | `server/tests/test_server.py` — 41/41 pass |
| Single-player | Same code path as upstream, expected unchanged |
| Co-op **advice** | Ported from PR #9, which reported 531 live decisions / 0 errors in a 30 min 2P session |
| Co-op **auto-play** | ⚠️ **Experimental.** Upstream explicitly disables it; enabling it is this fork's own change and has **not** been verified in a live two-account session |

Co-op auto-play clicks through the same UI a human would. It is guarded per-player, but if something goes wrong the
failure mode is unwanted clicks in a shared run. **Test it with a friend who knows what you are doing**, and keep
`autoplay_allow_multiplayer` at `false` until you trust it.

If the game or a co-op session misbehaves, set `autoplay_allow_multiplayer` to `false` (restores upstream behaviour)
or uninstall this fork and return to the official release.

## Requirements

- Windows (macOS/Linux should build, but this fork is only tested on Windows)
- Slay the Spire 2 **v0.115.0** (Steam)
- A SpireNet `.pt` checkpoint per character you want to play — download from
  [YuuLuo/spirenet releases](https://github.com/YuuLuo/spirenet/releases). Weights are **not** distributed here.
- Python is **not** required: the bundled launcher bootstraps a portable Python 3.11 + PyTorch on first run.

## Installation

1. Close the game.
2. Download the latest `SpireAdvisor-v*-STS2-v0.115.0.zip` from [Releases](../../releases).
3. Copy the inner `SpireAdvisor` folder to:

   ```text
   <Steam>\steamapps\common\Slay the Spire 2\mods\SpireAdvisor
   ```

4. Put your `.pt` weights into `%LOCALAPPDATA%\SpireAdvisor\models\` (or `<game>\mods\SpireAdvisor\models\`).
5. Launch the game → **Settings → Mods** → enable **SpireAdvisor MP** → restart once when prompted.

> Do **not** run this fork next to the official SpireAdvisor: both use mod id `SpireAdvisor` and port `47800`.
> Remove or move the official folder out of `mods\` first.

## Usage

| Key | Action |
| --- | --- |
| `F6` | Toggle on-screen Top-K highlights |
| `F7` | Toggle details (Δlogit, entropy, latency, step) |
| `F8` | Show / hide HUD |
| `F9` | Single-step assist click (requires `assist_click_enabled`) |
| `F10` | Toggle auto-play (works in co-op in this fork) |
| `F11` | In-game settings menu |

In a co-op run the HUD title gains a `[Co-op NP]` prefix and the top-bar win-rate stays live.

## Configuration

`mods\SpireAdvisor\SpireAdvisor.config.json` (or `%LOCALAPPDATA%\SpireAdvisor\SpireAdvisor.config.json` for a
Workshop install). All upstream keys apply; this fork adds one:

| Key | Default | Description |
| --- | --- | --- |
| `autoplay_allow_multiplayer` | `true` | Allow `F10` auto-play inside co-op runs. `false` restores upstream's hard block. |

Related upstream keys worth knowing:

| Key | Default | Description |
| --- | --- | --- |
| `autoplay_enabled` | `false` | Start with auto-play already on |
| `autoplay_auto_restart` | `false` | Start the next run after game over (single-player only; see below) |
| `autoplay_game_mode` | `"AUTO"` | `AUTO` / `STANDARD` / `DREAD` restart target |
| `selected_model` | `"auto"` | `auto` or a pinned `.pt` filename |

`Auto-Restart` is automatically suppressed for the rest of the session once a multiplayer run has been observed, so
the mod can never open a solo run while your teammate is still in the lobby.

## How co-op mode works

The short version: the checkpoint is fed the **local player's own seat only**, never a raw multi-seat frame.

```text
RunState (2 players)
   ├── local player   → seat 0   (full hand / deck / relics / energy / HP)
   ├── teammate       → Kind=Player, Seat=-1   (kept for index alignment, not a seat)
   ├── teammate pets  → Kind=Pet,    Seat=-1
   └── enemies        → unchanged
```

Why not simply merge both players' state? Because the released v2.2 checkpoints were trained with
`cond_seats` on a single seat:

- `cond_seats.weight` matches seat count `1` (norm 0.27–0.44); seats 2–4 stay near random init (0.13–0.18)
- `coop_screen.weight` and `mend_target_gate` are exactly `0.00000`

Feeding a raw 2-seat frame shifts top card-pick probability by **−13.2 pp to −37.1 pp** (Silent `Deadly Poison`
0.735 → 0.603, Defect `Cold Snap` 0.927 → 0.556). The projection keeps the input in-distribution, which is why the
existing weights still make sense in co-op.

Not "HP only": these `.pt` files are full SpireNet checkpoints (34 tables, thousands of observation dims). A
HP-only vector is out-of-distribution and produces noise. Seat projection is the only faithful way to keep the
"solo playstyle" the weights were trained for.

See [docs/COOP.md](docs/COOP.md) for the detailed design, guards, and known gaps.

## Build from source

Prerequisites: .NET 9 SDK, a local Slay the Spire 2 v0.115.0 install, Git.

```powershell
git clone https://github.com/<owner>/spire-advisor-mp.git
cd spire-advisor-mp
# 1) drop GodotSharp.dll + 0Harmony.dll into mod\refs\ and generate sts2.publicized.dll
#    (see docs/BUILD.md)
# 2) build + package into dist\SpireAdvisor
powershell -ExecutionPolicy Bypass -File scripts\build_mod.ps1
```

Full details, including the publicizer step, are in [docs/BUILD.md](docs/BUILD.md).

## Project layout

```text
spire-advisor-mp/
├── mod/                 # C# mod source (HostSrc encoder, Shim, src)
│   └── refs/            # compile-time game references (DLLs gitignored, see README there)
├── server/              # bundled Python inference server + tests
├── vocab/               # STS2 vocab / catalog / removal tables
├── scripts/             # build_mod.ps1 packaging script
├── models/              # place *.pt here for local dev (weights gitignored)
├── docs/                # BUILD.md, COOP.md
└── .github/ISSUE_TEMPLATE/
```

`mod/`, `server/`, `vocab/` and `scripts/` are derived from upstream; the co-op changes are concentrated in
`mod/src/Advisor/Advisor.cs`, `mod/src/Advisor/FrameSource.cs`, `mod/src/Decisions/Scanner.cs`,
`mod/src/Game/AutoPlay.cs`, `mod/src/Config.cs`, `mod/src/Game/InputLog.cs`, `mod/src/Game/Capture.cs`,
`mod/src/Decisions/Rooms.cs`, `mod/Shim/RunContext.cs` and `mod/HostSrc/SpireHost.Obs/Encoding/ObsEncoder*.cs`.

## Credits

- [YuuLuo/spire-advisor](https://github.com/YuuLuo/spire-advisor) — the mod itself (MIT)
- [kongtou20070406](https://github.com/kongtou20070406) — PR #9, the solo-seat multiplayer projection this fork ports
- [hudengfenglai](https://github.com/hudengfenglai) — PR #4, the first multiplayer experiment
- [YuuLuo/spirenet](https://github.com/YuuLuo/spirenet) — model weights and architecture
- [hotwords123/StS2.RandomForeseer](https://github.com/hotwords123/StS2.RandomForeseer) — combat simulation lineage

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## License

[MIT](LICENSE) — same as upstream. No game binaries and no `.pt` weights are distributed in this repository.
