# Pinned to a patched release. Bump deliberately; do not use a floating tag.
# 8.4.29 (2026-12-17) fixes 15 CVEs over 8.4.28, incl. the mod_php Criticals
# CVE-2026-150630/151113 (SRE-7613). Dependabot's weekly docker rule
# (.github/dependabot.yml) proposes the next patch release.
FROM php:8.4.29-apache

# use docker-php-extension-installer for automatically get the right packages installed
ADD --chmod=0755 https://github.com/mlocati/docker-php-extension-installer/releases/latest/download/install-php-extensions /usr/local/bin/

# Install extensions and cleanup in a single layer to reduce image size
RUN install-php-extensions iconv gd pdo pdo_mysql pdo_pgsql pgsql \
    && rm -f /usr/src/php.tar.xz /usr/src/php.tar.xz.asc \
    && apt-get autoremove -y \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

COPY docker/librespeed-php.ini ${PHP_INI_DIR}/conf.d/99-librespeed.ini
COPY docker/speedtest-php.ini ${PHP_INI_DIR}/conf.d/99-speedtest.ini
# SRE-6671: hide the Apache version banner (Server header + error-page footer).
# zz- sorts after Debian's security.conf, so these directives win.
COPY docker/apache-hardening.conf /etc/apache2/conf-enabled/zz-hardening.conf


# Prepare files and folders
RUN mkdir -p /speedtest/

# Copy sources
COPY backend/ /speedtest/backend


COPY results/*.php /speedtest/results/
COPY results/*.ttf /speedtest/results/

COPY *.js /speedtest/
COPY index.html /speedtest/
COPY settings.json /speedtest/
COPY server-list.json /speedtest/
COPY stability.html /speedtest/
COPY favicon.ico /speedtest/
COPY manifest.webmanifest /speedtest/
COPY images/ /speedtest/images/

COPY docker/servers.json /servers.json

COPY logo.png /speedtest/

COPY docker/entrypoint.sh /

# Prepare default environment variables
ENV TITLE=LibreSpeed
ENV MODE=standalone
# SRE-6218: the literal value PASSWORD disables results/stats.php (see the
# guard in stats.php). Upstream's default 'password' left the stats page,
# which lists every test with candidate IP/ISP/UA, open behind a guessable
# password. Set PASSWORD (letters/digits only) at deploy time to enable it.
# Never set it to an empty string: stats.php would then accept an empty login.
ENV PASSWORD=PASSWORD
ENV TELEMETRY=true
ENV ENABLE_ID_OBFUSCATION=false
ENV REDACT_IP_ADDRESSES=false
ENV WEBPORT=80

# https://httpd.apache.org/docs/2.4/stopping.html#gracefulstop
STOPSIGNAL SIGWINCH

# Add labels for better metadata
LABEL org.opencontainers.image.title="LibreSpeed"
LABEL org.opencontainers.image.description="A Free and Open Source speed test that you can host on your server(s)"
LABEL org.opencontainers.image.vendor="LibreSpeed"
LABEL org.opencontainers.image.url="https://github.com/librespeed/speedtest"
LABEL org.opencontainers.image.source="https://github.com/librespeed/speedtest"
LABEL org.opencontainers.image.documentation="https://github.com/librespeed/speedtest/blob/master/doc_docker.md"
LABEL org.opencontainers.image.licenses="LGPL-3.0-or-later"

# Add health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:${WEBPORT}/ || exit 1

# Final touches
EXPOSE ${WEBPORT}
CMD ["bash", "/entrypoint.sh"]
