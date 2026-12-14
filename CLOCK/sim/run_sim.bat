@echo off
rem Post-fit simulation of the digital clock (clock.bdf)
rem Prerequisite: the project has been compiled, simulation\qsim\clock.vo exists.
cd /d "%~dp0"
set MS=C:\intelFPGA\17.1\modelsim_ase\win32aloem

rem Strip the SDF annotation line from the netlist (zero-delay functional simulation)
findstr /v "sdf_annotate" "..\simulation\qsim\clock.vo" > clock_vo.v

"%MS%\vsim.exe" -c -do run_sim.do
echo.
echo Simulation finished. Data: wave_count.csv, wave_scan.csv. Plot: python plot_wave.py
pause
