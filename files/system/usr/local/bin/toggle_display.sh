#!/usr/bin/bash

if gdctl show | grep -q 'Logical monitor #2'; then
  gdctl set -LpM DP-1 --mode 2560x1440@119.998+vrr
else
  gdctl set -LpM DP-1 --mode 2560x1440@119.998+vrr -y 560 -LM HDMI-1 --mode 2560x1440@59.951 -t 270 -x 2560
fi
