ARG WSTUNNEL_VERSION=latest
FROM ghcr.io/erebe/wstunnel:${WSTUNNEL_VERSION}

ARG WSTUNNEL_VERSION

LABEL org.opencontainers.image.title="wstunnel" \
      org.opencontainers.image.description="Single wstunnel container for client or server mode" \
      org.opencontainers.image.source="https://github.com/ixmu/wstunnel_docker" \
      org.opencontainers.image.version="${WSTUNNEL_VERSION}"

USER root
COPY scripts/wstunnel-client-entrypoint.sh /usr/local/bin/wstunnel-client-entrypoint
COPY server/wstunnel-server-entrypoint.sh /usr/local/bin/wstunnel-server-entrypoint
COPY scripts/wstunnel-container-entrypoint.sh /usr/local/bin/wstunnel-container-entrypoint
RUN chmod 0755 \
    /usr/local/bin/wstunnel-client-entrypoint \
    /usr/local/bin/wstunnel-server-entrypoint \
    /usr/local/bin/wstunnel-container-entrypoint

USER app
ENTRYPOINT ["/usr/bin/dumb-init", "--", "/usr/local/bin/wstunnel-container-entrypoint"]
