#!/usr/bin/env bash

set -euo pipefail

# Hide desktop entries
apps=(
  /usr/share/applications/fish.desktop
  /usr/share/applications/org.freedesktop.MalcontentControl.desktop
  /usr/share/applications/shredder.desktop
  /usr/share/applications/yelp.desktop
)
printf "Hiding desktop entries\n"
for desktop_entry in "${apps[@]}"; do
  printf "NoDisplay=true\n" >> "$desktop_entry"
done

# Remove GNOME Software from startup applications
printf "Removing GNOME Software from startup applications\n"
rm /etc/xdg/autostart/org.gnome.Software.desktop
