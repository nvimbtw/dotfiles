.pragma library

// Matching and arithmetic for the finder. No state, no Quickshell: everything
// here is covered by tests/tst_fuzzy.qml.

// Lower case, without accents, so "ziv" finds "Živ".
function fold(text) {
    return String(text ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
}

// "Wi-Fi" -> "wifi", "btop++" -> "btop"
function squash(folded) {
    return folded.replace(/[^a-z0-9]/g, "");
}

function wordStart(text, i) {
    return i === 0 || !/[a-z0-9]/.test(text[i - 1]);
}

// One term against one folded text, 0 to 100. The last resort is letters in
// order ("chrm" for chromium): it has to begin a word and stay close
// together, or every long title would match everything.
function term(text, t, loose) {
    if (!text || !t)
        return 0;
    let i = text.indexOf(t);
    if (i < 0)
        return loose ? letters(text, t) : 0;
    if (text.length === t.length)
        return 100;
    if (i === 0)
        return wordStart(text, t.length) || !/[a-z0-9]/.test(text[t.length]) ? 90 : 80;
    for (; i >= 0; i = text.indexOf(t, i + 1))
        if (wordStart(text, i))
            return 70;
    return t.length > 1 ? 45 : 0;
}

function letters(text, t) {
    if (t.length < 2)
        return 0;
    let best = 0;
    for (let s = text.indexOf(t[0]); s >= 0; s = text.indexOf(t[0], s + 1)) {
        if (!wordStart(text, s))
            continue;
        let at = s, k = 1;
        for (; k < t.length; ++k) {
            at = text.indexOf(t[k], at + 1);
            if (at < 0)
                break;
        }
        if (k < t.length)
            break;   // a later start has even less text left
        const gaps = at - s + 1 - t.length;
        if (gaps <= t.length)
            best = Math.max(best, 40 - gaps * 3);
    }
    return best;
}

// Every term has to match some field. `fields` is [[folded text, weight]…]
// with the visible label first. Loose letters only count in names (weight 1),
// not in keywords or the thousands of programs on $PATH.
function match(fields, terms) {
    let total = 0;
    for (const t of terms) {
        let best = 0;
        for (const [text, weight] of fields) {
            const s = term(text, t, weight === 1) * weight;
            if (s > best)
                best = s;
        }
        if (best <= 0)
            return 0;
        total += best;
    }
    const label = fields[0][0];
    const whole = terms.length > 1 && label.startsWith(terms.join(" ")) ? 12 : 0;
    return total / terms.length + whole - Math.min(6, label.length * 0.08);
}

// What earlier picks add for this query. `typed` is query -> { item: weight },
// where weights have already decayed with age. A shorter or longer version of
// something typed before still counts, for less.
function boosts(typed, q) {
    const out = {};
    if (!q)
        return out;
    for (const past in typed) {
        const w = past === q ? 1 : past.startsWith(q) ? 0.7 : q.startsWith(past) ? 0.5 : 0;
        if (!w)
            continue;
        for (const item in typed[past])
            out[item] = (out[item] ?? 0) + typed[past][item] * w;
    }
    for (const item in out)
        out[item] = Math.min(30, 15 * Math.log2(1 + out[item]));
    return out;
}

// Arithmetic, parsed rather than evaluated. Returns a string, or null when
// the text is not a calculation (a plain number is not one).
function calc(text) {
    const src = String(text).toLowerCase().replace(/×/g, "*").replace(/÷/g, "/").replace(/\*\*/g, "^");
    const tokens = src.match(/\d+(?:\.\d+)?(?:e[+-]?\d+)?|\.\d+|[a-z]+|[-+*/%^()]|\S/g) ?? [];
    const fns = {
        sqrt: Math.sqrt, sin: Math.sin, cos: Math.cos, tan: Math.tan, abs: Math.abs,
        ln: Math.log, log: Math.log10, exp: Math.exp, round: Math.round, floor: Math.floor, ceil: Math.ceil
    };
    let at = 0, worked = false;
    function fail() {
        throw null;
    }
    function primary() {
        const t = tokens[at++];
        if (t === undefined)
            fail();
        if (/^[\d.]/.test(t))
            return isNaN(Number(t)) ? fail() : Number(t);
        if (t === "(") {
            const v = sum();
            return tokens[at++] === ")" ? v : fail();
        }
        if (t === "pi")
            return Math.PI;
        if (t === "e")
            return Math.E;
        if (Object.prototype.hasOwnProperty.call(fns, t) && tokens[at] === "(") {
            worked = true;
            return fns[t](primary());
        }
        return fail();
    }
    // "15% of 80" and "200 + 10%" are percentages, "17 % 5" is a remainder
    function percent() {
        let v = primary();
        if (tokens[at] === "%" && !/^[\d.(a-z]/.test(tokens[at + 1] ?? "") || tokens[at] === "%" && tokens[at + 1] === "of") {
            at++;
            v /= 100;
        }
        return v;
    }
    function power() {
        const v = percent();
        if (tokens[at] !== "^")
            return v;
        at++;
        worked = true;
        return Math.pow(v, unary());
    }
    function unary() {
        if (tokens[at] === "-") {
            at++;
            return -unary();
        }
        if (tokens[at] === "+") {
            at++;
            return unary();
        }
        return power();
    }
    function product() {
        let v = unary();
        while (["*", "/", "%", "of"].includes(tokens[at])) {
            const op = tokens[at++], r = unary();
            worked = true;
            v = op === "/" ? v / r : op === "%" ? v % r : v * r;
        }
        return v;
    }
    function sum() {
        let v = product();
        while (tokens[at] === "+" || tokens[at] === "-") {
            const op = tokens[at++], start = at, r = product();
            worked = true;
            // "200 + 10%" means ten percent of 200
            const part = tokens[at - 1] === "%" && at - start === 2 ? v * r : r;
            v = op === "+" ? v + part : v - part;
        }
        return v;
    }
    try {
        const v = sum();
        if (at !== tokens.length || !worked || !isFinite(v))
            return null;
        return String(Number(v.toPrecision(12)));
    } catch (e) {
        return null;
    }
}

// An address to open, or "" when the text reads as something to search for.
function url(text) {
    const t = String(text).trim();
    if (/^https?:\/\/\S+$/i.test(t))
        return t;
    if (/^localhost(:\d+)?(\/\S*)?$/i.test(t))
        return "http://" + t;
    if (/^([a-z0-9-]+\.)+[a-z]{2,}(:\d+)?(\/\S*)?$/i.test(t))
        return "https://" + t;
    return "";
}
