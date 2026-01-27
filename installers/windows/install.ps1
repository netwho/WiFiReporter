# WiFiReporter - Windows Installation Script
# Installs the WiFiReporter plugin with prerequisite checks
# Run with: powershell -ExecutionPolicy Bypass -File install.ps1

# Enable strict mode
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Script directory
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# Colors for output
function Write-ColorOutput($ForegroundColor) {
    $fc = $host.UI.RawUI.ForegroundColor
    $host.UI.RawUI.ForegroundColor = $ForegroundColor
    if ($args) {
        Write-Output $args
    }
    $host.UI.RawUI.ForegroundColor = $fc
}

function Write-Success { Write-ColorOutput Green "[OK] $args" }
function Write-Warning { Write-ColorOutput Yellow "[!] $args" }
function Write-Error { Write-ColorOutput Red "[X] $args" }
function Write-Info { Write-ColorOutput Cyan "-> $args" }
function Write-Header { Write-ColorOutput Blue $args }

Write-Header "============================================"
Write-Header "WiFiReporter - Windows Installation"
Write-Header "============================================"
Write-Output ""

# Check if running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Warning "Not running as Administrator (some checks may be limited)"
    Write-Output ""
}

# Prerequisites check
Write-Header "Checking prerequisites..."
Write-Output ""

$prereqFailed = $false

# Check for Wireshark
Write-Info "Checking for Wireshark..."
$wiresharkPaths = @(
    "${env:ProgramFiles}\Wireshark\Wireshark.exe",
    "${env:ProgramFiles(x86)}\Wireshark\Wireshark.exe"
)

$wiresharkFound = $false
$wiresharkPath = $null
foreach ($path in $wiresharkPaths) {
    if (Test-Path $path) {
        $wiresharkFound = $true
        $wiresharkPath = $path
        
        # Try to get version
        try {
            $versionInfo = (Get-Item $path).VersionInfo
            $version = $versionInfo.ProductVersion
            Write-Success "Wireshark found (version: $version)"
            
            # Check version >= 4.0
            if ($version -match '^(\d+)\.') {
                $majorVersion = [int]$Matches[1]
                if ($majorVersion -lt 4) {
                    Write-Warning "Wireshark 4.0+ recommended (found $version)"
                }
            }
        } catch {
            Write-Success "Wireshark found at $path"
        }
        break
    }
}

if (-not $wiresharkFound) {
    Write-Error "Wireshark not found"
    Write-Output "  Install from: https://www.wireshark.org/download.html"
    $prereqFailed = $true
}

# Check for Chocolatey (optional package manager)
Write-Info "Checking for Chocolatey..."
if (Get-Command choco -ErrorAction SilentlyContinue) {
    $chocoVersion = (choco --version 2>$null)
    Write-Success "Chocolatey found (version: $chocoVersion)"
} else {
    Write-Warning "Chocolatey not found (optional but recommended)"
    Write-Output "  Install from: https://chocolatey.org/install"
}

# Exit if critical prerequisites failed
if ($prereqFailed) {
    Write-Output ""
    Write-Error "Installation cannot continue - prerequisites missing"
    Write-Output "  Please install Wireshark and try again."
    exit 1
}

Write-Output ""
Write-Header "Installing plugin..."
Write-Output ""

# Determine plugin directory
$pluginDir = "$env:APPDATA\Wireshark\plugins"

Write-Success "Plugin directory: $pluginDir"

# Create plugin directory if it doesn't exist
if (-not (Test-Path $pluginDir)) {
    Write-Info "Creating plugin directory..."
    New-Item -ItemType Directory -Force -Path $pluginDir | Out-Null
    Write-Success "Directory created"
} else {
    Write-Success "Directory exists"
}

# Copy the plugin file
$luaFile = $null
if (Test-Path "$ScriptDir\wifi_reporter.lua") {
    $luaFile = "$ScriptDir\wifi_reporter.lua"
} elseif (Test-Path "$ScriptDir\..\..\wifi_reporter.lua") {
    $luaFile = "$ScriptDir\..\..\wifi_reporter.lua"
}

if ($luaFile) {
    Write-Info "Installing wifi_reporter.lua..."
    Copy-Item $luaFile "$pluginDir\wifi_reporter.lua" -Force
    Write-Success "Plugin installed"
} else {
    Write-Error "wifi_reporter.lua not found"
    exit 1
}

# Create config directory for cover page customization
$configDir = "$env:USERPROFILE\.wifi_reporter"
Write-Info "Setting up configuration directory..."

if (-not (Test-Path $configDir)) {
    New-Item -ItemType Directory -Force -Path $configDir | Out-Null
    Write-Success "Created config directory: $configDir"
} else {
    Write-Success "Config directory exists"
}

# Create default description file if it doesn't exist
if (-not (Test-Path "$configDir\wifi_reporter.txt")) {
    $defaultDesc = @"
WiFi Reporter - Wireless Network Analysis Report
Comprehensive analysis of 802.11 wireless traffic
Generated: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
"@
    $defaultDesc | Out-File -FilePath "$configDir\wifi_reporter.txt" -Encoding UTF8
    Write-Success "Created default description file"
}

# Copy default logo if it doesn't exist
if (-not (Test-Path "$configDir\Logo.png")) {
    if (Test-Path "$ScriptDir\Logo.png") {
        Copy-Item "$ScriptDir\Logo.png" "$configDir\" -Force
        Write-Success "Copied default logo"
    } else {
        Write-Info "Place your logo at: $configDir\Logo.png"
        Write-Output "   (Optional - for custom cover page branding)"
    }
} else {
    Write-Success "Logo already exists"
}

# Create tools directory suggestion for console-rsvg-convert
$toolsDir = "C:\Tools"
if (-not (Test-Path $toolsDir)) {
    Write-Info "Creating tools directory for optional dependencies..."
    try {
        New-Item -ItemType Directory -Force -Path $toolsDir | Out-Null
        Write-Success "Created tools directory: $toolsDir"
        Write-Info "You can copy console-rsvg-convert.exe here and add to PATH"
    } catch {
        Write-Warning "Could not create tools directory (may require admin): $toolsDir"
    }
} else {
    Write-Success "Tools directory exists: $toolsDir"
}

# Check for PDF export dependencies
Write-Output ""
Write-Header "Checking PDF export dependencies..."
Write-Output ""

$hasConverter = $false
$hasCombiner = $false

# Check for rsvg-convert
Write-Info "Checking for rsvg-convert (SVG to PDF converter)..."
if (Get-Command rsvg-convert -ErrorAction SilentlyContinue) {
    Write-Success "rsvg-convert found"
    $hasConverter = $true
} else {
    Write-Warning "rsvg-convert not found"
}

# Check for console-rsvg-convert (alternative)
if (Get-Command console-rsvg-convert -ErrorAction SilentlyContinue) {
    Write-Success "console-rsvg-convert found"
    $hasConverter = $true
}

# Check for inkscape
Write-Info "Checking for Inkscape..."
if (Get-Command inkscape -ErrorAction SilentlyContinue) {
    Write-Success "Inkscape found"
    $hasConverter = $true
} else {
    Write-Warning "Inkscape not found"
}

# Check for ImageMagick
Write-Info "Checking for ImageMagick..."
if (Get-Command magick -ErrorAction SilentlyContinue) {
    Write-Success "ImageMagick found"
    $hasConverter = $true
} else {
    Write-Warning "ImageMagick not found"
}

# Check for pdfunite
Write-Info "Checking for pdfunite (PDF combiner)..."
if (Get-Command pdfunite -ErrorAction SilentlyContinue) {
    Write-Success "pdfunite found"
    $hasCombiner = $true
} else {
    Write-Warning "pdfunite not found"
}

# Check for pdftk
Write-Info "Checking for PDFtk..."
if (Get-Command pdftk -ErrorAction SilentlyContinue) {
    Write-Success "PDFtk found"
    $hasCombiner = $true
} else {
    Write-Warning "PDFtk not found"
}

# Installation recommendations
Write-Output ""
if (-not $hasConverter -or -not $hasCombiner) {
    Write-Warning "Recommended dependencies missing"
    Write-Output ""
    Write-Output "For full PDF export functionality, install:"
    Write-Output ""
    
    if (-not $hasConverter) {
        Write-Output "SVG Converter (choose one):"
        Write-Output "  1. console-rsvg-convert (RECOMMENDED)"
        Write-Output "     Download: https://github.com/miyako/console-rsvg-convert/releases"
        Write-Output "     Copy the .exe to C:\Windows\ or C:\Tools\ and add to PATH"
        Write-Output ""
        Write-Output "  2. Inkscape"
        Write-Output "     Download: https://inkscape.org/release/"
        Write-Output ""
        Write-Output "  3. ImageMagick"
        Write-Output "     choco install imagemagick"
        Write-Output ""
    }
    
    if (-not $hasCombiner) {
        Write-Output "PDF Combiner (choose one):"
        Write-Output "  1. PDFtk (RECOMMENDED)"
        Write-Output "     Download: https://www.pdflabs.com/tools/pdftk-the-pdf-toolkit/"
        Write-Output ""
        Write-Output "  2. pdfunite (part of Poppler)"
        Write-Output "     choco install poppler"
        Write-Output ""
    }
    
    Write-Output "The plugin will still work, but PDF export will be limited."
} else {
    Write-Success "All dependencies installed"
}

# Final instructions
Write-Output ""
Write-Header "============================================"
Write-Success "Installation Complete!"
Write-Header "============================================"
Write-Output ""
Write-Output "Next steps:"
Write-Output "  1. Restart Wireshark"
Write-Output "  2. Load a WiFi capture (802.11 with radiotap headers)"
Write-Output "  3. Go to Tools -> WiFiReporter"
Write-Output "     Or: Tools -> PacketReporter -> WiFi Report (if PacketReporter installed)"
Write-Output "  4. Choose a report type:"
Write-Output "     • Detailed Report (A4) - A4 paper size"
Write-Output "     • Detailed Report (Legal) - US Legal paper size"
Write-Output ""
Write-Output "Customization:"
Write-Output "  Reports include a professional cover page."
Write-Output "  Customize by editing files in: $configDir"
Write-Output "     • Logo.png - Your company/organization logo"
Write-Output "     • wifi_reporter.txt - Report description (3 lines max)"
Write-Output ""
Write-Output "Documentation:"
Write-Output "  • README.md - Full user guide"
Write-Output "  • QUICKSTART.md - Quick start guide"
Write-Output "  • CHANGELOG.md - Version history"
Write-Output ""
Write-Success "Generated reports will be saved to:"
Write-Output "  $env:USERPROFILE\Documents\WiFiReporter Reports\"
Write-Output ""
