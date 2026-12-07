# CORRECTED Integration Plan for adrv9001_dual
#
# Based on the actual system.bd you shared, this is the corrected approach.
# The previous AXI-Stream plan was WRONG because your design doesn't use
# AXI-Stream in the data path — it uses ADI's custom FIFO interface with
# parallel 16-bit buses.

## Your actual architecture (from system.bd)

```
TX path (per chip, per channel):
  PS DDR
    ↓ AXI
  axi_adrv9001_*_tx*_dma (uses ADI FIFO interface, NOT AXI-Stream)
    ↓ packed_fifo_wr_*
  util_dac_*_upack (unpacks FIFO → parallel 16-bit)
    ↓ fifo_rd_data_0..3 (16-bit each)
  axi_adrv9001_* (dac_*_data_i0/i1/q0/q1, parallel 16-bit)
    ↓
  ADRV9002 RF pins

RX path (per chip, per channel):
  ADRV9002 RF pins
    ↓
  axi_adrv9001_* (adc_*_data_i0/i1/q0/q1, parallel 16-bit)
    ↓ fifo_wr_data_0..3
  util_adc_*_pack (packs parallel 16-bit → FIFO)
    ↓ packed_fifo_wr_*
  axi_adrv9001_*_rx*_dma (uses ADI FIFO interface)
    ↓ AXI
  PS DDR
```

Key observation: The data path between `util_dac_*_upack` and `axi_adrv9001_*`
uses **parallel 16-bit buses**, NOT AXI-Stream. The DMA itself uses ADI's
custom FIFO interface (fifo_wr/packed_fifo_wr).

## The correct insertion point

The custom_dds_4ch IP must be inserted **between util_dac_*_upack and
axi_adrv9001_***, on the parallel 16-bit buses. This is INSIDE the block
design, so we need to modify the block design via Tcl.

```
BEFORE:
  util_dac_upack.fifo_rd_data_* ────▶ axi_adrv9001.dac_*_data_*

AFTER:
  util_dac_upack.fifo_rd_data_* ────▶ custom_dds_4ch.dma_tx_*
  custom_dds_4ch.mux_tx_*        ────▶ axi_adrv9001.dac_*_data_*
```

## Step-by-step integration (CORRECTED)

### STEP 1: Copy IP files (5 min)

```bash
# From your ADI HDL repo root:
mkdir -p hdl/library/custom_dds_4ch/rtl

cp <download>/custom_dds_4ch/rtl/*.v   hdl/library/custom_dds_4ch/rtl/
cp <download>/custom_dds_4ch/rtl/*.sv  hdl/library/custom_dds_4ch/rtl/
cp <download>/custom_dds_4ch/custom_dds_4ch_ip.tcl hdl/library/custom_dds_4ch/
```

### STEP 2: Package the IP (10 min)

```bash
cd hdl/library/custom_dds_4ch
vivado -mode batch -source custom_dds_4ch_ip.tcl
```

This creates the IP in the Vivado IP catalog. Verify:
```bash
ls -la hdl/library/custom_dds_4ch/ip_*/custom_dds_4ch.xpr
```

### STEP 3: Build the project once (to create the block design)

```bash
cd hdl/projects/adrv9001_dual/zcu102
make  # builds the project; the block design (system.bd) is generated
```
cd D:/adrv/hdl/library/custom_dds_4ch/integration

cd D:/adrv/hdl/library/custom_dds_4ch/integration
source insert_custom_dds.tcl
verify_design

source insert_custom_dds.tcl
verify_design
This will FAIL later when we add the custom_dds_4ch files, but it creates
the initial block design we need to modify.

### STEP 4: Insert custom_dds_4ch into the block design (30 min)

Open Vivado and run the insertion script:

```bash
cd hdl/projects/adrv9001_dual/zcu102
vivado system_top.xpr
# In Vivado Tcl console:
source <download>/custom_dds_4ch/integration/insert_custom_dds.tcl
```

The script:
1. Adds custom_dds_4ch IP to the block design
2. Disconnects the direct wires from util_dac_*_upack → axi_adrv9001
3. Reconnects them through custom_dds_4ch
4. Connects ADC tap inputs (parallel 16-bit)
5. Connects dac_clk
6. Adds AXI-Lite connection via a smartconnect
7. Assigns address 0xB000_0000

### STEP 5: Verify in Vivado GUI

Open the block design and check:
1. custom_dds_4ch instance exists
2. TX path: util_dac_upack → custom_dds_4ch → axi_adrv9001 (4 channels)
3. ADC tap: axi_adrv9001 → custom_dds_4ch (4 channels)
4. AXI-Lite: smartconnect → custom_dds_4ch
5. Address: 0xB000_0000 assigned

### STEP 6: Add source files to system_project.tcl

In `hdl/projects/adrv9001_dual/zcu102/system_project.tcl`, add before
`adi_project_run`:

```tcl
adi_project_files {} [list \
  "$ad_hdl_dir/library/custom_dds_4ch/rtl/custom_dds_4ch.v" \
  "$ad_hdl_dir/library/custom_dds_4ch/rtl/custom_dds_core.sv" \
  "$ad_hdl_dir/library/custom_dds_4ch/rtl/axi_lite_regs.v" \
  "$ad_hdl_dir/library/custom_dds_4ch/rtl/tx_mux.v" \
  "$ad_hdl_dir/library/custom_dds_4ch/rtl/adc_tap.v" \
]
```

### STEP 7: Rebuild

```bash
cd hdl/projects/adrv9001_dual/zcu102
make clean
make
```

### STEP 8: Device tree, driver, Python (same as before)

See the original integration guide for these steps — they don't change.

## Channel mapping

Based on your system.bd, the 4 TX channels map to:

| DDS Channel | Source | util_dac_upack | axi_adrv9001 dac port |
|-------------|--------|----------------|----------------------|
| 0 | Chip1 TX1 | adrv1_util_dac_1_upack.fifo_rd_data_0/1 | axi_adrv9001_1.dac_1_data_i0/q0 |
| 1 | Chip1 TX2 (2nd lane) | adrv1_util_dac_1_upack.fifo_rd_data_2/3 | axi_adrv9001_1.dac_1_data_i1/q1 |
| 2 | Chip2 TX1 | adrv2_util_dac_1_upack.fifo_rd_data_0/1 | axi_adrv9001_2.dac_1_data_i0/q0 |
| 3 | Chip2 TX2 (2nd lane) | adrv2_util_dac_1_upack.fifo_rd_data_2/3 | axi_adrv9001_2.dac_1_data_i1/q1 |

**NOTE**: Your design uses dac_1 with 4 data lines (i0, q0, i1, q1) which
suggests 2-lane JESD mode. The dac_2 ports (with only i0, q0) may be unused
or for a different purpose — check your ADRV9002 profile.

If your profile actually uses dac_1 for TX1 and dac_2 for TX2 (1-lane each),
the channel mapping would be:

| DDS Channel | Source | util_dac_upack | axi_adrv9001 dac port |
|-------------|--------|----------------|----------------------|
| 0 | Chip1 TX1 | adrv1_util_dac_1_upack.fifo_rd_data_0/1 | axi_adrv9001_1.dac_1_data_i0/q0 |
| 1 | Chip1 TX2 | adrv1_util_dac_2_upack.fifo_rd_data_0/1 | axi_adrv9001_1.dac_2_data_i0/q0 |
| 2 | Chip2 TX1 | adrv2_util_dac_1_upack.fifo_rd_data_0/1 | axi_adrv9001_2.dac_1_data_i0/q0 |
| 3 | Chip2 TX2 | adrv2_util_dac_2_upack.fifo_rd_data_0/1 | axi_adrv9001_2.dac_2_data_i0/q0 |

**You need to confirm which mapping is correct** by checking your ADRV9002
profile (.bin file) and the JESD configuration.

## Adjust the insert_custom_dds.tcl script

The script I provided uses the FIRST mapping (2-lane JESD). If your design
uses the SECOND mapping (1-lane, dac_1 + dac_2), edit the script:

```tcl
# Replace the Chip1 TX2 section with:
delete_bd_objs [get_bd_nets adrv1_util_dac_2_upack_fifo_rd_data_0]
delete_bd_objs [get_bd_nets adrv1_util_dac_2_upack_fifo_rd_data_1]
connect_bd_net [get_bd_pins adrv1_util_dac_2_upack/fifo_rd_data_0] [get_bd_pins custom_dds_4ch/dma_tx1_i]
connect_bd_net [get_bd_pins adrv1_util_dac_2_upack/fifo_rd_data_1] [get_bd_pins custom_dds_4ch/dma_tx1_q]
connect_bd_net [get_bd_pins custom_dds_4ch/mux_tx1_i] [get_bd_pins axi_adrv9001_1/dac_2_data_i0]
connect_bd_net [get_bd_pins custom_dds_4ch/mux_tx1_q] [get_bd_pins axi_adrv9001_1/dac_2_data_q0]
```

## What's NOT in the data path (don't touch these)

- `axi_adrv9001_*_tx*_dma` — ADI DMA, uses FIFO interface, leave alone
- `axi_adrv9001_*_rx*_dma` — ADI DMA, uses FIFO interface, leave alone
- `util_dac_*_upack` — unpacker, stays connected to DMA on one side
- `util_adc_*_pack` — packer, stays connected to DMA on one side
- `axi_hp0_interconnect` / `axi_hp1_interconnect` — PS HP AXI, leave alone

## Common issues

### Issue: "net not found" when running insert_custom_dds.tcl
The net names in the script must match your block design exactly. If
`adrv1_util_dac_1_upack_fifo_rd_data_0` doesn't exist, find the actual
name:
```tcl
get_bd_nets -of_objects [get_bd_pins adrv1_util_dac_1_upack/fifo_rd_data_0]
```

### Issue: dac_clk connection fails
Try different clock sources:
```tcl
# Option 1: axi_adrv9001_1's dac_1_clk
connect_bd_net [get_bd_pins axi_adrv9001_1/dac_1_clk] [get_bd_pins custom_dds_4ch/dac_clk]

# Option 2: sys_cpu_clk (PS 100 MHz) — simpler, works for testing
connect_bd_net [get_bd_pins sys_ps8/pl_clk0] [get_bd_pins custom_dds_4ch/dac_clk]
```

### Issue: AXI-Lite address conflict
If 0xB000_0000 is already used, find a free address:
```tcl
# List all assigned addresses
get_bd_addr_segs

# Pick a free one, e.g., 0xB100_0000
set_property offset 0xB1000000 [get_bd_addr_segs /sys_ps8/Data/custom_dds_4ch_s_axi/reg0]
```

## Summary

The corrected approach:
1. custom_dds_4ch uses **parallel 16-bit buses** (not AXI-Stream)
2. It's inserted **inside the block design** between util_dac_upack and axi_adrv9001
3. The insertion is done via **Tcl script** (insert_custom_dds.tcl)
4. No modifications to ADI's HDL files
5. The existing DMA → upack → ADRV9001 path is preserved, just with custom_dds_4ch added in the middle

This matches your actual architecture and should work.
