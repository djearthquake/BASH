#!/bin/bash
# Stop cs2 from overheating and causing lock-up.
# Set your temperature threshold

#killall steam
#sleep 6
#nohup steam &
#sleep 3

THRESHOLD1=178
THRESHOLD2=179
THRESHOLD3=176

PROCESS_NAME1="cs2"
PROCESS_NAME2="steam"

while true; do
   TEMP=$(nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits | awk '{printf "%.0f\n", ($1 * 1.8) + 32}')
#   now=$(date)
#   echo $TEMP°F..$now
  echo $TEMP°F.

  if [ -n "$TEMP" ] && [ "$TEMP" -gt "$THRESHOLD1" ]; then
    echo "Temperature ($TEMP°F) exceeded threshold ($THRESHOLD1°F). Killing process: $PROCESS_NAME1"
    pkill "$PROCESS_NAME1"
    spd-say -t female1 -w "I'm overheating Steve"
  fi

  if [ -n "$TEMP" ] && [ "$TEMP" -gt "$THRESHOLD2" ]; then
    echo "Temperature ($TEMP°F) exceeded threshold ($THRESHOLD2°F). Killing process: $PROCESS_NAME2"
    killall "$PROCESS_NAME2"
  fi

  if [ -n "$TEMP" ] && [ "$TEMP" -gt "$THRESHOLD3" ]; then
  sleep 0.1;
  else
  sleep 5
  fi
done
