# Contributing

Thanks for looking at this fork. It is narrow on purpose: keep the multiplayer delta small and easy to audit.

## Ground rules

- **Do not** bundle game binaries (`sts2.dll`, `GodotSharp.dll`, `0Harmony.dll`) or model weights (`*.pt`).
  They stay out of the repository.
- **Do not** change the bundled Python server or vocabulary tables unless the change is required for multiplayer.
  Keeping `server/` and `vocab/` byte-identical to upstream makes rebases trivial.
- **Do not** silently re-enable upstream safety guards. If a guard blocks multiplayer, make it configurable and
  document the default, the way `autoplay_allow_multiplayer` does.
- Keep upstream attribution intact (`LICENSE`, `THIRD_PARTY_NOTICES.md`).

## Development setup

1. Install the .NET 9 SDK.
2. Copy `GodotSharp.dll` and `0Harmony.dll` from your game install into `mod/refs/` and generate
   `sts2.publicized.dll` — see [docs/BUILD.md](docs/BUILD.md).
3. Build:

   ```powershell
   dotnet build mod\SpireAdvisor.csproj -c Release -nodeReuse:false -p:UseSharedCompilation=false
   ```

4. Run the server tests:

   ```powershell
   python -B server\tests\test_server.py
   ```

## Pull requests

- One logical change per PR, with a CHANGELOG entry under `[Unreleased]`.
- State which surfaces you actually exercised: single-player, co-op advice, co-op auto-play.
- Co-op changes must say how the multiplayer path was verified (screen kind, player count, host/non-host).
- Attach the relevant `advisor.log` excerpt when reporting a co-op bug.

## Syncing with upstream

This fork tracks `YuuLuo/spire-advisor` `main`. When rebasing:

```powershell
git remote add upstream https://github.com/YuuLuo/spire-advisor.git
git fetch upstream
git rebase upstream/main
```

The multiplayer delta should stay confined to the files listed in the README's *Project layout* section. If a
rebase touches anything else, explain why in the PR.

## Reporting bugs

Use the issue template. Include:

- mod version (`v1.9.0-mp.1`) and game version (`v0.115.0`)
- single-player or co-op (player count, host or not)
- what you expected vs. what happened
- `%LOCALAPPDATA%\SpireAdvisor\advisor.log` excerpt around the failure
