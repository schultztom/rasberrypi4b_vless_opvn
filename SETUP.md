# Setup Guide - New User Experience

This guide shows you **exactly** what you'll see and do as a new user setting up your VPN gateway. Each step includes what to expect and what success looks like.

---

## 📦 What You'll Receive/Need

Before you start, gather these items:

```
✓ Raspberry Pi 4B board
✓ Power supply (USB-C, 5V 3A)
✓ MicroSD card (16GB or larger)
✓ USB Ethernet adapter
✓ 2x Ethernet cables
✓ Computer with SD card reader
✓ Internet connection (for your computer)
```

---

## Step 1: Preparing the SD Card

### What You'll Do
Download Raspberry Pi Imager and flash the operating system to your SD card.

### What You'll See

**1.1 - Download Raspberry Pi Imager**
- Visit: https://www.raspberrypi.com/software/
- Download for your OS (Windows/Mac/Linux)
- Install and launch the application

**1.2 - Launch Screen**
```
┌─────────────────────────────────────────┐
│   Raspberry Pi Imager v1.8.5            │
├─────────────────────────────────────────┤
│                                         │
│   [CHOOSE DEVICE]                       │
│   Raspberry Pi 4                        │
│                                         │
│   [CHOOSE OS]                           │
│   Pick your OS here                     │
│                                         │
│   [CHOOSE STORAGE]                      │
│   Select your SD card                   │
│                                         │
└─────────────────────────────────────────┘
```

**1.3 - Select Device**
- Click "CHOOSE DEVICE"
- Select: **Raspberry Pi 4**

**1.4 - Select Operating System**
- Click "CHOOSE OS"
- Scroll down and select: **Raspberry Pi OS (other)**
- Select: **Raspberry Pi OS Lite (64-bit)**
  - ℹ️ This is the recommended version (no desktop, smaller, faster)

**1.5 - Select Storage**
- Click "CHOOSE STORAGE"
- Select your SD card from the list
- ⚠️ Warning: All data will be erased!

**1.6 - Configure Settings (⚙️ Gear Icon)**

Click the **⚙️ gear icon** and you'll see:

```
┌─────────────────────────────────────────┐
│   OS Customisation                      │
├─────────────────────────────────────────┤
│                                         │
│ ✓ Set hostname                          │
│   vpn-gateway.local                     │
│                                         │
│ ✓ Set username and password             │
│   Username: pi                          │
│   Password: ************                │
│                                         │
│ ✓ Configure wireless LAN (optional)     │
│   SSID: YourWiFiName                    │
│   Password: ************                │
│   Country: US                           │
│                                         │
│ ✓ Set locale settings                   │
│   Time zone: America/New_York           │
│   Keyboard layout: us                   │
│                                         │
│ ✓ Enable SSH                            │
│   ○ Use password authentication         │
│                                         │
│         [SAVE]          [CANCEL]        │
│                                         │
└─────────────────────────────────────────┘
```

**Configure these:**
- Hostname: `vpn-gateway`
- Username: `pi` (or your choice)
- Password: Choose a strong password
- WiFi: Optional (for initial setup only)
- Locale: Your timezone and keyboard
- SSH: ✓ Enable with password authentication

**1.7 - Write to SD Card**

Click "WRITE" and you'll see:

```
┌─────────────────────────────────────────┐
│   Warning!                              │
├─────────────────────────────────────────┤
│                                         │
│   All existing data on 'SD Card'        │
│   will be erased.                       │
│                                         │
│   Are you sure you want to continue?    │
│                                         │
│         [YES]           [NO]            │
│                                         │
└─────────────────────────────────────────┘
```

Click YES and wait:

```
Writing... ████████████░░░░░░░░ 67%
Estimated time remaining: 2 minutes
```

Then:

```
Verifying... ████████████████████ 100%
Write Successful! ✓
```

**What Success Looks Like:**
- ✓ "Write Successful!" message appears
- ✓ SD card automatically ejects (or you manually eject)

---

## Step 2: Adding the Installation Script

### What You'll Do
Copy the `firstboot.sh` script to the SD card so installation runs automatically.

### What You'll See

**2.1 - Re-insert SD Card**
After writing is complete:
1. Remove the SD card
2. Wait 2 seconds
3. Re-insert the SD card

**2.2 - SD Card Partitions**

Windows will show:
```
New volumes detected:
- Drive E: (boot)        [Open this one!]
- Drive F: (rootfs)      [Ignore this]
```

Mac will show:
```
Volumes mounted:
- boot                   [Open this one!]
- rootfs                 [Ignore this]
```

**2.3 - Inside the boot Partition**

You'll see files like:
```
boot/
  ├── config.txt
  ├── cmdline.txt
  ├── bootcode.bin
  ├── start4.elf
  └── ... more files ...
```

**2.4 - Copy firstboot.sh**

Copy the `firstboot.sh` file from this repository to the `boot` folder:

```
boot/
  ├── config.txt
  ├── cmdline.txt
  ├── firstboot.sh        ← YOU ADD THIS
  ├── bootcode.bin
  └── ... other files ...
```

**What Success Looks Like:**
- ✓ `firstboot.sh` appears in the boot folder
- ✓ File size is about 15-20 KB
- ✓ Name is exactly `firstboot.sh` (not .txt or .sh.txt)

**2.5 - Safely Eject**
Right-click and select "Eject" on:
- Windows: The boot drive
- Mac: The boot volume
- Linux: Unmount both partitions

---

## Step 3: First Boot & Automatic Installation

### What You'll Do
Insert the SD card, connect ethernet, and power on. Then wait for automatic installation.

### What You'll See

**3.1 - Physical Setup**

Connect in this order:
```
1. Insert SD card into Raspberry Pi
   ▼
2. Connect Built-in Ethernet Port → Your Computer
   (or to a network switch)
   ▼
3. Connect Power Supply
   (Pi will power on automatically)
```

**Visual:**
```
                    ┌───────────────────────┐
                    │   Raspberry Pi 4B     │
                    │                       │
  [Ethernet Cable]──┤  [Built-in Ethernet]  │
  to Computer       │                       │
                    │  [USB Ports] (empty)  │
                    │                       │
  [Power Cable]─────┤  [USB-C Power]        │
                    │                       │
                    └───────────────────────┘
```

**3.2 - LED Activity During Boot**

```
Seconds 0-10:    Red LED: Solid ON (Power)
                 Green LED: OFF

Seconds 10-30:   Red LED: Solid ON
                 Green LED: Blinking slowly (booting)

Seconds 30-600:  Red LED: Solid ON
                 Green LED: Blinking rapidly (installation running!)
                 
                 ⏳ This is when firstboot.sh is working
                    Installing packages, configuring system...
                    Be patient - takes 5-10 minutes
```

**3.3 - What's Happening Inside**

While you wait, the Pi is doing this:

```
[00:00] System boot started...
[00:30] firstboot.sh script detected and started
[01:00] Updating package lists... ✓
[02:00] Installing OpenVPN... ✓
[03:00] Installing Xray-core... ✓
[04:30] Installing Python Flask... ✓
[05:00] Installing Nginx web server... ✓
[06:00] Detecting network interfaces... ✓
        - Internal: eth0 (built-in)
        - WAN: Not connected yet
[07:00] Configuring internal network (192.168.100.1)... ✓
[08:00] Setting up firewall (kill switch)... ✓
[09:00] Creating systemd services... ✓
[10:00] Starting web interface... ✓
[10:30] firstboot.sh deletes itself... ✓
[11:00] System ready! ✓
```

**3.4 - How to Know Installation is Complete**

Green LED activity:
```
Before completion:  Blinking rapidly ████░░████░░████░░
After completion:   Blinking normally ███░░░░███░░░░███░░░░
```

Or test with ping (next step).

**What Success Looks Like:**
- ✓ Green LED stops rapid blinking (after 5-10 minutes)
- ✓ Pi responds to network requests
- ✓ SSH is available (if you need it)

---

## Step 4: Connecting Your Computer

### What You'll Do
Connect ethernet cable and wait for automatic IP configuration via DHCP.

### What You'll See

**4.1 - Physical Connection**

Simply plug in the ethernet cable:
1. Connect ethernet cable from Raspberry Pi's built-in port to your computer
2. Your computer will **automatically get an IP address**
3. **No manual configuration needed - DHCP handles everything!**

**4.2 - Automatic IP Configuration**

Your operating system will automatically receive network settings from the Pi's DHCP server:

**Windows - What You'll See:**
```
Ethernet adapter Ethernet:
   Connection-specific DNS Suffix  . :
   IPv4 Address. . . . . . . . . . . : 192.168.100.123
   Subnet Mask . . . . . . . . . . . : 255.255.255.0
   Default Gateway . . . . . . . . . : 192.168.100.1
   DNS Servers . . . . . . . . . . . : 8.8.8.8
```

**Mac - What You'll See:**
```
Status: Connected
IP Address: 192.168.100.145
Subnet Mask: 255.255.255.0
Router: 192.168.100.1
DNS Server: 8.8.8.8
```

**Linux - What You'll See:**
```bash
$ ip addr show eth0
eth0: <BROADCAST,MULTICAST,UP,LOWER_UP>
    inet 192.168.100.167/24 brd 192.168.100.255 scope global dynamic eth0
       valid_lft 86386sec preferred_lft 86386sec
```

**4.3 - Wait for DHCP**

Typical wait times for automatic configuration:
- Windows: 5-10 seconds
- Mac: 2-5 seconds  
- Linux: 3-8 seconds

You'll know it's working when:
- Network icon shows "Connected"
- No yellow warning triangles
- Network settings show an IP in range 192.168.100.10-250

**4.4 - Verify IP Address**

Check that you got an IP automatically:

**Windows:**
```cmd
> ipconfig

Ethernet adapter Ethernet:
   IPv4 Address. . . . . . . . . . . : 192.168.100.123
   Subnet Mask . . . . . . . . . . . : 255.255.255.0
   Default Gateway . . . . . . . . . : 192.168.100.1
```

**Mac/Linux:**
```bash
$ ip addr show | grep 192.168.100
    inet 192.168.100.123/24 brd 192.168.100.255 scope global dynamic eth0
```

**4.5 - Test Connection**

Open Command Prompt/Terminal:

```
> ping 192.168.100.1

Pinging 192.168.100.1 with 32 bytes of data:
Reply from 192.168.100.1: bytes=32 time=1ms TTL=64
Reply from 192.168.100.1: bytes=32 time=1ms TTL=64
Reply from 192.168.100.1: bytes=32 time=1ms TTL=64

Ping statistics for 192.168.100.1:
    Packets: Sent = 3, Received = 3, Lost = 0 (0% loss)
```

**What Success Looks Like:**
- ✓ Ping replies received (no "Request timed out")
- ✓ Response time under 5ms
- ✓ 0% packet loss

---

## Step 5: Accessing the Web Interface

### What You'll Do
Open your web browser and access the VPN gateway control panel.

### What You'll See

**5.1 - Open Browser**

Type in the address bar:
```
http://192.168.100.1
```

**5.2 - First Load (If Not Ready)**

If installation is still running:
```
┌─────────────────────────────────────────┐
│                                         │
│   Unable to connect to 192.168.100.1    │
│                                         │
│   The connection timed out              │
│                                         │
└─────────────────────────────────────────┘
```

Wait 2 more minutes and try again.

**5.3 - Successful Connection**

When ready, you'll see:

```
┌─────────────────────────────────────────────────────────┐
│  VPN Gateway Control Panel                    🔐       │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  📊 System Status                                       │
│  ─────────────────────────────────────────────────────│
│  Status:        🟢 Online                              │
│  CPU Temp:      45.2°C                                 │
│  Memory:        512 MB / 2048 MB (25%)                 │
│  Uptime:        12 minutes                             │
│                                                         │
│  🌐 Network Status                                      │
│  ─────────────────────────────────────────────────────│
│  Internal IP:   192.168.100.1                          │
│  WAN IP:        Not Connected                          │
│  Public IP:     Not Available                          │
│                                                         │
│  🔒 VPN Status                                          │
│  ─────────────────────────────────────────────────────│
│  OpenVPN:       ⭕ Not Configured                       │
│  VLESS:         ⭕ Not Configured                       │
│                                                         │
│  ⚙️ Quick Actions                                       │
│  ─────────────────────────────────────────────────────│
│  [Configure OpenVPN]  [Configure VLESS]                │
│                                                         │
│  Navigation                                             │
│  [Dashboard]  [OpenVPN Config]  [VLESS Config]         │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

**What Success Looks Like:**
- ✓ Dashboard loads with system information
- ✓ Status shows "Online"
- ✓ CPU temperature displays
- ✓ Navigation links work

---

## Step 6: Connecting WAN (Internet)

### What You'll Do
Connect the USB ethernet adapter to provide internet access for VPN.

### What You'll See

**6.1 - Physical Connection**

```
                    ┌───────────────────────┐
[Ethernet Cable]────┤  [Built-in Ethernet]  │─── To Computer
to Router/Modem     │   Raspberry Pi 4B     │    (192.168.100.1)
                    │                       │
         ┌──────────┤  [USB Ethernet        │
         │  USB     │   Adapter]            │
         └──────────┤                       │
                    │  [USB-C Power]        │─── Power Supply
                    └───────────────────────┘
```

**6.2 - Before Connection**

Dashboard shows:
```
🌐 Network Status
─────────────────────────────────────────────────────
Internal IP:   192.168.100.1
WAN IP:        Not Connected          ← No internet
Public IP:     Not Available
```

**6.3 - After Connection**

Wait 30 seconds, then refresh the dashboard:

```
🌐 Network Status
─────────────────────────────────────────────────────
Internal IP:   192.168.100.1
WAN IP:        192.168.1.123         ← Got IP from router!
Public IP:     203.0.113.45          ← But this is your real IP
```

**What Success Looks Like:**
- ✓ WAN IP shows an address (got DHCP from router)
- ✓ Public IP displays (can reach internet)
- ✓ System now has internet connectivity

---

## Step 7: Configuring OpenVPN

### What You'll Do
Add your OpenVPN server configuration.

### What You'll See

**7.1 - Navigate to OpenVPN Config**

Click **[Configure OpenVPN]** or **[OpenVPN Config]** tab:

```
┌─────────────────────────────────────────────────────────┐
│  VPN Gateway - OpenVPN Configuration          🔐       │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  OpenVPN Configuration                                  │
│  Upload your .ovpn file or paste the content directly.  │
│  ─────────────────────────────────────────────────────│
│                                                         │
│      [📁 Upload File]      [📋 Paste Content]          │
│                                                         │
│  Choose .ovpn file:                                     │
│  ┌─────────────────────────────────────────────────┐  │
│  │ [Choose File]  No file chosen                   │  │
│  └─────────────────────────────────────────────────┘  │
│                                                         │
│  After selecting:                                       │
│  Selected: my-vpn.ovpn (5.23 KB)                       │
│                                                         │
│        [Save Configuration]             [Cancel]        │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

**Alternative: Paste Content Mode**

If you click **[📋 Paste Content]**, you'll see:

```
┌─────────────────────────────────────────────────────────┐
│  VPN Gateway - OpenVPN Configuration          🔐       │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  OpenVPN Configuration                                  │
│  Upload your .ovpn file or paste the content directly.  │
│  ─────────────────────────────────────────────────────│
│                                                         │
│      [📁 Upload File]      [📋 Paste Content]          │
│                                                         │
│  OpenVPN Config (.ovpn file content):                   │
│  ┌─────────────────────────────────────────────────┐  │
│  │ client                                          │  │
│  │ dev tun                                         │  │
│  │ proto udp                                       │  │
│  │ remote vpn.example.com 1194                     │  │
│  │ resolv-retry infinite                           │  │
│  │ nobind                                          │  │
│  │ persist-key                                     │  │
│  │ persist-tun                                     │  │
│  │ cipher AES-256-CBC                              │  │
│  │ auth SHA256                                     │  │
│  │ verb 3                                          │  │
│  │ <ca>                                            │  │
│  │ -----BEGIN CERTIFICATE-----                     │  │
│  │ ...                                             │  │
│  └─────────────────────────────────────────────────┘  │
│                                                         │
│        [Save Configuration]             [Cancel]        │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

**How to Use:**

**Method 1: Upload File (Recommended)**
1. Click **[📁 Upload File]** (selected by default)
2. Click **[Choose File]**
3. Navigate to your .ovpn file and select it
4. You'll see "Selected: filename.ovpn (X.XX KB)"
5. Click **[Save Configuration]**

**Method 2: Paste Content**
1. Click **[📋 Paste Content]**
2. Open your .ovpn file in a text editor (Notepad, TextEdit, etc.)
3. Copy all the content (Ctrl+A, Ctrl+C)
4. Paste into the text area
5. Click **[Save Configuration]**

**7.2 - After Saving**

```
✓ Configuration saved successfully!
OpenVPN is now ready to use.
Return to Dashboard to start the connection.

        [Go to Dashboard]
```

**What Success Looks Like:**
- ✓ "Configuration saved successfully" message
- ✓ No error messages
- ✓ Can navigate back to dashboard

---

## Step 7B: Configuring VLESS (Alternative to OpenVPN)

### What You'll Do
Configure VLESS/Xray protocol as an alternative to OpenVPN. You can configure both and switch between them.

### What You'll See

**7B.1 - Navigate to VLESS Config**

Click **[Configure VLESS]** or **[VLESS Config]** tab:

```
┌─────────────────────────────────────────────────────────┐
│  VPN Gateway - VLESS Configuration               🔐    │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  VLESS/Xray Server Configuration                        │
│  ─────────────────────────────────────────────────────│
│                                                         │
│  Server Address:                                        │
│  ┌─────────────────────────────────────────────────┐  │
│  │ example.com                                     │  │
│  └─────────────────────────────────────────────────┘  │
│                                                         │
│  Port:                                                  │
│  ┌─────────────────────────────────────────────────┐  │
│  │ 443                                             │  │
│  └─────────────────────────────────────────────────┘  │
│                                                         │
│  UUID (User ID):                                        │
│  ┌─────────────────────────────────────────────────┐  │
│  │ 12345678-1234-1234-1234-123456789abc            │  │
│  └─────────────────────────────────────────────────┘  │
│                                                         │
│  Transport Protocol:                                    │
│  ┌─────────────────────────────────────────────────┐  │
│  │ tcp         ▼                                   │  │
│  └─────────────────────────────────────────────────┘  │
│  Options: tcp, ws (WebSocket), grpc                     │
│                                                         │
│  Security/TLS:                                          │
│  ┌─────────────────────────────────────────────────┐  │
│  │ tls         ▼                                   │  │
│  └─────────────────────────────────────────────────┘  │
│  Options: none, tls, reality                            │
│                                                         │
│  WebSocket Path (if transport=ws):                      │
│  ┌─────────────────────────────────────────────────┐  │
│  │ /path                                           │  │
│  └─────────────────────────────────────────────────┘  │
│                                                         │
│        [Save Configuration]       [Test Connection]    │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

### Understanding VLESS URLs

**7B.2 - If You Have a vless:// URL**

Your VPN provider gives you a URL that looks like:
```
vless://12345678-1234-1234-1234-123456789abc@example.com:443?encryption=none&security=tls&type=ws&path=/path#MyVPN
```

**How to Decode This URL:**

```
vless://[UUID]@[SERVER]:[PORT]?[PARAMETERS]#[NAME]

Breaking it down:
┌────────────────────────────────────────────────────────────┐
│ vless://                          Protocol identifier      │
│         12345678-...-123456789abc UUID (copy this!)       │
│                                  @                         │
│                                   example.com  Server      │
│                                              :             │
│                                               443  Port    │
│                                                  ?         │
│                                                   encryption=none
│                                                   security=tls
│                                                   type=ws
│                                                   path=/path
│                                                           #
│                                                            MyVPN
└────────────────────────────────────────────────────────────┘
```

**7B.3 - Extracting Information from URL**

From this example URL:
```
vless://12345678-1234-1234-1234-123456789abc@example.com:443?encryption=none&security=tls&type=ws&path=/ray#MyServer
```

**Extract these values:**

| Field | Value from URL | What to Enter |
|-------|----------------|---------------|
| **Server Address** | `example.com` | example.com |
| **Port** | `443` | 443 |
| **UUID** | `12345678-1234-1234-1234-123456789abc` | 12345678-1234-1234-1234-123456789abc |
| **Transport** | `type=ws` | ws (WebSocket) |
| **Security** | `security=tls` | tls |
| **WS Path** | `path=/ray` | /ray |

**7B.4 - Complete Configuration Example**

**Example 1: WebSocket with TLS (Most Common)**
```
vless://a1b2c3d4-1234-5678-90ab-cdef12345678@vpn.example.com:443?type=ws&security=tls&path=/websocket

Fill in form:
┌─────────────────────────────────────────────────────────┐
│  Server Address:   [vpn.example.com               ]    │
│  Port:             [443                            ]    │
│  UUID:             [a1b2c3d4-1234-5678-90ab-cdef12345678] │
│  Transport:        [ws (WebSocket)   ▼             ]    │
│  Security:         [tls              ▼             ]    │
│  WS Path:          [/websocket                     ]    │
└─────────────────────────────────────────────────────────┘
```

**Example 2: TCP with TLS (Simple)**
```
vless://b2c3d4e5-2345-6789-01bc-def123456789@proxy.example.net:8443?type=tcp&security=tls

Fill in form:
┌─────────────────────────────────────────────────────────┐
│  Server Address:   [proxy.example.net             ]    │
│  Port:             [8443                           ]    │
│  UUID:             [b2c3d4e5-2345-6789-01bc-def123456789] │
│  Transport:        [tcp              ▼             ]    │
│  Security:         [tls              ▼             ]    │
│  WS Path:          [                               ]    │
│                    (leave empty for TCP)                │
└─────────────────────────────────────────────────────────┘
```

**Example 3: gRPC with TLS (Advanced)**
```
vless://c3d4e5f6-3456-7890-12cd-ef1234567890@grpc.example.org:443?type=grpc&security=tls&serviceName=myservice

Fill in form:
┌─────────────────────────────────────────────────────────┐
│  Server Address:   [grpc.example.org               ]    │
│  Port:             [443                            ]    │
│  UUID:             [c3d4e5f6-3456-7890-12cd-ef1234567890] │
│  Transport:        [grpc             ▼             ]    │
│  Security:         [tls              ▼             ]    │
│  Service Name:     [myservice                      ]    │
│                    (for gRPC only)                      │
└─────────────────────────────────────────────────────────┘
```

**7B.5 - Common Transport Types Explained**

**TCP (tcp):**
- Simplest and most reliable
- Good for stable connections
- Use when: You want maximum compatibility
```
Best for: General use, stable networks
Example: vless://UUID@server.com:443?type=tcp&security=tls
```

**WebSocket (ws):**
- Looks like HTTPS traffic
- Better for bypassing restrictions
- Use when: Regular VPN ports are blocked
```
Best for: Restrictive networks, looks like web traffic
Example: vless://UUID@server.com:443?type=ws&path=/ray&security=tls
Requires: Path parameter (e.g., /ray, /websocket, /path)
```

**gRPC (grpc):**
- Modern protocol, very efficient
- Excellent performance
- Use when: Provider supports it
```
Best for: High performance, modern servers
Example: vless://UUID@server.com:443?type=grpc&serviceName=myservice&security=tls
Requires: Service name parameter
```

**7B.6 - Security/TLS Options**

**none:**
- No encryption (not recommended!)
- Only use for testing locally
```
Use when: Testing only, never for production
```

**tls:**
- Standard TLS encryption (RECOMMENDED)
- Most common and secure
```
Use when: Provider supports TLS (most do)
Port typically: 443, 8443
```

**reality:**
- Advanced anti-detection
- Mimics legitimate websites
- Only if provider explicitly supports it
```
Use when: Maximum stealth required
Requires: Additional configuration from provider
```

**7B.7 - Filling Out the Form**

Step-by-step:

1. **Paste your vless:// URL** in a text editor
2. **Copy UUID** (between `://` and `@`)
   - Should be format: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
3. **Copy Server** (between `@` and `:`)
   - Example: vpn.example.com or 203.0.113.45
4. **Copy Port** (after `:`)
   - Common: 443, 8443, 80, 10086
5. **Find type=** in URL
   - Look for: type=tcp, type=ws, or type=grpc
6. **Find security=** in URL
   - Look for: security=none, security=tls, security=reality
7. **If WebSocket: Find path=**
   - Example: path=/ray or path=/websocket
8. **Click Save Configuration**

**7B.8 - After Saving**

```
✓ VLESS Configuration saved successfully!
Xray is now ready to use.
Return to Dashboard to start the connection.

        [Go to Dashboard]
```

**What Success Looks Like:**
- ✓ "Configuration saved successfully" message
- ✓ All fields accepted (no validation errors)
- ✓ Can return to dashboard

**7B.9 - Common Configuration Errors**

**Error: Invalid UUID format**
```
❌ UUID must be in format: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
```
**Fix:** Ensure UUID has 5 groups separated by hyphens, all lowercase

**Error: Server address cannot be resolved**
```
❌ Cannot resolve hostname: example.com
```
**Fix:** Check spelling, ensure WAN is connected, try IP address instead

**Error: Missing WebSocket path**
```
❌ WebSocket transport requires a path parameter
```
**Fix:** Add path (like /ray, /websocket, or /path from your URL)

---

## Step 8: Starting the VPN

### What You'll Do
Return to dashboard and start the VPN connection.

### What You'll See

**8.1 - Dashboard with Config Ready**

You can have OpenVPN, VLESS, or both configured:

```
🔒 VPN Status
─────────────────────────────────────────────────────
OpenVPN:       🟡 Configured, Stopped
VLESS:         🟡 Configured, Stopped

⚙️ Quick Actions
─────────────────────────────────────────────────────
[Start OpenVPN]  [Start VLESS]  [Stop All VPNs]
```

**Choose which VPN to start:**
- **Start OpenVPN** - Use your OpenVPN server
- **Start VLESS** - Use your VLESS/Xray server
- You can only run ONE at a time (they switch automatically)

**8.2 - Click Start OpenVPN (or Start VLESS)**

Button changes:
```
[Starting OpenVPN...]  (grayed out, loading)
```

**8.3 - Connection Process**

Status updates automatically:

**For OpenVPN:**
```
🔒 VPN Status
─────────────────────────────────────────────────────
OpenVPN:       🟡 Connecting...

Connection log:
• Resolving server address...
• Connecting to vpn.example.com:1194...
• TLS handshake...
• Cipher negotiation...
• Route setup...
```

**For VLESS:**
```
🔒 VPN Status
─────────────────────────────────────────────────────
VLESS:         🟡 Connecting...

Connection log:
• Starting Xray-core...
• Resolving server address...
• Establishing VLESS connection to example.com:443...
• TLS handshake (if enabled)...
• Proxy tunnel established...
```

**8.4 - Connected Successfully**

**OpenVPN Connected:**
```
🔒 VPN Status
─────────────────────────────────────────────────────
OpenVPN:       🟢 Connected                    ← Success!
VLESS:         ⭕ Not Running

🌐 Network Status
─────────────────────────────────────────────────────
Internal IP:   192.168.100.1
WAN IP:        192.168.1.123
Public IP:     198.51.100.42         ← Changed! (VPN server IP)

⚙️ Quick Actions
─────────────────────────────────────────────────────
[Stop All VPNs]  [Switch to VLESS]
```

**VLESS Connected:**
```
🔒 VPN Status
─────────────────────────────────────────────────────
OpenVPN:       ⭕ Not Running
VLESS:         🟢 Connected                    ← Success!

🌐 Network Status
─────────────────────────────────────────────────────
Internal IP:   192.168.100.1
WAN IP:        192.168.1.123
Public IP:     203.0.113.67         ← Changed! (VLESS server IP)

⚙️ Quick Actions
─────────────────────────────────────────────────────
[Stop All VPNs]  [Switch to OpenVPN]
```

**What Success Looks Like:**
- ✓ Status shows "Connected" with green indicator
- ✓ Public IP changed to VPN server location
- ✓ Connection log shows no errors

---

## Step 9: Testing Your VPN

### What You'll Do
Verify your traffic is going through the VPN.

### What You'll See

**9.1 - Check Your IP**

Open a new browser tab and visit:
```
http://ifconfig.me
```

or
```
http://whatismyip.com
```

**Before VPN:**
```
Your IP Address: 203.0.113.45
Location: Your City, Your Country
ISP: Your Internet Provider
```

**After VPN:**
```
Your IP Address: 198.51.100.42
Location: VPN Server City, VPN Server Country
ISP: VPN Provider Name
```

**9.2 - Test Kill Switch**

Go back to the dashboard and click **[Stop All VPNs]**

```
🔒 VPN Status
─────────────────────────────────────────────────────
OpenVPN:       🔴 Stopped
VLESS:         ⭕ Not Configured
```

Now try to browse any website:

```
┌─────────────────────────────────────────┐
│   This site can't be reached            │
│                                         │
│   ERR_CONNECTION_TIMED_OUT              │
└─────────────────────────────────────────┘
```

**This is correct!** The kill switch is working - no unencrypted traffic can pass!

**What Success Looks Like:**
- ✓ With VPN: Internet works, IP shows VPN server location
- ✓ Without VPN: No internet access (kill switch blocking)
- ✓ VPN protects all devices connected to internal port

---

## Step 10: Using Multiple Devices

### What You'll Do
Connect other devices to use the VPN gateway.

### What You'll See

**10.1 - Connecting Another Device**

Connect any device to the Pi's built-in ethernet port:
- Via direct cable
- Via network switch
- Via WiFi router connected to Pi

**10.2 - Configure Each Device**

**All devices automatically get IPs via DHCP!**

When you connect devices, they will automatically receive:
- IP: 192.168.100.x (automatically assigned from range .10-.250)
- Gateway: 192.168.100.1 (automatic)
- DNS: 8.8.8.8, 1.1.1.1 (automatic)

**Example automatic assignments you might see:**

**Device 1 (Your Computer):**
- IP: 192.168.100.123 (auto-assigned by DHCP)
- Gateway: 192.168.100.1 (automatic)

**Device 2 (Laptop):**
- IP: 192.168.100.145 (auto-assigned by DHCP)
- Gateway: 192.168.100.1 (automatic)

**Device 3 (Gaming Console):**
- IP: 192.168.100.178 (auto-assigned by DHCP)
- Gateway: 192.168.100.1 (automatic)

**Important:** Just plug in and wait 10 seconds - no manual configuration needed!

**10.3 - Test from Each Device**

All devices should:
- ✓ Be able to ping 192.168.100.1
- ✓ Access web interface at http://192.168.100.1
- ✓ Have internet through VPN (when VPN is running)
- ✓ Have no internet when VPN is stopped (kill switch)

---

## What You've Accomplished

After completing this setup, you now have:

✓ **Raspberry Pi 4B VPN Gateway** - Fully functional  
✓ **Web Interface** - Easy configuration at http://192.168.100.1  
✓ **OpenVPN Configured** - Ready to connect  
✓ **Kill Switch Active** - No unencrypted traffic can escape  
✓ **Multiple Devices** - Can all use the VPN gateway  
✓ **Secure Network** - All traffic encrypted through VPN  

---

## Quick Reference

### Access Points
- **Web Interface:** http://192.168.100.1
- **SSH Access:** ssh pi@192.168.100.1

### Network Configuration
- **Gateway IP:** 192.168.100.1
- **Client IPs:** 192.168.100.2-254 (choose any)
- **Subnet Mask:** 255.255.255.0
- **DNS:** 8.8.8.8, 8.8.4.4

### Physical Ports
- **Built-in Ethernet:** Internal/LAN network (to your devices)
- **USB Ethernet:** WAN (to router/modem for internet)

### Common Commands
- **Check if Pi is responding:** `ping 192.168.100.1`
- **Check your public IP:** Visit http://ifconfig.me
- **SSH into Pi:** `ssh pi@192.168.100.1`

---

## Troubleshooting Visual Guide

### Problem: Can't access 192.168.100.1

**What you see:**
```
⚠️ Connection timed out
Unable to reach 192.168.100.1
```

**Check:**
1. Ethernet cable connected to built-in port? (not USB)
2. Computer IP set to 192.168.100.x?
3. Pi has been powered on for 10+ minutes?
4. Ping responds: `ping 192.168.100.1`?

### Problem: VPN won't connect

**What you see (OpenVPN):**
```
🔴 OpenVPN: Connection Failed
Error: Cannot resolve hostname
```

**What you see (VLESS):**
```
🔴 VLESS: Connection Failed
Error: Xray-core failed to start
Error: Connection timeout to server
```

**Check:**
1. WAN ethernet connected to router?
2. WAN has IP address? (check dashboard)
3. Configuration has correct server address?
4. For VLESS: UUID format correct (xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx)?
5. For VLESS WebSocket: Path is correct (starts with /)?
6. Router/modem has internet connection?
7. Server port is in firewall rules (kill switch allows it)?

### Problem: No internet with VPN

**What you see:**
```
🟢 OpenVPN: Connected
But websites won't load
```

**Check:**
1. Dashboard shows "Connected" status?
2. Public IP changed to VPN server IP?
3. DNS working: `nslookup google.com`?
4. Try different VPN server

---

## Next Steps

Now that your VPN gateway is set up:

1. **Configure Both VPN Types** - Set up both OpenVPN and VLESS, switch as needed
2. **Test Different Servers** - Try different VPN servers for best performance
3. **Add more devices** - Connect your whole network
4. **Monitor logs** - Check VPN performance via web interface
5. **Test kill switch** - Verify security regularly (stop VPN, confirm no internet)
6. **Backup config** - Save your VPN settings externally
7. **Optimize transport** - For VLESS, try different transport types (TCP vs WebSocket vs gRPC)

See [README.md](README.md) for advanced configuration options.

---

**Congratulations! Your VPN gateway is ready to use! 🎉**
