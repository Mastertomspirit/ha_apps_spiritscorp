FROM ghcr.io/home-assistant/base-debian:trixie-2026.11.1

# Automatically injected by the Home Assistant Builder
ARG BUILD_ARCH
ARG BUILD_VERSION

# renovate: datasource=github-releases depName=grafana/alloy extractVersion=^v(?<version>.*)$
ARG ALLOY_VERSION="1.23.0"

# Explicit assignment to retain environment variables at container runtime
ENV BUILD_ARCH=${BUILD_ARCH}
ENV BUILD_VERSION=${BUILD_VERSION}
ENV ALLOY_VERSION=${ALLOY_VERSION}

# Labels
LABEL \
    network.spiritscorp.alloy.version="${ALLOY_VERSION}" \
    org.opencontainers.image.title="Grafana Alloy" \
    org.opencontainers.image.description="Grafana Alloy telemetry collector for forwarding metrics, journald logs, and OTLP traces from Home Assistant." \
    org.opencontainers.image.licenses="GPL-3.0-or-later" \
    org.opencontainers.image.version="${BUILD_VERSION}" \
    org.opencontainers.image.source="https://github.com/Mastertomspirit/ha_apps_spiritscorp" \
    org.opencontainers.image.documentation="https://github.com/Mastertomspirit/ha_apps_spiritscorp/blob/main/alloy/DOCS.md" \
    org.opencontainers.image.authors="mastertomspirit <thespirit@spiritscorp.network>"

# Install runtime dependencies, download official Grafana Alloy release binary, and verify SHA-256
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        nginx \
        libsystemd0 \
        unzip && \
    case "${BUILD_ARCH}" in \
        "amd64")   ALLOY_ARCH="amd64" ;; \
        "aarch64") ALLOY_ARCH="arm64" ;; \
        *) echo "Unsupported architecture for Grafana Alloy: ${BUILD_ARCH}. Supported: aarch64, amd64"; exit 1 ;; \
    esac && \
    echo "Downloading Grafana Alloy v${ALLOY_VERSION} (${ALLOY_ARCH})..." && \
    curl -sSL -f "https://github.com/grafana/alloy/releases/download/v${ALLOY_VERSION}/alloy-linux-${ALLOY_ARCH}.zip" -o /tmp/alloy.zip && \
    echo "Verifying SHA-256 checksum..." && \
    EXPECTED_SHA=$(curl -sSL -f "https://github.com/grafana/alloy/releases/download/v${ALLOY_VERSION}/SHA256SUMS" | grep -E "[[:space:]](\./)?alloy-linux-${ALLOY_ARCH}\.zip$" | awk '{print $1}' | head -n 1 | tr -d '[:space:]') && \
    ACTUAL_SHA=$(sha256sum /tmp/alloy.zip | awk '{print $1}') && \
    echo "Expected SHA256: ${EXPECTED_SHA}" && \
    echo "Actual SHA256:   ${ACTUAL_SHA}" && \
    if [ -z "${EXPECTED_SHA}" ] || [ "${EXPECTED_SHA}" != "${ACTUAL_SHA}" ]; then \
        echo "ERROR: SHA256 checksum verification failed!"; \
        exit 1; \
    fi && \
    echo "SUCCESS: SHA256 checksum verified." && \
    unzip -p /tmp/alloy.zip 'alloy*' > /usr/local/bin/alloy && \
    chmod +x /usr/local/bin/alloy && \
    rm -f /tmp/alloy.zip && \
    rm -rf /var/lib/apt/lists/*

COPY rootfs/ /

RUN chmod a+x /run.sh /usr/local/bin/alloy-healthcheck
RUN nginx -t -c /etc/nginx/alloy-ingress.conf
    
EXPOSE 4317 4318

VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD /usr/local/bin/alloy-healthcheck

ENTRYPOINT ["/run.sh"]
