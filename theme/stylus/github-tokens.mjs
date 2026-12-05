// Primer's current tokens, with aliases for older repository views.
export function githubTokens() {
  const tokens = {}
  const role = (name) => `var(--m-${name.replaceAll("_", "-")})`
  const set = (names, value) => {
    for (const name of names.split(/\s+/).filter(Boolean)) tokens[name] = value
  }
  const tint = (ink, amount = 12) => `color-mix(in srgb, ${role(ink)} ${amount}%, ${role("surface")})`

  set(`--bgColor-default --dashboard-bgColor --color-canvas-default
    --color-notifications-row-bg --color-project-sidebar-bg --color-workflow-card-bg`, role("surface"))
  set(`--bgColor-muted --bgColor-inset --page-header-bgColor --header-bgColor
    --color-canvas-subtle --color-canvas-inset --color-header-bg --color-project-header-bg
    --color-notifications-row-read-bg --timelineBadge-bgColor`, role("surface_dim"))
  set(`--card-bgColor --bgColor-white --color-canvas-overlay`, role("surface_raised"))
  set(`--overlay-bgColor --tooltip-bgColor`, role("surface_float"))
  set(`--bgColor-emphasis --bgColor-inverse --bgColor-black
    --color-canvas-emphasis`, role("fg"))
  set(`--bgColor-neutral-emphasis --counter-bgColor-emphasis --progressBar-bgColor-neutral`, role("muted"))
  set(`--bgColor-neutral-muted --bgColor-disabled --counter-bgColor-muted
    --color-neutral-muted --button-inactive-bgColor --progressBar-track-bgColor
    --skeletonLoader-bgColor --avatarStack-fade-bgColor-default --avatarStack-fade-bgColor-muted`, role("surface_shade"))
  set(`--sideNav-bgColor-selected --selectMenu-bgColor-active
    --reactionButton-selected-bgColor-rest --reactionButton-selected-bgColor-hover
    --selection-bgColor --highlight-neutral-bgColor`, role("slate"))
  set(`--menu-bgColor-active`, role("surface_shade"))
  set(`--fgColor-default --fgColor-black --color-fg-default --color-user-mention-fg
    --tooltip-fgColor --header-fgColor-default --header-fgColor-logo --color-header-text`, role("fg"))
  set(`--fgColor-muted --fgColor-neutral --fgColor-draft --color-fg-muted
    --button-inactive-fgColor --underlineNav-iconColor-rest`, role("fg_dim"))
  set(`--fgColor-disabled --color-fg-subtle`, role("muted"))
  set(`--fgColor-link --fgColor-accent --color-accent-fg --color-fg-link
    --reactionButton-selected-fgColor-rest --reactionButton-selected-fgColor-hover
    --treeViewItem-leadingVisual-iconColor-rest --color-marketing-icon-primary
    --color-marketing-icon-secondary`, role("primary"))
  set(`--fgColor-onEmphasis --fgColor-onInverse --fgColor-white --color-text-white
    --color-fg-on-emphasis`, role("surface"))
  set(`--borderColor-default --borderColor-muted --borderColor-translucent
    --borderColor-disabled --borderColor-neutral-muted --color-border-default
    --color-border-muted --overlay-borderColor --header-borderColor-divider
    --headerSearch-borderColor --avatar-borderColor --underlineNav-borderColor-hover`, role("edge_dim"))
  set(`--borderColor-emphasis --borderColor-neutral-emphasis`, role("edge"))
  set(`--focus-outlineColor --focus-outline-color --underlineNav-borderColor-active`, role("primary"))
  set(`--headerSearch-bgColor --avatar-bgColor`, role("surface_raised"))
  set(`--avatar-shadow`, `0 0 0 1px ${role("edge_dim")}`)
  set(`--overlay-backdrop-bgColor`, `color-mix(in srgb, ${role("surface_dim")} 70%, transparent)`)
  set(`--color-project-gradient-in`, role("surface"))
  set(`--color-project-gradient-out`, "transparent")

  const semantic = {
    accent: "primary", success: "green_strong", open: "green_strong",
    attention: "clay", severe: "terracotta_strong", danger: "red", closed: "red",
    done: "violet_strong", upsell: "violet_strong", sponsors: "pink", draft: "fg_dim",
  }
  for (const [kind, ink] of Object.entries(semantic)) {
    tokens[`--fgColor-${kind}`] = role(ink)
    tokens[`--bgColor-${kind}-emphasis`] = role(ink)
    tokens[`--bgColor-${kind}-muted`] = tint(ink)
    tokens[`--borderColor-${kind}-emphasis`] = role(ink)
    tokens[`--borderColor-${kind}-muted`] = tint(ink, 40)
    tokens[`--progressBar-bgColor-${kind}`] = role(ink)
    tokens[`--color-${kind}-fg`] = role(ink)
    tokens[`--color-${kind}-emphasis`] = role(ink)
    tokens[`--color-${kind}-subtle`] = tint(ink)
    tokens[`--color-${kind}-muted`] = tint(ink, 25)
  }
  for (const state of ["rest", "hover", "active", "selected", "disabled"]) {
    const disabled = state === "disabled"
    const pressed = state === "active" || state === "selected"
    tokens[`--button-default-bgColor-${state}`] = role(disabled ? "surface_dim" : pressed ? "surface_sunk" : state === "hover" ? "surface_shade" : "surface_raised")
    tokens[`--button-default-fgColor-${state}`] = role(disabled ? "muted" : "fg")
    tokens[`--button-default-borderColor-${state}`] = role("edge_dim")
    tokens[`--button-primary-bgColor-${state}`] = disabled ? tint("primary", 40) : role("primary")
    tokens[`--button-primary-fgColor-${state}`] = role(disabled ? "fg_dim" : "surface")
    tokens[`--button-primary-iconColor-${state}`] = tokens[`--button-primary-fgColor-${state}`]
    tokens[`--button-primary-borderColor-${state}`] = disabled ? role("edge_dim") : role("primary")
    for (const kind of ["invisible", "outline", "danger"]) {
      const ink = kind === "danger" ? "red" : "primary"
      const filled = kind !== "invisible" && !disabled && (pressed || state === "hover")
      tokens[`--button-${kind}-bgColor-${state}`] = filled ? role(ink) : kind === "invisible" && state === "rest" ? "transparent" : role(disabled ? "surface_dim" : "surface_shade")
      tokens[`--button-${kind}-fgColor-${state}`] = role(disabled ? "muted" : filled ? "surface" : kind === "invisible" ? "fg" : ink)
      tokens[`--button-${kind}-iconColor-${state}`] = tokens[`--button-${kind}-fgColor-${state}`]
      tokens[`--button-${kind}-borderColor-${state}`] = kind === "invisible" ? "transparent" : role("edge_dim")
    }
    tokens[`--control-bgColor-${state}`] = role(disabled ? "surface_dim" : pressed ? "surface_shade" : "surface_raised")
    tokens[`--control-fgColor-${state}`] = role(disabled ? "muted" : "fg")
    tokens[`--control-iconColor-${state}`] = role("fg_dim")
    tokens[`--control-borderColor-${state}`] = role("edge_dim")
    tokens[`--control-transparent-bgColor-${state}`] = state === "rest" ? "transparent" : role("surface_shade")
    tokens[`--control-transparent-borderColor-${state}`] = "transparent"
    tokens[`--control-checked-bgColor-${state}`] = disabled ? role("muted") : role("primary")
    tokens[`--control-checked-fgColor-${state}`] = role("surface")
    tokens[`--control-checked-borderColor-${state}`] = disabled ? role("edge_dim") : role("primary")
    tokens[`--controlKnob-bgColor-${state}`] = role(disabled ? "surface_shade" : "surface_float")
    tokens[`--controlKnob-borderColor-${state}`] = role("edge_dim")
    tokens[`--controlTrack-bgColor-${state}`] = role("surface_shade")
    tokens[`--controlTrack-fgColor-${state}`] = role("fg_dim")
    tokens[`--controlTrack-borderColor-${state}`] = role("edge_dim")
    tokens[`--control-danger-bgColor-${state}`] = tint("red", pressed ? 20 : 12)
    tokens[`--control-danger-fgColor-${state}`] = role("red")
    for (const kind of ["default", "primary", "invisible", "danger"]) {
      tokens[`--buttonKeybindingHint-${kind}-bgColor-${state}`] = role(kind === "primary" ? "primary_dim" : "surface_shade")
      tokens[`--buttonKeybindingHint-${kind}-fgColor-${state}`] = role(kind === "primary" ? "surface" : disabled ? "muted" : "fg_dim")
      tokens[`--buttonKeybindingHint-${kind}-borderColor-${state}`] = role("edge_dim")
      tokens[`--buttonCounter-${kind}-bgColor-${state}`] = kind === "primary" ? tint("surface", 20) : role("surface_shade")
      tokens[`--buttonCounter-${kind}-fgColor-${state}`] = role(kind === "primary" ? "surface" : "fg_dim")
    }
  }
  set(`--control-fgColor-placeholder`, role("muted"))
  set(`--control-borderColor-emphasis`, role("edge"))
  set(`--control-borderColor-danger`, role("red"))
  set(`--control-borderColor-warning`, role("clay"))
  set(`--control-borderColor-success`, role("green_strong"))
  set(`--controlKnob-bgColor-checked`, role("surface"))
  set(`--controlKnob-borderColor-checked`, role("primary"))
  set(`--button-star-iconColor`, role("yellow"))

  const families = {
    gray: "fg_dim", blue: "primary", indigo: "violet_strong", purple: "violet_strong", plum: "violet_strong",
    green: "green_strong", lime: "green_strong", olive: "green_strong", pine: "green_strong",
    teal: "teal", cyan: "teal", yellow: "clay", lemon: "clay", orange: "terracotta_strong",
    coral: "terracotta", red: "red", pink: "pink", brown: "clay", auburn: "clay",
  }
  for (const [name, ink] of Object.entries(families)) {
    for (const state of ["rest", "hover", "active"]) {
      tokens[`--label-${name}-fgColor-${state}`] = role(ink)
      tokens[`--label-${name}-bgColor-${state}`] = tint(ink, state === "rest" ? 10 : state === "hover" ? 16 : 22)
    }
    tokens[`--label-${name}-borderColor`] = tint(ink, 35)
    tokens[`--display-${name}-fgColor`] = role(ink)
    tokens[`--display-${name}-bgColor-emphasis`] = role(ink)
    tokens[`--display-${name}-borderColor-emphasis`] = role(ink)
    tokens[`--display-${name}-bgColor-muted`] = tint(ink)
    tokens[`--display-${name}-borderColor-muted`] = tint(ink, 40)
    tokens[`--data-${name}-color-emphasis`] = role(ink)
    tokens[`--data-${name}-color-muted`] = tint(ink, 20)
  }
  set(`--topicTag-borderColor`, tint("primary", 35))

  for (const side of ["addition", "deletion"]) {
    const ink = side === "addition" ? "green_strong" : "red"
    for (const area of ["Line", "Num", "Word"]) {
      tokens[`--diffBlob-${side}${area}-bgColor`] = tint(ink, area === "Word" ? 28 : area === "Num" ? 20 : 10)
      tokens[`--diffBlob-${side}${area}-fgColor`] = role("fg")
    }
  }
  set(`--diffBlob-emptyLine-bgColor --diffBlob-emptyNum-bgColor`, role("surface_dim"))
  set(`--diffBlob-hunkLine-bgColor --diffBlob-hunkNum-bgColor-rest`, tint("primary"))
  set(`--diffBlob-hunkLine-fgColor --diffBlob-hunkNum-fgColor-rest --diffBlob-expander-iconColor`, role("fg_dim"))
  set(`--diffBlob-hunkNum-bgColor-hover`, role("primary"))
  set(`--diffBlob-hunkNum-fgColor-hover`, role("surface"))
  set(`--codeMirror-bgColor --codeMirror-gutters-bgColor --codeMirror-lines-bgColor`, role("surface_dim"))
  set(`--codeMirror-fgColor --codeMirror-cursor-fgColor --codeMirror-matchingBracket-fgColor`, role("fg"))
  set(`--codeMirror-lineNumber-fgColor --codeMirror-gutterMarker-fgColor-muted`, role("muted"))
  set(`--codeMirror-gutterMarker-fgColor-default`, role("primary"))
  set(`--codeMirror-selection-bgColor`, role("slate"))
  set(`--codeMirror-activeline-bgColor`, role("surface_shade"))
  const syntax = {
    comment: "muted", constant: "clay", entity: "primary", keyword: "violet_strong",
    storage: "violet_strong", string: "green_strong", support: "teal", variable: "fg",
  }
  for (const [name, ink] of Object.entries(syntax)) {
    tokens[`--codeMirror-syntax-fgColor-${name}`] = role(ink)
    tokens[`--color-prettylights-syntax-${name}`] = role(ink)
  }
  for (const [name, ink] of Object.entries({
    "entity-tag": "teal", "storage-modifier-import": "fg", "variable": "clay",
    "constant-other-reference-link": "primary", "string-regexp": "green_strong",
    "markup-heading": "primary", "markup-list": "clay", "markup-bold": "fg", "markup-italic": "fg",
    "markup-inserted-text": "green_strong", "markup-deleted-text": "red", "markup-changed-text": "clay",
    "meta-diff-range": "violet_strong", "brackethighlighter-unmatched": "red", "invalid-illegal-text": "red",
    "sublimelinter-gutter-mark": "muted", "carriage-return-text": "surface",
    "markup-ignored-text": "surface",
  })) tokens[`--color-prettylights-syntax-${name}`] = role(ink)
  for (const [name, ink] of Object.entries({
    "markup-inserted-bg": "green_strong", "markup-deleted-bg": "red", "markup-changed-bg": "clay", "invalid-illegal-bg": "red",
  })) tokens[`--color-prettylights-syntax-${name}`] = tint(ink)
  set(`--color-prettylights-syntax-carriage-return-bg`, role("red"))
  set(`--color-prettylights-syntax-markup-ignored-bg`, role("primary"))

  for (const season of ["default", "halloween", "winter"]) {
    const ink = season === "winter" ? "primary" : season === "halloween" ? "terracotta_strong" : "green_strong"
    for (let n = 0; n <= 4; n++) {
      tokens[`--contribution-${season}-bgColor-${n}`] = n === 0 ? role("surface_shade") : tint(ink, [0, 20, 40, 70, 100][n])
      tokens[`--contribution-${season}-borderColor-${n}`] = role("edge_dim")
    }
  }
  const hairline = `0 0 0 1px ${role("edge_dim")}`
  const floating = `${hairline}, 0 8px 24px color-mix(in srgb, ${role("surface_dim")} 35%, transparent)`
  set(`--shadow-floating-small --shadow-floating-medium --shadow-floating-large --shadow-floating-xlarge`, floating)
  set(`--shadow-resting-xsmall --shadow-resting-small --shadow-resting-medium
    --button-default-shadow-resting --button-primary-shadow-selected
    --button-outline-shadow-selected --button-danger-shadow-selected --shadow-inset`, "none")
  return tokens
}
