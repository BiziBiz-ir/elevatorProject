# Smart four-floor elevator

VHDL-2008 design and simulation of a four-floor elevator control and
monitoring system (GHDL, no hardware).

Repository: https://github.com/BiziBiz-ir/elevatorProject

## Requirements

- GHDL 5.0.1 or newer (`--std=08`)
- GTKWave (only for waveforms)

## Compile and simulate

```bash
./run_ghdl.sh                    # compile everything, run all 14 testbenches
./run_ghdl.sh tb_top_elevator    # run one testbench
```

The compile order of the design files and the list of testbenches are in
`run_ghdl.sh`; compiled objects go to `build/`.

## Waveforms

```bash
./run_ghdl.sh tb_top_elevator --wave   # writes build/tb_top_elevator.ghw
./run_ghdl.sh --wave                   # dump a waveform for every testbench

gtkwave tb_top_elevator.gtkw           # curated trace list (top level)
gtkwave build/tb_top_elevator.ghw      # open any dump from scratch
```

## Layout

```
src/   design files
tb/    self-checking testbenches (assert)
build/ GHDL work directory and .ghw files (not tracked)
```
