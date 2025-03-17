#!/usr/bin/env bash
# shellcheck disable=SC2162

set -euo pipefail

# Copy included systemd unit files to system
config_directory=/tmp/files/etc
system_unit_include=$config_directory/systemd/system
user_unit_include=$config_directory/systemd/user
system_unit_dir=/usr/lib/systemd/system
user_unit_dir=/usr/lib/systemd/user

if [[ -d $system_unit_include ]]; then
  if [[ -n $(find $system_unit_include -type f) ]]; then
    printf "Copying 'system' systemd units to system directory\n"
    cp -r "$system_unit_include"/* "$system_unit_dir"
  fi
fi
if [[ -d $user_unit_include ]]; then
  if [[ -n $(find $user_unit_include -type f) ]]; then
    printf "Copying 'user' systemd units to system directory\n"
    cp -r "$user_unit_include"/* "$user_unit_dir"
  fi
fi

IFS=',' read -a system_enabled <<< "$ENABLED_SYSTEM_UNITS"
IFS=',' read -a user_enabled <<< "$ENABLED_USER_UNITS"

for unit in "${system_enabled[@]}"; do
  systemctl -f enable "$unit"
done
for unit in "${user_enabled[@]}"; do
  systemctl --global -f enable "$unit"
done
