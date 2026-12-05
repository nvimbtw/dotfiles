# Idle locking and suspend

Hypridle runs as a supervised user service and starts with Hyprland.

- After 10 minutes idle, it opens the existing Hyprlock screen.
- Every actual lock starts `hyprlock-suspend.timer` for 5 minutes.
- Unlocking cancels that timer and any queued suspend service.
- `Alt+Y` stays unchanged: Hypridle detects that manual Wayland lock too.

Automatic locking followed by five locked minutes gives roughly 15 minutes
from last activity to suspend. Manually locking gives five minutes from lock
to suspend, regardless of how long the desktop was idle beforehand. Input
while still locked does not postpone this timer; unlocking cancels it.

Before sleep, Hypridle starts Hyprlock if needed and holds a delay inhibitor
until the compositor confirms the lock. On wake, it turns displays back on.
Resuming activity never unlocks the screen. Normal application idle inhibitors
remain respected by the idle-lock listener.

The suspend service rechecks Hypridle's `org.freedesktop.ScreenSaver.GetActive`
state at expiry. If the screen is unlocked or Hypridle is unavailable, it does
nothing. The lock timer belongs to `hypridle.service` and is stopped with it.
It is intentionally not enabled at login.

Edit `hypridle.conf` for idle locking, or
`systemd/user/hyprlock-suspend.timer` for the locked duration. Apply changes:

```sh
systemctl --user daemon-reload
systemctl --user restart hypridle.service
```

Check status with `systemctl --user status hypridle.service` and, while locked,
`systemctl --user list-timers hyprlock-suspend.timer`.
