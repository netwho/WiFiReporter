# WiFiReporter - Platform Installers

This directory contains platform-specific installers for the WiFiReporter plugin. Each installer includes prerequisite checking, automatic installation, and detailed requirements documentation.

## Quick Start

Choose your operating system and run the appropriate installer:

### macOS
```bash
cd installers/macos
./install.sh
```

### Linux
```bash
cd installers/linux
./install.sh
```

### Windows
```powershell
cd installers\windows
powershell -ExecutionPolicy Bypass -File install.ps1
```

## Directory Structure

```
installers/
├── README.md              # This file
├── macos/                 # macOS installer
│   ├── install.sh        # Installation script (Bash)
│   └── wifi_reporter.lua
├── linux/                 # Linux installer
│   ├── install.sh        # Installation script (Bash)
│   └── wifi_reporter.lua
└── windows/               # Windows installer
    ├── install.ps1       # Installation script (PowerShell)
    └── wifi_reporter.lua
```

## What the Installers Do

All installers perform the following tasks:

1. ✅ **Check Prerequisites**
   - Verify Wireshark 4.0+ is installed
   - Check for PDF export dependencies
   - Report version information

2. 📦 **Install Plugin**
   - Create plugin directory if needed
   - Copy `wifi_reporter.lua` to correct location
   - Set appropriate file permissions

3. 🎨 **Setup Configuration**
   - Create `~/.wifi_reporter/` directory
   - Copy default logo and description files
   - Prepare cover page customization

4. 🔍 **Dependency Check**
   - Detect SVG converters (rsvg-convert, Inkscape, ImageMagick)
   - Detect PDF combiners (pdfunite, pdftk)
   - Provide installation commands for missing tools

5. 📝 **Post-Installation**
   - Display next steps
   - Show plugin location
   - Link to documentation

## Platform-Specific Details

### macOS

**Installer**: `macos/install.sh`  
**Plugin Directory**: `~/.local/lib/wireshark/plugins/`

**Prerequisites**:
- Wireshark 4.0+
- Optional: Homebrew, librsvg, poppler

**Installation**:
```bash
cd installers/macos
chmod +x install.sh
./install.sh
```

**After Installation**:
```bash
# Install optional dependencies
brew install librsvg poppler
```

---

### Linux

**Installer**: `linux/install.sh`  
**Plugin Directory**: `~/.local/lib/wireshark/plugins/`

**Prerequisites**:
- Wireshark 4.0+
- User in `wireshark` group (for packet capture)
- Optional: librsvg2-bin, poppler-utils

**Installation**:
```bash
cd installers/linux
chmod +x install.sh
./install.sh
```

**After Installation**:
```bash
# Debian/Ubuntu
sudo apt install librsvg2-bin poppler-utils
sudo usermod -aG wireshark $USER
# Log out and back in

# Fedora
sudo dnf install librsvg2-tools poppler-utils
sudo usermod -aG wireshark $USER
# Log out and back in
```

---

### Windows

**Installer**: `windows/install.ps1`  
**Plugin Directory**: `%APPDATA%\Wireshark\plugins\`

**Prerequisites**:
- Wireshark 4.0+ with Npcap
- Optional (for PDF export): console-rsvg-convert, PDFtk

**Installation**:
```powershell
cd installers\windows
powershell -ExecutionPolicy Bypass -File install.ps1
```

**After Installation** (Recommended Tools for PDF Export):

1. **console-rsvg-convert** (SVG Converter):
   - Download from: https://github.com/miyako/console-rsvg-convert/releases
   - Copy the single `.exe` file to `C:\Windows\` or add to PATH

2. **PDFtk** (PDF Combiner):
   - Download from: https://www.pdflabs.com/tools/pdftk-the-pdf-toolkit/
   - Install PDFtk Free (includes command-line tool)

---

## Plugin Installation Locations

The installer places the Lua plugin in the following locations:

| Platform | Directory |
|----------|-----------|
| macOS    | `~/.local/lib/wireshark/plugins/` |
| Linux    | `~/.local/lib/wireshark/plugins/` |
| Windows  | `%APPDATA%\Wireshark\plugins\` |

## Requirements Summary

### Required (All Platforms)
- **Wireshark 4.0+** - Network protocol analyzer
- **WiFi captures with radiotap headers** - Monitor mode recommended

### Optional (For PDF Export)
- **SVG Converter** (recommended):
  - `rsvg-convert` - Fastest and most reliable
  - Alternatives: Inkscape, ImageMagick

- **PDF Combiner** (recommended):
  - `pdfunite` - Recommended for macOS/Linux
  - `pdftk` - Recommended for Windows

## Installation Verification

After running the installer, verify the installation:

### All Platforms
1. Restart Wireshark
2. Go to **Help → About Wireshark → Plugins**
3. Look for `wifi_reporter.lua` in the list
4. Go to **Tools** menu
5. You should see **WiFiReporter** submenu (or PacketReporter/WiFi Report if PacketReporter is installed)

### Check Plugin File

**macOS/Linux**:
```bash
ls -l ~/.local/lib/wireshark/plugins/wifi_reporter.lua
```

**Windows**:
```powershell
Test-Path "$env:APPDATA\Wireshark\plugins\wifi_reporter.lua"
```

## Troubleshooting

### Plugin Not Appearing in Wireshark

1. **Check plugin location**:
   - Verify file is in correct directory
   - Check file has `.lua` extension

2. **Check permissions**:
   ```bash
   # macOS/Linux
   chmod 644 ~/.local/lib/wireshark/plugins/wifi_reporter.lua
   ```

3. **Check Wireshark Lua support**:
   - Go to Help → About Wireshark
   - Look for "with Lua" in version info

4. **Check for errors**:
   - Open Wireshark console (View → Internals → Lua)
   - Look for error messages

### PDF Export Not Working

**Install dependencies**:

**macOS**:
```bash
brew install librsvg poppler
```

**Linux (Debian/Ubuntu)**:
```bash
sudo apt install librsvg2-bin poppler-utils
```

**Linux (Fedora)**:
```bash
sudo dnf install librsvg2-tools poppler-utils
```

**Windows**:
1. Download and install console-rsvg-convert
2. Download and install PDFtk

### No RSSI/SNR Data

- Ensure capture includes radiotap headers (monitor mode)
- Check wireless adapter supports monitor mode
- Verify 802.11 packets with proper radiotap layer

## Uninstallation

### macOS/Linux
```bash
rm ~/.local/lib/wireshark/plugins/wifi_reporter.lua
rm -rf ~/.wifi_reporter
```

### Windows
```powershell
Remove-Item "$env:APPDATA\Wireshark\plugins\wifi_reporter.lua"
Remove-Item -Recurse "$env:USERPROFILE\.wifi_reporter"
```

## Support & Documentation

Additional documentation in project root:
- `README.md` - Full user guide
- `QUICKSTART.md` - Quick start guide
- `CHANGELOG.md` - Version history

## License

GNU General Public License v2 - See main project LICENSE file

---

**Quick Links**:
- [Main Documentation](../README.md)
- [Quick Start Guide](../QUICKSTART.md)
- [Changelog](../CHANGELOG.md)
