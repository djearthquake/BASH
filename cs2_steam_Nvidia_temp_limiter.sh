#!/bin/bash
export LD_PRELOAD=""
export DISPLAY=:0
export XAUTHORITY="$HOME/.Xauthority"
# Magic GPU Cooling for Steve - CS2 Edition (The Final Version)

# Thresholds (Fahrenheit)
THRESHOLD_NOTIFY=170
THRESHOLD1=178
THRESHOLD2=179
THRESHOLD3=176

PROCESS_NAME1="cs2"
PROCESS_NAME2="steam"
LOG_FILE="$HOME/gpu_thermal_log.txt"
MAX_TEMP_FILE="/tmp/gpu_max_temp"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLINK_RED='\033[0;31;5m'
NC='\033[0m' # No Color

# Assets
GPU_ICON="nvidia"
ALERT_SOUND="/usr/share/sounds/freedesktop/stereo/dialog-warning.oga"

# State Tracking
echo 0 > "$MAX_TEMP_FILE"
NOTIFICATION_SENT=false

# Permission Setup
XAUTH_PATH="$HOME/.Xauthority"
xhost +si:localuser:root > /dev/null

cleanup() {
    MAX_SESSION_TEMP=$(cat "$MAX_TEMP_FILE")
    echo -e "\n${YELLOW}Session Finished.${NC}"
    echo "Max Temperature reached: ${MAX_SESSION_TEMP}°F"
    echo "$(date): Session ended. Max Temp: ${MAX_SESSION_TEMP}°F" >> "$LOG_FILE"
    echo "Resetting fans to Auto mode..."
    sudo DISPLAY=:0 XAUTHORITY="$XAUTH_PATH" nvidia-settings -c :0 -a "[gpu:0]/GPUFanControlState=0" > /dev/null
    rm -f "$MAX_TEMP_FILE"
    exit
}

trap cleanup SIGINT SIGTERM

# 1. Force Manual Fan Control State
sudo DISPLAY=:0 XAUTHORITY="$XAUTH_PATH" nvidia-settings -c :0 -a "[gpu:0]/GPUFanControlState=1" > /dev/null

echo -e "${GREEN}Monitoring started. Logging to $LOG_FILE${NC}"
echo "$(date): Session started." >> "$LOG_FILE"

while true; do
    # Get Temps & Time
    NOW=$(date +"%H:%M:%S")
    TEMP_C=$(nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits)
    TEMP_F=$(awk "BEGIN {print $TEMP_C * 1.8 + 32}")
    INT_TEMP=$(printf "%.0f" "$TEMP_F")

    # Update Peak Temperature tracking
    CURRENT_MAX=$(cat "$MAX_TEMP_FILE")
    if [ "$INT_TEMP" -gt "$CURRENT_MAX" ]; then
        echo "$INT_TEMP" > "$MAX_TEMP_FILE"
        CURRENT_MAX="$INT_TEMP"
    fi

    # --- Color Logic ---
    COLOR=$GREEN
    if [ "$INT_TEMP" -ge "$THRESHOLD1" ]; then
        COLOR=$BLINK_RED
    elif [ "$INT_TEMP" -ge "$THRESHOLD_NOTIFY" ]; then
        COLOR=$RED
    elif [ "$INT_TEMP" -ge 155 ]; then
        COLOR=$YELLOW
    fi

    # Display status with timestamp
    echo -ne "[${NOW}] Temp: ${COLOR}${INT_TEMP}°F${NC} | Peak: ${YELLOW}${CURRENT_MAX}°F${NC} | Monitoring...\r"

    # --- Desktop Notification & Sound Logic ---
    if [ "$INT_TEMP" -ge "$THRESHOLD_NOTIFY" ] && [ "$NOTIFICATION_SENT" = false ]; then
        paplay "$ALERT_SOUND" &
        notify-send -u critical -i "$GPU_ICON" "GPU WARNING" "Temperature hit ${INT_TEMP}°F! Fans at 100%."
        NOTIFICATION_SENT=true
    elif [ "$INT_TEMP" -lt "$THRESHOLD_NOTIFY" ]; then
        NOTIFICATION_SENT=false
    fi

    # --- Dynamic Fan Control (The Magic) ---
    if [ "$INT_TEMP" -ge 175 ]; then
        sudo DISPLAY=:0 XAUTHORITY="$XAUTH_PATH" nvidia-settings -c :0 -a "[fan:0]/GPUTargetFanSpeed=100" > /dev/null
    elif [ "$INT_TEMP" -ge 165 ]; then
        sudo DISPLAY=:0 XAUTHORITY="$XAUTH_PATH" nvidia-settings -c :0 -a "[fan:0]/GPUTargetFanSpeed=85" > /dev/null
    elif [ "$INT_TEMP" -ge 150 ]; then
        sudo DISPLAY=:0 XAUTHORITY="$XAUTH_PATH" nvidia-settings -c :0 -a "[fan:0]/GPUTargetFanSpeed=65" > /dev/null
    else
        sudo DISPLAY=:0 XAUTHORITY="$XAUTH_PATH" nvidia-settings -c :0 -a "[fan:0]/GPUTargetFanSpeed=40" > /dev/null
    fi

    # --- Safety Kill Logic ---
    if [ -n "$INT_TEMP" ] && [ "$INT_TEMP" -gt "$THRESHOLD1" ]; then
        echo -e "\n${BLINK_RED}CRITICAL ($INT_TEMP°F). Killing $PROCESS_NAME1${NC}"
        echo "$(date): CRITICAL! Killing $PROCESS_NAME1 at $INT_TEMP°F" >> "$LOG_FILE"
        paplay "$ALERT_SOUND" &
        notify-send -u critical -i "dialog-error" "EMERGENCY SHUTDOWN" "Killed $PROCESS_NAME1 at $INT_TEMP°F."
        pkill "$PROCESS_NAME1"
        spd-say -t female1 -w "I'm overheating from Steam"
    fi

    if [ -n "$INT_TEMP" ] && [ "$INT_TEMP" -gt "$THRESHOLD2" ]; then
        killall "$PROCESS_NAME2"
    fi

    # Adjust polling speed
    [ "$INT_TEMP" -gt "$THRESHOLD3" ] && sleep 0.2 || sleep 5
done
