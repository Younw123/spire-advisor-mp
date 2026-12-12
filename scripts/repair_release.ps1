<#
.SYNOPSIS
    Repair the published commit message, tag and release metadata.

.DESCRIPTION
    The first publish ran from Windows PowerShell 5.1, which reads BOM-less UTF-8 scripts as the local ANSI code
    page. Every non-ASCII literal in that run (an em dash) was corrupted before it ever reached GitHub, so the
    commit subject and the release title contain mojibake, and the release body fell back to a stub.

    This script rewrites those three things without touching any file content:
      1. creates a replacement commit with the same tree and the same parent, ASCII-only message
      2. force-moves main and v1.9.0-mp.1 to the replacement commit
      3. updates the release title and body (body is read from docs/release-notes/<tag>.md as UTF-8)

.PARAMETER Owner
    Default: detected from the token.

.PARAMETER Repo
    Default: spire-advisor-mp

.PARAMETER Tag
    Default: v1.9.0-mp.1

.EXAMPLE
    $env:GITHUB_TOKEN = "ghp_..."; .\scripts\repair_release.ps1
#>
param(
    [string]$Owner = "",
    [string]$Repo = "spire-advisor-mp",
    [string]$Tag = "v1.9.0-mp.1",
    [string]$Token = ""
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$api = 'https://api.github.com'

if (-not $Token) { $Token = $env:GITHUB_TOKEN }
if (-not $Token) {
    $sec = Read-Host -AsSecureString "Paste a GitHub Personal Access Token (input hidden)"
    $Token = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
}
if (-not $Token) { throw "A Personal Access Token is required." }

$headers = @{
    Authorization          = "token $Token"
    Accept                 = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
    'User-Agent'           = 'spire-advisor-mp-repair'
}

function Invoke-Api {
    param([string]$Method, [string]$Path, $Body, [int]$Timeout = 120)
    $params = @{ Method = $Method; Uri = "$api$Path"; Headers = $headers; TimeoutSec = $Timeout; ErrorAction = 'Stop' }
    if ($null -ne $Body) {
        $json = if ($Body -is [string]) { $Body } else { $Body | ConvertTo-Json -Depth 8 -Compress }
        $params.Body = [Text.Encoding]::UTF8.GetBytes($json)
        $params.ContentType = 'application/json; charset=utf-8'
    }
    return Invoke-RestMethod @params
}

$me = Invoke-Api GET '/user'
if (-not $Owner) { $Owner = $me.login }
Write-Host "Authenticated as $($me.login) -> $Owner/$Repo"

# --- current head -----------------------------------------------------------
$ref = Invoke-Api GET "/repos/$Owner/$Repo/git/ref/heads/main"
$oldSha = $ref.object.sha
$old = Invoke-Api GET "/repos/$Owner/$Repo/git/commits/$oldSha"
Write-Host "Current main: $($oldSha.Substring(0,10))  tree=$($old.tree.sha.Substring(0,10))  parents=$($old.parents.Count)"

if ($old.parents.Count -lt 1) { throw "Unexpected history: HEAD has no parent (expected the bootstrap commit)." }
$parentSha = $old.parents[0].sha

# --- replacement commit (ASCII-only message) --------------------------------
$message = @"
feat(mp): SpireAdvisor MP v1.9.0-mp.1 - co-op support for Slay the Spire 2 v0.115.0

Ports upstream PR #9 (solo-seat multiplayer projection) onto the v1.9.0 tree and
makes the co-op auto-play gate configurable instead of hard-coded.

- Local player projected to seat 0; teammates/pets demoted to Seat=-1 rows so the
  released v2.2 checkpoints still see a 1-seat in-distribution frame
- autoplay_allow_multiplayer (default true) replaces upstream's hard F10 block
- AutoPlay._sawMultiplayerRun interlock prevents Auto-Restart from starting a solo
  run while a teammate is still connected
- 7 semantic merge conflicts and 2 v0.115.0 API renames resolved
- server/ and vocab/ stay byte-identical to upstream v1.9.0

Verified: dotnet build 0 warnings / 0 errors; server tests 41/41.
"@

$now = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
$author = @{ name = 'SpireAdvisor MP'; email = "$($me.login)@users.noreply.github.com"; date = $now }
$newCommit = Invoke-Api POST "/repos/$Owner/$Repo/git/commits" @{
    message = $message
    tree    = $old.tree.sha
    parents = @($parentSha)
    author  = $author
}
$newSha = $newCommit.sha
Write-Host "New commit: $($newSha.Substring(0,10))"

# --- move main and the tag --------------------------------------------------
$null = Invoke-Api PATCH "/repos/$Owner/$Repo/git/refs/heads/main" @{ sha = $newSha; force = $true }
Write-Host "main -> $($newSha.Substring(0,10))"

$tagObj = Invoke-Api POST "/repos/$Owner/$Repo/git/tags" @{
    tag     = $Tag
    message = "SpireAdvisor MP $Tag (Slay the Spire 2 v0.115.0)"
    object  = $newSha
    type    = 'commit'
    tagger  = $author
}
$null = Invoke-Api PATCH "/repos/$Owner/$Repo/git/refs/tags/$Tag" @{ sha = $tagObj.sha; force = $true }
Write-Host "tag $Tag -> $($tagObj.sha.Substring(0,10))"

# --- release metadata -------------------------------------------------------
$notesPath = Join-Path $root "docs\release-notes\$Tag.md"
if (-not (Test-Path -LiteralPath $notesPath)) { throw "Release notes not found: $notesPath" }
$body = [IO.File]::ReadAllText($notesPath, [Text.Encoding]::UTF8).Trim()
if ($body.Length -gt 0 -and $body[0] -eq [char]0xFEFF) { $body = $body.Substring(1) }

$release = Invoke-Api GET "/repos/$Owner/$Repo/releases/tags/$Tag"
$patched = Invoke-Api PATCH "/repos/$Owner/$Repo/releases/$($release.id)" @{
    name = "SpireAdvisor MP $Tag - co-op for Slay the Spire 2 v0.115.0"
    body = $body
}
Write-Host "Release updated: $($patched.html_url)"
Write-Host ""
Write-Host "Verify: https://github.com/$Owner/$Repo/releases/tag/$Tag"
Write-Host "Reminder: revoke the PAT when you are finished."
