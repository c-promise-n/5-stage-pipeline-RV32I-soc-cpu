# Program the Basys 3 FPGA from Vivado Hardware Manager.
# Run from Vivado in batch mode, for example:
#   vivado -mode batch -source scripts/program_boadr.tcl
# Optional Tcl arguments: <hardware-server-url> <bitstream-file>

set SCRIPT_DIR [file dirname [file normalize [info script]]]
set ROOT_DIR [file normalize [file join $SCRIPT_DIR ..]]
set HW_SERVER_URL "localhost:3121"
set BIT_FILE [file join $ROOT_DIR work bitstream soc_top.bit]
set EXPECTED_DEVICE "xc7a35t_0"

if {[llength $argv] > 2} {
    error "Usage: program_boadr.tcl ?hardware-server-url? ?bitstream-file?"
}
if {[llength $argv] >= 1} {
    set HW_SERVER_URL [lindex $argv 0]
}
if {[llength $argv] == 2} {
    set BIT_FILE [file normalize [lindex $argv 1]]
}

if {![file isfile $BIT_FILE]} {
    error "Bitstream not found: $BIT_FILE. Run scripts/build.tcl first."
}

open_hw_manager
connect_hw_server -url $HW_SERVER_URL
open_hw_target

set DEVICE [get_hw_devices $EXPECTED_DEVICE]
if {[llength $DEVICE] != 1} {
    set AVAILABLE_DEVICES {}
    foreach device [get_hw_devices] {
        lappend AVAILABLE_DEVICES [get_property NAME $device]
    }
    error "Expected FPGA $EXPECTED_DEVICE was not found. Devices on the open target: $AVAILABLE_DEVICES"
}

current_hw_device $DEVICE
refresh_hw_device -update_hw_probes false $DEVICE
set_property PROGRAM.FILE $BIT_FILE $DEVICE
program_hw_devices $DEVICE

puts "Programming complete: $DEVICE <- $BIT_FILE"
