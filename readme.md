# 🚇 GRE Tunnel Manager

**Enhanced GRE Tunnel Manager with Flexible Port Forwarding Configuration**

A powerful, configurable script for managing GRE tunnels between servers with granular port forwarding control. Perfect for bypassing network restrictions while keeping local services accessible.

## 🌟 Features

- **🎯 Flexible Port Control**: Forward only specific ports or exclude certain ports
- **⚙️ Configuration File**: Easy-to-edit config file for all settings
- **🔄 Multiple Forwarding Modes**: Selective, all-except, or all forwarding
- **🧪 Built-in Testing**: Connectivity tests and status checks
- **📝 Logging Support**: Track tunnel operations with detailed logs
- **🔧 Interactive Menu**: User-friendly interface for all operations
- **🔄 Auto-Startup**: Automatically configure system startup scripts
- **🛡️ Security Focused**: Maintains SSH access and critical services

## 🚀 Quick Start

### One-Line Installation
```bash
# Install and run directly from GitHub
curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/gre-tunnel-manager/main/install.sh | sudo bash
```

### Then run the manager
```bash
tunnel-manager
```

## 📋 Requirements

- **Root Access**: Required for network configuration
- **Linux Server**: Ubuntu/Debian/CentOS supported
- **iptables**: For NAT rules (usually pre-installed)
- **iproute2**: For tunnel management (usually pre-installed)
- **Two Servers**: One in restricted network (Iran) and one with free access (Kharej)

## 🔧 Installation Methods

### Method 1: Quick Install (Recommended)
```bash
curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/gre-tunnel-manager/main/install.sh | sudo bash
tunnel-manager
```

### Method 2: Manual Installation
```bash
# Clone repository
git clone https://github.com/YOUR_USERNAME/gre-tunnel-manager.git
cd gre-tunnel-manager

# Make executable
chmod +x tunnel_manager.sh

# Run
sudo ./tunnel_manager.sh
```

### Method 3: Direct Run (Temporary)
```bash
# Download and run directly (doesn't install permanently)
curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/gre-tunnel-manager/main/tunnel_manager.sh | sudo bash
```

## 📖 Usage Guide

### First Time Setup

1. **Create Configuration**
   ```bash
   tunnel-manager
   # Choose option 7: "Create Default Config"
   ```

2. **Edit Configuration**
   ```bash
   # Choose option 5: "Edit Configuration"
   # Or manually edit: nano /opt/gre-tunnel-manager/tunnel_config.conf
   ```

3. **Configure Servers**
   ```bash
   # On Iran server: Choose option 1
   # On Kharej server: Choose option 2
   ```

### Menu Options

```
=== Enhanced GRE Tunnel Manager ===
1) Configure Iran Server      - Set up Iran side of tunnel
2) Configure Kharej Server    - Set up Kharej side of tunnel
3) Remove Tunnel             - Clean up tunnel and rules
4) Show Configuration        - Display current config
5) Edit Configuration        - Edit config file
6) Test Tunnel              - Test connectivity
7) Create Default Config     - Generate default config
0) Exit                     - Exit the program
```

## ⚙️ Configuration Options

### Basic Settings
```bash
# Server IP Addresses
IRAN_IPV4="213.176.127.85"        # Iran server public IP
KHAREJ_IPV4="78.109.16.74"        # Kharej server public IP

# Tunnel Network
IRAN_TUNNEL_IP="172.16.1.1/30"    # Iran tunnel IP
KHAREJ_TUNNEL_IP="172.16.1.2/30"  # Kharej tunnel IP
```

### Forwarding Modes

#### 1. Selective Mode (Recommended)
```bash
FORWARDING_MODE="selective"
LOCAL_PORTS_TCP="22,80,443"       # Keep these on Iran
FORWARD_PORTS_TCP="8080,10443"    # Forward these to Kharej
```

#### 2. All Except Mode
```bash
FORWARDING_MODE="all_except"
LOCAL_PORTS_TCP="22,80,443"       # Keep these on Iran
LOCAL_PORTS_UDP=""                # Forward all UDP
```

#### 3. Forward All Mode
```bash
FORWARDING_MODE="all"             # Forward everything except SSH
```

## 🎯 Use Cases & Examples

### Use Case 1: Web Server + V2Ray Proxy
**Scenario**: Run Nginx on Iran server, V2Ray on Kharej server

```bash
FORWARDING_MODE="selective"
LOCAL_PORTS_TCP="22,80,443"       # Nginx handles web traffic
FORWARD_PORTS_TCP="8080,10443"    # V2Ray ports go to Kharej
```

### Use Case 2: Game Server + Web Services
**Scenario**: Keep web services local, forward game servers

```bash
FORWARDING_MODE="selective"
LOCAL_PORTS_TCP="22,80,443,3000"  # Web services stay local
FORWARD_PORTS_TCP="25565,7777"    # Game servers to Kharej
```

### Use Case 3: Development Environment
**Scenario**: Forward everything except essential services

```bash
FORWARDING_MODE="all_except"
LOCAL_PORTS_TCP="22,80,443,3000,8000"  # Keep dev services local
```

## 🔍 Testing & Troubleshooting

### Test Tunnel Connectivity
```bash
tunnel-manager
# Choose option 6: "Test Tunnel"
```

### Manual Testing
```bash
# Check if tunnel interface exists
ip link show GRE

# Test ping through tunnel
ping 172.16.1.2

# Check iptables rules
iptables -t nat -L PREROUTING -n --line-numbers

# Check listening ports
ss -tlnp | grep -E ':(80|443|22)'
```

### Common Issues

#### 1. "Port already in use" Error
```bash
# Check what's using the port
ss -tlnp | grep :443

# Stop conflicting service
systemctl stop nginx  # or other service

# Reconfigure tunnel
tunnel-manager
```

#### 2. Cannot Connect Through Tunnel
```bash
# Check if tunnel is up
ip link show GRE

# Check routing
ip route show

# Test direct connectivity
ping KHAREJ_IP
```

#### 3. Iptables Rules Not Working
```bash
# Clear and reconfigure
tunnel-manager
# Choose option 3 (Remove)
# Then reconfigure
```

## 🔄 Updates & Maintenance

### Update to Latest Version
```bash
# If installed via install.sh
curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/gre-tunnel-manager/main/update.sh | sudo bash

# Or manually
cd /opt/gre-tunnel-manager
curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/gre-tunnel-manager/main/tunnel_manager.sh -o tunnel_manager.sh
chmod +x tunnel_manager.sh
```

### Backup Configuration
```bash
# Backup config file
cp /opt/gre-tunnel-manager/tunnel_config.conf ~/tunnel_config_backup.conf

# Backup iptables rules
iptables-save > ~/iptables_backup.rules
```

### Auto-Startup
The script automatically configures `/etc/rc.local` for system startup. To disable:
```bash
tunnel-manager
# Choose option 3: "Remove Tunnel"
```

## 📁 File Locations

```
/opt/gre-tunnel-manager/
├── tunnel_manager.sh           # Main script
├── tunnel_config.conf          # Configuration file
└── tunnel_config.conf.backup   # Backup config (if exists)

/usr/local/bin/tunnel-manager   # Symlink for easy access
/var/log/gre_tunnel.log         # Log file (if logging enabled)
/etc/rc.local                   # Auto-startup script
```

## 🛡️ Security Considerations

- **SSH Access**: Always preserved on port 22
- **Firewall Rules**: Only affects NAT, doesn't open new ports
- **Root Access**: Required for network configuration
- **Log Files**: May contain sensitive information
- **Configuration**: Contains server IPs (keep secure)

## 🔧 Advanced Configuration

### Custom Tunnel Settings
```bash
TUNNEL_NAME="GRE"              # Tunnel interface name
TUNNEL_MTU="1420"              # Maximum transmission unit
ENABLE_IPV4_FORWARDING="true"  # Enable IP forwarding
ENABLE_MASQUERADE="true"       # Enable NAT masquerading
```

### Logging Configuration
```bash
LOG_FILE="/var/log/gre_tunnel.log"
ENABLE_LOGGING="true"
```

### Port Range Examples
```bash
# Single ports
FORWARD_PORTS_TCP="8080,9000,10443"

# Port ranges
FORWARD_PORTS_TCP="8000-9000,10443"

# Mixed
FORWARD_PORTS_TCP="8080,9000-9100,10443"
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature-name`
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## 📝 Changelog

### v2.0.0
- ✅ Added configuration file support
- ✅ Multiple forwarding modes
- ✅ Built-in testing tools
- ✅ Enhanced logging
- ✅ Interactive menu system

### v1.0.0
- ✅ Basic GRE tunnel setup
- ✅ Simple port forwarding

## 📄 License

MIT License - see [LICENSE](LICENSE) file for details.

## 🆘 Support

- **Issues**: [GitHub Issues](https://github.com/YOUR_USERNAME/gre-tunnel-manager/issues)
- **Discussions**: [GitHub Discussions](https://github.com/YOUR_USERNAME/gre-tunnel-manager/discussions)
- **Documentation**: This README and inline script comments

## 🙏 Acknowledgments

- Thanks to the Linux networking community
- Inspired by various tunnel management solutions
- Built for practical network freedom needs

---

**⚡ Quick Commands Reference:**

```bash
# Install
curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/gre-tunnel-manager/main/install.sh | sudo bash

# Run
tunnel-manager

# Update
curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/gre-tunnel-manager/main/update.sh | sudo bash

# Test
tunnel-manager  # Choose option 6

# Remove
tunnel-manager  # Choose option 3
```

**Happy Tunneling! 🚀**