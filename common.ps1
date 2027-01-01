$ChimeRoot = $PSScriptRoot
$ConfigPath = Join-Path $ChimeRoot 'config.json'

function Get-ChimeConfig {
    $config = [ordered]@{
        enabled          = $true
        minSeconds       = 0
        skipWhenFocused  = $false
        quietEnabled     = $false
        quietFrom        = '22:00'
        quietTo          = '08:00'
        doneEnabled      = $true
        doneSound        = Join-Path $ChimeRoot 'sounds\Soft chime.wav'
        doneVolume       = 40
        attentionEnabled = $true
        attentionSound   = Join-Path $ChimeRoot 'sounds\Gentle rise.wav'
        attentionVolume  = 40
        errorEnabled     = $true
        errorSound       = Join-Path $ChimeRoot 'sounds\Low fall.wav'
        errorVolume      = 40
    }
    if (Test-Path -LiteralPath $ConfigPath) {
        try {
            $saved = [IO.File]::ReadAllText($ConfigPath) | ConvertFrom-Json
            foreach ($key in @($config.Keys)) {
                if ($null -ne $saved.$key) { $config[$key] = $saved.$key }
            }
        } catch { }
    }
    $config
}

function Save-ChimeConfig($Config) {
    [IO.File]::WriteAllText($ConfigPath, ($Config | ConvertTo-Json))
}

function Test-QuietTime([string]$From, [string]$To, [datetime]$Now) {
    $start = [timespan]$From
    $end = [timespan]$To
    $time = $Now.TimeOfDay
    if ($start -le $end) { return ($time -ge $start -and $time -lt $end) }
    $time -ge $start -or $time -lt $end
}
