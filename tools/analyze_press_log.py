#!/usr/bin/env python3
"""Summarise what real players' presses did, from the game's press_log.csv.

    python3 tools/analyze_press_log.py                      # the log this machine's game wrote (macOS)
    python3 tools/analyze_press_log.py a.csv b.csv          # logs collected from other players

Only `event == press` rows with `actor == human` are counted. Read only, standard library only.
"""
import argparse
import collections
import csv
import math
import os
import re
import statistics
import sys

TICK_MS = 1000.0 / 120.0      # the sim runs at 120 Hz
STATUSES = ["hit", "miss", "rejected", "replaced", "cancelled", "toss"]
# always listed, so that "never happened" shows as 0 and not as a missing line
MISS_REASONS = ["trajectory_changed", "early_or_out_of_reach", "behind", "reach", "down", "flight_ended"]
NEEDED = ["event", "actor", "status", "reason", "press_tick", "contact_tick", "incoming", "wanted", "kind"]


def default_log():
    """user://press_log.csv of this project on macOS."""
    name = "Just Badminton"
    project = os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir, "project.godot")
    try:
        with open(project, encoding="utf-8") as f:
            found = re.search(r'^config/name="(.*)"', f.read(), re.M)
        if found:
            name = found.group(1)
    except OSError:
        pass
    return os.path.expanduser(os.path.join("~/Library/Application Support/Godot/app_userdata", name, "press_log.csv"))


def read_rows(path):
    """(rows, damaged). Every row the game writes has every column; a line with fewer or more was cut
    off mid-write and is left out."""
    try:
        with open(path, newline="", encoding="utf-8", errors="replace") as f:
            reader = csv.DictReader(f)
            missing = [c for c in NEEDED if c not in (reader.fieldnames or [])]
            if missing:
                sys.exit("%s: không phải press_log (thiếu cột %s)" % (path, ", ".join(missing)))
            rows = list(reader)
    except OSError as error:
        sys.exit("%s: không đọc được (%s)" % (path, error.strerror))
    whole = [r for r in rows if None not in r and None not in r.values()]
    return whole, len(rows) - len(whole)


def share(part, whole):
    return "%.1f%%" % (100.0 * part / whole) if whole else "-"


def table(title, counts, order, whole):
    print(title)
    rest = sorted((k for k in counts if k not in order), key=lambda k: -counts[k])
    for key in list(order) + rest:
        print("  %-24s %5d  %6s" % (key, counts[key], share(counts[key], whole)))


def delays(rows):
    """Milliseconds from the press to the tick the sim resolved it on (rows that have both)."""
    out = []
    for r in rows:
        if r["press_tick"] and r["contact_tick"]:
            out.append((int(r["contact_tick"]) - int(r["press_tick"])) * TICK_MS)
    return sorted(out)


def delay_line(label, values):
    if not values:
        print("  %-14s %5d" % (label, 0))
        return
    p90 = values[int(math.ceil(0.9 * len(values))) - 1]      # nearest rank
    print("  %-14s %5d %7.0f %7.0f %7.0f %7.0f" % (label, len(values), values[0], statistics.median(values), p90, values[-1]))


def report(rows):
    presses = [r for r in rows if r["event"] == "press" and r["actor"] == "human"]
    total = len(presses)
    print("Tổng số lần bấm: %d" % total)
    if not total:
        return
    matches = len({(r.get("session", ""), r.get("match_id", "")) for r in presses})
    print("Số trận: %d" % matches)
    print()
    table("Kết quả (% số lần bấm)", collections.Counter(r["status"] for r in presses), STATUSES, total)
    for status in ["rejected", "cancelled"]:
        why = collections.Counter(r["reason"] for r in presses if r["status"] == status)
        if why:
            print("  lý do %s: %s" % (status, ", ".join("%s %d" % kv for kv in why.most_common())))

    # the log files a press still waiting when the point ended as cancelled; the player sees a miss
    hits = [r for r in presses if r["status"] == "hit"]
    misses = [r for r in presses if r["status"] == "miss" or (r["status"] == "cancelled" and r["reason"] == "flight_ended")]
    print()
    print("Trúng trên số cú vung đã ngã ngũ (hit + hụt): %d/%d = %s" % (len(hits), len(hits) + len(misses), share(len(hits), len(hits) + len(misses))))
    table("Cú hụt: %d  (miss + cancelled/flight_ended, %% số cú hụt)" % len(misses),
          collections.Counter(r["reason"] for r in misses), MISS_REASONS, len(misses))

    print()
    print("Độ trễ bấm -> chạm (contact_tick - press_tick), ms")
    print("  %-14s %5s %7s %7s %7s %7s" % ("", "n", "min", "median", "p90", "max"))
    serve = lambda r: r["incoming"] == "pre_serve"      # a serve waits for the toss to fall: its own row
    delay_line("rally, trúng", delays(r for r in hits if not serve(r)))
    delay_line("rally, hụt", delays(r for r in misses if not serve(r)))
    delay_line("giao cầu", delays(r for r in hits if serve(r)))
    swapped = sum(r["status"] == "replaced" for r in presses)
    if swapped:
        print("  (%d cú đổi lệnh: cú thay thế giữ press_tick của lần bấm đầu, nên độ trễ tính từ lần bấm đầu)" % swapped)

    has_downgrade = any("downgrade" in r for r in hits)
    has_clean = any("clean" in r for r in hits)
    if has_downgrade:
        down = [r for r in hits if r.get("downgrade")]
        print()
        print("Downgrade (log cũ): %d/%d cú trúng = %s" % (len(down), len(hits), share(len(down), len(hits))))
        for (wanted, kind, why), n in collections.Counter((r["wanted"], r["kind"], r["downgrade"]) for r in down).most_common():
            print("  %-24s lý do: %-14s %4d" % ("%s -> %s" % (wanted, kind), why, n))
    if has_clean:
        low_net = [r for r in hits if r.get("clean") == "false"]
        print()
        print("Không đủ góc qua lưới (clean=false): %d/%d cú trúng = %s" % (len(low_net), len(hits), share(len(low_net), len(hits))))
        for kind, n in collections.Counter(r["kind"] for r in low_net).most_common():
            print("  %-24s %4d" % (kind, n))


def main():
    parser = argparse.ArgumentParser(description="Phân tích press_log.csv (chỉ các lần bấm của người chơi).")
    parser.add_argument("paths", nargs="*", help="file press_log.csv; bỏ trống để tự tìm log của máy này (macOS)")
    paths = parser.parse_args().paths
    if not paths:
        found = default_log()
        if not os.path.exists(found):
            sys.exit("Không thấy %s. Truyền đường dẫn press_log.csv làm tham số." % found)
        paths = [found]
    rows = []
    for path in paths:
        found_rows, damaged = read_rows(path)
        rows += found_rows
        print("Đọc: %s" % path)
        if damaged:
            print("  bỏ qua %d dòng hỏng (thiếu hoặc thừa cột)" % damaged)
        if "headless" in os.path.basename(path):
            print("  CẢNH BÁO: log headless là của test/CI, không phải người chơi.")
        if os.path.exists(path + ".old"):
            print("  (có %s.old đã xoay vòng; truyền thêm đường dẫn đó nếu muốn tính cả)" % os.path.basename(path))
    report(rows)


if __name__ == "__main__":
    main()
