import QtQuick
import QtTest
import "../tablet"

Item {
    width: 180
    height: 200
    WorkspacePad {
        id: pad
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        stripWidth: 52
        menuOpen: false
        onToggleMenu: menuOpen = !menuOpen
    }

    SignalSpy { id: steps; target: pad; signalName: "step" }
    SignalSpy { id: moves; target: pad; signalName: "move" }
    SignalSpy { id: choices; target: pad; signalName: "choose" }
    SignalSpy { id: entries; target: pad; signalName: "enter" }
    SignalSpy { id: backs; target: pad; signalName: "back" }

    TestCase {
        name: "WorkspacePad"
        when: windowShown
        function init() {
            pad.menuOpen = false;
            pad.hasNext = true;
            for (const spy of [steps, moves, choices, entries, backs])
                spy.clear();
        }

        function swipe(dx, dy) {
            const touch = touchEvent(pad);
            const x = pad.width / 2;
            touch.press(0, pad, x, 70).commit();
            for (let i = 1; i <= 5; i++)
                touch.move(0, pad, x + dx * i / 5, 70 + dy * i / 5).commit();
            touch.release(0, pad, x + dx, 70 + dy).commit();
            wait(25);
        }

        function test_swipes() {
            swipe(4, -48);
            swipe(-6, 48);
            compare(steps.signalArguments.map(args => Array.from(args)), [[1], [-1]]);
            swipe(0, -19);
            swipe(-45, -32);
            pad.hasNext = false;
            swipe(0, -48);
            compare(steps.count, 2);
        }

        function test_menu() {
            pad.menuOpen = true;
            swipe(0, 40);
            compare(moves.signalArguments.map(args => Array.from(args)), [[1]]);
            swipe(45, 8);
            swipe(-45, -6);
            compare(entries.count, 1);
            compare(backs.count, 1);
            compare(steps.count, 0);
            compare(choices.count, 0);
        }

        function test_hold_then_tap() {
            const touch = touchEvent(pad);
            touch.press(0, pad, 25, 70).commit();
            tryCompare(pad, "menuOpen", true, 800);
            touch.release(0, pad, pad.width - 27, 70).commit();
            wait(30);
            compare(choices.count, 0);
            compare(entries.count, 0);
            touch.press(0, pad, 60, 70).commit();
            touch.release(0, pad, 60, 70).commit();
            tryCompare(choices, "count", 1);
        }

        function test_menu_hysteresis() {
            pad.menuOpen = true;
            pad.track(0, 29);
            pad.track(0, 27);
            pad.track(0, 30);
            compare(moves.signalArguments.map(args => Array.from(args)), [[1]]);
            pad.track(0, -2);
            compare(moves.signalArguments.map(args => Array.from(args)), [[1], [-1]]);
            pad.resetDrag();
        }
    }
}
