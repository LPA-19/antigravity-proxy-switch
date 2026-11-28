[CmdletBinding()]
param(
    [string] $SourceRoot,

    [string] $DesktopPath = [Environment]::GetFolderPath('Desktop'),

    [string] $InstallRoot = (Join-Path $env:LOCALAPPDATA 'AntigravityProxyToggle'),

    [switch] $PassThru
)

$ErrorActionPreference = 'Stop'
if (-not $SourceRoot) { $SourceRoot = $PSScriptRoot }
$requiredFiles = @(
    'Start-AntigravityWithProxy.ps1',
    'Antigravity代理开关.cmd',
    'Antigravity代理状态.cmd'
)

foreach ($fileName in $requiredFiles) {
    $sourcePath = Join-Path $SourceRoot $fileName
    if (-not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) {
        throw "Required package file is missing: $fileName"
    }
}

New-Item -ItemType Directory -Path $InstallRoot -Force | Out-Null
New-Item -ItemType Directory -Path $DesktopPath -Force | Out-Null

foreach ($fileName in $requiredFiles) {
    Copy-Item -LiteralPath (Join-Path $SourceRoot $fileName) -Destination (Join-Path $InstallRoot $fileName) -Force
}

$shell = New-Object -ComObject WScript.Shell

$toggleShortcutPath = Join-Path $DesktopPath 'Antigravity代理开关.lnk'
$toggleShortcut = $shell.CreateShortcut($toggleShortcutPath)
$toggleShortcut.TargetPath = Join-Path $InstallRoot 'Antigravity代理开关.cmd'
$toggleShortcut.WorkingDirectory = $InstallRoot
$toggleShortcut.IconLocation = "$env:SystemRoot\System32\shell32.dll,238"
$toggleShortcut.Save()

$statusShortcutPath = Join-Path $DesktopPath 'Antigravity代理状态.lnk'
$statusShortcut = $shell.CreateShortcut($statusShortcutPath)
$statusShortcut.TargetPath = Join-Path $InstallRoot 'Antigravity代理状态.cmd'
$statusShortcut.WorkingDirectory = $InstallRoot
$statusShortcut.IconLocation = "$env:SystemRoot\System32\shell32.dll,167"
$statusShortcut.Save()

$result = [pscustomobject]@{
    InstallRoot        = $InstallRoot
    ToggleShortcutPath = $toggleShortcutPath
    StatusShortcutPath = $statusShortcutPath
}

if ($PassThru) {
    $result
}
else {
    Write-Host 'Antigravity proxy toggle was installed successfully.'
    Write-Host "Install directory: $InstallRoot"
    Write-Host "Desktop shortcuts: $toggleShortcutPath, $statusShortcutPath"
}
