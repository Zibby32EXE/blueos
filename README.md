# BlueOS

BlueOS is a graphical Lua operating system for ComputerCraft: Tweaked advanced computers on Minecraft 1.21.1 / NeoForge. It provides a windowed desktop, monitor mirroring, a file browser, text editor, paint pad, printer, speaker studio, settings, BlueNet chat, and HTTP(S) Internet updates.

## Requirements

- ComputerCraft: Tweaked for Minecraft 1.21.1 / NeoForge, with speaker support
- An advanced computer
- Optional peripherals: monitors, a printer with ink and paper, a speaker, and a wireless, ender, or wired modem
- Optional Internet updates: the ComputerCraft HTTP API enabled and access to the update feed

## Install

1. Copy `startup.lua` to the root of the computer filesystem.
2. Copy the `blueos` directory to `/blueos` on the computer.
3. Reboot the computer. From a shell, you can also run `lua startup`.

The README, update manifest, and Git metadata are not needed on the computer.

## Desktop controls

- **F1**: open the application launcher
- **Tab**: cycle between windows
- **Esc**: close the focused window
- **Mouse**: click the BlueOS title to open the launcher, drag window title bars, and use supported app controls

## Apps

- **About**: computer, display, peripheral, and network status
- **Files**: browse directories and create notes
- **Editor**: edit text files; **F2** saves
- **BlueNet Chat**: exchange messages with other BlueOS computers; **F3** sends a remote beep
- **Printer**: edit and print a page titled `BlueOS Note`; **Enter** or **F2** prints
- **Speaker Studio**: play eight notes, change instruments and pitch, and stop audio
- **Paint**: draw a colored pixel canvas with the keyboard or mouse
- **Settings**: configure monitor mirroring, boot sound, and network feedback
- **Internet Updater**: check for and install BlueOS updates

## Internet updates

Open **Internet Updater** from the application launcher:

- **Tab**: edit the feed URL; **Enter** saves it
- **F5**: download and check the update manifest
- **F6**: request installation of an available update
- **Enter**: confirm installation; **Esc** cancels
- Reboot after the success message to apply the new files

The default feed is the [BlueOS update manifest on GitHub](https://raw.githubusercontent.com/Zibby32EXE/blueos/main/blueos-update.json). Releases should update `blueos-update.json` on `main`.

A manifest contains a semantic version and computer-relative Lua paths:

```json
{
  "version": "1.2.0",
  "files": [
    "blueos/kernel.lua",
    "blueos/apps/about.lua",
    "startup.lua"
  ]
}
```

Each path is downloaded relative to the manifest URL. Only safe relative `.lua` paths are accepted. All files are downloaded before installation begins, and a failed write triggers a rollback attempt.

Use HTTPS whenever possible. Plain HTTP is supported but displays an encryption warning. If ComputerCraft blocks the feed host, adjust the server's HTTP rules to allow it.

## Peripherals

- **Monitors** mirror the desktop automatically. The **M** status indicator shows monitor availability.
- **Printer** output requires ink and paper. The **P** indicator shows printer availability.
- **Speaker** supports noteblock instruments. The **S** indicator shows speaker availability.
- **BlueNet** uses modem channel **7727** and protocol `blueos/1`. The **N** indicator shows modem availability.

BlueNet messages are not encrypted. Use it only on networks you trust.

## Files

- `/blueos/data/noteN.txt`: notes created in the file browser
- `/blueos/data/settings.cfg`: persisted settings, including the update feed URL

## Development

BlueOS has no build step and uses Lua 5.1-compatible source. The repository root mirrors the computer filesystem layout.
