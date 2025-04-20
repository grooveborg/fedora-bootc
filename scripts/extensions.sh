#!/usr/bin/env bash

set -euo pipefail

# Install Collision extension for Nautilus
echo "Installing Collision extension for Nautilus"
wget -nv --no-local-db -P /usr/share/nautilus-python/extensions https://github.com/GeopJr/Collision/raw/main/nautilus-extension/collision-extension.py

# Remove temperature units from Weather O'Clock shell extension
echo "Modifying Weather O'Clock shell extension"
sed -i 's|"")|"").replace(/.$/, "")|' /usr/share/gnome-shell/extensions/weatheroclock@CleoMenezesJr.github.io/extension.js

# Install Media Label and Controls (Mpris Label)
install_dir=/usr/share/gnome-shell/extensions/mprisLabel@moon-0xff.github.com/
trap 'rm -rf $tmpdir' EXIT
tmpdir=$(mktemp -d)
git clone -q https://github.com/grooveborg/gnome-mpris-label.git "$tmpdir"
cd "$tmpdir"
printf "Installing Media Label and Controls (Mpris Label) shell extension\n"
mkdir -p "$install_dir"
cp -R ./* "$install_dir"
