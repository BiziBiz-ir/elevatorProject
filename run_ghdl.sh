#!/usr/bin/env bash
# Compile every design file in dependency order, then run each unit testbench.
# Usage:  ./run_ghdl.sh            (run all testbenches)
#         ./run_ghdl.sh tb_scan_scheduler   (run one; add --wave to dump a waveform)
set -e
cd "$(dirname "$0")"
STD="--std=08"
WORK="build"
mkdir -p "$WORK"

# ---- design files, in compile order (append new steps here) ----
SRC="src/tick_gen.vhd
src/elevator_pkg.vhd
src/request_reg.vhd
src/scan_scheduler.vhd
src/door_ctrl.vhd
src/fire_mode_reg.vhd
src/motion_ctrl.vhd
src/stop_counter.vhd
src/eta_calc.vhd
src/req_count.vhd
src/bin2bcd.vhd
src/seg7_dec.vhd
src/display_mux.vhd
src/top_elevator.vhd"

# ---- testbenches (append new steps here) ----
TBS="tb_tick_gen tb_elevator_pkg tb_request_reg tb_scan_scheduler tb_door_ctrl tb_fire_mode_reg tb_motion_ctrl tb_stop_counter tb_eta_calc tb_req_count tb_bin2bcd tb_seg7_dec tb_display_mux tb_top_elevator"

for f in $SRC; do ghdl -a $STD --workdir=$WORK "$f"; done
for t in $TBS; do ghdl -a $STD --workdir=$WORK "tb/$t.vhd"; done

if [ -n "$1" ] && [ "$1" != "--wave" ]; then TBS="$1"; fi
for t in $TBS; do
  ghdl -e $STD --workdir=$WORK "$t"
  if [ "$2" = "--wave" ] || [ "$1" = "--wave" ]; then
    ghdl -r $STD --workdir=$WORK "$t" --wave="$WORK/$t.ghw"
  else
    ghdl -r $STD --workdir=$WORK "$t"
  fi
done
echo "ALL DONE"
