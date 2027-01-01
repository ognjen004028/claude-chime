param(
    [Parameter(Mandatory)][ValidateSet('start', 'done', 'attention', 'error')][string]$Kind,
    [switch]$DryRun
)
# Must stay silent: Claude Code adds UserPromptSubmit output to the conversation, which costs tokens.
. (Join-Path $PSScriptRoot 'common.ps1')

function Test-ClaudeFocused {
    Add-Type -Namespace Chime -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
'@
    $processId = [uint32]0
    [void][Chime.Win]::GetWindowThreadProcessId([Chime.Win]::GetForegroundWindow(), [ref]$processId)
    (Get-Process -Id $processId -ErrorAction SilentlyContinue).ProcessName -eq 'claude'
}

function Get-SkipReason($Config, [string]$StampPath) {
    if (-not $Config.enabled) { return 'disabled' }
    if (-not $Config["${Kind}Enabled"]) { return "$Kind disabled" }
    if ($Config.quietEnabled -and (Test-QuietTime $Config.quietFrom $Config.quietTo (Get-Date))) { return 'quiet hours' }
    if ($Kind -eq 'done' -and $Config.minSeconds -gt 0 -and (Test-Path -LiteralPath $StampPath)) {
        $elapsed = (Get-Date) - (Get-Item -LiteralPath $StampPath).LastWriteTime
        if ($elapsed.TotalSeconds -lt $Config.minSeconds) { return 'short task' }
    }
    if (-not (Test-Path -LiteralPath $Config["${Kind}Sound"])) { return 'sound file missing' }
    if ($Config.skipWhenFocused -and (Test-ClaudeFocused)) { return 'Claude focused' }
}

function Invoke-Sound([string]$Path, [int]$Volume) {
    Add-Type -AssemblyName PresentationCore, WindowsBase
    $frame = New-Object System.Windows.Threading.DispatcherFrame
    $stop = { $frame.Continue = $false }
    $player = New-Object System.Windows.Media.MediaPlayer
    $player.add_MediaEnded($stop)
    $player.add_MediaFailed($stop)
    $limit = New-Object System.Windows.Threading.DispatcherTimer
    $limit.Interval = [timespan]::FromSeconds(10)
    $limit.add_Tick($stop)
    $player.Volume = $Volume / 100
    $player.Open([uri]$Path)
    $player.Play()
    $limit.Start()
    [System.Windows.Threading.Dispatcher]::PushFrame($frame)
    $player.Close()
}

$config = Get-ChimeConfig
$session = ([Console]::In.ReadToEnd() | ConvertFrom-Json).session_id -replace '[^\w-]', ''
$stateDir = Join-Path $ChimeRoot 'state'
$stampPath = Join-Path $stateDir "$session.stamp"

if ($Kind -eq 'start') {
    if ($config.minSeconds -gt 0) {
        [void][IO.Directory]::CreateDirectory($stateDir)
        [IO.File]::WriteAllText($stampPath, '')
        Get-ChildItem -LiteralPath $stateDir -Filter *.stamp |
            Where-Object LastWriteTime -lt (Get-Date).AddDays(-2) |
            Remove-Item -ErrorAction SilentlyContinue
    }
    exit 0
}

$skip = Get-SkipReason $config $stampPath
if ($DryRun) {
    if ($skip) { "skip: $skip" } else { "play: $($config["${Kind}Sound"])" }
} elseif (-not $skip) {
    Invoke-Sound $config["${Kind}Sound"] $config["${Kind}Volume"]
}
exit 0
