ARG FEDORA_VERSION=42

FROM scratch AS stage-files
COPY ./files /files

FROM scratch AS stage-keys
COPY cosign.pub /keys/fedora.pub

FROM scratch AS stage-scripts
COPY ./scripts /scripts

FROM scratch AS stage-tmpfiles
COPY tmpfiles.conf .

# Build caps2esc
FROM docker.io/library/fedora:${FEDORA_VERSION} AS caps2esc
RUN --mount=type=cache,dst=/var/cache/libdnf5,id=dnf-cache,sharing=locked \
    dnf -y install boost-devel cmake gcc-c++ git libevdev-devel systemd-devel yaml-cpp-devel
ENV CMAKE_FLAGS="-DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5"
RUN <<EORUN
    set -eu
    # Build interception-tools
    git clone --depth 1 https://gitlab.com/interception/linux/tools.git interception-tools
    cd interception-tools
    cmake -B build $CMAKE_FLAGS
    cmake --build build
    mkdir /out
    mv build/{intercept,mux,udevmon,uinput} /out
    # Build caps2esc plugin
    git clone --depth 1 https://gitlab.com/interception/linux/plugins/caps2esc.git
    cd caps2esc
    cmake -B build $CMAKE_FLAGS
    cmake --build build
    mv build/caps2esc /out
EORUN

# Build eza, the Fedora package is currently orphaned
FROM docker.io/library/fedora:${FEDORA_VERSION} AS eza
WORKDIR /out
RUN --mount=type=cache,dst=/var/cache/libdnf5,id=dnf-cache,sharing=locked \
    dnf -y install cargo rust
RUN cargo install --root . eza

# Build bootc image
FROM quay.io/fedora-ostree-desktops/silverblue:${FEDORA_VERSION}-x86_64
# Copy public key into image
RUN --mount=type=bind,from=stage-keys,src=/keys,dst=/tmp/keys \
    mkdir -p /etc/pki/containers && \
    cp /tmp/keys/* /etc/pki/containers/
# Copy build artifacts into image
COPY --from=caps2esc /out /usr/bin/
COPY --from=eza /out/bin /usr/bin/
# Add kernel arguments here
COPY <<EOCOPY /usr/lib/bootc/kargs.d/00-custom.toml
kargs = ["amdgpu.ppfeaturemask=0xfff7ffff", "gpu_sched.sched_policy=0", "intel_iommu=on", "modprobe.blacklist=iTCO_wdt", "nowatchdog"]
EOCOPY
# Add repos here
ENV COPR_REPOS=@kernel-vanilla/next,atim/starship,danayer/libdrm-git,danayer/linux-firmware-git,ilyaz/LACT,sentry/kernel-blu,varlad/zellij,xxmitsu/mesa-git
ENV OTHER_REPOS=https://negativo17.org/repos/fedora-multimedia.repo
RUN --mount=type=bind,from=stage-tmpfiles,src=tmpfiles.conf,dst=/tmp/tmpfiles.conf <<EORUN
    set -e
    # Add Copr repos
    if [[ -n $COPR_REPOS ]]; then
      IFS=',' read -a copr <<< "$COPR_REPOS"
      for repo in "${copr[@]}"; do
        dnf -y copr enable "$repo" 2> >(grep api);
        if [[ $repo == xxmitsu/mesa-git ]]; then
          dnf config-manager setopt copr:copr.fedorainfracloud.org:xxmitsu:mesa-git.priority=80
        fi
      done
    fi
    # Add non-Copr repos
    if [[ -n $OTHER_REPOS ]]; then
      IFS=',' read -a other <<< "$OTHER_REPOS"
      for repo in "${other[@]}"; do
        dnf config-manager addrepo --from-repofile="$repo"
        if [[ $repo == https://negativo17.org/repos/fedora-multimedia.repo ]]; then
          dnf config-manager setopt fedora-multimedia.priority=90
        fi
      done
    fi
    if [[ -n $COPR_REPOS ]] || [[ -n $OTHER_REPOS ]]; then
      systemd-tmpfiles --remove /tmp/tmpfiles.conf
    fi
EORUN
# Replace default kernel with kernel from Copr
RUN --mount=type=cache,dst=/var/cache/libdnf5,id=dnf-cache,sharing=locked \
    --mount=type=bind,from=stage-tmpfiles,src=tmpfiles.conf,dst=/tmp/tmpfiles.conf <<EORUN
    set -e
    if [[ -n $COPR_REPOS ]] && [[ $COPR_REPOS =~ kernel ]]; then
      if ! grep -q layout=ostree /usr/lib/kernel/install.conf; then
        printf "layout=ostree\n" >> /usr/lib/kernel/install.conf
      fi
      # Exclude official Fedora kernels
      dnf config-manager setopt updates.exclude=kernel*
      dnf -y upgrade 'kernel*'
      ls -ald /usr/lib/modules/*
      dnf clean all
      systemd-tmpfiles --remove /tmp/tmpfiles.conf
    fi
EORUN
# Customize packages here
ENV GNUPGHOME=/tmp/.gnupg
RUN --mount=type=cache,dst=/var/cache/libdnf5,id=dnf-cache,sharing=locked \
    --mount=type=bind,from=stage-tmpfiles,src=tmpfiles.conf,dst=/tmp/tmpfiles.conf \
    # Upgrade packages
    dnf -y upgrade \
      # danayer/linux-firmware-git: For AMD RX 9070 support, remove once official repo is updated
      amd-gpu-firmware \
      # danayer/libdrm-git
      libdrm \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      'libva*' \
      # danayer/linux-firmware-git: for AMD RX 9070 support, remove once official repo is updated
      linux-firmware \
      # xxmitsu/mesa-git: For RX 9070 support
      'mesa*' && \
    # Swap packages
    dnf -y swap nano-default-editor vim-default-editor && \
    # Install packages
    dnf -y install \
      adw-gtk3-theme \
      age \
      bat \
      btop \
      duperemove \
      # faugus-launcher \
      fd-find \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      # ffmpeg \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      # ffmpeg-libs \
      ffmpegthumbnailer \
      fish \
      fzf \
      # gnome-extensions script cannot be used due to hard-coded user locations
      gnome-shell-extension-gsconnect \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      # heif-pixbuf-loader \
      inxi \
      lact \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      libfdk-aac \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      # libheif \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      libva-utils \
      mangohud \
      nautilus-python \
      openrgb-udev-rules \
      openssl \
      pam-u2f \
      pamu2fcfg \
      # negativo17: Replace multimedia packages to enable patent-encumbered codecs
      # pipewire-libs-extra \
      # negativo17
      rar \
      ripgrep \
      rmlint \
      rocm-smi \
      smartmontools \
      starship \
      # negativo17
      steam-devices \
      tcpdump \
      tmux \
      traceroute \
      wl-clipboard \
      # interception-tools dependency
      yaml-cpp \
      yubikey-manager \
      zellij \
      zstd && \
    # Remove packages
    dnf -y remove \
      firefox \
      firefox-langpacks \
      gnome-classic-session \
      gnome-shell-extension-apps-menu \
      gnome-shell-extension-background-logo \
      gnome-shell-extension-launch-new-instance \
      gnome-shell-extension-places-menu \
      gnome-shell-extension-window-list \
      gnome-software-rpm-ostree \
      gnome-system-monitor \
      gnome-tour \
      nano \
      totem-video-thumbnailer && \
    dnf clean all && \
    systemd-tmpfiles --remove /tmp/tmpfiles.conf
# Add GNOME extensions here
# Media Label and Controls (Mpris Label),PaperWM not yet compatible with GNOME 48
ENV GNOME_EXT="Bottom Overview,Caffeine,Clipboard History,Dash to Dock,Just Perfection,5470"
# Install extensions
RUN --mount=type=bind,from=stage-scripts,src=/scripts,dst=/tmp/scripts \
    /tmp/scripts/gnome-extensions.sh && \
    /tmp/scripts/extensions.sh
# Install binaries from other sources, e.g. GitHub
RUN --mount=type=bind,from=stage-scripts,src=/scripts,dst=/tmp/scripts \
    /tmp/scripts/install.sh
# Add Nerd Fonts here
ENV NERD_FONTS=CommitMono,Meslo
# Install fonts and enable tweaks
RUN --mount=type=bind,from=stage-scripts,src=/scripts,dst=/tmp/scripts <<EORUN
    set -euo pipefail
    /tmp/scripts/nerd-fonts.sh
    /tmp/scripts/tweaks.sh
    download_url=https://download.gnome.org/sources/adwaita-fonts/48/adwaita-fonts-48.0.tar.xz
    printf "Downloading Adwaita from %s\n" "$download_url"
    curl -fsSL "$download_url" | tar -xJf - -C /usr/share/fonts --one-top-level=adwaita-fonts
    printf "Downloaded Adwaita\n"
    fc-cache --system-only --really-force /usr/share/fonts/adwaita-fonts
EORUN
# Enable systemd units here
ENV ENABLED_SYSTEM_UNITS=bootc-fetch-apply-updates.timer,bootc-switch.service,caps2esc.service,dconf-update.service,flatpak-update.timer,I225-rescan.service,lactd.service,run-media-david-home.automount,suspend@david.service
ENV ENABLED_USER_UNITS=gdctl.service
RUN --mount=type=bind,from=stage-scripts,src=/scripts,dst=/tmp/scripts \
    --mount=type=bind,from=stage-files,src=/files/system,dst=/tmp/files \
    /tmp/scripts/systemd.sh && \
    # Set image tag for bootc-switch.service
    sed -i "11s,\"',\":$(rpm -E %fedora)'," /usr/lib/systemd/system/bootc-switch.service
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
    set -e
    printf "Copying miscellaneous files\n"
    # udev rules
    cp /tmp/files/system/etc/udev/rules.d/* /etc/udev/rules.d/
    # udevmon configuration, required by caps2esc.service
    cp /tmp/files/system/etc/caps2esc.yaml /etc/
    # Container registry/policy configuration to verify updated bootc images are signed
    cp -r /tmp/files/system/etc/containers/* /etc/containers/
    # Custom GNOME backgrounds
    cp -r /tmp/files/system/usr/share/* /usr/share/
EORUN
RUN --mount=type=bind,from=stage-tmpfiles,src=tmpfiles.conf,dst=/tmp/tmpfiles.conf <<EORUN
    set -e
    # Remove /var/cache/libdnf5 now that it is not in use
    cp /tmp/tmpfiles.conf /tmp/tmpfiles.conf.new
    sed -i '/libdnf5/s/^# //g' /tmp/tmpfiles.conf.new
    systemd-tmpfiles --remove /tmp/tmpfiles.conf.new
    rm -f /tmp/tmpfiles.conf.new
    # Lint, manually add directory/file warnings to tmpfiles.conf for deletion
    bootc container lint
EORUN
