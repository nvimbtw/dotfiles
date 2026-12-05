# Floating window sizing

`Alt+T` toggles floating. The sizing commands act only on mapped, floating,
non-fullscreen windows, using the window's monitor and its usable work area.

| Binding | Action |
| --- | --- |
| `Alt+Ctrl+h` / `Alt+Ctrl+l` | Narrower / wider |
| `Alt+Ctrl+k` / `Alt+Ctrl+j` | Shorter / taller |
| `Alt+S`, then `s` | Small: 50% width, 55% height |
| `Alt+S`, then `m` | Medium: 70% width, 75% height |
| `Alt+S`, then `l` | Large: 90% width, 90% height |
| `Alt+S`, then `c` | Center without changing size |
| `Alt+S`, then `r` | Restore previous size and position |
| `Escape` or an unrecognized key | Cancel size mode |

Release Alt after the prefix or keep holding it; both forms work. Each size
command leaves the mode immediately. Changing focus or closing the window
cancels the mode. The bar's island shows the available keys while it is active.

Fine adjustments repeat while held, in steps of 2% of the work area's width
or height. Presets center the window; fine adjustments preserve its position
unless it would leave the monitor. Work-area calculation includes output scale,
rotation, position, reserved panels, and a small border inset. Hyprland enforces
the application's size constraints; an app whose minimum exceeds the available
area may necessarily extend beyond it.

Restore remembers one previous rectangle per window. Applying restore swaps
the current and previous rectangles, so repeating it toggles between the two.
Each repeated fine-adjustment keypress counts as a sizing action. History is
cleared when a window closes or the Hyprland config reloads. A saved rectangle
is fitted to the current monitor if the output layout has changed.

`land/float_geometry.lua` holds the preset ratios, fine step, and pure geometry.
`land/floating.lua` handles bindings, history, native dispatch, and hint lifetime.
The bar consumes the `size` source through the existing island mode adapter.

Checks, from `~/.config`:

```sh
lua hypr/tests/test_float_geometry.lua
python3 -m unittest discover -s eww/tests -p 'test_*.py'
```
