###############################################################################
## Copyright (C) 2020-2023, 2026 Analog Devices, Inc. All rights reserved.
## Short identifier: ADIBSD
##
## Redistribution and use in source and binary forms, with or without modification,
## are permitted provided that the following conditions are met:
##     - Redistributions of source code must retain the above copyright
##       notice, this list of conditions and the following disclaimer.
##     - Redistributions in binary form must reproduce the above copyright
##       notice, this list of conditions and the following disclaimer in
##       the documentation and/or other materials provided with the
##       distribution.
##     - Neither the name of Analog Devices, Inc. nor the names of its
##       contributors may be used to endorse or promote products derived
##       from this software without specific prior written permission.
##     - The use of this software may or may not infringe the patent rights
##       of one or more patent holders. This license does not release you
##       from the requirement that you obtain separate licenses from these
##       patent holders to use this software.
##     - Use of the software either in source or binary form, must be run
##       on or directly connected to an Analog Devices Inc. component.
##
## THIS SOFTWARE IS PROVIDED BY ANALOG DEVICES "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES,
## INCLUDING, BUT NOT LIMITED TO, NON-INFRINGEMENT, MERCHANTABILITY AND FITNESS FOR A
## PARTICULAR PURPOSE ARE DISCLAIMED.
##
## IN NO EVENT SHALL ANALOG DEVICES BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
## EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, INTELLECTUAL PROPERTY
## RIGHTS, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR
## BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT,
## STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF
## THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
###############################################################################

source ../../../scripts/adi_env.tcl
source $ad_hdl_dir/projects/scripts/adi_project_xilinx.tcl
source $ad_hdl_dir/projects/scripts/adi_board.tcl

# The get_env_param procedure retrieves parameter value from the environment if exists,
# other case returns the default value specified in its second parameter field.
#
#   How to use over-writable parameters from the environment:
#
#    e.g.
#      make CMOS_LVDS_N=0
#     or
#      make CMOS_LVDS_N=1
#
#
# Parameter description:
#   CMOS_LVDS_N - type of interface
#         0 - LVDS
#         1 - CMOS

set CMOS_LVDS_N [get_env_param CMOS_LVDS_N 0]

# USE_RX_CLK_FOR_TXn
# 0 = Txn SSI reference clock
# 1 = Rx1 clocks
# 2 = Rx2 clocks

adi_project adrv9001_dual_zcu102 0 [list \
  CMOS_LVDS_N $CMOS_LVDS_N \
  USE_RX_CLK_FOR_TX1     [get_env_param USE_RX_CLK_FOR_TX1   0] \
  USE_RX_CLK_FOR_TX2     [get_env_param USE_RX_CLK_FOR_TX2   0] \
]

adi_project_files {} [list \
  "system_top.v" \
  "system_constr.xdc"\
  "$ad_hdl_dir/library/common/ad_iobuf.v" \
  "$ad_hdl_dir/projects/common/zcu102/zcu102_system_constr.xdc" ]

if {$CMOS_LVDS_N == 0} {
  adi_project_files {} [list \
    "lvds_constr.xdc" \
  ]
} else {
  adi_project_files {} [list \
    "cmos_constr.xdc" \
  ]
}

# =============================================================================
# CUSTOM DDS FILES (LUT-based replacement for ADI's ad_dds)
# =============================================================================
# These three files implement a drop-in LUT-based DDS that replaces ADI's
# CORDIC-based ad_dds in axi_adrv9001_tx_channel.v. They MUST be added to
# the project before adi_project_run, and the .mem file MUST be flagged for
# both simulation and synthesis so $readmemh can find it at synth time.
#
# Files are placed in the axi_adrv9001 library directory (next to
# axi_adrv9001_tx_channel.v), which is where ADI convention puts IP that
# is specific to that core.
# =============================================================================

adi_project_files {} [list \
  "$ad_hdl_dir/library/common/dds_core_lut.sv" \
  "$ad_hdl_dir/library/common/ad_dds_lut.sv" \
  "$ad_hdl_dir/library/common/dds_quarter_lut.mem" \
]

# Mark the .mem file as usable in both synth and sim (otherwise Vivado
# silently skips it and $readmemh fails -> LUT is all-zeros -> no TX signal).
set_property USED_IN_SIMULATION 1 [get_files dds_quarter_lut.mem]
set_property USED_IN_SYNTHESIS  1 [get_files dds_quarter_lut.mem]

# Refresh compile order so Vivado picks up the new SV files
update_compile_order -fileset sources_1


adi_project_run adrv9001_dual_zcu102

