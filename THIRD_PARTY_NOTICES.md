# Third-Party Notices

Last updated: 2026-12-12

SpireAdvisor MP is an unofficial fork. It redistributes and modifies MIT-licensed source code from the projects
below. No game binaries and no model weights are included in this repository.

## SpireAdvisor (upstream)

- Project: [YuuLuo/spire-advisor](https://github.com/YuuLuo/spire-advisor)
- Author: YuuLuo
- License: MIT
- Base version: **v1.9.0** (Slay the Spire 2 v0.115.0)
- Copyright (c) 2026 YuuLuo

`mod/`, `server/`, `vocab/` and `scripts/` are derived from upstream. This fork adds multiplayer support and a
configurable multiplayer auto-play gate; see [CHANGELOG.md](CHANGELOG.md) for the exact delta.

## Solo-seat multiplayer projection (upstream PR #9)

- Pull request: [YuuLuo/spire-advisor#9](https://github.com/YuuLuo/spire-advisor/pull/9)
- Author: [kongtou20070406](https://github.com/kongtou20070406)
- Submitted against: SpireAdvisor v1.7.x tree, Slay the Spire 2 v0.114.0
- License: MIT (contributed to the MIT-licensed upstream repository)
- Copyright (c) 2026 kongtou20070406

This fork ports that change set onto the v1.9.0 / v0.115.0 tree. The port resolved 7 semantic merge conflicts and
2 API renames (`IsInActiveRun`, `Quiet(RunManager, RunState, Player)`). The multiplayer auto-play enablement is
**not** part of PR #9 — upstream deliberately disables auto-play in multiplayer.

## Earlier multiplayer experiment (upstream PR #4)

- Pull request: [YuuLuo/spire-advisor#4](https://github.com/YuuLuo/spire-advisor/pull/4)
- Author: [hudengfenglai](https://github.com/hudengfenglai)
- License: MIT
- Status: draft, not merged; referenced for design history only

## SpireNet (model weights and architecture)

- Project: [YuuLuo/spirenet](https://github.com/YuuLuo/spirenet)
- Author: YuuLuo
- Weights are **not** redistributed here; users download them from the SpireNet releases page.

## Random Foreseer (combat simulation lineage)

- Project: [hotwords123/StS2.RandomForeseer](https://github.com/hotwords123/StS2.RandomForeseer)
- Author: hotwords123
- License: MIT
- The upstream SpireAdvisor derivative work (CombatSolver lineage) is distributed under the same MIT terms.
  This fork does not add or remove any Random Foreseer derived code.

## Slay the Spire 2

- Developer / publisher: Mega Crit
- This project is not affiliated with or endorsed by Mega Crit.
- Game assemblies (`sts2.dll`, `GodotSharp.dll`, `0Harmony.dll`) are required **at compile time only** and are
  never redistributed. They must be supplied by the user from their own game installation.
