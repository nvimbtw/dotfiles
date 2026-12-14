# Marble workspaces

## Overview

Tap **Super** to open or dismiss the overview. The upper cards are the
current session’s workspaces II–IV. Development and Social & music stay
in the shared row. Click a session tab or use Ctrl+Tab to switch sessions
without leaving the overview. **Manage sessions** opens the Alt+D picker.

| Control | Action |
| --- | --- |
| 1–5 | Jump directly to a workspace without launching an app |
| Arrows or Tab, then Enter | Select and enter a workspace |
| Space or the expand button beside the window count | Show every window in the selected stack |
| Type | Search window titles, apps and session names across sessions, or filter an expanded workspace |
| Click a preview or title | Focus that exact window |
| Drag a preview or title between cards | Move only that window, leaving its stack behind |
| Hover a title and click × | Ask that application to close the window |
| Esc | Clear search, return from a stack or dismiss the overview |

The overview takes a snapshot when each preview is shown. It releases
captures on dismissal. The five cards cover the laptop workspaces.
External workspaces are reachable by number and through search.

## Desktop sessions

Workspaces 1 and 5 are shared across sessions. Each session has its own
2, 3 and 4, including independent stacks and splits. Workspaces 6 through
10 remain available outside the session mapping for an external display.

| Shortcut | Action |
| --- | --- |
| Alt+D | Open the desktop session picker |
| Alt+Shift+D | Return to the previous session |
| 1–9 in the picker | Select by position |
| Up / Down, Enter | Select any session or the New session row |
| Ctrl+N | Name and enter a new session |
| F2 | Rename the selected session |
| Delete | Remove the selected empty session |
| Escape | Cancel editing or dismiss the picker |

Switching from 1 or 5 keeps the same window focused. Switching from 2–4
restores the destination’s last private workspace and its focused window.
A new session starts with empty workspaces. Alt+2 never launches Chromium.
Use Alt+B to open a window in the existing profile. Bookmarks, logins and history are shared.
External links still follow Chromium’s window selection.

The picker counts windows on 2–4 only. Window search and Summon both accept
session names. Selecting a search result enters that session. Summon brings
the window here and remembers the original session for Alt+Shift+S.

Background windows keep running. The compositor refuses to delete a session
with windows, outstanding loans from that session or pending home launches.
At least one session must remain. Names, workspace assignments, the previous
session and last workspace numbers persist in the Marble state directory.
Logging out ends the live windows. Applications manage their own restart state.

## Navigation

Alt plus a number restores the workspace. Press the same number again to
focus its most recently used home window. Only 1 and 5 launch their home app
when empty. If guests are present on 1 or 5, a second press launches it.

| Number | Home | Starts at login |
| --- | --- | --- |
| 1 | T3 Code with Ghostty behind it | Both |
| 2 | Chromium if already open, otherwise free | No |
| 3–4 | Free workspaces | No |
| 5 | Discord (Vesktop) with Spotify | Neither |
| 6–9, 0 | Free workspaces | No |

On 5, launch Spotify from the finder when you want it. It joins Discord
automatically. Alt+5 restores the last app, and a second press focuses or
opens Discord. Alt+Tab switches between them. Alt+C opens media controls.

The bar shows code on 1 and headphones on 5. Workspaces 2–4 show the
first app’s icon or their Roman numeral when empty.

Scroll, gestures and bar clicks navigate without launching anything. Closing
an app leaves it closed. New tiled windows join the most recently used pane.
Dialogs and floating windows stay independent.

| Shortcut | Action |
| --- | --- |
| Alt+Tab | Switch to the previous window on this workspace |
| Hold Alt and tap Tab | Step through a snapshot of recent windows. Release Alt to select |
| Alt+Shift+Tab | Step backward |
| Alt+G | Separate the active window from its stack, or combine visible panes |
| Alt+H/J/K/L | Focus a visible pane |
| Alt+Shift+number | Move just the active window |
| Alt+B / Alt+Enter | New Chromium window / terminal here |
| Alt+E | Show or hide the same floating Thunar window on any workspace |
| Alt+Shift+E | Open a regular Thunar window here |
| Alt+T | Toggle floating for just this window |
| Alt+S | Open the floating size menu |
| Hold Alt for 600 ms | Show shortcuts. Hold Shift or Ctrl to change the guide |
| Alt+Space, W | Go to a window across workspaces |
| Alt+Space, S | Summon a window from another workspace |
| Alt+Shift+S | Send the focused summoned window back |
| Alt+Space, Shift+S | System controls |
| Alt+Shift+Q | Close the focused window |

Release Alt to dismiss the main guide. Alt+Space and the floating size
menu show their own keys until you choose one or press Escape.

## Borrow a window

Press Alt+Space, release both keys, then press S. Search by app or title
and press Enter. The selected window joins your workspace. Use Alt+G to
split it beside your work. Focus it and press Alt+Shift+S to return it
without leaving your workspace.

Summoning again from elsewhere keeps the original destination. The return
action restores the previous stack and index when a stack member remains,
or the floating rectangle for floating windows. Hyprland lays out standalone
split panes again. A permanent move with Alt+Shift+number, closing the window,
or reloading Hyprland clears its return location. Pinned windows and special
workspaces are excluded.

The desktop bar shows one dot per extra window, up to four. A warm accent
marks an urgent workspace. Holding Alt+Tab for 160 ms opens
the recent-window list. Quick taps leave the island alone.

The shortcuts and native group behavior live in [stacks.lua](land/stacks.lua).
See [floating sizing](FLOATING.md) for sizing and restore controls.
