#!/usr/bin/env bash

set -u

CONFIG_FILE="$HOME/.config/ubuntu-rescuekit/alerts.env"

source "$CONFIG_FILE"

send_slack_alert() {
    local message="$1"

    local payload
    payload=$(jq -n --arg text "$message" '{text: $text}')

    curl -fsS --max-time 10 \
        -X POST \
        -H "Content-Type: application/json" \
        --data "$payload" \
        "$SLACK_WEBHOOK_URL" >/dev/null
}

HOST=$(hostname)

# CPU monitoring: 85% threshold
CPU_IDLE=$(top -bn2 -d 1 | awk '/Cpu\(s\)/ {idle=$8} END {print idle}')
CPU_USAGE=$(awk -v idle="${CPU_IDLE:-100}" \
    'BEGIN {printf "%.0f", 100-idle}')

if (( CPU_USAGE >= 85 )); then
    send_slack_alert "WARNING: $HOST CPU usage is ${CPU_USAGE}%"
fi

# Memory monitoring: 85% threshold
MEMORY_USAGE=$(free | awk '/Mem:/ {
    printf "%.0f", (($2-$7)/$2)*100
}')

if (( MEMORY_USAGE >= 85 )); then
    send_slack_alert "WARNING: $HOST memory usage is ${MEMORY_USAGE}%"
fi

# Disk monitoring: 85% threshold
df -P -x tmpfs -x devtmpfs | awk 'NR>1 {
    usage=$5
    gsub(/%/, "", usage)

    if (usage >= 85)
        print $6, usage
}' | while read -r mount usage; do
    send_slack_alert "WARNING: $HOST disk usage on $mount is ${usage}%"
done

# Failed systemd services
FAILED_SERVICES=$(systemctl --failed --type=service --no-legend --plain)

if [[ -n "$FAILED_SERVICES" ]]; then
    send_slack_alert "WARNING: $HOST has failed services: $FAILED_SERVICES"
fi






echo "$(date '+%Y-%m-%d %H:%M:%S') INFO: Monitoring check completed."
