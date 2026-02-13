# Raspberry Pi 4B - VPN Gateway (OpenVPN & VLESS)

> **⚠️ DEVELOPMENT STATUS**  
> This project is currently under active development and has not been tested in real-world production environments. While the core functionality has been implemented and documented, it should be considered **experimental software**. Use at your own risk and thoroughly test in a controlled environment before deploying for critical applications. Contributions, testing feedback, and issue reports are welcome!

---

Transform your Raspberry Pi 4B into a secure VPN gateway with an easy-to-use web interface. Supports both OpenVPN and VLESS (Xray) protocols with automatic kill switch protection.

## 🔐 Key Features

- **Dual VPN Support**: Switch between OpenVPN and VLESS/Xray protocols
- **Kill Switch**: All unencrypted traffic is blocked - only VPN traffic passes through
- **DHCP Server**: Automatic IP configuration for all connected devices
- **Web Interface**: Simple browser-based configuration on port 80
- **Automatic Setup**: Uses Raspberry Pi Imager for one-click installation
- **USB Ethernet WAN**: Built-in ethernet for internal/LAN, USB ethernet for WAN
- **Zero Config Routing**: Client devices automatically use VPN when connected

## 🏗️ Architecture

```
[Your Computer] ←→ [Pi Built-in Ethernet] ←→ [Raspberry Pi Gateway] ←→ [USB Ethernet] ←→ [Internet]
                    (192.168.100.0/24)                                    (VPN Only)
                    DHCP: .10-.250                                        Kill Switch Active
                    Internal/LAN Network                                  
```

### Network Interfaces

- **Internal/LAN (Built-in Ethernet)**: Management network at 192.168.100.1
  - **DHCP Server** automatically assigns IPs (.10-.250)
  - Access web interface
  - Configure VPN settings
  - **No manual IP configuration needed**
  - Gateway and DNS automatically configured

- **WAN (USB Ethernet Adapter)**: Internet connection with VPN kill switch
  - **Only encrypted VPN traffic** is allowed
  - **All unencrypted traffic is blocked**
  - Automatically detected USB ethernet adapter
  - Gets IP via DHCP from your router/modem

### VPN Kill Switch

The firewall ensures **nothing unencrypted passes through** the WAN interface:
- ✅ OpenVPN connections (ports 1194-1200 UDP/TCP)
- ✅ VLESS/Xray connections (ports 443, 8443, 80, etc.)
- ✅ DNS queries (required for VPN server resolution)
- ❌ **ALL other traffic is BLOCKED**

If VPN disconnects, your traffic is **automatically blocked** - no leaks!

## 📋 Prerequisites

- Raspberry Pi 4B (2GB+ RAM recommended)
- MicroSD card (16GB+ recommended)
- USB Ethernet adapter (for external/WAN connection)
- Computer for initial setup
- OpenVPN or VLESS server credentials

## 🚀 Installation (Raspberry Pi Imager Method)

### Step 1: Download Raspberry Pi Imager

Download from: https://www.raspberrypi.com/software/

### Step 2: Prepare the Image

1. Open Raspberry Pi Imager
2. Choose OS: **Raspberry Pi OS Lite (64-bit)** recommended
3. Choose Storage: Select your microSD card
4. Click the **⚙️ Settings icon**

### Step 3: Configure Settings

In the Advanced Options:
- ✅ Set hostname: `vpn-gateway`
- ✅ Enable SSH (use password authentication)
- ✅ Set username: `pi` (or your choice)
- ✅ Set password: (choose a strong password)
- ✅ Configure wireless LAN (optional, for initial setup only)
- ✅ Set locale settings

### Step 4: Add First Boot Script

1. After writing the image, **re-insert the microSD card**
2. Open the `/boot` partition (should auto-mount)
3. **Copy `firstboot.sh` from this repository** to the boot partition
4. Eject the microSD card safely

### Step 5: First Boot

1. Insert microSD card into Raspberry Pi
2. **Connect ONLY the built-in ethernet port** to your computer/network
3. Power on the Raspberry Pi
4. Wait 5-10 minutes for automatic setup (LED will blink)
5. The Pi will be available at **192.168.100.1**

### Step 6: Access Web Interface

1. Connect your computer to the Raspberry Pi's built-in ethernet port
2. Your computer will **automatically get an IP address** (192.168.100.10-250)
3. Wait 10 seconds for DHCP
4. Open browser: **http://192.168.100.1**
5. You'll see the VPN Gateway Control Panel

*No manual IP configuration needed - DHCP is automatic!*

## ⚙️ Configuration

### Configure OpenVPN

1. Go to **OpenVPN Config** in the web interface
2. **Upload** your `.ovpn` file (recommended):
   - Click **[Choose File]**
   - Select your .ovpn file
   - Click **Save Configuration**
3. **Or paste** the configuration content manually:
   - Click **[Paste Content]** button
   - Paste your .ovpn file content
   - Click **Save Configuration**
4. Return to Dashboard and click **Start OpenVPN**

### Configure VLESS (Xray)

1. Go to **VLESS Config** in the web interface
2. Fill in your VLESS server details:
   - Server Address
   - Port (usually 443)
   - UUID
   - Transport Protocol (TCP/WebSocket/gRPC)
   - Security (TLS recommended)
3. Click **Save Configuration**
4. Return to Dashboard and click **Start VLESS**

### Decode VLESS URI

If you have a `vless://` link:
```
vless://UUID@SERVER:PORT?encryption=none&security=tls&type=ws&path=/path#NAME
```

Extract:
- **UUID**: Between `://` and `@`
- **SERVER**: Between `@` and `:`
- **PORT**: After the `:`
- **type**: Transport protocol (`ws` = WebSocket, `tcp` = TCP)
- **path**: WebSocket path (if using WebSocket)

## 🔌 Hardware Setup

### Physical Connections

1. **Built-in Ethernet Port (Internal/LAN)**
   - Connect to your computer or LAN switch
   - Used for management interface (192.168.100.1)
   - DHCP automatically configures connected devices
   - Configure VPN here

2. **USB Ethernet Adapter (WAN)**
   - Connect to your internet router/modem
   - Gets IP via DHCP from router
   - **Kill switch active** - only VPN traffic allowed
   - USB 3.0 adapter recommended for better performance

### Recommended USB Ethernet Adapters

- TP-Link UE300 (USB 3.0 to Gigabit Ethernet)
- UGREEN USB 3.0 to Ethernet Adapter
- Cable Matters USB to Ethernet Adapter

## 🎮 Usage

### Starting VPN

1. Open http://192.168.100.1
2. Click **Start OpenVPN** or **Start VLESS**
3. Wait for connection (status updates automatically)
4. Verify your public IP has changed

### Stopping VPN

1. Click **Stop All VPNs**
2. **Kill switch remains active** - no unencrypted traffic passes

### Checking Status

- Dashboard shows current VPN status
- Public IP address
- System information (CPU temp, memory)
- Configuration status

### Using the Gateway

#### Option 1: Direct Client Connection
1. Connect your device to the Raspberry Pi's built-in ethernet
2. **Device automatically receives IP configuration** via DHCP:
   - IP: 192.168.100.x (automatically assigned)
   - Gateway: 192.168.100.1 (automatic)
   - DNS: 8.8.8.8, 1.1.1.1 (automatic)
3. All traffic automatically routes through VPN

#### Option 2: Router Mode
1. Connect Pi's built-in ethernet to a switch
2. Connect your devices to the switch
3. **All devices automatically configured** via DHCP
4. All devices will use VPN gateway

## 📊 Monitoring

### View Logs

From the web interface:
- **View OpenVPN Logs**: Shows connection status and errors
- **View Xray Logs**: Shows VLESS proxy activity

### SSH Access (Advanced)

```bash
ssh pi@192.168.100.1
```

Check VPN status:
```bash
sudo /opt/vpn-gateway/scripts/vpn-control.sh status
```

View firewall rules:
```bash
sudo iptables -L -n -v
```

Check interfaces:
```bash
ip addr show
```

## 🔒 Security Features

### VPN Kill Switch
- **Enabled by default**
- Blocks all unencrypted traffic on WAN interface
- DNS leaks prevented
- No traffic passes if VPN is down

### Firewall Rules
- Default DENY policy
- Only VPN protocols allowed outbound
- Internal network isolated from WAN
- Prevents VPN bypass

### Logging
- Blocked traffic is logged
- Monitor with: `sudo dmesg | grep VPN-KILLSWITCH`

## 🛠️ Troubleshooting

### Can't Access Web Interface

1. Check physical connection to built-in ethernet
2. Wait 10 seconds for DHCP to assign IP
3. Check your computer got an IP:
   - Windows: `ipconfig`
   - Linux/Mac: `ip addr` or `ifconfig`
   - Should see 192.168.100.x
4. Ping test: `ping 192.168.100.1`
5. Try different ethernet cable

**If no IP assigned:**
```bash
# SSH into Pi (if possible)
ssh pi@192.168.100.1

# Check DHCP server status
sudo systemctl status dnsmasq

# View DHCP logs
sudo journalctl -u dnsmasq -f

# Restart DHCP server
sudo systemctl restart dnsmasq
```

**Manual IP as fallback:**
If DHCP isn't working, temporarily set static IP:
- IP: 192.168.100.50
- Subnet: 255.255.255.0
- Gateway: 192.168.100.1

### VPN Won't Connect

1. Check configuration in web interface
2. View logs for error messages
3. Verify server address and credentials
4. Test with: `curl -v telnet://your-server:443`

### No Internet Through VPN

1. Check VPN status - should show "Active"
2. Verify WAN USB ethernet is connected to router/modem
3. Check WAN interface has IP: `ip addr show`
4. Test DNS: `nslookup google.com`

### Kill Switch Blocking Wanted Traffic

The kill switch only allows VPN ports. If your VPN uses custom ports:

```bash
# SSH into Pi
sudo nano /opt/vpn-gateway/scripts/setup-firewall.sh

# Add your custom port (replace PORT with your port number):
iptables -A OUTPUT -o $WAN_IF -p tcp --dport PORT -j ACCEPT

# Save and reload
sudo /opt/vpn-gateway/scripts/setup-firewall.sh
```

### USB Ethernet Not Detected

```bash
# Check detected interfaces
cat /opt/vpn-gateway/configs/interfaces.conf

# List all network interfaces
ip link show

# Re-detect interfaces
sudo /opt/vpn-gateway/scripts/detect-interfaces.sh
```

## 🔄 System Management

### Restart Gateway
From web interface: Click **Restart System**

Or via SSH:
```bash
sudo reboot
```

### Update System
```bash
sudo apt update && sudo apt upgrade -y
```

### Update Xray
```bash
# Download latest version
bash <(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)
```

### Backup Configuration
```bash
# Backup configs
sudo tar -czf vpn-gateway-backup.tar.gz /opt/vpn-gateway /etc/openvpn /usr/local/etc/xray

# Restore configs
sudo tar -xzf vpn-gateway-backup.tar.gz -C /
```

## 🚦 LED Indicators

- **Solid Green**: System running
- **Blinking**: Disk activity (normal)
- **Red**: Power issues (check power supply)

## 📡 Network Diagram

```
                                    ┌─────────────────┐
                                    │   Internet      │
                                    └────────┬────────┘
                                             │
                                    ┌────────┴────────┐
                                    │  ISP Router     │
                                    └────────┬────────┘
                                             │
                                    ┌────────┴────────────────┐
                                    │  USB Ethernet Adapter   │
                                    │  (WAN Interface)        │
                                    │  KILL SWITCH ACTIVE     │
                                    │  VPN Traffic Only       │
                                    └────────┬────────────────┘
                                             │
                        ┌────────────────────┴────────────────────┐
                        │     Raspberry Pi 4B                     │
                        │     VPN Gateway                         │
                        │  - OpenVPN / VLESS                      │
                        │  - Web Interface: http://192.168.100.1  │
                        │  - Firewall + Kill Switch               │
                        └────────────────────┬────────────────────┘
                                             │
                                    ┌────────┴────────┐
                                    │  Built-in ETH   │
                                    │  (Internal/LAN) │
                                    │  192.168.100.1  │
                                    └────────┬────────┘
                                             │
                        ┌────────────────────┴────────────────────┐
                        │                                          │
                ┌───────┴───────┐                         ┌───────┴───────┐
                │  Your PC      │                         │  Other Devices│
                │  .100.10      │                         │  .100.x       │
                │  (Manual IP)  │                         │  (Manual IP)  │
                └───────────────┘                         └───────────────┘
```

## 🔐 Best Practices

1. **Change default passwords** after first boot
2. **Disable WiFi** if not needed: `sudo rfkill block wifi`
3. **Regular updates**: Update OS and VPN software monthly
4. **Monitor logs**: Check for connection issues regularly
5. **Test kill switch**: Disconnect VPN and verify no traffic passes
6. **Backup configs**: Save your configurations externally
7. **Use strong encryption**: TLS for VLESS, AES-256 for OpenVPN

## 📝 Advanced Configuration

### DHCP Server

The gateway includes a DHCP server (dnsmasq) that automatically configures connected devices.

**Default Configuration:**
- IP Range: 192.168.100.10 - 192.168.100.250
- Lease Time: 24 hours
- Gateway: 192.168.100.1
- DNS: 8.8.8.8, 1.1.1.1

**Customize DHCP Settings:**
```bash
sudo nano /etc/dnsmasq.conf

# Example changes:
dhcp-range=192.168.100.50,192.168.100.200,255.255.255.0,12h
dhcp-option=6,1.1.1.1,8.8.4.4  # Change DNS servers

# Restart after changes
sudo systemctl restart dnsmasq
```

**Reserve IP for Specific Device:**
```bash
# Add to /etc/dnsmasq.conf
dhcp-host=AA:BB:CC:DD:EE:FF,192.168.100.20,laptop

# Replace AA:BB:CC:DD:EE:FF with device MAC address
```

**View DHCP Leases:**
```bash
cat /var/lib/misc/dnsmasq.leases
```

### DNS Configuration

Edit `/opt/vpn-gateway/scripts/setup-firewall.sh` to use custom DNS servers.

### Static IP on WAN Interface

Create `/etc/network/interfaces.d/wan-static`:
```
auto eth1
iface eth1 inet static
    address YOUR_IP
    netmask 255.255.255.0
    gateway YOUR_GATEWAY
```

### Port Forwarding

To forward specific ports through VPN, add to firewall script:
```bash
iptables -t nat -A PREROUTING -i $INTERNAL_IF -p tcp --dport PORT -j DNAT --to-destination INTERNAL_IP:PORT
```

## 🆘 Support & Contributing

- Report issues on GitHub
- Pull requests welcome
- Star the repo if you find it useful!

## 📄 License

MIT License - Free to use and modify

## ⚠️ Disclaimer

Use VPNs responsibly and in accordance with local laws. This software is provided as-is without warranty.
