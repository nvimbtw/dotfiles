# Marble, system-wide

One palette, every surface. `marble.json` is the only place a hex lives;
everything else is generated from it. The rice is **dark only** and
**opaque** — light mode survives in `marble.json` and the Neovim
colourscheme, but the desktop no longer switches.

```
theme                 what is on
theme apply           publish out/dark and wake each app up
theme build           regenerate out/ after editing the palette or the roles
theme sync            re-vendor marble.json from the Marble repo, then build
```

## The three layers

**Palette** — `marble.json`, vendored from
[the Marble repo](../../Programming/Personal/marble-colorscheme). Names what a
colour *is*: `bg_sunk`, `terracotta`, `mint`. Re-vendor with `theme sync`;
never edit it here for anything but a quick experiment.

**Roles** — `roles.json`. Names what the rice *uses* a colour for: `surface`,
`muted`, `primary`, `hairline`. A role points at one palette key and that
pointer is the same in both modes, which is the whole trick: `--primary` is
`blue` in light and `blue` in dark, so the switch is a substitution rather than
a rewrite. It also carries `base16`, the `base00`–`base0F` vocabulary the
configs already spoke when they were Kanagawa, kept so they did not have to be
rewritten line by line.

**Modes** — light and dark, both generated up front into `out/light` and
`out/dark`. `current` is a symlink to one of them. Switching is that symlink,
plus a reload poke per app.

## The naming contract

Four rules, and the build checks the ones it can:

1. **Every colour exists in both modes.** 31 keys in `light`, the same 31 in
   `dark`. No key may exist on one side only — that is what makes the switch a
   substitution.
2. **A name describes the colour, never its job.** Jobs live in `roles.json`.
   `wash` and `sand` were jobs wearing a colour's clothes; the palette now says
   `slate` and `yellow` and lets the role layer point at them.
3. **A name must be honest in both modes.** This is the rule that does the
   work. Dark `pink` was `#a292a3` — chroma 0.031, a grey with a rumour of
   magenta — while light `pink` was a real rose at 0.118. A name that is true
   on paper and a lie on ink is worse than no name, because you reach for it
   and get the wrong thing in half your sessions.
4. **Nothing is numbered.** `terracotta_1/2/3` told you there were three of
   them and nothing else — and the ramp ran lightest-to-darkest in light but
   darkest-to-lightest in dark, so the numbers meant opposite things per mode.

### Modifiers

Measured against each mode's **own** ground, so they survive the switch:

```
_dim      recedes  — least contrast of its family against the ground
_strong   advances — most contrast of its family against the ground
_bright   more chroma, not more lightness
```

`terracotta_strong` is therefore dark on paper (`#883120`) and light on ink
(`#f1a355`), and means the same thing in both: *the loud one*. `_alt` is gone —
it named a relationship without saying which direction it ran.

### Where the ladders sit

Both surface stacks now step monotonically and collide nowhere:

```
light   sunk .91 < shade .92 < dim .93 < bg .96 < raised .98 < float .99
dark    dim .18 < bg .20 < raised .25 < shade .28 < sunk .31 < float .33
```

(OKLCh L.) Light used to collapse `raised` into `float` and dark collapsed
`shade` into `float` — the ladder flattened at a *different rung* per mode, so
a float and a panel were the same pixel on one side and not the other.

The ink ladder is three tiers in both, and `fg_muted` is the reason it is three
rather than two — see the note in `roles.json`.

## How each app gets the colour

Nothing polls, and nothing is templated at switch time except Vesktop.

| | how it reads Marble | how it reloads |
|---|---|---|
| **ghostty** | `theme = marble-dark`, generated into `ghostty/themes/` | Ghostty's own reload |
| **quickshell** | `Theme.qml` reads `out/dark/colors.json` (bar, island, tray, finder, lock — see `quickshell/README.md`) | file watch; restart with ALT+R |
| **hyprlock** | `source = ~/.config/theme/current/hypr.conf` (fallback lock only) | fresh process each lock |
| **hyprland** | borders pushed with `hyprctl keyword` | live; re-applied from `autostart.lua` |
| **neovim** | `require("marble")` over `out/marble.lua`, then `marble_syntax` over that | `MarbleReload()` over each instance's RPC socket |
| **starship** | `current/starship.toml` copied over `~/.config/starship.toml` | re-read on every prompt |
| **btop** | `color_theme` → `current/btop.theme` | next launch |
| **spotify** | `templates/spicetify.css` + a generated `color.ini` in `spicetify/Themes/Marble/` (flat grounds, Fraunces titles, leaf-green play, a sprig under the library) | `spicetify apply` (restarts Spotify) |
| **vesktop** | `templates/vesktop.css` rendered to `vesktop/themes/marble.css` — built on Discord's design tokens and ARIA hooks, never its hashed class names | Vesktop watches the file |
| **claude code** | a `*-ansi` theme, so the colours are Ghostty's | `.theme` key flipped in `~/.claude.json`; next start |
| **GTK apps** | `gsettings color-scheme` | libadwaita follows it |
| **chromium** | private GTK3 themes in `out/<mode>/chromium/share/themes/`, generated from Marble roles | private dconf theme-name notification; live with the rofi switch |
| **thunar** | private GTK3 theme and folder icons in `out/<mode>/thunar/share/` | private dconf theme/icon notification; live with the rofi switch |
| **ChatGPT / Teams / GitHub / Outlook** | generated UserCSS in `stylus/`, installed in Chromium's Stylus extension | `prefers-color-scheme`; live with the rofi switch |
| **wallpaper** | `WALLPAPER_DARK` in `wallpaper.conf` (a reverse_material_you render) | `awww img`, faded in |

The Ghostty row is the one worth understanding: it is not reloaded at all. The
switch sets `org.gnome.desktop.interface color-scheme`, xdg-desktop-portal-gtk
publishes that as `org.freedesktop.appearance`, and Ghostty picks between its
two themes off that — which is also why every other GTK app comes along for
free.

## Chromium

`theme/chromium/chromium` starts Chromium on Wayland with GTK3 and a private
dconf profile. The profile writes to `dconf/marble_chromium`, and falls through
to the ordinary user database for other settings. Only this launcher gets
the profile and the theme search path. The desktop still selects Adwaita;
Chromium selects `MarbleChromiumLight` or `MarbleChromiumDark`.

Run `theme/chromium/install` once to install the launcher in `~/.local/bin`
and override the Chromium desktop entry, including its new-window and private
window actions. The Hyprland browser binding also calls the launcher directly.
In Chromium's **Settings → Appearance**, select **GTK** for the theme and
**Device** for the mode. Existing Chromium processes need one restart through
the launcher to pick up the private environment. Subsequent rofi switches
repaint the running browser without a restart.

The tabs, toolbar, menus, fields and new-tab background get their colors from
`templates/chromium-gtk.css`. Adwaita supplies the geometry of native GTK
dialogs; the template supplies Marble colors. Chromium also draws some
elements with its own colors, including the Google logo and the white search
widget on its new-tab page. Website CSS is handled separately by Stylus.

Edit the template and run `theme build` to regenerate both modes. Restart
Chromium after changing the palette/template itself, since GTK caches loaded
theme files. Ordinary mode switches use two distinct theme names and update
live. This integration uses Wayland; GTK's settings on X11 come from a
different mechanism.

## Thunar

Thunar is the default folder handler and opens with `ALT + E`. Its private
GTK profile selects `MarbleThunarLight` or `MarbleThunarDark`, independently
of the desktop's Adwaita setting and Chromium's profile. Both the GTK theme
and the folder icons switch live with the existing Marble controls.

Install the packages with `sudo pacman -S --needed thunar tumbler
ffmpegthumbnailer gvfs thunar-archive-plugin xarchiver papirus-icon-theme`,
then run `theme build` and `~/.config/theme/thunar/install`. The installer
sets the folder association, shell/desktop/D-Bus launchers and systemd
override, and adds Ghostty/Neovim context actions and sidebar bookmarks.
Existing files changed by the installer are backed up under
`~/.local/state/marble-thunar/backups/`.

Edit `templates/thunar-gtk.css` for widget styling or `thunar/build.mjs` for
the scalable folder icons, then run `theme build`. Colors always come from
Marble roles. The selected icons are Colloid, with its original folder shapes
recolored to Marble's clay tones. Source place icons and their GPL license
are in `vendor/colloid/`; the installed `Colloid-Light` / `Colloid-Dark`
themes supply the other icons, with Papirus as a fallback. To install Colloid
on a fresh machine, clone https://github.com/vinceliuice/Colloid-icon-theme
and run its `install.sh` as your regular user (default user icon directory).
Light/dark switches are
live; restart Thunar after rebuilding a theme under the same name because
GTK caches loaded stylesheets.

The initial layout uses an icon grid, a compact shortcuts sidebar, a hidden
menubar, local thumbnails and double-click navigation. `F3` toggles split
view, `Ctrl+L` edits the path, `Ctrl+T` opens a tab, `Ctrl+H` shows hidden
files, and `Ctrl+M` toggles the menubar. Preferences remain editable in Thunar.

## Websites with Stylus

`Marble — ChatGPT`, `Marble — Teams`, `Marble — GitHub` and `Marble — Outlook` are installed and
enabled in Chromium's Stylus extension. Each style contains both palettes and selects one with
`prefers-color-scheme`, so the existing rofi switch updates open pages without
a reload. They apply only to their named websites.

ChatGPT maps its semantic surface, text, button and code tokens to Marble,
including the Chat and Work views. Teams maps Fluent UI tokens for its shell,
cards, messages, menus, presence indicators and status colors. Sent Teams
messages use a warm shaded surface instead of the native purple. GitHub maps
Primer tokens, syntax colors, added/deleted lines and contribution levels;
both navigation loading bars use Marble's primary accent. Outlook maps Fluent
and Office/Fabric tokens, uses quiet command icons and replaces its wallpaper
with tiny dots on a warm background, 12px between the mail panes and 16px below
the toolbar. Reading cards use borders inside their boxes to avoid clipping.
Its message-list header sits flush within the panel; scrollbars use soft,
rounded thumbs on transparent tracks at 6px wide.
The dot texture is generated with CSS,
so it stays crisp and recolors with the mode switch. Message content and images
retain their authored styling. Large headings use
Fraunces; code uses MonaspiceNe Nerd Font. Uploaded images keep their colors.

Edit `templates/<site>.user.css` for selectors and typography, where `<site>` is
`chatgpt`, `teams`, `github` or `outlook`. The site token mappings live in
`stylus/*-tokens.mjs`. Run
`theme build` (or `theme sync` after palette changes) to generate:

- `stylus/chatgpt.user.css`
- `stylus/teams.user.css`
- `stylus/github.user.css`
- `stylus/outlook.user.css`

The installed styles are saved copies: after rebuilding, replace each style's
source in the Stylus editor with its generated UserCSS file and save. Ordinary
light/dark switches need no reinstallation. The original Stylus styles were
backed up in `~/.config/chromium/MarbleBackups/` before installation.

For browser automation, Codex's `chrome-devtools` MCP entry uses
`--autoConnect --userDataDir=/home/x_x/.config/chromium`. Chromium's
`chrome://inspect/#remote-debugging` must allow debugging for the running
instance. Chromium prompts when a new client connects. This connects to the
ordinary profile containing Stylus and the user's existing tabs.

## wallpaper

The one part of the rice that is a photograph rather than a colour, so it is
also the one part that does not live under `out/`: the files are tens of
megabytes and have no business in the repo. `wallpaper.conf` names one render
per mode and the switch pushes the matching one in with `awww`:

```
WALLPAPER_LIGHT="$HOME/Pictures/city-rtx-marble-light.png"
WALLPAPER_DARK="$HOME/Pictures/city-rtx-marble-dark.png"
```

Both are the same scene rendered against the two grounds, so changing sets
means changing both lines together. Empty either one and the switch skips the
wallpaper; a path that is not there is reported like any other skipped poke
rather than failing the switch.

`hypr/land/autostart.lua` starts `awww-daemon` and nothing else — the image
comes from the `theme apply` it already ran at login, which is why there is no
wallpaper hardcoded there any more.

## auto

`theme set auto` resolves the mode against the clock: dark from `DARK_AFTER`,
light from `LIGHT_AFTER`, both in `auto.conf`, both local-time hours.

`marble-theme.timer` re-resolves hourly (`Persistent=true`, so a crossing the
machine slept through is caught on wake), and `hypr/land/autostart.lua` applies
it at login. Applying a mode that is already on is idempotent — a symlink write
and a few no-op pokes.

## Changing a colour

Edit it in the Marble repo, then:

```
theme sync
```

That re-vendors `marble.json`, regenerates both modes, and re-applies the live
one. `build.mjs` prints a contrast report on every build — every ink against
every ground it actually lands on — and flags anything under its floor. It does
not refuse to build; some accents only ever carry icons or large type and are
allowed to sit lower.

To change what a colour is *used for* rather than what it is, edit `roles.json`
and run `theme build`.

## neovim

Three files, in the order the colour flows through them:

| | |
|---|---|
| `nvim/lua/marble.lua` | reads `out/marble.lua`; hands out roles for the live mode, and owns `:Marble` / `MarbleReload()` |
| `nvim/lua/configs/theme.lua` | maps those roles onto Kanagawa's, which supplies the several thousand highlight links a modern Neovim needs |
| `nvim/lua/marble_syntax.lua` | **the design** — what colour applies to what, capture by capture, over the top |

The idea in one line: **cool hues are structure, warm hues are data, and
everything else is ink.**

| | | |
|---|---|---|
| **cool** | keywords `violet` · functions `blue` · types `teal` | the shape of the program |
| **warm** | strings `green` · literals `terracotta` · escapes `amber` | the values moving through it |
| **ink** | variables `fg` · fields `clay` · operators and punctuation `fg_dim` / `muted` | the connective tissue |

Roughly two thirds of a screen ends up ink, which is the point: colour means
something because most of the page has none. Within a family the same hue
carries the whole concept and intensity does the rest — a declared function is
bold blue and a called one is plain blue, so `open` and `open()` are the same
colour and still tell each other apart. Module paths and primitives (`std::`,
`io::`, `u32`, `usize`) recede to ink, which is what keeps teal meaning "a type
someone named" rather than turning a Rust file into teal soup.

Decoration is rationed just as tightly:

```
bold           a name is being born here — a declaration, or a constant
italic         prose, or a name from outside this scope: comments,
               parameters, macros, attributes
undercurl      diagnostics, always and only. A squiggle means something
               is wrong, never "this is a string"
strikethrough  deprecated
```

### Tweaking it

The knobs at the top of `marble_syntax.lua` are live:

```
:MarbleSyn                      list them
:MarbleSyn string_hue yellow    strings in sand rather than olive
:MarbleSyn field_tone dim       struct fields back to plain ink
:MarbleSyn borrowed_italic on   lean modules and builtin types too
:MarbleSyn reset
```

Each one re-applies immediately, so a variation costs a command and a look
rather than an edit and a restart. Set one permanently by editing `M.defaults`.

### The frame around the syntax

`nvim/lua/highlights.lua` owns everything that is not code: the editor's own
furniture, and every plugin surface that floats over a buffer.

The editor runs **transparent**, which has one consequence worth stating
plainly: `surface` is not painted by Neovim at all — it is the terminal's
ground showing through — so it is useless as a highlight. A CursorLine in
`surface` is a CursorLine you cannot see, which is exactly what it was. Every
tint therefore steps *away* from the page, and each layer that can sit on top
of another gets its own step:

```
surface        the page            (terminal ground — never used as a tint)
surface_dim    the rail            (explorer, pickers: a panel, not a page)
surface_shade  folds, colorcolumn  (one step off the page)
surface_sunk   selection, refs     (a second step, so it reads over the page)
surface_float  floats              (a lifted sheet: menus, popups, notifications)
```

That is what keeps a search match inside a visual selection legible as two
separate things.

The cursor line is deliberately not in that stack. `cursorlineopt` is set to
`number`, so the current line is marked in the number column — in the accent
for the current mode — and the text itself sits on the same page as every
other line. A band running the full width is the loudest thing in an otherwise
quiet editor, and it was carrying less information than the number already
does.

Anything that floats is opaque, for the same reason: a completion menu with live code showing through it is the single worst
thing transparency does to an editor — and snacks' notifications, which link
themselves to `Normal`, were doing precisely that.

Borders are one set everywhere, and the choice of *character* is the point.
Box-drawing glyphs differ in where inside the cell the stroke is painted:
`─ │ ┌ ┐` run down the middle of it, leaving half a cell of dead space between
the line and the content on every side — a box drawn near a window rather than
around one, which is what `single` and `rounded` both are. `▔ ▁ ▏ ▕` are
one-eighth blocks painted hard against the cell's own edge, so the frame lands
flush on the window rectangle. The editor uses the second set, defined once in
`nvim/lua/marble_border.lua`, and each side takes the block that sits on *its*
edge — put `▏` on a right edge and the rule floats a cell away again.

Two consequences of that set are worth knowing, because both are forced.

**The corners come from a different Unicode block.** A corner has to be a real
L join — the horizontal running to the end and turning down into the upright.
No combination of `▔ ▁ ▏ ▕` can do it, because one cell holds one character:
give the corner the upright and the top rule starts a cell in from it, give it
the horizontal and the upright starts a row below. Both leave a notch. The join
comes from *Symbols for Legacy Computing*, which carries one-eighth blocks with
the corner already in them — `🭽` U+1FB7D, `🭾` U+1FB7E, `🭿` U+1FB7F, `🭼`
U+1FB7C. Each is exactly the two eighth-blocks of its corner drawn in one cell
at the same offsets, so `▔` meets `🭾` meets `▕` with nothing between them.
They sit above the BMP, which is fine for a border character, and Ghostty draws
the whole `1FB00` block procedurally rather than from the font.

**The horizontals are heavier than the uprights, and cannot not be.** `▔` is an
eighth of the cell's *height* and `▏` an eighth of its *width*, and a terminal
cell is about twice as tall as it is wide — measured on this setup, ~5.7px
against ~3.8px. There is no thinner horizontal block in Unicode and no
right-hand quarter block to thicken the uprights with, so an even-weight flush
frame is not constructible: box drawing has even weight and perfect joins and
pays for it by sitting in the middle of the cell. This is the price of flush;
the corners closing is what keeps it reading as a frame.

`winborder` in `nvim/lua/settings.lua` pushes that set at every float whose
plugin never thought to offer the option (lazy had no border at all); the ones
that insist on naming their own — lazy, mason, dap, tv, telescope, lspconfig —
read the same table. Split separators come from the same family through
`fillchars` — including the junctions, which need thinking about: an upright
sits on its cell's *left* edge and a horizontal on its cell's *top* edge, so
two separators only meet where the cell between them carries both. That cell is
`🭽` again, which is exactly a full-height left bar plus a full-width top bar,
and it serves as the cross and as the two T-junctions where a stroke has to
continue past it (`verthoriz`, `vertright`, `horizdown`). The other two need
nothing extra — a rule arriving from the left already ends on the junction
cell's left edge, where its upright is drawn, and an upright arriving from
above already ends on its top edge, where its horizontal is drawn — so
`vertleft` is a plain `▏` and `horizup` a plain `▔`. Getting this wrong is what
left nvim-dap's panel corners broken with every rule stopping short of the
separator. The explorer takes a single flush rule down its own right edge
rather than a frame, because a rail is a panel and not a float.

That last one has a trap in it worth knowing about. snacks works out how many
rows and columns a border costs from *overlapping* ranges that include the
corner slots — `right` is slots 3–5, which is topright/right/botright, and
`left` is 7–8 plus 1. Carry a side's own character into its corner slots and
snacks concludes the two perpendicular sides have borders too: a rule down the
right edge reserves a blank row above and below the panel, and a rule under a
search field insets it by a column on each side. `M.sides()` therefore fills a
corner only when *both* of its sides are actually drawn, which is what keeps a
single-sided rule costing one line in one direction. The colour is
`edge_strong`, the same rule Hyprland draws around the focused window, so a
float inside the editor and a window on the desktop are outlined at one weight.

The one surface that cannot follow is **television's own panes**: tv draws them
itself and its `border_type` accepts only `none`, `plain`, `rounded` and
`thick` — no edge-block family exists in ratatui's set. tv's *window* takes the
editor's border; its interior is still `rounded` in
`~/.config/television/config.toml`.

Two plugins ship enough of their own palette to need repainting rather than
inheriting: **lazy**, whose "reason" groups link to `Constant`, `Character` and
`@field` and so turned the plugin list into a wall of clay under a scheme
where warm means *data*; and **mason**, which paints its headings and tabs as
filled blocks in its own accent. Both are flattened to the rice's accents in
`highlights.lua`.

### The dashboard

Set like the front page of a printed thing: a masthead banded by a heavy rule
above and a hairline below, the working directory as a running head, one
measured column of entries hung off a margin, and a colophon. Everything is
left-aligned inside a fixed 58-column measure which is itself centred, so the
page has a flush left edge and a real margin rather than six differently-sized
things stacked on a centre line.

The entries are laid out by hand rather than by snacks' `preset.keys`, which
puts the key hard right against the pane edge — a table of contents with the
page numbers on the wrong side. Setting `text` on an item overrides the layout
while `key` and `action` still bind.

### Two things worth knowing before editing it

**Neovim merges the attributes of overlapping highlights.** A token painted
`@type.builtin` by treesitter and `@lsp.type.namespace` by the language server
takes its colour from the server and its *italic from either one*. So
decoration compounds, and — the part that surprises — `bold = false` on the
higher-priority group does **not** turn the lower one's bold off; Neovim reads
it as "unset", not "off". A decoration can only be prevented by not asking for
it in the first place, which is why `@constant` is plain and bold is left to
the groups a language server actually confirms.

**Language servers disagree with themselves.** rust-analyzer calls an immutable
binding `const` and a `const` item's *uses* `struct`; TypeScript marks every
`const` `readonly`, so that modifier cannot be coloured at all. The
`@lsp.type.*` block near the bottom of `marble_syntax.lua` exists to point all
of that back at the same three families, and one `LspTokenUpdate` rule repaints
SCREAMING_SNAKE names the servers lost. That rule is the only place in the
scheme that guesses anything from spelling.

Treesitter highlighting is what all of the above rides on, and on
nvim-treesitter's `main` branch it is not automatic — the plugin only installs
parsers now, and `vim.treesitter.start()` is called per buffer from
`nvim/lua/configs/treesitter.lua`. Without that the editor falls back to Vim's
regex syntax, every `@capture` here is dead weight, and the palette never
reaches code.

## Where the rice disagrees with Marble

Three places, all in `roles.json`, all deliberate:

**`aqua` → `blue`.** Dragon's aqua was `#8ea4a2`, a muted grey-green a hair off
its blue. Marble dropped it; blue is where that role actually lived, and the
two were near-indistinguishable anyway.

Marble's dark `teal` used to be `#79cbb8`, a vivid mint, and it was measurably
the odd one out in its own palette: **L 0.78, C 0.085** in OKLCh — the lightest
colour in Marble Dark after `fg`, and 2.6× the chroma of every other structural
hue (`blue` and `violet` both sit at 0.033). The editor puts types on that
role, and types are on nearly every line, so the loudest colour in the scheme
was landing on the most frequent token in the file. It is now `#7ab2a4` —
**L 0.72, C 0.062**, which is exactly `green`'s chroma, so teal sits *with* the
other accents instead of above them. It keeps roughly twice `blue`'s chroma on
purpose: pulled any further down it lands back on Dragon's aqua and stops being
distinguishable from the functions beside it. `mint` keeps the old vivid tone,
and is now named for what it actually is.

**`hairline` → `edge_dim`.** `bg_shade` is a whisper — it worked on the dark
ground and vanished on paper. Slate draws its sidebar rule in `edge_dim`, so
that is the system's hairline. `surface_shade` is still the fill.

**`ansi.bright_red` → `teal`.** Marble puts terracotta in the bright warm
slots. Claude Code runs its `*-ansi` themes off slot 9, so its throbber came
out orange. Teal is free now that `aqua` points at blue. Plain red (slot 1) is
untouched, so real errors stay red. The `ansi` block is the general mechanism:
any slot can be overridden there without editing the scheme.

Also `terminal.cursor` → `primary`: Marble's band puts the cursor on yellow;
the rice runs blue, like every other pointer in it.

## What is generated

Everything under `out/` and these:

```
ghostty/themes/marble-light      ghostty/themes/marble-dark
vesktop/themes/marble.css        (gitignored; from templates/vesktop.css)
starship.toml                    (gitignored; from templates/starship.toml)
```

Two of these are written over on every switch rather than imported, because
neither format has an include: the Discord stylesheet and the prompt config are
rendered whole from `templates/`. Edit the template, never the copy.

starship deliberately does **not** go through `STARSHIP_CONFIG`. An env var only
reaches shells started with it set, so an older shell, a login shell, root or a
script would fall through to a config declaring `palette = "marble"` with no
such palette in it and warn on every prompt. A real file at the path starship
already looks in has no such gap.

tmux options live in the *server*, not the file, so a server that predates an
edit to `~/.tmux.conf` keeps the old `status-left`. The switcher notices — if
the live `status-left` does not reference `@m_`, it re-reads the whole config
once instead of just the generated half.

`out/` is committed on purpose: it only changes when the palette does, and
keeping it in the repo means a fresh machine gets the whole rice without
running node. `state` and `current` are not — they are per-machine.
