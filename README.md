# omarchy-bluetooth-soft-off

A headless [Omarchy](https://omarchy.org/) shell service that fixes one bug:
**turning Bluetooth off makes the Bluetooth adapter disappear** on laptops
with a platform Bluetooth switch — notably ThinkPads.

No bar icon, no UI. It just runs.

## The bug

You click the Bluetooth switch in the bar (or right-click the bar icon) to
turn Bluetooth off, and instead of "off" you get:

- the panel says there is **no Bluetooth adapter**,
- the Bluetooth widget **disappears from the bar**, so there's no switch left
  to turn it back on with,
- `bluetoothctl show` prints `No default controller available`.

### Why it happens

Omarchy's `omarchy-bluetooth-power off` runs `rfkill block bluetooth`, which
soft-blocks **every** Bluetooth rfkill switch at once. That's deliberate: the
rfkill block is the only "off" state that `systemd-rfkill` persists across
reboots.

On a ThinkPad there are two such switches:

```
$ rfkill list
0: tpacpi_bluetooth_sw: Bluetooth     <- ThinkPad firmware (thinkpad_acpi)
4: hci0: Bluetooth                    <- the adapter itself
```

Blocking `hci0` just powers the radio down — the adapter stays visible to
BlueZ as `PowerState: off-blocked`. But blocking `tpacpi_bluetooth_sw` makes
the firmware **cut power to the whole Bluetooth chip**: the internal USB
device drops off the bus, `hci0` is gone, and BlueZ has no controller left.
The bar's Bluetooth widget only shows itself when an adapter exists
(`visible: adapter !== null`), and its toggle bails out without one, so it
can't be used to undo the off it just did.

### What this plugin does

It follows `rfkill event` and, whenever a Bluetooth switch gets blocked,
**moves the block from the platform switch to the adapter**:

1. unblock the platform switch (`tpacpi_bluetooth_sw`) → the chip powers up
   and re-enumerates as `hciN` (about 1–2 s on a T490s),
2. soft-block that `hciN`.

End state: Bluetooth is **off**, the adapter is **still there**, the bar
widget stays put and its switch shows "off". Turning Bluetooth on again
works unchanged, since Omarchy's `rfkill unblock bluetooth` clears the
`hciN` block too. `systemd-rfkill` still saves the `hciN` block, so "off"
survives a reboot as before.

It covers every path that turns Bluetooth off — bar switch, Omarchy menu,
keybindings, `omarchy-bluetooth-power`, a plain `rfkill block bluetooth` —
without editing or cloning any of Omarchy's own code, so Omarchy updates
can't overwrite it.

If you already hit the bug before installing, the service fixes the current
state as soon as it starts (rfkill reports every switch's state on startup).

## Install

```
omarchy plugin add https://github.com/Thomster/omarchy-bluetooth-soft-off.git
```

Then make sure it's enabled:

```
omarchy plugin enable bluetooth-soft-off
```

### Recovering by hand (without the plugin)

If your adapter is already gone, this brings it back:

```
rfkill unblock bluetooth
```

and this turns Bluetooth off without making it disappear:

```
rfkill block hci0
```

## Requirements

- Omarchy (shell with plugin support)
- `rfkill` (util-linux) and `flock` — both on every Arch install
- Access to `/dev/rfkill` as your user, which systemd grants to the user on
  the active seat by default. No root, no sudo, no system files touched.

## Usage

The service needs nothing from you. The bundled script can also be run
directly:

```
~/.config/omarchy/plugins/bluetooth-soft-off/bin/omarchy-bluetooth-soft-off status
~/.config/omarchy/plugins/bluetooth-soft-off/bin/omarchy-bluetooth-soft-off reconcile
```

`status` lists the Bluetooth rfkill switches; `reconcile` applies the fix
once. Tunables (environment variables):

| Variable | Default | Meaning |
|---|---|---|
| `BT_SOFT_OFF_APPEAR_TIMEOUT` | `10` | Seconds to wait for the adapter to come back after unblocking the platform switch |
| `BT_SOFT_OFF_SETTLE_SECONDS` | `2` | Seconds the adapter must stay present and blocked before the fix counts as done |

## Caveats

- **The radio is on for a moment.** Between unblocking the platform switch
  and blocking `hciN` (usually well under a second once the adapter is back,
  and `systemd-rfkill` often restores it already blocked), the radio may be
  powered. If you need the chip fully unpowered at all times — an airplane, a
  lab — don't use this plugin; disable it and use `rfkill block bluetooth`.
- **Hard kill switches are left alone.** A switch that is hard-blocked
  (physical switch or BIOS) is never touched.
- **If the adapter never comes back** within the timeout, the script puts the
  platform block back (so Bluetooth stays off, the old way) and leaves that
  switch alone until something unblocks it, rather than fighting itself in a
  loop.
- Slightly higher idle power than a full chip power-off, since the
  controller stays powered (with its radio off).

## Tested on

- Lenovo ThinkPad T490s, Intel Bluetooth (`btusb`, USB 1-9),
  `tpacpi_bluetooth_sw`, Omarchy on Linux 7.2.

Other laptops with a platform Bluetooth rfkill switch (`ideapad_bluetooth`,
`asus-bluetooth`, `dell-rbtn`, …) should behave the same way, but are
untested — issues and reports welcome.

## Related

Pairs with my other Omarchy fixes for the T490s:
[omarchy-thunderbolt-pcie-fix](https://github.com/Thomster/omarchy-thunderbolt-pcie-fix)
(dock USB/Ethernet) — but neither depends on the other.

## Changelog

Current version: **1.0.0**. See [CHANGELOG.md](CHANGELOG.md).

## How this came to be

This is a personal fix for my own Omarchy setup, built with the help of
[Claude Code](https://claude.com/claude-code) (Anthropic's AI coding agent)
after the bar's Bluetooth switch made my adapter vanish. I use it on my own
machine, but I'm not a professional plugin developer — please read through
the source before installing, especially anything that touches system
state, and open an issue if something looks off.

## License

MIT
