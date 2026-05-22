#!/bin/bash

set -e

DOTNET_COMPOSE_FILE="docker-compose-demo-dotnet.yml"
KEYCLOAK_COMPOSE_PROJECT="dotstatsuite-keycloak"
DOTNET_COMPOSE_PROJECT="dotstatsuite-dotnet"
JS_COMPOSE_PROJECT="dotstatsuite-js"

##################
# Initialization #
##################
HOST=$1
DIR_CONFIG='./config'
#determine current OS
CURRENT_OS=$(uname -s)
CURRENT_ARCH=$(uname -m)
echo "OS detected: $CURRENT_OS"
echo "Arch detected: $CURRENT_ARCH"
DOCKER_BIN="${DOCKER_BIN:-${DOCKER_CMD:-docker}}"
COMMON_NETWORK_NAME="dotstat_common_network"
COMPOSE_CMD=""

if [ "$CURRENT_OS" = "Darwin" ] && [ "$CURRENT_ARCH" = "arm64" ]; then
   echo "Using native platform ($CURRENT_ARCH)."
fi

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

ensure_common_network() {
   if ! "$DOCKER_BIN" network inspect "$COMMON_NETWORK_NAME" >/dev/null 2>&1; then
      "$DOCKER_BIN" network create "$COMMON_NETWORK_NAME" >/dev/null
   fi
}

enable_nsi_debug_logging() {
   if [ "${NSI_LOG_LEVEL:-WARN}" != "DEBUG" ]; then
      return
   fi

   echo "Enabling DEBUG log level in NSI web services"
   for container in nsiws-demo-design nsiws-demo-release nsiws-demo-hpr; do
      "$DOCKER_BIN" exec -u 0 "$container" sh -c '
         if [ -f /app/config/log4net.config ]; then
            sed -E -i "s#<level value=\"[A-Za-z]+\" */>#<level value=\"DEBUG\"/>#g" /app/config/log4net.config
         fi
      '
   done

   echo "Restarting NSI web services to apply DEBUG logging"
   compose_cmd -p "$DOTNET_COMPOSE_PROJECT" -f "$DOTNET_COMPOSE_FILE" restart nsiws-demo-design nsiws-demo-release nsiws-demo-hpr
}

update_env_var() {
   local key="$1"
   local value="$2"
   local file="$3"

   if [ "$CURRENT_OS" = "Darwin" ]; then
      sed -E -i '' "s#^${key}=.*#${key}=${value}#g" "$file"
   else
      sed -E -i "s#^${key}=.*#${key}=${value}#g" "$file"
   fi
}

if [ -z "$HOST" ]; then
   #If HOST parameter is not provided, use the default hostname/address:
   HOST="localhost"
fi

# Display the hostname/ip address that will be applied on configuration files
COLOR='\033[1;32m'
NOCOLOR='\033[0m' # No Color
# Remove existing configuration directory (of JavaScript services)
if [ -d $DIR_CONFIG ]; then
   echo -e "Delete config ? (if yes, latest one will be downloaded with the host adress: $COLOR $HOST $NOCOLOR)? (Y/n)"
   while true; do
      read -p "" yn
      case $yn in
         ""|[Yy]* ) bash ./scripts/download-config.sh; break;;
         [Nn]* ) break;;
         * ) echo "Please answer yes or no.";;
      esac
   done
fi
if [ ! -d $DIR_CONFIG ]; then
   bash ./scripts/download-config.sh;
fi

# Re-initialize js configuration
bash scripts/init.config.mono-tenant.two-dataspaces.sh "$HOST"

# Apply host value at KEYCLOAK_HOST variable in ENV file
update_env_var "KEYCLOAK_HOST" "$HOST" ".env"

# Apply host value at HOST variable in ENV file
update_env_var "HOST" "$HOST" ".env"

# Load environment variables from .env so optional startup switches are available in this script
source ./.env

ensure_common_network

#########################
# Start docker services #
#########################

echo "Starting Keycloak services"
compose_cmd -p "$KEYCLOAK_COMPOSE_PROJECT" -f docker-compose-demo-keycloak.yml up -d --quiet-pull

echo "Starting .Net services using" $DOTNET_COMPOSE_FILE
compose_cmd -p "$DOTNET_COMPOSE_PROJECT" -f "$DOTNET_COMPOSE_FILE" up -d --quiet-pull
enable_nsi_debug_logging

echo "Starting JS services"
compose_cmd -p "$JS_COMPOSE_PROJECT" -f docker-compose-demo-js.yml up -d --quiet-pull

echo "Adding read access for anonymous (all) users if not yet added"
source ./.env
"$DOCKER_BIN" exec -i mssql //opt/mssql-tools18/bin/sqlcmd -C -S $SQL_SERVER_HOST -U $DB_SA_USER -P $DB_SA_PASSWORD -Q "INSERT INTO $COMMON_DB.[dbo].[AUTHORIZATIONRULES] ([USERMASK],[ISGROUP],[DATASPACE],[ARTEFACTTYPE],[ARTEFACTAGENCYID],[ARTEFACTID],[ARTEFACTVERSION],[PERMISSION],[EDITEDBY],[EDITDATE]) SELECT '*',0,'*',0,'*','*','*',3,'system',getdate() WHERE NOT EXISTS (SELECT 1 FROM COMMONDB.[dbo].[AUTHORIZATIONRULES] WHERE [USERMASK]='*' AND [ISGROUP]=0 AND [DATASPACE]='*' AND [ARTEFACTTYPE]=0 AND [ARTEFACTAGENCYID]='*' AND [ARTEFACTID]='*' AND [ARTEFACTVERSION]='*');"

echo "Services started:"

"$DOCKER_BIN" ps