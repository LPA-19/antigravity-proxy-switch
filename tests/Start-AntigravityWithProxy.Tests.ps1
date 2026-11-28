$ErrorActionPreference = 'Stop'
$launcher = Join-Path (Split-Path -Parent $PSScriptRoot) 'Start-AntigravityWithProxy.ps1'
if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) {
    throw 'The desktop launcher does not yet support app-scoped proxy settings.'
}

$null = & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $launcher -Mode Status
if ($LASTEXITCODE -ne 0) { throw 'The desktop PowerShell entry point must find its state file without an explicit path.' }

$testDir = Join-Path $PSScriptRoot ('.launcher-test-' + [guid]::NewGuid().ToString('N'))
$stateFile = Join-Path $testDir 'state.json'
$clashConfig = Join-Path $testDir 'config.yaml'
$savedNoProxy = $env:NO_PROXY
$savedHttpsProxy = $env:HTTPS_PROXY
$savedAllProxy = $env:ALL_PROXY

try {
    New-Item -ItemType Directory -Path $testDir | Out-Null
    Set-Content -LiteralPath $clashConfig -Value @('port: 8000', 'mixed-port: 17890')
    $inheritedBypass = 'intranet.example,127.0.0.1,api.example.net:443,.example.org,*.example.com,*'
    $env:NO_PROXY = $inheritedBypass
    $env:HTTPS_PROXY = 'http://example.invalid:8080'
    $env:ALL_PROXY = 'socks5://example.invalid:1080'

    $status = . $launcher -Mode Status -StatePath $stateFile -ClashConfigPath $clashConfig -PassThru
    if ($status.Enabled -or $status.ProxyPort -ne 17890 -or (Test-Path -LiteralPath $stateFile)) {
        throw 'Status must discover the mixed port without changing the default off state.'
    }

    $enabled = & $launcher -Mode On -StatePath $stateFile -ClashConfigPath $clashConfig -PassThru
    $status = & $launcher -Mode Status -StatePath $stateFile -ClashConfigPath $clashConfig -PassThru
    if (-not $enabled.Enabled -or -not $status.Enabled) { throw 'The on state must survive a new launcher invocation.' }

    $appPath = (Get-Process -Id $PID).Path
    $enabledStart = New-AntigravityStartInfo -Path $appPath -Port 17890 -Enabled $true
    $enabledEnv = $enabledStart.EnvironmentVariables
    if ($enabledStart.UseShellExecute -or $enabledEnv['HTTP_PROXY'] -ne 'http://127.0.0.1:17890' -or
        $enabledEnv['HTTPS_PROXY'] -ne 'http://127.0.0.1:17890' -or
        $enabledEnv['ALL_PROXY'] -ne 'http://127.0.0.1:17890' -or
        $enabledEnv['NO_PROXY'] -ne 'localhost,127.0.0.1,::1' -or
        $enabledStart.Arguments -notmatch '--proxy-server=http://127\.0\.0\.1:17890' -or
        $env:HTTPS_PROXY -ne 'http://example.invalid:8080' -or $env:ALL_PROXY -ne 'socks5://example.invalid:1080' -or
        $env:NO_PROXY -ne $inheritedBypass) {
        throw 'The app must use the same Clash port for all proxy variables and allow loopback locally without inheriting external exclusions.'
    }

    $disabled = & $launcher -Mode Off -StatePath $stateFile -ClashConfigPath $clashConfig -PassThru
    $disabledStart = New-AntigravityStartInfo -Path $appPath -Port 17890 -Enabled $disabled.Enabled
    if ($disabled.Enabled -or $disabledStart.Arguments -or
        $disabledStart.EnvironmentVariables['HTTPS_PROXY'] -ne 'http://example.invalid:8080' -or
        $disabledStart.EnvironmentVariables['ALL_PROXY'] -ne 'socks5://example.invalid:1080' -or
        $disabledStart.EnvironmentVariables['NO_PROXY'] -ne $inheritedBypass) {
        throw 'Off must restore the normal inherited settings on the next launch.'
    }

    Write-Host 'PASS: launcher state, Clash port discovery, proxy isolation, loopback bypass, and normal launch.'
}
finally {
    $env:NO_PROXY = $savedNoProxy
    $env:HTTPS_PROXY = $savedHttpsProxy
    $env:ALL_PROXY = $savedAllProxy
    foreach ($testFile in $stateFile, $clashConfig) {
        if (Test-Path -LiteralPath $testFile) { Remove-Item -LiteralPath $testFile -Force }
    }
    if (Test-Path -LiteralPath $testDir) { Remove-Item -LiteralPath $testDir }
}
