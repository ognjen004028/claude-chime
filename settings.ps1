. (Join-Path $PSScriptRoot 'common.ps1')
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Claude Chime" Width="500" SizeToContent="Height" ResizeMode="CanMinimize"
        WindowStartupLocation="CenterScreen" Background="#FAF9F5" FontFamily="Segoe UI" FontSize="13">
  <Window.Resources>
    <Style TargetType="CheckBox"><Setter Property="VerticalAlignment" Value="Center"/><Setter Property="VerticalContentAlignment" Value="Center"/></Style>
    <Style TargetType="Button"><Setter Property="Padding" Value="10,4"/><Setter Property="Margin" Value="6,0,0,0"/></Style>
    <Style TargetType="TextBox"><Setter Property="Padding" Value="4,3"/><Setter Property="Width" Value="54"/></Style>
    <Style TargetType="TextBlock"><Setter Property="VerticalAlignment" Value="Center"/></Style>
  </Window.Resources>
  <StackPanel Margin="20">
    <CheckBox x:Name="enabled" Content="Play sounds" FontSize="16" FontWeight="SemiBold"/>
    <TextBlock Text="Sounds" FontWeight="SemiBold" Margin="0,20,0,4"/>
    <DockPanel Margin="0,6">
      <CheckBox x:Name="doneEnabled" Content="Claude finished" Width="130"/>
      <Button x:Name="donePlay" Content="Play" DockPanel.Dock="Right"/>
      <Button x:Name="doneBrowse" Content="Browse..." DockPanel.Dock="Right"/>
      <ComboBox x:Name="doneSound" AutomationProperties.Name="Finished sound"/>
    </DockPanel>
    <DockPanel Margin="130,0,0,10">
      <TextBlock Text="Volume" Width="54"/>
      <TextBlock x:Name="doneVolumeText" DockPanel.Dock="Right" Width="40" TextAlignment="Right"/>
      <Slider x:Name="doneVolume" Maximum="100" VerticalAlignment="Center" AutomationProperties.Name="Finished volume"/>
    </DockPanel>
    <DockPanel Margin="0,6">
      <CheckBox x:Name="attentionEnabled" Content="Needs approval" Width="130"/>
      <Button x:Name="attentionPlay" Content="Play" DockPanel.Dock="Right"/>
      <Button x:Name="attentionBrowse" Content="Browse..." DockPanel.Dock="Right"/>
      <ComboBox x:Name="attentionSound" AutomationProperties.Name="Approval sound"/>
    </DockPanel>
    <DockPanel Margin="130,0,0,10">
      <TextBlock Text="Volume" Width="54"/>
      <TextBlock x:Name="attentionVolumeText" DockPanel.Dock="Right" Width="40" TextAlignment="Right"/>
      <Slider x:Name="attentionVolume" Maximum="100" VerticalAlignment="Center" AutomationProperties.Name="Approval volume"/>
    </DockPanel>
    <DockPanel Margin="0,6">
      <CheckBox x:Name="errorEnabled" Content="Stopped by error" Width="130"/>
      <Button x:Name="errorPlay" Content="Play" DockPanel.Dock="Right"/>
      <Button x:Name="errorBrowse" Content="Browse..." DockPanel.Dock="Right"/>
      <ComboBox x:Name="errorSound" AutomationProperties.Name="Error sound"/>
    </DockPanel>
    <DockPanel Margin="130,0,0,10">
      <TextBlock Text="Volume" Width="54"/>
      <TextBlock x:Name="errorVolumeText" DockPanel.Dock="Right" Width="40" TextAlignment="Right"/>
      <Slider x:Name="errorVolume" Maximum="100" VerticalAlignment="Center" AutomationProperties.Name="Error volume"/>
    </DockPanel>
    <TextBlock Text="When to stay quiet" FontWeight="SemiBold" Margin="0,20,0,4"/>
    <StackPanel Orientation="Horizontal" Margin="0,6">
      <TextBlock Text="Skip the finished sound for tasks under "/>
      <TextBox x:Name="minSeconds" AutomationProperties.Name="Minimum seconds"/>
      <TextBlock Text=" seconds (0 = never skip)"/>
    </StackPanel>
    <CheckBox x:Name="skipWhenFocused" Content="Skip when the Claude app is the active window" Margin="0,6"/>
    <StackPanel Orientation="Horizontal" Margin="0,6">
      <CheckBox x:Name="quietEnabled" Content="Quiet hours from "/>
      <TextBox x:Name="quietFrom" AutomationProperties.Name="Quiet hours start"/>
      <TextBlock Text=" to "/>
      <TextBox x:Name="quietTo" AutomationProperties.Name="Quiet hours end"/>
    </StackPanel>
    <DockPanel Margin="0,20,0,0">
      <Button x:Name="save" Content="Save" DockPanel.Dock="Right" IsDefault="True" Padding="22,6"/>
      <TextBlock x:Name="status" TextWrapping="Wrap"/>
    </DockPanel>
  </StackPanel>
</Window>
'@

$window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
$xaml.SelectNodes('//*[@*[local-name()="Name" and namespace-uri()="http://schemas.microsoft.com/winfx/2006/xaml"]]') | ForEach-Object {
    $name = $_.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml')
    $ui[$name] = $window.FindName($name)
}

$config = Get-ChimeConfig
$kinds = 'done', 'attention', 'error'
$toggles = 'enabled', 'skipWhenFocused', 'quietEnabled', 'doneEnabled', 'attentionEnabled', 'errorEnabled'
$player = New-Object System.Windows.Media.MediaPlayer
$sounds = @(Get-ChildItem (Join-Path $ChimeRoot 'sounds') -File) + @(Get-ChildItem "$env:WINDIR\Media" -Filter *.wav)

function Select-Sound($Combo, [string]$Path) {
    $item = $Combo.Items | Where-Object Tag -eq $Path | Select-Object -First 1
    if (-not $item) {
        $item = New-Object System.Windows.Controls.ComboBoxItem
        $item.Content = [IO.Path]::GetFileNameWithoutExtension($Path)
        $item.Tag = $Path
        [void]$Combo.Items.Add($item)
    }
    $Combo.SelectedItem = $item
}

function Show-Status([string]$Text, [string]$Color) {
    $ui.status.Text = $Text
    $ui.status.Foreground = $Color
}

foreach ($name in $toggles) { $ui[$name].IsChecked = [bool]$config[$name] }
foreach ($name in 'minSeconds', 'quietFrom', 'quietTo') { $ui[$name].Text = [string]$config[$name] }

foreach ($kind in $kinds) {
    $combo = $ui["${kind}Sound"]
    foreach ($sound in $sounds) { Select-Sound $combo $sound.FullName }
    Select-Sound $combo $config["${kind}Sound"]

    $slider = $ui["${kind}Volume"]
    $slider.Tag = $ui["${kind}VolumeText"]
    $slider.add_ValueChanged({ $this.Tag.Text = '{0:0}%' -f $this.Value })
    $slider.Value = $config["${kind}Volume"]

    $ui["${kind}Play"].Tag = @{ Combo = $combo; Slider = $slider }
    $ui["${kind}Play"].add_Click({
        $player.Volume = $this.Tag.Slider.Value / 100
        $player.Open([uri]$this.Tag.Combo.SelectedItem.Tag)
        $player.Play()
    })
    $ui["${kind}Browse"].Tag = $combo
    $ui["${kind}Browse"].add_Click({
        $dialog = New-Object Microsoft.Win32.OpenFileDialog
        $dialog.Filter = 'Audio files|*.wav;*.mp3;*.wma;*.m4a'
        if ($dialog.ShowDialog($window)) { Select-Sound $this.Tag $dialog.FileName }
    })
}

$ui.save.add_Click({
    $seconds = 0
    if (-not [int]::TryParse($ui.minSeconds.Text, [ref]$seconds) -or $seconds -lt 0) {
        Show-Status 'Seconds must be a whole number, 0 or more.' '#B3261E'
        return
    }
    foreach ($name in 'quietFrom', 'quietTo') {
        if ($ui[$name].Text -notmatch '^([01]?\d|2[0-3]):[0-5]\d$') {
            Show-Status 'Quiet hours must look like 22:00.' '#B3261E'
            return
        }
        $config[$name] = $ui[$name].Text
    }
    foreach ($name in $toggles) { $config[$name] = [bool]$ui[$name].IsChecked }
    foreach ($kind in $kinds) {
        $config["${kind}Sound"] = $ui["${kind}Sound"].SelectedItem.Tag
        $config["${kind}Volume"] = [int]$ui["${kind}Volume"].Value
    }
    $config.minSeconds = $seconds
    Save-ChimeConfig $config
    Show-Status 'Saved. Applies from the next sound.' '#2E6B3E'
})

[void]$window.ShowDialog()
