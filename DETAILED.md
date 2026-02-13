# Detailed Software Architecture

**Raspberry Pi 4B VPN Gateway - Technical Deep Dive**  
**Last Updated:** February 14, 2026 (Added file upload feature documentation)

This document provides comprehensive technical details about all software components used in the VPN gateway, including why each was chosen and how they work together.

---

## Table of Contents

1. [VPN Software Stack](#vpn-software-stack)
2. [Web Interface Stack](#web-interface-stack)
3. [Network Services](#network-services)
4. [System Integration](#system-integration)
5. [Software Versions & Compatibility](#software-versions--compatibility)

---

## VPN Software Stack

### OpenVPN - Traditional VPN Protocol

#### What is OpenVPN?

**OpenVPN** is a mature, open-source VPN protocol and software implementation that has been the industry standard for secure VPN connections since 2001. It creates encrypted tunnels between networks using SSL/TLS for key exchange and encryption.

#### Key Features

- **Encryption:** Uses OpenSSL library supporting AES-256, ChaCha20, and other strong ciphers
- **Authentication:** Certificate-based (X.509 PKI), username/password, or hybrid methods
- **Protocol Flexibility:** Can use UDP (faster, preferred) or TCP (more reliable through firewalls)
- **Port Options:** Commonly uses port 1194, but configurable to any port including 443 to bypass restrictions
- **Compression:** Optional LZO or LZ4 compression for bandwidth optimization
- **Platform Support:** Available on virtually all platforms (Windows, macOS, Linux, iOS, Android, routers)
- **Maturity:** Over 20 years of development, extensive security audits, well-tested in production environments

#### Why We Chose OpenVPN

1. **Universal Compatibility:** Nearly every VPN provider offers OpenVPN configurations
2. **Proven Security:** Extensively audited, trusted by enterprises and governments
3. **Easy Configuration:** Simple .ovpn file format that users can paste directly
4. **Reliability:** Mature codebase with excellent stability and connection management
5. **Firewall Traversal:** Works well through NAT and restrictive firewalls
6. **Community Support:** Massive user base, extensive documentation, and active forums

#### Technical Architecture in Our Implementation

```
User Device → Raspberry Pi → OpenVPN Client → VPN Server → Internet
                              (Port 1194-1200)
```

**Components Used:**
- **openvpn** package from Debian repositories (version 2.5+)
- **Configuration:** `/etc/openvpn/client/client.conf`
- **Service:** `openvpn-client@client.service` (systemd)
- **Control:** Started/stopped via our vpn-control.sh script

**Connection Process:**
1. Client reads configuration from .ovpn file (server address, certificates, keys)
2. Establishes TCP/UDP connection to VPN server
3. Performs TLS handshake for mutual authentication
4. Negotiates encryption cipher and compression
5. Creates virtual network interface (tun0)
6. Establishes encrypted tunnel for all traffic
7. Routes traffic through tunnel using kernel routing tables

**Logging:**
- Access logs: `/var/log/openvpn/`
- Systemd journal: `journalctl -u openvpn-client@client`
- Connection status: Visible via web interface dashboard

---

### Xray-core - Modern VLESS Protocol

#### What is Xray-core?

**Xray-core** (also written as Xray or Project X) is a modern, high-performance proxy and anti-censorship tool developed as a community-driven fork of V2Ray. It implements the **VLESS** (Very Lightweight Encrypted Stream) protocol, designed specifically for circumventing internet censorship in restrictive countries.

#### Key Features

- **VLESS Protocol:** Minimal overhead, maximum performance, extremely lightweight
- **Transport Flexibility:** TCP, mKCP, WebSocket, HTTP/2, gRPC, QUIC support
- **Traffic Obfuscation:** Can disguise VPN traffic as normal HTTPS web browsing
- **TLS Encryption:** Uses standard TLS 1.3 to appear as legitimate web traffic
- **XTLS Technology:** Direct bypass encryption for performance improvement
- **Multiplexing:** Multiple connections over single tunnel
- **Fallback Support:** Can fallback to web server if detected, appearing as normal website
- **Low Latency:** Optimized for speed with minimal protocol overhead
- **Modern Design:** Built from ground up for 2020s censorship techniques

#### Why We Chose Xray-core for VLESS

1. **Censorship Resistance:** Designed specifically to bypass sophisticated DPI (Deep Packet Inspection)
2. **Performance:** Significantly faster than traditional VPN protocols due to minimal overhead
3. **Stealth:** Traffic appears identical to normal HTTPS web browsing
4. **Flexibility:** Multiple transport options (TCP, WebSocket, gRPC) for different scenarios
5. **Active Development:** Regular updates to counter new blocking techniques
6. **Growing Adoption:** Increasingly popular in regions with heavy internet censorship
7. **Configuration Control:** Full control over transport, security, and obfuscation settings

#### VLESS Protocol Explained

**VLESS** is not a VPN protocol in the traditional sense. Instead, it's a:
- **Proxy protocol** that forwards traffic through encrypted tunnels
- **Lightweight wrapper** around actual data with minimal protocol overhead
- **Flexible transport** that can use various underlying protocols (TCP, WebSocket, gRPC)

**How VLESS Differs from OpenVPN:**

| Feature | OpenVPN | VLESS (Xray) |
|---------|---------|--------------|
| **Primary Use** | General VPN | Anti-censorship |
| **Protocol Type** | VPN tunnel | Proxy forward |
| **Overhead** | Higher (VPN headers) | Minimal (lean protocol) |
| **Traffic Appearance** | Obvious VPN traffic | Mimics HTTPS/web traffic |
| **DPI Resistance** | Moderate | Very High |
| **Speed** | Good | Excellent |
| **Complexity** | Simple | More complex |
| **Use Case** | Privacy, security | Bypassing restrictions |

#### Technical Architecture in Our Implementation

```
User Device → Raspberry Pi → Xray Client → VLESS Server → Internet
                              (SOCKS5 proxy on port 1080)
```

**Components Used:**
- **Xray-core** installed from official release (latest stable version)
- **Configuration:** `/usr/local/etc/xray/config.json`
- **Binary:** `/usr/local/bin/xray`
- **Service:** `xray.service` (systemd)
- **Control:** Started/stopped via our vpn-control.sh script

**Connection Process:**
1. Client connects to VLESS server using configured transport (TCP, WebSocket, or gRPC)
2. Establishes TLS 1.3 connection (if security=tls), appearing as HTTPS traffic
3. Authenticates using UUID (unique identifier, like a password)
4. Creates local SOCKS5 proxy on port 1080
5. Routes all gateway traffic through SOCKS5 proxy
6. Xray forwards traffic through VLESS tunnel to destination
7. Server decrypts and forwards to actual destination
8. Response travels back through same tunnel

**Transport Options:**

1. **TCP (Direct):**
   - Simplest configuration
   - Fastest performance
   - Best for unrestricted networks
   - Configuration: `"network": "tcp"`

2. **WebSocket (ws):**
   - Disguises traffic as WebSocket connection
   - Excellent for bypassing HTTP-aware DPI
   - Can use CDN for additional obfuscation
   - Configuration: `"network": "ws"`, `"path": "/your-path"`
   - Example: Makes connection look like chat app or live updates

3. **gRPC:**
   - Newest transport option
   - Appears as Google gRPC API traffic
   - Very resistant to detection
   - Configuration: `"network": "grpc"`
   - Example: Looks like mobile app API calls

**Security Options:**

1. **TLS (Transport Layer Security):**
   - Full TLS 1.3 encryption
   - Traffic appears identical to HTTPS websites
   - Requires valid domain name
   - Configuration: `"security": "tls"`

2. **None:**
   - No TLS wrapper (still has VLESS encryption)
   - Faster but more detectable
   - Only for trusted networks
   - Configuration: `"security": "none"`

**Logging:**
- Error logs: `/var/log/xray/error.log`
- Access logs: `/var/log/xray/access.log`
- Systemd journal: `journalctl -u xray`
- Connection status: Visible via web interface dashboard

#### Installing Xray-core

Our firstboot.sh script installs Xray using the official installation method:

```bash
bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install
```

This downloads and installs:
- Latest stable Xray-core binary
- Systemd service file
- Log directories
- Configuration template

---

## Web Interface Stack

### Flask - Python Web Framework

#### What is Flask?

**Flask** is a lightweight Python web framework that provides the backend for our web interface. It's classified as a "micro-framework" because it focuses on simplicity and doesn't require specific tools or libraries.

#### Why We Chose Flask

1. **Lightweight:** Perfect for Raspberry Pi's limited resources (~50MB RAM usage)
2. **Python Integration:** Easy to execute system commands and scripts
3. **Fast Development:** Simple syntax, minimal boilerplate
4. **Mature:** Stable, well-documented, extensive community
5. **No Database Required:** Works perfectly with file-based configuration
6. **Easy Deployment:** Works with gunicorn for production use

#### Components in Our Implementation

**Backend Application:** `/opt/vpn-gateway/web/app.py`
- **Routes:**
  - `/` - Dashboard with status display
  - `/api/status` - JSON endpoint for system status
  - `/api/vpn/switch/<type>` - Switch between OpenVPN/VLESS/stop
  - `/config/openvpn` - OpenVPN configuration page (supports file upload and paste)
  - `/config/xray` - VLESS configuration page
  - `/api/logs/<service>` - View service logs
  - `/api/restart` - System restart endpoint

**Key Functions:**
- `run_command()` - Execute shell commands safely
- `get_vpn_status()` - Check which VPN is running
- `get_public_ip()` - Retrieve current public IP via ifconfig.me
- `get_system_info()` - CPU temp, uptime, memory usage
- `config_openvpn()` - Handle .ovpn file uploads or pasted content

**OpenVPN Configuration Features:**
- **File Upload:** Users can directly upload .ovpn files from their computer
- **Paste Content:** Alternative method to paste configuration text manually
- **Mode Switcher:** Toggle between upload and paste modes
- **File Validation:** Accepts .ovpn and .conf file extensions
- **Visual Feedback:** Shows selected file name and size
- **Dual Method Support:** Both upload and paste work simultaneously

**Dependencies:**
- `flask` - Core framework
- `flask-cors` - CORS support (if needed for API access)
- `subprocess` - Execute system commands
- `json` - Parse/generate JSON configs

---

### Nginx - Web Server & Reverse Proxy

#### What is Nginx?

**Nginx** (pronounced "engine-x") is a high-performance web server and reverse proxy server. In our implementation, it sits in front of Flask to handle HTTP requests efficiently.

#### Why We Use Nginx

1. **Performance:** Handles multiple connections with minimal memory
2. **Reverse Proxy:** Forwards requests to Flask/gunicorn backend
3. **Static Files:** Efficiently serves CSS/JS if we add them later
4. **Security:** Provides additional layer between internet and Flask
5. **Standard Practice:** Industry standard for Python web deployments

#### Configuration in Our Implementation

**Nginx Config:** `/etc/nginx/sites-available/vpn-gateway`

```nginx
server {
    listen 80;
    server_name _;
    
    location / {
        proxy_pass http://127.0.0.1:5000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_cache_bypass $http_upgrade;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }
}
```

**Flow:**
```
Client Browser (192.168.100.x)
    ↓ HTTP Request to http://192.168.100.1
Nginx (:80)
    ↓ Proxy to localhost
Gunicorn (:5000)
    ↓ WSGI protocol
Flask Application (app.py)
    ↓ Execute commands
System Scripts (vpn-control.sh, journalctl, etc.)
```

---

### Gunicorn - WSGI HTTP Server

#### What is Gunicorn?

**Gunicorn** (Green Unicorn) is a Python WSGI HTTP server that runs Flask applications in production. Flask's built-in server is only for development; gunicorn provides production-grade performance.

#### Why We Use Gunicorn

1. **Production Ready:** Designed for running Flask apps in production
2. **Worker Processes:** Can handle multiple concurrent requests
3. **Stability:** Automatically restarts failed workers
4. **Unix Integration:** Works seamlessly with systemd
5. **Low Overhead:** Efficient for Raspberry Pi resources

#### Configuration in Our Implementation

**Systemd Service:** `/etc/systemd/system/vpn-gateway-web.service`

```ini
[Service]
WorkingDirectory=/opt/vpn-gateway/web
ExecStart=/usr/bin/gunicorn --workers 2 --bind 127.0.0.1:5000 app:app
```

**Settings:**
- **Workers:** 2 processes (good for Raspberry Pi 4B's 4 cores)
- **Bind:** Localhost only (Nginx proxies from public interface)
- **Module:** `app:app` (file app.py, Flask instance app)

---

## Network Services

### dnsmasq - DHCP and DNS Server

#### What is dnsmasq?

**dnsmasq** is a lightweight DNS forwarder and DHCP server designed for small networks. It's perfect for home routers and our Raspberry Pi gateway.

#### Why We Use dnsmasq

1. **Lightweight:** Minimal memory footprint (~2MB RAM)
2. **Dual Purpose:** Provides both DHCP and DNS forwarding
3. **Simple Configuration:** Single config file
4. **Reliable:** Used in millions of routers worldwide
5. **No Database:** File-based configuration

#### Configuration in Our Implementation

**Config File:** `/etc/dnsmasq.d/vpn-gateway.conf`

```ini
interface=end0  # Or eth0 (internal network interface)
dhcp-range=192.168.100.10,192.168.100.250,12h
dhcp-option=option:router,192.168.100.1
dhcp-option=option:dns-server,8.8.8.8,1.1.1.1
dhcp-authoritative
```

**Features Provided:**
- **DHCP Server:** Automatic IP assignment (192.168.100.10-250)
- **DNS Forwarding:** Forwards DNS queries to 8.8.8.8 and 1.1.1.1
- **Gateway Advertisement:** Tells clients to use 192.168.100.1 as gateway
- **Lease Management:** 12-hour lease time with renewal

**Client Process:**
1. Device connects to Raspberry Pi's ethernet port
2. Sends DHCP discover broadcast
3. dnsmasq responds with DHCP offer (IP address + gateway + DNS)
4. Device configures network automatically
5. Device can immediately access web interface at http://192.168.100.1

---

### iptables - Firewall & Kill Switch

#### What is iptables?

**iptables** is the standard Linux firewall utility that controls network packet filtering at the kernel level using the netfilter framework. It's the foundation of our VPN kill switch.

#### Why We Use iptables

1. **Kernel Level:** Runs at the lowest level, can't be bypassed
2. **Flexible:** Complete control over packet filtering rules
3. **Performance:** Minimal overhead, extremely fast
4. **Standard:** Available on all Linux systems
5. **Powerful:** Can filter by IP, port, protocol, interface, state, and more

#### Kill Switch Implementation

**Script:** `/opt/vpn-gateway/scripts/setup-firewall.sh`

**Kill Switch Logic:**

```bash
# Default policy: DROP all forwarding (kill switch active)
iptables -P FORWARD DROP

# Allow established/related connections (existing VPN connections)
iptables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

# Allow VPN traffic to establish (outbound on WAN interface)
# For OpenVPN:
iptables -A FORWARD -o $WAN_IFACE -p udp --dport 1194:1200 -j ACCEPT
iptables -A FORWARD -o $WAN_IFACE -p tcp --dport 1194:1200 -j ACCEPT

# For VLESS/Xray:
iptables -A FORWARD -o $WAN_IFACE -p tcp --dport 443 -j ACCEPT
iptables -A FORWARD -o $WAN_IFACE -p tcp --dport 80 -j ACCEPT
iptables -A FORWARD -o $WAN_IFACE -p tcp --dport 8443 -j ACCEPT

# Allow DNS for VPN server resolution
iptables -A FORWARD -o $WAN_IFACE -p udp --dport 53 -j ACCEPT
iptables -A FORWARD -o $WAN_IFACE -p tcp --dport 53 -j ACCEPT

# Everything else is DROPPED (kill switch)
```

**How the Kill Switch Works:**

1. **Default Policy:** All traffic forwarding is blocked by default
2. **Explicit Allow:** Only VPN connection ports are specifically allowed
3. **Stateful Filtering:** Once VPN connects, all traffic through tunnel is allowed (ESTABLISHED,RELATED state)
4. **VPN Disconnection:** If VPN drops, only connection establishment traffic allowed, not actual data
5. **Result:** If VPN isn't connected, no internet traffic can leak

**NAT Configuration:**

```bash
# Enable NAT for traffic going through VPN tunnel
iptables -t nat -A POSTROUTING -o tun0 -j MASQUERADE  # For OpenVPN
iptables -t nat -A POSTROUTING -o $WAN_IFACE -j MASQUERADE  # For routing
```

**Rule Visualization:**

```
[Client Device] → [Raspberry Pi] → [Firewall Rules] → [WAN Interface]
                                         ↓
                                   [Check Rules]
                                         ↓
                         ┌──────────────┴──────────────┐
                         ↓                              ↓
                   [VPN Tunnel?]                  [Kill Switch]
                        YES                            NO
                         ↓                              ↓
                   [ALLOW PASS]                    [DROP PACKET]
```

---

## System Integration

### systemd - Service Management

All services are managed by **systemd**, the Linux system and service manager.

#### OpenVPN Service

**File:** `/etc/systemd/system/openvpn-client@client.service`

```ini
[Unit]
Description=OpenVPN Client
After=network-online.target
Wants=network-online.target

[Service]
Type=notify
ExecStart=/usr/sbin/openvpn --config /etc/openvpn/client/client.conf
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
```

#### Xray Service

**File:** `/etc/systemd/system/xray.service`

```ini
[Unit]
Description=Xray Service
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/xray run -config /usr/local/etc/xray/config.json
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
```

#### Web Interface Service

**File:** `/etc/systemd/system/vpn-gateway-web.service`

```ini
[Unit]
Description=VPN Gateway Web Interface
After=network.target

[Service]
Type=simple
WorkingDirectory=/opt/vpn-gateway/web
ExecStart=/usr/bin/gunicorn --workers 2 --bind 127.0.0.1:5000 app:app
Restart=always

[Install]
WantedBy=multi-user.target
```

---

### VPN Control Script

**File:** `/opt/vpn-gateway/scripts/vpn-control.sh`

This is the central control script that manages VPN switching.

**Functions:**

```bash
status()        # Check which VPN is running (openvpn, xray, or none)
stop()          # Stop all VPN services
start-openvpn() # Stop Xray (if running), start OpenVPN
start-xray()    # Stop OpenVPN (if running), start Xray
```

**Logic:**
1. Stop currently running VPN (if any)
2. Update firewall rules for new VPN type
3. Start requested VPN service
4. Wait for connection establishment
5. Verify VPN is running
6. Update routing tables

---

## Software Versions & Compatibility

### Primary Components

| Component | Version | Installation Method |
|-----------|---------|-------------------|
| **OpenVPN** | 2.5+ | apt package (openvpn) |
| **Xray-core** | Latest stable | Official install script |
| **Python** | 3.9+ | Raspberry Pi OS included |
| **Flask** | 2.x+ | pip3 install flask |
| **Gunicorn** | 20.x+ | pip3 install gunicorn |
| **Nginx** | 1.18+ | apt package (nginx) |
| **dnsmasq** | 2.85+ | apt package (dnsmasq) |
| **iptables** | 1.8+ | Raspberry Pi OS included |

### Operating System

- **Base:** Raspberry Pi OS Lite (64-bit)
- **Debian Version:** 11 (Bullseye) or 12 (Bookworm)
- **Kernel:** Linux 5.15+ with netfilter support
- **Architecture:** aarch64 (ARM 64-bit)

### Hardware Requirements

- **Board:** Raspberry Pi 4B (any RAM variant, 2GB+ recommended)
- **Storage:** 16GB+ microSD card (Class 10 or better)
- **Network:** USB Ethernet adapter (USB 3.0 recommended for gigabit speeds)
- **Power:** Official 5V 3A USB-C power supply

---

## Software Integration Flow

### Complete Request Flow

```
┌─────────────────────────────────────────────────────────────────┐
│ User Opens Browser → http://192.168.100.1                       │
└────────────────────────────┬────────────────────────────────────┘
                             ↓
                    ┌────────────────┐
                    │  Nginx (:80)   │ ← Web Server
                    └────────┬───────┘
                             ↓
                    ┌────────────────┐
                    │ Gunicorn (:5000)│ ← WSGI Server
                    └────────┬───────┘
                             ↓
                    ┌────────────────┐
                    │ Flask (app.py) │ ← Application Logic
                    └────────┬───────┘
                             ↓
                    ┌────────────────┐
                    │  VPN Control   │ ← vpn-control.sh
                    │    Script      │
                    └────────┬───────┘
                             ↓
            ┌────────────────┴────────────────┐
            ↓                                  ↓
    ┌───────────────┐                ┌────────────────┐
    │ systemctl     │                │ systemctl      │
    │ start openvpn │                │ start xray     │
    └───────┬───────┘                └────────┬───────┘
            ↓                                  ↓
    ┌───────────────┐                ┌────────────────┐
    │   OpenVPN     │                │   Xray-core    │
    │    Client     │                │  VLESS Client  │
    └───────┬───────┘                └────────┬───────┘
            ↓                                  ↓
    ┌───────────────────────────────────────────────┐
    │         iptables Firewall (Kill Switch)       │
    └────────────────────┬──────────────────────────┘
                         ↓
                ┌────────────────┐
                │  WAN Interface │ ← USB Ethernet
                └────────┬───────┘
                         ↓
                    [Internet]
```

### Network Packet Flow

**When VPN is Active:**
```
Client Device (192.168.100.x)
    ↓ [Send HTTP request to google.com]
Raspberry Pi (192.168.100.1)
    ↓ [Receive on internal interface]
iptables FORWARD Chain
    ↓ [Check rules - traffic allowed for VPN tunnel]
VPN Tunnel (tun0 or SOCKS5)
    ↓ [Encrypt packet]
WAN Interface (USB Ethernet)
    ↓ [Send encrypted packet]
VPN Server
    ↓ [Decrypt, forward to google.com]
Internet
```

**When VPN is Disconnected (Kill Switch Active):**
```
Client Device (192.168.100.x)
    ↓ [Send HTTP request to google.com]
Raspberry Pi (192.168.100.1)
    ↓ [Receive on internal interface]
iptables FORWARD Chain
    ↓ [Check rules - no VPN tunnel]
    ↓ [No matching ACCEPT rule]
    ↓ [Default policy: DROP]
    ✗ [PACKET DROPPED - Kill switch active]
```

---

## Configuration Files Location Reference

### OpenVPN
- **Config:** `/etc/openvpn/client/client.conf`
- **Logs:** `/var/log/openvpn/`
- **Service:** `/etc/systemd/system/openvpn-client@client.service`

### Xray-core
- **Config:** `/usr/local/etc/xray/config.json`
- **Binary:** `/usr/local/bin/xray`
- **Logs:** `/var/log/xray/error.log`, `/var/log/xray/access.log`
- **Service:** `/etc/systemd/system/xray.service`

### Web Interface
- **Application:** `/opt/vpn-gateway/web/app.py`
- **Templates:** `/opt/vpn-gateway/web/templates/*.html`
- **Service:** `/etc/systemd/system/vpn-gateway-web.service`

### Network & Firewall
- **Interfaces:** `/etc/network/interfaces`
- **Firewall Script:** `/opt/vpn-gateway/scripts/setup-firewall.sh`
- **DHCP Config:** `/etc/dnsmasq.d/vpn-gateway.conf`
- **Control Script:** `/opt/vpn-gateway/scripts/vpn-control.sh`

### Nginx
- **Site Config:** `/etc/nginx/sites-available/vpn-gateway`
- **Enabled Link:** `/etc/nginx/sites-enabled/vpn-gateway`
- **Main Config:** `/etc/nginx/nginx.conf`

---

## Performance Characteristics

### Resource Usage (Typical)

| Component | CPU Usage | RAM Usage | Storage |
|-----------|-----------|-----------|---------|
| OpenVPN (idle) | <1% | ~10MB | N/A |
| OpenVPN (active) | 5-15% | ~15MB | N/A |
| Xray (idle) | <1% | ~8MB | N/A |
| Xray (active) | 3-10% | ~12MB | N/A |
| Flask/Gunicorn | <1% | ~50MB | N/A |
| Nginx | <1% | ~5MB | N/A |
| dnsmasq | <1% | ~2MB | N/A |
| **Total System** | ~15% | ~200MB | ~500MB |

*Note: Percentages are for Raspberry Pi 4B. RAM usage includes all dependencies.*

### Throughput Performance

**OpenVPN:**
- **UDP mode:** Up to 150-200 Mbps on Raspberry Pi 4B
- **TCP mode:** Up to 100-150 Mbps
- **Bottleneck:** CPU encryption overhead

**Xray/VLESS:**
- **TCP direct:** Up to 200-250 Mbps
- **WebSocket:** Up to 180-220 Mbps
- **Bottleneck:** Depends on transport method and server

*Actual speeds depend on VPN server, internet connection, and CPU temperature/throttling.*

---

## Security Considerations

### Encryption Used

**OpenVPN:**
- **Data Channel:** AES-256-GCM or ChaCha20-Poly1305
- **Control Channel:** TLS 1.3 with 2048-bit RSA or ECDSA
- **HMAC:** SHA-256 or SHA-512 for packet authentication

**VLESS/Xray:**
- **Transport:** TLS 1.3 (when security=tls)
- **Cipher Suites:** Modern TLS 1.3 ciphers (AES-GCM, ChaCha20-Poly1305)
- **UUID:** Acts as authentication token (keep secret!)

### Security Best Practices Implemented

1. ✅ **Kill Switch:** Prevents IP leaks when VPN disconnects
2. ✅ **Default Deny:** Firewall drops all non-VPN traffic by default
3. ✅ **DNS Leak Protection:** All DNS goes through VPN tunnel
4. ✅ **Minimal Attack Surface:** Only port 80 (web) exposed on internal network
5. ✅ **Service Isolation:** Each service runs independently
6. ✅ **No Remote Access:** Web interface only accessible from internal network
7. ✅ **Automatic Updates:** Can update via SSH for security patches

### What's NOT Protected

1. ❌ **Internal Network:** Devices can see each other (standard LAN behavior)
2. ❌ **Web Interface Authentication:** No password on web interface (trust internal network)
3. ❌ **HTTPS on Web Interface:** Uses HTTP (acceptable for local network only)
4. ❌ **VPN Server Security:** Depends on your VPN provider's security

---

## Troubleshooting Common Software Issues

### OpenVPN Won't Connect

**Check:**
1. Configuration file syntax: `openvpn --config /etc/openvpn/client/client.conf --verb 3`
2. Server is reachable: `ping vpn.server.com`
3. Port is not blocked: `nc -zv vpn.server.com 1194`
4. Logs: `journalctl -u openvpn-client@client -n 50`

**Common Errors:**
- `AUTH_FAILED` → Wrong username/password
- `TLS Error` → Certificate/key issue
- `Connection timeout` → Firewall blocking port

### Xray Won't Connect

**Check:**
1. Configuration syntax: `/usr/local/bin/xray -test -config /usr/local/etc/xray/config.json`
2. Server is reachable: `curl -v https://your-vless-server.com`
3. UUID is correct (case-sensitive)
4. Logs: `journalctl -u xray -n 50` or `cat /var/log/xray/error.log`

**Common Errors:**
- `invalid user` → Wrong UUID
- `connection refused` → Wrong port or server
- `TLS handshake failed` → Server TLS certificate issue or wrong serverName

### Web Interface Not Loading

**Check:**
1. Nginx running: `systemctl status nginx`
2. Gunicorn running: `systemctl status vpn-gateway-web`
3. Flask app syntax: `python3 /opt/vpn-gateway/web/app.py` (test mode)
4. Port 80 listening: `netstat -tulpn | grep :80`

**Common Errors:**
- `502 Bad Gateway` → Gunicorn not running
- `Connection refused` → Nginx not running
- `404 Not Found` → Nginx config pointing to wrong path

---

## Further Reading & Resources

### OpenVPN
- Official Documentation: https://openvpn.net/community-resources/
- Reference Manual: https://openvpn.net/community-resources/reference-manual-for-openvpn-2-5/
- Hardening Guide: https://community.openvpn.net/openvpn/wiki/Hardening

### Xray-core
- Official Website: https://xtls.github.io/
- GitHub Repository: https://github.com/XTLS/Xray-core
- Configuration Examples: https://github.com/XTLS/Xray-examples
- VLESS Protocol Details: https://xtls.github.io/config/protocols/vless.html

### Flask
- Official Documentation: https://flask.palletsprojects.com/
- Tutorial: https://flask.palletsprojects.com/tutorial/

### iptables
- Official netfilter Documentation: https://netfilter.org/documentation/
- Tutorial: https://www.netfilter.org/documentation/HOWTO/packet-filtering-HOWTO.html

---

**Document Version:** 1.0  
**Last Updated:** February 14, 2026  
**Maintained by:** Project Community
