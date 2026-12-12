# Multiplayer (co-op) design

This document describes how SpireAdvisor MP handles a co-op run, what is guarded, and what is still unproven.

## Background

Upstream SpireAdvisor v1.9.0 targets single-player runs:

- The scanner bails out when `run.Players.Count > 1`, so no observation reaches the advisor.
- `AutoPlay.Tick` returns early for any multiplayer scan.
- `F10`, the F11 auto-play toggle and the per-frame guard all force `Enabled = false` in multiplayer.

The capability was prototyped in [PR #9](https://github.com/YuuLuo/spire-advisor/pull/9) but never merged. This fork
ports it and relaxes the auto-play gate.

## Solo-seat projection

### What the model expects

The released SpireNet checkpoints (`v2.2`, 1207-control, 34 tables) were trained on **one seat**. Concretely:

| Tensor | Observation |
| --- | --- |
| `cond_seats.weight` | matches seat count `1` (norm 0.27–0.44); seats 2–4 stay near random init (0.13–0.18) |
| `coop_screen.weight` | exactly `0.00000` |
| `mend_target_gate` | exactly `0.00000` |

Feeding a raw two-seat frame mixes the teammate's character embedding and deck/relic rows into `CARDS`/`RELICS`,
shifting top card-pick probability by **−13.2 pp to −37.1 pp**:

| Character | Card | Solo | Raw 2-seat |
| --- | --- | --- | --- |
| Silent | `Deadly Poison` | 0.735 | 0.603 |
| Defect | `Cold Snap` | 0.927 | 0.556 |

### How the projection is built

`ObsEncoder.SoloPlayer` is set for the duration of one encode call (`FrameSource.Encode(..., soloPlayer)`), and all
player lookups go through `SeatPlayer(...)`:

```text
SeatPlayer(0)            = local player
SeatOf(p)                = ReferenceEquals(p, SoloPlayer) ? 0 : -1
effective acting seat    = 0
effective action seat    = 0 under projection
```

Entity rows for teammates are preserved so enemy indices stay valid:

| Entity | Kind | Seat |
| --- | --- | --- |
| local player | `Player` | `0` |
| teammate | `Player` | `-1` |
| teammate pet | `Pet` | `-1` |
| enemy | unchanged | — |

This keeps every `Calc` / `Calc5` / `Calc6` / `PublicV2` enemy index (`cr - allyCount`) and every
`schema.py` character/monster vocab lookup intact, while `cond_seats` only ever sees seat 0.

Draw knowledge is masked for any non-local player (`Encoder.Options.KnownDrawPositions = false`), so the projection
can never leak hidden information about a teammate's draw.

### Why not "HP only"

These checkpoints are full SpireNet models consuming thousands of observation dimensions (34 tables). A vector
carrying only player/enemy HP is out-of-distribution: the encoder slices would be mostly zeros and the output
logits carry no signal. Seat projection is the only faithful way to preserve the "solo playstyle" the weights
encode. HP still matters — it is simply one slice of the local seat, not the whole observation.

## Guards that stay on in co-op

| Guard | Effect |
| --- | --- |
| `RunContext.SeatScreen` / `SeatStatusBits` | replaced the upstream `NotSupportedException` with safe defaults |
| per-player action queue (`CombatReadiness.FindQueue`) | a teammate's queued action no longer stalls local advice |
| `SelectionCapture.Top(me)` | only the local player's selection prompt is captured |
| `InputLog.PreEnqueue` (`action.OwnerId == LocalContext.NetId`) | only local inputs are logged/matched |
| `MapSelectionSynchronizer` / `TreasureRoomRelicSynchronizer` (`allowSkip: false`) / `EventSynchronizer.IsShared` / `RestSiteSynchronizer` | shared-vote screens are treated as shared; the advisor does not commit a vote for you |
| per-player server `game` key (`{session}-{episode}-p{NetId}`) | `UXGuard` / `CycleBan` trackers never mix players |

## What this fork changes on top of PR #9

1. **`autoplay_allow_multiplayer`** (default `true`) — replaces the three hard `Enabled = false` sites and the
   `scan.IsMultiplayer` early return in `AutoPlay.Tick`. Setting it to `false` reproduces upstream/PR #9 behaviour
   exactly.
2. **Co-op restart interlock** — `AutoPlay._sawMultiplayerRun` is set whenever a run with `Players.Count > 1` is
   observed, and gates both the game-over restart and the main-menu auto-launch. Without it, `Auto-Restart` would
   click `MainMenuTextButtons/SingleplayerButton` after a co-op run and start a solo game while the teammate is
   still in the lobby. The flag clears as soon as a single-player run is active, so solo auto-climb is unaffected.

## Verification status

| Path | Verified by | How |
| --- | --- | --- |
| Build | this fork | `dotnet build` 0 warnings / 0 errors |
| Server protocol | this fork | `server/tests/test_server.py` 41/41 |
| Co-op advice | PR #9 author | 531 live decisions, 2P, 30 min, 0 WARN / 0 ERROR |
| Co-op auto-play | **nobody yet** | upstream disables it; enabling it is this fork's change |

### Recommended first test

1. Join a co-op run with a friend who knows the mod is active.
2. Keep `autoplay_allow_multiplayer` at `false` (or just leave `F10` off) and confirm the HUD shows `[Co-op NP]`
   and refreshes advice on card reward, map, shop, rest and combat.
3. Watch `%LOCALAPPDATA%\SpireAdvisor\advisor.log` for encoding errors.
4. Only then flip `autoplay_allow_multiplayer` to `true`, one screen kind at a time.

### Known gaps

- The model does not reason about the teammate's deck or relics; it only knows your seat and the enemies.
- Shared vote screens (map, treasure relic) are not auto-committed for you — this is intentional.
- If the host disconnects mid-run, the scanner may sit in `NoRun` until the session settles; restart the game
  rather than expecting recovery.
