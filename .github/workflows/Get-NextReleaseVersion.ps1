param(
    [string]$VersionFile = 'C:\actions-runner\_work\duimp\version.txt'
)

$ErrorActionPreference = 'Stop'
$currentVersion = (Get-Content -LiteralPath $VersionFile -Raw).Trim()
if ($currentVersion -notmatch '^(?<series>\d+\.\d+\.\d+)\.(?<build>\d+)$') {
    throw "Invalid version in version file ($VersionFile): $currentVersion"
}

$series = $Matches.series
$latestBuild = [int]$Matches.build
$tagPattern = '\srefs/tags/Duimp-' + [regex]::Escape($series) + '\.(\d+)$'
$remoteTags = git ls-remote --refs --tags origin
if ($LASTEXITCODE -ne 0) {
    throw 'Could not read release tags from origin.'
}

foreach ($tag in $remoteTags) {
    if ($tag -match $tagPattern) {
        $latestBuild = [Math]::Max($latestBuild, [int]$Matches[1])
    }
}

if ($latestBuild -ge 65535) {
    throw "Version series $series has reached the Windows file version build limit."
}

$nextVersion = "$series.$($latestBuild + 1)"
Write-Host "Release version: $nextVersion"
[IO.File]::AppendAllText($env:GITHUB_OUTPUT, "version=$nextVersion" + [Environment]::NewLine)
