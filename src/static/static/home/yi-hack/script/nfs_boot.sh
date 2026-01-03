#!/bin/sh
#
# NFS Hybrid Boot Script for Yi-Hack
# Mounts NFS overlay on top of local filesystem for centralized management
#

YI_HACK_PREFIX="/home/yi-hack"
NFS_CONF="$YI_HACK_PREFIX/etc/nfs.conf"
NFS_LOG="/tmp/nfs_boot.log"
NFS_MNT="/tmp/nfs"

# Logging function
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $*" >> $NFS_LOG
    if [ "$NFS_DEBUG" = "yes" ]; then
        echo "[NFS] $*"
    fi
}

# Get config value
get_nfs_config() {
    key=$1
    grep -w "$key" "$NFS_CONF" 2>/dev/null | cut -d "=" -f2
}

# Replace placeholders in path
expand_path() {
    local path="$1"
    local hostname=$(cat /etc/hostname 2>/dev/null || echo "yi-camera")
    echo "$path" | sed "s/{HOSTNAME}/$hostname/g"
}

# Check if network is ready
wait_for_network() {
    local retries=$1
    local delay=$2
    local count=0
    
    log "Waiting for network..."
    
    while [ $count -lt $retries ]; do
        # Check if we have an IP on wlan0 or eth0
        if ifconfig wlan0 2>/dev/null | grep -q "inet addr:" || \
           ifconfig eth0 2>/dev/null | grep -q "inet addr:"; then
            log "Network is up"
            return 0
        fi
        count=$((count + 1))
        log "Network not ready, attempt $count/$retries"
        sleep $delay
    done
    
    log "Network timeout after $retries attempts"
    return 1
}

# Test NFS server connectivity
test_nfs_server() {
    local server="$1"
    local retries=$2
    local delay=$3
    local count=0
    
    log "Testing NFS server connectivity: $server"
    
    while [ $count -lt $retries ]; do
        if ping -c 1 -W 2 "$server" >/dev/null 2>&1; then
            log "NFS server $server is reachable"
            return 0
        fi
        count=$((count + 1))
        log "NFS server not reachable, attempt $count/$retries"
        sleep $delay
    done
    
    log "Cannot reach NFS server $server"
    return 1
}

# Mount NFS share
mount_nfs() {
    local server="$1"
    local path="$2"
    local mountpoint="$3"
    local opts="$4"
    
    log "Mounting NFS: $server:$path -> $mountpoint"
    
    mkdir -p "$mountpoint"
    
    if mount -t nfs "$server:$path" "$mountpoint" -o "$opts" 2>>$NFS_LOG; then
        log "NFS mount successful"
        return 0
    else
        log "NFS mount failed"
        return 1
    fi
}

# Create overlay mount
create_overlay() {
    local lower="$1"
    local upper="$2"
    local work="$3"
    local target="$4"
    
    log "Creating overlay: lower=$lower upper=$upper -> $target"
    
    mkdir -p "$upper" "$work"
    
    if mount -t overlay overlay -o "lowerdir=$lower,upperdir=$upper,workdir=$work" "$target" 2>>$NFS_LOG; then
        log "Overlay mount successful for $target"
        return 0
    else
        log "Overlay mount failed for $target"
        return 1
    fi
}

# Setup NFS overlay for a target
setup_target_overlay() {
    local target="$1"
    local nfs_base="$2"
    
    case "$target" in
        config)
            local lower="$YI_HACK_PREFIX/etc"
            local upper="$nfs_base/etc/upper"
            local work="$nfs_base/etc/work"
            create_overlay "$lower" "$upper" "$work" "$lower"
            ;;
        scripts)
            local lower="$YI_HACK_PREFIX/script"
            local upper="$nfs_base/script/upper"
            local work="$nfs_base/script/work"
            create_overlay "$lower" "$upper" "$work" "$lower"
            ;;
        www)
            local lower="$YI_HACK_PREFIX/www"
            local upper="$nfs_base/www/upper"
            local work="$nfs_base/www/work"
            create_overlay "$lower" "$upper" "$work" "$lower"
            ;;
        home)
            local lower="/home"
            local upper="$nfs_base/home/upper"
            local work="$nfs_base/home/work"
            create_overlay "$lower" "$upper" "$work" "$lower"
            ;;
        recordings)
            # Special case - bind mount for recordings
            local rec_path=$(get_nfs_config NFS_RECORDINGS_PATH)
            rec_path=$(expand_path "$rec_path")
            if [ -n "$rec_path" ]; then
                mkdir -p "$NFS_MNT/recordings"
                mount_nfs "$NFS_SERVER" "$rec_path" "$NFS_MNT/recordings" "$NFS_OPTS"
                mkdir -p /tmp/sd/record
                mount --bind "$NFS_MNT/recordings" /tmp/sd/record
            fi
            ;;
    esac
}

# Main NFS boot function
nfs_boot() {
    log "=== NFS Hybrid Boot Starting ==="
    
    # Load configuration
    NFS_ENABLE=$(get_nfs_config NFS_ENABLE)
    NFS_SERVER=$(get_nfs_config NFS_SERVER)
    NFS_PATH=$(get_nfs_config NFS_PATH)
    NFS_OPTS=$(get_nfs_config NFS_OPTS)
    NFS_OVERLAY_TARGETS=$(get_nfs_config NFS_OVERLAY_TARGETS)
    NFS_FALLBACK=$(get_nfs_config NFS_FALLBACK)
    NFS_RETRY_COUNT=$(get_nfs_config NFS_RETRY_COUNT)
    NFS_RETRY_DELAY=$(get_nfs_config NFS_RETRY_DELAY)
    NFS_DEBUG=$(get_nfs_config NFS_DEBUG)
    NFS_RECORDINGS=$(get_nfs_config NFS_RECORDINGS)
    
    # Defaults
    NFS_RETRY_COUNT=${NFS_RETRY_COUNT:-3}
    NFS_RETRY_DELAY=${NFS_RETRY_DELAY:-5}
    NFS_OPTS=${NFS_OPTS:-nolock,tcp}
    NFS_FALLBACK=${NFS_FALLBACK:-local}
    
    # Check if NFS is enabled
    if [ "$NFS_ENABLE" != "yes" ]; then
        log "NFS boot disabled"
        return 0
    fi
    
    # Validate configuration
    if [ -z "$NFS_SERVER" ] || [ -z "$NFS_PATH" ]; then
        log "ERROR: NFS_SERVER or NFS_PATH not configured"
        return 1
    fi
    
    # Expand path placeholders
    NFS_PATH=$(expand_path "$NFS_PATH")
    
    log "Configuration loaded:"
    log "  Server: $NFS_SERVER"
    log "  Path: $NFS_PATH"
    log "  Targets: $NFS_OVERLAY_TARGETS"
    log "  Fallback: $NFS_FALLBACK"
    
    # Wait for network
    if ! wait_for_network 30 2; then
        log "Network not available"
        handle_fallback
        return $?
    fi
    
    # Test NFS server
    if ! test_nfs_server "$NFS_SERVER" "$NFS_RETRY_COUNT" "$NFS_RETRY_DELAY"; then
        log "NFS server not reachable"
        handle_fallback
        return $?
    fi
    
    # Mount base NFS share
    mkdir -p "$NFS_MNT"
    if ! mount_nfs "$NFS_SERVER" "$NFS_PATH" "$NFS_MNT" "$NFS_OPTS"; then
        log "Failed to mount NFS share"
        handle_fallback
        return $?
    fi
    
    # Setup overlays for each target
    echo "$NFS_OVERLAY_TARGETS" | tr ',' '\n' | while read target; do
        target=$(echo "$target" | tr -d ' ')
        if [ -n "$target" ]; then
            log "Setting up overlay for: $target"
            setup_target_overlay "$target" "$NFS_MNT"
        fi
    done
    
    # Handle recordings if enabled
    if [ "$NFS_RECORDINGS" = "yes" ]; then
        log "Setting up NFS recordings"
        setup_target_overlay "recordings" "$NFS_MNT"
    fi
    
    log "=== NFS Hybrid Boot Complete ==="
    return 0
}

# Handle fallback behavior
handle_fallback() {
    case "$NFS_FALLBACK" in
        local)
            log "Falling back to local filesystem"
            return 0
            ;;
        retry)
            log "Retrying NFS mount..."
            sleep "$NFS_RETRY_DELAY"
            nfs_boot
            ;;
        halt)
            log "FATAL: NFS mount failed, halting boot"
            return 1
            ;;
    esac
}

# Status check
nfs_status() {
    echo "NFS Hybrid Boot Status"
    echo "======================"
    
    if [ -f "$NFS_LOG" ]; then
        echo "Last log entries:"
        tail -20 "$NFS_LOG"
    fi
    
    echo ""
    echo "NFS Mounts:"
    mount | grep nfs
    
    echo ""
    echo "Overlay Mounts:"
    mount | grep overlay
}

# Main
case "$1" in
    start)
        nfs_boot
        ;;
    status)
        nfs_status
        ;;
    *)
        echo "Usage: $0 {start|status}"
        exit 1
        ;;
esac
