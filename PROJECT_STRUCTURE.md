# Project File Structure

## Overview

This repository contains everything needed to create a Raspberry Pi 4B VPN gateway with web interface and kill switch.

## Files and Directories

```
rasberrypi4b_vless_openvpn/
│
├── README.md                       # Main documentation
├── QUICKSTART.md                   # Quick start guide (5-minute setup)
├── PI_IMAGER_GUIDE.md             # Detailed Raspberry Pi Imager guide
├── KILLSWITCH.md                  # Kill switch feature documentation
├── PROJECT_STRUCTURE.md           # This file
│
├── firstboot.sh                   # ⭐ Main installation script for Pi Imager
│                                  #    Copy this to /boot partition
│
├── web/                           # Web interface application
│   ├── app.py                     # Flask backend server
│   └── templates/                 # HTML templates
│       ├── base.html              # Base template with styling
│       ├── index.html             # Dashboard page
│       ├── config_openvpn.html    # OpenVPN configuration page
│       └── config_xray.html       # VLESS/Xray configuration page
│
├── config/                        # Configuration templates
│   ├── openvpn-client.conf        # OpenVPN template
│   ├── xray-config.json           # Xray/VLESS TCP template
│   ├── xray-config-websocket.json # Xray/VLESS WebSocket template
│   ├── credentials.txt.template   # OpenVPN credentials template
│   └── XRAY_CONFIG_GUIDE.md       # Xray configuration help
│
├── scripts/                       # Helper scripts (created by firstboot.sh)
│   ├── vpn-switch.sh              # VPN management script
│   ├── setup-firewall.sh          # Firewall configuration
│   ├── detect-interfaces.sh       # Network interface detection
│   ├── setup-network.sh           # Network configuration
│   └── setup-dnsmasq.sh           # DHCP server configuration
│
└── systemd/                       # Systemd service files
    ├── xray.service               # Xray service
    └── openvpn-client.service     # OpenVPN service
```

## File Descriptions

### 🎯 Essential Files

#### firstboot.sh
- **Purpose**: Main installation script
- **Usage**: Copy to /boot partition after flashing SD card
- **What it does**:
  - Installs all required packages (OpenVPN, Xray, dnsmasq, nginx, etc.)
  - Sets up OpenVPN and Xray
  - Configures network interfaces
  - **Sets up DHCP server** for automatic IP assignment
  - Sets up firewall with kill switch
  - Installs web interface
  - Configures Nginx
  - Creates all helper scripts
  - Self-deletes after completion

### 📖 Documentation Files

#### README.md
- Complete documentation
- Architecture explanation
- Installation methods
- Configuration guides
- Troubleshooting
- Advanced usage

#### QUICKSTART.md
- 5-minute setup guide
- Essential steps only
- Perfect for first-time users
- Links to detailed docs

#### PI_IMAGER_GUIDE.md
- Detailed Raspberry Pi Imager walkthrough
- Screenshots and explanations
- Troubleshooting first boot
- Network configuration help

#### KILLSWITCH.md
- Kill switch feature explanation
- How it works technically
- Testing procedures
- Security guarantees
- Monitoring and troubleshooting

### 🌐 Web Interface

#### web/app.py (Flask Backend)
- RESTful API endpoints
- VPN control logic
- Configuration management
- System status monitoring
- Log viewing

**API Endpoints:**
- `GET /` - Dashboard
- `GET /api/status` - Get VPN and system status
- `POST /api/vpn/switch/<type>` - Start/stop VPN
- `GET /config/openvpn` - OpenVPN config page
- `POST /config/openvpn` - Save OpenVPN config
- `GET /config/xray` - VLESS config page
- `POST /config/xray` - Save VLESS config
- `GET /api/logs/<service>` - View service logs
- `POST /api/restart` - Restart system

#### web/templates/
- **base.html**: Common layout, navigation, styling
- **index.html**: Dashboard with status and controls
- **config_openvpn.html**: OpenVPN configuration form
- **config_xray.html**: VLESS configuration form

### ⚙️ Configuration Templates

#### config/openvpn-client.conf
- OpenVPN client template
- Supports inline certificates
- Common settings pre-configured
- Comments explain each option

#### config/xray-config.json
- VLESS with TCP transport
- TLS security
- Routing rules included
- DNS configuration

#### config/xray-config-websocket.json
- VLESS with WebSocket
- For CDN bypass
- Custom path support

#### config/XRAY_CONFIG_GUIDE.md
- Explains Xray configuration
- Common scenarios
- Troubleshooting
- Examples

### 🔧 Scripts (Created by firstboot.sh)

These scripts are created in `/opt/vpn-gateway/scripts/` during installation:

#### detect-interfaces.sh
- Detects internal (built-in) ethernet
- Finds external (USB) ethernet
- Saves to config file
- Called by network setup

#### setup-network.sh
- Configures internal interface (192.168.100.1)
- Configures external interface (DHCP)
- Creates network service
- Runs at boot

#### setup-dnsmasq.sh
- Configures DHCP server with detected interface
- Sets DHCP range (192.168.100.10-250)
- Configures DNS servers (8.8.8.8, 1.1.1.1)
- Enables and starts dnsmasq service
- Provides automatic IP assignment to clients

#### setup-firewall.sh
- **Kill switch implementation**
- Configures iptables rules
- Blocks all non-VPN traffic on external interface
- Allows management on internal interface
- Saves persistent rules

#### vpn-control.sh
- Unified VPN management
- Start/stop OpenVPN or Xray
- Check connection status
- Verify tunnel established
- Used by web interface

### 🔄 Systemd Services

#### systemd/xray.service
- Runs Xray-core daemon
- Auto-restart on failure
- Security hardening
- Logging configuration

#### systemd/openvpn-client.service
- Runs OpenVPN client
- Auto-restart on failure
- Proper capabilities
- Device permissions

## Installation Locations

After `firstboot.sh` runs, files are installed to:

```
/opt/vpn-gateway/
├── web/                           # Web interface
│   ├── app.py
│   └── templates/
├── configs/                       # Runtime configs
│   ├── interfaces.conf           # Detected interfaces
│   └── active_vpn                # Currently active VPN
└── scripts/                       # Management scripts
    ├── vpn-control.sh
    ├── setup-firewall.sh
    ├── detect-interfaces.sh
    └── setup-network.sh

/etc/openvpn/client/
└── client.conf                    # OpenVPN configuration

/usr/local/etc/xray/
└── config.json                    # Xray configuration

/etc/systemd/system/
├── xray.service
├── openvpn-client@client.service
├── vpn-gateway-web.service
└── vpn-gateway-network.service

/etc/nginx/sites-available/
└── vpn-gateway                    # Nginx config

/etc/dnsmasq.conf                  # DHCP server configuration

/var/lib/misc/
└── dnsmasq.leases                 # Active DHCP leases

/var/log/
├── vpn-gateway-setup.log          # Installation log
└── xray/                          # Xray logs
    ├── access.log
    └── error.log
```

## Usage Workflow

### 1. Initial Setup
```
Download Pi Imager → Flash SD Card → Add firstboot.sh → Boot Pi
```

### 2. Configuration
```
Access http://192.168.100.1 → Configure VPN → Save
```

### 3. Operation
```
Start VPN → Monitor Status → Client devices connect → All traffic via VPN
```

### 4. Management
```
Web interface → View logs → Change VPN → Monitor status
```

## Development Notes

### Adding Features

To add new web pages:
1. Create template in `web/templates/`
2. Add route in `web/app.py`
3. Update navigation in `base.html`

To modify kill switch:
1. Edit firewall rules in `setup-firewall.sh`
2. Test thoroughly!
3. Document changes

### Testing Changes

Before flashing a new SD card:
1. Test `firstboot.sh` on existing Pi
2. Verify all services start
3. Test web interface
4. Verify kill switch works

### Contributing

1. Fork repository
2. Make changes
3. Test on actual Raspberry Pi 4B
4. Document changes
5. Submit pull request

## Support Files

### Log Files
- `/var/log/vpn-gateway-setup.log` - Installation log
- `/var/log/xray/error.log` - Xray errors
- `journalctl -u vpn-gateway-web` - Web interface logs
- `journalctl -u xray` - Xray service logs
- `journalctl -u openvpn-client@client` - OpenVPN logs

### Configuration Backups
Backup automatically created before saving:
- `/etc/openvpn/client/client.conf.backup`
- `/usr/local/etc/xray/config.json.backup`

## Quick Reference

| Task | File to Edit |
|------|--------------|
| Change installation process | `firstboot.sh` |
| Modify web interface | `web/app.py` |
| Update web design | `web/templates/base.html` |
| Change dashboard | `web/templates/index.html` |
| Modify firewall/kill switch | Section in `firstboot.sh` → `setup-firewall.sh` |
| Configure DHCP range/settings | `/etc/dnsmasq.conf` |
| Change internal IP | `firstboot.sh` → `setup-network.sh` + `/etc/dnsmasq.conf` |
| Add VPN provider presets | `config/` templates |
| Customize services | `systemd/*.service` |

## Version Control

When making changes:
- Document in README.md
- Update version number
- Test on real hardware
- Create release notes

## License

All files: MIT License

---

**This project structure ensures**: Easy installation, simple configuration, reliable operation, and secure networking with automatic kill switch protection.
