#!/usr/bin/bash

current_config=$(gdctl show)

if ! grep -q 'bt2100.*current' <<< "$current_config"; then
  if grep -q 'Logical monitor #2' <<< "$current_config"; then
    gdctl set -LpM DP-1 --mode 2560x1440@119.998+vrr -y 560 -c bt2100 -LM HDMI-1 --mode 2560x1440@59.951 -t 270 -x 2560
  else
    gdctl set -LpM DP-1 --mode 2560x1440@119.998+vrr -c bt2100
  fi
else
  if grep -q 'Logical monitor #2' <<< "$current_config"; then
    gdctl set -LpM DP-1 --mode 2560x1440@119.998+vrr -y 560 -c default -LM HDMI-1 --mode 2560x1440@59.951 -t 270 -x 2560
  else
    gdctl set -LpM DP-1 --mode 2560x1440@119.998+vrr -c default
  fi
fi
