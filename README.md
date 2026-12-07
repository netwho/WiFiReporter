# WiFiReporter

[![Version](https://img.shields.io/badge/version-0.1.2-blue.svg)](CHANGELOG.md)
[![Status](https://img.shields.io/badge/status-beta-orange.svg)](CHANGELOG.md)
[![License: GPL v2](https://img.shields.io/badge/License-GPL%20v2-blue.svg)](LICENSE)
[![Wireshark](https://img.shields.io/badge/Wireshark-4.0%2B%20%7C%205.0-1679A7.svg)](https://www.wireshark.org/)
[![Lua](https://img.shields.io/badge/Lua-5.2%2B-000080.svg)](https://www.lua.org/)
[![macOS](https://img.shields.io/badge/macOS-10.14%2B-000000.svg?logo=apple)](installers/macos/)
[![Linux](https://img.shields.io/badge/Linux-Ubuntu%20|%20Fedora%20|%20Arch-FCC624.svg?logo=linux&logoColor=black)](installers/linux/)
[![Windows](https://img.shields.io/badge/Windows-10%2B-0078D6.svg?logo=windows)](installers/windows/)

A Wireshark plugin for generating comprehensive WiFi/802.11 wireless network analysis reports with visualizations and PDF export.

> **⚠️ Beta Status**: This is version 0.1.1, a beta release. While functional, the software is not yet production-ready. Please report any issues you encounter.
>
> **⚠️ Important**: This plugin requires external tools for SVG and PDF handling. Please review the [installer documentation](installers/) before installation to ensure all dependencies are available.
>
> **✨ PacketReporter Integration**: WiFiReporter can be used standalone or integrates seamlessly with PacketReporter as menu items 4-5.

## ✨ Features

- 📊 **Comprehensive WiFi Analysis** - PHY/RF Health, MAC/DLC Reliability, Authentication/Association
- 📈 **Rich Visualizations** - Bar charts, pie charts with signal quality color coding
- 📡 **RF Analytics** - RSSI distribution, SNR analysis, channel usage, data rates
- 🔐 **Security Insights** - Deauth/Disassoc analysis, authentication tracking, EAPOL frames
- 📊 **Client Analytics** - Weak client detection, airtime talkers, retry analysis
- 📄 **Multi-page PDF Export** - A4 and Legal paper sizes with cover page
- 🎯 **Filter Support** - Works seamlessly with Wireshark display filters
- 🚀 **Wireshark Integrated** - Pure Lua implementation running directly from Wireshark
- 💾 **Auto-save Reports** - Automatically saves to ~/Documents/WiFiReporter Reports/
- ⚡ **Fast Performance** - Efficient packet processing with Wireshark Listener API
- 🔍 **Deep 802.11 Analysis** - Frame types, PHY modes (Legacy/HT/VHT), MCS analysis

## 📸 Screenshots

### WiFiReporter Menu

Access the plugin from the Wireshark menu:
```
Tools → PacketReporter → WiFi Report (A4)
```

![WiFiReporter Sample Report](examples/WiFiReporter-Sample.png)

*Example of generated report with comprehensive wireless analysis and visualizations*

## 🚀 Quick Start

### Installation

#### macOS
```bash
curl -sSL https://raw.githubusercontent.com/netwho/WiFiReporter/main/installers/macos/install.sh | bash
```

#### Linux
```bash
curl -sSL https://raw.githubusercontent.com/netwho/WiFiReporter/main/installers/linux/install.sh | bash
```

#### Windows
```powershell
iwr -useb https://raw.githubusercontent.com/netwho/WiFiReporter/main/installers/windows/install.ps1 | iex
```

#### Manual Install (All Platforms)
```bash
git clone https://github.com/netwho/WiFiReporter.git
cd WiFiReporter

# macOS/Linux
./installers/macos/install.sh  # or ./installers/linux/install.sh

# Windows (PowerShell)
.\installers\windows\install.ps1
```

### Usage

1. **Load a WiFi capture** in Wireshark (802.11 packets with radiotap headers)
2. **Apply filter** (optional): `wlan`
3. **Generate report**: Tools → WiFi Report (A4) or Tools → PacketReporter → WiFi Report (A4)
4. **Export PDF**: Click "Export Multi-page PDF" button
5. **View SVG**: Click "Open SVG" for quick preview
6. **View report**: PDF opens automatically in ~/Documents/WiFiReporter Reports/

See [QUICKSTART.md](QUICKSTART.md) for detailed guide.

## 🎨 Cover Page Customization

Detailed reports (A4 and Legal) include a professional cover page with:
- Your company/organization logo
- Custom 3-line description
- Table of contents with page numbers
- Timestamp

**Customize your reports** by editing files in `~/.wifi_reporter/`:

```bash
# Edit the description (3 lines max)
vi ~/.wifi_reporter/wifi_reporter.txt

# Replace the logo with your own
cp /path/to/your/logo.png ~/.wifi_reporter/Logo.png
```

**Example description format:**
```
Customer: Acme Corporation
Location: Building 5 - Production Floor
Analysis: Wireless Site Survey - 2.4GHz and 5GHz
```

## 📋 Report Sections

### Comprehensive WiFi Analysis Report

1. **PCAP Summary** - Capture duration, packet count, discovered SSIDs
2. **Top 10 MAC Addresses by Frames** - Most active wireless devices (with AP identification)
3. **RSSI Distribution by Frames** - Signal strength analysis with color-coded quality indicators
   - Excellent: ≥-50 dBm (green)
   - Good: -60 to -50 dBm (light green)
   - Fair: -70 to -60 dBm (yellow/amber)
   - Weak: <-70 dBm (red)
4. **SNR Distribution by Frames** - Signal-to-noise ratio analysis
   - Excellent: ≥40 dB (green)
   - Good: 25-40 dB (light green)
   - Fair: 15-25 dB (yellow/amber)
   - Poor: <15 dB (red)
5. **Channel Usage** - 2.4GHz, 5GHz, and 6GHz channel distribution
6. **MCS Usage (802.11n/ac)** - Modulation and Coding Scheme analysis
   - HT MCS (802.11n)
   - VHT MCS (802.11ac)
7. **Frame Type Distribution** - Management, Control, Data frames
   - 7.1 Top 10 802.11 Message Types (detailed breakdown)
8. **Deauth/Disassoc Reasons** - Disconnection analysis with reason codes
9. **Retry Analysis** - Frame retransmission statistics
10. **Top Airtime Talkers** - Estimated transmission time per client

## 📚 Documentation

- **[QUICKSTART.md](QUICKSTART.md)** - 5-minute getting started guide
- **[CHANGELOG.md](CHANGELOG.md)** - Version history
- **[installers/](installers/)** - Platform-specific installation guides

## 🛠️ Requirements

### Required
- Wireshark 4.0 or later (includes Lua 5.2+)
- WiFi captures with radiotap headers (monitor mode recommended)

### Optional (for PDF export)

**SVG to PDF Converter:**
- `rsvg-convert` (recommended) or `inkscape` or `imagemagick`

**PDF Page Combiner:**
- `pdfunite` (recommended for macOS/Linux) or `pdftk` (recommended for Windows)

**Installation:**

**macOS:**
```bash
brew install librsvg poppler
```

**Linux (Debian/Ubuntu):**
```bash
sudo apt install librsvg2-bin poppler-utils
```

**Windows:**
- See [Windows Quick Install Manual](installers/windows/) for detailed installation instructions

## 🎯 Use Cases

### WiFi Site Survey Analysis
```bash
# Analyze signal coverage
Filter: wlan.fc.type == 0  # Management frames only
Report: WiFi Report (A4) → Check RSSI Distribution & Channel Usage
```

### Client Connection Issues
```bash
# Investigate weak clients
Filter: wlan
Report: WiFi Report (A4) → Review RSSI, SNR, and Retry Analysis
```

### Deauth Attack Detection
```bash
# Examine deauthentication patterns
Filter: wlan.fc.type_subtype == 0x000c  # Deauth frames
Report: WiFi Report (A4) → Check Deauth/Disassoc Reasons
```

### Access Point Performance
```bash
# Monitor AP airtime usage
Filter: wlan
Report: WiFi Report (A4) → Review Top Airtime Talkers
```

## ⚙️ Technical Details

- **Language**: Pure Lua 5.2+
- **Lines of Code**: ~1,800
- **Data Collection**: Wireshark Listener API (taps)
- **Chart Format**: SVG (Scalable Vector Graphics)
- **PDF Engine**: Multi-converter support (rsvg/inkscape/imagemagick)
- **Performance**: Linear scaling with packet count
- **802.11 Standards**: Supports Legacy, 802.11n (HT), 802.11ac (VHT), 802.11ax detection

## 🎨 Custom Reports & Vector Graphics

All visualizations are generated as **SVG (Scalable Vector Graphics)**, providing:

- 📄 **Custom Documentation** - Import charts into your own reports
- 🖼️ **Publication Quality** - Scale to any size without quality loss
- ✏️ **Easy Editing** - Modify in vector editors (Inkscape, Adobe Illustrator)
- 📊 **Professional Reports** - Combine multiple charts in your preferred layout

**SVG Files Location**: `~/Documents/WiFiReporter Reports/` (alongside PDF reports)

**Use Cases**:
- Wireless site surveys
- Network troubleshooting documentation
- RF coverage analysis
- Security audit reports
- Compliance documentation

## 🐛 Troubleshooting

### Plugin Not Appearing in Menu

**Check:**
1. File in correct plugins directory (Help → About → Folders)
2. File has `.lua` extension
3. File has read permissions (644)
4. Wireshark restarted after installation

**Fix:**
```bash
# Verify location
ls ~/.local/lib/wireshark/plugins/wifi_reporter.lua

# Fix permissions
chmod 644 ~/.local/lib/wireshark/plugins/wifi_reporter.lua
```

### PDF Export Issues
**Problem**: "PDF export not available" message

**Solution**: Install a converter:
```bash
# macOS
brew install librsvg poppler

# Linux
sudo apt install librsvg2-bin poppler-utils
```

### No RSSI/SNR Data
**Problem**: RSSI and SNR sections show "No data available"

**Solution**: 
- Ensure capture includes radiotap headers (monitor mode)
- Check that your wireless adapter supports monitor mode
- Verify capture was done on WiFi interface, not Ethernet

### Report Errors
- Check Wireshark console for Lua errors
- Verify plugin permissions
- Test with small capture files first
- Ensure WiFi packets have proper 802.11 and radiotap layers

## 📝 License

GNU General Public License v2 - see [LICENSE](LICENSE) file for details.

This program is free software; you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation; either version 2 of the License, or (at your option) any later version.

## ❤️ Acknowledgments

- Wireshark development team for excellent Lua API
- 802.11 dissector developers
- Wireless network analysis community
- PacketReporter project for reporting framework

## 💬 Support & Contact

- 🐛 **Issues**: [GitHub Issues](https://github.com/netwho/WiFiReporter/issues)
- 📚 **Documentation**: See docs in this repository
- ✨ **Contributing**: Submit pull requests or issues

---

**Built with ❤️ for the wireless network analysis community**
