#!/bin/sh
set -eu

api_url="${WSTUNNEL_RELEASE_API:-https://api.github.com/repos/erebe/wstunnel/releases/latest}"
token="${GITHUB_TOKEN:-${GH_TOKEN:-}}"

if [ -n "$token" ]; then
    release_json="$(curl -fsSL --retry 3 --retry-delay 2 \
        -H 'Accept: application/vnd.github+json' \
        -H 'User-Agent: wstunnel-docker-build' \
        -H "Authorization: Bearer $token" \
        "$api_url")"
else
    release_json="$(curl -fsSL --retry 3 --retry-delay 2 \
        -H 'Accept: application/vnd.github+json' \
        -H 'User-Agent: wstunnel-docker-build' \
        "$api_url")"
fi

version="$(printf '%s\n' "$release_json" |
    sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' |
    head -n 1)"

case "$version" in
    v[0-9]*) ;;
    *)
        printf 'Unable to resolve the latest wstunnel release version\n' >&2
        exit 1
        ;;
esac

printf '%s\n' "$version"
