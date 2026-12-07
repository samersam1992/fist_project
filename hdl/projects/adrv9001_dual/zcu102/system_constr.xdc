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

# fmc hpc 0

#set_property  -dict {PACKAGE_PIN AA7   IOSTANDARD LVCMOS18}  [get_ports adrv1_dev_clk_in]                        ; #FMC_HPC0_CLK0_M2C_P  IO_L12P_T1U_N10_GC_66
set_property -dict {PACKAGE_PIN AC6 IOSTANDARD LVDS} [get_ports adrv1_dev_mcs_fpga_out_n]
set_property -dict {PACKAGE_PIN AC7 IOSTANDARD LVDS} [get_ports adrv1_dev_mcs_fpga_out_p]

set_property -dict {PACKAGE_PIN Y12 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_0]
set_property -dict {PACKAGE_PIN AA12 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_1]
set_property -dict {PACKAGE_PIN Y9 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_2]
set_property -dict {PACKAGE_PIN AB5 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_3]
set_property -dict {PACKAGE_PIN W1 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_4]
set_property -dict {PACKAGE_PIN W4 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_5]
set_property -dict {PACKAGE_PIN M10 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_6]
set_property -dict {PACKAGE_PIN L15 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_7]
set_property -dict {PACKAGE_PIN T7 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_8]
set_property -dict {PACKAGE_PIN T6 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_9]
set_property -dict {PACKAGE_PIN AB6 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_10]
set_property -dict {PACKAGE_PIN L10 IOSTANDARD LVCMOS18} [get_ports adrv1_dgpio_11]

set_property -dict {PACKAGE_PIN R8 IOSTANDARD LVDS DIFF_TERM_ADV TERM_100} [get_ports adrv1_fpga_ref_clk_n]
set_property -dict {PACKAGE_PIN T8 IOSTANDARD LVDS DIFF_TERM_ADV TERM_100} [get_ports adrv1_fpga_ref_clk_p]

set_property -dict {PACKAGE_PIN V6 IOSTANDARD LVCMOS18} [get_ports adrv1_gp_int]
set_property -dict {PACKAGE_PIN AB8 IOSTANDARD LVCMOS18} [get_ports adrv1_mode]
set_property -dict {PACKAGE_PIN AC8 IOSTANDARD LVCMOS18} [get_ports adrv1_reset_trx]

set_property -dict {PACKAGE_PIN W5 IOSTANDARD LVCMOS18} [get_ports adrv1_rx1_en]
set_property -dict {PACKAGE_PIN K15 IOSTANDARD LVCMOS18} [get_ports adrv1_rx2_en]

set_property -dict {PACKAGE_PIN AA6 IOSTANDARD LVCMOS18} [get_ports adrv1_sm_fan_tach]

set_property -dict {PACKAGE_PIN W7 IOSTANDARD LVCMOS18} [get_ports adrv1_spi_clk]
set_property -dict {PACKAGE_PIN U8 IOSTANDARD LVCMOS18} [get_ports adrv1_spi_dio]
set_property -dict {PACKAGE_PIN W6 IOSTANDARD LVCMOS18} [get_ports adrv1_spi_do]
set_property -dict {PACKAGE_PIN Y10 IOSTANDARD LVCMOS18} [get_ports adrv1_spi_en]

set_property -dict {PACKAGE_PIN W2 IOSTANDARD LVCMOS18} [get_ports adrv1_tx1_en]
set_property -dict {PACKAGE_PIN U9 IOSTANDARD LVCMOS18} [get_ports adrv1_tx2_en]

set_property -dict {PACKAGE_PIN V8 IOSTANDARD LVCMOS18} [get_ports adrv1_vadj_err]
set_property -dict {PACKAGE_PIN V7 IOSTANDARD LVCMOS18} [get_ports adrv1_platform_status]

# fmc hpc 1

#set_property  -dict {PACKAGE_PIN AE7   IOSTANDARD LVCMOS18}  [get_ports adrv2_dev_clk_in]                        ; #FMC_HPC1_CLK0_M2C_P
set_property -dict {PACKAGE_PIN AH6 IOSTANDARD LVDS} [get_ports adrv2_dev_mcs_fpga_out_n]
set_property -dict {PACKAGE_PIN AH7 IOSTANDARD LVDS} [get_ports adrv2_dev_mcs_fpga_out_p]

set_property -dict {PACKAGE_PIN AG10 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_0]
set_property -dict {PACKAGE_PIN AG9 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_1]
set_property -dict {PACKAGE_PIN AE9 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_2]
set_property -dict {PACKAGE_PIN AF8 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_3]
set_property -dict {PACKAGE_PIN AE1 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_4]
set_property -dict {PACKAGE_PIN AJ4 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_5]
set_property -dict {PACKAGE_PIN U10 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_6]
set_property -dict {PACKAGE_PIN T12 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_7]
set_property -dict {PACKAGE_PIN T13 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_8]
set_property -dict {PACKAGE_PIN R13 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_9]
set_property -dict {PACKAGE_PIN AE8 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_10]
set_property -dict {PACKAGE_PIN T10 IOSTANDARD LVCMOS18} [get_ports adrv2_dgpio_11]

# set_property  -dict {PACKAGE_PIN xx  IOSTANDARD LVDS DIFF_TERM_ADV TERM_100}  [get_ports adrv1_fpga_mcs_in_n]  ; #FMC_HPC1_LA32_N
# set_property  -dict {PACKAGE_PIN xx  IOSTANDARD LVDS DIFF_TERM_ADV TERM_100}  [get_ports adrv1_fpga_mcs_in_p]  ; #FMC_HPC1_LA32_P

set_property -dict {PACKAGE_PIN P9 IOSTANDARD LVDS DIFF_TERM_ADV TERM_100} [get_ports adrv2_fpga_ref_clk_n]
set_property -dict {PACKAGE_PIN P10 IOSTANDARD LVDS DIFF_TERM_ADV TERM_100} [get_ports adrv2_fpga_ref_clk_p]

#set_property  -dict {PACKAGE_PIN xx   IOSTANDARD LVCMOS18}  [get_ports adrv2_gp_int]                            ; #FMC_HPC1_LA30_P
set_property -dict {PACKAGE_PIN AG8 IOSTANDARD LVCMOS18} [get_ports adrv2_mode]
set_property -dict {PACKAGE_PIN AH8 IOSTANDARD LVCMOS18} [get_ports adrv2_reset_trx]

set_property -dict {PACKAGE_PIN AH4 IOSTANDARD LVCMOS18} [get_ports adrv2_rx1_en]
set_property -dict {PACKAGE_PIN R12 IOSTANDARD LVCMOS18} [get_ports adrv2_rx2_en]

set_property -dict {PACKAGE_PIN AF7 IOSTANDARD LVCMOS18} [get_ports adrv2_sm_fan_tach]

set_property -dict {PACKAGE_PIN AD7 IOSTANDARD LVCMOS18} [get_ports adrv2_spi_clk]
set_property -dict {PACKAGE_PIN W11 IOSTANDARD LVCMOS18} [get_ports adrv2_spi_dio]
set_property -dict {PACKAGE_PIN AD6 IOSTANDARD LVCMOS18} [get_ports adrv2_spi_do]
set_property -dict {PACKAGE_PIN AD10 IOSTANDARD LVCMOS18} [get_ports adrv2_spi_en]

set_property -dict {PACKAGE_PIN AE2 IOSTANDARD LVCMOS18} [get_ports adrv2_tx1_en]
set_property -dict {PACKAGE_PIN W12 IOSTANDARD LVCMOS18} [get_ports adrv2_tx2_en]

#set_property  -dict {PACKAGE_PIN V8   IOSTANDARD LVCMOS18}  [get_ports adrv2_vadj_err]                          ; #FMC_HPC1_LA31_P
#set_property  -dict {PACKAGE_PIN V7   IOSTANDARD LVCMOS18}  [get_ports adrv2_platform_status]                   ; #FMC_HPC1_LA31_N

set_property UNAVAILABLE_DURING_CALIBRATION true [get_ports adrv2_tx1_strobe_in_p]
set_property UNAVAILABLE_DURING_CALIBRATION true [get_ports adrv2_tx2_idata_in_p]


