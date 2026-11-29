# Antigravity Proxy Switch

[中文](#中文) · [English](#english) · [Releases](https://github.com/LPA-19/antigravity-proxy-switch/releases)

## 中文

Windows 上的 Antigravity 桌面启动开关。需要 Windows PowerShell 5.1、Windows 自带的 `curl.exe`、已安装的 Antigravity，以及正在运行的 Clash HTTP 或混合代理。

### 使用

日常使用只需正常开启 Clash，确保本机 HTTP 或混合代理端口可用。**无需开启 TUN 模式。** 从本开关启用代理并启动 Antigravity，即可正常打开应用并使用模型对话。

1. 下载并解压便携版 ZIP，也可以从源码 ZIP 运行。 [下载便携版](https://github.com/LPA-19/antigravity-proxy-switch/releases/latest) · [下载源码](https://github.com/LPA-19/antigravity-proxy-switch/archive/refs/heads/main.zip)
2. 双击 `Antigravity代理开关.cmd` 打开开关。双击 `一键部署到桌面.cmd` 可安装桌面快捷方式。
3. 先完全退出已经打开的 Antigravity，再选择代理状态并点击「启动 Antigravity」。可单独点击「检查连接」。

开启时，启动器把代理变量传给 Antigravity 及其子进程，并保留本机回环连接。关闭后，从同一入口启动会继承原有 Windows 网络环境。开关会保存状态。

默认从 `%USERPROFILE%\.config\clash\config.yaml` 读取端口，优先使用 `mixed-port`，其次使用 `port`。Clash 配置位置或 Antigravity 安装位置不同，可用 PowerShell 指定路径。下方命令同时列出了桌面安装和连接检查方法。

检查会验证经由 Clash 的 HTTPS 隧道及 Antigravity 登录和模型端点的响应。账号登录、模型授权和第三方插件需要各自在应用中验证。

## English

A Windows launcher for Antigravity with an app-scoped Clash proxy switch. It requires Windows PowerShell 5.1, Windows `curl.exe`, a local Antigravity installation, and a running Clash HTTP or mixed proxy.

### Usage

For everyday use, run Clash with a working local HTTP or mixed proxy. **TUN mode is not required.** Enable the proxy in this launcher and start Antigravity to open the app and use model chat.

1. Extract the portable ZIP or run the launcher from the extracted source ZIP. [Download portable ZIP](https://github.com/LPA-19/antigravity-proxy-switch/releases/latest) · [Download source](https://github.com/LPA-19/antigravity-proxy-switch/archive/refs/heads/main.zip)
2. Open `Antigravity代理开关.cmd` to launch the switch. Run `一键部署到桌面.cmd` to add desktop shortcuts.
3. Fully quit Antigravity if it is open. Set the switch and select **启动 Antigravity** to launch. Select **检查连接** to run the check independently.

With the switch on, Antigravity and its child processes receive the proxy environment and retain local loopback access. With the switch off, the launch inherits the existing Windows network environment. The launcher saves the selected state.

The launcher reads `%USERPROFILE%\.config\clash\config.yaml`, preferring `mixed-port` and falling back to `port`. Use the commands below to install shortcuts, check connectivity, or specify a different configuration or executable path.

The connection check verifies HTTPS tunneling through Clash and responses from Antigravity's sign-in and model endpoints. Account access, model authorization, and third-party plugins can be verified separately in Antigravity.

## PowerShell

```powershell
# Install desktop shortcuts
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install-AntigravityProxyToggle.ps1

# Check connectivity through the configured proxy
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Start-AntigravityWithProxy.ps1 -Mode Check

# Open the switch with custom paths
powershell.exe -NoProfile -Sta -ExecutionPolicy Bypass -File .\Start-AntigravityWithProxy.ps1 -ClashConfigPath 'C:\path\to\config.yaml' -AntigravityPath 'C:\path\to\Antigravity.exe'
```

## Tests

Run from the repository root on Windows. The tests cover state changes, port selection, proxy environment isolation, and desktop shortcut creation in a test directory.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Start-AntigravityWithProxy.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Install-AntigravityProxyToggle.Tests.ps1
```

## License

[MIT](LICENSE). This is an independent project.
