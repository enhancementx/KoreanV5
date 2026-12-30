$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location -LiteralPath $Root

$Version = [Guid]::NewGuid().ToString('N')
$Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText((Join-Path $Root 'commit.txt'), $Version, $Utf8NoBom)

$ExcludedFiles = @('manifest.json', 'make_manifest.ps1', 'upload.bat', 'README.md', 'loader.txt', '.gitignore')
$Files = @(Get-ChildItem -LiteralPath $Root -File -Recurse | Where-Object {
    $_.FullName -notmatch '[\\/]\.git[\\/]' -and
    $ExcludedFiles -notcontains $_.Name
} | ForEach-Object {
    $_.FullName.Substring($Root.Length).TrimStart([char[]]'\/') -replace '\\', '/'
} | Sort-Object)

$Manifest = [ordered]@{
    schema = 1
    repository = 'enhancementx/KoreanV5'
    branch = 'main'
    version = $Version
    files = $Files
}
$Json = $Manifest | ConvertTo-Json -Depth 5 -Compress
[System.IO.File]::WriteAllText((Join-Path $Root 'manifest.json'), $Json, $Utf8NoBom)
Write-Host "Manifest created: $($Files.Count) files, version $Version" -ForegroundColor Green
