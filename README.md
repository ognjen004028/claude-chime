# Claude Chime

Soft notification sounds for [Claude Code](https://claude.com/claude-code) on Windows. It plays a sound when Claude finishes, needs your approval, or is stopped by an error.

![Claude Chime settings window](docs/screenshot.png)

- **No tokens used.** Claude Code runs the hooks itself, and they print nothing into the conversation.
- **Nothing running in the background.** A small script starts for each event and exits when the sound ends.
- **Nothing else to install.** It uses the Windows PowerShell 5.1 that comes with Windows.

## Install

Run these in PowerShell:

```powershell
git clone https://github.com/ognjen004028/claude-chime "$HOME\.claude\chime"
powershell -ExecutionPolicy Bypass -File "$HOME\.claude\chime\install.ps1"
```

Then start a new Claude Code session.

The installer adds four hooks to your Claude Code `settings.json` and a Start menu shortcut. It keeps your other settings, though it may change the file's formatting, and saves a copy as `settings.json.chime-backup` first. If you move the folder, uninstall before moving it and install again afterwards.

## Settings

Open **Claude Chime** from the Start menu.

| Setting | What it does |
| --- | --- |
| Sounds | Turn each sound on or off, set its volume, and choose a bundled sound, a Windows sound, or your own audio file. Sounds stop after 10 seconds. |
| Short tasks | Skip the finished sound for tasks under a number of seconds. |
| Active window | Stay silent while the Claude desktop app is in front. Terminals are not detected. |
| Quiet hours | Stay silent between two times. |

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.claude\chime\install.ps1" -Uninstall
```

Then delete the `chime` folder.

This is an unofficial project, not affiliated with Anthropic.
