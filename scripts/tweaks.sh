#!/usr/bin/env bash

set -euo pipefail

# Hide desktop entries
apps=(
  fish
  org.freedesktop.MalcontentControl
  org.gnome.Software
  org.gnome.SystemMonitor
  org.gnome.Tour
  shredder
  yelp
)
printf "Hiding desktop entries\n"
for desktop_entry in "${apps[@]}"; do
  printf "NoDisplay=true\n" >> /usr/share/applications/"$desktop_entry".desktop
done

# Remove GNOME Software from startup applications
printf "Removing GNOME Software from startup applications\n"
rm /etc/xdg/autostart/org.gnome.Software.desktop
