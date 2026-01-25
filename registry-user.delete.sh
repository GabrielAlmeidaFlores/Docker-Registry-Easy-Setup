#!/bin/bash
set -e

# ==============================================================================
# Docker Registry User Deletion Script
#
# Usage:
#   ./registry-user.delete.sh <username>
#
# Examples:
#   ./registry-user.delete.sh ci-cd        # Deletes existing user
#   ./registry-user.delete.sh gabriel      # Removes from htpasswd
#
# Logic:
#   Checks if ./auth/htpasswd exists and if the user entry is present.
#   - Creates a timestamped backup before deletion.
#   - Uses 'htpasswd -D' to remove the user from the file.
# ==============================================================================

AUTH_FILE="./auth/htpasswd"

# 1. Check if a username was provided
if [ -z "$1" ]; then
    echo "Error: No username provided."
    echo "Usage: $0 <username>"
    exit 1
fi

USERNAME="$1"

# 2. Ensure the auth file exists
if [ ! -f "$AUTH_FILE" ]; then
    echo "Error: Auth file $AUTH_FILE not found."
    echo "Tip: Create it with ./registry-user.create.sh <username>"
    exit 1
fi

# 3. Verify the user exists in the htpasswd file
if ! grep -q "^${USERNAME}:" "$AUTH_FILE"; then
    echo "Error: User '${USERNAME}' not found in $AUTH_FILE."
    exit 1
fi

# 4. Backup the current htpasswd file
BACKUP_FILE="${AUTH_FILE}.bak.$(date +%Y%m%d%H%M%S)"
cp "$AUTH_FILE" "$BACKUP_FILE"
echo "Backup created: $BACKUP_FILE"

# 5. Delete the user entry
htpasswd -D "$AUTH_FILE" "$USERNAME"

echo "Success: User '${USERNAME}' removed from $AUTH_FILE."
