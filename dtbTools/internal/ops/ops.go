package ops

import (
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strings"

	"arkos4clone/dtbtools/internal/console"
	"arkos4clone/dtbtools/internal/i18n"
	"arkos4clone/dtbtools/internal/ui"
)

// CleanTargetDirectory removes old dtb/ini/bmp files from the target directory.
func CleanTargetDirectory(lang *i18n.Language, baseDir string) error {
	cleanup := &lang.Cleanup

	ui.Println("")
	ui.Println(ui.ColorWrap(cleanup.CleanTargetDir, ui.StyleCyan))

	patterns := []string{"*.dtb", "*.ini", "*.orig", "*.tony", ".cn"}
	for _, pat := range patterns {
		matches, err := filepath.Glob(filepath.Join(baseDir, pat))
		if err != nil {
			return err
		}
		for _, f := range matches {
			ui.Printf(cleanup.DeleteFileFmt, f)
			if err := os.Remove(f); err != nil {
				ui.Printf(cleanup.DeletionFailedFmt, f, err)
			}
		}
	}

	bmpPath := filepath.Join(baseDir, "BMPs")
	if _, err := os.Stat(bmpPath); err == nil {
		ui.Printf(cleanup.DeleteDirectoryFmt, bmpPath)
		if err := os.RemoveAll(bmpPath); err != nil {
			ui.Printf(cleanup.DirDeletionFailedFmt, bmpPath, err)
		}
	}
	// U-Boot reads its boot menu from extlinux/extlinux.conf
	if err := os.RemoveAll(filepath.Join(baseDir, extlinuxDirName)); err != nil {
		return err
	}
	return nil
}

// CopyFile copies a single file from src to dst.
func CopyFile(src, dst string) error {
	in, err := os.Open(src)
	if err != nil {
		return err
	}
	defer in.Close()

	if err := os.MkdirAll(filepath.Dir(dst), 0o755); err != nil {
		return err
	}

	out, err := os.OpenFile(dst, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0o644)
	if err != nil {
		return err
	}
	defer out.Close()

	buf := make([]byte, 32*1024)
	if _, err := io.CopyBuffer(out, in, buf); err != nil {
		return err
	}
	return nil
}

// OverclockConfig holds selected overclocking values.
type OverclockConfig struct {
	CPU     FreqSelection
	GPU     FreqSelection
	DDR     FreqSelection
	Voltage bool
}

// FreqSelection holds max and boot frequencies.
type FreqSelection struct {
	MaxFreq  int
	BootFreq int
}

// FreqOption represents a selectable frequency.
type FreqOption struct {
	Value int
}

var cpuFreqOptions = []FreqOption{
	{408}, {600}, {816}, {1008}, {1200}, {1248}, {1296},
	{1368}, {1416}, {1440}, {1464}, {1488}, {1512}, {1608},
}

var gpuFreqOptions = []FreqOption{
	{200}, {300}, {400}, {480}, {520}, {600}, {650},
}

var ddrFreqOptions = []FreqOption{
	{194}, {328}, {450}, {528}, {666}, {786}, {924}, {1040},
}

// Kernel is one of the kernels the OS ships, one entry of the menu each.
type Kernel struct {
	Line    string // Kernel44 or Kernel510: what is special to the 5.10 kernel
	Release string // Shared directory name under consoles/kernel and consoles/dtb
}

// The two lines of kernels. The 5.10 kernel has its own OPPs and overlays.
const (
	Kernel44  = "4.4"
	Kernel510 = "5.10"
)

// Kernels are listed in menu order.
var Kernels = []Kernel{
	{Line: Kernel44, Release: "4.4.189"},
	{Line: Kernel510, Release: "5.10.252"},
}

// GPU and DDR options of the 5.10 kernel are its OPPs: the kernel removes
// every OPP above max_gpufreq/max_ddrfreq, so a value between two OPPs would
// run at the lower one.
var gpuFreqOptions510 = []FreqOption{
	{200}, {300}, {400}, {480}, {520}, {600},
}

var ddrFreqOptions510 = []FreqOption{
	{194}, {328}, {450}, {666}, {786}, {924}, {1032},
}

// PX30S only changes between the rates U-Boot trained it on, and those are
// the ones of its DRAM type: the LPDDR4 set (Pixel2S) or the LPDDR3 set.
var ddrFreqOptions3326S = []FreqOption{
	{192}, {786}, {1056}, {1440},
}

var ddrFreqOptions3326SLPDDR3 = []FreqOption{
	{194}, {328}, {666},
}

// PX30S OPPs: CPU tops out at 1512 MHz, GPU gains a 600 MHz OC point.
var cpuFreqOptions3326S = []FreqOption{
	{408}, {600}, {816}, {1008}, {1200}, {1248}, {1296}, {1416}, {1512},
}

var gpuFreqOptions3326S = []FreqOption{
	{200}, {300}, {400}, {480}, {520}, {600},
}

// SelectKernel asks the user which kernel to boot: one entry of the menu for
// each kernel, in the order of Kernels.
func SelectKernel(lang *i18n.Language) (Kernel, error) {
	ui.ClearScreen()
	ui.Println("")
	ui.BoxHeader(lang.Menu3.SelectKernel)
	for i, kernel := range Kernels {
		ui.Printf("%d. %s\n", i+1, kernel.Release)
	}

	for {
		choice, err := ui.ReadIntChoice(lang, lang.Common.SelectNumber)
		if err != nil {
			return Kernel{}, err
		}
		if choice >= 1 && choice <= len(Kernels) {
			return Kernels[choice-1], nil
		}
		ui.Println(ui.ColorWrap(lang.Common.InvalidSelection, ui.StyleRed))
	}
}

// SelectFrequency renders a frequency selection menu.
func SelectFrequency(lang *i18n.Language, label string, options []FreqOption, defaultVal int, defaultLabels map[int]string, extremeFreq int) (int, error) {
	for {
		ui.ClearScreen()
		ui.Println("")
		ui.Println(ui.ColorWrap(label, ui.StyleBoldGreen))
		for i, opt := range options {
			prefix := fmt.Sprintf("  %d. %d MHz", i+1, opt.Value)
			if lbl, ok := defaultLabels[opt.Value]; ok {
				ui.Printf("%s %s\n", prefix, ui.ColorWrap("("+lbl+")", ui.StyleBoldCyan))
			} else if opt.Value == defaultVal {
				ui.Printf("%s %s\n", prefix, ui.ColorWrap("(Default)", ui.StyleBoldCyan))
			} else if extremeFreq > 0 && opt.Value == extremeFreq {
				ui.Println(ui.ColorWrap(prefix, ui.StyleBoldDeepRed))
			} else if opt.Value > defaultVal {
				ui.Println(ui.ColorWrap(prefix, ui.StyleRed))
			} else {
				ui.Println(prefix)
			}
		}
		ui.Println("")
		choice, err := ui.ReadIntChoice(lang, lang.Common.SelectNumber)
		if err != nil {
			return 0, err
		}
		if choice >= 1 && choice <= len(options) {
			return options[choice-1].Value, nil
		}
		ui.Println(ui.ColorWrap(lang.Common.InvalidSelection, ui.StyleRed))
	}
}

// SelectOverclocking runs the overclocking configuration flow. memory is
// the DRAM type of the console (console.MemoryLPDDR3 or empty).
func SelectOverclocking(lang *i18n.Language, kernel, chip, memory string) (*OverclockConfig, error) {
	ui.ClearScreen()
	ui.Println("")
	ui.BoxHeader(lang.Overclock.OverclockTitle)
	ui.Println(ui.ColorWrap(lang.Overclock.DefaultFreqNote, ui.StyleCyan))
	ui.Println(ui.ColorWrap(lang.Overclock.FreezeWarning, ui.StyleBoldRed))
	ui.Println("")
	ui.Println(ui.ColorWrap(lang.Overclock.AskOverclock, ui.StyleBoldGreen))
	ui.Println("  1. Yes")
	ui.Println("  2. No")

	choice, err := ui.ReadIntChoice(lang, lang.Common.SelectNumber)
	if err != nil {
		return nil, err
	}
	if choice != 1 {
		return nil, nil
	}

	ui.ClearScreen()
	ui.Println("")
	ui.BoxHeader(lang.Overclock.OCWarning)
	ui.Println("")
	ui.Println(ui.ColorWrap(lang.Overclock.FreezeWarning, ui.StyleBoldRed))
	ui.Println("")
	ui.WaitEnter(lang.Common.PressEnterToContinue)

	cfg := &OverclockConfig{
		CPU: FreqSelection{MaxFreq: 1296, BootFreq: 1296},
		GPU: FreqSelection{MaxFreq: 520, BootFreq: 520},
		DDR: FreqSelection{MaxFreq: 666, BootFreq: 666},
	}
	ddrSet, ddrMax := ddrFreqOptions3326S, 1440
	if memory == console.MemoryLPDDR3 {
		ddrSet, ddrMax = ddrFreqOptions3326SLPDDR3, 666
	}
	if chip == console.ChipRK3326S {
		cfg.DDR = FreqSelection{MaxFreq: ddrMax, BootFreq: ddrMax}
	}

	ddrLabels := map[int]string{666: lang.Overclock.DDRCloneDefault, 786: lang.Overclock.DDROriginalDefault}

	cpuOptions, cpuExtreme := cpuFreqOptions, 1608
	if chip == console.ChipRK3326S {
		cpuOptions, cpuExtreme = cpuFreqOptions3326S, 1512
	}

	cpuMax, err := SelectFrequency(lang, lang.Overclock.ConfigCPU+" - "+lang.Overclock.MaxFreqLabel, cpuOptions, 1296, nil, cpuExtreme)
	if err != nil {
		return nil, err
	}
	cfg.CPU.MaxFreq = cpuMax

	cpuBoot, err := SelectFrequency(lang, lang.Overclock.ConfigCPU+" - "+lang.Overclock.BootFreqLabel, filterFreqOptions(cpuOptions, cpuMax), 1296, nil, cpuExtreme)
	if err != nil {
		return nil, err
	}
	cfg.CPU.BootFreq = cpuBoot

	gpuOptions, gpuExtreme := gpuFreqOptions, 650
	ddrOptions, ddrExtreme := ddrFreqOptions, 1040
	ddrDefault := 666
	if kernel == Kernel510 {
		gpuOptions, gpuExtreme = gpuFreqOptions510, 600
		ddrOptions, ddrExtreme = ddrFreqOptions510, 1032
	}
	if chip == console.ChipRK3326S {
		/* PX30S keeps the FSP set trained by U-Boot */
		gpuOptions, gpuExtreme = gpuFreqOptions3326S, 600
		ddrOptions = ddrSet
		ddrExtreme = ddrMax
		ddrDefault = ddrMax
		ddrLabels = nil
	}

	gpuFreq, err := SelectFrequency(lang, lang.Overclock.ConfigGPU, gpuOptions, 520, nil, gpuExtreme)
	if err != nil {
		return nil, err
	}
	cfg.GPU.MaxFreq = gpuFreq
	cfg.GPU.BootFreq = gpuFreq

	ui.Println(ui.ColorWrap(lang.Overclock.GPUDDRFreezeTip, ui.StyleBoldRed))

	ddrFreq, err := SelectFrequency(lang, lang.Overclock.ConfigDDR, ddrOptions, ddrDefault, ddrLabels, ddrExtreme)
	if err != nil {
		return nil, err
	}
	cfg.DDR.MaxFreq = ddrFreq
	cfg.DDR.BootFreq = ddrFreq

	/* PX30S OPP tables already carry the required voltages */
	if chip != console.ChipRK3326S {
		voltage, err := SelectVoltage(lang)
		if err != nil {
			return nil, err
		}
		cfg.Voltage = voltage
	}

	return cfg, nil
}

func filterFreqOptions(options []FreqOption, maxVal int) []FreqOption {
	var filtered []FreqOption
	for _, opt := range options {
		if opt.Value <= maxVal {
			filtered = append(filtered, opt)
		}
	}
	return filtered
}

// SelectVoltage runs the voltage increase confirmation flow.
func SelectVoltage(lang *i18n.Language) (bool, error) {
	ui.ClearScreen()
	ui.Println("")
	ui.BoxHeader(lang.Overclock.VoltageTitle)
	ui.Println(ui.ColorWrap(lang.Overclock.VoltageWarning, ui.StyleBoldRed))
	ui.Println("")
	ui.Println(ui.ColorWrap(lang.Overclock.AskVoltage, ui.StyleBoldGreen))
	ui.Println("  1. Yes")
	ui.Println("  2. No")

	choice, err := ui.ReadIntChoice(lang, lang.Common.SelectNumber)
	if err != nil {
		return false, err
	}
	if choice != 1 {
		ui.Println(ui.ColorWrap(lang.Overclock.VoltageSkipped, ui.StyleCyan))
		return false, nil
	}

	ui.ClearScreen()
	ui.Println("")
	ui.BoxHeader(lang.Overclock.VoltageWarning)
	ui.Println("")
	ui.Println(ui.ColorWrap(lang.Overclock.VoltageConfirmPrompt, ui.StyleBoldGreen))
	ui.Println(ui.ColorWrap(lang.Overclock.VoltageConfirmText, ui.StyleBoldCyan))
	ui.Println("")

	resp, err := ui.Prompt(lang.Overclock.VoltageInputPrompt)
	if err != nil {
		return false, err
	}

	if strings.TrimSpace(strings.ToLower(resp)) != strings.ToLower(lang.Overclock.VoltageConfirmText) {
		ui.Println(ui.ColorWrap(lang.Overclock.VoltageWrongInput, ui.StyleRed))
		return false, nil
	}

	ui.Println(ui.ColorWrap(lang.Overclock.VoltageApplied, ui.StyleBoldGreen))
	return true, nil
}

const (
	extlinuxDirName  = "extlinux"
	extlinuxConfName = "extlinux.conf"
	voltageOverlay   = "consoles/dtb/4.4.189/dtbo/rk3326-oc-voltage.dtbo"
	voltageOverlay51 = "consoles/dtb/5.10.252/dtbo/rk3326-oc-voltage.dtbo"
)

var (
	extlinuxArgsRe = regexp.MustCompile(`(?im)^([ \t]*append[ \t]+)([^\r\n]*)$`)
	freqArgsRe     = regexp.MustCompile(`(?:\s+(?:max_cpufreq|boot_cpufreq|max_gpufreq|boot_gpufreq|max_ddrfreq|boot_ddrfreq)=\d+)+$`)
)

// ApplyOverclockingToExtlinux writes the overclocking parameters into
// extlinux/extlinux.conf, the file U-Boot boots: the frequencies at the end
// of its "append" line and, with the voltage overlay, an "fdtoverlays" line
// after its "fdt" line; U-Boot applies the overlay to the DTB before it
// starts the kernel. The keywords are taken in any case, as U-Boot does.
func ApplyOverclockingToExtlinux(baseDir string, oc *OverclockConfig, kernel string) error {
	path := filepath.Join(baseDir, extlinuxDirName, extlinuxConfName)
	data, err := os.ReadFile(path)
	if err != nil {
		return err
	}

	loc := extlinuxArgsRe.FindSubmatchIndex(data)
	if loc == nil {
		return fmt.Errorf("no append line in %s", path)
	}
	ocArgs := fmt.Sprintf("max_cpufreq=%d boot_cpufreq=%d max_gpufreq=%d max_ddrfreq=%d",
		oc.CPU.MaxFreq, oc.CPU.BootFreq, oc.GPU.MaxFreq, oc.DDR.MaxFreq)
	args := freqArgsRe.ReplaceAllString(string(data[loc[4]:loc[5]]), "") + " " + ocArgs
	content := string(data[:loc[4]]) + args + string(data[loc[5]:])

	if oc.Voltage {
		overlay := "/" + voltageOverlay
		if kernel == Kernel510 {
			overlay = "/" + voltageOverlay51
		}
		lines := strings.Split(content, "\n")
		lineOf := func(prefix string) int {
			for i, line := range lines {
				if strings.HasPrefix(strings.ToLower(strings.TrimSpace(line)), prefix) {
					return i
				}
			}
			return -1
		}
		if i := lineOf("fdtoverlays"); i >= 0 {
			if !strings.Contains(" "+lines[i]+" ", " "+overlay+" ") {
				lines[i] += " " + overlay
			}
		} else if i := lineOf("fdt "); i >= 0 {
			lines = append(lines[:i+1], append([]string{"  FDTOVERLAYS " + overlay}, lines[i+1:]...)...)
		} else if i := lineOf("devicetree "); i >= 0 {
			lines = append(lines[:i+1], append([]string{"  FDTOVERLAYS " + overlay}, lines[i+1:]...)...)
		} else {
			return fmt.Errorf("no fdt line in %s", path)
		}
		content = strings.Join(lines, "\n")
	}

	return os.WriteFile(path, []byte(content), 0644)
}

var fdtLineRe = regexp.MustCompile(`(?im)^([ \t]*(?:fdt|devicetree)[ \t]+)(\S+)([^\n]*)$`)

// writeExtlinuxConf writes the boot menu of a console to extlinux/extlinux.conf
// with its "fdt" line pointing at the DTB of the kernel to boot. The DTBs stay
// where they are: consoles/dtb/<release>/ holds the one of that
// kernel release (4.4.189 or 5.10.252), of the same name.
func writeExtlinuxConf(baseDir, name, release string) error {
	data, err := os.ReadFile(filepath.Join(baseDir, "consoles", "conf", name, extlinuxConfName))
	if err != nil {
		return err
	}

	loc := fdtLineRe.FindSubmatchIndex(data)
	if loc == nil {
		return fmt.Errorf("no fdt line in the boot menu of %s", name)
	}
	dtb := data[loc[4]:loc[5]]
	if i := strings.LastIndexByte(string(dtb), '/'); i >= 0 {
		dtb = dtb[i+1:]
	}
	dir := filepath.Join("consoles", "dtb", release)
	dtbPath := filepath.Join(baseDir, dir, string(dtb))
	if _, err := os.Stat(dtbPath); err != nil {
		return fmt.Errorf("%s kernel DTB not found: %s", release, dtbPath)
	}

	line := append([]byte{}, data[loc[2]:loc[3]]...)
	line = append(line, '/')
	line = append(line, filepath.ToSlash(filepath.Join(dir, string(dtb)))...)
	line = append(line, data[loc[6]:loc[7]]...)
	content := append([]byte{}, data[:loc[2]]...)
	content = append(content, line...)
	content = append(content, data[loc[1]:]...)

	confDir := filepath.Join(baseDir, extlinuxDirName)
	if err := os.MkdirAll(confDir, 0o755); err != nil {
		return err
	}
	return os.WriteFile(filepath.Join(confDir, extlinuxConfName), content, 0o644)
}

// CopySelectedConsole performs the full copy flow for a selected console.
func CopySelectedConsole(lang *i18n.Language, selected *ui.ConsoleOption, baseDir string) error {
	if selected == nil || selected.Config == nil {
		return fmt.Errorf("no console selected")
	}

	ui.Println("")
	ui.Println(ui.ColorWrap(lang.Menu3.Copying+selected.DisplayName, ui.StyleCyan))

	name := selected.Config.RealName
	srcPath := filepath.Join(baseDir, "consoles", "conf", name, extlinuxConfName)
	if _, err := os.Stat(srcPath); os.IsNotExist(err) {
		return fmt.Errorf("source file not found: %s", srcPath)
	}

	kernel, err := SelectKernel(lang)
	if err != nil {
		return fmt.Errorf("failed to select kernel: %v", err)
	}

	if err := writeExtlinuxConf(baseDir, name, kernel.Release); err != nil {
		return fmt.Errorf("failed to write the boot menu: %v", err)
	}

	kernelSrc := filepath.Join(baseDir, "consoles", "kernel", kernel.Release, "Image")
	if _, err := os.Stat(kernelSrc); err != nil {
		return fmt.Errorf("kernel Image not found: %s", kernelSrc)
	}
	ui.Printf(lang.Menu3.CopyingFmt, "kernel/"+kernel.Release+"/Image")
	if err := CopyFile(kernelSrc, filepath.Join(baseDir, "Image")); err != nil {
		return fmt.Errorf("failed to copy kernel Image: %v", err)
	}

	chip := console.ChipOf(selected.Config)
	memory := selected.Config.Memory
	ocCfg, err := SelectOverclocking(lang, kernel.Line, chip, memory)
	if err != nil {
		return fmt.Errorf("failed to select overclocking: %v", err)
	}
	if ocCfg != nil {
		ui.Println(ui.ColorWrap(lang.Overclock.ApplyOverclock, ui.StyleCyan))
		if err := ApplyOverclockingToExtlinux(baseDir, ocCfg, kernel.Line); err != nil {
			return fmt.Errorf("failed to apply overclocking: %v", err)
		}
		ui.Println(ui.ColorWrap(lang.Overclock.OverclockApplied, ui.StyleBoldGreen))
	} else {
		defaults := lang.Overclock.UsingDefaults
		/* the E6 ships 1296/520/666, which is what this one says */
		if chip == console.ChipRK3326S && memory != console.MemoryLPDDR3 &&
			lang.Overclock.UsingDefaultsPX30S != "" {
			defaults = lang.Overclock.UsingDefaultsPX30S
		}
		ui.Println(ui.ColorWrap(defaults, ui.StyleCyan))
	}

	return nil
}

// ShowSuccessFancy prints the success message.
func ShowSuccessFancy(lang *i18n.Language, consoleName string) {
	ui.Println("")
	ui.Println(ui.ColorWrap(strings.Repeat("=", 64), ui.StyleCyan))
	ui.Println(ui.ColorWrap(lang.Cleanup.OperationCompleted, ui.StyleBoldGreen))
	ui.Printf("  %s\n", ui.ColorWrap(lang.Cleanup.ModelsCopied+consoleName, ui.StyleBoldBlue))
	ui.Println(ui.ColorWrap(lang.Cleanup.Tip1, ui.StyleCyan))
	ui.Println(ui.ColorWrap(strings.Repeat("=", 64), ui.StyleCyan))

	ui.WaitEnter(lang.Common.PressEnterToContinue)
}
