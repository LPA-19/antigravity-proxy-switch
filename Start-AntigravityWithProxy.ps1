[CmdletBinding()]
param(
    [ValidateSet('Window', 'On', 'Off', 'Status', 'Start', 'Check')]
    [string] $Mode = 'Window',
    [string] $StatePath,
    [string] $ClashConfigPath = (Join-Path $env:USERPROFILE '.config\clash\config.yaml'),
    [string] $AntigravityPath,
    [switch] $PassThru
)

$ErrorActionPreference = 'Stop'
if (-not $StatePath) { $StatePath = Join-Path $PSScriptRoot 'launcher-state.json' }
$requiredEndpoints = @('https://oauth2.googleapis.com/token', 'https://daily-cloudcode-pa.googleapis.com/')
$checkingConnection = '正在通过 Clash 检查 Antigravity 的登录和模型连接…'
$checksPassed = 'Clash 代理连通，Antigravity 的登录和模型端点均收到 HTTPS 响应。'

function Get-ClashPort {
    if (Test-Path -LiteralPath $ClashConfigPath -PathType Leaf) {
        $lines = Get-Content -LiteralPath $ClashConfigPath
        foreach ($key in 'mixed-port', 'port') {
            $pattern = '^{0}:\s*[''"]?(\d{{1,5}})[''"]?\s*(?:#.*)?$' -f $key
            foreach ($line in $lines) {
                if ($line -match $pattern) {
                    $port = [int] $Matches[1]
                    if ($port -ge 1 -and $port -le 65535) { return $port }
                }
            }
        }
    }
    return $null
}

function Get-LauncherState {
    if (Test-Path -LiteralPath $StatePath -PathType Leaf) {
        $state = Get-Content -LiteralPath $StatePath -Raw | ConvertFrom-Json
        if ($state.enabled -isnot [bool]) { throw '开关状态文件无效。' }
        return $state.enabled
    }
    return $false
}

function Set-LauncherState([bool] $Enabled) {
    $newState = "$StatePath.$([guid]::NewGuid().ToString('N')).tmp"
    try {
        @{ enabled = $Enabled } | ConvertTo-Json -Compress | Set-Content -LiteralPath $newState -Encoding UTF8
        if ([IO.File]::Exists($StatePath)) {
            [IO.File]::Replace($newState, $StatePath, [NullString]::Value)
        }
        else {
            [IO.File]::Move($newState, $StatePath)
        }
    }
    finally {
        if ([IO.File]::Exists($newState)) { [IO.File]::Delete($newState) }
    }
}

function New-AntigravityStartInfo([string] $Path, [int] $Port, [bool] $Enabled) {
    $startInfo = [Diagnostics.ProcessStartInfo]::new($Path)
    $startInfo.WorkingDirectory = Split-Path -Parent $Path
    $startInfo.UseShellExecute = $false
    if ($Enabled) {
        $proxy = "http://127.0.0.1:$Port"
        $childEnvironment = $startInfo.EnvironmentVariables
        $childEnvironment['HTTP_PROXY'] = $proxy
        $childEnvironment['HTTPS_PROXY'] = $proxy
        $childEnvironment['ALL_PROXY'] = $proxy
        $childEnvironment['NO_PROXY'] = 'localhost,127.0.0.1,::1'
        $startInfo.Arguments = '--proxy-server={0} --proxy-bypass-list="localhost;127.0.0.1;[::1];<local>"' -f $proxy
    }
    return $startInfo
}

function Test-ProxiedEndpoint([int] $Port, [string] $Endpoint) {
    $curlPath = Join-Path $env:SystemRoot 'System32\curl.exe'
    $startInfo = New-AntigravityStartInfo -Path $curlPath -Port $Port -Enabled $true
    # Use the same proxy environment as the launched app and require an actual CONNECT.
    $startInfo.Arguments = '-q --silent --output NUL --write-out "%{{http_connect}}:%{{http_code}}" --connect-timeout 4 --max-time 7 "{0}"' -f $Endpoint
    $startInfo.RedirectStandardOutput = $true
    $startInfo.CreateNoWindow = $true
    for ($retry = 0; $retry -lt 2; $retry++) {
        $probe = [Diagnostics.Process]::Start($startInfo)
        try {
            $result = $probe.StandardOutput.ReadToEnd()
            $probe.WaitForExit()
            if ($probe.ExitCode -eq 0 -and $result -match '^200:(?!429)[234][0-9]{2}$') { return $true }
        }
        finally { $probe.Dispose() }
    }
    return $false
}

function Test-ClashEndpoints([int] $Port) {
    if (-not $Port) { throw '找不到 Clash 的 HTTP 或混合代理端口。请确认 Clash 已安装且配置了端口。' }
    foreach ($target in $requiredEndpoints) {
        if (-not (Test-ProxiedEndpoint -Port $Port -Endpoint $target)) {
            $hostName = ([uri] $target).Host
            throw "Clash 127.0.0.1:$Port 未能访问 $hostName。请确认 Clash 正在运行，或切换节点后重试。"
        }
    }
}

function Start-Antigravity([bool] $Enabled, [int] $Port) {
    $appPath = $AntigravityPath
    if (-not $appPath) { $appPath = Join-Path $env:LOCALAPPDATA 'Programs\antigravity\Antigravity.exe' }
    if (-not (Test-Path -LiteralPath $appPath -PathType Leaf)) { throw '找不到已安装的 Antigravity。' }
    $sessionId = (Get-Process -Id $PID).SessionId
    $running = Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($appPath)) -ErrorAction SilentlyContinue |
        Where-Object { $_.SessionId -eq $sessionId -and $_.Path -eq $appPath }
    if ($running) { throw 'Antigravity 还在运行。请在应用菜单或系统托盘里完全退出，再点「启动 Antigravity」。' }
    if ($Enabled) { Test-ClashEndpoints -Port $Port }
    $startInfo = New-AntigravityStartInfo -Path $appPath -Port $Port -Enabled $Enabled
    # Give Electron independent standard handles so logging can outlive the launcher.
    $startInfo.EnvironmentVariables['ANTIGRAVITY_LAUNCH_EXE'] = $startInfo.FileName
    $startInfo.FileName = Join-Path $env:SystemRoot 'System32\cmd.exe'
    $startInfo.Arguments = '/d /v:off /c start "" /b "%ANTIGRAVITY_LAUNCH_EXE%" {0} < NUL > NUL 2>&1' -f $startInfo.Arguments
    $startInfo.CreateNoWindow = $true
    $process = [Diagnostics.Process]::Start($startInfo)
    try {
        if ($process.WaitForExit(3000) -and $process.ExitCode -ne 0) { throw 'Windows 无法启动 Antigravity。' }
    }
    finally { $process.Dispose() }
}

if ($Mode -ne 'Window') {
    switch ($Mode) {
        'On' { Set-LauncherState -Enabled $true }
        'Off' { Set-LauncherState -Enabled $false }
        'Check' { Test-ClashEndpoints -Port (Get-ClashPort) }
        'Start' { Start-Antigravity -Enabled (Get-LauncherState) -Port (Get-ClashPort) }
    }
    $status = [pscustomobject]@{ Enabled = Get-LauncherState; ProxyPort = Get-ClashPort }
    if ($PassThru) { return $status }
    $stateLabel = if ($status.Enabled) { '开启' } else { '关闭（跟随 Windows 原有网络设置）' }
    Write-Host "Antigravity 专用代理已$stateLabel。"
    if ($status.ProxyPort) { Write-Host "Clash 端口：127.0.0.1:$($status.ProxyPort)" }
    if ($Mode -eq 'Check') { Write-Host $checksPassed }
    return
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

$form = [Windows.Forms.Form]::new()
$form.Text = 'Antigravity 代理开关'
$form.ClientSize = [Drawing.Size]::new(490, 212)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.Font = [Drawing.Font]::new('Microsoft YaHei UI', 10)

$proxySwitch = [Windows.Forms.CheckBox]::new()
$proxySwitch.Text = '开启 Antigravity 专用代理'
$proxySwitch.AutoSize = $true
$proxySwitch.Location = [Drawing.Point]::new(22, 20)
$proxySwitch.Checked = Get-LauncherState
$form.Controls.Add($proxySwitch)

$localPort = Get-ClashPort
$portLabel = [Windows.Forms.Label]::new()
$portLabel.Text = if ($localPort) { "Clash 混合或 HTTP 端口 127.0.0.1:$localPort" } else { '找不到 Clash 混合或 HTTP 端口' }
$portLabel.AutoSize = $true
$portLabel.Location = [Drawing.Point]::new(23, 52)
$form.Controls.Add($portLabel)

$message = [Windows.Forms.Label]::new()
$message.Location = [Drawing.Point]::new(22, 92)
$message.Size = [Drawing.Size]::new(450, 64)
$message.Text = '开关设置在下次从这里启动时生效。关闭时跟随 Windows 原有网络设置。'
$form.Controls.Add($message)

$launchButton = [Windows.Forms.Button]::new()
$launchButton.Text = '启动 Antigravity'
$launchButton.Location = [Drawing.Point]::new(22, 160)
$launchButton.Size = [Drawing.Size]::new(153, 34)
$form.AcceptButton = $launchButton
$form.Controls.Add($launchButton)

$checkButton = [Windows.Forms.Button]::new()
$checkButton.Text = '检查连接'
$checkButton.Location = [Drawing.Point]::new(187, 160)
$checkButton.Size = [Drawing.Size]::new(110, 34)
$form.Controls.Add($checkButton)

$proxySwitch.Add_CheckedChanged({
    try {
        Set-LauncherState -Enabled $proxySwitch.Checked
        $message.Text = '已保存。当前已打开的 Antigravity 需完全退出，设置将在下次启动时应用。'
    }
    catch { $message.Text = $_.Exception.Message }
})

$launchButton.Add_Click({
    $launchButton.Enabled = $false
    $checkButton.Enabled = $false
    $proxySwitch.Enabled = $false
    $message.Text = if ($proxySwitch.Checked) { $checkingConnection } else { '正在启动 Antigravity…' }
    $form.Refresh()
    try {
        Start-Antigravity -Enabled $proxySwitch.Checked -Port (Get-ClashPort)
        $form.Close()
    }
    catch { $message.Text = $_.Exception.Message }
    finally {
        $launchButton.Enabled = $true
        $checkButton.Enabled = $true
        $proxySwitch.Enabled = $true
    }
})

$checkButton.Add_Click({
    $launchButton.Enabled = $false
    $checkButton.Enabled = $false
    $message.Text = $checkingConnection
    $form.Refresh()
    try {
        Test-ClashEndpoints -Port (Get-ClashPort)
        $message.Text = $checksPassed
    }
    catch { $message.Text = $_.Exception.Message }
    finally {
        $checkButton.Enabled = $true
        $launchButton.Enabled = $true
    }
})

try { [void] $form.ShowDialog() }
finally { $form.Dispose() }
