#!/bin/bash

DOTNET_COMPOSE_FILE="docker-compose-demo-dotnet.yml"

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

if [ "$CURRENT_OS" = "Darwin" ] && [ "$CURRENT_ARCH" = "arm64" ]; then
   echo "Using native platform ($CURRENT_ARCH)."
fi

compose_cmd() {
   docker-compose "$@"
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
   compose_cmd -f "$DOTNET_COMPOSE_FILE" restart nsiws-demo-design nsiws-demo-release nsiws-demo-hpr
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

   if [ "$CURRENT_OS" = "Darwin" ]; then
      # Max OS X - not tested!!!
      HOST=$(ifconfig | sed -En 's/127.0.0.1//;s/.*inet (addr:)?(([0-9]*\.){3}[0-9]*).*/\2/p' | head -1);
   else
      HOST="host.docker.internal"
   fi
fi

# Load environment variables early: download-config.sh needs CONFIG_DATA_BRANCH, and it runs in a
# child process, so the variable must be exported ("source" alone does not export). The .env file
# is re-sourced further down after the host values are written back into it.
source ./.env
export CONFIG_DATA_BRANCH

# Display the hostname/ip address that will be applied on configuration files
COLOR='\033[1;32m'
NOCOLOR='\033[0m' # No Color
# Remove existing configuration directory (of JavaScript services)
if [ -d $DIR_CONFIG ]; then
   echo -e "Delete config ? (if yes, latest one will be downloaded with the host adress: $COLOR $HOST $NOCOLOR)? (Y/N)"
   while true; do
      read -p "" yn
      case $yn in
         [Yy]* ) bash ./scripts/download-config.sh; break;;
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

#########################
# Start docker services #
#########################

echo "Starting Keycloak services"
compose_cmd -f docker-compose-demo-keycloak.yml up -d --quiet-pull

echo "Starting .Net services using" $DOTNET_COMPOSE_FILE
compose_cmd -f "$DOTNET_COMPOSE_FILE" up -d --quiet-pull
enable_nsi_debug_logging

echo "Starting the FMR instance of the fmr-test data space"
compose_cmd -f docker-compose-demo-fmr.yml up -d --quiet-pull

echo "Starting JS services"
compose_cmd -f docker-compose-demo-js.yml up -d --quiet-pull

echo "Adding read access for anonymous (all) users if not yet added"
source ./.env
"$DOCKER_BIN" exec -i mssql //opt/mssql-tools18/bin/sqlcmd -C -S $SQL_SERVER_HOST -U $DB_SA_USER -P $DB_SA_PASSWORD -Q "INSERT INTO $COMMON_DB.[dbo].[AUTHORIZATIONRULES] ([USERMASK],[ISGROUP],[DATASPACE],[ARTEFACTTYPE],[ARTEFACTAGENCYID],[ARTEFACTID],[ARTEFACTVERSION],[PERMISSION],[EDITEDBY],[EDITDATE]) SELECT '*',0,'*',0,'*','*','*',3,'system',getdate() WHERE NOT EXISTS (SELECT 1 FROM $COMMON_DB.[dbo].[AUTHORIZATIONRULES] WHERE [USERMASK]='*' AND [ISGROUP]=0 AND [DATASPACE]='*' AND [ARTEFACTTYPE]=0 AND [ARTEFACTAGENCYID]='*' AND [ARTEFACTID]='*' AND [ARTEFACTVERSION]='*');"

echo "Services started:"

"$DOCKER_BIN" ps