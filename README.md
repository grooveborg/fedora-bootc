# fedora-bootc

## Build ISO
```bash
# bootc-image-builder no longer pulls images
sudo podman pull ghcr.io/grooveborg/fedora-bootc:latest
sudo podman run \
  --rm \
  -it \
  --privileged \
  --pull=newer \
  --security-opt label=type:unconfined_t \
  -v ./config.toml:/config.toml:ro \
  -v ./output:/output \
  -v /var/lib/containers/storage:/var/lib/containers/storage \
  quay.io/centos-bootc/bootc-image-builder:latest \
  --type anaconda-iso \
  --chown 1000:1000 \
  --use-librepo \
  ghcr.io/grooveborg/fedora-bootc:latest
```

## Local Development

### Build Image
```bash
git clone https://github.com/grooveborg/fedora-bootc.git
cd fedora-bootc
sudo buildah build --layers --pull=newer -t grooveborg/fedora-bootc:latest
```

### Test Image
```bash
sudo podman run --rm -it grooveborg/fedora-bootc:latest bash
```

### Build ISO
```bash
sudo podman run \
  --rm \
  -it \
  --privileged \
  --pull=newer \
  --security-opt label=type:unconfined_t \
  -v ./config.toml:/config.toml:ro \
  -v ./output:/output \
  -v /var/lib/containers/storage:/var/lib/containers/storage \
  quay.io/centos-bootc/bootc-image-builder:latest \
  --type anaconda-iso \
  --chown 1000:1000 \
  --use-librepo \
  localhost/grooveborg/fedora-bootc:latest
```
