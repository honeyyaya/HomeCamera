#!/bin/sh
# 板上路径 /system/wifi/wifi_start.sh。固定 192.168.0.106，网关不回 ping 也不清地址、不走 DHCP。

WLAN_IF="wlan0"
WPAS_PID_FILE="/var/run/wpa_supplicant/$WLAN_IF"
WPAS_CONF="/system/wifi/config/wpa_supplicant.conf"
STATIC_IP="192.168.0.106"
NETMASK="255.255.255.0"
GATEWAY="192.168.0.1"

echo "==================== wifi ==================="

ifconfig "$WLAN_IF" up >/dev/null 2>&1

echo "Killing existing wpa_supplicant..."
killall wpa_supplicant >/dev/null 2>&1
usleep 200000

echo "Starting wpa_supplicant..."
mkdir -p /var/run/wpa_supplicant
wpa_supplicant -i "$WLAN_IF" -Dnl80211 -c"$WPAS_CONF" -B

usleep 500000

echo "Setting static IP: $STATIC_IP"
ifconfig "$WLAN_IF" "$STATIC_IP" netmask "$NETMASK"
route add default gw "$GATEWAY" dev "$WLAN_IF" 2>/dev/null

if ping -c 1 -W 2 "$GATEWAY" >/dev/null 2>&1; then
    echo "Static IP configured successfully. Gateway is reachable."
else
    echo "Gateway $GATEWAY did not answer ping. Keeping static IP $STATIC_IP."
fi

ifconfig "$WLAN_IF" up

echo "================ End of wifi ================"
