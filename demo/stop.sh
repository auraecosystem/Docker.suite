#!/bin/sh 

set -e

DOCKER_BIN="${DOCKER_BIN:-docker}"
COMPOSE_CMD=""

DOTNET_COMPOSE_FILE="docker-compose-demo-dotnet.yml"
KEYCLOAK_COMPOSE_PROJECT="dotstatsuite-keycloak"
DOTNET_COMPOSE_PROJECT="dotstatsuite-dotnet"
JS_COMPOSE_PROJECT="dotstatsuite-js"

compose_cmd() {
	if [ -z "$COMPOSE_CMD" ]; then
		if command -v docker-compose >/dev/null 2>&1; then
			COMPOSE_CMD="docker-compose"
		elif "$DOCKER_BIN" compose version >/dev/null 2>&1; then
			COMPOSE_CMD="$DOCKER_BIN compose"
		else
			echo "Error: neither 'docker-compose' nor 'docker compose' is available."
			return 1
		fi
	fi

	# shellcheck disable=SC2086
	$COMPOSE_CMD "$@"
}

echo "Stopping docker containers ..."

compose_cmd -p "$JS_COMPOSE_PROJECT" -f docker-compose-demo-js.yml down
compose_cmd -p "$DOTNET_COMPOSE_PROJECT" -f "$DOTNET_COMPOSE_FILE" down
compose_cmd -p "$KEYCLOAK_COMPOSE_PROJECT" -f docker-compose-demo-keycloak.yml down

echo "Docker containers stopped."
