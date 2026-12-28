# BlueOS

BlueOS is a graphical Lua operating system for ComputerCraft: Tweaked advanced computers on Minecraft 1.21.1 / NeoForge. It provides a startup logo, safe program shutdown, a windowed desktop, monitor mirroring, advanced editing, a Lua console, a file browser, paint pad, printer, speaker studio, BlueNet chat and server discovery, turtle control, settings, an idle screensaver, interface sound effects, and HTTP(S) updates.

## Requirements

- ComputerCraft: Tweaked for Minecraft 1.21.1 / NeoForge, with speaker support
- An advanced computer
- Optional peripherals: monitors, a printer with ink and paper, a speaker, and a wireless, ender, or wired modem
- Optional installer, turtle agent, and Internet updates: the ComputerCraft HTTP API enabled and access to the relevant feed

## Quick install with the installer

1. Download [installer.lua](https://raw.githubusercontent.com/Zibby32EXE/blueos/vibe/blueos-7e5d88/installer.lua) from PR #1.
2. Copy its contents to `/installer.lua` on the advanced computer. In the computer shell, use `edit installer.lua` and paste the program.
3. Run `lua installer.lua` and confirm with **y**.
4. Reboot the computer when installation finishes.

The installer currently uses the [PR branch manifest](https://raw.githubusercontent.com/Zibby32EXE/blueos/vibe/blueos-7e5d88/blueos-update.json) so installation works before a release is published. It installs the OS under `/blueos` and places the automatic startup program at `/startup/blueos.lua`. If an older `/startup.lua` exists, it is moved into `/blueos/data` as a backup.

## Manual install

1. Copy the `blueos` directory to `/blueos` on the computer.
2. Copy the `startup` directory to `/startup` on the computer.
3. Reboot the computer.

ComputerCraft runs programs from the `/startup/` directory automatically. BlueOS does not need a root `/startup.lua` file.

The README, update manifest, installer, turtle agent, and Git metadata are not needed on the computer after installation.

## Desktop controls

- **F1**: open the application launcher
- **Tab**: cycle between windows
- **Esc**: close the focused window
- **Mouse**: click the BlueOS title to open the launcher, drag window title bars, and use supported app controls
- After **60 seconds** of inactivity, the animated screensaver starts. Any keyboard or mouse input wakes the desktop.

## Apps

- **About**: computer, display, peripheral, and network status
- **Files**: browse directories and create notes
- **Advanced Editor**: Lua syntax highlighting, line numbers, cursor position, **F3** search, **F4** undo, **F5** redo, and **F2** save
- **BlueNet Chat**: exchange messages with other BlueOS computers; **F3** sends a remote beep
- **Printer**: edit and print a page titled `BlueOS Note`; **Enter** or **F2** prints
- **Speaker Studio**: play eight notes, change instruments and pitch, and stop audio
- **Paint**: draw a colored pixel canvas with the keyboard or mouse
- **Settings**: configure monitor mirroring, boot sound, network feedback, screensaver, and interface sounds
- **Internet Updater**: check for and install BlueOS updates
- **Lua Console**: evaluate Lua expressions and statements; **Enter** runs, **Up/Down** recalls history, and **F3** clears output. Programs that yield for events are not supported.
- **BlueNet Server**: host discovery on modem channel **7728**; **F2** sends a discovery ping. This is a BlueNet service, not an HTTP server.
- **Turtle Control**: discover and control turtle agents on modem channel **7729**. **F4** cycles the target, arrows move or turn, **F2** digs, and **F3** places.
- **Shutdown**: confirm powering off the computer.

## Startup and shutdown

The computer displays the BlueOS ASCII logo during startup. Open **Shutdown** from the application launcher and press **Enter** to confirm. BlueOS then displays:

> You can safely turn off your PC, rig or other stuff.

The message remains visible for three seconds before `os.shutdown()` powers off the computer. **Esc** cancels shutdown.

## Turtle agent

Turtle movement requires the included `turtle-agent.lua` program on each turtle:

1. Attach or equip a modem on the turtle.
2. Copy `turtle-agent.lua` to `/startup/turtle-agent.lua` on the turtle, or run it with `lua turtle-agent.lua`.
3. Open **Turtle Control** on the BlueOS computer. Discovery messages appear as turtles come online.
4. Use **F4** to select a target, or leave the target as all turtles.

The agent supports forward, back, turn left, turn right, dig, place, up, and down commands.

## Internet updates

Open **Internet Updater** from the application launcher:

- **Tab**: edit the feed URL; **Enter** saves it
- **F5**: download and check the update manifest
- **F6**: request installation of an available update
- **Enter**: confirm installation; **Esc** cancels
- Reboot after the success message to apply the new files

During development, the default feed is the [BlueOS PR branch manifest](https://raw.githubusercontent.com/Zibby32EXE/blueos/vibe/blueos-7e5d88/blueos-update.json). Releases should switch this to `blueos-update.json` on `main`.

A manifest contains a semantic version and computer-relative Lua paths:

```json
{
  "version": "1.4.0",
  "files": [
    "blueos/kernel.lua",
    "blueos/apps/about.lua",
    "startup/blueos.lua"
  ]
}
```

Each path is downloaded relative to the manifest URL. Only safe relative `.lua` paths are accepted. All files are downloaded before installation begins, and a failed write triggers a rollback attempt.

Use HTTPS whenever possible. Plain HTTP is supported but displays an encryption warning. If ComputerCraft blocks the feed host, adjust the server's HTTP rules to allow it.

## Peripherals and sound

- **Monitors** mirror the desktop automatically. The **M** status indicator shows monitor availability.
- **Printer** output requires ink and paper. The **P** indicator shows printer availability.
- **Speaker** supports noteblock instruments. The **S** indicator shows speaker availability.
- **BlueNet** uses modem channel **7727** for chat and notifications. The **N** indicator shows modem availability.
- Interface sounds play for window opening, closing, notifications, and errors when **Settings > Enable interface sound effects** is enabled and a speaker is attached.

BlueNet messages are not encrypted. Use them only on networks you trust.

## Files

- `/startup/blueos.lua`: automatic BlueOS startup program
- `/blueos/data/noteN.txt`: notes created in the file browser
- `/blueos/data/settings.cfg`: persisted settings, including the update feed URL
- `/blueos/data/startup-backup-*.lua`: backups of legacy root startup files

## Development

BlueOS has no build step and uses Lua 5.1-compatible source. `installer.lua` is the self-contained advanced-computer installer. `turtle-agent.lua` is the separate turtle-side agent. `blueos-update.json` lists the advanced-computer OS files and excludes both standalone programs.
