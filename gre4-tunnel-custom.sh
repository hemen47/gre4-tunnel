#!/bin/bash

# Enhanced GRE Tunnel Script with Configuration File
# Version: 2.0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$SCRIPT_DIR/tunnel_config.conf"

# Check if script is run as root
if [[ $EUID -ne 0 ]]; then
   echo "This script must be run as root"
   exit 1
fi

# Function to create default configuration file
create_default_config() {
    cat > "$CONFIG_FILE" << 'EOF'
# GRE Tunnel Configuration File
# Edit this file to customize your tunnel settings

# Server IP Addresses
IRAN_IPV4="213.176.127.85"
KHAREJ_IPV4="78.109.16.74"

# Tunnel Settings
TUNNEL_NAME="GRE"
TUNNEL_MTU="1420"
IRAN_TUNNEL_IP="172.16.1.1/30"
KHAREJ_TUNNEL_IP="172.16.1.2/30"

# Port Forwarding Mode
# Options: "selective", "all_except", "all"
FORWARDING_MODE="selective"

# Ports to keep LOCAL on Iran server (not forwarded)
# These ports will be handled by Iran server services
LOCAL_PORTS_TCP="22,80,443"
LOCAL_PORTS_UDP=""

# Ports to FORWARD to Kharej server
# Format: single ports (8080,9000) or ranges (8000-9000)
FORWARD_PORTS_TCP="8080,10443,8443,9443"
FORWARD_PORTS_UDP="53,1194"

# Advanced Settings
ENABLE_MASQUERADE="true"
ENABLE_IPV4_FORWARDING="true"
CLEAR_EXISTING_RULES="true"

# Logging
LOG_FILE="/var/log/gre_tunnel.log"
ENABLE_LOGGING="true"
EOF
    echo "Default configuration file created: $CONFIG_FILE"
    echo "Please edit the configuration file and run the script again."
}

# Function to load configuration
load_config() {
    if [[ ! -f "$CONFIG_FILE" ]]; then
        echo "Configuration file not found: $CONFIG_FILE"
        echo "Creating default configuration..."
        create_default_config
        exit 0
    fi
    
    # Source the configuration file
    source "$CONFIG_FILE"
    
    # Validate required variables
    if [[ -z "$IRAN_IPV4" || -z "$KHAREJ_IPV4" ]]; then
        echo "Error: IRAN_IPV4 and KHAREJ_IPV4 must be set in config file"
        exit 1
    fi
}

# Function to log messages
log_message() {
    local message="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    echo "$message"
    
    if [[ "$ENABLE_LOGGING" == "true" ]]; then
        echo "[$timestamp] $message" >> "$LOG_FILE"
    fi
}

# Function to validate IPv4 address
validate_ipv4() {
    local ip=$1
    if [[ $ip =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
        IFS='.' read -r -a octets <<< "$ip"
        for octet in "${octets[@]}"; do
            if [[ $octet -gt 255 ]]; then
                echo "Invalid IPv4 address: $ip"
                return 1
            fi
        done
        return 0
    else
        echo "Invalid IPv4 address: $ip"
        return 1
    fi
}

# Function to clear existing rules
clear_existing_rules() {
    if [[ "$CLEAR_EXISTING_RULES" == "true" ]]; then
        log_message "Clearing existing iptables NAT rules..."
        iptables -t nat -F PREROUTING 2>/dev/null || true
        iptables -t nat -F POSTROUTING 2>/dev/null || true
    fi
}

# Function to create iptables rules based on configuration
create_iptables_rules() {
    log_message "Creating iptables rules with mode: $FORWARDING_MODE"
    
    case "$FORWARDING_MODE" in
        "selective")
            # Keep SSH on Iran
            iptables -t nat -A PREROUTING -p tcp --dport 22 -j DNAT --to-destination $IRAN_TUNNEL_IP
            
            # Forward specific TCP ports
            if [[ -n "$FORWARD_PORTS_TCP" ]]; then
                IFS=',' read -ra PORTS <<< "$FORWARD_PORTS_TCP"
                for port in "${PORTS[@]}"; do
                    if [[ "$port" == *"-"* ]]; then
                        # Port range
                        iptables -t nat -A PREROUTING -p tcp --dport "$port" -j DNAT --to-destination "172.16.1.2:$port"
                        log_message "Forwarding TCP port range: $port"
                    else
                        # Single port
                        iptables -t nat -A PREROUTING -p tcp --dport "$port" -j DNAT --to-destination "172.16.1.2:$port"
                        log_message "Forwarding TCP port: $port"
                    fi
                done
            fi
            
            # Forward specific UDP ports
            if [[ -n "$FORWARD_PORTS_UDP" ]]; then
                IFS=',' read -ra PORTS <<< "$FORWARD_PORTS_UDP"
                for port in "${PORTS[@]}"; do
                    if [[ "$port" == *"-"* ]]; then
                        # Port range
                        iptables -t nat -A PREROUTING -p udp --dport "$port" -j DNAT --to-destination "172.16.1.2:$port"
                        log_message "Forwarding UDP port range: $port"
                    else
                        # Single port
                        iptables -t nat -A PREROUTING -p udp --dport "$port" -j DNAT --to-destination "172.16.1.2:$port"
                        log_message "Forwarding UDP port: $port"
                    fi
                done
            fi
            ;;
            
        "all_except")
            # Keep SSH on Iran
            iptables -t nat -A PREROUTING -p tcp --dport 22 -j DNAT --to-destination $IRAN_TUNNEL_IP
            
            # Create rules to keep local ports local (do nothing for these ports)
            # Then forward everything else
            
            # Build exclude string for TCP
            local tcp_exclude=""
            if [[ -n "$LOCAL_PORTS_TCP" ]]; then
                IFS=',' read -ra PORTS <<< "$LOCAL_PORTS_TCP"
                for port in "${PORTS[@]}"; do
                    if [[ "$port" != "22" ]]; then  # SSH already handled
                        tcp_exclude="$tcp_exclude ! --dport $port"
                    fi
                done
            fi
            
            # Forward all TCP except local ports
            if [[ -n "$tcp_exclude" ]]; then
                iptables -t nat -A PREROUTING -p tcp $tcp_exclude -j DNAT --to-destination 172.16.1.2:1-65535
            else
                iptables -t nat -A PREROUTING -p tcp ! --dport 22 -j DNAT --to-destination 172.16.1.2:1-65535
            fi
            
            # Forward all UDP except local ports
            local udp_exclude=""
            if [[ -n "$LOCAL_PORTS_UDP" ]]; then
                IFS=',' read -ra PORTS <<< "$LOCAL_PORTS_UDP"
                for port in "${PORTS[@]}"; do
                    udp_exclude="$udp_exclude ! --dport $port"
                done
                iptables -t nat -A PREROUTING -p udp $udp_exclude -j DNAT --to-destination 172.16.1.2:1-65535
            else
                iptables -t nat -A PREROUTING -p udp -j DNAT --to-destination 172.16.1.2:1-65535
            fi
            ;;
            
        "all")
            # Forward everything except SSH
            iptables -t nat -A PREROUTING -p tcp --dport 22 -j DNAT --to-destination $IRAN_TUNNEL_IP
            iptables -t nat -A PREROUTING -p tcp ! --dport 22 -j DNAT --to-destination 172.16.1.2:1-65535
            iptables -t nat -A PREROUTING -p udp -j DNAT --to-destination 172.16.1.2:1-65535
            ;;
    esac
    
    # Enable masquerading
    if [[ "$ENABLE_MASQUERADE" == "true" ]]; then
        iptables -t nat -A POSTROUTING -j MASQUERADE
        log_message "Masquerading enabled"
    fi
}

# Function to create and execute /etc/rc.local for Iran Server
create_rc_local_iran() {
    log_message "Creating /etc/rc.local for Iran Server..."
    
    cat > /etc/rc.local << EOF
#!/bin/bash

# Auto-generated by GRE Tunnel Script
# Configuration file: $CONFIG_FILE

# Enable IPv4 forwarding
$([ "$ENABLE_IPV4_FORWARDING" == "true" ] && echo "sysctl -w net.ipv4.conf.all.forwarding=1")

# Configure GRE tunnel
ip tunnel del $TUNNEL_NAME 2>/dev/null || true
ip tunnel add $TUNNEL_NAME mode gre remote $KHAREJ_IPV4 local $IRAN_IPV4
ip addr add $IRAN_TUNNEL_IP dev $TUNNEL_NAME
ip link set $TUNNEL_NAME mtu $TUNNEL_MTU
ip link set $TUNNEL_NAME up

# Clear existing rules
$([ "$CLEAR_EXISTING_RULES" == "true" ] && echo "iptables -t nat -F PREROUTING 2>/dev/null || true")
$([ "$CLEAR_EXISTING_RULES" == "true" ] && echo "iptables -t nat -F POSTROUTING 2>/dev/null || true")

# Configure iptables NAT rules
EOF
    
    # Add the iptables rules to rc.local
    case "$FORWARDING_MODE" in
        "selective")
            echo "iptables -t nat -A PREROUTING -p tcp --dport 22 -j DNAT --to-destination $IRAN_TUNNEL_IP" >> /etc/rc.local
            
            if [[ -n "$FORWARD_PORTS_TCP" ]]; then
                IFS=',' read -ra PORTS <<< "$FORWARD_PORTS_TCP"
                for port in "${PORTS[@]}"; do
                    echo "iptables -t nat -A PREROUTING -p tcp --dport $port -j DNAT --to-destination 172.16.1.2:$port" >> /etc/rc.local
                done
            fi
            
            if [[ -n "$FORWARD_PORTS_UDP" ]]; then
                IFS=',' read -ra PORTS <<< "$FORWARD_PORTS_UDP"
                for port in "${PORTS[@]}"; do
                    echo "iptables -t nat -A PREROUTING -p udp --dport $port -j DNAT --to-destination 172.16.1.2:$port" >> /etc/rc.local
                done
            fi
            ;;
            
        "all_except")
            echo "iptables -t nat -A PREROUTING -p tcp --dport 22 -j DNAT --to-destination $IRAN_TUNNEL_IP" >> /etc/rc.local
            
            local tcp_exclude=""
            if [[ -n "$LOCAL_PORTS_TCP" ]]; then
                IFS=',' read -ra PORTS <<< "$LOCAL_PORTS_TCP"
                for port in "${PORTS[@]}"; do
                    if [[ "$port" != "22" ]]; then
                        tcp_exclude="$tcp_exclude ! --dport $port"
                    fi
                done
            fi
            
            if [[ -n "$tcp_exclude" ]]; then
                echo "iptables -t nat -A PREROUTING -p tcp $tcp_exclude -j DNAT --to-destination 172.16.1.2:1-65535" >> /etc/rc.local
            else
                echo "iptables -t nat -A PREROUTING -p tcp ! --dport 22 -j DNAT --to-destination 172.16.1.2:1-65535" >> /etc/rc.local
            fi
            
            local udp_exclude=""
            if [[ -n "$LOCAL_PORTS_UDP" ]]; then
                IFS=',' read -ra PORTS <<< "$LOCAL_PORTS_UDP"
                for port in "${PORTS[@]}"; do
                    udp_exclude="$udp_exclude ! --dport $port"
                done
                echo "iptables -t nat -A PREROUTING -p udp $udp_exclude -j DNAT --to-destination 172.16.1.2:1-65535" >> /etc/rc.local
            else
                echo "iptables -t nat -A PREROUTING -p udp -j DNAT --to-destination 172.16.1.2:1-65535" >> /etc/rc.local
            fi
            ;;
            
        "all")
            echo "iptables -t nat -A PREROUTING -p tcp --dport 22 -j DNAT --to-destination $IRAN_TUNNEL_IP" >> /etc/rc.local
            echo "iptables -t nat -A PREROUTING -p tcp ! --dport 22 -j DNAT --to-destination 172.16.1.2:1-65535" >> /etc/rc.local
            echo "iptables -t nat -A PREROUTING -p udp -j DNAT --to-destination 172.16.1.2:1-65535" >> /etc/rc.local
            ;;
    esac
    
    if [[ "$ENABLE_MASQUERADE" == "true" ]]; then
        echo "iptables -t nat -A POSTROUTING -j MASQUERADE" >> /etc/rc.local
    fi
    
    echo "exit 0" >> /etc/rc.local
    
    chmod +x /etc/rc.local
    log_message "/etc/rc.local created and made executable."
    
    log_message "Executing /etc/rc.local to apply changes immediately..."
    if bash /etc/rc.local; then
        log_message "Changes applied successfully."
    else
        log_message "Error: Failed to execute /etc/rc.local. Check the configuration."
        exit 1
    fi
}

# Function to create and execute /etc/rc.local for Kharej Server
create_rc_local_kharej() {
    log_message "Creating /etc/rc.local for Kharej Server..."
    
    cat > /etc/rc.local << EOF
#!/bin/bash

# Auto-generated by GRE Tunnel Script
# Configuration file: $CONFIG_FILE

# Enable IPv4 forwarding
$([ "$ENABLE_IPV4_FORWARDING" == "true" ] && echo "sysctl -w net.ipv4.conf.all.forwarding=1")

# Configure GRE tunnel
ip tunnel del $TUNNEL_NAME 2>/dev/null || true
ip tunnel add $TUNNEL_NAME mode gre local $KHAREJ_IPV4 remote $IRAN_IPV4
ip addr add $KHAREJ_TUNNEL_IP dev $TUNNEL_NAME
ip link set $TUNNEL_NAME mtu $TUNNEL_MTU
ip link set $TUNNEL_NAME up

exit 0
EOF
    
    chmod +x /etc/rc.local
    log_message "/etc/rc.local created and made executable."
    
    log_message "Executing /etc/rc.local to apply changes immediately..."
    if bash /etc/rc.local; then
        log_message "Changes applied successfully."
    else
        log_message "Error: Failed to execute /etc/rc.local. Check the configuration."
        exit 1
    fi
}

# Function to remove GRE tunnel and NAT rules
remove_tunnel() {
    log_message "Removing GRE tunnel and NAT rules..."
    
    # Remove GRE tunnel
    ip tunnel del $TUNNEL_NAME 2>/dev/null || log_message "No $TUNNEL_NAME tunnel found or already removed."
    
    # Remove iptables NAT rules
    iptables -t nat -F PREROUTING 2>/dev/null || log_message "PREROUTING rules already cleared."
    iptables -t nat -F POSTROUTING 2>/dev/null || log_message "POSTROUTING rules already cleared."
    
    # Remove /etc/rc.local
    if [[ -f /etc/rc.local ]]; then
        log_message "Removing /etc/rc.local..."
        rm /etc/rc.local
        log_message "/etc/rc.local removed."
    else
        log_message "/etc/rc.local does not exist."
    fi
    
    log_message "Tunnel and NAT rules removal completed."
}

# Function to show current configuration
show_config() {
    echo "=== Current Configuration ==="
    if [[ -f "$CONFIG_FILE" ]]; then
        cat "$CONFIG_FILE"
    else
        echo "Configuration file not found: $CONFIG_FILE"
    fi
    echo "============================"
}

# Function to test tunnel connectivity
test_tunnel() {
    load_config
    
    echo "=== Tunnel Connectivity Test ==="
    echo "Testing GRE tunnel connectivity..."
    
    if ip link show $TUNNEL_NAME &>/dev/null; then
        echo "✓ GRE tunnel interface exists"
        
        if ip addr show $TUNNEL_NAME | grep -q "inet"; then
            echo "✓ Tunnel has IP address assigned"
            
            # Test ping to remote tunnel endpoint
            if ping -c 3 172.16.1.2 &>/dev/null; then
                echo "✓ Can ping remote tunnel endpoint (172.16.1.2)"
            else
                echo "✗ Cannot ping remote tunnel endpoint (172.16.1.2)"
            fi
        else
            echo "✗ Tunnel has no IP address assigned"
        fi
    else
        echo "✗ GRE tunnel interface does not exist"
    fi
    
    echo "=== NAT Rules Status ==="
    iptables -t nat -L PREROUTING -n --line-numbers
    echo "========================="
}

# Main menu
main_menu() {
    echo "=== Enhanced GRE Tunnel Manager ==="
    echo "1) Configure Iran Server"
    echo "2) Configure Kharej Server"
    echo "3) Remove Tunnel"
    echo "4) Show Configuration"
    echo "5) Edit Configuration"
    echo "6) Test Tunnel"
    echo "7) Create Default Config"
    echo "0) Exit"
    echo "================================="
    read -p "Enter choice (0-7): " choice
    
    case "$choice" in
        1)
            load_config
            validate_ipv4 "$IRAN_IPV4" || exit 1
            validate_ipv4 "$KHAREJ_IPV4" || exit 1
            create_rc_local_iran
            ;;
        2)
            load_config
            validate_ipv4 "$IRAN_IPV4" || exit 1
            validate_ipv4 "$KHAREJ_IPV4" || exit 1
            create_rc_local_kharej
            ;;
        3)
            load_config
            remove_tunnel
            ;;
        4)
            show_config
            ;;
        5)
            if [[ -f "$CONFIG_FILE" ]]; then
                ${EDITOR:-nano} "$CONFIG_FILE"
                echo "Configuration file edited. Please run the script again to apply changes."
            else
                echo "Configuration file not found. Creating default configuration..."
                create_default_config
            fi
            ;;
        6)
            test_tunnel
            ;;
        7)
            create_default_config
            ;;
        0)
            echo "Exiting..."
            exit 0
            ;;
        *)
            echo "Invalid choice. Please select 0-7."
            main_menu
            ;;
    esac
}

# Run main menu
main_menu