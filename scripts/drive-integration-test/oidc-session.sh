#!/usr/bin/env bash
# Prints the OIDC tokens of user1 as a mobile login gets them (authorization code with PKCE),
# as JSON {id_token, access_token, refresh_token, expires_in}. The tokens and the
# authorization code stay off argv; the login form carries only the fixed test password.
set -euo pipefail
set +x
umask 077

: "${IT_WORK:?Set IT_WORK to the Drive IT scratch directory}"
die() { printf '%s\n' "$*" >&2; exit 1; }
work="$(mktemp -d "$IT_WORK/oidc.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT
issuer=https://auth.twake.local
client=teammail-mobile
redirect=teammail.mobile://oauthredirect

# The user of the test stack, the same as in the browser login.
auth_curl() {
  curl -q -sS --noproxy '*' --max-time 30 --cacert "$IT_WORK/stack/twake_auth/traefik/ssl/root-ca.crt" \
    --resolve auth.twake.local:443:127.0.0.1 -c "$work/cookies" -b "$work/cookies" -H 'Accept: text/html' "$@"
}
form_value() { sed -n "s/.*name=\"$1\" value=\"\([^\"]*\)\".*/\1/p" "$work/form.html" | head -n 1; }

verifier="$(openssl rand -hex 32)"
challenge="$(printf '%s' "$verifier" | openssl dgst -sha256 -binary | openssl base64 -A | tr '+/' '-_' | tr -d =)"
authorize="$issuer/oauth2/authorize?response_type=code&client_id=$client&redirect_uri=$redirect"
authorize+="&scope=openid+profile+email+offline_access&state=$(openssl rand -hex 8)&nonce=$(openssl rand -hex 8)"
authorize+="&code_challenge=$challenge&code_challenge_method=S256"

auth_curl -o "$work/form.html" "$authorize" || die "Unable to open the LemonLDAP login page."
token="$(form_value token)"
url="$(form_value url)"
[[ -n "$token" && -n "$url" ]] || die "The LemonLDAP login page has no form."
location="$(auth_curl -o /dev/null -w '%{redirect_url}' --data-urlencode "url=$url" --data-urlencode "token=$token" \
  --data-urlencode skin=bootstrap --data-urlencode user=user1 --data-urlencode password=user1 "$authorize")"
[[ "$location" == "$redirect"* ]] || die "LemonLDAP did not redirect back to the app."
code="$(sed -n 's/.*[?&]code=\([^&#]*\).*/\1/p' <<< "$location")"
[[ -n "$code" ]] || die "LemonLDAP returned no authorization code."

printf 'grant_type=authorization_code&client_id=%s&redirect_uri=%s&code=%s&code_verifier=%s' \
  "$client" "$redirect" "$code" "$verifier" |
  auth_curl --data-binary @- "$issuer/oauth2/token" |
  jq -ce 'if .id_token and .access_token and .refresh_token and .expires_in
    then {id_token, access_token, refresh_token, expires_in: (.expires_in | tonumber)}
    else error("token endpoint error: \(.error // "missing token")") end' ||
  die "The token endpoint returned no tokens."
