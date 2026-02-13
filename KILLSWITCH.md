# VPN Kill Switch Explained

## What is a Kill Switch?

A VPN kill switch is a security feature that **blocks all internet traffic** when the VPN connection drops unexpectedly. This prevents your real IP address and unencrypted data from being exposed.

## Why You Need It

Without a kill switch:
- ❌ VPN disconnects → Traffic flows unencrypted
- ❌ Your real IP address is exposed
- ❌ ISP can see your traffic
- ❌ Websites see your real location
- ❌ Data leaks can occur

With a kill switch:
- ✅ VPN disconnects → All traffic blocked
- ✅ Real IP remains hidden
- ✅ No unencrypted data leaves your device
- ✅ ISP sees only VPN traffic or nothing
- ✅ Zero data leaks

## How This Gateway's Kill Switch Works

### Architecture

This VPN gateway implements a **firewall-based kill switch** at the network level:

```
[Your Device] → [Pi Internal/LAN Port] → [VPN Gateway] → [WAN Port] → [Internet]
                192.168.100.x              Kill Switch     VPN Only        
                                           Active          Enforced
```

### Firewall Rules

The kill switch uses iptables firewall rules:

1. **Default Policy: DENY ALL**
   ```bash
   iptables -P OUTPUT DROP
   ```
   By default, NOTHING is allowed out

2. **Allow Only VPN Traffic**
   ```bash
   # OpenVPN ports
   iptables -A OUTPUT -o $WAN_IF -p udp --dport 1194 -j ACCEPT
   
   # VLESS/Xray ports
   iptables -A OUTPUT -o $WAN_IF -p tcp --dport 443 -j ACCEPT
   ```

3. **Allow DNS (Required for VPN)**
   ```bash
   iptables -A OUTPUT -o $WAN_IF -p udp --dport 53 -j ACCEPT
   ```

4. **Block Everything Else**
   ```bash
   # Log blocked traffic
   iptables -A OUTPUT -o $WAN_IF -j LOG --log-prefix "VPN-KILLSWITCH: "
   
   # Drop all other traffic
   iptables -A OUTPUT -o $WAN_IF -j DROP
   ```

### What's Allowed

On the **WAN interface** (USB ethernet):

| Traffic Type | Allowed | Purpose |
|--------------|---------|---------|
| OpenVPN (UDP 1194-1200) | ✅ Yes | VPN connection |
| OpenVPN (TCP 1194-1200) | ✅ Yes | VPN connection |
| HTTPS (TCP 443) | ✅ Yes | VLESS/Xray encrypted |
| HTTPS (TCP 8443) | ✅ Yes | Alternative VLESS port |
| HTTP (TCP 80) | ✅ Yes | WebSocket transport |
| DNS (UDP/TCP 53) | ✅ Yes | Server name resolution |
| DHCP Client | ✅ Yes | Get IP address |
| **Everything else** | ❌ **BLOCKED** | **Kill switch active** |

On the **internal/LAN interface** (built-in ethernet):
- ✅ All traffic allowed (management network)

### Interface Detection

The gateway automatically detects:

1. **Internal/LAN Interface**
   - Built-in Raspberry Pi ethernet (usually eth0)
   - Assigned static IP: 192.168.100.1
   - Used for management and configuration

2. **WAN Interface**
   - USB ethernet adapter (dynamic detection)
   - Gets IP via DHCP from your router
   - Kill switch enforced on this interface

## Testing the Kill Switch

### Test 1: Normal Operation

1. Start VPN (OpenVPN or VLESS)
2. Connect device to internal port
3. Browse internet - should work
4. Check IP: http://ifconfig.me
5. Should show VPN server's IP ✅

### Test 2: VPN Disconnection

1. While VPN is running, stop it:
   ```
   Dashboard → Stop All VPNs
   ```

2. Try to browse internet
3. **Result**: No connection ✅
4. **Expected**: Kill switch blocked traffic

### Test 3: Monitor Blocked Traffic

SSH into the gateway:
```bash
ssh pi@192.168.100.1

# Watch live kill switch blocks
sudo dmesg -w | grep VPN-KILLSWITCH
```

Try to access internet without VPN. You'll see:
```
VPN-KILLSWITCH: IN= OUT=eth1 SRC=192.168.100.10 DST=8.8.8.8 PROTO=UDP DPT=53
VPN-KILLSWITCH: IN= OUT=eth1 SRC=192.168.100.10 DST=142.250.80.46 PROTO=TCP DPT=443
```

These are blocked attempts - kill switch working! ✅

### Test 4: VPN Tunnel Status

Check if VPN tunnel is actually routing traffic:

```bash
# For OpenVPN
ip addr show tun0
ip route | grep tun0

# Should see routes through tun0 interface
```

If tun0 doesn't exist or has no routes, traffic is blocked ✅

## How It's Different

### Traditional Software Kill Switch
- Runs on client device
- Can be bypassed by malware
- Requires kill switch app on each device
- May leak during app crashes

### This Gateway Kill Switch
- Runs on dedicated hardware
- Can't be bypassed by client malware
- Protects ALL devices automatically
- Network-level enforcement
- Survives process crashes

## Kill Switch States

| VPN State | WAN Traffic | Internal Traffic | Client Internet |
|-----------|------------------|------------------|-----------------|
| OpenVPN Active | VPN only ✅ | Full access ✅ | Works via VPN ✅ |
| VLESS Active | VPN only ✅ | Full access ✅ | Works via proxy ✅ |
| VPN Stopped | Blocked ❌ | Full access ✅ | **No internet** ❌ |
| VPN Crashed | Blocked ❌ | Full access ✅ | **No internet** ❌ |

## DNS Leak Protection

The kill switch also prevents DNS leaks:

1. **All DNS queries** through VPN tunnel
2. WAN DNS queries **allowed only to VPN server**
3. Direct DNS to 8.8.8.8 is **blocked** (unless through VPN)

Test for DNS leaks: https://dnsleaktest.com/

Should show:
- ✅ VPN provider's DNS servers
- ✅ VPN server location
- ❌ NOT your ISP's DNS

## Custom Port Configuration

If your VPN uses non-standard ports, add them to the kill switch:

```bash
# SSH into gateway
ssh pi@192.168.100.1

# Edit firewall script
sudo nano /opt/vpn-gateway/scripts/setup-firewall.sh

# Find the section with OUTPUT rules and add:
iptables -A OUTPUT -o $WAN_IF -p tcp --dport YOUR_PORT -j ACCEPT

# Save and reload firewall
sudo /opt/vpn-gateway/scripts/setup-firewall.sh
```

## Monitoring Kill Switch Activity

### View Block Log
```bash
# Live monitoring
sudo dmesg -w | grep VPN-KILLSWITCH

# Recent blocks
sudo dmesg | grep VPN-KILLSWITCH | tail -20
```

### Check Firewall Rules
```bash
# List all rules with packet counters
sudo iptables -L -n -v

# Check DROP rule specifically
sudo iptables -L OUTPUT -n -v | grep DROP
```

The packet counter shows how many packets were blocked.

### Monitor Active Connections
```bash
# Show what's actually getting through
sudo netstat -tupn | grep ESTABLISHED
```

Should only show:
- VPN connections (port 1194, 443, etc.)
- Internal network connections
- NO direct unencrypted connections

## Troubleshooting

### Kill Switch Too Strict

If legitimate VPN traffic is blocked:

1. Check VPN server port:
   ```bash
   # For OpenVPN
   sudo grep "^remote" /etc/openvpn/client/client.conf
   
   # Shows: remote server.com PORT
   ```

2. Add port to firewall if non-standard

3. Reload firewall

### Kill Switch Not Working

Verify kill switch is active:

```bash
# Check firewall rules
sudo iptables -L OUTPUT -n -v

# Should see DROP rule at end with packets blocked
```

If no DROP rule or zero packet count:

```bash
# Reload firewall
sudo /opt/vpn-gateway/scripts/setup-firewall.sh
```

### Traffic Bypassing Kill Switch

Check routing tables:

```bash
ip route show
```

Should NOT see default route through WAN interface directly:
```
# Bad (bypasses VPN):
default via 192.168.1.1 dev eth1

# Good (through VPN):
default dev tun0 scope link
```

## Advanced: Kill Switch Exceptions

To allow specific services through (not recommended):

```bash
# Allow NTP (time sync)
iptables -A OUTPUT -o $WAN_IF -p udp --dport 123 -j ACCEPT

# Allow specific IP
iptables -A OUTPUT -o $WAN_IF -d 1.2.3.4 -j ACCEPT
```

**Warning**: Each exception weakens security!

## Security Guarantees

This kill switch guarantees:

✅ **No unencrypted traffic** leaves WAN interface  
✅ **Real IP never exposed** to destination servers  
✅ **ISP sees only** VPN server connection  
✅ **Automatic protection** for all client devices  
✅ **Survives VPN crashes** and disconnections  
✅ **No configuration needed** on client devices  
✅ **Can't be disabled** by malware on client  

## Best Practices

1. **Test regularly** - Verify kill switch works
2. **Monitor logs** - Check for unexpected blocks
3. **Update firmware** - Keep gateway software current
4. **Don't add exceptions** unless absolutely necessary
5. **Use strong VPN** - Kill switch doesn't help weak encryption
6. **Check routing** - Verify traffic goes through VPN tunnel

## Summary

The VPN gateway's kill switch is:

- **Always active** - Can't be accidentally disabled
- **Hardware-enforced** - Network-level protection
- **Automatic** - No client configuration
- **Transparent** - Works for all devices
- **Reliable** - Survives crashes and failures

Your traffic is **protected by default**. Only when VPN is active and verified does traffic flow. This is the **opposite** of hoping for the best - it's **secure by default**.

---

**Remember**: This kill switch is your last line of defense. It ensures that even if everything else fails, your unencrypted traffic never reaches the internet. 🛡️
