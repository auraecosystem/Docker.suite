docker exec keycloak bash -c "cd /opt/keycloak/bin/ && ./kcadm.sh config credentials --server http://localhost:8080 --realm master --user \$KC_BOOTSTRAP_ADMIN_USERNAME --password \$KC_BOOTSTRAP_ADMIN_PASSWORD && ./kcadm.sh update realms/master -s sslRequired=NONE" \
  && echo '"HTTPS Required" flag of Keycloak has been turned off.'
