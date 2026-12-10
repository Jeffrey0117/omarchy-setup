#!/usr/bin/env python3
"""What this machine is, as JSON for the Coolant card: each part with a score
out of five and a line saying what that means in practice, since a model
number alone says little. The scores are rules of thumb, not benchmarks."""
import glob
import json
import os
import re
import subprocess


def first(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as handle:
            return handle.readline().strip()
    except OSError:
        return ""


def run(*command):
    try:
        return subprocess.run(command, capture_output=True, text=True, timeout=4).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def cpu():
    name = ""
    for line in run("lscpu").splitlines():
        if line.startswith("Model name:"):
            name = re.sub(r"\s*@.*", "", re.sub(r"\(R\)|\(TM\)|CPU ", "", line.split(":", 1)[1])).strip()
    threads = os.cpu_count() or 1
    top = int(first("/sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq") or 0) / 1e6
    score = 1 if threads <= 2 else 2 if threads <= 4 else 3 if threads <= 8 else 4 if threads <= 16 else 5
    notes = {1: "只夠單一工作，多開就卡", 2: "文書、上網、終端機順；同時多個重工作會慢又燙",
             3: "日常開發夠用，編譯大專案要等", 4: "多工和編譯都快", 5: "工作站等級"}
    return {"label": "處理器", "value": "%s，%d 執行緒%s" % (name, threads, "，最高 %.1f GHz" % top if top else ""),
            "score": score, "note": notes[score]}


def memory():
    total = 0
    for line in open("/proc/meminfo", encoding="utf-8"):
        if line.startswith("MemTotal:"):
            total = int(line.split()[1]) / 1048576
    score = 1 if total < 6 else 2 if total < 10 else 3 if total < 20 else 4 if total < 40 else 5
    notes = {1: "開瀏覽器就吃緊", 2: "瀏覽器加一兩個工具，再多就換頁", 3: "瀏覽器加幾個 Claude 對話剛好，別再疊太多",
             4: "幾乎不用在意", 5: "跑本機模型或虛擬機也行"}
    return {"label": "記憶體", "value": "%.0f GB" % round(total), "score": score, "note": notes[score]}


def disk():
    stat = os.statvfs("/")
    total, free = stat.f_blocks * stat.f_frsize / 1e9, stat.f_bavail * stat.f_frsize / 1e9
    source = run("findmnt", "-no", "SOURCE", "/").strip().split("[")[0]
    parent = run("lsblk", "-no", "PKNAME", source).strip().splitlines()
    device = parent[0] if parent and parent[0] else os.path.basename(source)
    spinning = first("/sys/block/%s/queue/rotational" % device) == "1"
    nvme = device.startswith("nvme")
    score = 1 if spinning else 4 if nvme else 3
    if free / max(total, 1) < 0.1:
        score = max(1, score - 1)
    kind = "傳統硬碟" if spinning else "NVMe SSD" if nvme else "SATA SSD"
    note = "開機和開程式都慢" if spinning else "開機、開程式都快" if nvme else "夠快，日常感覺不出差別"
    return {"label": "硬碟", "value": "%s %.0f GB，剩 %.0f GB" % (kind, total, free), "score": score,
            "note": note + ("；空間快滿了" if free / max(total, 1) < 0.1 else "")}


def screen():
    try:
        found = json.loads(run("hyprctl", "-j", "monitors"))[0]
        width, height = int(found["width"]), int(found["height"])
    except (ValueError, LookupError, TypeError):
        return None
    score = 1 if height < 900 else 3 if height < 1300 else 4 if height < 2000 else 5
    notes = {1: "解析度低，一個畫面放不了多少東西，所以才要靠工作區和小字", 3: "標準，並排兩個視窗剛好",
             4: "寬敞，並排三個視窗沒問題", 5: "非常細緻"}
    return {"label": "螢幕", "value": "%d×%d" % (width, height), "score": score, "note": notes[score]}


def graphics():
    name = ""
    for line in run("lspci").splitlines():
        if re.search(r"VGA|3D|Display", line):
            name = line.split(": ", 1)[-1]
            break
    if not name:
        return None
    discrete = bool(re.search(r"NVIDIA|GeForce|Radeon RX|Arc A", name))
    old = bool(re.search(r"Haswell|Ivy Bridge|Sandy Bridge|Broadwell|Bay Trail", name))
    score = 4 if discrete else 1 if old else 2
    note = "遊戲和影片剪輯可以" if discrete else "看影片可以，高畫質影片會吃 CPU；遊戲和本機模型別想" if old else "看影片順，輕度遊戲勉強"
    short = re.sub(r" Corporation| Integrated Graphics Controller| \(rev.*", "", name)
    return {"label": "顯示卡", "value": short[:44], "score": score, "note": note}


def battery():
    found = sorted(glob.glob("/sys/class/power_supply/BAT*"))
    if not found:
        return None
    base = found[0]
    full = first(base + "/energy_full") or first(base + "/charge_full")
    design = first(base + "/energy_full_design") or first(base + "/charge_full_design")
    level = first(base + "/capacity")
    if not (full.isdigit() and design.isdigit() and int(design) > 0):
        return {"label": "電池", "value": "%s%%" % level, "score": 0, "note": "讀不到健康度"}
    health = int(full) * 100 // int(design)
    score = 1 if health < 40 else 2 if health < 60 else 3 if health < 75 else 4 if health < 90 else 5
    notes = {1: "幾乎撐不住，等於要一直插電", 2: "老化明顯，離開插座撐不久", 3: "有老化，還能用", 4: "狀況不錯", 5: "跟新的一樣"}
    return {"label": "電池", "value": "健康度 %d%%，現在 %s%%" % (min(health, 100), level), "score": score, "note": notes[score]}


def main():
    parts = [part for part in (cpu(), memory(), disk(), screen(), graphics(), battery()) if part]
    scored = [part["score"] for part in parts if part["score"] > 0]
    average = sum(scored) / len(scored) if scored else 0
    weakest = min((part for part in parts if part["score"] > 0), key=lambda part: part["score"], default=None)
    verdict = "老機器，但輕量的工作流跑得動" if average < 2.5 else "中等，日常開發沒問題" if average < 3.6 else "很夠力"
    model = ("%s %s" % (first("/sys/class/dmi/id/sys_vendor"), first("/sys/class/dmi/id/product_name"))).strip()
    print(json.dumps({"model": model, "verdict": verdict, "average": round(average, 1),
                      "weakest": weakest["label"] if weakest else "", "parts": parts}, ensure_ascii=False))


if __name__ == "__main__":
    main()
