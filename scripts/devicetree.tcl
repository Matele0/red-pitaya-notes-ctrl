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

set repo_path [lindex $argv 2]

set hard_path tmp/$project_name.hard
set tree_path tmp/$project_name.tree

file mkdir $hard_path
file copy -force tmp/$project_name.xsa $hard_path/$project_name.xsa

hsi set_repo_path $repo_path

hsi open_hw_design $hard_path/$project_name.xsa
hsi create_sw_design -proc $proc_name -os device_tree devicetree

hsi generate_target -dir $tree_path

hsi close_sw_design [hsi current_sw_design]
hsi close_hw_design [hsi current_hw_design]
