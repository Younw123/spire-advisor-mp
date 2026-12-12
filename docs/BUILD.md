# Building from source

The mod is a single managed .NET 9 assembly compiled against **compile-time references** of the game. The game's own
assemblies are used at runtime; nothing from the game is redistributed.

## 1. Prerequisites

| Requirement | Notes |
| --- | --- |
| .NET 9 SDK | `dotnet --list-sdks` must show a 9.x SDK |
| Slay the Spire 2 v0.115.0 | Steam install; provides the reference assemblies |
| PowerShell 5.1+ | for `scripts/build_mod.ps1` |

Installing the SDK without admin rights (no system PATH changes):

```powershell
Invoke-WebRequest https://dot.net/v1/dotnet-install.ps1 -OutFile dotnet-install.ps1
./dotnet-install.ps1 -Channel 9.0 -InstallDir "$env:USERPROFILE\.dotnet9" -NoPath
```

## 2. Prepare `mod/refs/`

`mod/refs/` needs three files (`*.dll` is gitignored):

| File | Source |
| --- | --- |
| `GodotSharp.dll` | `<game>\data_sts2_windows_x86_64\GodotSharp.dll` |
| `0Harmony.dll` | `<game>\data_sts2_windows_x86_64\0Harmony.dll` |
| `sts2.publicized.dll` | a **publicized** copy of `<game>\data_sts2_windows_x86_64\sts2.dll` |

The game's assembly has `internal` members that the observation encoder needs. Publicize it once with
[Mono.Cecil](https://github.com/jbevain/cecil):

```powershell
dotnet new console -n pub -o pub
dotnet add pub package Mono.Cecil --version 0.11.6
```

`Program.cs`:

```csharp
using System;
using System.IO;
using System.Linq;
using Mono.Cecil;

string src = args[0], dst = args[1];
string dir = args.Length > 2 ? args[2] : Path.GetDirectoryName(src)!;

var resolver = new DefaultAssemblyResolver();
resolver.AddSearchDirectory(dir);

var rp = new ReaderParameters { InMemory = true, AssemblyResolver = resolver };
using var asm = AssemblyDefinition.ReadAssembly(src, rp);

foreach (var t in asm.MainModule.GetTypes().ToArray())
{
    if (t.IsNested) { if (!t.IsNestedPublic) t.IsNestedPublic = true; }
    else { if (!t.IsPublic) t.IsPublic = true; }
    foreach (var f in t.Fields)    if (!f.IsPublic) f.IsPublic = true;
    foreach (var m in t.Methods)   if (!m.IsPublic) m.IsPublic = true;
    foreach (var p in t.Properties)
        if (p.GetMethod != null && !p.GetMethod.IsPublic) p.GetMethod.IsPublic = true;
    foreach (var e in t.Events)
        if (e.AddMethod != null && !e.AddMethod.IsPublic) e.AddMethod.IsPublic = true;
}

asm.Write(dst);
```

Run it:

```powershell
$game = "C:\Program Files (x86)\Steam\steamapps\common\Slay the Spire 2\data_sts2_windows_x86_64"
dotnet run --project pub -- "$game\sts2.dll" "mod\refs\sts2.publicized.dll" $game
```

> The resolver search directory matters: `sts2.dll` references `Sentry`, `Steamworks.NET` and friends, and Cecil
> must resolve them while writing.

## 3. Build and package

```powershell
# build + stage into dist\SpireAdvisor (never touches the game install)
powershell -ExecutionPolicy Bypass -File scripts\build_mod.ps1
```

The script builds `mod\SpireAdvisor.csproj`, copies the DLL and manifest, bundles `vocab/` and `server/`, and prints
per-file SHA-256 prefixes.

`dist\SpireAdvisor` is the exact folder layout that belongs in `mods\SpireAdvisor`.

## 4. Install (manual)

```powershell
$game = "<Steam>\steamapps\common\Slay the Spire 2"
Copy-Item .\dist\SpireAdvisor "$game\mods\SpireAdvisor" -Recurse -Force
```

The build script also has an explicit, opt-in installer (`-Install` / `-Uninstall`) which validates the game version
from `release_info.json` first and preserves `SpireAdvisor.config.json`.

## 5. Verify

- `dotnet build` → `0 Warning(s) 0 Error(s)`
- `python -B server\tests\test_server.py` → all tests pass
- After installing, the mod must appear in **Settings → Mods** as **SpireAdvisor MP** `1.9.0-mp.1`

## Troubleshooting

| Symptom | Cause |
| --- | --- |
| `AssemblyResolutionException: Failed to resolve assembly 'Sentry'` | publicizer resolver missing the game data directory (step 2) |
| `error CS0246` on `MegaCrit.Sts2.*` | `mod/refs/*.dll` missing or stale — copy from a v0.115.0 install |
| `error CS0122` on game members | `sts2.publicized.dll` was not generated from `sts2.dll` |
| Mod not listed in game | manifest `id` must match the folder name (`SpireAdvisor`) |
