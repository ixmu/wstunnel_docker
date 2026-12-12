ARG WSTUNNEL_VERSION=v11.1.0
FROM ghcr.io/erebe/wstunnel:${WSTUNNEL_VERSION}

ARG WSTUNNEL_VERSION

LABEL org.opencontainers.image.title="wstunnel-client" \
      org.opencontainers.image.description="wstunnel client with environment-driven forwarding" \
      org.opencontainers.image.source="https://github.com/erebe/wstunnel" \
      org.opencontainers.image.version="${WSTUNNEL_VERSION}"

USER root
COPY scripts/wstunnel-client-entrypoint.sh /usr/local/bin/wstunnel-client-entrypoint
RUN chmod 0755 /usr/local/bin/wstunnel-client-entrypoint

USER app
ENTRYPOINT ["/usr/bin/dumb-init", "--", "/usr/local/bin/wstunnel-client-entrypoint"]
