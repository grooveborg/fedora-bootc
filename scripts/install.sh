#!/usr/bin/env bash

set -euo pipefail

# Create temporary wgetrc file
tmprc=$(mktemp -t wget2rc.XXXXXX)
cat <<EOF > "$tmprc"
local_db = off
verbose = off
EOF
export WGET2RC=$tmprc

# Install 7-Zip
printf "Installing 7-Zip\n"
api_url=https://api.github.com/repos/ip7z/7zip/releases/latest
download_url=$(curl -fsSL $api_url | grep -o "https.*x64.*xz")
curl -fsSL "$download_url" | tar -xJf - -C /usr/bin 7zz

# Install chezmoi
printf "Installing chezmoi\n"
wget https://github.com/twpayne/chezmoi/releases/latest/download/chezmoi-linux-amd64 -O /usr/bin/chezmoi
chmod 755 /usr/bin/chezmoi
chezmoi completion fish --output=/usr/share/fish/vendor_completions.d/chezmoi.fish

# Install dive
printf "Installing dive\n"
api_url=https://api.github.com/repos/joschi/dive/releases/latest
download_url=$(curl -fsSL $api_url | grep -o "https.*linux_amd64.tar.gz")
curl -fsSL "$download_url" | tar -xzf - -C /usr/bin dive

# Install fish completions
printf "Installing fish completions\n"
wget -P /usr/share/fish/vendor_completions.d https://github.com/eza-community/eza/raw/refs/heads/main/completions/fish/eza.fish

# Install The Logfile Navigator
printf "Installing lnav\n"
api_url=https://api.github.com/repos/tstack/lnav/releases/latest
download_url=$(curl -fsSL $api_url | grep -o "https.*x86_64.zip")
tmpdir=$(mktemp -d)
wget -P "$tmpdir" "$download_url"
unzip -jqd /usr/bin "$tmpdir"/\* \*/lnav

# Install micro
printf "Installing micro\n"
api_url=https://api.github.com/repos/zyedidia/micro/releases/latest
download_url=$(curl -fsSL $api_url | grep -oP 'https.*linux64.tar.gz(?!.sha)')
curl -fsSL "$download_url" | tar -xzf - -C /usr/bin --strip=1 \*/micro

# Install xh
printf "Installing xh\n"
api_url=https://api.github.com/repos/ducaale/xh/releases/latest
download_url=$(curl -fsSL $api_url | grep -o "https.*x86_64.*musl.tar.gz")
curl -fsSL "$download_url" | tar -xzf - -C /usr/bin --strip=1 \*/xh
wget -P /usr/share/fish/vendor_completions.d https://github.com/ducaale/xh/raw/refs/heads/master/completions/xh.fish
cd /usr/bin && ln -s ./xh ./xhs

# Install yq
printf "Installing yq\n"
api_url=https://api.github.com/repos/mikefarah/yq/releases/latest
download_url=$(curl -fsSL $api_url | grep -o "https.*linux_amd64.tar.gz")
curl -fsSL "$download_url" | tar --transform='s/yq_linux_amd64/yq/' -xzf - -C /usr/bin \*/yq_linux_amd64
yq shell-completion fish > /usr/share/fish/vendor_completions.d/yq.fish

# Cleanup
rm -rf "$tmpdir" "$tmprc"
