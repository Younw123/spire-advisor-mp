<#
.SYNOPSIS
    Create the GitHub repository and push this fork.

.DESCRIPTION
    GitHub no longer accepts account passwords for git operations. This script uses a Personal Access Token (PAT)
    through an ephemeral HTTP header, so the token never lands in .git/config or the remote URL.

    Preferred: create a fine-grained PAT with "Contents: Read and write" + "Administration: Read and write"
    for your account (or a classic PAT with the "repo" scope), then either
        - run:  $env:GITHUB_TOKEN = "ghp_..."; .\scripts\publish.ps1
        - or pass -Token (prompted securely if omitted)
    Revoke the token on GitHub as soon as the push finishes.

.PARAMETER Owner
    GitHub user or organization. Defaults to the authenticated user.

.PARAMETER Repo
    Repository name. Default: spire-advisor-mp

.PARAMETER Private
    Create the repository as private.

.EXAMPLE
    .\scripts\publish.ps1 -Repo spire-advisor-mp
#>
param(
    [string]$Owner = "",
    [string]$Repo = "spire-advisor-mp",
    [switch]$Private,
    [string]$Token = "",
    [string]$Description = "Unofficial co-op build of SpireAdvisor for Slay the Spire 2 v0.115.0 (multiplayer solo-seat projection + local auto-play)"
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Push-Location $root
try {
    if (-not (Test-Path '.git')) { throw "Not a git repository. Run 'git init' first (or run this from the repo root)." }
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

    # 1) Who am I
    $me = Invoke-RestMethod -Uri 'https://api.github.com/user' -Headers $headers
    if (-not $Owner) { $Owner = $me.login }
    Write-Host "Authenticated as $($me.login); target repo: $Owner/$Repo"

    # 2) Create the repository (ignore 422 = already exists)
    $body = @{
        name        = $Repo
        description = $Description
        private     = [bool]$Private
        has_issues  = $true
        has_wiki    = $false
    } | ConvertTo-Json
    try {
        $null = Invoke-RestMethod -Method Post -Uri 'https://api.github.com/user/repos' -Headers $headers -Body $body -ContentType 'application/json'
        Write-Host "Created $Owner/$Repo"
    }
    catch {
        if ($_.Exception.Response.StatusCode.value__ -eq 422) { Write-Host "Repository already exists, continuing." }
        else { throw }
    }

    # 3) Remote + push with an ephemeral auth header (never stored on disk)
    $url = "https://github.com/$Owner/$Repo.git"
    $existing = git remote
    if ($existing -contains 'origin') { git remote set-url origin $url } else { git remote add origin $url }

    $basic = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("x-access-token:$Token"))
    git -c "http.https://github.com/.extraheader=AUTHORIZATION: basic $basic" push -u origin HEAD
    if ($LASTEXITCODE -ne 0) { throw "git push failed (exit $LASTEXITCODE)" }

    # Push the release tag too (only when it exists locally)
    if (git tag -l 'v1.9.0-mp.1') {
        git -c "http.https://github.com/.extraheader=AUTHORIZATION: basic $basic" push origin v1.9.0-mp.1
        if ($LASTEXITCODE -ne 0) { Write-Warning "tag push failed; run: git push origin v1.9.0-mp.1" }
    }

    Write-Host ""
    Write-Host "Pushed: https://github.com/$Owner/$Repo"
    Write-Host "Tag:    https://github.com/$Owner/$Repo/releases/tag/v1.9.0-mp.1"
    Write-Host ""
    Write-Host "Last step - publish the release asset:"
    Write-Host "  https://github.com/$Owner/$Repo/releases/new?tag=v1.9.0-mp.1"
    Write-Host "  Upload: dist\SpireAdvisor-v1.9.0-mp.1-STS2-v0.115.0.zip"
    Write-Host ""
    Write-Host "Reminder: revoke the PAT you just used."
}
finally {
    Pop-Location
}
