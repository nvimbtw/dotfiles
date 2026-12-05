"""Stream Linux utilization samples while the stats drawer is open."""
import json
import os
import time
from pathlib import Path


def cpu_ticks():
    with open("/proc/stat") as source:
        ticks = list(map(int, source.readline().split()[1:9]))
    return sum(ticks), ticks[3] + ticks[4]


def capacity(used, total):
    return [100 * used / total, f"{used / 2**30:.1f} / {total / 2**30:.1f} GiB"]


def read(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def integer(path):
    try:
        return int(read(path))
    except ValueError:
        return None


def sensors():
    rows = []
    chips = {"coretemp": "CPU", "nvme": "SSD", "iwlwifi_1": "Wi-Fi", "acpitz": "ACPI"}
    for device in sorted(Path("/sys/class/hwmon").glob("hwmon*")):
        chip = read(device / "name")
        for kind, unit, divisor in [("temp", "°C", 1000), ("fan", "RPM", 1)]:
            for path in sorted(device.glob(kind + "[0-9]*_input")):
                value = integer(path)
                if value is None:
                    continue
                label = read(path.with_name(path.name.replace("_input", "_label")))
                label = {"Package id 0": "Package", "Composite": "", "cpu_fan": "CPU fan"}.get(label, label)
                name = chips.get(chip, chip)
                rows.append([f"{name} {label}".strip(), f"{value / divisor:.0f} {unit}"])
    return rows


def counters():
    devices = {}
    for net in Path("/sys/class/net").iterdir():
        if (net / "device").exists() and read(net / "operstate") == "up":
            devices["Network · " + net.name] = [
                integer(net / "statistics" / field) for field in ("rx_bytes", "tx_bytes")]
    for disk in Path("/sys/block").iterdir():
        if (disk / "device").exists():
            fields = read(disk / "stat").split()
            if len(fields) >= 7:
                devices["Drive · " + disk.name] = [512 * int(fields[i]) for i in (2, 6)]
    return devices


def rate(value):
    for unit in ["B/s", "KiB/s", "MiB/s", "GiB/s"]:
        if value < 1024 or unit == "GiB/s":
            return f"{value:.0f} {unit}"
        value /= 1024


def power():
    rows = []
    for battery in sorted(Path("/sys/class/power_supply").glob("BAT*")):
        status = read(battery / "status")
        charge = integer(battery / "capacity")
        if charge is not None:
            rows.append([battery.name, f"{charge}% · {status}"])
        for key, label, unit, divisor in [
            ("power_now", "Battery power", "W", 1e6), ("voltage_now", "Voltage", "V", 1e6),
            ("cycle_count", "Cycles", "", 1)]:
            value = integer(battery / key)
            if value is not None:
                rows.append([label, f"{value / divisor:.1f} {unit}" if unit else str(value)])
        full = integer(battery / "energy_full")
        design = integer(battery / "energy_full_design")
        if full and design:
            rows.append(["Full / design capacity", f"{full / 1e6:.1f} / {design / 1e6:.1f} Wh"])
    return rows


previous, idle_before = cpu_ticks()
before = counters()
last = time.monotonic()
time.sleep(0.2)
while True:
    current, idle = cpu_ticks()
    busy = max(0, min(100, 100 * (1 - (idle - idle_before) / max(1, current - previous))))
    previous, idle_before = current, idle
    mem = {line.split(":")[0]: int(line.split()[1]) * 1024
           for line in Path("/proc/meminfo").read_text().splitlines()}
    disk = os.statvfs("/")
    used = (disk.f_blocks - disk.f_bfree) * disk.f_frsize
    summary = [[busy, "Across all cores"],
               capacity(mem["MemTotal"] - mem["MemAvailable"], mem["MemTotal"]),
               capacity(used, used + disk.f_bavail * disk.f_frsize)]
    after = counters()
    now = time.monotonic()
    io = []
    for name, pair in after.items():
        old = before.get(name)
        if old and None not in pair + old:
            labels = ("↓", "↑") if name.startswith("Network") else ("R", "W")
            rates = [rate(max(0, n - o) / (now - last)) for n, o in zip(pair, old)]
            io.append([name, "  ".join(f"{k} {v}" for k, v in zip(labels, rates))])
    before, last = after, now
    processor = [["Load · 1 / 5 / 15 min", "  ".join(f"{n:.2f}" for n in os.getloadavg())]]
    clocks = [integer(path) for path in Path("/sys/devices/system/cpu/cpufreq").glob("policy*/scaling_cur_freq")]
    clocks = [n for n in clocks if n is not None]
    if clocks:
        processor.append(["CPU clock range", f"{min(clocks)/1e6:.2f} – {max(clocks)/1e6:.2f} GHz"])
    for path in Path("/sys/class/drm").glob("card*/gt_act_freq_mhz"):
        freq = integer(path)
        if freq is not None:
            processor.append(["GPU clock", f"{freq} MHz"])
    storage = [["Memory available", f"{mem['MemAvailable']/2**30:.1f} GiB"],
               ["Swap used", f"{(mem['SwapTotal']-mem['SwapFree'])/2**30:.1f} / {mem['SwapTotal']/2**30:.1f} GiB"]]
    for mount in ["/", "/home", "/boot"]:
        if os.path.ismount(mount):
            fs = os.statvfs(mount)
            storage.append([mount + " free", f"{fs.f_bavail * fs.f_frsize / 2**30:.1f} GiB"])
    sections = [["Cooling", sensors()], ["Processor", processor], ["Transfer rates", io],
                ["Memory & storage", storage], ["Battery", power()]]
    print(json.dumps({"summary": summary, "sections": [s for s in sections if s[1]]}), flush=True)
    time.sleep(1)
