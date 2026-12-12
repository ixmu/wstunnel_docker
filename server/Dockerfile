ARG WSTUNNEL_VERSION=v11.1.0
FROM ghcr.io/erebe/wstunnel:${WSTUNNEL_VERSION}

ARG WSTUNNEL_VERSION

LABEL org.opencontainers.image.title="wstunnel-server" \
      org.opencontainers.image.description="wstunnel server with restriction-based authorization" \
      org.opencontainers.image.source="https://github.com/erebe/wstunnel" \
      org.opencontainers.image.version="${WSTUNNEL_VERSION}"

USER root
COPY wstunnel-server-entrypoint.sh /usr/local/bin/wstunnel-server-entrypoint
RUN chmod 0755 /usr/local/bin/wstunnel-server-entrypoint

USER app
ENTRYPOINT ["/usr/bin/dumb-init", "--", "/usr/local/bin/wstunnel-server-entrypoint"]
