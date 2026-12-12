#!/bin/sh
set -eu

fail() {
    printf 'wstunnel-server: %s\n' "$*" >&2
    exit 1
}

listen="${WSTUNNEL_SERVER_LISTEN:-ws://0.0.0.0:55443}"
restrict_config="${WSTUNNEL_RESTRICT_CONFIG:-/etc/wstunnel/restrictions.yaml}"

case "$listen" in
    ws://*|wss://*) ;;
    *) fail "WSTUNNEL_SERVER_LISTEN must start with ws:// or wss://" ;;
esac

[ -r "$restrict_config" ] || fail "restriction config is not readable: $restrict_config"

set -- server

certificate="${WSTUNNEL_SERVER_TLS_CERTIFICATE:-}"
private_key="${WSTUNNEL_SERVER_TLS_PRIVATE_KEY:-}"
if [ -n "$certificate" ] || [ -n "$private_key" ]; then
    [ -n "$certificate" ] || fail "WSTUNNEL_SERVER_TLS_CERTIFICATE is required with WSTUNNEL_SERVER_TLS_PRIVATE_KEY"
    [ -n "$private_key" ] || fail "WSTUNNEL_SERVER_TLS_PRIVATE_KEY is required with WSTUNNEL_SERVER_TLS_CERTIFICATE"
    [ -r "$certificate" ] || fail "TLS certificate is not readable: $certificate"
    [ -r "$private_key" ] || fail "TLS private key is not readable: $private_key"
    set -- "$@" --tls-certificate "$certificate" --tls-private-key "$private_key"
fi

set -- "$@" --restrict-config "$restrict_config" "$listen"
exec "${WSTUNNEL_BIN:-/home/app/wstunnel}" "$@"
