# Run from Vivado in batch mode, for example:
#   vivado -mode batch -source scripts/build.tcl

set SCRIPT_DIR [file dirname [file normalize [info script]]]
set ROOT_DIR [file normalize [file join $SCRIPT_DIR ..]]
set RTL_DIR [file join $ROOT_DIR rtl]
set XDC_DIR [file join $ROOT_DIR constraints]
set OUTPUT_DIR [file join $ROOT_DIR work bitstream]

set TOP "soc_top"
set FPGA_PART "xc7a35tcpg236-1"
set RUN_PHYS_OPT 1

proc find_files {dir pattern} {
    set result {}
    if {![file isdirectory $dir]} {
        return $result
    }

    foreach path [glob -nocomplain -directory $dir *] {
        if {[file isdirectory $path]} {
            set result [concat $result [find_files $path $pattern]]
        } elseif {[string match $pattern [file tail $path]]} {
            lappend result [file normalize $path]
        }
    }
    return $result
}

set RTL_FILES [lsort -dictionary [find_files $RTL_DIR "*.v"]]
set VH_FILES [lsort -dictionary [find_files $RTL_DIR "*.vh"]]
set XDC_FILES [lsort -dictionary [find_files $XDC_DIR "*.xdc"]]

if {[llength $RTL_FILES] == 0} {
    error "No Verilog RTL files found under: $RTL_DIR"
}
if {[llength $XDC_FILES] == 0} {
    error "No XDC constraint files found under: $XDC_DIR"
}

file mkdir $OUTPUT_DIR
cd $OUTPUT_DIR
file delete -force \
    [file join $ROOT_DIR usage_statistics_webtalk.html] \
    [file join $ROOT_DIR usage_statistics_webtalk.xml]
file delete -force usage_statistics_webtalk.html usage_statistics_webtalk.xml
config_webtalk -user off

create_project -in_memory -part $FPGA_PART
set_property target_language Verilog [current_project]
add_files -norecurse $RTL_FILES

if {[llength $VH_FILES] > 0} {
    add_files -fileset sources_1 -norecurse $VH_FILES

    set INCLUDE_DIRS {}
    foreach header $VH_FILES {
        lappend INCLUDE_DIRS [file dirname $header]
    }
    set_property include_dirs [lsort -unique $INCLUDE_DIRS] [current_fileset]
}

add_files -fileset constrs_1 -norecurse $XDC_FILES
set_property top $TOP [current_fileset]
update_compile_order -fileset sources_1

synth_design -top $TOP -part $FPGA_PART
opt_design
place_design
route_design

if {$RUN_PHYS_OPT} {
    phys_opt_design
}

set BIT_FILE [file join $OUTPUT_DIR "${TOP}.bit"]
set TEMP_BIT_FILE [file join $OUTPUT_DIR "${TOP}.new.bit"]
file delete -force $TEMP_BIT_FILE

if {[catch {write_bitstream -force $TEMP_BIT_FILE} BITSTREAM_ERROR]} {
    file delete -force $TEMP_BIT_FILE
    error $BITSTREAM_ERROR
}

# Replace the previous generated bitstream only after the new one is complete.
file rename -force $TEMP_BIT_FILE $BIT_FILE

puts "Bitstream generated: $BIT_FILE"
