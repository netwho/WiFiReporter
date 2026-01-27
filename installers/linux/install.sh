#!/usr/bin/env bash
#
# WiFiReporter Installation Script for Linux
# Installs the WiFiReporter plugin to the appropriate plugins directory
#

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo -e "${BLUE}======================================${NC}"
echo -e "${BLUE}WiFiReporter Installation (Linux)${NC}"
echo -e "${BLUE}======================================${NC}"
echo ""

# Detect OS
if [[ "$OSTYPE" != "linux-gnu"* ]]; then
    echo -e "${RED}Error: This installer is for Linux only${NC}"
    echo "Use the macOS installer for macOS systems"
    exit 1
fi

echo -e "${GREEN}✓${NC} Detected OS: Linux"

# Detect distribution
if [ -f /etc/os-release ]; then
    . /etc/os-release
    DISTRO=$ID
    echo -e "${GREEN}✓${NC} Distribution: $PRETTY_NAME"
else
    DISTRO="unknown"
    echo -e "${YELLOW}⚠${NC}  Could not detect distribution"
fi

# Check for Wireshark
echo -e "${YELLOW}→${NC} Checking for Wireshark..."
if command -v wireshark &> /dev/null; then
    WIRESHARK_VERSION=$(wireshark --version 2>/dev/null | head -n1 || echo "Unknown")
    echo -e "${GREEN}✓${NC} Wireshark found: $WIRESHARK_VERSION"
else
    echo -e "${YELLOW}⚠${NC}  Wireshark not found"
    echo "Please install Wireshark from your package manager"
fi

# Determine plugin directory
PLUGIN_DIR="$HOME/.local/lib/wireshark/plugins"

echo -e "${GREEN}✓${NC} Plugin directory: $PLUGIN_DIR"

# Create plugin directory if it doesn't exist
if [ ! -d "$PLUGIN_DIR" ]; then
    echo -e "${YELLOW}→${NC} Creating plugin directory..."
    mkdir -p "$PLUGIN_DIR"
    echo -e "${GREEN}✓${NC} Directory created"
else
    echo -e "${GREEN}✓${NC} Directory exists"
fi

# Copy the plugin file
echo -e "${YELLOW}→${NC} Installing wifi_reporter.lua..."
if [ -f "$SCRIPT_DIR/wifi_reporter.lua" ]; then
    cp "$SCRIPT_DIR/wifi_reporter.lua" "$PLUGIN_DIR/"
    chmod 644 "$PLUGIN_DIR/wifi_reporter.lua"
    echo -e "${GREEN}✓${NC} Plugin installed"
else
    echo -e "${RED}✗${NC} wifi_reporter.lua not found in $SCRIPT_DIR"
    exit 1
fi

# Create config directory for cover page customization
CONFIG_DIR="$HOME/.wifi_reporter"
echo -e "${YELLOW}→${NC} Setting up configuration directory..."

if [ ! -d "$CONFIG_DIR" ]; then
    mkdir -p "$CONFIG_DIR"
    echo -e "${GREEN}✓${NC} Created config directory: $CONFIG_DIR"
else
    echo -e "${GREEN}✓${NC} Config directory exists"
fi

# Create default description file if it doesn't exist
if [ ! -f "$CONFIG_DIR/wifi_reporter.txt" ]; then
    cat > "$CONFIG_DIR/wifi_reporter.txt" <<EOF
WiFi Reporter - Wireless Network Analysis Report
Comprehensive analysis of 802.11 wireless traffic
Generated: $(date "+%Y-%m-%d %H:%M:%S")
EOF
    echo -e "${GREEN}✓${NC} Created default description file"
fi

# Copy default logo if it doesn't exist
if [ ! -f "$CONFIG_DIR/Logo.png" ]; then
    if [ -f "$SCRIPT_DIR/Logo.png" ]; then
        cp "$SCRIPT_DIR/Logo.png" "$CONFIG_DIR/"
        echo -e "${GREEN}✓${NC} Copied default logo"
    else
        echo -e "${YELLOW}ℹ${NC}  Place your logo at: $CONFIG_DIR/Logo.png"
        echo "   (Optional - for custom cover page branding)"
    fi
else
    echo -e "${GREEN}✓${NC} Logo already exists"
fi

# Check for PDF converters
echo ""
echo -e "${BLUE}Checking for PDF converters...${NC}"

HAS_CONVERTER=false

# Check for rsvg-convert
if command -v rsvg-convert &> /dev/null; then
    echo -e "${GREEN}✓${NC} rsvg-convert found"
    HAS_CONVERTER=true
else
    echo -e "${YELLOW}✗${NC} rsvg-convert not found"
fi

# Check for inkscape
if command -v inkscape &> /dev/null; then
    echo -e "${GREEN}✓${NC} inkscape found"
    HAS_CONVERTER=true
else
    echo -e "${YELLOW}✗${NC} inkscape not found"
fi

# Check for imagemagick
if command -v magick &> /dev/null || command -v convert &> /dev/null; then
    echo -e "${GREEN}✓${NC} imagemagick found"
    HAS_CONVERTER=true
else
    echo -e "${YELLOW}✗${NC} imagemagick not found"
fi

# Check for PDF combiners
echo ""
echo -e "${BLUE}Checking for PDF combiners...${NC}"

HAS_COMBINER=false

# Check for pdfunite
if command -v pdfunite &> /dev/null; then
    echo -e "${GREEN}✓${NC} pdfunite found"
    HAS_COMBINER=true
else
    echo -e "${YELLOW}✗${NC} pdfunite not found"
fi

# Check for pdftk
if command -v pdftk &> /dev/null; then
    echo -e "${GREEN}✓${NC} pdftk found"
    HAS_COMBINER=true
else
    echo -e "${YELLOW}✗${NC} pdftk not found"
fi

# Installation recommendations based on distribution
echo ""
if [ "$HAS_CONVERTER" = false ] || [ "$HAS_COMBINER" = false ]; then
    echo -e "${YELLOW}⚠${NC}  ${YELLOW}Recommended dependencies missing${NC}"
    echo ""
    echo "For full PDF export functionality, install:"
    echo ""
    
    case "$DISTRO" in
        ubuntu|debian)
            [ "$HAS_CONVERTER" = false ] && echo "  sudo apt install librsvg2-bin"
            [ "$HAS_COMBINER" = false ] && echo "  sudo apt install poppler-utils"
            ;;
        fedora|rhel|centos)
            [ "$HAS_CONVERTER" = false ] && echo "  sudo dnf install librsvg2-tools"
            [ "$HAS_COMBINER" = false ] && echo "  sudo dnf install poppler-utils"
            ;;
        arch|manjaro)
            [ "$HAS_CONVERTER" = false ] && echo "  sudo pacman -S librsvg"
            [ "$HAS_COMBINER" = false ] && echo "  sudo pacman -S poppler"
            ;;
        opensuse*)
            [ "$HAS_CONVERTER" = false ] && echo "  sudo zypper install rsvg-convert"
            [ "$HAS_COMBINER" = false ] && echo "  sudo zypper install poppler-tools"
            ;;
        *)
            [ "$HAS_CONVERTER" = false ] && echo "  Install librsvg2 package"
            [ "$HAS_COMBINER" = false ] && echo "  Install poppler-utils package"
            ;;
    esac
    
    echo ""
    echo "The plugin will still work, but PDF export will be limited."
else
    echo -e "${GREEN}✓${NC} All dependencies installed"
fi

# Check Wireshark group membership
echo ""
echo -e "${BLUE}Checking Wireshark permissions...${NC}"
if groups | grep -q wireshark; then
    echo -e "${GREEN}✓${NC} User is in wireshark group"
else
    echo -e "${YELLOW}⚠${NC}  User not in wireshark group (needed for packet capture)"
    echo "  Run: sudo usermod -aG wireshark \$USER"
    echo "  Then log out and back in"
fi

# Final instructions
echo ""
echo -e "${BLUE}======================================${NC}"
echo -e "${GREEN}✓ Installation Complete!${NC}"
echo -e "${BLUE}======================================${NC}"
echo ""
echo "Next steps:"
echo "  1. Restart Wireshark"
echo "  2. Load a WiFi capture (802.11 with radiotap headers)"
echo "  3. Go to Tools → WiFiReporter"
echo "     Or: Tools → PacketReporter → WiFi Report (if PacketReporter installed)"
echo "  4. Choose a report type:"
echo "     • Detailed Report (A4) - A4 paper size"
echo "     • Detailed Report (Legal) - US Legal paper size"
echo ""
echo "Customization:"
echo "  Reports include a professional cover page."
echo "  Customize by editing files in: $CONFIG_DIR"
echo "     • Logo.png - Your company/organization logo"
echo "     • wifi_reporter.txt - Report description (3 lines max)"
echo ""
echo "Documentation:"
echo "  • README.md - Full user guide"
echo "  • QUICKSTART.md - Quick start guide"
echo "  • CHANGELOG.md - Version history"
echo ""
echo -e "${GREEN}Generated reports will be saved to:${NC}"
echo "  ~/Documents/WiFiReporter Reports/"
echo ""
