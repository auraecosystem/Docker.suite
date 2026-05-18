#!/bin/sh

WORK_DIR="$1"
TO_HOST="$2"
FROM_HOST="$3"
CURRENT_OS=$(uname -s)

sed_in_place() {
	expr="$1"
	file="$2"

	if [ "$CURRENT_OS" = "Darwin" ]; then
		sed -E -i '' "$expr" "$file"
	else
		sed -E -i "$expr" "$file"
	fi
}

echo "Working folder .... : $WORK_DIR"
echo "Replace host to ... : $TO_HOST"
echo "Replace host from . : $FROM_HOST"
echo "JSON files detected :"
find "$WORK_DIR" -type f -name "tenants.json"
find "$WORK_DIR" -type f -name "settings.json"

find "$WORK_DIR" -type f -name "settings.json" | while IFS= read -r file; do
	sed_in_place "s#(\"http://localhost:3004/api\"|\"http://${FROM_HOST}:3004/api\")#\"http://${TO_HOST}:3004/api\"#g" "$file"
	sed_in_place "s#(\"http://localhost:7002\"|\"http://${FROM_HOST}:7002\")#\"http://${TO_HOST}:7002\"#g" "$file"
	sed_in_place "s#(\"http://localhost:3005/api\"|\"http://${FROM_HOST}:3005/api\")#\"http://${TO_HOST}:3005/api\"#g" "$file"
	sed_in_place "s#(\"http://localhost:3005\"|\"http://${FROM_HOST}:3005\")#\"http://${TO_HOST}:3005\"#g" "$file"
	sed_in_place "s#\"http://${FROM_HOST}:7001\"#\"http://${TO_HOST}:7001\"#g" "$file"
done

find "$WORK_DIR" -type f -name "tenants.json" | while IFS= read -r file; do
	sed_in_place "s#\"http://${FROM_HOST}#\"http://${TO_HOST}#g" "$file"
done

echo "JSON configuration files updated with the following host address: $TO_HOST"