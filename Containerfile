ARG FEDORA_VERSION=42

FROM scratch AS stage-files
COPY ./files /files

FROM scratch AS stage-keys
COPY cosign.pub /keys/ghcr.io-grooveborg-fedora-bootc.pub

FROM scratch AS stage-scripts
COPY ./scripts /scripts

FROM scratch AS stage-tmpfiles
COPY tmpfiles.conf .

# Build bootc image
FROM quay.io/fedora-ostree-desktops/silverblue:${FEDORA_VERSION}-x86_64
# Copy public key into image
RUN --mount=type=bind,from=stage-keys,src=/keys,dst=/tmp/keys \
    mkdir -p /etc/pki/containers && \
    cp /tmp/keys/* /etc/pki/containers/
# Copy build artifacts into image
COPY --from=ghcr.io/grooveborg/caps2esc . /usr/bin/
# Add kernel arguments here
COPY <<EOCOPY /usr/lib/bootc/kargs.d/00-custom.toml
kargs = ["amdgpu.ppfeaturemask=0xfff7ffff", "gpu_sched.sched_policy=0", "intel_iommu=on", "modprobe.blacklist=iTCO_wdt", "nowatchdog"]
EOCOPY
# Add repos here
ARG COPR_REPOS=atim/starship,faugus/faugus-launcher,ilyaz/LACT,varlad/zellij,xxmitsu/mesa-git
ARG OTHER_REPOS=https://negativo17.org/repos/fedora-multimedia.repo
RUN --mount=type=bind,from=stage-tmpfiles,src=tmpfiles.conf,dst=/tmp/tmpfiles.conf <<EORUN
    set -e
    # Add Copr repos
    if [[ -n $COPR_REPOS ]]; then
      IFS=',' read -a copr <<< "$COPR_REPOS"
      for repo in "${copr[@]}"; do
        dnf -y copr enable "$repo" 2> >(grep api);
        repo=${repo/@/group_}
        dnf config-manager setopt copr:copr.fedorainfracloud.org:"${repo////:}".priority=98
      done
    fi
    # Add non-Copr repos
    if [[ -n $OTHER_REPOS ]]; then
      IFS=',' read -a other <<< "$OTHER_REPOS"
      for repo in "${other[@]}"; do
        dnf config-manager addrepo --from-repofile="$repo"
        if [[ $repo == https://negativo17.org/repos/fedora-multimedia.repo ]]; then
          dnf config-manager setopt fedora-multimedia.priority=99 fedora-multimedia.exclude=steam-devices
        fi
      done
    fi
    if [[ -n $COPR_REPOS ]] || [[ -n $OTHER_REPOS ]]; then
      systemd-tmpfiles --remove --dry-run /tmp/tmpfiles.conf
      systemd-tmpfiles --remove /tmp/tmpfiles.conf
    fi
EORUN
# Replace default kernel with kernel from Copr
RUN --mount=type=cache,dst=/var/cache/libdnf5,id=dnf-cache,sharing=locked \
    --mount=type=bind,from=stage-tmpfiles,src=tmpfiles.conf,dst=/tmp/tmpfiles.conf <<EORUN
    set -eo pipefail
    if [[ -n $COPR_REPOS ]] && [[ $COPR_REPOS =~ kernel ]]; then
      if ! grep -q layout=ostree /usr/lib/kernel/install.conf; then
        printf "layout=ostree\n" >> /usr/lib/kernel/install.conf
      fi
      copr_repo=$(tr ',' '\n' <<< "$COPR_REPOS" | grep -o '.*kernel.*')
      copr_repo=${copr_repo/@/group_}
      dnf -y upgrade kernel kernel-core kernel-modules kernel-modules-core kernel-modules-extra --repo=copr:copr.fedorainfracloud.org:"${copr_repo////:}"
      ls -ald /usr/lib/modules/*
      dnf clean all
      systemd-tmpfiles --remove --dry-run /tmp/tmpfiles.conf
      systemd-tmpfiles --remove /tmp/tmpfiles.conf
    fi
EORUN
# Customize packages here
RUN --mount=type=cache,dst=/var/cache/libdnf5,id=dnf-cache,sharing=locked \
    --mount=type=bind,from=stage-tmpfiles,src=tmpfiles.conf,dst=/tmp/tmpfiles.conf \
    export GNUPGHOME=/tmp/.gnupg && \
    # Get latest AMDVLK package URL from GitHub
    api_url=https://api.github.com/repos/GPUOpen-Drivers/AMDVLK/releases/latest && \
    amdvlk_url=$(curl -fsSL $api_url | grep -o "https.*x86_64.rpm") && \
    # Upgrade packages
    dnf -y upgrade \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      'libva*' \
      # xxmitsu/mesa-git: For RX 9070 support
      'mesa*' && \
    # Swap packages
    dnf -y swap nano-default-editor vim-default-editor && \
    # Install packages
    dnf -y install \
      adw-gtk3-theme \
      age \
      "$amdvlk_url" \
      bat \
      btop \
      duperemove \
      faugus-launcher \
      fd-find \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      ffmpeg \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      ffmpeg-libs \
      ffmpegthumbnailer \
      fish \
      fzf \
      # gnome-extensions script cannot be used due to hard-coded user locations
      gnome-shell-extension-gsconnect \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      heif-pixbuf-loader \
      lact-libadwaita \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      libfdk-aac \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      libheif \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      libva-utils \
      lm_sensors \
      lshw \
      mangohud \
      nautilus-python \
      openrgb \
      openrgb-udev-rules \
      openssl \
      pam-u2f \
      pamu2fcfg \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      pipewire-libs-extra \
      # negativo17
      rar \
      ripgrep \
      rmlint \
      rocm-smi \
      smartmontools \
      starship \
      steam-devices \
      tcpdump \
      tldr \
      traceroute \
      wl-clipboard \
      # interception-tools dependency
      yaml-cpp \
      yubikey-manager \
      zellij \
      zstd && \
    # Remove packages
    dnf -y remove \
      gnome-classic-session \
      gnome-shell-extension-apps-menu \
      gnome-shell-extension-background-logo \
      gnome-shell-extension-launch-new-instance \
      gnome-shell-extension-places-menu \
      gnome-shell-extension-window-list \
      gnome-software-rpm-ostree \
      totem-video-thumbnailer && \
    dnf clean all && \
    systemd-tmpfiles --remove --dry-run /tmp/tmpfiles.conf && \
    systemd-tmpfiles --remove /tmp/tmpfiles.conf
# Add GNOME extensions here
# Media Label and Controls (Mpris Label) not yet compatible with GNOME 48
ARG GNOME_EXT="Bottom Overview,Caffeine,Clipboard History,Dash to Dock,Just Perfection,PaperWM,5470"
# Install extensions
RUN --mount=type=bind,from=stage-scripts,src=/scripts,dst=/tmp/scripts \
    /tmp/scripts/gnome-extensions.sh && \
    /tmp/scripts/extensions.sh
# Install binaries from other sources, e.g. GitHub
RUN --mount=type=bind,from=stage-scripts,src=/scripts,dst=/tmp/scripts \
    /tmp/scripts/install.sh
# Add Nerd Fonts here
ARG NERD_FONTS=CommitMono
# Install fonts and enable tweaks
RUN --mount=type=bind,from=stage-scripts,src=/scripts,dst=/tmp/scripts <<EORUN
    set -euo pipefail
    /tmp/scripts/nerd-fonts.sh
    /tmp/scripts/tweaks.sh
EORUN
# Enable systemd units here
ARG ENABLED_SYSTEM_UNITS=bootc-fetch-apply-updates.timer,bootc-switch.service,caps2esc.service,dconf-update.service,flatpak-update.timer,I225-rescan.service,lactd.service,run-media-david-home.automount,suspend@david.service
ARG ENABLED_USER_UNITS=gdctl.service
RUN --mount=type=bind,from=stage-scripts,src=/scripts,dst=/tmp/scripts \
    --mount=type=bind,from=stage-files,src=/files/system,dst=/tmp/files \
    /tmp/scripts/systemd.sh
# Compile gschema overrides and copy dconf keyfiles
RUN --mount=type=bind,from=stage-files,src=/files,dst=/tmp/files <<EORUN
    set -e
    printf "Applying GNOME settings\n"
    cp /tmp/files/gschema-overrides/zz1-my-defaults.gschema.override /usr/share/glib-2.0/schemas/
    glib-compile-schemas /usr/share/glib-2.0/schemas &>/dev/null
    # dconf update via dconf-update.service
    cp /tmp/files/system/etc/dconf/db/distro.d/* /etc/dconf/db/distro.d/
EORUN
# Copy miscellaneous files into image
RUN --mount=type=bind,from=stage-files,src=/files,dst=/tmp/files <<EORUN
    set -eo pipefail
    printf "Copying miscellaneous files\n"
    # udev rules
    cp /tmp/files/system/etc/udev/rules.d/* /etc/udev/rules.d/
    # udevmon configuration, required by caps2esc.service
    cp /tmp/files/system/etc/caps2esc.yaml /etc/
    # Container registry/policy configuration to verify updated bootc images are signed
    cp -r /tmp/files/system/etc/containers/* /etc/containers/
    # Custom GNOME backgrounds
    cp -r /tmp/files/system/usr/share/* /usr/share/
    # Scripts
    cp /tmp/files/system/usr/bin/* /usr/bin/
    # libsensors configuration, used by lm_sensors
    cp /tmp/files/system/etc/sensors.d/* /etc/sensors.d/
    # sudoers drop-in file
    mkdir -p /etc/sudoers.d
    printf "Defaults timestamp_timeout=60\n" | tee /etc/sudoers.d/timestamp_timeout >/dev/null
    # Load module for OpenRGB and motherboard sensors
    printf "%s\n" \
    "# Allow control of RGB RAM via OpenRGB" \
    "i2c_dev" \
    "# Allow monitoring of Nuvoton motherboard sensors" \
    "nct6775" | \
    tee /etc/modules-load.d/60-z690.conf >/dev/null
    # If the AMDVLK driver is installed, prioritize RADV instead
    if [[ -f /etc/vulkan/icd.d/amd_icd64.json ]]; then
      printf "AMD_VULKAN_ICD=RADV\n" | tee -a /etc/environment >/dev/null
    fi
    # Modify sysfs to enable MangoHud to monitor Intel CPU power usage
    if [[ -f /usr/bin/mangohud ]]; then
      printf "%s\n" \
      "# MangoHud needs read permission to monitor Intel CPU power usage" \
      "z /sys/class/powercap/intel-rapl/intel-rapl:0/energy_uj 0404 - - - -" | \
      tee /etc/tmpfiles.d/cpu-power.conf >/dev/null
    fi
EORUN
RUN --mount=type=bind,from=stage-tmpfiles,src=tmpfiles.conf,dst=/tmp/tmpfiles.conf <<EORUN
    set -eu
    # Remove empty /var/cache/libdnf5 now that the cache mount is unneeded
    tmpconf=$(mktemp -t tmpfiles.conf.XXXXXX)
    cat /tmp/tmpfiles.conf > "$tmpconf"
    sed -i '/libdnf5/s/^x/R/' "$tmpconf"
    systemd-tmpfiles --remove --dry-run "$tmpconf"
    systemd-tmpfiles --remove "$tmpconf"
    rm "$tmpconf"
    # Lint, manually add directory/file warnings to tmpfiles.conf for deletion
    bootc container lint
EORUN
