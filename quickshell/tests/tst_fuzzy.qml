import QtQuick
import QtTest
import "../services/fuzzy.js" as Fuzzy

TestCase {
    name: "Fuzzy"

    function score(label, q, extra) {
        return Fuzzy.match([[Fuzzy.fold(label), 1]].concat(extra ?? []), Fuzzy.fold(q).split(" "));
    }

    function test_match() {
        verify(score("Chromium", "chrm") > 0);
        verify(score("Chromium", "chromium") > score("Chromium", "chrom"));
        verify(score("Spotify", "sp") > score("Lisp", "sp"));
        verify(score("Visual Studio", "stu") > score("Gestures", "stu"));
        compare(score("Chromium", "zq"), 0);
        // letters in order must begin a word and stay close together
        compare(score("a very long window title about quarterly things", "atq"), 0);
        verify(score("Živ žav", "ziv") > 0);
    }
    function test_loose() {
        compare(Fuzzy.match([["chromedriver", 0.6]], ["chrd"]), 0);
        verify(Fuzzy.match([["chromedriver", 1]], ["chrd"]) > 0);
        compare(Fuzzy.squash("wi-fi"), "wifi");
        compare(Fuzzy.squash("btop++"), "btop");
    }
    function test_terms() {
        verify(score("Spotify password", "spotify pass") > 0);
        verify(score("Spotify password", "pass spot") > 0);
        compare(score("Spotify", "spotify pass"), 0);
        verify(score("Ghostty", "terminal", [["terminal emulator", 0.6]]) > 0);
        verify(score("Terminal", "terminal") > score("Ghostty", "terminal", [["terminal emulator", 0.6]]));
    }
    function test_boosts() {
        const typed = { sp: { spotify: 3 }, spe: { spectacle: 1 }, web: { chromium: 5 } };
        const b = Fuzzy.boosts(typed, "sp");
        verify(b.spotify > b.spectacle);
        compare(b.chromium, undefined);
        compare(b.spotify, 30);
        verify(Fuzzy.boosts(typed, "spo").spotify > 0);
        compare(Object.keys(Fuzzy.boosts(typed, "")).length, 0);
    }
    function test_calc_data() {
        return [
            { tag: "256/4", out: "64" }, { tag: "2+3*4", out: "14" }, { tag: "(2+3)*4", out: "20" },
            { tag: "0.1+0.2", out: "0.3" }, { tag: "-3^2", out: "-9" }, { tag: "2^3^2", out: "512" },
            { tag: "2^-1", out: "0.5" }, { tag: "17 % 5", out: "2" }, { tag: "15% of 80", out: "12" },
            { tag: "200 + 10%", out: "220" }, { tag: "200 - 10%", out: "180" }, { tag: "50% * 8", out: "4" },
            { tag: "sqrt(16)", out: "4" }, { tag: "2*pi", out: "6.28318530718" }, { tag: "3 × 4", out: "12" },
            { tag: "42", out: null }, { tag: "1/0", out: null }, { tag: "2+", out: null }, { tag: "(1+2", out: null },
            { tag: "foo+1", out: null }, { tag: "1:30", out: null }, { tag: "firefox", out: null },
            { tag: "constructor(1)", out: null }, { tag: "1.2.3+1", out: null }, { tag: "", out: null }
        ];
    }
    function test_calc(row) {
        compare(Fuzzy.calc(row.tag), row.out);
    }
    function test_url() {
        compare(Fuzzy.url("github.com"), "https://github.com");
        compare(Fuzzy.url("https://a.b/c?d"), "https://a.b/c?d");
        compare(Fuzzy.url("localhost:3000"), "http://localhost:3000");
        compare(Fuzzy.url("what is rust"), "");
        compare(Fuzzy.url("1.5"), "");
        compare(Fuzzy.url("file:///etc"), "");
    }
}
