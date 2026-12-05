import { teamsTokens } from "./teams-tokens.mjs"

// Outlook combines Fluent UI with the older Office/Fabric theme vocabulary.
export function outlookTokens() {
  const tokens = { ...teamsTokens() }
  const role = (name) => `var(--m-${name.replaceAll("_", "-")})`
  const set = (names, value) => {
    for (const name of names.split(/\s+/).filter(Boolean)) tokens[name] = value
  }
  const tint = (ink, amount = 12) => `color-mix(in srgb, ${role(ink)} ${amount}%, ${role("surface")})`

  set(`--white --neutralLighterAlt --neutralSecondarySurface --composeNeutralBackground
    --paneLighterBackground --themeBackgroundColor`, role("surface"))
  set(`--neutralLighter --neutralTertiarySurface --themeTitleBarBackgroundColor`, role("surface_dim"))
  set(`--neutralPrimarySurface --composeNeutralLighterBackground --richUserContentBackground
    --cardStyleWhite --searchBoxBackground --headerSearchBoxBackground`, role("surface_raised"))
  set(`--neutralQuaternary --neutralQuaternaryAlt --neutralBackground6
    --customNeutralNonFocusBackground --headerButtonsBackgroundHover
    --headerButtonsBackgroundSearchHover`, role("surface_shade"))
  set(`--neutralBackground2Pressed`, role("surface_sunk"))
  set(`--neutralLight --neutralTertiaryAlt --suiteuxNeutralLight
    --readingPaneCardBorder --storageUsageBarBorder --calendarWorkHoursBorder`, role("edge_dim"))
  set(`--neutralTertiary --customNeutralStrokeOnBackground1
    --customNeutralStrokeTransparent2`, role("edge_strong"))
  set(`--black --neutralDark --neutralPrimary --suiteuxNeutralSecondary
    --headerBrandText --headerTextIcons --headerSearchIcon`, role("fg"))
  set(`--neutralPrimaryAlt --neutralSecondary --neutralSecondaryAlt`, role("fg_dim"))
  set(`--neutralForeground4 --headerSearchBoxIcon --headerSearchPlaceholderText`, role("muted"))
  set(`--themePrimary --themeSecondary --themeDark --themeDarkAlt --themeDarker
    --themeTertiary --blue --communicationBlueWebPrimary --customBlueForeground1
    --customActiveBlueForegroundHover1 --headerSearchFilters --headerSearchFiltersHover
    --headerSearchButtonBackground --headerSearchButtonBackgroundHover
    --pinAvailableTextFill --readingPaneCardFocusBorder --oobePrimary --oobeDarkAlt`, role("primary"))
  set(`--themeLight --themeLighter --themeLighterAlt --themeSecondarySurfaceSelected
    --customBrandBackground3Hover --customBrandBackground4Hover
    --customBrandBackgroundforSelected3 --customBrandBackgroundforSelected4
    --oobeThemeLighter`, tint("primary", 12))
  set(`--customBrandBackground3Pressed --customBrandBackground4Pressed`, tint("primary", 20))
  set(`--headerBackground --headerBackgroundSearch --headerButtonsBackground
    --headerButtonsBackgroundSearch`, "transparent")
  set(`--headerSearchButtonIcon --headerBadgeText`, role("surface"))
  set(`--headerBadgeBackground`, role("primary"))
  set(`--optionalHeaderBadgeHoverBackground --optionalHeaderBadgePressedBackground`, role("surface_shade"))
  set(`--optionalHeaderBadgeSelectedBackground`, role("slate"))
  set(`--optionalHeaderBadgeHoverText --optionalHeaderBadgePressedText
    --optionalHeaderBadgeSelectedText --pinUnavailableTextFill`, role("fg"))

  set(`--red --redDark --deleteBigHoverForeground --customActiveDangerRedForegroundHover1
    --storageCritialStateColor --storageCritialStateHoverColor --presenceDoNotDisturb`, role("red"))
  set(`--deleteBigHoverBackground --bizBarRed`, tint("red", 12))
  set(`--green --green20 --presenceOnline --archiveBigHoverForeground`, role("green_strong"))
  set(`--archiveBigHoverBackground`, tint("green_strong", 12))
  set(`--yellow --presenceAway --storageNearingStateColor --storageNearingStateHoverColor`, role("clay"))
  set(`--flaggedMessage --customYellowBackground --messageWebWarning`, tint("clay", 12))
  set(`--orange`, role("terracotta_strong"))
  set(`--purple --presenceOOF --freeBusyAwayColor`, role("violet_strong"))
  set(`--lilacBackground2`, tint("violet_strong", 16))
  set(`--presenceInvisible`, role("muted"))

  for (const [family, ink] of Object.entries({Blue: "primary", Danger: "red", Success: "green_strong", Warning: "clay", Purple: "violet_strong"})) {
    tokens[`--custom${family}ForegroundDisabled`] = `color-mix(in srgb, ${role(ink)} 50%, ${role("surface")})`
  }
  for (const opacity of [10, 20, 40, 50]) tokens[`--blackTranslucent${opacity}`] = `color-mix(in srgb, ${role("fg")} ${opacity}%, transparent)`
  for (const opacity of [40, 50, 65, 70, 90]) tokens[`--whiteTranslucent${opacity}`] = role("surface_dim")
  set(`--appBackgroundGradientColor`, "transparent")
  set(`--boxShadowPrimary --boxShadowSecondary`, "transparent")
  set(`--attachmentThumbnailOverlay --attachmentThumbnailOverlayHover`, `color-mix(in srgb, ${role("surface_dim")} 70%, transparent)`)
  set(`--oobeWhite`, role("surface"))
  set(`--native-scrollbar-color-scheme`, "var(--m-scheme)")

  // Fallback tokens are also read by Office controls outside Fluent providers.
  for (const [name, value] of Object.entries(tokens)) {
    if (!name.startsWith("--fallback-")) tokens[`--fallback-${name.slice(2)}`] = value
  }
  return tokens
}
