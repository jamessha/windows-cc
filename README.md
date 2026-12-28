# windows-cc

macOS-style window, desktop and editing shortcuts for Windows 11: a built-in key
remap that puts Ctrl where Cmd sits, plus three small AutoHotkey v2 scripts:

| Script | What it does |
| --- | --- |
| [`VirtualDesktopHotkeys.ahk`](VirtualDesktopHotkeys.ahk) | `Cmd`+`1`..`6` jump straight to that virtual desktop |
| [`WindowSnap.ahk`](WindowSnap.ahk) | `Cmd`+`←`/`→`/`↑` snap the active window to fixed fractions of the screen |
| [`MacKeys.ahk`](MacKeys.ahk) | `Left Ctrl`+`A`/`E` for start/end of line, `Left Ctrl`+`Cmd`+`Q` to lock, `Cmd`+`Space` to search |

`Cmd` here is the left Win key after the [remap](#remap-the-left-win-key).

[`WindowsCC.ahk`](WindowsCC.ahk) is the entry point: it `#Include`s all three so
they share one process, one tray icon and one startup entry. Each file is still
a complete script, so you can run just one on its own — it simply won't carry
the custom tray tip the launcher sets.

## Requirements

- Windows 11
- [AutoHotkey v2](https://www.autohotkey.com/) (v2 syntax; these will not run under v1)

## Remap the left Win key

The scripts expect the left Win key to act as Right Ctrl. Windows has a built-in
registry setting for this, `Scancode Map`, which translates the key before
Windows interprets it. Run this in PowerShell, accept the admin prompt, then
reboot:

```powershell
Start-Process reg.exe -Verb RunAs -ArgumentList 'add "HKLM\SYSTEM\CurrentControlSet\Control\Keyboard Layout" /v "Scancode Map" /t REG_BINARY /d 0000000000000000020000001DE05BE000000000 /f'
```

To undo it, run this and reboot:

```powershell
Start-Process reg.exe -Verb RunAs -ArgumentList 'delete "HKLM\SYSTEM\CurrentControlSet\Control\Keyboard Layout" /v "Scancode Map" /f'
```

`1DE0` is Right Ctrl and `5BE0` is left Win. The setting holds every scancode
remap on the machine in one value, so the first command replaces any others you
have. It applies to all users and keyboards.

**Why Right Ctrl and not Left:** apps treat them the same, but AutoHotkey can
tell them apart. That is what lets `Left Ctrl`+`A` go to the start of the line
while `Cmd`+`A` still selects all.

Below, **Cmd** means the remapped left Win key. The real Right Ctrl key does the
same thing. The right Win key is untouched, so `Right Win`+`L`, `Right Win`+`R`,
`Right Win`+`Shift`+`S` and the rest still work there.

## Install

Double-click `WindowsCC.ahk` to run everything. To start it at login, put a
shortcut in the startup folder — press `Right Win`+`R`, enter `shell:startup`,
and point the shortcut at:

```
"C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" "<path>\WindowsCC.ahk"
```

To give a shortcut the same keycap icon as the tray, point it at
[`WindowsCC.ico`](WindowsCC.ico) under Properties → **Change Icon**.

Because the shortcut references the scripts by path, edits take effect on next
login without touching it. After editing, right-click the tray icon → **Reload**.

A syntax error in any one file stops the whole launcher loading, so it's worth
checking a file before reloading:

```
"C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" /validate "<path>\WindowsCC.ahk"
```

## VirtualDesktopHotkeys.ahk

| Key | Action |
| --- | --- |
| `Cmd`+`1` … `Cmd`+`6` | Switch to virtual desktop 1–6 |

Pressing a number higher than your current desktop count does nothing.

**Overrides:** `Ctrl`+`1`..`6` normally pick a tab in Chrome and similar apps.
`Left Ctrl`+`1`..`6` still does.

### How it works

Windows exposes no "go to desktop N" command, and the COM interface usually used
for this (`IVirtualDesktopManagerInternal`) has an unstable GUID that breaks on
most Windows build updates.

Instead the script reads two `REG_BINARY` values under
`HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VirtualDesktops`:

- `VirtualDesktopIDs` — every desktop's GUID, 16 bytes each, in order
- `CurrentVirtualDesktop` — the GUID of the desktop you're on

Desktop count is `len(VirtualDesktopIDs) / 16`; the current index is the offset
of `CurrentVirtualDesktop` within that list. From there it sends
`Win`+`Ctrl`+`←`/`→` the required number of times. Nothing undocumented, so it
survives Windows updates.

Two details that matter:

- Explorer only writes `CurrentVirtualDesktop` *after* the switch animation
  finishes. During a fast burst of keypresses the registry is stale, so the
  script caches the desktop it just moved to for `StaleAfter` ms (default 500)
  and trusts that instead. Without this, mashing `Cmd`+`3` then `Cmd`+`1` reads
  a stale position and lands on the wrong desktop.
- It holds its own `Win` and `Left Ctrl` for the whole jump and sends with
  `{Blind}`, leaving the `Cmd` key you're holding alone. Sending each hop as a
  separate `Win`+`Ctrl`+arrow dropped hops in testing: a jump from 3 to 1 stopped
  at 2.

### Tuning

At the top of the file:

- `HopDelay` (default `40`) — ms between hops. Raise to ~80 if a long jump
  (desktop 1 → 6) ever lands short.
- `StaleAfter` (default `500`) — how long to trust the cached index over the
  registry.

Long jumps animate each hop, so 1 → 6 is visibly slower than a direct switch. If
that becomes annoying, [`VirtualDesktopAccessor.dll`](https://github.com/Ciantic/VirtualDesktopAccessor)
wraps the COM interface for instant jumps — at the cost of needing an update
whenever Windows changes the interface.

## WindowSnap.ahk

| Key | Result | Fraction of work area |
| --- | --- | --- |
| `Cmd`+`←` | Left 60% | 0% → 60% |
| `Cmd`+`→` | Right 60% | 40% → 100% |
| `Cmd`+`↑` | Centered 50% | 25% → 75% |

Left and right deliberately overlap in the middle 20%.

Snapping happens on whichever monitor holds the window's centre, and respects
the work area, so the taskbar is never covered.

**Overrides:** `Ctrl`+arrows normally move by word in text. `Left Ctrl`+arrows
still does. Native snapping, Snap Assist and maximize are on `Right Win`+arrows.

### How it works

Three things a naive `WinMove` gets wrong:

- **Invisible resize borders.** `WinMove` positions the *window rect*, which for
  most modern windows extends a few pixels past the visible frame. Moving to
  `x=0` leaves a gap on the left and an overlap at the split. The script reads
  `DWMWA_EXTENDED_FRAME_BOUNDS` via `dwmapi`, diffs it against the window rect,
  and compensates — so edges land exactly where asked.
- **Maximized windows silently ignore `WinMove`.** It restores first, then waits
  for the animation to settle before measuring.
- **Multi-monitor.** It resolves the monitor from the window's centre point and
  uses that monitor's work area rather than the primary display's.

### Tuning

Edit the fractions in the hotkey lines:

```ahk
>^Left::Snap(0.00, 0.60)    ; -> Snap(0.00, 0.50) for a half-width left snap
```

Then right-click the tray icon and choose **Reload**.

## MacKeys.ahk

`Cmd`+`C`, `V`, `A`, `R`, `T`, `W`, `F`, `L`, `Cmd`+`Shift`+`T`/`N`, `Cmd`+click
and every other Ctrl shortcut come from the remap alone. This script only covers
what macOS does differently between Ctrl and Cmd:

| Key | Action |
| --- | --- |
| `Left Ctrl`+`A` | `Home` (start of line) |
| `Left Ctrl`+`E` | `End` (end of line) |
| `Left Ctrl`+`Cmd`+`Q` | Lock the screen |
| `Cmd`+`Space` | Open Windows Search, like Spotlight |

**Overrides:** `Left Ctrl`+`A` is no longer select-all in any app; use `Cmd`+`A`.
If you use `Ctrl`+`A` as a tmux or screen prefix, press it with `Cmd` instead.
`Ctrl`+`Space` is autocomplete in many editors; `Left Ctrl`+`Space` still is.

### How it works

The line keys use a plain `Send`, which lifts the held Ctrl first. Otherwise they
would arrive as `Ctrl`+`Home` / `Ctrl`+`End` and jump through the whole document.

The lock shortcut waits up to a second for each key to come up before locking.
Key releases on the lock screen never reach the script, which could otherwise
leave Ctrl looking stuck after you unlock.

### Win+L

AutoHotkey can't intercept `Win`+`L`; Windows handles it first. The remap avoids
the problem, because Windows never sees a Win key: `Cmd`+`L` is just `Ctrl`+`L`.
Don't use the `DisableLockWorkstation` policy to free it up. That turns off
locking altogether, including `Left Ctrl`+`Cmd`+`Q`.

## Caveats

- **Elevated windows won't move.** AutoHotkey can't manipulate windows owned by
  an admin-elevated process unless it's elevated too. To fix without a UAC
  prompt every login, run the scripts from a Task Scheduler task with *Run with
  highest privileges* instead of a startup shortcut.
- **AutoHotkey trips some antivirus products** and is blocked outright in some
  managed corporate environments, since it's general input automation. Not an
  issue on a personal machine.

## Uninstall

Right-click the tray icon → **Exit**, and delete `WindowsCC.lnk` from
`shell:startup`. Then [undo the remap](#remap-the-left-win-key).
