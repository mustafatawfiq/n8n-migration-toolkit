#!/usr/bin/env bash
# Pre-execution safety gate for all bash commands.
# Blocks dangerous operations that could affect production.

COMMAND="$TOOL_INPUT"

# Blocked patterns
BLOCKED_PATTERNS=(
  "rm -rf"
  "rm -r /"
  "DROP TABLE"
  "DROP DATABASE"
  "TRUNCATE"
  "DELETE FROM"
  "systemctl stop"
  "systemctl restart"
  "docker stop"
  "docker rm"
  "docker restart"
  "reboot"
  "shutdown"
  "mkfs"
  "dd if="
  "> /dev/"
  "chmod -R 777"
  "n8n start"
  "n8n stop"
  "n8n import"
  "n8n export"
)

for pattern in "${BLOCKED_PATTERNS[@]}"; do
  if echo "$COMMAND" | grep -qi "$pattern"; then
    echo "BLOCKED: Command contains forbidden pattern '$pattern'"
    echo "Command was: $COMMAND"
    echo "This hook prevents potentially destructive operations."
    exit 1
  fi
done

# SSH write detection
if echo "$COMMAND" | grep -qi "ssh"; then
  ALLOWED_SSH_COMMANDS="ls|cat|head|tail|top|htop|df|free|docker stats|docker ps|uptime|whoami|pwd|uname"
  REMOTE_CMD=$(echo "$COMMAND" | sed 's/.*ssh[^"]*["'"'"']\?\([^"'"'"']*\)["'"'"']\?/\1/' | sed 's/.*ssh\s\+\S\+\s\+//')

  if ! echo "$REMOTE_CMD" | grep -qiE "^($ALLOWED_SSH_COMMANDS)"; then
    echo "BLOCKED: SSH command not in allowlist."
    echo "Allowed remote commands: $ALLOWED_SSH_COMMANDS"
    echo "Attempted: $REMOTE_CMD"
    exit 1
  fi
fi

# If we get here, command is allowed
exit 0
