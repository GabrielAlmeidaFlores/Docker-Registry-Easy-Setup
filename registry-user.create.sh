#!/bin/bash
set -e

# ==============================================================================
# Docker Registry User Creation Script (Auto-Create File)
# 
# Usage:
#   ./registry-user.create.sh <username>
#
# Examples:
#   ./registry-user.create.sh ci-cd         # Creates file if missing, adds user
#   ./registry-user.create.sh gabriel       # Appends to existing file
#
# Logic:
#   Checks if ./auth/htpasswd exists.
#   - If NO: Uses '-Bc' to create a new file with bcrypt.
#   - If YES: Uses '-B' to update/append without wiping existing data.
# ==============================================================================

AUTH_FILE="./auth/htpasswd"

# 1. Check if a username was provided
if [ -z "$1" ]; then
    echo "Error: No username provided."
    echo "Usage: $0 <username>"
    exit 1
fi

# 2. Ensure the auth directory exists
mkdir -p ./auth

# 3. Identify if we need to create the file or just update it
if [ ! -f "$AUTH_FILE" ]; then
    echo "File $AUTH_FILE not found. Creating new file..."
    # -B: Bcrypt, -c: Create new file
    htpasswd -Bc "$AUTH_FILE" "$1"
else
    echo "Updating existing file $AUTH_FILE..."
    # -B: Bcrypt (updates or appends)
    htpasswd -B "$AUTH_FILE" "$1"
fi

echo "Success: User '$1' has been configured in $AUTH_FILE."

