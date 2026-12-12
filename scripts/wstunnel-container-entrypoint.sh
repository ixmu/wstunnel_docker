#!/bin/sh
set -eu

case "${WSTUNNEL_MODE:-}" in
    client)
        exec /usr/local/bin/wstunnel-client-entrypoint
        ;;
    server)
        exec /usr/local/bin/wstunnel-server-entrypoint
        ;;
    *)
        printf 'wstunnel: WSTUNNEL_MODE must be client or server\n' >&2
        exit 1
        ;;
esac
