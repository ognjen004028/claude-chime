param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'

$claudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }
$settingsPath = Join-Path $claudeDir 'settings.json'
$hookScript = Join-Path $PSScriptRoot 'chime.ps1'
$shortcutPath = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Claude Chime.lnk'
$events = [ordered]@{
    UserPromptSubmit  = 'start'
    Stop              = 'done'
    PermissionRequest = 'attention'
    StopFailure       = 'error'
}

$settings = [pscustomobject]@{}
if (Test-Path -LiteralPath $settingsPath) {
    $text = [IO.File]::ReadAllText($settingsPath)
    if ($text.Trim()) { $settings = $text | ConvertFrom-Json }
    Copy-Item -LiteralPath $settingsPath "$settingsPath.chime-backup"
}
if (-not $settings.hooks) { $settings | Add-Member hooks ([pscustomobject]@{}) -Force }

foreach ($event in $events.Keys) {
    $groups = @($settings.hooks.$event | Where-Object { $_ -and -not ($_.hooks | Where-Object { $_.args -contains $hookScript }) })
    if (-not $Uninstall) {
        $groups += [pscustomobject]@{
            hooks = @([pscustomobject]@{
                type    = 'command'
                command = 'powershell.exe'
                args    = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', $hookScript, '-Kind', $events[$event])
                async   = $true
                timeout = 15
            })
        }
    }
    if ($groups.Count) { $settings.hooks | Add-Member $event $groups -Force }
    else { $settings.hooks.PSObject.Properties.Remove($event) }
}
if (-not @($settings.hooks.PSObject.Properties).Count) { $settings.PSObject.Properties.Remove('hooks') }

[void][IO.Directory]::CreateDirectory($claudeDir)
[IO.File]::WriteAllText($settingsPath, ($settings | ConvertTo-Json -Depth 100))

if ($Uninstall) {
    Remove-Item -LiteralPath $shortcutPath -ErrorAction SilentlyContinue
    "Claude Chime is uninstalled. You can now delete $PSScriptRoot"
    return
}

$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcutPath)
$shortcut.TargetPath = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$shortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$(Join-Path $PSScriptRoot 'settings.ps1')`""
$shortcut.IconLocation = "$env:WINDIR\System32\mmsys.cpl,0"
$shortcut.WindowStyle = 7
$shortcut.Save()
'Claude Chime is installed. Start a new Claude Code session to hear it, and open "Claude Chime" from the Start menu to change settings.'
