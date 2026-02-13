# Quick Start Guide - VPN Gateway Setup

## 🎯 What You Need

- Raspberry Pi 4B
- MicroSD card (16GB+)
- USB Ethernet adapter
- Computer with ethernet port
- Internet connection

## ⚡ 5-Minute Setup

### 1. Flash SD Card (2 minutes)

1. Download **Raspberry Pi Imager**: https://www.raspberrypi.com/software/
2. Open Raspberry Pi Imager
3. **Choose OS**: Raspberry Pi OS Lite (64-bit)
4. **Choose Storage**: Your microSD card
5. Click **⚙️ Settings**:
   - Hostname: `vpn-gateway`
   - Enable SSH
   - Username: `pi`
   - Password: (your choice)
6. Click **Write**

### 2. Add First Boot Script (1 minute)

1. **Re-insert** the microSD card after writing
2. Open the `/boot` partition
3. **Copy `firstboot.sh`** from this repository to `/boot/`
4. Eject the card

### 3. Boot Raspberry Pi (2 minutes)

1. Insert microSD card into Pi
2. **Connect ONLY the built-in ethernet** to your computer
3. Power on
4. Wait 5-10 minutes (automatic installation runs)

### 4. Access Web Interface

**Connect Your Computer:**
1. Plug ethernet cable from Pi's built-in ethernet to your computer
2. Your computer will **automatically get an IP** (192.168.100.10-250)
3. Wait 10 seconds for DHCP

**Open Browser:**
```
http://192.168.100.1
```

*No manual IP configuration needed - DHCP is automatic!*

### 5. Configure VPN

**For OpenVPN:**
1. Click **OpenVPN Config**
2. **Upload** your `.ovpn` file (click Choose File) **OR** paste content
3. Click **Save**
4. Go to Dashboard → **Start OpenVPN**

**For VLESS:**
1. Click **VLESS Config**
2. Enter: Server, Port, UUID
3. Click **Save**
4. Go to Dashboard → **Start VLESS**

## 🔌 Hardware Connections

```
[Computer] ←→ [Pi Built-in Ethernet] ←→ [Raspberry Pi] ←→ [USB Ethernet] ←→ [Router/Modem]
            192.168.100.0/24                                 VPN Only         Internet
            Internal/LAN                                     WAN              
            (Auto DHCP)                                      Kill Switch
```

**Important:**
- **Built-in ethernet** = Internal/LAN (192.168.100.1 - DHCP server)
- **USB ethernet** = WAN/Internet (VPN traffic only)
- **Kill switch active** = No unencrypted traffic passes
- **DHCP enabled** = Devices automatically get IPs (.10-.250)

## ✅ Verify It's Working

1. Dashboard shows "Active" status
2. Public IP is different from your normal IP
3. Check IP: Open http://ifconfig.me

## 💻 Use the VPN Gateway

### Method 1: Direct Connection
1. Connect device to Pi's built-in ethernet port
2. **Device automatically gets IP** (192.168.100.10-250)
3. Gateway and DNS are automatically configured
4. All traffic now goes through VPN!

### Method 2: Through a Switch
1. Connect Pi's built-in ethernet to a network switch
2. Connect your devices to the switch
3. **Devices automatically get IPs** via DHCP
4. All traffic routes through VPN automatically

## 🆘 Quick Fixes

### Can't Access 192.168.100.1?
- Check ethernet cable to built-in port
- Wait 10 seconds for DHCP to assign IP
- Check your IP: `ipconfig` (Windows) or `ip addr` (Linux)
- Should be 192.168.100.x
- Ping: `ping 192.168.100.1`

### VPN Won't Start?
- Check configuration in web interface
- Click "View Logs" to see errors
- Verify server address and credentials

### No Internet?
- Ensure USB ethernet (WAN) is connected to router/modem
- Check VPN shows "Active" status
- Verify WAN interface has IP from router
- Try stopping and restarting VPN

## 🔒 Security Notes

✅ **Kill Switch Active**: Only VPN traffic allowed on external port  
✅ **No Leaks**: If VPN drops, traffic is blocked automatically  
✅ **Encrypted Only**: No unencrypted data passes through  

## 📱 Next Steps

1. Test the kill switch (stop VPN, verify no internet)
2. Configure multiple devices
3. Set up automatic VPN selection
4. Monitor logs for issues

## 🔗 Full Documentation

See [README.md](README.md) for complete documentation, troubleshooting, and advanced configuration.

---

**That's it!** Your Raspberry Pi is now a secure VPN gateway with automatic kill switch protection. 🛡️
