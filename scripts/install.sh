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

# Install broot
printf "Installing broot\n"
wget -P /usr/bin/ https://dystroy.org/broot/download/x86_64-linux/broot
wget -P /usr/share/fish/vendor_completions.d/ https://dystroy.org/broot/download/completion/broot.fish
chmod 755 /usr/bin/broot
broot --print-shell-function fish > /usr/share/fish/vendor_functions.d/br.fish
broot --set-install-state installed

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

# Install eza
printf "Installing eza\n"
api_url=https://api.github.com/repos/eza-community/eza/releases/latest
readarray -t download_urls < <(curl -fsSL $api_url | jq -r '.assets[] | select(.name | match("(completions|eza_x.+gnu|man).+gz$")) | .browser_download_url')
for url in "${download_urls[@]}"; do
  if [[ $url =~ completions ]]; then
    curl -fsSL "$url" | tar -xzf - -C /usr/share/fish/vendor_completions.d --strip=3 '*/eza.fish'
  elif [[ $url =~ x86 ]]; then
    curl -fsSL "$url" | tar -xzf - -C /usr/bin '*/eza'
  elif [[ $url =~ man ]]; then
    tmpdir=$(mktemp -d)
    curl -fsSL "$url" | tar -xzf - -C "$tmpdir" --strip=3
    gzip "$tmpdir"/*
    mv "$tmpdir"/eza.1.gz /usr/share/man/man1/
    mv "$tmpdir"/eza_colors* /usr/share/man/man5/
    rm -rf "$tmpdir"
  fi
done

# Install The Logfile Navigator
printf "Installing lnav\n"
api_url=https://api.github.com/repos/tstack/lnav/releases/latest
download_url=$(curl -fsSL $api_url | grep -o "https.*x86_64.zip")
tmpdir=$(mktemp -d)
wget -P "$tmpdir" "$download_url"
unzip -jqd "$tmpdir" "$tmpdir/*" '*/lnav*'
mv "$tmpdir"/lnav /usr/bin/
gzip "$tmpdir"/lnav.1
mv "$tmpdir"/lnav.1.gz /usr/share/man/man1/
rm -rf "$tmpdir"

# Install micro
printf "Installing micro\n"
api_url=https://api.github.com/repos/zyedidia/micro/releases/latest
download_url=$(curl -fsSL $api_url | grep -oP 'https.*linux64.tar.gz(?!.sha)')
tmpdir=$(mktemp -d)
curl -fsSL "$download_url" | tar -xzf - -C "$tmpdir" --strip=1
mv "$tmpdir"/micro /usr/bin/
gzip "$tmpdir"/micro.1
mv "$tmpdir"/micro.1.gz /usr/share/man/man1/
rm -rf "$tmpdir"

# Install xh
printf "Installing xh\n"
api_url=https://api.github.com/repos/ducaale/xh/releases/latest
download_url=$(curl -fsSL $api_url | grep -o "https.*x86_64.*musl.tar.gz")
tmpdir=$(mktemp -d)
curl -fsSL "$download_url" | tar -xzf - -C "$tmpdir" --strip=1
mv "$tmpdir"/xh /usr/bin/
cd /usr/bin && ln -s xh xhs
mv "$tmpdir"/completions/xh.fish /usr/share/fish/vendor_completions.d/
gzip "$tmpdir"/doc/xh.1
mv "$tmpdir"/doc/xh.1.gz /usr/share/man/man1/
cd /usr/share/man/man1 && ln -s xh.1.gz xhs.1.gz
rm -rf "$tmpdir"

# Install yq
printf "Installing yq\n"
api_url=https://api.github.com/repos/mikefarah/yq/releases/latest
download_url=$(curl -fsSL $api_url | grep -o "https.*linux_amd64.tar.gz")
tmpdir=$(mktemp -d)
curl -fsSL "$download_url" | tar -xzf - -C "$tmpdir"
mv "$tmpdir"/yq_linux_amd64 /usr/bin/yq
gzip "$tmpdir"/yq.1
mv "$tmpdir"/yq.1.gz /usr/share/man/man1/
yq shell-completion fish > /usr/share/fish/vendor_completions.d/yq.fish
rm -rf "$tmpdir"

# Cleanup temporary wgetrc file
rm -rf "$tmprc"
