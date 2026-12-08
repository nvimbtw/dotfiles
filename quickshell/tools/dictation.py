#!/usr/bin/python3
"""Supervise Voxtype and adapt successful clipboard output to Hyprland/Eww."""
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import tempfile
import time

HOME = Path.home()
RUNTIME = Path(os.environ['XDG_RUNTIME_DIR']) / 'voxtype'
MARK = HOME / '.config/quickshell/bin/mark'
SOURCE = 'dictation:voxtype'
TERMINALS = {
    'com.mitchellh.ghostty', 'ghostty', 'kitty', 'alacritty', 'foot',
    'footclient', 'org.wezfurlong.wezterm', 'org.gnome.terminal',
    'org.gnome.console', 'org.kde.konsole', 'konsole', 'xfce4-terminal',
    'xterm', 'urxvt', 'st', 'tilix', 'terminator', 'contour',
}


def run(*args):
    return subprocess.check_output(args, text=True, timeout=5).strip()


def mark(label=''):
    if MARK.is_file():
        subprocess.run([str(MARK), 'set', SOURCE, label] if label else
                       [str(MARK), 'clear', SOURCE], check=True, timeout=2,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def paste(window):
    # Voxtype has already confirmed a successful clipboard write. Never send
    # the clipboard through a shell, log it, or press Enter after the paste.
    address = window.get('address', '')
    if not re.fullmatch(r'0x[0-9a-fA-F]+', address):
        raise RuntimeError('Focus a text field before dictating')
    modifiers = 'CTRL SHIFT' if window.get('class', '').lower() in TERMINALS else 'CTRL'
    command = ('hl.dsp.send_shortcut({mods="' + modifiers + '", key="V", '
               'window="address:' + address + '"})')
    if run('hyprctl', 'dispatch', command) != 'ok':
        raise RuntimeError('Hyprland paste failed; transcript remains on clipboard')


def insert_in_finder(token):
    transcript = subprocess.check_output(['wl-paste', '--no-newline'], timeout=3)
    with tempfile.NamedTemporaryFile(dir=RUNTIME, prefix='finder-') as result:
        result.write(transcript)
        result.flush()
        return run('qs', 'ipc', 'call', 'launcher', 'transcript', token, result.name) == 'true'


def same_window(origin, window):
    return bool(origin.get('address') and origin.get('pid') and
                all(origin.get(key) == window.get(key) for key in ('address', 'pid', 'class')))


def held(origin, transcript):
    actions = ['-A', 'copy=Copy']
    if origin.get('address'):
        actions += ['-A', 'paste=Return & paste']
    action = run_action(actions, origin.get('class') or 'Original window unavailable')
    if action not in ('copy', 'paste'):
        return
    subprocess.run(['wl-copy', '--type', 'text/plain;charset=utf-8'], input=transcript,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True, timeout=3)
    if action == 'paste':
        clients = json.loads(run('hyprctl', '-j', 'clients'))
        if not any(same_window(origin, w) for w in clients):
            subprocess.run(['notify-send', 'Original window closed', 'Transcript copied'])
            return
        address = origin['address']
        if not re.fullmatch(r'0x[0-9a-fA-F]+', address):
            return
        run('hyprctl', 'dispatch', 'hl.dsp.focus({window="address:' + address + '"})')
        if same_window(origin, json.loads(run('hyprctl', '-j', 'activewindow'))):
            paste(origin)


def run_action(actions, label):
    try:
        return subprocess.check_output(['notify-send', '-a', 'Dictation', *actions, '--',
                                        'Dictation ready', label], text=True, timeout=180).strip()
    except (subprocess.TimeoutExpired, subprocess.CalledProcessError):
        return ''


def read_json(name):
    try:
        return json.loads((RUNTIME / name).read_text())
    except (OSError, ValueError):
        return {}


def supervise():
    stopping = False
    def stop(*_):
        nonlocal stopping
        stopping = True
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    mark()
    # Upstream INFO logs include full transcripts. Keep only errors in journal.
    child = subprocess.Popen([str(HOME / '.local/bin/voxtype'), '--quiet', 'daemon'])
    session = None
    origin = {}
    pending = None
    outcome_seen = read_json('outcome.json').get('at_ms')
    label = ''
    expiry = 0
    try:
        while not stopping and child.poll() is None:
            active = read_json('recording.json')
            if active.get('started_at_ms') and active['started_at_ms'] != session:
                session = active['started_at_ms']
                origin = read_json('origin.json')
                (RUNTIME / 'origin.json').unlink(missing_ok=True)
            try:
                state = (RUNTIME / 'state').read_text().strip()
            except OSError:
                state = ''
            next_label = label
            if state in ('recording', 'streaming'):
                next_label, expiry = 'Listening', 0
            elif state == 'transcribing':
                next_label, expiry = 'Transcribing', 0
            elif state in ('idle', 'stopped', '') and not expiry:
                # State and outcome are separate atomic files. Cancellation
                # can publish its outcome before the last recording-state read.
                next_label = ''
            result = read_json('outcome.json')
            if result.get('at_ms') and result['at_ms'] != outcome_seen:
                outcome_seen = result['at_ms']
                if session and result.get('session_started_at_ms') == session:
                    outcome = result.get('outcome')
                    if outcome == 'ok' and result.get('chars', 0) > 0:
                        mark('Pasting')
                        try:
                            if origin.get('finder'):
                                if insert_in_finder(origin['finder']):
                                    next_label = 'Pasted'
                                else:
                                    subprocess.run(['notify-send', 'Dictation ready', 'Transcript copied'])
                                    next_label = 'Ready'
                            elif same_window(origin, json.loads(run('hyprctl', '-j', 'activewindow'))):
                                paste(origin)
                                next_label = 'Pasted'
                            else:
                                transcript = subprocess.check_output(['wl-paste', '--no-newline'], timeout=3)
                                if pending and pending.poll() is None:
                                    pending.terminate()
                                    pending.wait(timeout=2)
                                pending = subprocess.Popen([sys.executable, __file__, 'held', json.dumps(origin)],
                                                           stdin=subprocess.PIPE)
                                pending.stdin.write(transcript)
                                pending.stdin.close()
                                next_label = 'Ready'
                            expiry = time.monotonic() + 1.4
                        except Exception as error:
                            print(str(error), file=sys.stderr, flush=True)
                            next_label, expiry = 'Failed', time.monotonic() + 3
                    elif outcome in ('empty', 'no_speech', 'too_short'):
                        next_label, expiry = 'No speech', time.monotonic() + 1.8
                    elif outcome == 'cancelled':
                        next_label, expiry = '', 0
                    else:
                        next_label, expiry = 'Failed', time.monotonic() + 3
                    session = None
            if expiry and time.monotonic() >= expiry:
                next_label, expiry = '', 0
            if next_label != label:
                try:
                    mark(next_label)
                except Exception:
                    print('Could not update Eww dictation status', file=sys.stderr)
                label = next_label
            time.sleep(0.05)
    finally:
        if child.poll() is None:
            child.terminate()
            try:
                child.wait(timeout=5)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
        mark()
    return 0 if stopping else child.returncode or 1


if __name__ == '__main__':
    if sys.argv[1:2] == ['held']:
        held(json.loads(sys.argv[2]), sys.stdin.buffer.read())
    else:
        sys.exit(supervise())
