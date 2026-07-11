#!/usr/bin/env bash

# Enable strict error checking
set -o nounset
set -o errexit
set -o pipefail

# Configuration and arguments
SERVICE_NAME=${1:?"Error: Service name argument (1) is required"}
IMAGE_NAME=${2:?"Error: Image name argument (2) is required"}
FAILED_TAG=${3:?"Error: Failed image tag argument (3) is required"}

LOG_FILE="/var/log/deployments/rollback.log"
mkdir -p "$(dirname "$LOG_FILE")"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [INFO] $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [ERROR] $1" | tee -a "$LOG_FILE" >&2
}

log "Starting rollback process for service: ${SERVICE_NAME} (Failed Tag: ${FAILED_TAG})"

# Step 1: Identify last known-good tag from Docker registry history or local image cache
log "Searching for previous stable Docker image..."
LAST_GOOD_TAG=$(docker images --format "{{.Tag}}" "${IMAGE_NAME}" | grep -v "${FAILED_TAG}" | grep -v "latest" | head -n 1 || true)

if [ -z "$LAST_GOOD_TAG" ]; then
    log_error "No local last known-good image found. Attempting to fall back to 'previous' deployment state..."
    if [ -f "docker-compose.yml.bak" ]; then
        log "Restoring docker-compose.yml from backup..."
        cp docker-compose.yml.bak docker-compose.yml
        LAST_GOOD_TAG="restored-from-backup"
    else
        log_error "Critical: No backup configuration or previous images found. Cannot proceed."
        exit 1
    fi
else
    log "Identified last known-good tag: ${LAST_GOOD_TAG}"
    # Update docker-compose.yml with the last known-good tag
    sed -i.bak "s|image: ${IMAGE_NAME}:${FAILED_TAG}|image: ${IMAGE_NAME}:${LAST_GOOD_TAG}|g" docker-compose.yml
fi

# Step 2: Relaunch container
log "Recreating containers with last known-good image..."
docker compose pull || true
docker compose up -d

# Step 3: Health check
log "Verifying health of rolled-back container..."
HEALTH_URL="http://localhost:3000/health"
MAX_ATTEMPTS=6
SLEEP_INTERVAL=10
ATTEMPT=1
IS_HEALTHY=false

while [ $ATTEMPT -le $MAX_ATTEMPTS ]; do
    log "Health check attempt $ATTEMPT of $MAX_ATTEMPTS..."
    STATUS_CODE=$(curl --write-out "%{http_code}" --silent --output /dev/null "$HEALTH_URL" || true)
    
    if [ "$STATUS_CODE" -eq 200 ]; then
        log "Rollback successful. Container is healthy (HTTP 200)."
        IS_HEALTHY=true
        break
    fi
    
    log "Container not healthy yet (HTTP $STATUS_CODE). Sleeping $SLEEP_INTERVAL seconds..."
    sleep $SLEEP_INTERVAL
    ATTEMPT=$((ATTEMPT + 1))
done

if [ "$IS_HEALTHY" = false ]; then
    log_error "Critical: Rollback failed. Container remains unhealthy after rollback."
    # Fail loop and return exit code for triggering secondary manual intervention/on-call paging
    exit 2
fi

log "Rollback process completed successfully."
exit 0
