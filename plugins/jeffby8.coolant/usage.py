#!/usr/bin/env python3
"""What is open on this machine now, as JSON for the Coolant card: Claude
sessions (how many, how many working), Chrome tabs, memory, and how that sits
against what the machine can carry. Two limits are kept apart: how many can be
open is a matter of memory, how many can work at once a matter of cores."""
import glob
import json
import os

RUNTIME = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "coolant")
RESERVE_MB = 1000   # left for the desktop itself when saying what more fits
TYPICAL_SESSION_MB = 220


def read(path, binary=False):
    try:
        with open(path, "rb" if binary else "r") as handle:
            return handle.read()
    except OSError:
        return b"" if binary else ""


def pss_mb(pid):
    """Memory the process holds by itself plus its share of what it shares."""
    for line in read("/proc/%d/smaps_rollup" % pid).splitlines():
        if line.startswith("Pss:"):
            return int(line.split()[1]) / 1024
    return 0.0


def processes():
    mine = os.getuid()
    for path in glob.glob("/proc/[0-9]*"):
        try:
            if os.stat(path).st_uid != mine:
                continue
        except OSError:
            continue
        pid = int(os.path.basename(path))
        name = read(path + "/comm").strip()
        if name:
            yield pid, name


def physical_cores():
    cores = set()
    package = core = None
    for line in read("/proc/cpuinfo").splitlines():
        if line.startswith("physical id"):
            package = line.split(":")[1].strip()
        elif line.startswith("core id"):
            core = line.split(":")[1].strip()
            cores.add((package, core))
    return len(cores) or (os.cpu_count() or 1)


def meminfo():
    found = {}
    for line in read("/proc/meminfo").splitlines():
        key, _, rest = line.partition(":")
        if key in ("MemTotal", "MemAvailable"):
            found[key] = int(rest.split()[0]) / 1024
    return found.get("MemTotal", 0), found.get("MemAvailable", 0)


def main():
    try:
        with open(os.path.join(RUNTIME, "busy.json"), encoding="utf-8") as handle:
            busy = {int(pid) for pid in json.load(handle)}
    except (OSError, ValueError):
        busy = set()

    sessions, session_mb, working = 0, 0.0, 0
    tabs, chrome_mb = 0, 0.0
    for pid, name in processes():
        if name == "claude":
            sessions += 1
            session_mb += pss_mb(pid)
            working += pid in busy
        elif name == "chrome":
            chrome_mb += pss_mb(pid)
            line = read("/proc/%d/cmdline" % pid, binary=True)
            # A renderer is a tab, more or less: frames from other sites get
            # one each too, and extensions' are told apart and left out.
            if b"--type=renderer" in line and b"--extension-process" not in line:
                tabs += 1

    total, available = meminfo()
    cores = physical_cores()
    # A session grows as it is talked to, so one counts for no less than a typical one.
    each = max(session_mb / sessions, TYPICAL_SESSION_MB) if sessions else TYPICAL_SESSION_MB
    room = max(0, int((available - RESERVE_MB) // max(each, 1)))
    print(json.dumps({
        "sessions": sessions, "working": working, "sessionMb": round(session_mb), "sessionEach": round(each),
        "tabs": tabs, "chromeMb": round(chrome_mb),
        "usedMb": round(total - available), "totalMb": round(total), "room": room, "cores": cores,
    }))


if __name__ == "__main__":
    main()
