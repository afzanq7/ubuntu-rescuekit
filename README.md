# Ubuntu RescueKit

**A lightweight Bash-based Linux diagnostics and troubleshooting toolkit for Ubuntu Server.**

Ubuntu RescueKit collects essential system information, identifies common warning signs, investigates failed systemd services, performs basic network health checks, and generates a compressed diagnostic support bundle.

The goal is to make initial Linux server troubleshooting easier by collecting useful evidence in one place.

## Features

### 1. CPU and System Load
- Displays CPU core count.
- Displays system load averages.
- Shows system uptime information.

### 2. Memory Diagnostics
- Displays total, used, free and available memory.
- Estimates memory pressure using available memory.

### 3. Disk Usage
- Displays filesystem capacity and usage.
- Identifies filesystems exceeding configured warning and critical thresholds.

### 4. Inode Monitoring
- Checks inode utilization across mounted filesystems.
- Identifies potential inode exhaustion.

### 5. Uptime Information
- Displays system uptime.
- Shows the last system boot time.

### 6. systemd Service Investigation
- Identifies failed systemd services.
- Retrieves service state and exit-status information.
- Collects recent journal logs for failed services.

### 7. Network Diagnostics
- Displays network interfaces and IP addresses.
- Checks routing information and default routes.
- Checks DNS resolution.
- Lists listening TCP and UDP ports.
- Checks whether SSH is listening on TCP port 22.

### 8. Support Bundle Generation
- Collects kernel and host information.
- Collects recent system error logs.
- Collects failed systemd service information.
- Includes the generated diagnostic report.
- Packages the collected information into a compressed `.tar.gz` archive.

### 9. Automated System Monitoring
- Monitors CPU utilization.
- Monitors memory utilization.
- Monitors filesystem usage.
- Detects failed systemd services.
- Supports configurable Slack notifications.
- Can execute automatically through cron.

### 10. Slack Alert Integration
- Sends alerts when configured thresholds are exceeded.
- Uses a separate environment configuration file.
- Keeps webhook credentials outside the Git repository.
- Uses curl and jq for Slack webhook communication.


## Requirements

- Ubuntu Server
- Bash
- systemd
- Standard Linux utilities: `ip`, `ss`, `df`, `free`, `journalctl`, `tar`
- Appropriate permissions to access system diagnostic information
- curl
- jq
- cron ( for scheduling monitoring )

Some diagnostic commands may require `sudo` privileges.

## Installation

Clone the repository:

```bash
git clone https://github.com/afzanq7/ubuntu-rescuekit.git
```

Navigate into the project:

```bash
cd ubuntu-rescuekit
```

Make the script executable:

```bash
chmod 750 rescuekit.sh
```

## Usage

Run the toolkit:

```bash
./rescuekit.sh
```

To inspect the generated diagnostic reports:

```bash
ls -lh reports/
```

To inspect generated support bundles:

```bash
ls -lh support-bundles/
```

To list the contents of a support bundle:

```bash
tar -tzf support-bundles/<bundle-name>.tar.gz
```

## Automated Monitoring Setup

Ubuntu RescueKit includes an automated monitoring script that checks system health and sends Slack notifications when configured thresholds are exceeded.

### 1. Configure Slack Webhook

Create a private configuration directory:

```bash
mkdir -p ~/.config/ubuntu-rescuekit
chmod 700 ~/.config/ubuntu-rescuekit
```

Create the environment file:

```bash
nano ~/.config/ubuntu-rescuekit/alerts.env
```

Add your Slack Incoming Webhook URL:

```bash
export SLACK_WEBHOOK_URL="YOUR_SLACK_WEBHOOK_URL"
```

Secure the configuration file:

```bash
chmod 600 ~/.config/ubuntu-rescuekit/alerts.env
```

**Important:** Never commit your webhook URL or share it publicly.

### 2. Run Monitoring Manually

```bash
./monitor.sh
```

The monitoring script checks:

- CPU utilization (85% threshold).
- Memory utilization (85% threshold).
- Filesystem utilization (85% threshold).
- Failed systemd services.


### 3. Alert and Recovery Handling

The monitoring script uses state files to prevent repeated Slack
notifications for the same ongoing issue.

- Sends a warning when a threshold is first exceeded.
- Suppresses duplicate alerts while the issue continues.
- Sends a recovery notification when the condition returns to normal.
- Maintains separate alert states for CPU, memory, disk and services.
- Retries notification delivery on subsequent monitoring runs if
  Slack notification delivery fails.

Alert state files are stored in:

`~/.local/state/ubuntu-rescuekit/`

The state directory is restricted to the current user.

**Note:** Automated monitoring runs every five minutes through cron.




### 4. Enable Automatic Monitoring

Open your user crontab:

```bash
crontab -e
```

Add the following entry to execute monitoring every five minutes:

```cron
*/5 * * * * /bin/bash /home/ubuntu/rescuekit-remote/monitor.sh >> /home/ubuntu/rescuekit-remote/reports/monitor.log 2>&1
```

Create the reports directory first:

```bash
mkdir -p ~/rescuekit-remote/reports
```

Check scheduled tasks:

```bash
crontab -l
```

Check monitoring logs:

```bash
tail -f ~/rescuekit-remote/reports/monitor.log
```

**Note:** Cron requires the monitoring script to use the configured environment file. The webhook credentials remain outside the Git repository.




## Project Structure

```text
ubuntu-rescuekit/
├── README.md
├── .gitignore
├── rescuekit.sh
├── reports/
├── support-bundles/
└── tests/
```

- `rescuekit.sh` — Main diagnostic script.
- `reports/` — Generated system health reports.
- `support-bundles/` — Compressed diagnostic archives.
- `tests/` — Project testing resources.
- `.gitignore` — Excludes generated reports and support bundles from Git.

## Safety and Design

Ubuntu RescueKit is designed primarily for read-only diagnostics.

- It does not automatically restart or stop services.
- It does not modify firewall or network configurations.
- It does not automatically delete files or change disk partitions.
- It collects diagnostic evidence to support further investigation.

Generated reports and support bundles may contain sensitive system information. Review them before sharing and avoid publishing them publicly.

## Testing

The toolkit was tested on an Ubuntu Server EC2 instance.

Testing included:
- Bash syntax validation using `bash -n`.
- Execution of the diagnostic script.
- A controlled systemd service failure simulation.
- Verification of failed-service detection and journal collection.
- Network information and DNS resolution checks.
- Support bundle generation and archive-content verification.
- Verification of private file permissions.

## Limitations

Ubuntu RescueKit performs initial diagnostics; it does not guarantee automatic root-cause identification.

Network checks do not independently verify external firewall rules, cloud security groups, or end-to-end connectivity.

The toolkit is an evolving learning project, and additional diagnostic checks can be added over time.

## Author

**Afzan Qureshi**

GitHub: https://github.com/afzanq7
