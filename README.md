# Docker Registry — Easy Setup

A turnkey solution for running a private Docker Registry with authentication, secure defaults, and straightforward user management. Deploy in minutes with Docker Compose, manage users via simple bash scripts, and maintain full control over your container images. Perfect for development teams, labs, and internal infrastructure that need a self-hosted registry without complexity.

## Overview
- Private registry running `registry:2`.
- Users managed via `htpasswd` through helper scripts.
- Data and credentials stored in local volumes.
- Sensible defaults: delete enabled, legacy schema disabled, log rotation, file descriptor limits.

## Prerequisites
- Docker and Docker Compose
- `htpasswd` utility (for user management)
  - Debian/Ubuntu: `sudo apt install apache2-utils`

## Project Structure
- [docker-compose.yml](docker-compose.yml): Service definition and secure defaults
- [registry-user.create.sh](registry-user.create.sh): Add or update a user in `auth/htpasswd`
- [registry-user.delete.sh](registry-user.delete.sh): Remove a user from `auth/htpasswd` with backup
- [registry-user.list.sh](registry-user.list.sh): List users from `auth/htpasswd`
- [auth/](auth/): Stores `htpasswd` used by the registry
- [data/](data/): Persistent image storage for the registry

## Quick Start
1. Set a strong HTTP secret via `.env` (Compose auto-loads this file):
   ```bash
   openssl rand -hex 32 > .secret
   echo "REGISTRY_HTTP_SECRET=$(cat .secret)" > .env
   rm .secret
   ```
2. Create your first user:
   ```bash
   bash ./registry-user.create.sh myuser
   # Enter a strong password when prompted
   ```
3. Start the registry:
   ```bash
   docker compose up -d
   ```
4. Login and test push/pull (local example):
   ```bash
   docker login localhost:5000
   # enter the user/password you created

   docker pull busybox:latest
   docker tag busybox:latest localhost:5000/busybox:latest
   docker push localhost:5000/busybox:latest
   docker pull localhost:5000/busybox:latest
   ```

Note: For internet exposure, terminate TLS via a reverse proxy (Nginx/Traefik) and avoid plain HTTP. For purely local, some Docker setups may require adding `"insecure-registries": ["localhost:5000"]` in `/etc/docker/daemon.json` (then `sudo systemctl restart docker`). Prefer TLS whenever possible.

## Helper Scripts
### Create user — [registry-user.create.sh](registry-user.create.sh)
- Usage: `bash ./registry-user.create.sh <username>`
- Behavior:
  - Creates `auth/htpasswd` if missing (`htpasswd -Bc`).
  - Appends/updates existing file (`htpasswd -B`).

### Delete user — [registry-user.delete.sh](registry-user.delete.sh)
- Usage: `bash ./registry-user.delete.sh <username>`
- Behavior:
  - Verifies the user exists.
  - Creates a timestamped backup `auth/htpasswd.bak.<timestamp>`.
  - Removes the user (`htpasswd -D`).

### List users — [registry-user.list.sh](registry-user.list.sh)
- Usage:
  - Plain list (sorted, unique): `bash ./registry-user.list.sh`
  - Count: `bash ./registry-user.list.sh --count`
  - JSON: `bash ./registry-user.list.sh --json`
  - Raw order: `bash ./registry-user.list.sh --raw`
- Override source file: `AUTH_FILE=/path/to/htpasswd bash ./registry-user.list.sh`

## docker-compose.yml — Key Settings
- `REGISTRY_AUTH: htpasswd`: Enables basic auth.
- `REGISTRY_AUTH_HTPASSWD_REALM: "Private Registry"`: Auth realm displayed in challenges.
- `REGISTRY_AUTH_HTPASSWD_PATH: /auth/htpasswd`: Path in container (mapped from `./auth`).
- `REGISTRY_STORAGE_DELETE_ENABLED: "true"`: Allows deletion via API.
- `REGISTRY_COMPATIBILITY_SCHEMA1_ENABLED: "false"`: Disables legacy schema v1.
- `REGISTRY_HTTP_SECRET: ${REGISTRY_HTTP_SECRET}`: Secret used by the registry for token/cookie signing; must be strong and kept private.
- Volumes:
  - `./data:/var/lib/registry`: Persists images.
  - `./auth:/auth`: Persists credentials.
- Other defaults:
  - Log rotation: `json-file` with `max-size: 10m`, `max-file: 3`.
  - `ulimits.nofile: 65536` to avoid FD exhaustion.

## Security Best Practices
- Run behind a reverse proxy (Nginx/Traefik) with TLS; don’t expose plain HTTP on the internet.
- Use strong, unique passwords; rotate credentials when staff changes.
- Keep `REGISTRY_HTTP_SECRET` strong and out of VCS; store via `.env` or secrets manager.
- Restrict access to the host and the `docker` group; these users can read container env vars.
- Backup `auth/htpasswd` and `data/` regularly.

## Maintenance & Operations

### Change a User's Password
Re-run the create script with the same username:
```bash
bash ./registry-user.create.sh <username>
# Enter the new password when prompted
```

### Clean Up Images

#### Delete a Specific Tag
1. Get the manifest digest:
   ```bash
   curl -I -u user:pass \
     -H "Accept: application/vnd.docker.distribution.manifest.v2+json" \
     http://localhost:5000/v2/<repository>/manifests/<tag>
   # Look for Docker-Content-Digest: sha256:...
   ```
2. Delete the manifest:
   ```bash
   curl -X DELETE -u user:pass \
     http://localhost:5000/v2/<repository>/manifests/<sha256:digest>
   ```

#### Delete All Tags in a Repository (Project)
1. List all tags:
   ```bash
   curl -u user:pass http://localhost:5000/v2/<repository>/tags/list
   ```
2. For each tag, get its digest and delete (loop):
   ```bash
   for tag in $(curl -s -u user:pass http://localhost:5000/v2/<repository>/tags/list | jq -r '.tags[]'); do
     digest=$(curl -sI -u user:pass \
       -H "Accept: application/vnd.docker.distribution.manifest.v2+json" \
       http://localhost:5000/v2/<repository>/manifests/$tag | \
       grep -i Docker-Content-Digest | awk '{print $2}' | tr -d '\r')
     curl -X DELETE -u user:pass \
       http://localhost:5000/v2/<repository>/manifests/$digest
     echo "Deleted $tag ($digest)"
   done
   ```

#### Free Disk Space (Garbage Collection)
Deleting manifests marks blobs for removal but doesn't free disk space immediately. Run garbage collection:
```bash
docker compose stop
docker run --rm -v "$(pwd)/data:/var/lib/registry" \
  registry:2 garbage-collect /etc/docker/registry/config.yml
docker compose up -d
```
Note: GC requires the registry to be offline.

#### Delete All Images (Full Cleanup)
Stop the registry and remove the data volume:
```bash
docker compose down
rm -rf ./data/*
docker compose up -d
```

## Troubleshooting
- 401 Unauthorized on `/v2/`:
  - Ensure you used `docker login localhost:5000` with valid credentials.
  - Verify your user is present in `auth/htpasswd`.
- `htpasswd: command not found`:
  - Install: `sudo apt install apache2-utils` (Debian/Ubuntu) or platform equivalent.
- Compose env warning for `REGISTRY_HTTP_SECRET`:
  - Create `.env` with `REGISTRY_HTTP_SECRET=<hex>`.
- Push fails via HTTP:
  - Use TLS, or configure `insecure-registries` locally for development.

## Notes
- Healthcheck was intentionally removed to avoid embedding credentials; monitor via your reverse proxy or external probe instead.
- For high traffic, consider enabling Redis blob descriptor cache and proxy-side rate limiting.
