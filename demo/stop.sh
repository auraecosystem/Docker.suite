#!/bin/sh 

set -e

compose_cmd() {
	if ! docker compose version >/dev/null 2>&1; then
		echo "Error: Docker Compose v2 is required ('docker compose')."
		return 1
	fi

	docker compose "$@"
}

echo "Stopping docker containers ..."

compose_cmd \
	-f docker-compose-demo-js.yml \
	-f docker-compose-demo-dotnet.yml \
	-f docker-compose-demo-keycloak.yml \
	down

echo "Docker containers stopped."
