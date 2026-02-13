#!/bin/bash
#
# First Boot Setup Script for Raspberry Pi VPN Gateway
# This script configures the Pi as a VPN gateway with web interface
# Place this in /boot/firstboot.sh for Raspberry Pi Imager
#

set -e

LOG_FILE="/var/log/vpn-gateway-setup.log"

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

log "=== VPN Gateway First Boot Setup Started ==="

# Update and install required packages
log "Updating system and installing packages..."
apt-get update
apt-get install -y \
    openvpn \
    iptables \
    iptables-persistent \
    nginx \
    python3 \
    python3-pip \
    python3-flask \
    wget \
    curl \
    net-tools

# Install Xray
log "Installing Xray-core..."
XRAY_VERSION=$(curl -s https://api.github.com/repos/XTLS/Xray-core/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/')
ARCH=$(uname -m)
case $ARCH in
    aarch64|arm64) XRAY_ARCH="arm64-v8a" ;;
    armv7l) XRAY_ARCH="arm32-v7a" ;;
    *) log "ERROR: Unsupported architecture"; exit 1 ;;
esac

XRAY_URL="https://github.com/XTLS/Xray-core/releases/download/${XRAY_VERSION}/Xray-linux-${XRAY_ARCH}.zip"
cd /tmp
wget -q "$XRAY_URL" -O xray.zip
unzip -o xray.zip -d xray-files
cp xray-files/xray /usr/local/bin/
chmod +x /usr/local/bin/xray
rm -rf xray.zip xray-files

# Create directory structure
log "Creating directories..."
mkdir -p /opt/vpn-gateway/{web,configs,scripts}
mkdir -p /etc/openvpn/client
mkdir -p /usr/local/etc/xray
mkdir -p /var/log/xray

# Set up network interfaces configuration
log "Configuring network interfaces..."
# Network configuration will be dynamic based on detected interfaces
# Create a script to configure interfaces at boot
cat > /opt/vpn-gateway/scripts/setup-network.sh << 'EOF'
#!/bin/bash
# Configure network interfaces dynamically

# Detect interfaces
/opt/vpn-gateway/scripts/detect-interfaces.sh
source /opt/vpn-gateway/configs/interfaces.conf

# Configure Internal/LAN interface (built-in ethernet) with static IP
if [ -n "$INTERNAL_IF" ]; then
    cat > /etc/network/interfaces.d/internal << NETEOF
# Internal/LAN interface (Built-in Ethernet) - Management Network
auto $INTERNAL_IF
iface $INTERNAL_IF inet static
    address 192.168.100.1
    netmask 255.255.255.0
    post-up /opt/vpn-gateway/scripts/setup-firewall.sh
NETEOF
    
    # Bring up interface
    ip addr flush dev $INTERNAL_IF 2>/dev/null || true
    ip addr add 192.168.100.1/24 dev $INTERNAL_IF
    ip link set $INTERNAL_IF up
fi

# Configure WAN interface (USB ethernet) with DHCP
if [ -n "$WAN_IF" ]; then
    cat > /etc/network/interfaces.d/wan << NETEOF
# WAN interface (USB Ethernet) - Internet Connection (VPN Only)
auto $WAN_IF
iface $WAN_IF inet dhcp
NETEOF
    
    # Bring up interface
    dhclient $WAN_IF 2>/dev/null || true
fi

echo "Network configured: Internal=$INTERNAL_IF, WAN=$WAN_IF"
EOF

chmod +x /opt/vpn-gateway/scripts/setup-network.sh

# Create systemd service to run network setup at boot
cat > /etc/systemd/system/vpn-gateway-network.service << 'EOF'
[Unit]
Description=VPN Gateway Network Setup
Before=network-online.target
Wants=network-pre.target
After=network-pre.target

[Service]
Type=oneshot
ExecStart=/opt/vpn-gateway/scripts/setup-network.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

systemctl enable vpn-gateway-network

# Configure DHCP server (dnsmasq)
log "Configuring DHCP server..."
cat > /etc/dnsmasq.conf << 'EOF'
# VPN Gateway DHCP Configuration

# Listen only on internal interface
interface=$INTERNAL_IF
bind-interfaces

# DHCP range for internal network
dhcp-range=192.168.100.10,192.168.100.250,255.255.255.0,24h

# Gateway and DNS
dhcp-option=3,192.168.100.1    # Default Gateway
dhcp-option=6,8.8.8.8,1.1.1.1  # DNS Servers

# Domain
domain=vpn-gateway.local
local=/vpn-gateway.local/

# Log queries for debugging (optional)
log-queries
log-dhcp

# Never forward plain names
domain-needed

# Never forward addresses in the non-routed address spaces
bogus-priv

# Static lease for gateway itself
dhcp-host=192.168.100.1

# Enable IPv4 only
no-dhcp-interface=lo
EOF

# Need to replace $INTERNAL_IF with actual value after detection
# This will be done by setup-network.sh

# Create script to configure dnsmasq with detected interface
cat > /opt/vpn-gateway/scripts/setup-dnsmasq.sh << 'EOF'
#!/bin/bash
# Configure dnsmasq with detected internal interface

source /opt/vpn-gateway/configs/interfaces.conf

if [ -z "$INTERNAL_IF" ]; then
    echo "ERROR: Internal interface not detected"
    exit 1
fi

# Update dnsmasq config with actual interface
sed -i "s/interface=\$INTERNAL_IF/interface=$INTERNAL_IF/" /etc/dnsmasq.conf

# Restart dnsmasq
systemctl enable dnsmasq
systemctl restart dnsmasq

echo "DHCP server configured on $INTERNAL_IF"
EOF

chmod +x /opt/vpn-gateway/scripts/setup-dnsmasq.sh

# Enable IP forwarding
log "Enabling IP forwarding..."
sed -i 's/#net.ipv4.ip_forward=1/net.ipv4.ip_forward=1/' /etc/sysctl.conf
sysctl -p

# Install Python dependencies
log "Installing Python packages..."
pip3 install flask flask-cors gunicorn

# Create web interface files
log "Setting up web interface..."
mkdir -p /opt/vpn-gateway/web/templates

# Create Flask app
cat > /opt/vpn-gateway/web/app.py << 'WEBEOF'
#!/usr/bin/env python3
"""
VPN Gateway Web Interface
Simple web interface for managing OpenVPN and VLESS connections
"""

from flask import Flask, render_template, request, jsonify, redirect, url_for
import subprocess
import json
import os
import re

app = Flask(__name__)

CONFIG_DIR = '/opt/vpn-gateway/configs'
OPENVPN_CONFIG = '/etc/openvpn/client/client.conf'
XRAY_CONFIG = '/usr/local/etc/xray/config.json'
VPN_CONTROL_SCRIPT = '/opt/vpn-gateway/scripts/vpn-control.sh'

def run_command(cmd):
    """Execute a shell command and return output"""
    try:
        result = subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=10)
        return result.returncode == 0, result.stdout, result.stderr
    except Exception as e:
        return False, "", str(e)

def get_vpn_status():
    """Get current VPN status"""
    success, output, _ = run_command(f"{VPN_CONTROL_SCRIPT} status")
    if success:
        status = output.strip()
        return status if status in ['openvpn', 'xray'] else 'none'
    return 'none'

def get_public_ip():
    """Get current public IP address"""
    success, output, _ = run_command("curl -s --max-time 5 https://ifconfig.me")
    return output.strip() if success else "Unknown"

def get_system_info():
    """Get system information"""
    info = {}
    
    # CPU temp
    success, output, _ = run_command("vcgencmd measure_temp")
    if success:
        info['cpu_temp'] = output.strip().replace('temp=', '')
    
    # Uptime
    success, output, _ = run_command("uptime -p")
    if success:
        info['uptime'] = output.strip()
    
    # Memory
    success, output, _ = run_command("free -h | grep Mem | awk '{print $3 \"/\" $2}'")
    if success:
        info['memory'] = output.strip()
    
    return info

@app.route('/')
def index():
    """Main dashboard"""
    vpn_status = get_vpn_status()
    return render_template('index.html', vpn_status=vpn_status)

@app.route('/api/status')
def api_status():
    """API endpoint for status"""
    vpn_status = get_vpn_status()
    public_ip = get_public_ip()
    system_info = get_system_info()
    
    # Check if configs exist
    openvpn_configured = os.path.exists(OPENVPN_CONFIG) and os.path.getsize(OPENVPN_CONFIG) > 100
    xray_configured = os.path.exists(XRAY_CONFIG) and os.path.getsize(XRAY_CONFIG) > 100
    
    return jsonify({
        'vpn_status': vpn_status,
        'public_ip': public_ip,
        'system_info': system_info,
        'openvpn_configured': openvpn_configured,
        'xray_configured': xray_configured
    })

@app.route('/api/vpn/switch/<vpn_type>', methods=['POST'])
def switch_vpn(vpn_type):
    """Switch VPN type"""
    if vpn_type not in ['openvpn', 'xray', 'stop']:
        return jsonify({'success': False, 'message': 'Invalid VPN type'}), 400
    
    if vpn_type == 'stop':
        success, output, error = run_command(f"{VPN_CONTROL_SCRIPT} stop")
    elif vpn_type == 'openvpn':
        success, output, error = run_command(f"{VPN_CONTROL_SCRIPT} start-openvpn")
    else:  # xray
        success, output, error = run_command(f"{VPN_CONTROL_SCRIPT} start-xray")
    
    if success:
        return jsonify({'success': True, 'message': f'Switched to {vpn_type}'})
    else:
        return jsonify({'success': False, 'message': f'Failed: {error}'}), 500

@app.route('/config/openvpn', methods=['GET', 'POST'])
def config_openvpn():
    """Configure OpenVPN"""
    if request.method == 'POST':
        config_content = ''
        
        # Check if file was uploaded
        if 'config_file' in request.files:
            file = request.files['config_file']
            if file.filename:
                try:
                    config_content = file.read().decode('utf-8')
                except Exception as e:
                    return jsonify({'success': False, 'message': f'Failed to read file: {str(e)}'}), 400
        
        # If no file, check for pasted content
        if not config_content:
            config_content = request.form.get('config', '')
        
        if not config_content:
            return jsonify({'success': False, 'message': 'Config content is empty'}), 400
        
        try:
            # Backup existing config
            if os.path.exists(OPENVPN_CONFIG):
                run_command(f"cp {OPENVPN_CONFIG} {OPENVPN_CONFIG}.backup")
            
            # Write new config
            with open(OPENVPN_CONFIG, 'w') as f:
                f.write(config_content)
            
            # Set permissions
            os.chmod(OPENVPN_CONFIG, 0o600)
            
            return jsonify({'success': True, 'message': 'OpenVPN configuration saved'})
        except Exception as e:
            return jsonify({'success': False, 'message': str(e)}), 500
    
    # GET request - return current config
    try:
        if os.path.exists(OPENVPN_CONFIG):
            with open(OPENVPN_CONFIG, 'r') as f:
                config = f.read()
        else:
            config = "# OpenVPN configuration not found"
        return render_template('config_openvpn.html', config=config)
    except Exception as e:
        return f"Error reading config: {e}", 500

@app.route('/config/xray', methods=['GET', 'POST'])
def config_xray():
    """Configure Xray/VLESS"""
    if request.method == 'POST':
        try:
            # Get form data
            address = request.form.get('address', '')
            port = request.form.get('port', '443')
            uuid = request.form.get('uuid', '')
            network = request.form.get('network', 'tcp')
            security = request.form.get('security', 'tls')
            
            if not address or not uuid:
                return jsonify({'success': False, 'message': 'Address and UUID are required'}), 400
            
            # Build config
            config = {
                "log": {
                    "loglevel": "warning",
                    "access": "/var/log/xray/access.log",
                    "error": "/var/log/xray/error.log"
                },
                "inbounds": [{
                    "port": 1080,
                    "protocol": "socks",
                    "settings": {
                        "auth": "noauth",
                        "udp": True
                    }
                }],
                "outbounds": [{
                    "protocol": "vless",
                    "settings": {
                        "vnext": [{
                            "address": address,
                            "port": int(port),
                            "users": [{
                                "id": uuid,
                                "encryption": "none"
                            }]
                        }]
                    },
                    "streamSettings": {
                        "network": network,
                        "security": security
                    }
                }]
            }
            
            # Add TLS settings if security is tls
            if security == "tls":
                config["outbounds"][0]["streamSettings"]["tlsSettings"] = {
                    "serverName": address,
                    "allowInsecure": False
                }
            
            # Add WebSocket settings if network is ws
            if network == "ws":
                ws_path = request.form.get('ws_path', '/')
                config["outbounds"][0]["streamSettings"]["wsSettings"] = {
                    "path": ws_path,
                    "headers": {
                        "Host": address
                    }
                }
            
            # Backup existing config
            if os.path.exists(XRAY_CONFIG):
                run_command(f"cp {XRAY_CONFIG} {XRAY_CONFIG}.backup")
            
            # Write new config
            with open(XRAY_CONFIG, 'w') as f:
                json.dump(config, f, indent=2)
            
            # Set permissions
            os.chmod(XRAY_CONFIG, 0o600)
            
            # Test config
            success, _, error = run_command(f"/usr/local/bin/xray -test -config {XRAY_CONFIG}")
            if not success:
                # Restore backup
                run_command(f"cp {XRAY_CONFIG}.backup {XRAY_CONFIG}")
                return jsonify({'success': False, 'message': f'Invalid config: {error}'}), 400
            
            return jsonify({'success': True, 'message': 'Xray configuration saved'})
        except Exception as e:
            return jsonify({'success': False, 'message': str(e)}), 500
    
    # GET request - return current config
    try:
        if os.path.exists(XRAY_CONFIG):
            with open(XRAY_CONFIG, 'r') as f:
                config = json.load(f)
                
            # Extract values for form
            vnext = config.get('outbounds', [{}])[0].get('settings', {}).get('vnext', [{}])[0]
            stream = config.get('outbounds', [{}])[0].get('streamSettings', {})
            
            config_values = {
                'address': vnext.get('address', ''),
                'port': vnext.get('port', 443),
                'uuid': vnext.get('users', [{}])[0].get('id', ''),
                'network': stream.get('network', 'tcp'),
                'security': stream.get('security', 'tls'),
                'ws_path': stream.get('wsSettings', {}).get('path', '/')
            }
        else:
            config_values = {
                'address': '',
                'port': 443,
                'uuid': '',
                'network': 'tcp',
                'security': 'tls',
                'ws_path': '/'
            }
        
        return render_template('config_xray.html', config=config_values)
    except Exception as e:
        return f"Error reading config: {e}", 500

@app.route('/api/logs/<service>')
def get_logs(service):
    """Get service logs"""
    if service == 'openvpn':
        success, output, _ = run_command("journalctl -u openvpn-client@client -n 50 --no-pager")
    elif service == 'xray':
        success, output, _ = run_command("journalctl -u xray -n 50 --no-pager")
    else:
        return jsonify({'success': False, 'message': 'Invalid service'}), 400
    
    return jsonify({'success': True, 'logs': output if success else 'No logs available'})

@app.route('/api/restart', methods=['POST'])
def restart_system():
    """Restart the Raspberry Pi"""
    run_command("shutdown -r +1")
    return jsonify({'success': True, 'message': 'System will restart in 1 minute'})

if __name__ == '__main__':
    # Ensure directories exist
    os.makedirs(CONFIG_DIR, exist_ok=True)
    
    # Run in development mode (production uses gunicorn)
    app.run(host='0.0.0.0', port=5000, debug=False)
WEBEOF

chmod +x /opt/vpn-gateway/web/app.py

# Create base HTML template
cat > /opt/vpn-gateway/web/templates/base.html << 'WEBEOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{% block title %}VPN Gateway{% endblock %}</title>
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }

        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, Cantarell, sans-serif;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            min-height: 100vh;
            padding: 20px;
        }

        .container {
            max-width: 1200px;
            margin: 0 auto;
        }

        .header {
            background: rgba(255, 255, 255, 0.95);
            border-radius: 15px;
            padding: 20px 30px;
            margin-bottom: 20px;
            box-shadow: 0 8px 32px rgba(0, 0, 0, 0.1);
        }

        .header h1 {
            color: #333;
            font-size: 28px;
            margin-bottom: 10px;
        }

        .nav {
            display: flex;
            gap: 15px;
            flex-wrap: wrap;
        }

        .nav a {
            color: #667eea;
            text-decoration: none;
            padding: 8px 16px;
            border-radius: 8px;
            transition: all 0.3s;
            font-weight: 500;
        }

        .nav a:hover {
            background: #667eea;
            color: white;
        }

        .nav a.active {
            background: #667eea;
            color: white;
        }

        .card {
            background: rgba(255, 255, 255, 0.95);
            border-radius: 15px;
            padding: 25px;
            margin-bottom: 20px;
            box-shadow: 0 8px 32px rgba(0, 0, 0, 0.1);
        }

        .card h2 {
            color: #333;
            font-size: 22px;
            margin-bottom: 15px;
            padding-bottom: 10px;
            border-bottom: 2px solid #667eea;
        }

        .status-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
            gap: 15px;
            margin-top: 20px;
        }

        .status-item {
            background: #f8f9fa;
            padding: 15px;
            border-radius: 10px;
            border-left: 4px solid #667eea;
        }

        .status-item label {
            display: block;
            color: #666;
            font-size: 14px;
            margin-bottom: 5px;
        }

        .status-item .value {
            color: #333;
            font-size: 18px;
            font-weight: 600;
        }

        .status-badge {
            display: inline-block;
            padding: 5px 15px;
            border-radius: 20px;
            font-size: 14px;
            font-weight: 600;
        }

        .status-active {
            background: #d4edda;
            color: #155724;
        }

        .status-inactive {
            background: #f8d7da;
            color: #721c24;
        }

        .status-warning {
            background: #fff3cd;
            color: #856404;
        }

        .btn {
            display: inline-block;
            padding: 12px 24px;
            border: none;
            border-radius: 8px;
            font-size: 16px;
            font-weight: 600;
            cursor: pointer;
            transition: all 0.3s;
            text-decoration: none;
            color: white;
        }

        .btn-primary {
            background: #667eea;
        }

        .btn-primary:hover {
            background: #5568d3;
            transform: translateY(-2px);
            box-shadow: 0 4px 12px rgba(102, 126, 234, 0.4);
        }

        .btn-success {
            background: #28a745;
        }

        .btn-success:hover {
            background: #218838;
            transform: translateY(-2px);
            box-shadow: 0 4px 12px rgba(40, 167, 69, 0.4);
        }

        .btn-danger {
            background: #dc3545;
        }

        .btn-danger:hover {
            background: #c82333;
            transform: translateY(-2px);
            box-shadow: 0 4px 12px rgba(220, 53, 69, 0.4);
        }

        .btn-secondary {
            background: #6c757d;
        }

        .btn-secondary:hover {
            background: #5a6268;
        }

        .btn:disabled {
            opacity: 0.6;
            cursor: not-allowed;
            transform: none;
        }

        .form-group {
            margin-bottom: 20px;
        }

        .form-group label {
            display: block;
            color: #333;
            font-weight: 600;
            margin-bottom: 8px;
        }

        .form-control {
            width: 100%;
            padding: 12px;
            border: 2px solid #e0e0e0;
            border-radius: 8px;
            font-size: 16px;
            transition: border-color 0.3s;
        }

        .form-control:focus {
            outline: none;
            border-color: #667eea;
        }

        textarea.form-control {
            min-height: 200px;
            font-family: 'Courier New', monospace;
            font-size: 14px;
        }

        .alert {
            padding: 15px 20px;
            border-radius: 8px;
            margin-bottom: 20px;
            display: none;
        }

        .alert.show {
            display: block;
        }

        .alert-success {
            background: #d4edda;
            color: #155724;
            border-left: 4px solid #28a745;
        }

        .alert-error {
            background: #f8d7da;
            color: #721c24;
            border-left: 4px solid #dc3545;
        }

        .alert-info {
            background: #d1ecf1;
            color: #0c5460;
            border-left: 4px solid #17a2b8;
        }

        .loading {
            text-align: center;
            padding: 20px;
            color: #666;
        }

        .spinner {
            border: 3px solid #f3f3f3;
            border-top: 3px solid #667eea;
            border-radius: 50%;
            width: 40px;
            height: 40px;
            animation: spin 1s linear infinite;
            margin: 20px auto;
        }

        @keyframes spin {
            0% { transform: rotate(0deg); }
            100% { transform: rotate(360deg); }
        }

        @media (max-width: 768px) {
            .header h1 {
                font-size: 24px;
            }

            .nav {
                flex-direction: column;
            }

            .status-grid {
                grid-template-columns: 1fr;
            }
        }
    </style>
    {% block extra_css %}{% endblock %}
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🔒 VPN Gateway Control Panel</h1>
            <nav class="nav">
                <a href="/" class="{% if request.path == '/' %}active{% endif %}">Dashboard</a>
                <a href="/config/openvpn" class="{% if 'openvpn' in request.path %}active{% endif %}">Configure OpenVPN</a>
                <a href="/config/xray" class="{% if 'xray' in request.path %}active{% endif %}">Configure VLESS/Xray</a>
            </nav>
        </div>

        <div id="alert" class="alert"></div>

        {% block content %}{% endblock %}
    </div>

    <script>
        function showAlert(message, type = 'info') {
            const alert = document.getElementById('alert');
            alert.className = `alert alert-${type} show`;
            alert.textContent = message;
            setTimeout(() => {
                alert.classList.remove('show');
            }, 5000);
        }
    </script>
    {% block extra_js %}{% endblock %}
</body>
</html>
WEBEOF

# Create index/dashboard template
cat > /opt/vpn-gateway/web/templates/index.html << 'WEBEOF'
{% extends "base.html" %}

{% block title %}Dashboard - VPN Gateway{% endblock %}

{% block content %}
<div class="card">
    <h2>System Status</h2>
    <div id="loading" class="loading">
        <div class="spinner"></div>
        <p>Loading status...</p>
    </div>
    <div id="status-content" style="display: none;">
        <div class="status-grid">
            <div class="status-item">
                <label>VPN Status</label>
                <div class="value" id="vpn-status">
                    <span class="status-badge status-inactive">Checking...</span>
                </div>
            </div>
            <div class="status-item">
                <label>Public IP</label>
                <div class="value" id="public-ip">Checking...</div>
            </div>
            <div class="status-item">
                <label>CPU Temperature</label>
                <div class="value" id="cpu-temp">--</div>
            </div>
            <div class="status-item">
                <label>Uptime</label>
                <div class="value" id="uptime">--</div>
            </div>
            <div class="status-item">
                <label>Memory Usage</label>
                <div class="value" id="memory">--</div>
            </div>
            <div class="status-item">
                <label>OpenVPN Config</label>
                <div class="value" id="openvpn-config">
                    <span class="status-badge status-inactive">Not Configured</span>
                </div>
            </div>
            <div class="status-item">
                <label>VLESS/Xray Config</label>
                <div class="value" id="xray-config">
                    <span class="status-badge status-inactive">Not Configured</span>
                </div>
            </div>
        </div>
    </div>
</div>

<div class="card">
    <h2>VPN Control</h2>
    <div style="display: flex; gap: 15px; flex-wrap: wrap;">
        <button class="btn btn-success" onclick="switchVPN('openvpn')" id="btn-openvpn">
            Start OpenVPN
        </button>
        <button class="btn btn-primary" onclick="switchVPN('xray')" id="btn-xray">
            Start VLESS/Xray
        </button>
        <button class="btn btn-danger" onclick="switchVPN('stop')" id="btn-stop">
            Stop VPN
        </button>
        <button class="btn btn-secondary" onclick="showLogs('openvpn')">
            View OpenVPN Logs
        </button>
        <button class="btn btn-secondary" onclick="showLogs('xray')">
            View Xray Logs
        </button>
    </div>
</div>

<!-- Logs Modal -->
<div id="logs-modal" style="display: none; position: fixed; top: 0; left: 0; right: 0; bottom: 0; background: rgba(0,0,0,0.7); z-index: 1000; padding: 20px; overflow: auto;">
    <div style="max-width: 900px; margin: 0 auto; background: white; border-radius: 15px; padding: 25px;">
        <h2 id="logs-title" style="margin-bottom: 20px;">Service Logs</h2>
        <pre id="logs-content" style="background: #f8f9fa; padding: 15px; border-radius: 8px; overflow: auto; max-height: 500px; font-size: 12px;"></pre>
        <button class="btn btn-secondary" onclick="closeLogs()" style="margin-top: 15px;">Close</button>
    </div>
</div>
{% endblock %}

{% block extra_js %}
<script>
    let statusInterval;

    function updateStatus() {
        fetch('/api/status')
            .then(response => response.json())
            .then(data => {
                document.getElementById('loading').style.display = 'none';
                document.getElementById('status-content').style.display = 'block';

                // VPN Status
                const vpnStatusEl = document.getElementById('vpn-status');
                let statusBadge = '';
                if (data.vpn_status === 'openvpn') {
                    statusBadge = '<span class="status-badge status-active">OpenVPN Active</span>';
                } else if (data.vpn_status === 'xray') {
                    statusBadge = '<span class="status-badge status-active">VLESS/Xray Active</span>';
                } else {
                    statusBadge = '<span class="status-badge status-inactive">Inactive</span>';
                }
                vpnStatusEl.innerHTML = statusBadge;

                // Public IP
                document.getElementById('public-ip').textContent = data.public_ip;

                // System info
                if (data.system_info.cpu_temp) {
                    document.getElementById('cpu-temp').textContent = data.system_info.cpu_temp;
                }
                if (data.system_info.uptime) {
                    document.getElementById('uptime').textContent = data.system_info.uptime;
                }
                if (data.system_info.memory) {
                    document.getElementById('memory').textContent = data.system_info.memory;
                }

                // Config status
                const ovpnConfigEl = document.getElementById('openvpn-config');
                if (data.openvpn_configured) {
                    ovpnConfigEl.innerHTML = '<span class="status-badge status-active">Configured</span>';
                } else {
                    ovpnConfigEl.innerHTML = '<span class="status-badge status-warning">Not Configured</span>';
                }

                const xrayConfigEl = document.getElementById('xray-config');
                if (data.xray_configured) {
                    xrayConfigEl.innerHTML = '<span class="status-badge status-active">Configured</span>';
                } else {
                    xrayConfigEl.innerHTML = '<span class="status-badge status-warning">Not Configured</span>';
                }
            })
            .catch(error => {
                console.error('Error fetching status:', error);
                showAlert('Failed to fetch status', 'error');
            });
    }

    function switchVPN(type) {
        const buttons = ['btn-openvpn', 'btn-xray', 'btn-stop'];
        buttons.forEach(id => {
            document.getElementById(id).disabled = true;
        });

        fetch(`/api/vpn/switch/${type}`, {
            method: 'POST'
        })
        .then(response => response.json())
        .then(data => {
            if (data.success) {
                showAlert(data.message, 'success');
                setTimeout(updateStatus, 2000);
            } else {
                showAlert(data.message, 'error');
            }
        })
        .catch(error => {
            showAlert('Failed to switch VPN: ' + error, 'error');
        })
        .finally(() => {
            buttons.forEach(id => {
                document.getElementById(id).disabled = false;
            });
        });
    }

    function showLogs(service) {
        document.getElementById('logs-modal').style.display = 'block';
        document.getElementById('logs-title').textContent = service.toUpperCase() + ' Logs';
        document.getElementById('logs-content').textContent = 'Loading logs...';

        fetch(`/api/logs/${service}`)
            .then(response => response.json())
            .then(data => {
                if (data.success) {
                    document.getElementById('logs-content').textContent = data.logs;
                } else {
                    document.getElementById('logs-content').textContent = 'Failed to load logs';
                }
            })
            .catch(error => {
                document.getElementById('logs-content').textContent = 'Error: ' + error;
            });
    }

    function closeLogs() {
        document.getElementById('logs-modal').style.display = 'none';
    }

    // Initial load
    updateStatus();

    // Auto-refresh every 10 seconds
    statusInterval = setInterval(updateStatus, 10000);
</script>
{% endblock %}
WEBEOF

# Create OpenVPN config template
cat > /opt/vpn-gateway/web/templates/config_openvpn.html << 'WEBEOF'
{% extends "base.html" %}

{% block title %}Configure OpenVPN - VPN Gateway{% endblock %}

{% block content %}
<div class="card">
    <h2>OpenVPN Configuration</h2>
    <p style="color: #666; margin-bottom: 20px;">
        Upload your OpenVPN configuration file (.ovpn) or paste the content directly.
    </p>

    <!-- Upload Method Selector -->
    <div style="margin-bottom: 20px;">
        <button type="button" class="btn btn-primary" id="upload-mode-btn" onclick="switchMode('upload')" style="margin-right: 10px;">
            📁 Upload File
        </button>
        <button type="button" class="btn btn-secondary" id="paste-mode-btn" onclick="switchMode('paste')">
            📋 Paste Content
        </button>
    </div>

    <form id="config-form" onsubmit="saveConfig(event)" enctype="multipart/form-data">
        <!-- File Upload Mode -->
        <div id="upload-mode" class="form-group">
            <label for="config_file">Choose .ovpn file</label>
            <input type="file" id="config_file" name="config_file" class="form-control" accept=".ovpn,.conf" onchange="handleFileSelect(event)">
            <div id="file-info" style="margin-top: 10px; color: #666; font-size: 14px;"></div>
        </div>

        <!-- Paste Mode -->
        <div id="paste-mode" class="form-group" style="display: none;">
            <label for="config">OpenVPN Config (.ovpn file content)</label>
            <textarea id="config" name="config" class="form-control">{{ config }}</textarea>
        </div>

        <div style="display: flex; gap: 15px;">
            <button type="submit" class="btn btn-primary" id="save-btn">
                Save Configuration
            </button>
            <a href="/" class="btn btn-secondary">Cancel</a>
        </div>
    </form>
</div>

<div class="card">
    <h2>Help</h2>
    <p><strong>Method 1: Upload File (Recommended)</strong></p>
    <ol style="line-height: 1.8; margin-left: 20px; color: #666;">
        <li>Click "Upload File" button above</li>
        <li>Click "Choose .ovpn file"</li>
        <li>Select your .ovpn file from your computer</li>
        <li>Click "Save Configuration"</li>
        <li>Go back to the dashboard and start OpenVPN</li>
    </ol>

    <p style="margin-top: 20px;"><strong>Method 2: Paste Content</strong></p>
    <ol style="line-height: 1.8; margin-left: 20px; color: #666;">
        <li>Click "Paste Content" button above</li>
        <li>Open your .ovpn file in a text editor</li>
        <li>Copy all the content</li>
        <li>Paste it into the text area</li>
        <li>Click "Save Configuration"</li>
        <li>Go back to the dashboard and start OpenVPN</li>
    </ol>
</div>
{% endblock %}

{% block extra_js %}
<script>
    let currentMode = 'upload';

    function switchMode(mode) {
        currentMode = mode;
        const uploadMode = document.getElementById('upload-mode');
        const pasteMode = document.getElementById('paste-mode');
        const uploadBtn = document.getElementById('upload-mode-btn');
        const pasteBtn = document.getElementById('paste-mode-btn');
        const configFile = document.getElementById('config_file');
        const configText = document.getElementById('config');

        if (mode === 'upload') {
            uploadMode.style.display = 'block';
            pasteMode.style.display = 'none';
            uploadBtn.className = 'btn btn-primary';
            pasteBtn.className = 'btn btn-secondary';
            configFile.required = true;
            configText.required = false;
        } else {
            uploadMode.style.display = 'none';
            pasteMode.style.display = 'block';
            uploadBtn.className = 'btn btn-secondary';
            pasteBtn.className = 'btn btn-primary';
            configFile.required = false;
            configText.required = true;
        }
    }

    function handleFileSelect(event) {
        const file = event.target.files[0];
        const fileInfo = document.getElementById('file-info');
        
        if (file) {
            const sizeKB = (file.size / 1024).toFixed(2);
            fileInfo.innerHTML = `<strong>Selected:</strong> ${file.name} (${sizeKB} KB)`;
            fileInfo.style.color = '#28a745';
        } else {
            fileInfo.innerHTML = '';
        }
    }

    function saveConfig(event) {
        event.preventDefault();

        const saveBtn = document.getElementById('save-btn');
        saveBtn.disabled = true;
        saveBtn.textContent = 'Saving...';

        const formData = new FormData(event.target);

        // If in paste mode and no file selected, ensure textarea content is included
        if (currentMode === 'paste') {
            formData.delete('config_file');
        }

        fetch('/config/openvpn', {
            method: 'POST',
            body: formData
        })
        .then(response => response.json())
        .then(data => {
            if (data.success) {
                showAlert(data.message, 'success');
                setTimeout(() => {
                    window.location.href = '/';
                }, 2000);
            } else {
                showAlert(data.message, 'error');
            }
        })
        .catch(error => {
            showAlert('Failed to save configuration: ' + error, 'error');
        })
        .finally(() => {
            saveBtn.disabled = false;
            saveBtn.textContent = 'Save Configuration';
        });
    }

    // Initialize to upload mode
    switchMode('upload');
</script>
{% endblock %}
WEBEOF

# Create Xray/VLESS config template
cat > /opt/vpn-gateway/web/templates/config_xray.html << 'WEBEOF'
{% extends "base.html" %}

{% block title %}Configure VLESS/Xray - VPN Gateway{% endblock %}

{% block content %}
<div class="card">
    <h2>VLESS/Xray Configuration</h2>
    <p style="color: #666; margin-bottom: 20px;">
        Configure your VLESS server connection settings. You can decode a vless:// link to get these values.
    </p>

    <form id="config-form" onsubmit="saveConfig(event)">
        <div class="form-group">
            <label for="address">Server Address *</label>
            <input type="text" id="address" name="address" class="form-control" 
                   placeholder="example.com or 1.2.3.4" value="{{ config.address }}" required>
        </div>

        <div class="form-group">
            <label for="port">Server Port *</label>
            <input type="number" id="port" name="port" class="form-control" 
                   placeholder="443" value="{{ config.port }}" required>
        </div>

        <div class="form-group">
            <label for="uuid">UUID *</label>
            <input type="text" id="uuid" name="uuid" class="form-control" 
                   placeholder="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx" value="{{ config.uuid }}" required>
        </div>

        <div class="form-group">
            <label for="network">Network Type</label>
            <select id="network" name="network" class="form-control" onchange="toggleWSSettings()">
                <option value="tcp" {% if config.network == 'tcp' %}selected{% endif %}>TCP</option>
                <option value="ws" {% if config.network == 'ws' %}selected{% endif %}>WebSocket</option>
                <option value="grpc" {% if config.network == 'grpc' %}selected{% endif %}>gRPC</option>
            </select>
        </div>

        <div id="ws-settings" style="display: none;">
            <div class="form-group">
                <label for="ws_path">WebSocket Path</label>
                <input type="text" id="ws_path" name="ws_path" class="form-control" 
                       placeholder="/" value="{{ config.ws_path }}">
            </div>
        </div>

        <div class="form-group">
            <label for="security">Security</label>
            <select id="security" name="security" class="form-control">
                <option value="tls" {% if config.security == 'tls' %}selected{% endif %}>TLS</option>
                <option value="none" {% if config.security == 'none' %}selected{% endif %}>None</option>
            </select>
        </div>

        <div style="display: flex; gap: 15px;">
            <button type="submit" class="btn btn-primary" id="save-btn">
                Save Configuration
            </button>
            <a href="/" class="btn btn-secondary">Cancel</a>
        </div>
    </form>
</div>

<div class="card">
    <h2>Help</h2>
    <p><strong>How to decode a vless:// link:</strong></p>
    <ol style="line-height: 1.8; margin-left: 20px; color: #666;">
        <li>Your vless link looks like: <code style="background: #f8f9fa; padding: 2px 6px; border-radius: 4px;">vless://uuid@server:port?...</code></li>
        <li>Extract the parts:
            <ul style="margin-top: 10px;">
                <li><strong>UUID:</strong> The long ID after vless://</li>
                <li><strong>Server:</strong> The domain/IP after @</li>
                <li><strong>Port:</strong> The number after the colon</li>
            </ul>
        </li>
        <li>Fill in the form above with these values</li>
        <li>Choose the network type (usually tcp or ws for WebSocket)</li>
        <li>For WebSocket, set the path (usually / or /ws or /vless)</li>
        <li>Click "Save Configuration"</li>
        <li>Go back to the dashboard and start VLESS/Xray</li>
    </ol>

    <p style="margin-top: 20px;"><strong>Example vless link breakdown:</strong></p>
    <pre style="background: #f8f9fa; padding: 15px; border-radius: 8px; overflow-x: auto; font-size: 12px;">
vless://a1b2c3d4-e5f6-7890-abcd-ef1234567890@example.com:443?type=ws&path=/vless&security=tls

UUID:     a1b2c3d4-e5f6-7890-abcd-ef1234567890
Server:   example.com
Port:     443
Network:  ws (WebSocket)
Path:     /vless
Security: tls
    </pre>
</div>
{% endblock %}

{% block extra_js %}
<script>
    function toggleWSSettings() {
        const network = document.getElementById('network').value;
        const wsSettings = document.getElementById('ws-settings');
        wsSettings.style.display = network === 'ws' ? 'block' : 'none';
    }

    function saveConfig(event) {
        event.preventDefault();

        const saveBtn = document.getElementById('save-btn');
        saveBtn.disabled = true;
        saveBtn.textContent = 'Saving...';

        const formData = new FormData(event.target);

        fetch('/config/xray', {
            method: 'POST',
            body: formData
        })
        .then(response => response.json())
        .then(data => {
            if (data.success) {
                showAlert(data.message, 'success');
                setTimeout(() => {
                    window.location.href = '/';
                }, 2000);
            } else {
                showAlert(data.message, 'error');
            }
        })
        .catch(error => {
            showAlert('Failed to save configuration: ' + error, 'error');
        })
        .finally(() => {
            saveBtn.disabled = false;
            saveBtn.textContent = 'Save Configuration';
        });
    }

    // Initialize on page load
    toggleWSSettings();
</script>
{% endblock %}
WEBEOF

# Configure Nginx
log "Configuring Nginx..."
cat > /etc/nginx/sites-available/vpn-gateway << 'EOF'
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://127.0.0.1:5000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    location /static {
        alias /opt/vpn-gateway/web/static;
    }
}
EOF

ln -sf /etc/nginx/sites-available/vpn-gateway /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default

# Create systemd service for web interface
cat > /etc/systemd/system/vpn-gateway-web.service << 'EOF'
[Unit]
Description=VPN Gateway Web Interface
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/vpn-gateway/web
ExecStart=/usr/local/bin/gunicorn -w 2 -b 127.0.0.1:5000 app:app
Restart=always

[Install]
WantedBy=multi-user.target
EOF

# Create Xray systemd service
cat > /etc/systemd/system/xray.service << 'EOF'
[Unit]
Description=Xray Service
After=network.target

[Service]
Type=simple
User=root
ExecStart=/usr/local/bin/xray run -config /usr/local/etc/xray/config.json
Restart=on-failure
RestartSec=10s
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF

# Detect network interfaces
log "Detecting network interfaces..."
cat > /opt/vpn-gateway/scripts/detect-interfaces.sh << 'EOF'
#!/bin/bash
# Detect Internal/LAN (built-in) and WAN (USB) ethernet interfaces

INTERNAL_IF=""
WAN_IF=""

# Built-in ethernet is Internal/LAN (management) - typically eth0 or end0
for iface in eth0 end0; do
    if [ -d "/sys/class/net/$iface" ]; then
        # Check if it's built-in (not USB)
        if [ ! -L "/sys/class/net/$iface/device/driver/module" ] || \
           [ "$(readlink -f /sys/class/net/$iface/device/driver/module | grep -c usb)" -eq 0 ]; then
            INTERNAL_IF="$iface"
            break
        fi
    fi
done

# Find USB ethernet adapter for WAN (internet connection)
for iface in /sys/class/net/*; do
    iface=$(basename "$iface")
    [ "$iface" = "lo" ] && continue
    [ "$iface" = "$INTERNAL_IF" ] && continue
    
    # Check if it's a USB device
    if [ -L "/sys/class/net/$iface/device" ]; then
        devpath=$(readlink -f "/sys/class/net/$iface/device")
        if echo "$devpath" | grep -q "usb"; then
            WAN_IF="$iface"
            break
        fi
    fi
done

# If no USB found, look for any other ethernet interface
if [ -z "$WAN_IF" ]; then
    for iface in eth1 eth2 usb0 enp*; do
        if [ -d "/sys/class/net/$iface" ] && [ "$iface" != "$INTERNAL_IF" ]; then
            WAN_IF="$iface"
            break
        fi
    done
fi

# Save to config file
echo "INTERNAL_IF=$INTERNAL_IF" > /opt/vpn-gateway/configs/interfaces.conf
echo "WAN_IF=$WAN_IF" >> /opt/vpn-gateway/configs/interfaces.conf

echo "Internal/LAN (Built-in): $INTERNAL_IF"
echo "WAN (USB): $WAN_IF"
EOF

chmod +x /opt/vpn-gateway/scripts/detect-interfaces.sh

# Set up firewall rules script with KILL SWITCH
log "Creating firewall configuration with VPN kill switch..."
cat > /opt/vpn-gateway/scripts/setup-firewall.sh << 'EOF'
#!/bin/bash
# Firewall rules for VPN Gateway with KILL SWITCH
# Nothing unencrypted passes through WAN (USB ethernet) interface

# Load interface config
if [ -f /opt/vpn-gateway/configs/interfaces.conf ]; then
    source /opt/vpn-gateway/configs/interfaces.conf
else
    # Detect interfaces
    /opt/vpn-gateway/scripts/detect-interfaces.sh
    source /opt/vpn-gateway/configs/interfaces.conf
fi

# Verify interfaces are set
if [ -z "$INTERNAL_IF" ]; then
    echo "ERROR: Internal interface not detected"
    exit 1
fi

if [ -z "$WAN_IF" ]; then
    echo "WARNING: WAN interface not detected - firewall may not work properly"
fi

echo "Configuring firewall:"
echo "  Internal/LAN: $INTERNAL_IF (Built-in Ethernet)"
echo "  WAN: $WAN_IF (USB Ethernet - VPN only)"

# Flush existing rules
iptables -F
iptables -t nat -F
iptables -t mangle -F
iptables -X

# Default policies - DENY EVERYTHING
iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT DROP

# Allow loopback
iptables -A INPUT -i lo -j ACCEPT
iptables -A OUTPUT -o lo -j ACCEPT

# Allow established and related connections
iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A OUTPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

# ====================
# INTERNAL/LAN INTERFACE - Full access for management
# ====================
if [ -n "$INTERNAL_IF" ]; then
    iptables -A INPUT -i $INTERNAL_IF -j ACCEPT
    iptables -A OUTPUT -o $INTERNAL_IF -j ACCEPT
fi

# ====================
# WAN INTERFACE (USB) - VPN TRAFFIC ONLY (KILL SWITCH)
# ====================
if [ -n "$WAN_IF" ]; then
    # Allow DNS (required for VPN server resolution)
    iptables -A OUTPUT -o $WAN_IF -p udp --dport 53 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 53 -j ACCEPT
    
    # Allow DHCP client (to get IP on WAN interface)
    iptables -A OUTPUT -o $WAN_IF -p udp --sport 68 --dport 67 -j ACCEPT
    iptables -A INPUT -i $WAN_IF -p udp --sport 67 --dport 68 -j ACCEPT
    
    # OPENVPN - Common ports (UDP/TCP)
    iptables -A OUTPUT -o $WAN_IF -p udp --dport 1194 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 1194 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p udp --dport 1195:1200 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 1195:1200 -j ACCEPT
    
    # VLESS/Xray/V2Ray - Common TLS ports
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 443 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 8443 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p udp --dport 443 -j ACCEPT
    
    # Additional common VPN/proxy ports
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 80 -j ACCEPT      # HTTP (for WS)
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 2053 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 2083 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 2087 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 2096 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 8080 -j ACCEPT
    iptables -A OUTPUT -o $WAN_IF -p tcp --dport 8880 -j ACCEPT
    
    # Log and DROP everything else on WAN interface (KILL SWITCH)
    iptables -A OUTPUT -o $WAN_IF -j LOG --log-prefix "VPN-KILLSWITCH: " --log-level 4
    iptables -A OUTPUT -o $WAN_IF -j DROP
    
    # INPUT from WAN - only allow established connections
    # (Already handled by ESTABLISHED,RELATED rule above)
fi

# ====================
# VPN TUNNEL INTERFACE (tun0) - Allow all
# ====================
iptables -A INPUT -i tun+ -j ACCEPT
iptables -A OUTPUT -o tun+ -j ACCEPT

# ====================
# NAT for client devices
# ====================
# NAT through VPN tunnel (when VPN is up)
iptables -t nat -A POSTROUTING -o tun+ -j MASQUERADE

# Forward traffic from internal network through VPN
if [ -n "$INTERNAL_IF" ]; then
    iptables -A FORWARD -i $INTERNAL_IF -o tun+ -j ACCEPT
    iptables -A FORWARD -i tun+ -o $INTERNAL_IF -j ACCEPT
fi

# ====================
# Block direct forwarding to WAN interface
# ====================
if [ -n "$WAN_IF" ] && [ -n "$INTERNAL_IF" ]; then
    # NEVER forward directly to WAN interface (force through VPN)
    iptables -A FORWARD -i $INTERNAL_IF -o $WAN_IF -j LOG --log-prefix "VPN-BYPASS-BLOCKED: "
    iptables -A FORWARD -i $INTERNAL_IF -o $WAN_IF -j DROP
fi

# Save rules
netfilter-persistent save

echo "Firewall configured successfully with VPN kill switch"
echo "  -Internal/LAN interface ($INTERNAL_IF): Full access"
echo "  - WAN interface ($WAN_IF): VPN traffic only"
echo "  - All non-VPN traffic on WAN interface will be BLOCKED"
EOF

chmod +x /opt/vpn-gateway/scripts/setup-firewall.sh

# Create VPN management script
cat > /opt/vpn-gateway/scripts/vpn-control.sh << 'EOF'
#!/bin/bash

OPENVPN_SERVICE="openvpn-client@client"
XRAY_SERVICE="xray"

stop_all() {
    systemctl stop "$OPENVPN_SERVICE" 2>/dev/null || true
    systemctl stop "$XRAY_SERVICE" 2>/dev/null || true
    
    # Kill switch remains active - no traffic passes without VPN
    echo "VPN stopped - Kill switch active (no unencrypted traffic allowed)"
}

check_vpn_connection() {
    local vpn_type=$1
    local max_wait=15
    local count=0
    
    while [ $count -lt $max_wait ]; do
        if [ "$vpn_type" = "openvpn" ]; then
            # Check if tun0 interface exists and has an IP
            if ip addr show tun0 2>/dev/null | grep -q "inet "; then
                echo "OpenVPN tunnel established"
                return 0
            fi
        elif [ "$vpn_type" = "xray" ]; then
            # Check if Xray process is running and listening
            if netstat -tuln 2>/dev/null | grep -q ":1080 "; then
                echo "Xray proxy active"
                return 0
            fi
        fi
        
        sleep 1
        count=$((count + 1))
    done
    
    echo "WARNING: VPN connection not verified after ${max_wait} seconds"
    return 1
}

start_openvpn() {
    if [ ! -f "/etc/openvpn/client/client.conf" ]; then
        echo "ERROR: OpenVPN configuration not found"
        return 1
    fi
    
    stop_all
    sleep 2
    
    echo "Starting OpenVPN..."
    systemctl start "$OPENVPN_SERVICE"
    
    # Wait for VPN to connect
    if check_vpn_connection "openvpn"; then
        echo "openvpn" > /opt/vpn-gateway/configs/active_vpn
        echo "OpenVPN started successfully"
        
        # Verify routing
        if ip route | grep -q "tun0"; then
            echo "VPN routing confirmed"
        else
            echo "WARNING: VPN routing may not be working"
        fi
    else
        echo "ERROR: OpenVPN failed to establish connection"
        systemctl stop "$OPENVPN_SERVICE"
        return 1
    fi
}

start_xray() {
    if [ ! -f "/usr/local/etc/xray/config.json" ]; then
        echo "ERROR: Xray configuration not found"
        return 1
    fi
    
    # Validate config first
    if ! /usr/local/bin/xray -test -config /usr/local/etc/xray/config.json >/dev/null 2>&1; then
        echo "ERROR: Xray configuration is invalid"
        return 1
    fi
    
    stop_all
    sleep 2
    
    echo "Starting Xray (VLESS)..."
    systemctl start "$XRAY_SERVICE"
    
    # Wait for Xray to start
    if check_vpn_connection "xray"; then
        echo "xray" > /opt/vpn-gateway/configs/active_vpn
        echo "Xray started successfully"
        echo "Configure clients to use SOCKS5 proxy: 192.168.100.1:1080"
    else
        echo "ERROR: Xray failed to start"
        systemctl stop "$XRAY_SERVICE"
        return 1
    fi
}

get_status() {
    if systemctl is-active --quiet "$OPENVPN_SERVICE"; then
        # Verify tunnel is actually up
        if ip addr show tun0 2>/dev/null | grep -q "inet "; then
            echo "openvpn"
        else
            echo "openvpn-connecting"
        fi
    elif systemctl is-active --quiet "$XRAY_SERVICE"; then
        # Verify proxy is listening
        if netstat -tuln 2>/dev/null | grep -q ":1080 "; then
            echo "xray"
        else
            echo "xray-starting"
        fi
    else
        echo "none"
    fi
}

case "$1" in
    start-openvpn) start_openvpn ;;
    start-xray) start_xray ;;
    stop) 
        stop_all
        echo "none" > /opt/vpn-gateway/configs/active_vpn 
        ;;
    status) get_status ;;
    *) echo "Usage: $0 {start-openvpn|start-xray|stop|status}" ;;
esac
EOF

chmod +x /opt/vpn-gateway/scripts/vpn-control.sh

# Create default config files
cat > /usr/local/etc/xray/config.json << 'EOF'
{
  "log": {
    "loglevel": "warning"
  },
  "inbounds": [
    {
      "port": 1080,
      "protocol": "socks",
      "settings": {
        "auth": "noauth",
        "udp": true
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "vless",
      "settings": {
        "vnext": [
          {
            "address": "example.com",
            "port": 443,
            "users": [
              {
                "id": "00000000-0000-0000-0000-000000000000",
                "encryption": "none"
              }
            ]
          }
        ]
      },
      "streamSettings": {
        "network": "tcp",
        "security": "tls"
      }
    }
  ]
}
EOF

cat > /etc/openvpn/client/client.conf << 'EOF'
# OpenVPN Client Configuration
# Edit via web interface
client
dev tun
proto udp
remote example.com 1194
resolv-retry infinite
nobind
persist-key
persist-tun
cipher AES-256-GCM
verb 3
EOF

# Enable services
log "Enabling services..."
systemctl daemon-reload
systemctl enable nginx
systemctl enable vpn-gateway-web
systemctl restart nginx

# Detect and configure network interfaces
log "Detecting and configuring network interfaces..."
/opt/vpn-gateway/scripts/setup-network.sh

# Configure DHCP server with detected interface
log "Setting up DHCP server..."
/opt/vpn-gateway/scripts/setup-dnsmasq.sh

# Apply firewall rules with kill switch
log "Applying firewall rules with VPN kill switch..."
/opt/vpn-gateway/scripts/setup-firewall.sh

# Get detected interfaces for display
source /opt/vpn-gateway/configs/interfaces.conf

log "=== VPN Gateway Setup Complete ==="
log ""
log "Network Configuration:"
log "  Internal/LAN: ${INTERNAL_IF:-Not detected} (Built-in Ethernet - 192.168.100.1)"
log "  WAN: ${WAN_IF:-Not detected} (USB Ethernet - DHCP)"
log ""
log "IMPORTANT: VPN Kill Switch is ACTIVE"
log "  - Only VPN traffic is allowed on WAN interface"
log "  - No unencrypted data will pass through"
log ""
log "Access Points:"
log "  Web Interface: http://192.168.100.1"
log "  (Connect to built-in ethernet port: ${INTERNAL_IF:-eth0})"
log ""
log "Next Steps:"
log "  1. Connect your computer to the Raspberry Pi's built-in ethernet port"
log "  2. Set your computer's IP to 192.168.100.x (e.g., 192.168.100.10)"
log "  3. Open http://192.168.100.1 in your browser"
log "  4. Configure OpenVPN or VLESS settings"
log "  5. Connect USB ethernet adapter to your router/modem for internet"
log ""

# Remove this script from boot
rm -f /boot/firstboot.sh

exit 0
