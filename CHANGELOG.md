# Changelog

All notable changes to this fork are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). Version strings carry the upstream version plus a
`-mp.N` fork suffix, e.g. `1.9.0-mp.1`.

## [Unreleased]

## [1.9.0-mp.1] - 2026-12-12

First public fork release. Based on upstream [SpireAdvisor v1.9.0](https://github.com/YuuLuo/spire-advisor/releases/tag/v1.9.0)
(Slay the Spire 2 v0.115.0).

### Added

- **Multiplayer (co-op) support** by porting [upstream PR #9](https://github.com/YuuLuo/spire-advisor/pull/9)
  (solo-seat projection) onto the v1.9.0 / v0.115.0 tree.
  - Local player is projected to seat 0; teammates and their pets become `Seat=-1` rows that preserve index
    alignment without entering the seat/character embedding.
  - Live advice and top-bar win-rate now work in 2–4 player runs.
  - Decisions, actions, selection prompts, `InputLog` and the server `game` key are scoped per local player.
- **Config key `autoplay_allow_multiplayer`** (default `true`) — allows `F10` auto-play inside co-op runs.
  Set to `false` to restore upstream's hard block.
- **Co-op restart interlock** — `AutoPlay._sawMultiplayerRun` permanently suppresses `Auto-Restart` for the session
  once a multiplayer run is seen, so the mod can never open a solo run while a teammate is still connected.

### Fixed

- Ported PR #9's `IsInSoloRun()` call sites to the v0.115.0 rename `IsInActiveRun()`.
- Ported the v0.115.0 bundle-reward scan path to PR #9's 3-argument `Quiet(rm, run, me)` signature.
- Merged v0.115.0's `AsyncActivityTracker` reward/relic quiescence guards with PR #9's multiplayer vote/skip guards
  (both are now active).
- Merged v0.115.0's `PreviewCloneGuard` around frame encoding with PR #9's `SoloPlayer` try/finally.

### Unchanged

- Python inference server (`server/`) — byte-identical to upstream v1.9.0.
- Vocabulary tables (`vocab/`) — identical to upstream v1.9.0.
- Model interface — existing SpireNet checkpoints work as-is; no retraining, no weight conversion.

### Known issues

- Co-op auto-play has not been verified in a live two-account session. Treat it as experimental.
- Teammate state is read for display/index alignment only; the model does not reason about the teammate's deck.
- Co-op runs never auto-restart by design (see the interlock above).
