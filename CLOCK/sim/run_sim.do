# Post-fit simulation of clock.bdf : compile netlist + testbench, then run
# Usage: run_sim.bat   (or in a ModelSim console:  do run_sim.do)
# To view waveforms in the GUI: change "vsim -c tb_clock" to "vsim tb_clock" below,
# delete the last two lines, add signals to the Wave window, then Run -All.

if {[file exists work]} { vdel -all -lib work }
vlib work
vlog -quiet C:/intelfpga/17.1/quartus/eda/sim_lib/altera_primitives.v
vlog -quiet C:/intelfpga/17.1/quartus/eda/sim_lib/cycloneive_atoms.v
vlog -quiet clock_vo.v
vlog -quiet tb_clock.v
vsim -c tb_clock
run -all
quit -f
