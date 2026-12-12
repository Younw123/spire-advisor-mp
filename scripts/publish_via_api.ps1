<#
.SYNOPSIS
    Publish this repository through the GitHub REST API (no git transport).

.DESCRIPTION
    For networks where `github.com:443` is unreachable but `api.github.com` works.
    Builds Git trees from the tracked files, creates one commit, points `main` at it,
    tags v1.9.0-mp.1, and creates the release. The installer ZIP is uploaded as a
    release asset when uploads.github.com is reachable; otherwise you get the web link.

    Authentication: a Personal Access Token (classic, `repo` scope, or fine-grained with
    Contents + Administration write). It is sent only in the Authorization header.

.PARAMETER Owner
    GitHub user or org that owns the repository. Default: detected from the token.

.PARAMETER Repo
    Repository name. Default: spire-advisor-mp

.PARAMETER Tag
    Release tag. Default: v1.9.0-mp.1

.PARAMETER SkipRelease
    Do not create the release / upload the asset.

.EXAMPLE
    $env:GITHUB_TOKEN = "ghp_..."; .\scripts\publish_via_api.ps1
#>
param(
    [string]$Owner = "",
    [string]$Repo = "spire-advisor-mp",
    [string]$Tag = "v1.9.0-mp.1",
    [string]$Token = "",
    [string]$Message = "",
    [switch]$SkipRelease
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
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
    'User-Agent'           = 'spire-advisor-mp-publish'
}

function Invoke-Api {
    param([string]$Method, [string]$Path, $Body, [int]$Timeout = 300)
    $params = @{
        Method      = $Method
        Uri         = "$api$Path"
        Headers     = $headers
        TimeoutSec  = $Timeout
        ErrorAction = 'Stop'
    }
    if ($null -ne $Body) {
        $json = if ($Body -is [string]) { $Body } else { $Body | ConvertTo-Json -Depth 8 -Compress }
        $params.Body = [Text.Encoding]::UTF8.GetBytes($json)
        $params.ContentType = 'application/json; charset=utf-8'
    }
    return Invoke-RestMethod @params
}

# --- identity ---------------------------------------------------------------
$me = Invoke-Api GET '/user'
if (-not $Owner) { $Owner = $me.login }
Write-Host "Authenticated as $($me.login) -> $Owner/$Repo"

Push-Location $root
try {
    if (-not (Test-Path '.git')) { throw "Run this from the repository root (no .git found)." }

    $tracked = @(git ls-files)
    if ($tracked.Count -eq 0) { throw "git ls-files returned nothing; is the repo committed?" }
    $trackedSet = @{}
    foreach ($t in $tracked) { $trackedSet[$t.Replace('\', '/')] = $true }
    Write-Host "Tracked files: $($tracked.Count)"

    # --- bootstrap ----------------------------------------------------------
    # The Git Data API refuses to create a tree in a repository with zero commits
    # ("409 Git Repository is empty"). Seed `main` with one small commit first, then
    # commit the real tree on top of it.
    $baseSha = $null
    try {
        $ref = Invoke-Api GET "/repos/$Owner/$Repo/git/ref/heads/main"
        $baseSha = $ref.object.sha
        Write-Host "Existing main -> $($baseSha.Substring(0,10))"
    }
    catch {
        Write-Host "Empty repository; creating a bootstrap commit..."
        $placeholder = "# $Repo`n`nThis repository is being published. See README.md for the real documentation.`n"
        $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($placeholder))
        $seed = Invoke-Api PUT "/repos/$Owner/$Repo/contents/README.md" @{
            message = 'chore: initialize repository'
            content = $b64
            branch  = 'main'
        }
        $baseSha = $seed.commit.sha
        Write-Host "Bootstrap commit -> $($baseSha.Substring(0,10))"
    }

    # --- recursive tree builder (inline blob content, no blob round-trips) ---
    $script:treeCount = 0
    $script:fileCount = 0

    function Build-Tree {
        param([string]$RelDir)

        $full = if ($RelDir) { Join-Path $root $RelDir } else { $root }
        $entries = New-Object System.Collections.ArrayList

        foreach ($item in (Get-ChildItem -LiteralPath $full -Force | Sort-Object Name)) {
            if ($item.Name -eq '.git') { continue }
            $rel = if ($RelDir) { "$RelDir/$($item.Name)" } else { $item.Name }

            if ($item.PSIsContainer) {
                $subSha = Build-Tree -RelDir $rel
                if ($subSha) {
                    [void]$entries.Add(@{ path = $item.Name; mode = '040000'; type = 'tree'; sha = $subSha })
                }
                continue
            }

            if (-not $trackedSet.ContainsKey($rel)) { continue }

            $text = [IO.File]::ReadAllText($item.FullName, [Text.Encoding]::UTF8)
            if ($text.Length -gt 0 -and $text[0] -eq [char]0xFEFF) { $text = $text.Substring(1) }
            [void]$entries.Add(@{ path = $item.Name; mode = '100644'; type = 'blob'; content = $text })
            $script:fileCount++
        }

        if ($entries.Count -eq 0) { return $null }

        $payload = @{ tree = @($entries) }
        $resp = Invoke-Api POST "/repos/$Owner/$Repo/git/trees" $payload
        $script:treeCount++
        Write-Host ("  tree {0,-42} {1} entries -> {2}" -f ($(if ($RelDir) { $RelDir } else { '/' }), $entries.Count, $resp.sha.Substring(0, 10)))
        return $resp.sha
    }

    Write-Host "Building trees..."
    $rootTree = Build-Tree -RelDir ''
    if (-not $rootTree) { throw "Empty tree; nothing to publish." }
    Write-Host "Files uploaded: $script:fileCount across $script:treeCount trees"

    # --- commit -------------------------------------------------------------
    $now = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    $defaultMessage = @"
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
    $commitBody = @{
        message = if ($Message) { $Message } else { $defaultMessage }
        tree    = $rootTree
        parents = @($baseSha)
        author  = @{ name = 'SpireAdvisor MP'; email = "$($me.login)@users.noreply.github.com"; date = $now }
    }
    $commit = Invoke-Api POST "/repos/$Owner/$Repo/git/commits" $commitBody
    Write-Host "Commit: $($commit.sha.Substring(0,10))"

    # --- branch -------------------------------------------------------------
    $null = Invoke-Api PATCH "/repos/$Owner/$Repo/git/refs/heads/main" @{ sha = $commit.sha; force = $true }
    Write-Host "Updated branch main -> $($commit.sha.Substring(0,10))"

    # --- tag ----------------------------------------------------------------
    $tagObj = Invoke-Api POST "/repos/$Owner/$Repo/git/tags" @{
        tag     = $Tag
        message = "SpireAdvisor MP $Tag (Slay the Spire 2 v0.115.0)"
        object  = $commit.sha
        type    = 'commit'
        tagger  = $commitBody.author
    }
    $tagExists = $true
    try { $null = Invoke-Api GET "/repos/$Owner/$Repo/git/ref/tags/$Tag" } catch { $tagExists = $false }
    if ($tagExists) {
        $null = Invoke-Api PATCH "/repos/$Owner/$Repo/git/refs/tags/$Tag" @{ sha = $tagObj.sha; force = $true }
    } else {
        $null = Invoke-Api POST "/repos/$Owner/$Repo/git/refs" @{ ref = "refs/tags/$Tag"; sha = $tagObj.sha }
    }
    Write-Host "Tagged $Tag"

    # --- about panel (description / website / topics) ------------------------
    # The Website field points at the upstream project so visitors land on the original author first.
    try {
        $null = Invoke-Api PATCH "/repos/$Owner/$Repo" @{
            description = 'Unofficial co-op build of SpireAdvisor (by @YuuLuo) for Slay the Spire 2 v0.115.0 - multiplayer solo-seat projection + local-seat auto-play.'
            homepage    = 'https://github.com/YuuLuo/spire-advisor'
        }
        Write-Host "About: description + homepage -> upstream project"
    }
    catch {
        Write-Warning "Could not update description/homepage: $($_.Exception.Message)"
    }
    try {
        $topicHeaders = $headers.Clone()
        $topicHeaders['Accept'] = 'application/vnd.github+json'
        $null = Invoke-RestMethod -Method Put -Uri "$api/repos/$Owner/$Repo/topics" -Headers $topicHeaders `
            -Body ([Text.Encoding]::UTF8.GetBytes((@{
                names = @('slay-the-spire-2', 'slay-the-spire-2-mod', 'multiplayer', 'coop', 'game-ai', 'csharp', 'spireadvisor')
            } | ConvertTo-Json -Compress))) -ContentType 'application/json; charset=utf-8' -TimeoutSec 60
        Write-Host "About: 7 topics applied"
    }
    catch {
        Write-Warning "Could not set topics: $($_.Exception.Message)"
    }

    if ($SkipRelease) {
        Write-Host "Release creation skipped (-SkipRelease)."
        return
    }

    # --- release + asset ----------------------------------------------------
    # Release notes live in docs/release-notes/<tag>.md and are read as explicit UTF-8:
    # Windows PowerShell 5.1 reads BOM-less files with the ANSI code page, which would mangle them.
    $notesPath = Join-Path $root "docs\release-notes\$Tag.md"
    if (Test-Path -LiteralPath $notesPath) {
        $body = [IO.File]::ReadAllText($notesPath, [Text.Encoding]::UTF8).Trim()
        if ($body.Length -gt 0 -and $body[0] -eq [char]0xFEFF) { $body = $body.Substring(1) }
    } else {
        $body = "SpireAdvisor MP $Tag"
        Write-Warning "Release notes file not found: $notesPath"
    }

    $release = Invoke-Api POST "/repos/$Owner/$Repo/releases" @{
        tag_name = $Tag
        name     = "SpireAdvisor MP $Tag - co-op for Slay the Spire 2 v0.115.0"
        body     = $body
        draft    = $false
        prerelease = $false
    }
    Write-Host "Release: $($release.html_url)"

    $zip = Get-ChildItem -LiteralPath (Join-Path $root 'dist') -Filter 'SpireAdvisor-v*.zip' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $zip) {
        Write-Warning "No installer ZIP in dist\; upload it manually at $($release.html_url)"
        return
    }

    try {
        $uploadUrl = ($release.upload_url -replace '\{\?name,label\}', "?name=$([uri]::EscapeDataString($zip.Name))")
        $bytes = [IO.File]::ReadAllBytes($zip.FullName)
        $asset = Invoke-RestMethod -Method Post -Uri $uploadUrl -Headers @{
            Authorization = "token $Token"
            'User-Agent'  = 'spire-advisor-mp-publish'
            Accept        = 'application/vnd.github+json'
        } -Body $bytes -ContentType 'application/zip' -TimeoutSec 600
        Write-Host "Asset uploaded: $($asset.name) ($([math]::Round($asset.size/1KB)) KB)"
    }
    catch {
        Write-Warning "Asset upload failed ($($_.Exception.Message))."
        Write-Warning "Upload manually: $($release.html_url) -> $($zip.FullName)"
    }

    Write-Host ""
    Write-Host "Done: https://github.com/$Owner/$Repo"
    Write-Host "Reminder: revoke the PAT when you are finished."
}
finally {
    Pop-Location
}
