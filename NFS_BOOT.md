# NFS Hybrid Boot for Yi-Hack

This fork adds **NFS Hybrid Boot** capability to yi-hack-MStar, allowing centralized management of multiple Yi cameras from a single NFS server while maintaining local fallback capability.

## Features

- **Overlay Mounting**: Mount NFS overlays on top of local flash filesystem
- **Centralized Config**: Manage camera configurations from a central server
- **Local Fallback**: Camera continues working if NFS server is unavailable
- **Web Interface**: Configure NFS settings through the yi-hack web UI
- **Flexible Targets**: Choose what to overlay (config, scripts, www, recordings)
- **NFS Recordings**: Optionally store recordings on NFS instead of SD card

## How It Works

1. Camera boots normally from internal flash
2. After network is established, NFS boot script runs
3. NFS share is mounted from configured server
4. OverlayFS mounts combine local flash (lower) with NFS (upper)
5. Changes made on the camera persist to NFS; local flash provides fallback

```
┌─────────────────────────────────────────────────────────┐
│                      Yi Camera                          │
├─────────────────────────────────────────────────────────┤
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐ │
│  │   /home     │    │   /etc      │    │   /www      │ │
│  │  (overlay)  │    │  (overlay)  │    │  (overlay)  │ │
│  └──────┬──────┘    └──────┬──────┘    └──────┬──────┘ │
│         │                  │                  │         │
│  ┌──────┴──────┐    ┌──────┴──────┐    ┌──────┴──────┐ │
│  │ NFS Upper   │    │ NFS Upper   │    │ NFS Upper   │ │
│  │ + Local     │    │ + Local     │    │ + Local     │ │
│  │   Lower     │    │   Lower     │    │   Lower     │ │
│  └─────────────┘    └─────────────┘    └─────────────┘ │
└──────────────────────────┬──────────────────────────────┘
                           │ NFS
                           ▼
              ┌─────────────────────────┐
              │      NFS Server         │
              │  /srv/nfs/yi-cameras/   │
              │      └── camera1/       │
              │          ├── etc/       │
              │          ├── script/    │
              │          └── www/       │
              └─────────────────────────┘
```

## Server Setup

### 1. Install NFS Server

```bash
# Debian/Ubuntu
sudo apt install nfs-kernel-server

# Create directories
sudo mkdir -p /srv/nfs/yi-cameras
```

### 2. Configure Exports

Edit `/etc/exports`:
```
/srv/nfs/yi-cameras  192.168.1.0/24(rw,sync,no_subtree_check,no_root_squash)
```

Apply:
```bash
sudo exportfs -ra
sudo systemctl restart nfs-kernel-server
```

### 3. Create Camera Directories

For each camera, create the overlay structure:
```bash
CAMERA="yi-camera-1"
mkdir -p /srv/nfs/yi-cameras/$CAMERA/{etc,script,www}/{upper,work}
```

## Camera Configuration

### Via Web Interface

1. Navigate to **NFS Boot** in the yi-hack menu
2. Enable NFS Boot
3. Enter NFS Server IP
4. Configure NFS Path (use `{HOSTNAME}` placeholder for camera hostname)
5. Select overlay targets
6. Click Apply and reboot

### Via Config File

Edit `/home/yi-hack/etc/nfs.conf`:

```ini
NFS_ENABLE=yes
NFS_SERVER=192.168.1.51
NFS_PATH=/srv/nfs/yi-cameras/{HOSTNAME}
NFS_OPTS=nolock,tcp,rsize=32768,wsize=32768
NFS_OVERLAY_TARGETS=config,scripts
NFS_FALLBACK=local
NFS_RETRY_COUNT=3
NFS_RETRY_DELAY=5
NFS_DEBUG=no
NFS_RECORDINGS=no
NFS_RECORDINGS_PATH=/srv/nfs/yi-recordings/{HOSTNAME}
```

## Configuration Options

| Option | Default | Description |
|--------|---------|-------------|
| `NFS_ENABLE` | `no` | Enable NFS hybrid boot |
| `NFS_SERVER` | - | NFS server IP address |
| `NFS_PATH` | - | NFS export path (`{HOSTNAME}` = camera hostname) |
| `NFS_OPTS` | `nolock,tcp` | NFS mount options |
| `NFS_OVERLAY_TARGETS` | `config,scripts` | Targets to overlay (comma-separated) |
| `NFS_FALLBACK` | `local` | Behavior on NFS failure: `local`, `retry`, `halt` |
| `NFS_RETRY_COUNT` | `3` | Retry attempts before fallback |
| `NFS_RETRY_DELAY` | `5` | Seconds between retries |
| `NFS_DEBUG` | `no` | Enable verbose logging |
| `NFS_RECORDINGS` | `no` | Store recordings on NFS |
| `NFS_RECORDINGS_PATH` | - | NFS path for recordings |

## Overlay Targets

| Target | Path | Description |
|--------|------|-------------|
| `config` | `/home/yi-hack/etc` | Configuration files |
| `scripts` | `/home/yi-hack/script` | Yi-hack scripts |
| `www` | `/home/yi-hack/www` | Web interface files |
| `home` | `/home` | Entire home directory |
| `recordings` | `/tmp/sd/record` | Video recordings (bind mount) |

## Troubleshooting

### View NFS Boot Log
```bash
cat /tmp/nfs_boot.log
```

### Check Mount Status
```bash
mount | grep -E "nfs|overlay"
```

### Test NFS Connectivity
Via web interface: NFS Boot → Test Connection

Via SSH:
```bash
ping $NFS_SERVER
showmount -e $NFS_SERVER
```

### Common Issues

**Network not ready**: Camera may need longer to connect to WiFi. Increase `NFS_RETRY_COUNT` and `NFS_RETRY_DELAY`.

**Mount fails**: Ensure NFS server exports are correct and allow `no_root_squash`.

**Overlay fails**: Check that the NFS share has `upper` and `work` directories with proper permissions.

## Credits

- Original yi-hack-MStar by [roleoroleo](https://github.com/roleoroleo/yi-hack-MStar)
- NFS Hybrid Boot implementation by [mbellew937](https://github.com/mbellew937)

## License

GPLv3 - See original yi-hack-MStar license
