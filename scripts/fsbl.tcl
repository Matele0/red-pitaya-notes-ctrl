package require hsi

# Set path to the compiler
if {![info exists env(XILINX_VITIS)]} {
    puts stderr "ERROR: XILINX_VITIS is not set. Source Vitis settings64.sh or run via xsdb.bat."
    exit 1
}
set platform_dir "lin"
set sep ":"
if {$tcl_platform(platform) eq "windows"} {
    set platform_dir "nt"
    set sep ";"
}
set gnu_path [file normalize "$env(XILINX_VITIS)/../gnu/aarch32/$platform_dir/gcc-arm-none-eabi/bin"]
set env(PATH) "$gnu_path$sep$env(PATH)"

set project_name [lindex $argv 0]

set proc_name [lindex $argv 1]

set hard_path tmp/$project_name.hard
set fsbl_path tmp/$project_name.fsbl

file mkdir $hard_path
file copy -force tmp/$project_name.xsa $hard_path/$project_name.xsa

hsi open_hw_design $hard_path/$project_name.xsa
hsi create_sw_design -proc $proc_name -os standalone fsbl

hsi add_library xilffs
hsi add_library xilrsa

hsi generate_app -proc $proc_name -app zynq_fsbl -dir $fsbl_path -compile

hsi close_hw_design [hsi current_hw_design]
