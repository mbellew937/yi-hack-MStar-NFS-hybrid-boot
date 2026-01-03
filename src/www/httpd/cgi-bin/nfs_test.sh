#!/bin/sh

YI_HACK_PREFIX="/home/yi-hack"
NFS_CONF="$YI_HACK_PREFIX/etc/nfs.conf"

get_nfs_config() {
    key=$1
    grep -w "$key" "$NFS_CONF" 2>/dev/null | cut -d "=" -f2
}

printf "Content-type: text/plain\r\n\r\n"

echo "NFS Connection Test"
echo "==================="
echo ""

NFS_SERVER=$(get_nfs_config NFS_SERVER)
NFS_PATH=$(get_nfs_config NFS_PATH)

if [ -z "$NFS_SERVER" ]; then
    echo "ERROR: NFS_SERVER not configured"
    exit 1
fi

echo "Server: $NFS_SERVER"
echo "Path: $NFS_PATH"
echo ""

# Ping test
echo "Ping test..."
if ping -c 2 -W 2 "$NFS_SERVER" >/dev/null 2>&1; then
    echo "  OK - Server is reachable"
else
    echo "  FAIL - Cannot reach server"
    exit 1
fi

# Port test
echo ""
echo "NFS port test (2049)..."
if nc -z -w 2 "$NFS_SERVER" 2049 2>/dev/null; then
    echo "  OK - NFS port is open"
else
    echo "  FAIL - NFS port not accessible"
fi

# RPC test
echo ""
echo "RPC portmapper test (111)..."
if nc -z -w 2 "$NFS_SERVER" 111 2>/dev/null; then
    echo "  OK - Portmapper is accessible"
else
    echo "  WARN - Portmapper not accessible (may still work)"
fi

echo ""
echo "Test complete"
