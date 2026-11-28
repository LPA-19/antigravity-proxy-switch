$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$installer = Join-Path $root 'Install-AntigravityProxyToggle.ps1'
$testRoot = Join-Path $PSScriptRoot ('.tmp-portable-install-' + [guid]::NewGuid().ToString('N'))
$desktopPath = Join-Path $testRoot 'Desktop'
$installRoot = Join-Path $testRoot 'LocalAppData\AntigravityProxyToggle'

function Assert-True {
    param(
        [Parameter(Mandatory)] [bool] $Condition,
        [Parameter(Mandatory)] [string] $Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

New-Item -ItemType Directory -Path $testRoot | Out-Null
New-Item -ItemType Directory -Path $desktopPath -Force | Out-Null

try {
    $result = & $installer `
        -SourceRoot $root `
        -DesktopPath $desktopPath `
        -InstallRoot $installRoot `
        -PassThru

    Assert-True (Test-Path -LiteralPath (Join-Path $installRoot 'Start-AntigravityWithProxy.ps1')) 'Installer should copy the app-scoped launcher used by the shortcut.'
    Assert-True (Test-Path -LiteralPath (Join-Path $installRoot 'Antigravity代理开关.cmd')) 'Installer should copy the toggle launcher.'
    Assert-True (Test-Path -LiteralPath (Join-Path $installRoot 'Antigravity代理状态.cmd')) 'Installer should copy the status launcher.'
    Assert-True (Test-Path -LiteralPath (Join-Path $desktopPath 'Antigravity代理开关.lnk')) 'Installer should create the toggle desktop shortcut.'
    Assert-True (Test-Path -LiteralPath (Join-Path $desktopPath 'Antigravity代理状态.lnk')) 'Installer should create the status desktop shortcut.'

    $shell = New-Object -ComObject WScript.Shell
    $toggleShortcut = $shell.CreateShortcut((Join-Path $desktopPath 'Antigravity代理开关.lnk'))
    $statusShortcut = $shell.CreateShortcut((Join-Path $desktopPath 'Antigravity代理状态.lnk'))
    Assert-True ($toggleShortcut.TargetPath -eq (Join-Path $installRoot 'Antigravity代理开关.cmd')) 'Toggle shortcut should target the portable install directory.'
    Assert-True ($statusShortcut.TargetPath -eq (Join-Path $installRoot 'Antigravity代理状态.cmd')) 'Status shortcut should target the portable install directory.'
    Assert-True ($result.InstallRoot -eq $installRoot) 'Installer should report the actual install directory.'

    Write-Host 'PASS: Portable installer copies files and creates working shortcuts.'
}
finally {
    if (Test-Path -LiteralPath $testRoot) {
        $testDirectory = Get-Item -LiteralPath $testRoot
        $testPrefix = (Resolve-Path -LiteralPath $PSScriptRoot).ProviderPath.TrimEnd('\') + '\.tmp-portable-install-'
        if (-not $testDirectory.FullName.StartsWith($testPrefix, [StringComparison]::OrdinalIgnoreCase) -or
            ($testDirectory.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'Refusing to remove a directory outside the installer test workspace.'
        }
        Remove-Item -LiteralPath $testDirectory.FullName -Recurse -Force
    }
}
