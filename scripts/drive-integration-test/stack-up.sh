#!/usr/bin/env bash
# DRIVE_BUILD: optional local Drive build directory containing manifest.webapp.
# MAIL_BUILD: optional local Mail tarball or build directory containing manifest.webapp.
# If MAIL_BUILD is unset or empty, build cozy-twakemail 1.11.0 from source (the registry download is slow).
# Clones and builds come from the shared cache (cache.sh): fetched once, cleared by the last run.
set -euo pipefail
set +x
umask 077
# Name the failing line (not its arguments, which may hold tokens).
trap 'printf "stack-up.sh line %s failed: %s\n" "$LINENO" "${BASH_COMMAND%% *}" >&2' ERR
die() { printf '%s\n' "$*" >&2; exit 1; }
here="$(cd "$(dirname "$0")" && pwd -P)"
source "$here/cache.sh"
export IT_WORK="${IT_WORK:-$(mktemp -d)}"
mkdir -p -- "$IT_WORK"
IT_WORK="$(cd "$IT_WORK" && pwd -P)"
[[ -z "$(ls -A "$IT_WORK")" ]] || die "IT_WORK must be an empty scratch directory."
state="$IT_WORK/.it-state"
owner="${IT_RUN_OWNER:-$(openssl rand -hex 8)}"
[[ "$owner" =~ ^[0-9a-f]{16}$ ]] || die "Invalid Drive IT owner."
(set -o noclobber; printf 'work=%s\nowner=%s\n' "$IT_WORK" "$owner" > "$state")
printf 'Drive IT scratch directory: %s\n' "$IT_WORK"
cache_register "$owner"
(( BASH_VERSINFO[0] >= 4 )) || die "The stack wrapper requires Bash 4 or newer."
stack="$IT_WORK/stack"
ssl="$stack/twake_auth/traefik/ssl"
cp -R -- "$(cache_clone workplace-docker "$WORKPLACE_DOCKER_REPO" "$WORKPLACE_DOCKER_SHA")" "$stack"
git -C "$stack" apply "$here/stack.patch"
# One runner also hosts the emulator and Gradle: trim the two biggest JVM heaps of the stack.
sed -i.bak 's/-Xmx2000m/-Xmx1280m/; s/-Xmx768m/-Xmx512m/' "$stack/tmail_app/docker-compose.yml" && rm -f "$stack/tmail_app/docker-compose.yml.bak"
grep -q -- '-Xmx1280m' "$stack/tmail_app/docker-compose.yml" && grep -q -- '-Xmx512m' "$stack/tmail_app/docker-compose.yml" ||
  die "The stack heap settings changed upstream; update the sed in stack-up.sh."
# Publish the reverse proxy on loopback only: containers use 172.27.0.100, the emulator 10.0.2.2.
auth_compose="$stack/twake_auth/docker-compose.yml"
sed -i.bak 's/- 443:443$/- 127.0.0.1:443:443/; s/- 80:80$/- 127.0.0.1:80:80/' "$auth_compose" && rm -f "$auth_compose.bak"
grep -q -- '- 127.0.0.1:443:443' "$auth_compose" && grep -q -- '- 127.0.0.1:80:80' "$auth_compose" ||
  die "The reverse proxy ports changed upstream; update the loopback sed in stack-up.sh."
chmod -R a+rX "$stack" # containers run as non-root users; umask 077 would hide the bind mounts
mkdir -p "$ssl"
openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 30 \
  -subj '/CN=Drive IT Root CA' -addext 'basicConstraints=critical,CA:TRUE' \
  -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout "$ssl/root-ca.key" \
  -out "$ssl/root-ca.crt" > "$IT_WORK/openssl.log" 2>&1
cp "$ssl/root-ca.crt" "$ssl/root-ca.pem"
leaf() {
  local domain="$1" key="$2" chain="$3"
  printf 'subjectAltName=DNS:*.%s,DNS:%s\nbasicConstraints=CA:FALSE\nextendedKeyUsage=serverAuth\n' \
    "$domain" "$domain" > "$IT_WORK/leaf.ext"
  openssl req -new -newkey rsa:2048 -nodes -subj "/CN=*.$domain" \
    -keyout "$ssl/$key" -out "$IT_WORK/leaf.csr"
  openssl x509 -req -in "$IT_WORK/leaf.csr" -CA "$ssl/root-ca.crt" -CAkey "$ssl/root-ca.key" \
    -CAserial "$IT_WORK/ca.srl" -CAcreateserial -days 30 -sha256 -extfile "$IT_WORK/leaf.ext" -out "$IT_WORK/leaf.pem"
  cat "$IT_WORK/leaf.pem" "$ssl/root-ca.crt" > "$ssl/$chain"
}
{
  leaf twake.local twake-server.key twake-server-fullchain.pem
  leaf localtest.me localtest-key.pem localtest-fullchain.pem
  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$IT_WORK/oidc.key"
  openssl req -new -x509 -sha256 -days 30 -key "$IT_WORK/oidc.key" -subj '/CN=Drive IT OIDC' -out "$IT_WORK/oidc.crt"
} >> "$IT_WORK/openssl.log" 2>&1
write_stack_env "$here/stack.env.template" "$stack/.env"
cp "$here/traefik-dynamic.toml" "$stack/twake_auth/traefik/config/dynamic.toml"

mkdir "$IT_WORK/shim"
printf '#!/usr/bin/env bash\nexec "$@"\n' > "$IT_WORK/shim/sudo"
chmod +x "$IT_WORK/shim/sudo"
daemon="$(docker info --format '{{.ID}}')"
[[ -n "$daemon" ]] || die "Cannot identify the Docker daemon."
unset COMPOSE_PROJECT_NAME COMPOSE_FILE COMPOSE_ENV_FILES
existing="$(docker ps -a --format '{{.Names}}')"
volumes="$(docker volume ls --format '{{.Name}}')"
networks="$(docker network ls --format '{{.Name}}')"
if grep -Fxq twake-network <<< "$networks"; then die "Docker network twake-network already exists."; fi
# cozy_stack names its compose file, so Compose would not load the override by itself.
cozy_wrapper="$stack/cozy_stack/compose-wrapper.sh"
sed -i.bak 's/^COMPOSE_FILES="-f docker-compose.yml"$/COMPOSE_FILES="-f docker-compose.yml -f docker-compose.override.yml"/' "$cozy_wrapper" &&
  rm -f "$cozy_wrapper.bak"
grep -q -- '-f docker-compose.override.yml' "$cozy_wrapper" ||
  die "The cozy_stack wrapper changed upstream; update its sed in stack-up.sh."
for module in "${STACK_MODULES[@]}"; do
  file="$stack/$module/docker-compose.yml"
  awk -v name="tmail_drive_${owner}_$module" 'BEGIN {print "name: " name} !/^name:/' "$file" > "$file.it"
  mv "$file.it" "$file"
  model="$(cd "$stack/$module" && docker compose --env-file ../.env -f docker-compose.yml config --format json 2>"$IT_WORK/compose.log")"
  names="$(jq -r '.services[] | .container_name // empty' <<< "$model")"
  if grep -Fxqf <(printf '%s\n' "$names") <<< "$existing" && [[ -n "$names" ]]; then die "A container required by $module already exists."; fi
  names="$(jq -r '.volumes // {} | .[] | select(.external != true) | .name' <<< "$model")"
  if grep -Fxqf <(printf '%s\n' "$names") <<< "$volumes" && [[ -n "$names" ]]; then die "A volume required by $module already exists."; fi
  # JSON is YAML. Checks every 3 s while a service starts, instead of after a full interval;
  # the start period outlasts the wrapper's own 120 s wait, so it decides when to give up.
  jq --arg unused "$UNUSED_SERVICES" '{services: (.services | with_entries(
      if (.key | IN($unused | split(" ")[])) then .value = {profiles: ["unused"]}
      elif .value.healthcheck then .value = {healthcheck: {start_period: "300s", start_interval: "3s"}}
      else empty end))}' <<< "$model" > "$stack/$module/docker-compose.override.yml"
  chmod 644 "$stack/$module/docker-compose.override.yml"
done
# The stack expects its external network to exist (its README creates it by hand).
docker network create twake-network --subnet=172.27.0.0/16 \
  --label tmail.it=drive --label "tmail.it.run=$owner" >/dev/null
wrapper() (
  cd "$stack"
  PATH="$IT_WORK/shim:$PATH" bash wrapper.sh up -d --mail --drive
)
printf 'docker_daemon=%s\n' "$daemon" >> "$state"
wrapper_failed() {
  tail -n 60 "$IT_WORK/wrapper.log"
  (cd "$stack/twake_db" && docker compose --env-file ../.env ps -a &&
    docker compose --env-file ../.env logs --no-color --tail 40) || true
  die "Stack wrapper failed."
}
wrapper > "$IT_WORK/wrapper.log" 2>&1 || wrapper_failed >&2
owned_container() {
  local name="$1" module="$2" project
  project="$(docker inspect --type container --format '{{index .Config.Labels "com.docker.compose.project"}}' "$name")"
  [[ "$project" == "tmail_drive_${owner}_$module" ]] || die "Unexpected Compose project for $name."
  docker inspect --type container --format '{{.Id}}' "$name"
}
proxy="$(owned_container reverse-proxy twake_auth)"
network="$(docker inspect --format '{{json .NetworkSettings.Networks}}' "$proxy" |
  jq -er 'to_entries[] | select(.value.IPAddress == "172.27.0.100") | .key')"
docker run -d -q --name drive-it-wellknown --network "$network" --network-alias wellknown-spike \
  --label tmail.it=drive --label "tmail.it.run=$owner" \
  -v "$here/wellknown.conf:/etc/nginx/conf.d/default.conf:ro" nginx:alpine >/dev/null
docker run -d -q --name drive-it-fault-gate --network "$network" --network-alias fault-gate \
  --label tmail.it=drive --label "tmail.it.run=$owner" -p 127.0.0.1:8099:8080 \
  -v "$here/fault-gate.py:/gate.py:ro" -v "$here/gate_drive_files.py:/gate_drive_files.py:ro" python:3.12-alpine python -u /gate.py >/dev/null
gate_up() {
  local response
  response="$(curl -q -s -o /dev/null -D - -w '%{http_code}' --noproxy '*' \
    http://127.0.0.1:8099/__gate/rules/none)" || return 1
  [[ "${response##*$'\n'}" == 404 ]] && grep -qiE '^X-Fault-Gate:[[:blank:]]*1[[:space:]]*$' <<< "$response"
}
lemon="$(owned_container lemonldap-ng twake_auth)"
openssl rand -hex 16 > "$IT_WORK/session-key"
jq --rawfile priv "$IT_WORK/oidc.key" --rawfile pub "$IT_WORK/oidc.crt" \
  --rawfile key "$IT_WORK/session-key" '
    .oidcServicePrivateKeySig = $priv | .oidcServicePublicKeySig = $pub |
    .oidcServiceOldPrivateKeySig = $priv | .oidcServiceOldPublicKeySig = $pub |
    .oidcServiceNewPrivateKeySig = $priv | .oidcServiceNewPublicKeySig = $pub |
    .key = ($key | rtrimstr("\n"))
  ' "$here/lemonldap-conf.json" > "$IT_WORK/lemonldap.json"
chmod 644 "$IT_WORK/lemonldap.json" # the container user reads it; $IT_WORK is private
docker cp "$IT_WORK/lemonldap.json" "$lemon:/tmp/drive-it-conf.json"
docker exec "$lemon" /usr/share/lemonldap-ng/bin/lemonldap-ng-cli -yes 1 restore /tmp/drive-it-conf.json \
  > "$IT_WORK/lemonldap.log" 2>&1 || die "Unable to restore the LemonLDAP development config."
docker restart "$lemon" >/dev/null
cozy="$(owned_container cozyt cozy_stack)"
service="$(docker inspect --format '{{index .Config.Labels "com.docker.compose.service"}}' "$cozy")"
config="$stack/cozy_stack/config/cozy.yaml"
awk '
  /^[[:space:]]+app_token_exchange:[[:space:]]*$/ {
    found++
    print
    match($0, /^[[:space:]]+/)
    printf "%*s%s\n", RLENGTH + 2, "", "teammail-mobile: {software_id: registry://mail, instance_claim: workplaceFqdn}"
    next
  }
  { print }
  END { if (found != 1) exit 1 }
' "$config" > "$config.it" || die "Expected one app_token_exchange map in cozy.yaml."
chmod 644 "$config.it" # umask 077 would hide it from the cozy user of the container
mv "$config.it" "$config"
jq -n --arg service "$service" '{services:{($service):{extra_hosts:["jmap.${BASE_DOMAIN}:172.27.0.100"]}}}' \
  > "$stack/cozy_stack/drive-it.override.json"
# Force-recreate would orphan the old container's anonymous volumes.
docker rm -fv "$cozy" >/dev/null || die "Unable to remove the first cozyt."
(cd "$stack/cozy_stack" && docker compose --env-file ../.env -f docker-compose.yml \
  -f drive-it.override.json up -d --no-deps --force-recreate "$service") > "$IT_WORK/cozy-recreate.log" 2>&1 ||
  die "Unable to recreate cozyt."
cozy="$(owned_container cozyt cozy_stack)"
printf 'cozy=%s\n' "$cozy" >> "$state"
domain=user1.localtest.me
wait_for() {
  local message="$1" deadline=$((SECONDS + 180))
  shift
  until "$@" 2>/dev/null; do
    (( SECONDS < deadline )) || die "$message"
    sleep 2
  done
}
cozy_cli() { docker exec "$cozy" cozy-stack "$@"; }
wait_for "The Cozy admin API did not become ready." cozy_cli instances ls
provision() {
  cozy_cli instances add "$domain" --apps home,settings --email user1@twake.local \
    --public-name 'User One' --context-name default &&
    cozy_cli instances modify "$domain" --oidc_id user1
}
provision > "$IT_WORK/cozy.log" 2>&1 || die "Unable to provision the Drive instance."

drive_build="${DRIVE_BUILD:-}"
if [[ -z "$drive_build" ]]; then
  drive_build="$(cache_app_build drive "$DRIVE_REPO" "$DRIVE_SHA" "$owner")"
fi
[[ -f "$drive_build/manifest.webapp" ]] || die "DRIVE_BUILD must contain manifest.webapp."
# The Cozy service user must read the build: widen a scratch copy, never the caller's directory.
if [[ "$drive_build" != "$IT_WORK/drive-build" ]]; then
  mkdir "$IT_WORK/drive-build-copy"
  cp -R -- "$drive_build/." "$IT_WORK/drive-build-copy/" || die "Unable to copy DRIVE_BUILD."
  drive_build="$IT_WORK/drive-build-copy"
fi
chmod -R a+rX "$drive_build"
docker cp "$drive_build" "$cozy:/tmp/drive-spike"

mail_registry_source=registry://mail/stable
mail_build="${MAIL_BUILD:-}"
if [[ -z "$mail_build" ]]; then
  mail_build="$(cache_app_build mail https://github.com/cozy/cozy-twakemail.git ff5510c1e56762dce7009e645e9860729893976e "$owner")"
fi
mail_stage="$IT_WORK/mail-build"
mkdir "$mail_stage"
if [[ -d "$mail_build" ]]; then
  cp -R -- "$mail_build/." "$mail_stage/" || die "Unable to copy the MAIL_BUILD directory."
elif [[ -f "$mail_build" ]]; then
  tar -xf "$mail_build" -C "$mail_stage" || die "Unable to extract the MAIL_BUILD tarball."
  if [[ ! -f "$mail_stage/manifest.webapp" ]]; then
    mail_manifests=("$mail_stage"/*/manifest.webapp)
    [[ "${#mail_manifests[@]}" -eq 1 && -f "${mail_manifests[0]}" ]] ||
      die "The MAIL_BUILD tarball must contain one app with manifest.webapp."
    mail_stage="${mail_manifests[0]%/*}"
  fi
else
  die "MAIL_BUILD must point to a local tarball or build directory."
fi
[[ -f "$mail_stage/manifest.webapp" ]] || die "MAIL_BUILD must contain manifest.webapp."
chmod -R a+rX "$mail_stage"
docker cp "$mail_stage" "$cozy:/tmp/mail-app"
mail_source=file:///tmp/mail-app
{
  cozy_cli apps install --domain "$domain" drive file:///tmp/drive-spike &&
    cozy_cli apps install --domain "$domain" mail "$mail_source" &&
    cozy_cli feature flags --domain "$domain" '{"mail.embedded-app-url":"https://mail.twake.local"}'
} >> "$IT_WORK/cozy.log" 2>&1 || { tail -n 30 "$IT_WORK/cozy.log" >&2; die "Unable to install the Drive and Mail apps."; }

couch_url="$(docker exec "$cozy" printenv COZY_COUCHDB_URL || true)"
if [[ -z "$couch_url" ]]; then
  couch_url="$(awk '
    /^[^[:space:]#]/ { in_couchdb = ($0 ~ /^couchdb:[[:space:]]*(#.*)?$/) }
    in_couchdb && /^[[:space:]]+url:[[:space:]]+/ {
      sub(/^[[:space:]]+url:[[:space:]]+/, "")
      sub(/[[:space:]]+#.*/, "")
      sub(/[[:space:]]+$/, "")
      gsub(/^["\047]|["\047]$/, "")
      print
      exit
    }
  ' "$config")"
fi
# cozy-stack expands {{.Env.NAME}} placeholders in its config; do the same here.
while [[ "$couch_url" =~ \{\{\.Env\.([A-Za-z0-9_]+)\}\} ]]; do
  env_name="${BASH_REMATCH[1]}"
  env_value="$(docker exec "$cozy" printenv "$env_name")" || die "Unable to read $env_name from the Cozy container."
  couch_url="${couch_url//"{{.Env.$env_name}}"/$env_value}"
done
[[ "$couch_url" == http://* || "$couch_url" == https://* ]] || die "Unable to determine the Cozy CouchDB URL."
db_prefix="$(cozy_cli instances show-db-prefix "$domain")" || die "Unable to get the Cozy database prefix."
[[ "$db_prefix" =~ ^[[:alnum:].:_-]+$ ]] || die "Unexpected Cozy database prefix for $domain."
db_prefix="${db_prefix//[.:]/-}"
mail_doc_url="${couch_url%/}/${db_prefix,,}%2Fio-cozy-apps/io.cozy.apps%2Fmail"
mail_doc="$(docker exec "$cozy" curl -q -fsS --noproxy '*' "$mail_doc_url")" ||
  die "Unable to read io.cozy.apps/mail from CouchDB."
jq -e '._id == "io.cozy.apps/mail" and (._rev | strings | length > 0)' <<< "$mail_doc" >/dev/null ||
  die "CouchDB returned io.cozy.apps/mail without a valid revision."
# Token exchange requires Mail to have a registry source.
if ! jq -e --arg source "$mail_registry_source" '.source == $source' <<< "$mail_doc" >/dev/null; then
  jq --arg source "$mail_registry_source" '.source = $source' <<< "$mail_doc" |
    docker exec -i "$cozy" curl -q -fsS --noproxy '*' -X PUT -H 'Content-Type: application/json' \
      --data-binary @- "$mail_doc_url" >/dev/null || die "Unable to update io.cozy.apps/mail in CouchDB."
fi
# shellcheck source=scripts/drive-integration-test/drive-reset.sh
source "$here/drive-reset.sh"
drive_session
jmap_up() {
  curl -q -fsS --max-time 5 --noproxy '*' --resolve jmap.twake.local:443:127.0.0.1 \
    --cacert "$ssl/root-ca.crt" --user user1@twake.local:user1 https://jmap.twake.local/jmap/session |
    jq -e '.accounts | type == "object" and length > 0' >/dev/null
}
cozy_up() { [[ "$(drive_api -s -o /dev/null -w '%{http_code}' "$drive_url/status")" == 200 ]]; }
cozy_jmap_up() {
  local status
  status="$(docker exec "$cozy" curl -sk --max-time 5 -o /dev/null -w '%{http_code}' https://jmap.twake.local/)" &&
    [[ "$status" =~ ^[1-4][0-9][0-9]$ ]]
}
wait_for "The tmail-backend JMAP session did not become ready." jmap_up
wait_for "The Cozy status endpoint did not return HTTP 200." cozy_up
# Cozy answers only once its status is up: a create sent earlier can be reset by Traefik.
drive_api -fsS -X POST "$drive_url/files/io.cozy.files.root-dir?Type=directory&Name=IT%20Organize" >/dev/null
wait_for "Cozy could not reach JMAP via Traefik." cozy_jmap_up
wait_for "The Drive fault gate did not start." gate_up
