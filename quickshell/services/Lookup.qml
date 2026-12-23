pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "fuzzy.js" as Fuzzy

// The finder's prefixes, each a list too long or too private for the main
// search:
//
//   f thesis        files and folders under home
//   kill chrom      end a running program
//   clip invoice    clipboard history (a few also show in the main search)
//   gh quickshell   search a site; sites.conf lists them
//
// Rows look like the ones in Search.qml.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")

    // Called when the finder opens. Files and programs wait for their prefix.
    function refresh() {
        siteFile.reload();
        mySites.reload();
        sites = parseSites(mySites.text() + "\n" + siteFile.text());
        filesFresh = programsFresh = false;
        if (!clipScan.running)
            clipScan.running = true;
    }

    // Rows for a prefixed query, or null when it has no prefix.
    function route(query, learned) {
        const m = query.replace(/^\s+/, "").match(/^(\S+)\s+(.*)$/);
        if (!m)
            return null;
        const key = m[1].toLowerCase(), text = m[2].trim();
        if (key === "f")
            return findFiles(text, learned);
        if (key === "kill")
            return findPrograms(text);
        if (key === "clip")
            return clipRows(text, 40);
        const site = sites.find(s => s.key === key);
        return site ? siteRows(site, text) : null;
    }
    // Start the scan a prefix needs, once per opening.
    function prepare(query) {
        const key = (query.replace(/^\s+/, "").match(/^(\S+)\s/) ?? [])[1]?.toLowerCase();
        if (key === "f" && !filesFresh && !fileScan.running) {
            filesFresh = true;
            fileScan.running = true;
        } else if (key === "kill" && !programsFresh && !programScan.running) {
            programsFresh = true;
            programScan.running = true;
        }
    }

    // The prefixes as ordinary rows, so they can be found without knowing them.
    function rows() {
        const prefix = (id, label, glyph, fill) => ({ id: "prefix:" + id, label, sub: "", glyph, tone: Theme.primary,
            keys: fill + "…", fill, verb: "Start", home: true, bias: 4 });
        return [
            [prefix("f", "Find files", "󰈞", "f "), "folder document open"],
            [prefix("kill", "Quit a program", "󰅙", "kill "), "kill process end task force"]
        ].concat(sites.map(s => [{ id: "site:" + s.key, label: s.name, sub: "", glyph: "󰖟", tone: Theme.inkDim,
            keys: s.key + " …", verb: "Open site", bias: 1, go: () => browse(s.home),
                key: s.key.length > 1 ? s.key : "" }, "site search"]));
    }

    function browse(url) {
        Quickshell.execDetached(["chromium", url]);
    }

    // ── sites ───────────────────────────────────────────────────────────
    property var sites: []
    FileView {
        id: siteFile
        path: Quickshell.shellDir + "/sites.conf"
        blockLoading: true
        printErrors: false
    }
    // Personal links, kept out of the public repository. They win.
    FileView {
        id: mySites
        path: Quickshell.shellDir + "/sites.local.conf"
        blockLoading: true
        printErrors: false
    }
    function parseSites(text) {
        const taken = { f: true, kill: true, clip: true };
        return text.split("\n").map(l => l.match(/^([a-z0-9]+)\s+(.+?)\s+(https:\/\/\S+)(?:\s+(https:\/\/\S+))?\s*$/i)).filter(Boolean)
            .map(m => ({ key: m[1].toLowerCase(), name: m[2], search: m[3], home: m[4] ?? m[3].match(/^https:\/\/[^\/]+/)[0] }))
            .filter(s => !taken[s.key] && (taken[s.key] = true));
    }
    function siteRows(site, text) {
        const row = (label, verb, url) => ({ id: "", label, sub: "", glyph: "󰖟", tone: Theme.primary, quiet: true, verb, go: () => browse(url) });
        if (!text)
            return [row("Search " + site.name + "…", "Open site", site.home)];
        const out = [row("Search " + site.name + " for “" + text + "”", "Search", site.search.replace("%s", () => encodeURIComponent(text)))];
        if (site.key === "gh" && /^[\w.-]+\/[\w.-]+$/.test(text))
            out.unshift(row(text, "Open repository", "https://github.com/" + text));
        return out;
    }

    // ── clipboard ───────────────────────────────────────────────────────
    property var clips: []
    Process {
        id: clipScan
        command: ["cliphist", "-preview-width", "300", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.clips = text.split("\n").filter(Boolean).map(line => {
                const tab = line.indexOf("\t"), id = line.slice(0, tab), body = line.slice(tab + 1);
                const image = body.match(/^\[\[ binary data (.+?) (\w+) (\d+x\d+) \]\]$/);
                const label = image ? "Image  " + image[3].replace("x", " × ") : body.replace(/\s+/g, " ").trim();
                return { id, label, sub: image ? image[2] + "  ·  " + image[1] : "", image: !!image, folded: Fuzzy.fold(label) };
            }).filter(c => c.label)
        }
    }
    function clipRows(text, most) {
        const q = Fuzzy.fold(text);
        return clips.filter(c => c.folded.includes(q)).slice(0, most).map(c => ({
            id: "", label: c.label, sub: c.sub || "clipboard", glyph: c.image ? "󰋩" : "󰅍", tone: Theme.muted, quiet: true,
            verb: "Copy again", go: () => Quickshell.execDetached(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "sh", c.id])
        }));
    }

    // ── files ───────────────────────────────────────────────────────────
    property var files: []
    property bool filesFresh: false
    Process {
        id: fileScan
        workingDirectory: root.home
        // Leaves out hidden files and whatever .gitignore covers, but does
        // look in ~/.config.
        command: ["sh", "-c", "set -- --type f --type d -E node_modules -E target -E __pycache__ -E venv -E dist -E build -E go/pkg -E '*.o'; "
            + "fd . --strip-cwd-prefix \"$@\"; fd . .config \"$@\""]
        stdout: StdioCollector {
            onStreamFinished: root.files = text.split("\n").filter(Boolean).map(line => {
                const folder = line.endsWith("/"), path = folder ? line.slice(0, -1) : line, cut = path.lastIndexOf("/") + 1;
                const all = Fuzzy.fold(path), name = Fuzzy.fold(path.slice(cut));
                return { path, folder, cut, depth: path.split("/").length, all, name, where: all.slice(0, all.length - name.length) };
            })
        }
    }
    function findFiles(text, learned) {
        const terms = Fuzzy.fold(text).split(/\s+/).filter(Boolean);
        if (!terms.length)
            return [{ id: "", label: "Type part of a file or folder name", sub: "", glyph: "󰈞", tone: Theme.muted, quiet: true, verb: "", go: () => {} }];
        // Plain containment first, over the whole path: fast enough for every
        // keystroke. Loose letters only when that finds nothing.
        let near = files.filter(f => {
            for (const t of terms)
                if (!f.all.includes(t))
                    return false;
            return true;
        });
        if (!near.length)
            near = files;
        const best = [];
        for (const f of near) {
            const s = Fuzzy.match([[f.name, 1], [f.where, 0.5]], terms);
            if (s > 0)
                best.push({ f, s: s + (f.folder ? 6 : 0) - f.depth + (learned["file:" + f.path] ?? 0) });
        }
        best.sort((a, b) => b.s - a.s || (a.f.path < b.f.path ? -1 : 1));
        return best.slice(0, 40).map(({ f }) => {
            const full = home + "/" + f.path, parent = f.path.slice(0, Math.max(0, f.cut - 1));
            return {
                id: "file:" + f.path, label: f.path.slice(f.cut), sub: "~/" + parent, glyph: f.folder ? "󰉋" : "󰈔",
                tone: f.folder ? Theme.primary : Theme.inkDim, verb: f.folder ? "Open folder" : "Open",
                go: () => f.folder ? showFolder(full) : Quickshell.execDetached([Quickshell.shellDir + "/bin/open-file", full]),
                altVerb: f.folder ? "Terminal here" : "Show in folder",
                alt: () => f.folder ? Quickshell.execDetached(["ghostty", "--working-directory=" + full]) : showFolder(home + "/" + parent)
            };
        });
    }
    // the small floating file manager from Alt+E
    function showFolder(path) {
        Quickshell.execDetached(["hyprctl", "eval", 'require("land.stacks").browse("' + encodeURIComponent(path) + '")']);
    }

    // ── programs to end ─────────────────────────────────────────────────
    property var programs: []
    property bool programsFresh: false
    Process {
        id: programScan
        command: [Quickshell.shellDir + "/bin/marble-proc", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.programs = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    function findPrograms(text) {
        const terms = Fuzzy.fold(text).split(/\s+/).filter(Boolean);
        const size = b => b >= 1073741824 ? (b / 1073741824).toFixed(1) + " GB" : Math.max(1, Math.round(b / 1048576)) + " MB";
        const scored = programs.map(p => ({ p, s: terms.length ? Fuzzy.match([[Fuzzy.fold(p.name), 1], [Fuzzy.fold(p.folder), 0.5]], terms) : 1 }));
        return scored.filter(x => x.s > 0).sort((a, b) => b.s - a.s || b.p.memory - a.p.memory).map(({ p }) => ({
            id: "", label: p.name, glyph: "󰅙", tone: Theme.terracotta, danger: true,
            sub: (p.folder && p.folder !== "~" && p.folder !== "/" ? p.folder.split("/").pop() + "  ·  " : "") + size(p.memory),
            confirm: "Quit " + p.name, verb: "Quit", go: () => end(p, false), altVerb: "Force quit", alt: () => end(p, true)
        }));
    }
    function end(program, force) {
        ender.createObject(root, {
            what: program.name,
            command: [Quickshell.shellDir + "/bin/marble-proc", "end"].concat(force ? ["--force"].concat(program.all) : program.tops)
        }).running = true;
    }
    Component {
        id: ender
        Process {
            property string what
            onExited: code => {
                Search.say("quit", code === 0 ? "Quit " + what : what + " is still running", 3000);
                destroy();
            }
        }
    }
}
