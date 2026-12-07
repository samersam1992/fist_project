hsi open_hw_design system_top.xsa
platform create -name hw0 -hw system_top.xsa -os standalone -out ./output -proc psu_cortexa53_0
platform generate
