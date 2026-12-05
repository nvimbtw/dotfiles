#!/usr/bin/env python3
"""Render the production Marble island offscreen. Usage: render.py OUTPUT_DIRECTORY"""
import argparse
import base64
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def catalog():
    entries = []
    def add(name, kind, level, **data):
        entries.append(dict(name=name, kind=kind, level=level, data=data))
    add("Idle blossom", "idle", 0)
    add("Slovenian layout", "layout", 1, **{"Keyboard.english":False})
    for name in ["Running", "Paused", "Last ten seconds"]:
        add("Timer · "+name, "timer", 1, **{"Timers.active":True, "Timers.paused":name=="Paused",
            "Timers.closing":name=="Last ten seconds","Timers.remaining":8000 if name=="Last ten seconds" else 754000})
    add("Music playing", "media", 1, **{"Media.playing":True})
    for n in (82,12):
        add(f"Earbuds · {n}%", "buds", 1, **{"Buds.connected":True,"Buds.batteryText":f"{n}%","Buds.low":n<20})
    for op in re.findall(r'([\w-]+)"?\s*:\s*"\\u[0-9a-f]{4}"', (ROOT/'island/Island.qml').read_text().split('property string gitGlyph:')[1].split('})')[0]):
        pr = op.startswith("pr-")
        for failed in ([False] if pr else [False,True]):
            label = "nvimbtw/LLM #42" if pr else "LLM · "+{"push":"main → origin","pull":"origin → main","merge":"review → main","force-push":"feature → origin"}.get(op,"feature")
            operation_name = {"pr-open":"Open PR","pr-draft":"Draft PR","pr-merged":"Merge PR","pr-closed":"Close PR"}.get(op,op.replace("-"," ").title())
            add(operation_name+(" · failed" if failed else ""), "git", 3 if failed else 2,
                **{"Activity.git":{"operation":op,"label":("Failed · " if failed else "")+label,"failed":failed}})
    for state in ["Build failed","Exited · 1","OOM killed","Unhealthy","Restart loop","Recovered"]:
        add("Docker · "+state, "docker", 2 if state=="Recovered" else 3,
            **{"Activity.dockerAlert":{"label":"slate/backend · "+state,"failed":state!="Recovered"}})
    for state in ["done","input","failed"]:
        add("Agent · "+state, "agent", 2 if state=="done" else 3, **{"Notifs.agent":{"state":state,"title":"Review tokenizer fallback"}})
    for phase in ["arrived","choice","applying","confirm","result"]:
        add("HDMI · "+phase, "hdmi", 0 if phase in ("choice","applying","confirm") else 2,
            **{"Activity.phase":phase,"Activity.label":"Display layout kept" if phase=="result" else "HDMI-A-1 connected"})
    for name in ["Volume","Muted","Brightness"]:
        add(name,"osd",2,osd="brightness" if name=="Brightness" else "volume",**{"Audio.muted":name=="Muted"})
    for src,label in dict(size="Resize",rofi="Menu",launcher="Apps",tmux="Prefix",mic="Microphone",rec="Recording",job="Building",dnd="Quiet",net="Connecting · Studio").items():
        add("Mode · "+label,"mode",2,**{"Modes.current":{"source":src,"label":label}})
    for label in ["Listening","Transcribing","Polishing","Pasting","Pasted","Ready","No speech","Failed"]:
        add("Dictation · "+label,"dictation",2,**{"Modes.current":{"source":"dictation","label":label}})
    for mask in range(1,8):
        flags = {key:bool(mask&(1<<i)) for i,key in enumerate(["cam","mic","screen"])}
        add("Privacy · "+" + ".join(k for k in flags if flags[k]),"privacy",2,
            **{"privacyNews":True,"Privacy.any":True,**{"Privacy."+k:v for k,v in flags.items()}})
    add("Earbuds connected","budsNews",2,budsNews=True,**{"Buds.connected":True})
    for name, summary, actions in [("Notification","Workspace ready",[]),("Build error","Compiler · Build failed",["Jump to error"]),("Dictation handoff","Dictation ready",["Copy","Return & paste"])]:
        add(name,"toast",2,**{"Notifs.toast":{"appName":"Marble","summary":summary,"body":"Review checkout" if not actions else "", "actions":[{"text":a,"identifier":a} for a in actions]}})
    add("Screenshot saved","shot",2,**{"Notifs.shot":{"path":str(ROOT/"assets/flora/sprig/12.svg")}})
    add("Timer finished","timerDone",3,**{"Timers.done":True})
    add("Timer controls","timerCard",0,timerOpen=True,**{"Timers.active":True})
    add("Player controls","player",0,playerOpen=True,**{"Media.playing":True})
    for mode in ["apps","windows","run","wifi","timer","pick"]:
        add("Finder · "+mode,"launcher",0,launcherOpen=True,finderMode=mode)
    return entries


DEFAULTS = {
    "Activity":dict(phase="",label="",secondsLeft=9,git=None,dockerAlert=None,dockerGlyph=""),
    "Audio":dict(volume=.64,percent=64,muted=False,icon="󰕾"),
    "Brightness":dict(value=.72,percent=72), "Modes":dict(current=None),
    "Buds":dict(connected=False,name="Studio Buds",icon="󱡏",hasBattery=True,batteryText="82%",low=False),
    "Keyboard":dict(english=True,short="SL"),"Privacy":dict(any=False,cam=False,mic=False,screen=False,camApps=["OBS"],micApps=["Voxtype"]),
    "Media":dict(active=True,playing=False,pinned=None,title="Night Walk",artist="Studio Session",art="",length=210,position=72,progress=.34,
                 player=dict(identity="Music",canGoPrevious=True,canGoNext=True,canTogglePlaying=True)),
    "Notifs":dict(agent=None,toast=None,shot=None,hold=False),
    "Timers":dict(active=False,done=False,paused=False,closing=False,label="focus",remaining=754000,duration=1500000,progress=.50),
    "Picker":dict(request=dict(prompt="Review checkout",items=[{"label":"LLM · tokenizer-fix","sub":"worktree","icon":""}])),
    "Net":dict(networks=[dict(name="Studio",connected=True,signalStrength=.8)]),
}
METHODS = {"Audio":"signal changed()", "Brightness":"signal changed()", "Buds":"signal arrived()",
           "Privacy":"signal started(string what)", "Notifs":"function clearShot() {}\nfunction clearAgent() {}",
           "Picker":"signal opened()\nfunction finish(a,b) {}", "Net":"function scan(on) {}\nfunction secured(n){return true}\nfunction percent(n){return 80}\nfunction glyphFor(n){return '󰤨'}",
           "Timers":"function fmt(ms){return Math.floor(ms/60000)+':'+String(Math.floor(ms/1000)%60).padStart(2,'0')}\nfunction parse(s){if (!parseInt(s)) return null; return {ms:parseInt(s)*(s.endsWith('h')?3600000:60000)}}",
           "Media":"function fmt(s){return Math.floor(s/60)+':'+String(s%60).padStart(2,'0')}"}


def scenarios(entries):
    # A side badge can have several equivalent variants. Render each distinct
    # pair once, retaining the lookup for every concrete ordered combination.
    shots, lookup, cache = [], {}, {}
    for i, a in enumerate(entries):
        for j, b in [(-1,None), *enumerate(entries)]:
            if b and (not a["level"] or a["level"] != b["level"] or a["kind"]==b["kind"]
                      or {a["kind"],b["kind"]}=={"mode","dictation"}):
                continue
            fingerprint = None if not b else (b["kind"], b["data"].get("Activity.git",{}).get("operation"),
                          j if b["kind"] in ("privacy","buds") else None)
            key = i,fingerprint
            if key not in cache:
                cache[key]=len(shots)
                shots.append(dict(main=a["kind"],side=b["kind"] if b else "",data={**(b["data"] if b else {}),**a["data"]}))
            lookup[f"{i},{j}"]=cache[key]
    hidden = {}
    controls = {"launcher", "player", "timerCard"}
    def is_control(a):
        return a["kind"] in controls or (a["kind"] == "hdmi" and a["level"] == 0)
    for i, a in enumerate(entries):
        for j, b in enumerate(entries):
            if a["kind"] == "idle" or b["kind"] == "idle" or a["kind"] == b["kind"] or is_control(b):
                continue
            if not is_control(a) and a["level"] <= b["level"]:
                continue
            if {a["kind"], b["kind"]} in ({"mode","dictation"}, {"timer","timerDone"}, {"timerCard","timerDone"}):
                continue
            # Hidden activities usually produce the same pixels as the solo.
            # Privacy dots and earbud-aware media/player artwork are exceptions.
            variant = j if b["kind"] == "privacy" or (
                a["kind"] in ("media","player") and b["kind"] in ("buds","budsNews")) else None
            key = i, "priority", variant
            if key not in cache:
                cache[key] = len(shots)
                shots.append(dict(main=a["kind"],side="",data={**b["data"],**a["data"]}))
            hidden[f"{i},{j}"] = cache[key]
    return shots,lookup,hidden


def stage(temp, out, shots):
    for folder in ("components","island"):
        shutil.copytree(ROOT/folder,temp/folder)
    (temp/"assets").symlink_to(ROOT/"assets",target_is_directory=True)
    shutil.copy(ROOT/"Theme.qml",temp)
    services=temp/"services"
    services.mkdir()
    (services/"Sample.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property var data: ({})}')
    for name,fields in DEFAULTS.items():
        props = [f'property var {k}: Sample.data[{json.dumps(name+"."+k)}] ?? {json.dumps(v)}' for k,v in fields.items()]
        (services/(name+".qml")).write_text('pragma Singleton\nimport QtQuick\nQtObject {\n'+'\n'.join(props)+'\n'+METHODS.get(name,"")+'\n}')
    for file in temp.rglob("*.qml"):
        s=file.read_text()
        # Freeze transitions at their settled geometry, without changing layout.
        s=re.sub(r'(Behavior on \w+\s*\{)',r'\1 enabled: false;',s)
        # Quickshell's shader-backed clip drops its entire subtree on Qt's
        # software scene graph. Preserve content and geometry with a Qt clip.
        s = s.replace("ClippingRectangle {", "Rectangle { clip: true;")
        if file.name=="Flora.qml":
            s=re.sub(r'function play\(\) \{.*?\n    }','function play() { rest(); }',s,flags=re.S)
        if file.name=="LevelBars.qml":
            s=s[:s.index('    PwNodePeakMonitor')]+s[s.index('    Repeater'):]
            s=s.replace('Array(count).fill(0)','[.2,.6,.35,.9,.65,.25,.5]')
        if file.name=="Finder.qml":
            s=s.replace('DesktopEntries.applications.values.filter(a => !a.noDisplay)','[{id:"ghostty",name:"Ghostty",genericName:"Terminal",keywords:[]}]')
            s=s.replace('Hyprland.toplevels.values.map','[{title:"Review checkout",workspace:{id:1},lastIpcObject:{class:"Ghostty"}}].map')
            s=s.replace('Networking.wifiEnabled ?', 'true ?').replace('if (mode === "run" && !binScan.running) binScan.running = true','if (mode === "run") bins = ["git","git-lfs"]')
            s=s.replace('return JSON.parse(usageFile.text() || "{}");','return {ghostty: 1};')
        if file.name=="Island.qml":
            s=s.replace('target: Hyprland','target: null\n            ignoreUnknownSignals: true')
        file.write_text(s)
    (temp/"shots.json").write_text(json.dumps(shots))
    shell = (Path(__file__).with_name("Capture.qml")).read_text()
    (temp/"shell.qml").write_text(shell.replace("OUTPUT",json.dumps(str(out))))


def page(out, entries, lookup, hidden, count):
    names=[e["name"] for e in entries]
    ids=[e["kind"] for e in entries]
    payload=dict(names=names,kinds=ids,lookup=lookup,hidden=hidden,images=[])
    for i in range(count):
        raw=(out/f"{i}.png").read_bytes()
        width,height = int.from_bytes(raw[16:20],"big"),int.from_bytes(raw[20:24],"big")
        payload["images"].append([width/2,height/2,base64.b64encode(raw).decode()])
    import gzip
    packed=base64.b64encode(gzip.compress(json.dumps(payload).encode())).decode()
    template=Path(__file__).with_name("gallery.html").read_text()
    (out.parent/"index.html").write_text(template.replace("GALLERY_DATA",packed))


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    output=args.output.resolve()
    images=output/"images"
    images.mkdir(parents=True,exist_ok=True)
    entries=catalog()
    shots,lookup,hidden=scenarios(entries)
    with tempfile.TemporaryDirectory(prefix="marble-island-gallery-") as work:
        temp=Path(work)
        stage(temp,images,shots)
        env=dict(os.environ,QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",
                 QSG_RENDER_LOOP="basic",XDG_STATE_HOME=str(temp/"state"),DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent")
        for key in ("WAYLAND_DISPLAY","DISPLAY","HYPRLAND_INSTANCE_SIGNATURE"):
            env.pop(key,None)
        proc=subprocess.run(["qs","-p",temp],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=420)
        if proc.returncode or f"gallery complete {len(shots)}" not in proc.stdout or not (images/f"{len(shots)-1}.png").exists():
            raise SystemExit(proc.stdout[-6000:])
    page(images,entries,lookup,hidden,len(shots))
    print(f"{len(entries)} singles, {len(lookup)-len(entries)} ordered split pairs, {len(hidden)} priority pairs, {len(shots)} distinct captures: {output/'index.html'}")


if __name__=="__main__":
    main()
