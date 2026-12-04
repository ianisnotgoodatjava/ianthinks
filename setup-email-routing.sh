#!/usr/bin/env bash
#
# Set up Cloudflare Email Routing for ianthinks.com:
#   Inquiry@ianthinks.com  ->  ianthinks@gmail.com
#
# Safe to run more than once. Each step checks the current state first and
# skips work that is already done, so re-running after you click the
# verification email is the intended way to finish the setup.
#
# Usage:
#   export CF_API_TOKEN='...'      # see TOKEN below
#   ./setup-email-routing.sh
#
# TOKEN -- create at https://dash.cloudflare.com/profile/api-tokens
# ("Create Token" -> "Create Custom Token") with these four permissions:
#
#   Account | Email Routing Addresses | Edit
#   Zone    | Email Routing Rules     | Edit
#   Zone    | Zone Settings           | Edit
#   Zone    | Zone                    | Read
#
# Scope it to the ianthinks.com zone and your account, and nothing else.
# The token is read from the environment and is never written to disk or
# echoed by this script.

set -euo pipefail

DOMAIN="ianthinks.com"
CUSTOM_ADDRESS="Inquiry@ianthinks.com"
DESTINATION="ianthinks@gmail.com"
RULE_NAME="Inquiry to Gmail"

API="https://api.cloudflare.com/client/v4"

# ---------------------------------------------------------------- helpers ----

c_bold=$'\033[1m'; c_green=$'\033[32m'; c_yellow=$'\033[33m'
c_red=$'\033[31m'; c_dim=$'\033[2m'; c_off=$'\033[0m'

step() { printf '\n%s==> %s%s\n' "$c_bold" "$1" "$c_off"; }
ok()   { printf '    %s%s%s\n' "$c_green" "$1" "$c_off"; }
warn() { printf '    %s%s%s\n' "$c_yellow" "$1" "$c_off"; }
err()  { printf '    %s%s%s\n' "$c_red" "$1" "$c_off" >&2; }
dim()  { printf '    %s%s%s\n' "$c_dim" "$1" "$c_off"; }

for tool in curl jq; do
  command -v "$tool" >/dev/null 2>&1 || { err "$tool is required but not installed."; exit 1; }
done

if [[ -z "${CF_API_TOKEN:-}" ]]; then
  err "CF_API_TOKEN is not set."
  err "Create a token (see the comments at the top of this script), then:"
  err "  export CF_API_TOKEN='...'"
  exit 1
fi

# cf <METHOD> <PATH> [JSON_BODY]
# Prints the raw response body. Does not exit on API-level failure -- callers
# inspect .success themselves, because "already exists" is often fine.
cf() {
  local method="$1" path="$2" body="${3:-}"
  local -a args=(
    --silent --show-error
    --request "$method"
    --header "Authorization: Bearer ${CF_API_TOKEN}"
    --header "Content-Type: application/json"
  )
  [[ -n "$body" ]] && args+=(--data "$body")
  curl "${args[@]}" "${API}${path}"
}

# Pull the first error message out of a Cloudflare response.
cf_error() {
  jq -r '(.errors // []) | if length == 0 then "unknown error"
         else map("\(.code // "?"): \(.message // "?")") | join("; ") end' <<<"$1"
}

die_on_failure() {
  local resp="$1" what="$2"
  if [[ "$(jq -r '.success' <<<"$resp")" != "true" ]]; then
    err "$what failed -- $(cf_error "$resp")"
    exit 1
  fi
}

# ------------------------------------------------------- 1. look up zone  ----

step "Looking up $DOMAIN"

# NOTE: the zone-list endpoint was not in the Email Routing docs I checked.
# GET /zones?name=<domain> is the long-standing v4 way to resolve a zone and
# is what the dashboard itself uses. If this step 404s or comes back empty,
# check the token has Zone:Read scoped to this zone.
zone_resp="$(cf GET "/zones?name=${DOMAIN}")"
die_on_failure "$zone_resp" "Zone lookup"

zone_count="$(jq -r '.result | length' <<<"$zone_resp")"
if [[ "$zone_count" -eq 0 ]]; then
  err "No zone named $DOMAIN is visible to this token."
  err "Either the domain is in a different account, or the token is not scoped to it."
  exit 1
fi

ZONE_ID="$(jq -r '.result[0].id' <<<"$zone_resp")"
ACCOUNT_ID="$(jq -r '.result[0].account.id' <<<"$zone_resp")"
ok "zone    $ZONE_ID"
ok "account $ACCOUNT_ID"

# -------------------------------------- 2. check for conflicting MX records --

step "Checking for existing MX records"

mx_resp="$(cf GET "/zones/${ZONE_ID}/dns_records?type=MX")"
if [[ "$(jq -r '.success' <<<"$mx_resp")" == "true" ]]; then
  foreign_mx="$(jq -r '
    [ .result[]
      | select((.content // "") | endswith("mx.cloudflare.net") | not)
      | "\(.name) -> \(.content)" ] | .[]' <<<"$mx_resp")"
  if [[ -n "$foreign_mx" ]]; then
    warn "This zone already has MX records pointing somewhere other than Cloudflare:"
    while IFS= read -r line; do dim "  $line"; done <<<"$foreign_mx"
    warn ""
    warn "Enabling Email Routing makes Cloudflare own this zone's MX records, which"
    warn "will break whatever currently receives mail for $DOMAIN."
    warn ""
    confirm=""
    read -r -p "    Type 'yes' to continue anyway: " confirm || true
    [[ "$confirm" == "yes" ]] || { err "Stopped. Nothing was changed."; exit 1; }
  else
    ok "No conflicting MX records."
  fi
else
  warn "Could not read DNS records -- $(cf_error "$mx_resp")"
  warn "Skipping the conflict check. Add 'Zone | DNS | Read' to the token to enable it."
fi

# ------------------------------------------ 3. add the destination address ---

step "Adding destination address $DESTINATION"

addr_resp="$(cf GET "/accounts/${ACCOUNT_ID}/email/routing/addresses")"
die_on_failure "$addr_resp" "Listing destination addresses"

existing="$(jq -r --arg e "$DESTINATION" \
  '.result[] | select(.email == $e) | .verified // "null"' <<<"$addr_resp")"

if [[ -z "$existing" ]]; then
  create_resp="$(cf POST "/accounts/${ACCOUNT_ID}/email/routing/addresses" \
    "$(jq -nc --arg e "$DESTINATION" '{email: $e}')")"
  if [[ "$(jq -r '.success' <<<"$create_resp")" == "true" ]]; then
    ok "Added. Cloudflare has emailed a verification link to $DESTINATION."
    VERIFIED="no"
  else
    err "Could not add the address -- $(cf_error "$create_resp")"
    exit 1
  fi
elif [[ "$existing" == "null" ]]; then
  warn "Already added, but not yet verified."
  VERIFIED="no"
else
  ok "Already added and verified."
  VERIFIED="yes"
fi

# ----------------------------------------------- 4. enable email routing -----

step "Enabling Email Routing on $DOMAIN"

settings_resp="$(cf GET "/zones/${ZONE_ID}/email/routing")"
already_enabled="$(jq -r '.result.enabled // false' <<<"$settings_resp")"

if [[ "$already_enabled" == "true" ]]; then
  ok "Already enabled."
else
  # POST .../email/routing/dns is the current "Enable Email Routing" call --
  # it adds and locks the MX and SPF records. POST .../email/routing/enable
  # still exists but is deprecated.
  enable_resp="$(cf POST "/zones/${ZONE_ID}/email/routing/dns")"
  if [[ "$(jq -r '.success' <<<"$enable_resp")" == "true" ]]; then
    ok "Enabled. MX and SPF records added and locked."
  else
    err "Could not enable Email Routing -- $(cf_error "$enable_resp")"
    exit 1
  fi
fi

# ------------------------------------------------- 5. create the rule --------

step "Creating the route $CUSTOM_ADDRESS -> $DESTINATION"

# Local parts are matched case-insensitively, and Cloudflare stores them
# lowercased, so an existing "inquiry@" rule is the same rule as "Inquiry@".
rules_resp="$(cf GET "/zones/${ZONE_ID}/email/routing/rules")"
die_on_failure "$rules_resp" "Listing routing rules"

lower_address="$(tr '[:upper:]' '[:lower:]' <<<"$CUSTOM_ADDRESS")"
existing_rule="$(jq -r --arg a "$lower_address" '
  .result[]
  | select([.matchers[]? | select(.field == "to")
            | (.value // "" | ascii_downcase)] | index($a))
  | .tag' <<<"$rules_resp")"

if [[ -n "$existing_rule" ]]; then
  ok "A rule for $lower_address already exists (tag $existing_rule). Leaving it alone."
elif [[ "$VERIFIED" != "yes" ]]; then
  warn "Skipping -- Cloudflare rejects forward rules to an unverified address."
  warn ""
  warn "Open the verification email in $DESTINATION, click the link,"
  warn "then run this script again. Everything above is already done."
  printf '\n%s==> Not finished yet%s\n' "$c_bold" "$c_off"
  dim "One step left: verify the address, then re-run."
  exit 0
else
  rule_body="$(jq -nc \
    --arg to "$CUSTOM_ADDRESS" \
    --arg dest "$DESTINATION" \
    --arg name "$RULE_NAME" \
    '{
       matchers: [{type: "literal", field: "to", value: $to}],
       actions:  [{type: "forward", value: [$dest]}],
       enabled: true,
       name: $name,
       priority: 0
     }')"
  rule_resp="$(cf POST "/zones/${ZONE_ID}/email/routing/rules" "$rule_body")"
  if [[ "$(jq -r '.success' <<<"$rule_resp")" == "true" ]]; then
    ok "Route created."
  else
    err "Could not create the rule -- $(cf_error "$rule_resp")"
    exit 1
  fi
fi

# ------------------------------------------------ 6. show the DNS records ----

step "Email Routing DNS records"

dns_resp="$(cf GET "/zones/${ZONE_ID}/email/routing/dns")"
if [[ "$(jq -r '.success' <<<"$dns_resp")" == "true" ]]; then
  jq -r '.result[]? | "    \(.type)\t\(.name)\t\(.content)\(if .priority then " (priority \(.priority))" else "" end)"' \
    <<<"$dns_resp" | expand -t 8
else
  warn "Could not read them back -- $(cf_error "$dns_resp")"
fi

printf '\n%s==> Done%s\n' "$c_bold" "$c_off"
ok "Mail to $CUSTOM_ADDRESS now forwards to $DESTINATION."
dim "Email Routing is receive-only: replies will come from $DESTINATION"
dim "unless you also set up Gmail's \"Send mail as\" with an SMTP relay."
