# Examples

This directory contains example outputs and sample usage scenarios for WiFiReporter.

## Sample Reports

Place your example PDF reports and screenshots here to demonstrate the plugin's capabilities:

- `WiFiReporter-Sample.png` - Sample report screenshot showing wireless analysis
- `WiFiReporter-Menu.png` - Plugin menu screenshot
- `WiFiReport-Sample.pdf` - Sample detailed report (A4)

## Sample WiFi Captures

You can use these sources for sample WiFi captures:

- **Wireshark Sample Captures**: https://wiki.wireshark.org/SampleCaptures (search for 802.11)
- **PacketLife**: https://packetlife.net/captures/
- **PCAP Repository**: https://www.netresec.com/index.ashx?page=PcapFiles

## Example Usage Scenarios

### Scenario 1: WiFi Site Survey
```
1. Load wifi-capture.pcap (monitor mode capture)
2. Tools → WiFi Report (A4)
3. Review RSSI Distribution and Channel Usage sections
4. Export PDF for documentation
```

### Scenario 2: Client Connection Issues
```
1. Load capture.pcap
2. Apply filter: wlan
3. Tools → WiFi Report (A4)
4. Check Weak Clients and Retry Analysis sections
```

### Scenario 3: Deauth Attack Investigation
```
1. Load security-incident.pcap
2. Apply filter: wlan.fc.type_subtype == 0x000c
3. Tools → WiFi Report (A4)
4. Review Deauth/Disassoc Reasons
```

### Scenario 4: Access Point Performance
```
1. Load ap-monitoring.pcap
2. Tools → WiFi Report (A4)
3. Check Top Airtime Talkers
4. Review MCS Usage for PHY performance
```

## Screenshots

![Example Report](WiFiReporter-Sample.png)
*Placeholder for sample report screenshot*

![Plugin Menu](WiFiReporter-Menu.png)
*Placeholder for menu screenshot*
