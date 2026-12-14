# Locking, display power and automatic sleep

Press **Alt+Y** to lock before stepping away. Leave the lid open for background
work. The separate lid policy requests hibernation.

- Hypridle locks after 10 minutes without input. Players that request an
  idle inhibitor keep the desktop unlocked during playback. Alt+Y still
  locks immediately, even during a movie.
- A confirmed Wayland lock starts a fresh 60-second inactivity timer. Quickshell
  turns the displays off when it expires. Keyboard or pointer activity wakes
  them at the lock screen and starts a new minute of inactivity.
- After 5 minutes locked, automatic suspend requires a dark display, no blocking
  sleep inhibitors and no active T3 Code work. The service retries every 15
  seconds until those conditions hold. Unlocking cancels the timer and service.

T3 Code normally holds a system sleep inhibitor across all workspaces. When
there is no inhibitor, the guard also checks the running local T3 server's
SQLite database read-only for unfinished runs, subagents and provider turns.
This covers app-owned and provider-native children independently of their
parent. If the check fails, the guard waits and retries. The guard checks the
compositor lock again before requesting suspend with inhibitor checks enabled.

Hypridle starts with Hyprland. Its lock and unlock hooks cover the Quickshell
locker and the Hyprlock fallback. The display service and suspend timer run
only during a lock. Keep them disabled at login. Hypridle also requests a lock
before sleep and powers displays back on after resume.

## Diagnostics

Run these from ~/.config. The guard without arguments only reports status.

```sh
hypr/scripts/suspend-if-locked
systemctl --user status hypridle.service
journalctl --user -u hyprlock-display.service -u hyprlock-suspend.service -b
python3 -B hypr/tests/test_suspend.py
```

The desktop timeout is in `hypr/hypridle.conf`, the display timeout in
`hypr/scripts/locked-display.qml` and the sleep delay in
`systemd/user/hyprlock-suspend.timer`. After editing the units or Hypridle
configuration, run these while unlocked.

```sh
systemctl --user daemon-reload
systemctl --user restart hypridle.service
```
