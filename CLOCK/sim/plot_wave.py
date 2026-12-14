# -*- coding: utf-8 -*-
"""
plot_wave.py —— 把 tb_clock.v 仿真产生的 CSV 画成报告用波形图

输入（由 run_sim.bat 生成，和本脚本放在同一目录）：
    wave_count.csv   计数链：每个扫描帧一行  t_ns,phase,clk_1hz,秒个,秒十,分个,分十,时个,时十
    wave_scan.csv    动态扫描：每个扫描时钟沿一行  t_ns,phase,clk_1khz,led6..led1,a..g,数字,位选计数

输出：
    fig7-3-count-chain.png         0 ~ 12.5 s：秒个位 0~9、秒十位 0→1
    fig7-4-dynamic-scan.png        12:34:56：位选 0→5 循环，段码依次显示 6、5、4、3、2、1
    fig7-5-sec-to-min-carry.png    54.5 ~ 65.5 s：59→00，分个位加 1
    fig7-6-24h-wrap.png            23:59:55 → 00:00:02

用法：先运行 run_sim.bat，再运行  python plot_wave.py
"""
import csv
import os

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

plt.rcParams["font.sans-serif"] = ["Microsoft YaHei", "SimHei", "SimSun"]
plt.rcParams["axes.unicode_minus"] = False

HERE = os.path.dirname(os.path.abspath(__file__))


def read_count():
    rows = []
    with open(os.path.join(HERE, "wave_count.csv"), encoding="utf-8") as f:
        rd = csv.reader(f)
        next(rd, None)
        for r in rd:
            if len(r) < 9:
                continue
            rows.append(dict(t=int(r[0]), phase=int(r[1]), clk=int(r[2]), sec1=int(r[3]), sec10=int(r[4]),
                             min1=int(r[5]), min10=int(r[6]), h1=int(r[7]), h10=int(r[8])))
    return rows


def read_scan():
    rows = []
    with open(os.path.join(HERE, "wave_scan.csv"), encoding="utf-8") as f:
        rd = csv.reader(f)
        next(rd, None)
        for r in rd:
            if len(r) < 7:
                continue
            rows.append(dict(t=int(r[0]), clk=int(r[2]), led=r[3], seg=r[4], digit=int(r[5]), slot=int(r[6])))
    return rows


def segs(rows, key, t0, t1):
    """把一列采样值变成 [(起, 止, 值)]：值在下一个采样点的时间处跳变。"""
    inside = [r for r in rows if t0 <= r["t"] <= t1]
    if not inside:
        return []
    before = [r for r in rows if r["t"] < t0]
    out = []
    if before:
        out.append((t0, t0, before[-1][key]))
    cur = None
    for r in inside:
        v = r[key]
        if cur is None:
            cur = [r["t"], r["t"], v]
        elif v == cur[2]:
            cur[1] = r["t"]
        else:
            out.append((cur[0], r["t"], cur[2]))
            cur = [r["t"], r["t"], v]
    out.append((cur[0], t1, cur[2]))
    return out


def sc(data, k, base=0):
    """把时间段的时间从 ns 换算成坐标轴单位（k = 1e9 → s，1e6 → ms），并减去起点 base。"""
    return [((a - base) / k, (b - base) / k, v) for (a, b, v) in data]


def draw(signals, t0, t1, title, fname, ticks, xlabel):
    """signals: [(标签, 'bit'|'bus', [(起, 止, 值)], 文本格式)]"""
    n = len(signals)
    PITCH, H = 1.0, 0.56
    span = t1 - t0
    left = t0 - 0.17 * span
    fig, ax = plt.subplots(figsize=(11.5, 0.46 * n + 1.7))
    ax.set_xlim(left, t1 + 0.02 * span)
    ax.set_ylim(-1.9, n * PITCH + 0.4)
    ax.axis("off")

    for (t, lab) in ticks:
        ax.plot([t, t], [-0.75, n * PITCH], color="#d6d6d6", lw=0.7, ls=(0, (4, 3)))
        ax.text(t, -0.95, lab, fontsize=8, ha="center", va="top", color="#555555")
    ax.text((t0 + t1) / 2.0, -1.6, xlabel, fontsize=9.5, ha="center", va="top")

    for i, (label, kind, data, fmt) in enumerate(signals):
        y = (n - 1 - i) * PITCH + 0.5
        lo, hi = y - H / 2, y + H / 2
        if kind == "bit":
            for (a, b, v) in data:
                yy = hi if v else lo
                ax.plot([a, b], [yy, yy], color="#0b5d1e", lw=1.7, solid_capstyle="round")
            for k in range(1, len(data)):
                a = data[k][0]
                y0 = hi if data[k - 1][2] else lo
                y1 = hi if data[k][2] else lo
                if y0 != y1:
                    ax.plot([a, a], [y0, y1], color="#0b5d1e", lw=1.7)
        else:
            for (a, b, v) in data:
                if b - a <= 0:
                    continue
                ax.plot([a, a], [lo, hi], color="#8a1c1c", lw=1.2)
                ax.plot([a, b], [hi, hi], color="#8a1c1c", lw=1.2)
                ax.plot([a, b], [lo, lo], color="#8a1c1c", lw=1.2)
                ax.plot([b, b], [lo, hi], color="#8a1c1c", lw=1.2)
                if (b - a) > 0.035 * span:
                    ax.text((a + b) / 2.0, y, fmt % v, fontsize=8.8, ha="center", va="center", color="#8a1c1c")
        ax.text(t0 - 0.012 * span, y, label, fontsize=10, ha="right", va="center")

    ax.text(left, n * PITCH + 0.15, title, fontsize=11.5, ha="left", va="center", fontweight="bold")
    fig.savefig(os.path.join(HERE, fname), dpi=170, bbox_inches="tight", facecolor="white")
    print("saved:", fname)


D = "%d"
cnt = read_count()
scan = read_scan()
p1 = [r for r in cnt if r["phase"] == 1]
p2 = [r for r in cnt if r["phase"] == 2]
if not p1 or not p2 or not scan:
    raise SystemExit("CSV 数据不完整，先运行 run_sim.bat")


def hms(r):
    return "%02d:%02d:%02d" % (r["h10"] * 10 + r["h1"], r["min10"] * 10 + r["min1"], r["sec10"] * 10 + r["sec1"])


def total(r):
    return ((r["h10"] * 10 + r["h1"]) * 3600 + (r["min10"] * 10 + r["min1"]) * 60 + r["sec10"] * 10 + r["sec1"])


# ---- 图 7-3：计数链 0 ~ 12.5 s ------------------------------------------------
S = 1e9
t0, t1 = 0.0, 12.5
sig = [
    ("计数时钟 1HZ", "bit", sc(segs(p1, "clk", t0 * S, t1 * S), S), None),
    ("秒个位", "bus", sc(segs(p1, "sec1", t0 * S, t1 * S), S), D),
    ("秒十位", "bus", sc(segs(p1, "sec10", t0 * S, t1 * S), S), D),
    ("分个位", "bus", sc(segs(p1, "min1", t0 * S, t1 * S), S), D),
]
draw(sig, t0, t1, "图 7-3  计数链仿真波形（秒个位 0~9，第 10 个计数脉冲秒十位加 1）",
     "fig7-3-count-chain.png", [(float(k), "%d" % k) for k in range(0, 13)], "时间 (s)")

# ---- 图 7-5：秒 → 分进位 ------------------------------------------------------
t0, t1 = 54.5, 65.5
sig = [
    ("计数时钟 1HZ", "bit", sc(segs(p1, "clk", t0 * S, t1 * S), S), None),
    ("秒个位", "bus", sc(segs(p1, "sec1", t0 * S, t1 * S), S), D),
    ("秒十位", "bus", sc(segs(p1, "sec10", t0 * S, t1 * S), S), D),
    ("分个位", "bus", sc(segs(p1, "min1", t0 * S, t1 * S), S), D),
    ("分十位", "bus", sc(segs(p1, "min10", t0 * S, t1 * S), S), D),
]
draw(sig, t0, t1, "图 7-5  秒→分进位（59 s → 00 s，分个位加 1）",
     "fig7-5-sec-to-min-carry.png", [(float(k), "%d" % k) for k in range(55, 66)], "时间 (s)")

# ---- 图 7-6：24 小时回零 ------------------------------------------------------
base = p2[0]["t"]
t0, t1 = 0.0, 8.5
sig = [("计数时钟 1HZ", "bit", sc(segs(p2, "clk", base + t0 * S, base + t1 * S), S, base), None)]
for lab, key in [("秒个位", "sec1"), ("秒十位", "sec10"), ("分个位", "min1"), ("分十位", "min10"),
                 ("时个位", "h1"), ("时十位", "h10")]:
    sig.append((lab, "bus", sc(segs(p2, key, base + t0 * S, base + t1 * S), S, base), D))
ticks = []
prev = None
for r in p2:
    if r["t"] > base + t1 * S:
        break
    if prev is not None and total(r) != total(prev):
        ticks.append(((r["t"] - base) / S, hms(r)))
    prev = r
draw(sig, t0, t1, "图 7-6  24 小时回零（23:59:59 → 00:00:00）",
     "fig7-6-24h-wrap.png", ticks, "时间（刻度 = 每个计数脉冲之后的显示时间）")

# ---- 图 7-4：动态扫描 ---------------------------------------------------------
M = 1e6
base = scan[0]["t"]
t0, t1 = 0.0, 13.5
sig = [
    ("扫描时钟 1khz", "bit", sc(segs(scan, "clk", base + t0 * M, base + t1 * M), M, base), None),
    ("位选计数", "bus", sc(segs(scan, "slot", base + t0 * M, base + t1 * M), M, base), D),
]
for k in range(6):                                   # led 字符串是 led6..led1
    rows_k = [dict(t=r["t"], v=int(r["led"][5 - k])) for r in scan]
    sig.append(("LED%d" % (k + 1), "bit", sc(segs(rows_k, "v", base + t0 * M, base + t1 * M), M, base), None))
for k, nm in enumerate("ABCDEFG"):                   # seg 字符串是 a..g
    rows_k = [dict(t=r["t"], v=int(r["seg"][k])) for r in scan]
    sig.append(("段码 %s" % nm, "bit", sc(segs(rows_k, "v", base + t0 * M, base + t1 * M), M, base), None))
sig.append(("显示数字", "bus", sc(segs(scan, "digit", base + t0 * M, base + t1 * M), M, base), D))
draw(sig, t0, t1, "图 7-4  动态扫描显示波形（显示 12:34:56：位选 0→5 循环，段码依次为 6、5、4、3、2、1）",
     "fig7-4-dynamic-scan.png", [(float(k), "%d" % k) for k in range(0, 14)], "时间 (ms)")
