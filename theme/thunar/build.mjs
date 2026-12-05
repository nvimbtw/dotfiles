import { readFileSync, readdirSync } from "node:fs"

// Generated alongside the rest of Marble; no hand-maintained color values.
export function buildThunar({ mode, roles, out, note }) {
  const title = mode === "dark" ? "Dark" : "Light"
  const template = readFileSync(new URL("../templates/thunar-gtk.css", import.meta.url), "utf8")
  const definitions = Object.entries(roles).map(([name, color]) => `@define-color ${name} ${color};`).join("\n")
  const css = `/* ${note} */\n` + template
    .replace("{{gtk_base}}", mode === "dark" ? "gtk-contained-dark.css" : "gtk-contained.css")
    .replace("/* @marble:palette */", definitions)
  const share = "thunar/share"
  const theme = `${share}/themes/MarbleThunar${title}/gtk-3.0`
  out(`${theme}/gtk.css`, css)
  out(`${theme}/gtk-dark.css`, css)

  // Colloid supplies the complete icon system. The vendored place icons keep
  // their upstream geometry and shading, with Marble clay/text substituted.
  const icons = `${share}/icons/MarbleThunar${title}`
  const sizes = ["16", "22", "24", "scalable"]
  const sections = sizes.map((size) => size === "scalable"
    ? `[places/${size}]\nSize=64\nMinSize=25\nMaxSize=512\nType=Scalable\nContext=Places\n`
    : `[places/${size}]\nSize=${size}\nType=Fixed\nContext=Places\n`)
  out(`${icons}/index.theme`, `[Icon Theme]\nName=Marble Thunar ${title}\nComment=Colloid icons in Marble clay\nInherits=Colloid-${title},Papirus-${title},Adwaita,hicolor\nDirectories=${sizes.map((s) => `places/${s}`).join(",")}\n\n${sections.join("\n")}`)
  out(`${icons}/COPYING`, readFileSync(new URL("../vendor/colloid/LICENSE", import.meta.url), "utf8"))
  out(`${icons}/README`, "Colloid by vinceliuice and contributors, GPL-3.0. Marble color adaptation.\nhttps://github.com/vinceliuice/Colloid-icon-theme\nSee theme/vendor/colloid/README.md for the source revision.\n")
  for (const size of sizes) {
    const source = new URL(`../vendor/colloid/places/${size}/`, import.meta.url)
    for (const filename of readdirSync(source).sort()) {
      const text = size === "scalable" ? roles.surface : roles.fg_dim
      const svg = readFileSync(new URL(filename, source), "utf8")
        .replace(/#60c0f0/gi, roles.clay)
        .replace(/#333333|#363636/gi, text)
      out(`${icons}/places/${size}/${filename}`, `<!-- Colloid GPL-3.0; Marble color adaptation. See COPYING. -->\n${svg}`)
    }
  }
}
