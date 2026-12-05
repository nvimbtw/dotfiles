// Fluent UI tokens shared by Teams' shell, conversations and portaled menus.
export function teamsTokens() {
  const tokens = {}
  const role = (name) => `var(--m-${name.replaceAll("_", "-")})`
  const set = (names, value) => {
    for (const name of names.split(/\s+/).filter(Boolean)) tokens[name] = value
  }
  const tint = (ink, amount = 12) => `color-mix(in srgb, ${role(ink)} ${amount}%, ${role("surface")})`

  set(`--themeBackgroundColor --themeLoadingScreenColor`, role("surface"))
  set(`--themeTitleBarBackgroundColor`, role("surface_dim"))
  set(`--themeColor`, role("fg"))
  set(`--themeTitleBarColor --themeCarouselTextColor`, role("fg_dim"))
  set(`--themeTitleBarButtonHoverColor`, role("fg"))
  set(`--themeTitleBarButtonHoverBackgroundColor`, role("surface_shade"))

  const surfaces = {
    1: "surface_raised", 2: "surface", 3: "surface", 4: "surface_dim",
    5: "surface_dim", 6: "surface_shade", 7: null, 8: "surface_raised",
  }
  for (const [n, surface] of Object.entries(surfaces)) {
    tokens[`--colorNeutralBackground${n}`] = surface ? role(surface) : "transparent"
    for (const [state, value] of Object.entries({Hover: "surface_shade", Pressed: "surface_sunk", Selected: "slate"})) {
      tokens[`--colorNeutralBackground${n}${state}`] = role(value)
    }
  }
  set(`--colorNeutralBackgroundAlpha --colorNeutralBackgroundAlpha2`,
    `color-mix(in srgb, ${role("surface")} 85%, transparent)`)
  set(`--colorNeutralBackgroundStatic --colorNeutralBackgroundDisabled
    --colorNeutralBackgroundDisabled2 --colorNeutralBackgroundInvertedDisabled
    --colorNeutralCardBackgroundDisabled --colorDefaultBackground7`, role("surface_dim"))
  set(`--colorNeutralCardBackground`, role("surface_raised"))
  set(`--colorNeutralCardBackgroundHover`, role("surface_shade"))
  set(`--colorNeutralCardBackgroundPressed`, role("surface_sunk"))
  set(`--colorNeutralCardBackgroundSelected`, role("slate"))
  for (const state of ["", "Hover", "Pressed", "Selected"]) {
    tokens[`--colorNeutralBackgroundInverted${state}`] = role(state ? "surface_shade" : "surface_float")
    tokens[`--colorNeutralForegroundInverted${state}`] = role("fg")
    tokens[`--colorNeutralForegroundInvertedLink${state}`] = role("primary")
  }
  set(`--colorNeutralForegroundInverted2`, role("fg_dim"))
  set(`--colorNeutralForegroundInvertedDisabled --colorNeutralForegroundDisabled`, role("muted"))
  set(`--colorNeutralForeground1Static`, role("fg"))
  set(`--colorNeutralForegroundStaticInverted --colorNeutralForegroundOnBrand`, role("surface"))
  for (const [n, ink] of Object.entries({1: "fg", 2: "fg_dim", 3: "muted", 4: "muted", 5: "fg_dim"})) {
    tokens[`--colorNeutralForeground${n}`] = role(ink)
    for (const state of ["Hover", "Pressed", "Selected"]) {
      tokens[`--colorNeutralForeground${n}${state}`] = role("fg")
    }
  }
  for (const state of ["", "Hover", "Pressed", "Selected"]) {
    tokens[`--colorNeutralForeground2Link${state}`] = role("primary")
    for (const n of [2, 3]) tokens[`--colorNeutralForeground${n}Brand${state}`] = role("primary")
    tokens[`--colorBrandForeground1${state}`] = role("primary")
    tokens[`--colorBrandForeground2${state}`] = role("primary")
    tokens[`--colorBrandForegroundLink${state}`] = role("primary")
    tokens[`--colorBrandForegroundOnLight${state}`] = role("primary")
    tokens[`--colorBrandForegroundInverted${state}`] = role("primary")
    tokens[`--colorBrandBackground${state}`] = role("primary")
    tokens[`--colorCompoundBrandBackground${state}`] = role("primary")
    tokens[`--colorCompoundBrandForeground1${state}`] = role("primary")
    tokens[`--colorCompoundBrandStroke${state}`] = role("primary")
    tokens[`--colorTeamsBrand1${state}`] = role("primary")
    tokens[`--colorBrandBackground2${state}`] = tint("primary", state ? 20 : 12)
    tokens[`--colorBrandBackgroundInverted${state}`] = role(state ? "surface_shade" : "surface_raised")
    tokens[`--colorBrandStroke2${state}`] = tint("primary", 45)
    for (const n of [1, 2, 3, 4]) tokens[`--colorNeutralStroke${n}${state}`] = role(n === 1 ? "edge" : "edge_dim")
    tokens[`--colorNeutralStrokeAccessible${state}`] = role(state ? "primary" : "edge_strong")
    tokens[`--colorNeutralStrokeOnBrand2${state}`] = role("surface")
    tokens[`--colorSubtleBackground${state}`] = !state ? "transparent" : role(state === "Selected" ? "slate" : state === "Pressed" ? "surface_sunk" : "surface_shade")
    tokens[`--colorSubtleBackgroundInverted${state}`] = tokens[`--colorSubtleBackground${state}`]
    tokens[`--colorSubtleBackgroundLightAlpha${state}`] = tokens[`--colorSubtleBackground${state}`]
  }
  set(`--colorBrandBackgroundStatic --colorBrandBackground3Static --colorBrandBackground4Static`, role("primary"))
  set(`--colorBrandStroke1 --colorStrokeFocus1 --colorStrokeFocus2`, role("primary"))
  set(`--colorBrandStroke2Contrast`, tint("primary", 55))
  set(`--colorNeutralStrokeOnBrand`, role("surface"))
  set(`--colorNeutralStrokeDisabled --colorNeutralStrokeDisabled2
    --colorNeutralStrokeInvertedDisabled --colorNeutralStrokeSubtle
    --colorNeutralStrokeAlpha --colorNeutralStrokeAlpha2 --colorTeamsNeutralStrokeSubtleAlpha`, role("edge_dim"))
  set(`--colorNeutralStencil1 --colorNeutralStencil1Alpha --colorNeutralStencil2 --colorNeutralStencil2Alpha`, role("surface_shade"))
  set(`--colorBackgroundOverlay`, `color-mix(in srgb, ${role("surface_dim")} 70%, transparent)`)
  set(`--colorScrollbarOverlay`, role("edge_strong"))
  set(`--colorAvatarBackground`, tint("violet_strong", 18))
  set(`--colorAvatar`, role("violet_strong"))

  const palettes = {
    Red: "red", DarkRed: "red", Cranberry: "red",
    Green: "green_strong", DarkGreen: "green_strong", LightGreen: "green_strong", Forest: "green_strong",
    Seafoam: "teal", Teal: "teal", LightTeal: "teal", Steel: "teal",
    Blue: "primary", RoyalBlue: "primary", Cornflower: "primary", Navy: "primary",
    Purple: "violet_strong", Lavender: "violet_strong", Grape: "violet_strong", Lilac: "violet_strong",
    Berry: "pink", Pink: "pink", Magenta: "pink", Plum: "pink",
    Yellow: "clay", Marigold: "clay", Gold: "clay", Brass: "clay",
    DarkOrange: "terracotta_strong", Pumpkin: "terracotta_strong", Peach: "terracotta_strong", Brown: "clay",
    Beige: "fg_dim", Mink: "fg_dim", Platinum: "fg_dim", Anchor: "fg_dim",
  }
  for (const [family, ink] of Object.entries(palettes)) {
    for (const suffix of ["Foreground1", "Foreground2", "Foreground3", "ForegroundInverted", "Foreground1HCBlack", "Border1", "Border2", "BorderActive"]) {
      tokens[`--colorPalette${family}${suffix}`] = role(ink)
    }
    for (const n of [1, 2]) tokens[`--colorPalette${family}Background${n}`] = tint(ink, n === 1 ? 8 : 16)
    for (const state of ["", "Hover", "Pressed"]) tokens[`--colorPalette${family}Background3${state}`] = role(ink)
  }
  for (const [status, ink] of Object.entries({Danger: "red", Success: "green_strong", Warning: "clay"})) {
    for (const suffix of ["Foreground1", "Foreground2", "Foreground3", "ForegroundInverted", "Border1", "Border2", "BorderActive"]) {
      tokens[`--colorStatus${status}${suffix}`] = role(ink)
    }
    for (const n of [1, 2]) tokens[`--colorStatus${status}Background${n}`] = tint(ink, n === 1 ? 8 : 16)
    for (const state of ["", "Hover", "Pressed"]) tokens[`--colorStatus${status}Background3${state}`] = role(ink)
  }
  const hairline = `0 0 0 1px ${role("edge_dim")}`
  const floating = `${hairline}, 0 8px 24px color-mix(in srgb, ${role("surface_dim")} 35%, transparent)`
  for (const n of [2, 4, 8, 16, 28, 64]) {
    for (const kind of ["", "Brand"]) tokens[`--shadow${n}${kind}`] = n < 8 ? hairline : floating
  }
  for (const suffix of ["", "Lighter", "Darker"]) {
    tokens[`--colorNeutralShadowAmbient${suffix}`] = "transparent"
    tokens[`--colorNeutralShadowKey${suffix}`] = "transparent"
  }
  set(`--colorBrandShadowAmbient --colorBrandShadowKey`, "transparent")
  for (const state of ["Hover", "Focus", "Active"]) {
    for (const n of [1, 2, 3, 4]) {
      tokens[`--colorTeamsButtonComposite${state}Shadow${n}`] = "transparent"
      tokens[`--colorTeamsComposite${state}Shadow${n}`] = "transparent"
    }
  }
  return tokens
}
