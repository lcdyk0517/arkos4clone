package console

// ConsoleConfig describes a supported console target.
type ConsoleConfig struct {
	RealName string
	// Chip selects the SoC family menu (empty means "rk3326").
	Chip string
	// Memory is the DRAM type of a PX30S board when it decides which DDR
	// frequencies exist (the set U-Boot trains); empty means LPDDR4.
	Memory       string
	BrandEntries []BrandEntry
	Keywords     []string
}

const (
	ChipRK3326  = "rk3326"
	ChipRK3326S = "rk3326s"

	MemoryLPDDR3 = "lpddr3"
)

// ChipOf returns the SoC family of a console ("rk3326" when unspecified).
func ChipOf(c *ConsoleConfig) string {
	if c == nil || c.Chip == "" {
		return ChipRK3326
	}
	return c.Chip
}

// BrandEntry maps a brand to a human-readable display name.
type BrandEntry struct {
	Brand       string
	DisplayName string
}

// Consoles lists all supported console configurations.
var Consoles = []ConsoleConfig{
	{
		RealName: "a10mini",
		BrandEntries: []BrandEntry{
			{Brand: "YMC", DisplayName: "YMC A10MINI"},
		},
	},
	{
		RealName: "a10mini-v4",
		BrandEntries: []BrandEntry{
			{Brand: "YMC", DisplayName: "YMC A10MINI V4"},
		},
	},
	{
		RealName: "r36ultra",
		BrandEntries: []BrandEntry{
			{Brand: "UDT", DisplayName: "UDT R36Ultra"},
		},
	},
	{
		RealName: "r36ultrax",
		BrandEntries: []BrandEntry{
			{Brand: "UDT", DisplayName: "UDT R36UltraX"},
		},
	},
	{
		RealName: "k36s",
		BrandEntries: []BrandEntry{
			{Brand: "AISLPC", DisplayName: "GameConsole K36S"},
		},
	},
	{
		RealName: "r36t",
		BrandEntries: []BrandEntry{
			{Brand: "AISLPC", DisplayName: "GameConsole R36T"},
		},
	},
	{
		RealName: "r36tmax",
		BrandEntries: []BrandEntry{
			{Brand: "AISLPC", DisplayName: "GameConsole R36T MAX"},
		},
	},
	{
		RealName: "h7",
		BrandEntries: []BrandEntry{
			{Brand: "GUSGU", DisplayName: "GUSGU H7"},
		},
	},
	{
		RealName: "go2",
		BrandEntries: []BrandEntry{
			{Brand: "Lenovo", DisplayName: "Lenovo GO2"},
		},
	},
	{
		RealName: "xu10",
		BrandEntries: []BrandEntry{
			{Brand: "MagicX", DisplayName: "MagicX XU10"},
		},
	},
	{
		RealName: "g350",
		BrandEntries: []BrandEntry{
			{Brand: "Batlexp", DisplayName: "Batlexp G350"},
		},
	},
	{
		RealName: "rs16",
		BrandEntries: []BrandEntry{
			{Brand: "CoolBoy", DisplayName: "CoolBoy RS16"},
		},
	},
	{
		RealName: "k36",
		BrandEntries: []BrandEntry{
			{Brand: "Kinhank", DisplayName: "K36 Origin Panel"},
		},
	},
	{
		RealName: "rg351mp",
		BrandEntries: []BrandEntry{
			{Brand: "Anbernic", DisplayName: "RG351MP"},
		},
	},
	{
		RealName: "rg351p",
		BrandEntries: []BrandEntry{
			{Brand: "Anbernic", DisplayName: "RG351P"},
		},
	},
	{
		RealName: "rg351v-panel1",
		BrandEntries: []BrandEntry{
			{Brand: "Anbernic", DisplayName: "RG351V Panel 1"},
		},
	},
	{
		RealName: "rg351v-panel2",
		BrandEntries: []BrandEntry{
			{Brand: "Anbernic", DisplayName: "RG351V Panel 2"},
		},
	},
	{
		RealName: "rp1",
		BrandEntries: []BrandEntry{
			{Brand: "RetroBox", DisplayName: "RetroBox P1"},
		},
	},
	{
		RealName: "rgb10",
		BrandEntries: []BrandEntry{
			{Brand: "Powkiddy", DisplayName: "Powkiddy RGB10"},
		},
	},
	{
		RealName: "rgbv10",
		BrandEntries: []BrandEntry{
			{Brand: "Powkiddy", DisplayName: "Powkiddy RGBV10"},
		},
	},
	{
		RealName: "rgb10x",
		BrandEntries: []BrandEntry{
			{Brand: "Powkiddy", DisplayName: "Powkiddy RGB10X"},
		},
	},
	{
		RealName: "rgb10max1",
		BrandEntries: []BrandEntry{
			{Brand: "Powkiddy", DisplayName: "Powkiddy RGB10Max1"},
		},
	},
	{
		RealName: "rgb10max2",
		BrandEntries: []BrandEntry{
			{Brand: "Powkiddy", DisplayName: "Powkiddy RGB10Max2"},
		},
	},
	{
		RealName: "rgb20s",
		BrandEntries: []BrandEntry{
			{Brand: "Powkiddy", DisplayName: "Powkiddy RGB20S"},
		},
	},
	{
		RealName: "r36s-type1-panel1-with-amp",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 1 With Amplifier"},
		},
	},
	{
		RealName: "r36s-type1-panel1",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 1 Without Amplifier"},
		},
	},
	{
		RealName: "r36s-type1-panel1-invert",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 1 Without Amplifier And Invert Right Joystick"},
		},
	},
	{
		RealName: "r36s-type1-panel2",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 2"},
		},
	},
	{
		RealName: "r36s-type1-panel3",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 3"},
		},
	},
	{
		RealName: "r36s-type1-panel4",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 4"},
		},
	},
	{
		RealName: "r36s-type1-panel5",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 5"},
		},
	},
	{
		RealName: "r36s-type1-panel5-invert",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 5 Invert Right Joystick"},
		},
	},
	{
		RealName: "r36s-type1-panel6",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 6"},
		},
	},
	{
		RealName: "r36s-type1-panel7",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 1 Panel 7"},
		},
	},
	{
		RealName: "r36s-type2-panel1-with-amp",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 2 Panel 1 With Amplifier"},
		},
	},
	{
		RealName: "r36s-type2-panel1",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 2 Panel 1 Without Amplifier"},
		},
	},
	{
		RealName: "r36s-type2-panel1-rk809",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 2 Panel 1 Without Amplifier With RK809 PMIC"},
		},
	},
	{
		RealName: "r36s-type2-panel2",
		BrandEntries: []BrandEntry{
			{Brand: "Clone R36s", DisplayName: "Clone Type 2 Panel 2"},
		},
	},
	{
		RealName: "r46h",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R46H"},
		},
	},
	{
		RealName: "r40xxpromax",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R40XX ProMax"},
		},
	},
	{
		RealName: "r40xx",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R40XX"},
		},
	},
	{
		RealName: "r36hpromax",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36H ProMax"},
		},
	},
	{
		RealName: "r45h",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R45H"},
		},
	},
	{
		RealName: "r36splus",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36sPlus"},
		},
	},
	{
		RealName: "r33s",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R33s"},
		},
	},
	{
		RealName: "r36s-panel0",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36s Panel 0"},
		},
	},
	{
		RealName: "r36s-panel1",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36s Panel 1"},
		},
	},
	{
		RealName: "r36s-panel2",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36s Panel 2"},
		},
	},
	{
		RealName: "r36s-panel3",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36s Panel 3"},
		},
	},
	{
		RealName: "r36s-panel4-type1",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36s Panel 4 Type 1"},
		},
	},
	{
		RealName: "r36s-panel4-type2",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36s Panel 4 Type 2"},
		},
	},
	{
		RealName: "r36s-v21",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36s v21 Rumble Fix (Risk unknown. For testing purposes only.)"},
		},
	},
	{
		RealName: "r36xx",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36XX"},
		},
	},
	{
		RealName: "o30s",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole O30S"},
		},
	},
	{
		RealName: "r36h",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R36H"},
		},
	},
	{
		RealName: "r50s",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R50S"},
		},
	},
	{
		RealName: "r50h",
		BrandEntries: []BrandEntry{
			{Brand: "GameConsole", DisplayName: "GameConsole R50H"},
		},
	},
	{
		RealName: "r36s-sauce-panel1",
		BrandEntries: []BrandEntry{
			{Brand: "SoySauce R36s", DisplayName: "Soy Sauce Panel 1"},
		},
	},
	{
		RealName: "r36s-sauce-panel2",
		BrandEntries: []BrandEntry{
			{Brand: "SoySauce R36s", DisplayName: "Soy Sauce Panel 2"},
		},
	},
	{
		RealName: "r36s-sauce-panel3",
		BrandEntries: []BrandEntry{
			{Brand: "SoySauce R36s", DisplayName: "Soy Sauce Panel 3"},
		},
	},
	{
		RealName: "r36s-sauce-panel4",
		BrandEntries: []BrandEntry{
			{Brand: "SoySauce R36s", DisplayName: "Soy Sauce Panel 4"},
		},
	},
	{
		RealName: "r36s-sauce-panel5",
		BrandEntries: []BrandEntry{
			{Brand: "SoySauce R36s", DisplayName: "Soy Sauce Panel 5 [TEST]"},
		},
	},
	{
		RealName: "dr28s",
		BrandEntries: []BrandEntry{
			{Brand: "Diium(SZDiiER)", DisplayName: "Diium Dr28s"},
		},
	},
	{
		RealName: "d007",
		BrandEntries: []BrandEntry{
			{Brand: "Diium(SZDiiER)", DisplayName: "SZDiiER D007(Plus)"},
		},
	},
	{
		RealName: "mymini",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan Mymini"},
		},
	},
	{
		RealName: "mini40",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan Mini40"},
		},
	},
	{
		RealName: "r36max-type1",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan R36Max Type 1"},
		},
	},
	{
		RealName: "r36max-type2",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan R36Max Type 2"},
		},
	},
	{
		RealName: "r36max-type3",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan R36Max Type 3[thanks Pandryl]"},
		},
	},
	{
		RealName: "r36pro",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan R36Pro"},
		},
	},
	{
		RealName: "xf35h",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan XF35H"},
		},
	},
	{
		RealName: "rf35h",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan RF35H"},
		},
	},
	{
		RealName: "xf40h",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan XF40H"},
		},
	},
	{
		RealName: "rf40h",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan RF40H"},
		},
	},
	{
		RealName: "dc35v",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan DC35V"},
		},
	},
	{
		RealName: "dc40v",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan DC40V"},
		},
	},
	{
		RealName: "xf40v",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan XF40V"},
		},
	},
	{
		RealName: "xf28",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan XF28"},
		},
	},
	{
		RealName: "r36max2",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan R36Max2"},
		},
	},
	{
		RealName: "xf45v",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan XF45V"},
		},
	},
	{
		RealName: "dc45v",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan DC45V"},
		},
	},
	{
		RealName: "rf45v",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan RF45V"},
		},
	},
	{
		RealName: "rf45h",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan RF45H"},
		},
	},
	{
		RealName: "rf55h",
		BrandEntries: []BrandEntry{
			{Brand: "XiFan HandHelds", DisplayName: "XiFan RF55H"},
		},
	},
	{
		RealName: "hg36",
		BrandEntries: []BrandEntry{
			{Brand: "Other", DisplayName: "GameConsole HG36 (HG3506)"},
		},
	},
	{
		RealName: "rx6h",
		BrandEntries: []BrandEntry{
			{Brand: "Other", DisplayName: "GameConsole RX6H"},
		},
	},
	{
		RealName: "xgb36",
		BrandEntries: []BrandEntry{
			{Brand: "Other", DisplayName: "GameConsole XGB36 (G26)"},
		},
	},
	{
		RealName: "t16max",
		BrandEntries: []BrandEntry{
			{Brand: "Other", DisplayName: "GameConsole T16MAX"},
		},
	},
	{
		RealName: "u8-panel1",
		BrandEntries: []BrandEntry{
			{Brand: "Other", DisplayName: "GameConsole U8 Panel 1"},
		},
	},
	{
		RealName: "u8-panel2",
		BrandEntries: []BrandEntry{
			{Brand: "Other", DisplayName: "GameConsole U8 Panel 2"},
		},
	},
	{
		RealName: "rg36",
		BrandEntries: []BrandEntry{
			{Brand: "Other", DisplayName: "GameConsole RG36"},
		},
	},
	{
		RealName: "rg36pro",
		BrandEntries: []BrandEntry{
			{Brand: "Other", DisplayName: "GameConsole RG36Pro"},
		},
	},
	{
		RealName: "r40s",
		BrandEntries: []BrandEntry{
			{Brand: "Other", DisplayName: "GameConsole R40S (RK3326 Without L2/R2)"},
			{Brand: "Other", DisplayName: "GameConsole R39S"},
		},
	},
	{
		RealName: "pixel2s",
		Chip:     ChipRK3326S,
		BrandEntries: []BrandEntry{
			{Brand: "GKD", DisplayName: "GKD Pixel2S"},
		},
	},
	{
		RealName: "e6",
		Chip:     ChipRK3326S,
		Memory:   MemoryLPDDR3,
		BrandEntries: []BrandEntry{
			{Brand: "GameMT", DisplayName: "GameMT E6"},
		},
	},
}

// Brands lists all available brands in order.
var Brands = []string{
	"YMC",
	"UDT",
	"GUSGU",
	"AISLPC",
	"Lenovo",
	"MagicX",
	"Batlexp",
	"CoolBoy",
	"Kinhank",
	"Anbernic",
	"RetroBox",
	"Powkiddy",
	"Clone R36s",
	"GameConsole",
	"SoySauce R36s",
	"Diium(SZDiiER)",
	"XiFan HandHelds",
	"GKD",
	"GameMT",
	"Other",
}
