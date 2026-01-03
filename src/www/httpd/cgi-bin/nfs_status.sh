#!/bin/sh

YI_HACK_PREFIX="/home/yi-hack"

printf "Content-type: text/plain\r\n\r\n"

echo "NFS Hybrid Boot Status"
echo "======================"
echo ""

# Log file
if [ -f /tmp/nfs_boot.log ]; then
    echo "Boot Log (last 30 lines):"
    echo "--------------------------"
    tail -30 /tmp/nfs_boot.log
    echo ""
else
    echo "No boot log found (NFS boot may not have run yet)"
    echo ""
fi

# NFS mounts
echo "NFS Mounts:"
echo "-----------"
mount | grep -E "nfs|overlay" || echo "No NFS/overlay mounts found"
echo ""

# NFS config
echo "NFS Configuration:"
echo "------------------"
if [ -f $YI_HACK_PREFIX/etc/nfs.conf ]; then
    cat $YI_HACK_PREFIX/etc/nfs.conf
else
    echo "No NFS configuration found"
fi
