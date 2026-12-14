`timescale 1ns/1ps
// ============================================================================
//  tb_clock.v —— 数字钟 clock.bdf 后仿测试平台
//
//  只接顶层引脚（不引用内部节点）：用"位选 + 段码"把数码管上正在显示的 6 位数字
//  读回来，再和期望时间比较；同时把波形数据写成 CSV，供 plot_wave.py 画报告用图。
//
//  运行：双击 run_sim.bat（或在 ModelSim 里 do run_sim.do）
//
//  输出：
//      wave_count.csv   每个扫描帧一行：t_ns, phase, 1HZ, 秒个,秒十,分个,分十,时个,时十
//      wave_scan.csv    每个扫描时钟沿一行：t_ns, phase, 1khz, LED6..LED1, A..G, 数字, 位选计数
//      最后一行：RESULT : ALL TESTS PASSED (0 errors)  或  RESULT : n errors
//
//  激励说明：
//      1HZ / 10HZ / 100HZ / 1khz 四个时钟脚由测试平台驱动，周期可调；
//      计数时钟 = 74153 按 K2K1 选出的那一路；扫描时钟固定取 1khz 脚。
//      阶段 1、2、3 里计数时钟用 1 s 周期（真实 1 Hz），扫描时钟用 1 kHz。
// ============================================================================
module tb_clock;

  // ------------------------------------------------------------------ DUT
  reg  K1, K2, CLEAR;
  reg  c1, c10, c100, c1k;
  wire LED1, LED2, LED3, LED4, LED5, LED6;
  wire A, B, C, D, E, F, G;

  clock dut (
      .LED1(LED1), .LED2(LED2), .LED3(LED3), .LED4(LED4), .LED5(LED5), .LED6(LED6),
      .A(A), .B(B), .C(C), .D(D), .E(E), .F(F), .G(G),
      .K1(K1), .K2(K2), .CLEAR(CLEAR),
      .\1HZ (c1), .\10HZ (c10), .\100HZ (c100), .\1khz (c1k));

  // ------------------------------------------------------------------ 时钟发生器
  integer h1   = 500000000;        // 半周期 (ns)：1 s 周期
  integer h10  = 500000;
  integer h100 = 500000;
  integer h1k  = 500000;           // 扫描时钟：1 kHz
  reg     en1 = 1, en10 = 0, en100 = 0, en1k = 1;

  initial begin c1   = 0; forever begin #(h1)   if (en1)   c1   = ~c1;   end end
  initial begin c10  = 0; forever begin #(h10)  if (en10)  c10  = ~c10;  end end
  initial begin c100 = 0; forever begin #(h100) if (en100) c100 = ~c100; end end
  initial begin c1k  = 0; forever begin #(h1k)  if (en1k)  c1k  = ~c1k;  end end

  // ------------------------------------------------------------------ 显示译码
  wire [6:0] seg = {A, B, C, D, E, F, G};
  wire [5:0] led = {LED6, LED5, LED4, LED3, LED2, LED1};
  reg  [3:0] digit [1:6];          // digit[1]=秒个位 … digit[6]=时十位
  wire [23:0] tnow = {digit[6], digit[5], digit[4], digit[3], digit[2], digit[1]};
  reg  [2:0] slot = 7;             // 本次读到的是第几位：0=LED1 … 5=LED6，7=无
  reg  [2:0] prev_slot = 7;
  reg        frame_done = 0, frame_ok = 0, cnt_edge = 0, clr_edge = 0;
  reg        scan_log = 0, order_check = 0;
  reg        slow_first = 0;           // 1：1HZ 脚第一个半周期取 1 s，第一个计数沿在 1 s 之后
  integer    phase = 0, errs = 0, frames = 0, fcnt, fscan;

  // 7448 段码 -> 数字（7448 的 6 没有上横、9 没有下横）
  function [3:0] seg2num(input [6:0] s);
    case (s)
      7'b1111110: seg2num = 4'd0;
      7'b0110000: seg2num = 4'd1;
      7'b1101101: seg2num = 4'd2;
      7'b1111001: seg2num = 4'd3;
      7'b0110011: seg2num = 4'd4;
      7'b1011011: seg2num = 4'd5;
      7'b0011111: seg2num = 4'd6;
      7'b1110000: seg2num = 4'd7;
      7'b1111111: seg2num = 4'd8;
      7'b1110011: seg2num = 4'd9;
      default:    seg2num = 4'hF;
    endcase
  endfunction

  // 计数时钟沿标志：一帧之内如果发生过计数，帧内各位就可能新旧混杂
  always @(posedge c1 or posedge c10 or posedge c100) cnt_edge = 1'b1;
  always @(posedge c1k) if (K2 & K1) cnt_edge = 1'b1;     // K=11 时 1khz 也是计数时钟
  always @(posedge CLEAR) clr_edge = 1'b1;                 // 帧内发生清零同样不算好帧
  always @(posedge c1) if (slow_first) begin h1 = 500000000; slow_first = 1'b0; end

  always @(posedge c1k) begin
    #1;
    if      (led == 6'b000001) begin digit[1] = seg2num(seg); slot = 0; end
    else if (led == 6'b000010) begin digit[2] = seg2num(seg); slot = 1; end
    else if (led == 6'b000100) begin digit[3] = seg2num(seg); slot = 2; end
    else if (led == 6'b001000) begin digit[4] = seg2num(seg); slot = 3; end
    else if (led == 6'b010000) begin digit[5] = seg2num(seg); slot = 4; end
    else if (led == 6'b100000) begin digit[6] = seg2num(seg); slot = 5; end
    else slot = 7;
    if (order_check && prev_slot != 7 && slot != 7 && slot != ((prev_slot + 1) % 6)) begin
      errs = errs + 1;
      $display("FAIL  scan order: %0d -> %0d (t=%0d ns)", prev_slot, slot, $time);
    end
    prev_slot = slot;
    if (slot == 0) begin cnt_edge = 1'b0; clr_edge = 1'b0; end
    frame_ok = !cnt_edge && !clr_edge;
    frame_done = (slot == 5);          // 只有读完第 6 位（LED6）才算一帧
    if (slot == 5) frames = frames + 1;
    if (scan_log)
      $fwrite(fscan, "%0d,%0d,1,%b,%b,%0d,%0d\n", $time, phase, led, seg, seg2num(seg), slot);
    if (slot == 5 && frame_ok && phase != 0)
      $fwrite(fcnt, "%0d,%0d,%b,%0d,%0d,%0d,%0d,%0d,%0d\n",
              $time, phase, c1, digit[1], digit[2], digit[3], digit[4], digit[5], digit[6]);
    #1 frame_done = 1'b0;
  end

  always @(negedge c1k) begin
    #1;
    if (scan_log)
      $fwrite(fscan, "%0d,%0d,0,%b,%b,%0d,%0d\n", $time, phase, led, seg, seg2num(seg), slot);
  end

  // ------------------------------------------------------------------ 任务
  task wait_frame;                 // 等一帧完整且帧内没有发生计数的显示
    begin
      @(posedge frame_done);
      while (!frame_ok) @(posedge frame_done);
    end
  endtask

  task expect;
    input [23:0] exp;
    input [8*24-1:0] msg;
    begin
      wait_frame;
      if (tnow !== exp) begin
        errs = errs + 1;
        $display("FAIL  %0s : shown %0d%0d:%0d%0d:%0d%0d , expected %0d%0d:%0d%0d:%0d%0d  (t=%0d ns)",
                 msg, tnow[23:20], tnow[19:16], tnow[15:12], tnow[11:8], tnow[7:4], tnow[3:0],
                 exp[23:20], exp[19:16], exp[15:12], exp[11:8], exp[7:4], exp[3:0], $time);
      end else
        $display("ok    %0s : %0d%0d:%0d%0d:%0d%0d  (t=%0d ns)",
                 msg, tnow[23:20], tnow[19:16], tnow[15:12], tnow[11:8], tnow[7:4], tnow[3:0], $time);
    end
  endtask

  // 停掉所有时钟，换周期，再按需要打开。
  // init1 = 1 时 1HZ 脚从高电平起步：第一次翻转是下降沿，要再过一个周期才有第一个计数沿。
  task set_clocks;
    input integer nh1, nh10, nh100, nh1k;
    input e1, e10, e100, e1k;
    input init1;
    integer oldmax, newmax;
    begin
      en1 = 0; en10 = 0; en100 = 0; en1k = 0;
      c1 = 0; c10 = 0; c100 = 0; c1k = 0;
      prev_slot = 7;
      oldmax = h1;   if (h10  > oldmax) oldmax = h10;
                     if (h100 > oldmax) oldmax = h100;
                     if (h1k  > oldmax) oldmax = h1k;
      newmax = nh1;  if (nh10  > newmax) newmax = nh10;
                     if (nh100 > newmax) newmax = nh100;
                     if (nh1k  > newmax) newmax = nh1k;
      h1 = nh1; h10 = nh10; h100 = nh100; h1k = nh1k;
      #(oldmax + newmax + 1000);     // 等每个发生器都按新周期醒过一次（期间没有时钟，无事件）
      c1 = init1;
      en1 = e1; en10 = e10; en100 = e100; en1k = e1k;
    end
  endtask

  // 计数时钟停着，一格一格走到目标时间（每步只走 1 个计数沿）
  task step_to;
    input [23:0] target;
    integer g;
    begin
      en1 = 0; c1 = 0;
      g = 0;
      wait_frame;
      while (tnow !== target && g < 5000) begin
        c1 = 1; #100000; c1 = 0; #100000;
        wait_frame;
        g = g + 1;
      end
      if (tnow !== target) begin
        errs = errs + 1;
        $display("FAIL  step_to: stopped at %0d%0d:%0d%0d:%0d%0d instead of %0d%0d:%0d%0d:%0d%0d (t=%0d ns)",
                 tnow[23:20], tnow[19:16], tnow[15:12], tnow[11:8], tnow[7:4], tnow[3:0],
                 target[23:20], target[19:16], target[15:12], target[11:8], target[7:4], target[3:0], $time);
      end
    end
  endtask

  // 看门狗
  initial begin
    #(64'd600000000000);
    $display("TIMEOUT at t=%0d ns", $time);
    $finish;
  end

  // ------------------------------------------------------------------ 主流程
  initial begin
    K1 = 0; K2 = 0; CLEAR = 0;
    fcnt  = $fopen("wave_count.csv", "w");
    fscan = $fopen("wave_scan.csv", "w");
    $fwrite(fcnt,  "t_ns,phase,clk_1hz,sec1,sec10,min1,min10,h1,h10\n");
    $fwrite(fscan, "t_ns,phase,clk_1khz,led6..led1,a..g,digit,slot\n");

    CLEAR = 1; #100000; CLEAR = 0;   // 100 us 正脉冲复位（CLEAR 高电平有效）
    $display("--- Phase 1: 1 Hz counting, 0..66 s (figures 7-3, 7-5) ---");
    phase = 1;
    order_check = 1;
    #(64'd11900000000);  expect(24'h000012, "t=12 s  -> 00:00:12");
    #(64'd47000000000);  expect(24'h000059, "t=59 s  -> 00:00:59");
    #1000000000;   expect(24'h000100, "t=60 s  -> 00:01:00");
    #(64'd5000000000);   expect(24'h000105, "t=65 s  -> 00:01:05");
    order_check = 0;
    phase = 0;

    $display("--- Phase 2: 24 h rollover (figure 7-6) ---");
    set_clocks(500000, 500000, 500000, 500000, 1, 0, 0, 1, 0);     // 计数 1 kHz，扫描 1 kHz
    CLEAR = 1; #100000; CLEAR = 0;
    en1 = 0; c1 = 0;                                             // 停住计数再读数
    expect(24'h000000, "after CLEAR -> 00:00:00");
    // 从 00:00:00 连续计约 86390 个数到 23:59:50（扫描停，计数 1 kHz），再一格一格走到 23:59:55
    en1k = 0; c1k = 0;
    en1 = 1;
    #(64'd86390000000);
    en1 = 0; c1 = 0;
    set_clocks(500000, 500000, 500000, 50000, 1, 0, 0, 1, 0);      // 计数 1 kHz，扫描 10 kHz（读数快）
    step_to(24'h235955);
    // 换成真实 1 Hz 计数 + 1 kHz 扫描，记录 8.5 s
    set_clocks(500000000, 500000, 500000, 500000, 1, 0, 0, 1, 0);
    phase = 2;
    #900000000;    expect(24'h235956, "+0.9 s      -> 23:59:56");
    #1000000000;   expect(24'h235957, "+1.9 s -> 23:59:57");
    #1000000000;   expect(24'h235958, "+2.9 s -> 23:59:58");
    #1000000000;   expect(24'h235959, "+3.9 s -> 23:59:59");
    #1000000000;   expect(24'h000000, "+4.9 s -> 00:00:00");
    #1000000000;   expect(24'h000001, "+5.9 s -> 00:00:01");
    #1000000000;   expect(24'h000002, "+6.9 s -> 00:00:02");
    #1500000000;
    phase = 0;

    $display("--- Phase 3: dynamic scan at 12:34:56 (figure 7-4) ---");
    // 从 00:00:02 快进到 12:34:52：约 45290 个 1 ms 计数沿，扫描停
    set_clocks(500000, 500000, 500000, 50000, 1, 0, 0, 1, 0);      // 计数 1 kHz，扫描 10 kHz
    en1k = 0; c1k = 0;
    #(64'd45290000000);
    en1 = 0; c1 = 0;
    en1k = 1;
    step_to(24'h123456);
    // 真实 1 Hz 计数 + 1 kHz 扫描（第一个计数沿在 1 s 之后），记录约 3 帧扫描波形
    slow_first = 1;
    set_clocks(1000000000, 500000, 500000, 500000, 1, 0, 0, 1, 0);
    phase = 3;
    scan_log = 1;
    order_check = 1;
    #600000;                         // 等第 1 个扫描沿
    expect(24'h123456, "scan frame  -> 12:34:56");
    #19000000;                       // 再录 19 ms
    scan_log = 0;
    order_check = 0;
    slow_first = 0;
    phase = 0;

    $display("--- Phase 4: asynchronous CLEAR ---");
    CLEAR = 1; #100000; CLEAR = 0;
    expect(24'h000000, "CLEAR       -> 00:00:00");

    $display("--- Phase 5: K2K1 clock select ---");
    // 选中的那一路给 2 kHz，1khz 给 1 kHz 作扫描时钟；9.9 ms 内应计 20 个数
    set_clocks(250000, 250000, 250000, 500000, 0, 0, 0, 0, 0);
    K2 = 0; K1 = 0; CLEAR = 1; #100000; CLEAR = 0;
    en1 = 1; en1k = 1; #9900000; en1 = 0; c1 = 0;
    expect(24'h000020, "K2K1=00 (1HZ  ) 20 counts / 10 ms");
    set_clocks(250000, 250000, 250000, 500000, 0, 0, 0, 0, 0);
    K2 = 0; K1 = 1; CLEAR = 1; #100000; CLEAR = 0;
    en10 = 1; en1k = 1; #9900000; en10 = 0; c10 = 0;
    expect(24'h000020, "K2K1=01 (10HZ ) 20 counts / 10 ms");
    set_clocks(250000, 250000, 250000, 500000, 0, 0, 0, 0, 0);
    K2 = 1; K1 = 0; CLEAR = 1; #100000; CLEAR = 0;
    en100 = 1; en1k = 1; #9900000; en100 = 0; c100 = 0;
    expect(24'h000020, "K2K1=10 (100HZ) 20 counts / 10 ms");
    set_clocks(250000, 250000, 250000, 250000, 0, 0, 0, 0, 0);
    K2 = 1; K1 = 1; CLEAR = 1; #100000; CLEAR = 0;
    en1k = 1; #9900000;               // 1khz 同时是扫描时钟和计数时钟
    // 切回 1HZ（已停），计数停住，扫描继续。
    // K2、K1 同时从 1 变 0 时，74153 的输出会有一个毛刺（多计 1 个数），
    // 所以先切 K2 再切 K1；实际拨开关时两位不会在同一瞬间变化。
    K2 = 0; #10; K1 = 0;
    expect(24'h000020, "K2K1=11 (1khz ) 20 counts / 10 ms");

    $fclose(fcnt);
    $fclose(fscan);
    if (errs == 0)
      $display("RESULT : ALL TESTS PASSED (0 errors), %0d frames scanned", frames);
    else
      $display("RESULT : %0d errors, %0d frames scanned", errs, frames);
    $finish;
  end

endmodule
