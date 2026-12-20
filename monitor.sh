
#!/usr/bin/env bash

set -uo pipefail
export LC_ALL=C

CONFIG_FILE="$HOME/.config/ubuntu-rescuekit/alerts.env"
STATE_DIR="$HOME/.local/state/ubuntu-rescuekit"
HOST=$(hostname)

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $1"
}

# Validate configuration before sourcing it.
if [[ ! -r "$CONFIG_FILE" ]]; then
    log "ERROR: Slack configuration is missing or unreadable."
    exit 1
fi

source "$CONFIG_FILE"

if [[ -z "${SLACK_WEBHOOK_URL:-}" ]]; then
    log "ERROR: SLACK_WEBHOOK_URL is not configured."
    exit 1
fi

# Check required commands.
for cmd in curl jq top free df systemctl awk tr; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        log "ERROR: Required command missing: $cmd"
        exit 1
    fi
done

mkdir -p "$STATE_DIR" || {
    log "ERROR: Cannot create monitoring state directory."
    exit 1
}
chmod 700 "$STATE_DIR"

send_slack_alert() {
    local message="$1"
    local payload

    payload=$(jq -n --arg text "$message" '{text: $text}') || {
        log "ERROR: Could not create Slack message payload."
        return 1
    }

    if ! curl -fsS --max-time 10 \
        -X POST \
        -H "Content-Type: application/json" \
        --data "$payload" \
        "$SLACK_WEBHOOK_URL" >/dev/null; then
        log "ERROR: Slack notification delivery failed."
        return 1
    fi

    return 0
}

# Send notifications only when a condition changes.
check_alert() {
    local key="$1"
    local active="$2"
    local warning="$3"
    local recovery="$4"
    local state_file="$STATE_DIR/${key}.active"

    if [[ "$active" == "true" ]]; then
        if [[ ! -f "$state_file" ]]; then
            if send_slack_alert "$warning"; then
                touch "$state_file"
                log "WARNING: $warning"
            fi
        fi
    else
        if [[ -f "$state_file" ]]; then
            if send_slack_alert "$recovery"; then
                rm -f "$state_file"
                log "INFO: $recovery"
            fi
        fi
    fi
}

# CPU monitoring: 85% threshold.
CPU_IDLE=$(top -bn2 -d 1 | awk '/Cpu\(s\)/ {
    idle=$8
} END {
    if (idle == "") exit 1
    gsub(/,/, ".", idle)
    printf "%.0f", idle
}') || {
    log "ERROR: Unable to read CPU usage."
    exit 1
}

CPU_USAGE=$(awk -v idle="$CPU_IDLE" \
    'BEGIN {printf "%.0f", 100-idle}')

if (( CPU_USAGE >= 85 )); then
    CPU_ACTIVE=true
else
    CPU_ACTIVE=false
fi

check_alert "cpu" "$CPU_ACTIVE" \
    "WARNING: $HOST CPU usage is ${CPU_USAGE}%" \
    "RECOVERY: $HOST CPU usage is back below 85% (${CPU_USAGE}%)."

# Memory monitoring: 85% threshold.
MEMORY_USAGE=$(free -b | awk '/Mem:/ {
    if ($2 > 0)
        printf "%.0f", (($2-$7)/$2)*100
}') || {
    log "ERROR: Unable to read memory usage."
    exit 1
}

if [[ -z "$MEMORY_USAGE" ]]; then
    log "ERROR: Memory usage calculation failed."
    exit 1
fi

if (( MEMORY_USAGE >= 85 )); then
    MEMORY_ACTIVE=true
else
    MEMORY_ACTIVE=false
fi

check_alert "memory" "$MEMORY_ACTIVE" \
    "WARNING: $HOST memory usage is ${MEMORY_USAGE}%" \
    "RECOVERY: $HOST memory usage is back below 85% (${MEMORY_USAGE}%)."

# Disk monitoring: 85% threshold.
while read -r mount usage; do
    [[ -z "$mount" ]] && continue

    safe_mount=$(printf '%s' "$mount" |
        tr -cs 'A-Za-z0-9_.-' '_')

    if (( usage >= 85 )); then
        DISK_ACTIVE=true
    else
        DISK_ACTIVE=false
    fi

    check_alert "disk_${safe_mount}" "$DISK_ACTIVE" \
        "WARNING: $HOST disk usage on $mount is ${usage}%" \
        "RECOVERY: $HOST disk usage on $mount is back below 85% (${usage}%)."

done < <(df -P -l -x tmpfs -x devtmpfs | awk 'NR>1 {
    usage=$5
    gsub(/%/, "", usage)
    print $6, usage
}')


# Failed systemd services.
FAILED_SERVICES=$(systemctl --failed --type=service --no-legend --plain)

if [[ -n "$FAILED_SERVICES" ]]; then
    SERVICE_ACTIVE=true
    SERVICE_WARNING="WARNING: $HOST has failed services: $FAILED_SERVICES"
else
    SERVICE_ACTIVE=false
    SERVICE_WARNING=""
fi

check_alert "services" "$SERVICE_ACTIVE" \
    "$SERVICE_WARNING" \
    "RECOVERY: $HOST has no failed systemd services."
