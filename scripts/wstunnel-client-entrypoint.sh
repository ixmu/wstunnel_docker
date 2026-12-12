#!/bin/sh
set -eu

fail() {
    printf 'wstunnel-client: %s\n' "$*" >&2
    exit 1
}

is_true() {
    case "$1" in
        1|true|TRUE|True|yes|YES|Yes|on|ON|On) return 0 ;;
        0|false|FALSE|False|no|NO|No|off|OFF|Off) return 1 ;;
        *) fail "$2 must be a boolean (true/false)" ;;
    esac
}

server="${WSTUNNEL_SERVER:-}"
[ -n "$server" ] || fail "WSTUNNEL_SERVER is required (for example wss://tunnel.example.com)"

set -- client

if [ -n "${WSTUNNEL_PATH_PREFIX:-}" ]; then
    set -- "$@" -P "$WSTUNNEL_PATH_PREFIX"
fi

if is_true "${WSTUNNEL_TLS_VERIFY_CERTIFICATE:-true}" WSTUNNEL_TLS_VERIFY_CERTIFICATE; then
    set -- "$@" --tls-verify-certificate
fi

if [ -n "${WSTUNNEL_HTTP_UPGRADE_CREDENTIALS:-}" ]; then
    set -- "$@" --http-upgrade-credentials "$WSTUNNEL_HTTP_UPGRADE_CREDENTIALS"
fi

if [ -n "${WSTUNNEL_TLS_SNI_OVERRIDE:-}" ]; then
    set -- "$@" --tls-sni-override "$WSTUNNEL_TLS_SNI_OVERRIDE"
fi

if [ -n "${WSTUNNEL_WEBSOCKET_PING_FREQUENCY:-}" ]; then
    set -- "$@" --websocket-ping-frequency "$WSTUNNEL_WEBSOCKET_PING_FREQUENCY"
fi

if is_true "${WSTUNNEL_DNS_RESOLVER_PREFER_IPV4:-false}" WSTUNNEL_DNS_RESOLVER_PREFER_IPV4; then
    set -- "$@" --dns-resolver-prefer-ipv4
fi

if [ -n "${WSTUNNEL_TLS_CERTIFICATE:-}" ]; then
    set -- "$@" --tls-certificate "$WSTUNNEL_TLS_CERTIFICATE"
fi

if [ -n "${WSTUNNEL_TLS_PRIVATE_KEY:-}" ]; then
    set -- "$@" --tls-private-key "$WSTUNNEL_TLS_PRIVATE_KEY"
fi

forward_count="${WSTUNNEL_FORWARD_COUNT:-6}"
case "$forward_count" in
    ''|*[!0-9]*) fail "WSTUNNEL_FORWARD_COUNT must be a positive integer" ;;
esac

i=1
while [ "$i" -le "$forward_count" ]; do
    var="WSTUNNEL_FORWARD_$i"
    eval "forward=\${$var-}"
    if [ -n "$forward" ]; then
        set -- "$@" -L "$forward"
    fi
    i=$((i + 1))
done

if [ "$#" -eq 1 ]; then
    fail "at least one WSTUNNEL_FORWARD_<N> value is required"
fi

set -- "$@" "$server"
exec "${WSTUNNEL_BIN:-/home/app/wstunnel}" "$@"
