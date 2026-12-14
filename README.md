# 简而言之

本项目只实现了验收要求的基本功能（数字钟的显示与加速），不涉及加分项（对时、闹铃等），但是搞了个清零功能。

本项目的使用方法呢，就是把 CLOCK 文件夹，放到你电脑的一个纯英文路径下，然后按照实验箱连线图连线，通电，下载，就好啦，时钟会自动开始运行。

要是老师过来验收了，要你演示，你要记得左下角逻辑开关的EK1、EK2是负责加速的：EK1、EK2都关是正常速度（1hz），只开EK1是10hz速度，只开EK2是100hz速度，而两个都打开是1000hz。还有那个单脉冲小按钮s4，它是清零功能。

# 数字钟设计（西电计科院 · 数字系统设计基础实验 七 / 八）

Quartus Prime 17.1 原理图输入（BDF）实现的 24 小时制数字钟，目标器件 **Cyclone IV E EP4CE10E22C8**。

## 实验内容与实验箱

![实验内容](img/lab-content.png)

![实验箱连线图](img/lab-wiring.jpg)

![实验讲义第 15 页](img/lab-handout-page15.png)

## 功能

- 24 小时制 `HH:MM:SS` 计时，时、分、秒各两位十进制计数，带秒→分、分→时进位和 24 小时回零
- 6 位七段数码管动态扫描显示：段码 `A~G` + 位选 `LED1~LED6`
- `K2 K1` 选择计数时钟：`00` = 1 Hz、`01` = 10 Hz、`10` = 100 Hz、`11` = 1 kHz（加速调试用）
- `CLEAR` 异步清零
- 顶层端口以 `CLOCK/clock.bdf` 为准，引脚分配见 `CLOCK/clock.qsf`

## 工程结构

| 路径 | 内容 |
|---|---|
| `CLOCK/clock.qpf`、`CLOCK/clock.bdf` | Quartus 工程与顶层原理图（建议从这里打开） |
| `CLOCK/clock.qsf`、`clock.sdc` | 引脚分配与 SDC 约束 |
| `CLOCK/clock.vwf` | Quartus 波形仿真文件 |
| `CLOCK/clock.sof` | 已编译好的配置文件，可直接下载到实验箱 |
| `CLOCK/sim/` | ModelSim 后仿真：`tb_clock.v`、`run_sim.bat`、`run_sim.do`、`plot_wave.py`、测试数据与波形图 |
| `img/` | 实验内容、实验箱连线图与实验讲义截图 |

## 编译与烧录

1. 用 Quartus Prime 17.1 Standard 打开 `CLOCK/clock.qpf`。
2. 点击 **Start Compilation**，成功后会生成 `CLOCK/clock.sof`。
3. 在 Programmer 中加载 `clock.sof`，确认下载器与开发板型号后烧录。

> 仓库已清理编译缓存、编译报告和生成的仿真网表（`db/`、`incremental_db/`、`simulation/` 等），首次打开工程需要重新编译；仓库保留了一份已编译的 `CLOCK/clock.sof` 供直接烧录。

## 仿真

`CLOCK/sim/run_sim.bat` 会做一次后仿真（post-fit，门级）：

1. 先确保工程已编译，`CLOCK/simulation/qsim/clock.vo` 存在；
2. 双击 `run_sim.bat`（脚本默认 ModelSim 32 位装在 `C:\intelFPGA\17.1\modelsim_ase\win32aloem`，路径不同请自行修改）；
3. 运行 `python plot_wave.py`，用同目录下生成的 `wave_count.csv` / `wave_scan.csv` 画出波形图。

仿真覆盖计数链、动态扫描显示、秒→分进位、24 小时回零，以及 `K2K1` 时钟选择。波形结果如下（所有图片均使用英文文件名，避免中文路径在 Markdown 预览中无法显示）：

![图7-3 计数链仿真波形](CLOCK/sim/fig7-3-count-chain.png)

![图7-4 动态扫描显示波形](CLOCK/sim/fig7-4-dynamic-scan.png)

![图7-5 秒到分进位波形](CLOCK/sim/fig7-5-sec-to-min-carry.png)

![图7-6 24小时回零波形](CLOCK/sim/fig7-6-24h-wrap.png)

## 说明

- Quartus 的 `db/`、`incremental_db/`、`simulation/` 和 ModelSim 的 `work/` 属于编译/仿真缓存，已通过 `.gitignore` 排除，克隆后重新编译即可生成。
- 仓库不含课程讲义全文，`img/` 仅为实验中用到的截图。
