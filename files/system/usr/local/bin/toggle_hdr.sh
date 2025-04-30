#!/usr/bin/bash

if ! gdctl show | grep -q 'bt2100.*current'; then
  gdctl set -LpM DP-1 --mode 2560x1440@119.998+vrr -c bt2100
else
  gdctl set -LpM DP-1 --mode 2560x1440@119.998+vrr -c default
fi
