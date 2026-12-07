# Changelog

All notable changes to WiFiReporter will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.2] - 2026-12-07

### Changed
- **Verified with Wireshark 5.0 (Lua 5.5)** - the plugin compiles under Lua 5.5 and loads in
  Wireshark 5.0.0 without errors; no code changes were needed.
- **Version** - updated to 0.1.2 in all plugin copies; README badges show Wireshark 4.0+ and 5.0.

## [0.1.1] - 2026-01-27

### Added
- Initial public beta release
- Comprehensive WiFi/802.11 analysis reporting
- PHY/RF Health analysis (RSSI, SNR, channel usage, data rates)
- MAC/DLC Reliability metrics (frame types, retransmissions, FCS errors)
- Authentication/Association tracking (success rates, roaming, deauth analysis)
- Client analysis (weak clients, airtime talkers, per-client statistics)
- Multi-page PDF export with professional cover page
- SVG export for quick preview
- A4 and Legal paper size support
- Color-coded signal quality indicators (RSSI and SNR)
- Channel usage visualization (2.4GHz, 5GHz, 6GHz)
- MCS usage analysis (802.11n HT and 802.11ac VHT)
- Frame type distribution with detailed 802.11 message types
- Deauth/Disassoc reason code analysis
- Retry analysis for connection quality
- Top airtime talkers identification
- Integration with PacketReporter as menu items 4-5
- Standalone menu when PacketReporter not installed
- Cover page customization (logo and description)
- Auto-save to ~/Documents/WiFiReporter Reports/
- Cross-platform support (macOS, Linux, Windows)
- Comprehensive installer scripts for all platforms

### Technical
- Pure Lua 5.2+ implementation
- ~1,800 lines of code
- Wireshark Listener API (taps) for data collection
- SVG chart generation with color-coded quality indicators
- Multi-converter support (rsvg, inkscape, imagemagick)
- Intelligent page breaks for multi-page PDFs
- Table of contents generation
- Support for Legacy, HT, VHT, and HE (802.11ax) detection

### Documentation
- Comprehensive README.md
- Quick Start Guide (QUICKSTART.md)
- Platform-specific installer documentation
- Example usage scenarios
- Troubleshooting guide

### Known Limitations
- Requires radiotap headers for RSSI/SNR analysis
- Monitor mode recommended for complete analysis
- PDF export requires external tools (rsvg-convert, pdfunite/pdftk)
- No 802.11ax (HE) MCS analysis yet (detection only)
- No 6E (6GHz) specific optimizations

## [Unreleased]

### Planned Features
- 802.11ax (WiFi 6) detailed analysis
- 802.11be (WiFi 7) support
- Beacon interval analysis
- Power save mode statistics
- WMM/QoS detailed analysis
- Spatial stream (NSS) visualization
- Guard interval (GI) analysis
- Beamforming detection
- MU-MIMO statistics
- OFDMA analysis (802.11ax)
- Channel width distribution
- Noise floor tracking
- Interference source identification
- Rogue AP detection
- Hidden SSID discovery
- 4-way handshake analysis
- PMF (Protected Management Frames) detection

### Future Enhancements
- Real-time monitoring mode
- Historical trend analysis
- Multi-capture comparison
- Custom report templates
- JSON/CSV data export
- Integration with external WiFi planning tools
- Heatmap generation from RSSI data
- Spectrum analyzer integration
- Automated recommendations

---

## Version History

- **0.1.1** (2026-01-27) - Initial public beta release

---

## Upgrade Notes

### From 0.1.0 to 0.1.1
- First public release - no upgrade path needed
- Summary report removed (detailed report only)
- PacketReporter integration as menu items 4-5
- "Open SVG" button added for quick preview

---

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines on contributing to WiFiReporter.

## Support

- 🐛 **Report Issues**: [GitHub Issues](https://github.com/netwho/WiFiReporter/issues)
- 📚 **Documentation**: [README.md](README.md)
- 💬 **Discussions**: [GitHub Discussions](https://github.com/netwho/WiFiReporter/discussions)
