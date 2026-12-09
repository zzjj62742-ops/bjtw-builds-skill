param(
    [Parameter(Mandatory = $true)]
    [string[]]$Files,

    [Parameter(Mandatory = $true)]
    [string]$Message,

    [string]$Repo = "zzjj62742-ops/bjtw-builds-skill",

    [string]$Branch = "main"
)

$ErrorActionPreference = "Stop"

$GhCmd = Get-Command gh -ErrorAction SilentlyContinue
if ($GhCmd) {
    $GhExe = $GhCmd.Source
} elseif (Test-Path "C:\Program Files\GitHub CLI\gh.exe") {
    $GhExe = "C:\Program Files\GitHub CLI\gh.exe"
} else {
    throw "GitHub CLI (gh.exe) not found."
}

$SkillRoot = Split-Path -Parent $PSScriptRoot

function Invoke-GhJson {
    param(
        [string]$Endpoint,
        [string]$Method,
        [hashtable]$Body
    )
    $tmp = [System.IO.Path]::GetTempFileName()
    try {
        $json = $Body | ConvertTo-Json -Depth 10 -Compress
        [System.IO.File]::WriteAllText($tmp, $json, [System.Text.UTF8Encoding]::new($false))
        $out = & $GhExe api -X $Method $Endpoint --input $tmp
        if ($LASTEXITCODE -ne 0) {
            throw "gh api $Method $Endpoint failed with exit code $LASTEXITCODE"
        }
        return ($out | ConvertFrom-Json)
    } finally {
        if (Test-Path $tmp) {
            Remove-Item -Force $tmp -ErrorAction SilentlyContinue
        }
    }
}

$ref = & $GhExe api "repos/$Repo/git/ref/heads/$Branch" | ConvertFrom-Json
if ($LASTEXITCODE -ne 0) {
    throw "Failed to fetch ref heads/$Branch"
}
$headSha = $ref.object.sha

$headCommit = & $GhExe api "repos/$Repo/git/commits/$headSha" | ConvertFrom-Json
if ($LASTEXITCODE -ne 0) {
    throw "Failed to fetch commit $headSha"
}
$baseTreeSha = $headCommit.tree.sha

$expandedFiles = $Files | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' }

$treeEntries = New-Object System.Collections.ArrayList
foreach ($f in $expandedFiles) {
    $rel = ($f -replace '\\', '/').TrimStart('./')
    $fullPath = Join-Path $SkillRoot ($rel -replace '/', '\')
    if (-not (Test-Path $fullPath)) {
        throw "Local file not found: $fullPath"
    }
    $bytes = [System.IO.File]::ReadAllBytes($fullPath)
    $b64 = [Convert]::ToBase64String($bytes)
    $blob = Invoke-GhJson -Endpoint "repos/$Repo/git/blobs" -Method "POST" -Body @{
        content  = $b64
        encoding = "base64"
    }
    [void]$treeEntries.Add(@{
        path = $rel
        mode = "100644"
        type = "blob"
        sha  = $blob.sha
    })
}

$newTree = Invoke-GhJson -Endpoint "repos/$Repo/git/trees" -Method "POST" -Body @{
    base_tree = $baseTreeSha
    tree      = $treeEntries.ToArray()
}

$newCommit = Invoke-GhJson -Endpoint "repos/$Repo/git/commits" -Method "POST" -Body @{
    message = $Message
    tree    = $newTree.sha
    parents = @($headSha)
}

[void](Invoke-GhJson -Endpoint "repos/$Repo/git/refs/heads/$Branch" -Method "PATCH" -Body @{
    sha = $newCommit.sha
})

Write-Output "Synced $($treeEntries.Count) file(s) to https://github.com/$Repo/commit/$($newCommit.sha)"
