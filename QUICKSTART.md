# WiFiReporter - Quick Start Guide

**Get up and running with WiFiReporter in 5 minutes!**

## Installation

### Step 1: Install Wireshark

If you don't have Wireshark 4.0+ installed:

- **Download**: https://www.wireshark.org/download.html
- **Verify**: Open Wireshark → Help → About → Check version

### Step 2: Install WiFi Reporter Plugin

Choose your platform:

#### macOS / Linux
```bash
# Download and run installer
curl -sSL https://raw.githubusercontent.com/netwho/WiFiReporter/main/installers/macos/install.sh | bash

# Or manually
mkdir -p ~/.local/lib/wireshark/plugins
cp wifi_reporter.lua ~/.local/lib/wireshark/plugins/
```

#### Windows
```powershell
# Download and run installer
iwr -useb https://raw.githubusercontent.com/netwho/WiFiReporter/main/installers/windows/install.ps1 | iex

# Or manually
md "$env:APPDATA\Wireshark\plugins"
copy wifi_reporter.lua "$env:APPDATA\Wireshark\plugins\"
```

### Step 3: Install PDF Dependencies (Optional)

**macOS:**
```bash
brew install librsvg poppler
```

**Linux (Debian/Ubuntu):**
```bash
sudo apt install librsvg2-bin poppler-utils
```

**Windows:**
- Download rsvg-convert from https://github.com/miyako/console-rsvg-convert/releases
- Download PDFtk from https://www.pdflabs.com/tools/pdftk-the-pdf-toolkit/

### Step 4: Restart Wireshark

## First Report

### 1. Load a WiFi Capture

- Use a capture with 802.11 frames and radiotap headers
- Monitor mode recommended for best results
- Test with: https://wiki.wireshark.org/SampleCaptures (search for 802.11)

### 2. Generate Report

**Via PacketReporter Menu** (if installed):
```
Tools → PacketReporter → 4. WiFi Report (A4)
```

**Or Standalone**:
```
Tools → WiFiReporter → 1. Detailed Report (A4)
```

### 3. Review Report Window

The report window shows:
- ✅ Statistics collection progress
- ✅ Report sections generated
- ✅ Total page count
- ✅ Detected PDF converters

### 4. Export and View

Click buttons in report window:
- **Export Multi-page PDF** - Creates PDF with cover page
- **Open SVG** - Quick preview in browser

Reports saved to: `~/Documents/WiFiReporter Reports/`

## Understanding the Report

### Key Sections

1. **PCAP Summary** - Basic capture info, discovered SSIDs
2. **RSSI Distribution** - Signal strength analysis (color-coded)
3. **SNR Distribution** - Signal quality analysis
4. **Channel Usage** - Which channels are busy
5. **Frame Types** - Management, Control, Data breakdown
6. **Top Airtime Talkers** - Which clients use most airtime

### RSSI Color Coding

- 🟢 **Green** (-50 dBm or better) - Excellent signal
- 🟡 **Yellow** (-70 to -60 dBm) - Fair signal  
- 🔴 **Red** (below -70 dBm) - Weak signal

### SNR Quality

- 🟢 **40+ dB** - Excellent (high throughput)
- 🟡 **15-25 dB** - Fair (may have issues)
- 🔴 **Below 15 dB** - Poor (connectivity problems)

## Common Use Cases

### Site Survey Analysis

```
Filter: wlan
Focus on: RSSI Distribution, Channel Usage
Goal: Identify coverage gaps and interference
```

### Troubleshooting Client Issues

```
Filter: wlan.addr == xx:xx:xx:xx:xx:xx
Focus on: RSSI, SNR, Retry Analysis
Goal: Identify weak clients or connection problems
```

### Deauth Attack Detection

```
Filter: wlan.fc.type_subtype == 0x000c
Focus on: Deauth/Disassoc Reasons
Goal: Identify malicious deauthentication patterns
```

### Access Point Performance

```
Filter: wlan.bssid == xx:xx:xx:xx:xx:xx
Focus on: Top Airtime Talkers, MCS Usage
Goal: Identify bandwidth hogs and PHY performance
```

## Customization

### Cover Page Branding

Edit files in `~/.wifi_reporter/`:

**Logo** (replace with your own):
```bash
cp /path/to/company-logo.png ~/.wifi_reporter/Logo.png
```

**Description** (3 lines max):
```bash
cat > ~/.wifi_reporter/wifi_reporter.txt <<EOF
Customer: Acme Corporation
Location: Building 5 - Production Floor
Analysis: Wireless Site Survey - 2.4GHz and 5GHz
EOF
```

## Troubleshooting

### Plugin Not Showing

**Check plugin location**:
```bash
# macOS/Linux
ls ~/.local/lib/wireshark/plugins/wifi_reporter.lua

# Windows
dir %APPDATA%\Wireshark\plugins\wifi_reporter.lua
```

**Fix permissions**:
```bash
chmod 644 ~/.local/lib/wireshark/plugins/wifi_reporter.lua
```

### No RSSI/SNR Data

- Capture must include radiotap headers (monitor mode)
- Check wireless adapter supports monitor mode
- Verify 802.11 packets, not just Ethernet frames

### PDF Export Fails

Install converters:
```bash
# macOS
brew install librsvg poppler

# Linux
sudo apt install librsvg2-bin poppler-utils
```

## Next Steps

- **Filters**: Learn Wireshark display filters for focused analysis
- **Integration**: Use with PacketReporter for combined network + WiFi reports
- **Automation**: Script report generation for regular monitoring

## Resources

- **Full Documentation**: [README.md](README.md)
- **Wireshark Filters**: https://wiki.wireshark.org/DisplayFilters
- **802.11 Analysis**: https://wiki.wireshark.org/WiFi
- **Sample Captures**: https://wiki.wireshark.org/SampleCaptures

---

**Questions? Issues?**
- GitHub Issues: https://github.com/netwho/WiFiReporter/issues
