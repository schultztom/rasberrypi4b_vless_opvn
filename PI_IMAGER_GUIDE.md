# Raspberry Pi Imager Setup Guide

## Overview

This guide explains how to use Raspberry Pi Imager to create a ready-to-use VPN gateway SD card.

## Why Raspberry Pi Imager?

- ✅ One-time setup - flash and forget
- ✅ Automatic installation on first boot
- ✅ No SSH or terminal knowledge required
- ✅ Configuration via web browser
- ✅ Safe and repeatable process

## Step-by-Step Process

### 1. Download Required Files

1. Download **Raspberry Pi Imager**: https://www.raspberrypi.com/software/
2. Download **firstboot.sh** from this repository

### 2. Prepare SD Card with Raspberry Pi Imager

#### Launch Raspberry Pi Imager

![Raspberry Pi Imager Screenshot]

#### Select Operating System

1. Click **"Choose OS"**
2. Select **"Raspberry Pi OS (other)"**
3. Choose **"Raspberry Pi OS Lite (64-bit)"**
   - Lite version is recommended (smaller, faster, no desktop)
   - 64-bit for better performance on Pi 4B

#### Select Storage

1. Click **"Choose Storage"**
2. Select your microSD card
3. ⚠️ **Warning**: All data on the card will be erased

#### Configure Advanced Options

1. Click the **⚙️ gear icon** (Settings)
2. Configure these settings:

**General Settings:**
```
✅ Set hostname: vpn-gateway
✅ Set username and password
   Username: pi (or your choice)
   Password: [choose strong password]
✅ Configure wireless LAN (optional)
   SSID: [your WiFi name]
   Password: [your WiFi password]
   Country: [your country code]
✅ Set locale settings
   Time zone: [your timezone]
   Keyboard layout: [your layout]
```

**Services:**
```
✅ Enable SSH
   ○ Use password authentication
```

**Options:**
```
✅ Eject media when finished
```

3. Click **"Save"**

#### Write to SD Card

1. Click **"Write"**
2. Confirm the warning
3. Wait for writing to complete (5-10 minutes)
4. Wait for verification (if enabled)

### 3. Add First Boot Script

After Raspberry Pi Imager finishes:

1. **Re-insert the microSD card** into your computer
2. Open the `/boot` or `/bootfs` partition
   - Windows: Should appear as a drive letter
   - Mac: Should mount automatically
   - Linux: Usually `/media/username/boot`
3. **Copy `firstboot.sh`** to the root of the boot partition
4. Verify the file is named exactly `firstboot.sh` (not firstboot.sh.txt)
5. **Eject the SD card safely**

### 4. First Boot Setup

#### Hardware Connections

**Before Powering On:**
1. Insert microSD card into Raspberry Pi
2. **Connect built-in ethernet port** to your computer or network switch
3. **Do NOT connect USB ethernet yet** (add after setup)

**Power On:**
1. Connect power supply
2. Pi will boot and the green LED will blink
3. Wait 5-10 minutes for automatic installation

#### What Happens During First Boot

The `firstboot.sh` script automatically:
- ✅ Updates the system
- ✅ Installs OpenVPN
- ✅ Downloads and installs Xray-core
- ✅ Sets up network interfaces
- ✅ Configures firewall with kill switch
- ✅ Installs web interface
- ✅ Configures Nginx web server
- ✅ Creates systemd services
- ✅ Sets up internal/LAN network at 192.168.100.1
- ✅ Configures **DHCP server** (auto-assigns IPs .10-.250)
- ✅ Deletes itself after completion

**Progress Indicators:**
- Green LED blinking rapidly = Disk I/O (installation running)
- SSH becomes available = Installation complete
- Web interface responds = Fully ready

### 5. Connect to Your Gateway

#### Connect Your Computer

**Simply plug in ethernet cable:**
1. Connect ethernet cable from Raspberry Pi's built-in port to your computer
2. Your computer will **automatically get an IP** (192.168.100.10-250)
3. **No manual configuration needed** - DHCP handles everything!
4. Wait 10 seconds for IP assignment

**All Operating Systems (Automatic):**
- Windows: Automatic (if set to "Obtain IP automatically")
- Mac: Automatic (if set to "Using DHCP")
- Linux: Automatic (NetworkManager handles it)

#### Test Connection

Open terminal/command prompt:
```bash
ping 192.168.100.1
```

You should see replies. If not:
- Check ethernet cable is connected to built-in port
- Wait 10 more seconds for DHCP
- Check your IP: `ipconfig` (Windows) or `ip addr` (Linux/Mac)
- Should be 192.168.100.x
- Pi has finished booting (wait longer)

#### Access Web Interface

Open your browser:
```
http://192.168.100.1
```

You should see the **VPN Gateway Control Panel**!

### 6. Connect WAN Internet

Once web interface is accessible:

1. **Plug USB ethernet adapter** into Raspberry Pi
2. **Connect USB ethernet to your router/modem** (WAN connection)
3. Wait 30 seconds for DHCP from router
4. Dashboard should show WAN interface detected

Now you can configure and start VPN services!

## Verification Checklist

After setup, verify everything works:

- [ ] Can access http://192.168.100.1
- [ ] Dashboard loads without errors
- [ ] System status shows CPU temp and uptime
- [ ] Can navigate to OpenVPN Config page
- [ ] Can navigate to VLESS Config page
- [ ] WAN interface shows in dashboard (after USB ethernet connected)

## Troubleshooting

### Can't Access Web Interface

**Check 1: Is Pi fully booted?**
```bash
ping 192.168.100.1
```
- No response = Still booting or network issue
- Responses = Pi is up, web server might not be running

**Check 2: Is web service running?**
SSH into Pi and check:
```bash
ssh pi@192.168.100.1
sudo systemctl status vpn-gateway-web
sudo systemctl status nginx
```

**Check 3: Check firewall**
```bash
sudo iptables -L -n
```
Should allow traffic on eth0 (internal interface)

### First Boot Script Didn't Run

Check if script exists:
```bash
ls -la /boot/firstboot.sh
```

If it's still there, it didn't run. Possible causes:
- Script not executable (should be, but verify)
- Script had errors (check logs)

View logs:
```bash
sudo cat /var/log/vpn-gateway-setup.log
```

Manually run:
```bash
sudo chmod +x /boot/firstboot.sh
sudo /boot/firstboot.sh
```

### Wrong Network Configuration

Reset network:
```bash
sudo /opt/vpn-gateway/scripts/detect-interfaces.sh
sudo /opt/vpn-gateway/scripts/setup-network.sh
```

### USB Ethernet Not Detected

Check connected interfaces:
```bash
ip link show
```

Re-detect:
```bash
sudo /opt/vpn-gateway/scripts/detect-interfaces.sh
cat /opt/vpn-gateway/configs/interfaces.conf
```

## Re-flashing

If you need to start over:

1. Use Raspberry Pi Imager again
2. Write a fresh OS image
3. Add firstboot.sh to /boot again
4. Boot and wait

Your configurations are saved on the SD card, so re-flashing erases everything.

## Backup Before Reflashing

If you want to save configurations:

```bash
# SSH into Pi
ssh pi@192.168.100.1

# Backup configs
cd ~
sudo tar -czf vpn-gateway-backup.tar.gz \
  /opt/vpn-gateway/configs \
  /etc/openvpn/client \
  /usr/local/etc/xray

# Copy to your computer
# Then on your computer:
scp pi@192.168.100.1:~/vpn-gateway-backup.tar.gz .
```

After re-flashing, restore:
```bash
scp vpn-gateway-backup.tar.gz pi@192.168.100.1:~
ssh pi@192.168.100.1
sudo tar -xzf ~/vpn-gateway-backup.tar.gz -C /
```

## Best Practices

1. **Test the SD card** first with a quick boot before adding firstboot.sh
2. **Write down your passwords** before flashing
3. **Use a quality SD card** (SanDisk, Samsung recommended)
4. **Keep a backup firstboot.sh** in case you need to reflash
5. **Wait the full 10 minutes** on first boot before troubleshooting

## Next Steps

After successful setup:
1. Read the [Quick Start Guide](QUICKSTART.md)
2. Configure your VPN (OpenVPN or VLESS)
3. Connect your devices
4. Test the kill switch

## Support

If you encounter issues:
1. Check `/var/log/vpn-gateway-setup.log`
2. Verify firstboot.sh is on the boot partition
3. Ensure USB ethernet adapter is compatible
4. Open an issue on GitHub with log files

---

**Congratulations!** You now have a fully automated VPN gateway setup process. 🎉
