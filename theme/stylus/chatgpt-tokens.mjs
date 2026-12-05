// ChatGPT's current semantic tokens, plus aliases used by its older chat UI.
// Values reference Marble roles; the generated UserCSS carries both palettes.
export function chatgptTokens() {
  const tokens = {}
  const set = (names, value) => {
    for (const name of names.split(/\s+/).filter(Boolean)) tokens[name] = value
  }
  const role = (name) => `var(--m-${name.replaceAll("_", "-")})`
  set(`--color-surface --color-surface-recovery --color-surface-canvas
    --color-token-main-surface-primary --main-surface-primary
    --app-color-background-surface --app-color-background-surface-under
    --color-background-panel --color-background-activity-input
    --color-background-execution-traceback --color-background-artifact-preview
    --codex-base-surface --wb-surface-primary --smoothing-background-color
    --chat-background-color`, role("surface"))
  set(`--color-surface-secondary --color-token-sidebar-surface-primary
    --sidebar-surface-primary --sidebar-surface-secondary`, role("surface_dim"))
  set(`--color-surface-elevated --color-surface-card
    --app-color-background-elevated-primary --app-color-background-elevated-primary-opaque
    --color-background-composer-surface --color-background-page-search
    --color-background-viewer-control --composer-background-color
    --color-token-main-surface-secondary --main-surface-secondary`, role("surface_raised"))
  set(`--color-surface-tertiary --color-surface-elevated-secondary
    --app-color-background-shell --app-color-background-editor-opaque
    --app-color-background-elevated-secondary --app-color-background-elevated-secondary-opaque
    --app-color-background-control --color-background-control-opaque
    --color-background-composer-action-bar --color-background-callout-surface
    --color-background-user-message --color-background-user-message-compact
    --color-background-other-user-message --user-message-background-color
    --color-background-message-reaction --color-background-segmented-form-track
    --color-background-segmented-form-selected --color-background-segmented-selected
    --segmented-control-option-highlight-background-color
    --color-token-main-surface-tertiary --main-surface-tertiary`, role("surface_shade"))
  set(`--color-background-tooltip --tooltip-background-color
    --tooltip-compact-background-color --popover-background-color
    --app-color-background-popover --color-token-popover-surface
    --app-shell-sidebar-popover-background --color-background-tooltip-classic`, role("surface_float"))
  set(`--color-background-mode-toggle-track --segmented-control-background`, role("surface_dim"))
  set(`--color-background-mode-toggle-selected --segmented-control-thumb-background`, role("surface_raised"))
  set(`--color-token-diff-surface --color-codex-diff-surface
    --codeblock-background-color --color-token-text-code-block-background
    --color-codex-terminal-background`, role("surface_dim"))
  set(`--codex-base-ink --color-codex-terminal-foreground --color-codex-icon
    --color-codex-icon-active --color-codex-editor-cursor --color-codex-editor-inline-code-foreground`, role("fg"))
  set(`--color-codex-editor-inline-code-background`, role("surface_shade"))
  set(`--codeblock-syntax-1 --color-codex-syntax-literal --color-codex-syntax-attribute`, role("clay"))
  set(`--codeblock-syntax-2 --color-codex-syntax-name`, role("primary"))
  set(`--codeblock-syntax-3 --color-codex-syntax-string`, role("green_strong"))
  set(`--codeblock-syntax-4`, role("pink"))
  set(`--codeblock-syntax-5 --color-codex-syntax-keyword --color-codex-syntax-variable`, role("violet_strong"))
  set(`--color-codex-syntax-comment`, role("muted"))
  set(`--color-codex-syntax-error`, role("red"))
  set(`--color-background-text-selection --color-background-attribution-highlight`, role("slate"))
  set(`--color-background-disabled --color-background-segmented-selected-hover
    --color-background-activity-stop-hover`, role("surface_sunk"))

  set(`--color-text --color-text-primary --color-text-emphasis --color-token-text-primary
    --text-primary --user-message-text-color --color-text-user-message
    --app-color-text-primary --app-color-text-foreground-primary
    --color-text-mode-toggle-primary --color-text-toolbar-action
    --color-text-activity-control-active --tooltip-text-color
    --color-text-tooltip --color-text-tooltip-classic --color-text-tooltip-tertiary
    --tooltip-compact-text-color --tooltip-compact-interactive-text-color-hover
    --app-color-text-button-secondary --color-text-button-outline
    --color-text-execution-output --color-text-execution-traceback`, role("fg"))
  set(`--color-text-secondary --color-token-text-secondary --text-secondary
    --app-color-text-secondary --app-color-text-foreground-secondary
    --color-text-mode-toggle-inactive --wb-text-secondary
    --color-text-activity-control --color-text-execution-output-label`, role("fg_dim"))
  set(`--color-text-tertiary --color-text-disabled --color-token-text-tertiary
    --color-token-text-quaternary --text-tertiary --text-quaternary
    --app-color-text-foreground-tertiary --app-color-text-button-tertiary
    --input-placeholder-text-color --wb-text-tertiary`, role("muted"))
  set(`--color-text-inverse --color-text-on-accent --app-color-text-on-accent
    --app-color-text-primary-solid --color-text-composer-primary
    --color-text-unread-badge --app-color-text-unread-badge
    --color-control-thumb-on-accent`, role("surface"))

  set(`--color-border --color-border-default --color-token-border --color-token-border-default
    --color-border-overlay --color-border-subtle --border-light --border-medium
    --app-color-border --app-color-border-application-menu-separator
    --app-shell-sidebar-divider --app-shell-sidebar-popover-border
    --menu-separator-background-color --button-surface-border-color
    --color-border-button-outline --input-outline-border-color`, role("edge_dim"))
  set(`--color-border-mode-toggle-selected --color-border-tooltip --color-border-tooltip-classic`, role("edge_dim"))
  set(`--color-border-strong --color-token-border-heavy --border-heavy
    --app-color-border-heavy --input-outline-border-color-hover
    --radio-group-indicator-border-color`, role("edge"))
  set(`--color-ring --ring --app-color-border-focus --input-outline-border-color-focus
    --input-soft-border-color-focus --radio-group-indicator-border-color-hover`, role("primary"))
  set(`--link-primary-text-color --link-primary-text-color-hover
    --color-text-accent --app-color-text-accent --app-color-icon-accent
    --color-text-composer-reference --color-text-header-upgrade
    --color-text-mode-toggle-accent --color-text-connected --color-text-tip
    --app-color-text-tip-badge --codex-base-accent --app-color-accent-blue`, role("primary"))
  set(`--color-background-composer-primary --app-color-background-button-primary
    --app-color-background-button-primary-hover --app-color-background-button-primary-active
    --app-color-background-button-primary-inactive
    --radio-group-indicator-background-color`, role("primary"))
  set(`--radio-group-indicator-hole-background-color`, role("surface"))
  set(`--app-color-text-button-primary`, role("surface"))
  set(`--tooltip-compact-interactive-background-color-hover`, role("surface_sunk"))
  set(`--app-color-background-accent --app-color-background-accent-hover
    --app-color-background-accent-active --app-color-background-tip-badge
    --color-background-header-upgrade-hover`, role("slate"))
  set(`--app-color-background-button-secondary`, role("surface_shade"))
  set(`--app-color-background-button-secondary-hover --app-color-background-button-secondary-active
    --app-color-background-button-tertiary-hover --app-color-background-button-tertiary-active
    --menu-item-background-color`, role("surface_sunk"))

  const families = {
    primary: "primary", secondary: "fg_dim", info: "primary", success: "green_strong",
    warning: "clay", caution: "yellow", danger: "red", discovery: "violet_strong",
  }
  for (const [family, ink] of Object.entries(families)) {
    const semantic = !["primary", "secondary"].includes(family)
    for (const state of ["", "-hover", "-active"]) {
      for (const kind of ["", "-outline", "-ghost", "-soft", "-soft-alt", "-surface"]) {
        tokens[`--color-text-${family}${kind}${state}`] = role(
          semantic ? ink : family === "secondary" && !state ? "fg_dim" : "fg")
        tokens[`--color-border-${family}${kind}${state}`] = semantic
          ? `color-mix(in srgb, ${role(ink)} 45%, ${role("surface")})`
          : role(state ? "edge" : "edge_dim")
      }
      tokens[`--color-text-${family}-solid${state}`] = role(family === "secondary" ? "fg" : "surface")
      tokens[`--color-background-${family}-solid${state}`] = role(family === "secondary" ? "surface_shade" : ink)
      for (const kind of ["soft", "soft-alt", "soft-alpha", "surface", "outline"]) {
        tokens[`--color-background-${family}-${kind}${state}`] = semantic
          ? `color-mix(in srgb, ${role(ink)} ${state ? 18 : 10}%, ${role("surface")})`
          : role(state ? "surface_sunk" : "surface_shade")
      }
      tokens[`--color-background-${family}-ghost${state}`] = state
        ? semantic ? `color-mix(in srgb, ${role(ink)} 16%, ${role("surface")})` : role("surface_shade")
        : "transparent"
    }
  }
  for (const [name, ink] of Object.entries({
    blue: "primary", cyan: "teal", green: "green_strong", lime: "green", yellow: "yellow",
    orange: "terracotta", red: "red", pink: "pink", magenta: "pink", purple: "violet_strong",
    slate: "primary_dim", black: "fg",
  })) {
    tokens[`--color-chat-accent-${name}`] = role(ink)
    tokens[`--color-text-chat-accent-${name}`] = role(ink)
    tokens[`--color-text-on-chat-accent-${name}`] = role("surface")
  }
  set(`--color-text-on-chat-accent`, role("surface"))
  for (const [name, ink] of Object.entries({
    error: "red", warning: "clay", success: "green_strong", tip: "primary",
  })) tokens[`--app-color-text-${name}`] = role(ink)
  return tokens
}
