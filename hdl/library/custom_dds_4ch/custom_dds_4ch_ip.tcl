# =============================================================================
# custom_dds_4ch_ip.tcl  (Final Corrected Version)
# =============================================================================
# Usage in Vivado Tcl console:
#   cd D:/adrv/hdl/library/custom_dds_4ch
#   source custom_dds_4ch_ip.tcl
# =============================================================================

puts ""
puts "============================================================"
puts "START: custom_dds_4ch IP packaging"
puts "============================================================"
puts ""

# -----------------------------------------------------------------------------
# Step 0: Verify directory
# -----------------------------------------------------------------------------
puts "Step 0: Checking directory..."
puts "  pwd = [pwd]"

if {![file exists "rtl/custom_dds_4ch.sv"]} {
    error "ERROR: rtl/custom_dds_4ch.sv not found. pwd = [pwd]"
}

set rtl_files [list \
    "rtl/custom_dds_4ch.sv" \
    "rtl/custom_dds_core.sv" \
    "rtl/axi_lite_regs.sv" \
    "rtl/adc_tap.sv" \
]

puts "  RTL files to add:"
foreach f $rtl_files {
    if {![file exists $f]} {
        error "ERROR: $f not found"
    }
    puts "    [file normalize $f]"
}
puts ""

# -----------------------------------------------------------------------------
# Step 1: Detect Vivado version
# -----------------------------------------------------------------------------
puts "Step 1: Detecting Vivado version..."
puts "  Vivado version: [version -short]"
puts ""

# -----------------------------------------------------------------------------
# Step 2: Part number
# -----------------------------------------------------------------------------
puts "Step 2: Setting target part..."
set target_part "xczu9eg-ffvb1156-2-e"
puts "  Using part: $target_part"
puts ""

# -----------------------------------------------------------------------------
# Step 3: Close any open project + wipe ALL old state
# -----------------------------------------------------------------------------
puts "Step 3: Closing any open project and cleaning up..."

if {[catch {
    if {[llength [get_projects]] > 0} {
        close_project
        puts "  Closed open project"
    } else {
        puts "  No project open"
    }
} err]} {
    puts "  Warning: close_project failed: $err"
}

set dirs_to_wipe [list "./ip_repo" "./custom_dds_4ch_ip"]
foreach d $dirs_to_wipe {
    if {[file exists $d]} {
        if {[catch {file delete -force $d} err]} {
            puts "  Warning: could not delete $d: $err"
        } else {
            puts "  Deleted $d"
        }
    } else {
        puts "  $d already absent"
    }
}

# Verify wipe
foreach d $dirs_to_wipe {
    if {[file exists $d]} {
        error "ERROR: $d still exists after delete. You MUST close Vivado and delete it manually before running this script."
    }
}
puts ""

# -----------------------------------------------------------------------------
# Step 4: Create the IP project
# -----------------------------------------------------------------------------
puts "Step 4: Creating project..."
set proj_name "custom_dds_4ch_ip"

if {[catch {
    create_project ${proj_name} "./${proj_name}" -part $target_part
} err]} {
    puts "ERROR: create_project failed: $err"
    error "Cannot continue"
}
puts "  Project created: ${proj_name}"
puts ""

# -----------------------------------------------------------------------------
# Step 5: Add RTL files
# -----------------------------------------------------------------------------
puts "Step 5: Adding RTL files..."
if {[catch {
    add_files -norecurse $rtl_files
    update_compile_order -fileset sources_1
    set_property top custom_dds_4ch [current_fileset]
    update_compile_order -fileset sources_1
} err]} {
    puts "ERROR: Adding RTL files failed: $err"
    close_project
    error "Cannot continue"
}
puts "  RTL files added (top=custom_dds_4ch)"
puts ""

# -----------------------------------------------------------------------------
# Step 5b: Verify the design parses
# -----------------------------------------------------------------------------
puts "Step 5b: Verifying design parses (synth_check)..."
if {[catch {
    synth_design -rtl -name rtl_1
} err]} {
    puts "ERROR: Design did not parse: $err"
    close_project
    error "Cannot continue"
}
puts "  Design parses OK"
puts ""

# -----------------------------------------------------------------------------
# Step 6: Package as IP
# -----------------------------------------------------------------------------
puts "Step 6: Packaging as IP..."
if {[catch {
    ipx::package_project -root_dir "./ip_repo" -import_files \
        -vendor analog.com -library custom -taxonomy /Custom_IP
} err]} {
    puts "ERROR: ipx::package_project failed: $err"
    close_project
    error "Cannot continue"
}
puts "  IP packaged into ./ip_repo"
puts ""

# -----------------------------------------------------------------------------
# Step 7: IP properties
# -----------------------------------------------------------------------------
puts "Step 7: Setting IP properties..."
if {[catch {
    set_property name "custom_dds_4ch"          [ipx::current_core]
    set_property version 1.0                    [ipx::current_core]
    set_property display_name "Custom DDS 4-Channel" [ipx::current_core]
    set_property description "4-channel DDS with AXI-Lite control and ADC tap" [ipx::current_core]
    set_property vendor_display_name "Analog Devices Custom" [ipx::current_core]
} err]} {
    puts "  Warning: $err"
}
puts "  Properties set"
puts ""

# -----------------------------------------------------------------------------
# Step 8: User parameters
# -----------------------------------------------------------------------------
puts "Step 8: Adding user parameters..."
if {[catch {
    ipx::add_user_parameter NUM_CH [ipx::current_core]
    set_property display_name "Number of channels" \
        [ipx::get_user_parameters NUM_CH -of_objects [ipx::current_core]]

    ipx::add_user_parameter SAMPLE_RATE_HZ [ipx::current_core]
    set_property display_name "DAC sample rate (Hz)" \
        [ipx::get_user_parameters SAMPLE_RATE_HZ -of_objects [ipx::current_core]]
} err]} {
    puts "  Warning: $err"
}
puts "  Parameters added"
puts ""

# -----------------------------------------------------------------------------
# Step 9: Bus interfaces
# -----------------------------------------------------------------------------
puts "Step 9: Defining bus interfaces..."

proc delete_bus_if_exists {name} {
    set existing [ipx::get_bus_interfaces $name -of_objects [ipx::current_core]]
    if {$existing ne ""} {
        ipx::remove_bus_interface $name [ipx::current_core]
        puts "    Deleted existing interface: $name"
    }
}

# s_axi_aclk
delete_bus_if_exists "s_axi_aclk"
if {[catch {
    ipx::infer_bus_interface s_axi_aclk xilinx.com:signal:clock_rtl:1.0 [ipx::current_core]
} err]} { puts "  Warning: s_axi_aclk: $err" }

# s_axi_aresetn
delete_bus_if_exists "s_axi_aresetn"
if {[catch {
    ipx::infer_bus_interface s_axi_aresetn xilinx.com:signal:reset_rtl:1.0 [ipx::current_core]
} err]} { puts "  Warning: s_axi_aresetn: $err" }

# s_axi (AXI4-Lite slave)
delete_bus_if_exists "s_axi"
set s_axi_bif ""
if {[catch {
    set s_axi_bif [ipx::add_bus_interface "s_axi" [ipx::current_core]]
    set_property abstraction_type_vlnv xilinx.com:interface:aximm_rtl:1.0 $s_axi_bif
    set_property bus_type_vlnv xilinx.com:interface:aximm:1.0 $s_axi_bif
    set_property interface_mode slave $s_axi_bif

    foreach {logical physical} {
        AWADDR  s_axi_awaddr
        AWVALID s_axi_awvalid
        AWREADY s_axi_awready
        WDATA   s_axi_wdata
        WSTRB   s_axi_wstrb
        WVALID  s_axi_wvalid
        WREADY  s_axi_wready
        BRESP   s_axi_bresp
        BVALID  s_axi_bvalid
        BREADY  s_axi_bready
        ARADDR  s_axi_araddr
        ARVALID s_axi_arvalid
        ARREADY s_axi_arready
        RDATA   s_axi_rdata
        RRESP   s_axi_rresp
        RVALID  s_axi_rvalid
        RREADY  s_axi_rready
    } {
        ipx::add_port_map $logical $s_axi_bif
        set_property physical_name $physical \
            [ipx::get_port_maps $logical -of_objects $s_axi_bif]
    }

    ipx::add_bus_parameter DATA_WIDTH $s_axi_bif
    set_property value 32 \
        [ipx::get_bus_parameters DATA_WIDTH -of_objects $s_axi_bif]

    ipx::add_bus_parameter PROTOCOL $s_axi_bif
    set_property value AXI4LITE \
        [ipx::get_bus_parameters PROTOCOL -of_objects $s_axi_bif]

    ipx::associate_bus_interfaces -busif s_axi -clock s_axi_aclk [ipx::current_core]
} err]} { puts "  Warning: s_axi: $err" }

# dac_clk0 .. dac_clk3 : one TX clock per TX channel
#   ch0 = axi_adrv9001_1/dac_1_clk  (chip1 TX1)
#   ch1 = axi_adrv9001_1/dac_2_clk  (chip1 TX2)
#   ch2 = axi_adrv9001_2/dac_1_clk  (chip2 TX1)
#   ch3 = axi_adrv9001_2/dac_2_clk  (chip2 TX2)
# Each channel's DDS must run in that channel's own clock domain, otherwise
# the 16-bit DDS output crosses a clock boundary on its way into axi_adrv9001.
for {set ci 0} {$ci < 4} {incr ci} {
    set clk_name "dac_clk${ci}"
    delete_bus_if_exists $clk_name
    set clk_bif ""
    if {[catch {
        set clk_bif [ipx::add_bus_interface $clk_name [ipx::current_core]]
        set_property abstraction_type_vlnv xilinx.com:signal:clock_rtl:1.0 $clk_bif
        set_property bus_type_vlnv xilinx.com:signal:clock:1.0 $clk_bif
        ipx::add_port_map CLK $clk_bif
        set_property physical_name $clk_name \
            [ipx::get_port_maps CLK -of_objects $clk_bif]
    } err]} { puts "  Warning: $clk_name: $err" }
}

# dac_valid0 .. dac_valid3 : TX sample strobes (axi_adrv9001 dac_*_valid_i0).
# These are plain data ports (not clock interfaces) - the DDS phase advances
# on them so that the tone frequency is referenced to the TX sample rate.
for {set ci 0} {$ci < 4} {incr ci} {
    set v_name "dac_valid${ci}"
    set existing [ipx::get_ports $v_name -of_objects [ipx::current_core]]
    if {$existing eq ""} {
        ipx::add_port $v_name [ipx::current_core]
    }
    set p [ipx::get_ports $v_name -of_objects [ipx::current_core]]
    set_property direction in $p
    set_property driver_value 0 $p
}

# m_axis (AXI-Stream master)


# -----------------------------------------------------------------------------
# Step 10: Create memory map and associate with s_axi (Corrected)
# -----------------------------------------------------------------------------
# -----------------------------------------------------------------------------
# Step 10: Create memory map and address block for s_axi
# -----------------------------------------------------------------------------
puts "Step 10: Creating memory map for s_axi..."

if {[catch {
    # 1. Remove any existing memory map
    set existing_mm [ipx::get_memory_maps -of_objects [ipx::current_core]]
    foreach mm $existing_mm {
        ipx::remove_memory_map [get_property name $mm] [ipx::current_core]
    }

    # 2. Create the memory map
    set mm [ipx::add_memory_map "s_axi" [ipx::current_core]]

    # 3. Create an address block inside the memory map
    #    The name "reg0" is standard but can be anything.
    set addr_block [ipx::add_address_block "reg0" $mm]

    # 4. Set the range on the ADDRESS BLOCK, not the memory map
    set_property range 4096 $addr_block
    set_property width 32 $addr_block

    # 5. Link the memory map to the s_axi bus interface
    set s_axi_bif [ipx::get_bus_interfaces s_axi -of_objects [ipx::current_core]]
    set_property slave_memory_map_ref "s_axi" $s_axi_bif

    puts "  Memory map 's_axi' and address block 'reg0' created (4 KB)"
} err]} {
    puts "  Warning: Memory map setup failed: $err"
}

# -----------------------------------------------------------------------------
# Step 11: Generate XGUI and save
# -----------------------------------------------------------------------------
puts "Step 11: Generating XGUI files and saving..."
if {[catch {
    ipx::create_xgui_files [ipx::current_core]
    ipx::save_core [ipx::current_core]
} err]} {
    puts "ERROR: save_core failed: $err"
    close_project
    error "Cannot continue"
}
puts "  IP saved"
puts ""

# -----------------------------------------------------------------------------
# Step 12: Close project
# -----------------------------------------------------------------------------
puts "Step 12: Closing project..."
if {[catch { close_project } err]} { puts "  Warning: $err" }
puts ""

puts "============================================================"
puts "IP PACKAGING COMPLETE"
puts "============================================================"
puts "IP name:  custom_dds_4ch"
puts "VLNV:     analog.com:custom:custom_dds_4ch:1.0"
puts "Repo:     [file normalize ./ip_repo]"
puts ""
puts "To use this IP in your ZynqMP project:"
puts "  set_property ip_repo_paths \[file normalize ./ip_repo\] \[current_project\]"
puts "  update_ip_catalog"
puts "============================================================"