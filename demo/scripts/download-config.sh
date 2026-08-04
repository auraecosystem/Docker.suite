#!/bin/sh
# CONFIG_DATA_BRANCH selects the dotstatsuite-config-data branch to clone; start.sh exports it
# from demo/.env. Defaults to master (the released front-end configuration) when run standalone.
rm -rf config/
git clone -c http.sslVerify=false -b "${CONFIG_DATA_BRANCH:-master}" https://gitlab.com/sis-cc/.stat-suite/dotstatsuite-config-data.git config
cp -f tenants.json config/configs/tenants.json
