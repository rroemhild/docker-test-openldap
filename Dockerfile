FROM debian:bookworm-slim

# Configuration Env Variables with defaults
ENV DATA_DIR="/opt/openldap/bootstrap/data"
ENV CONFIG_DIR="/opt/openldap/bootstrap/config"
ENV LDAP_DOMAIN=planetexpress.com
ENV LDAP_ORGANISATION="Planet Express, Inc."
ENV LDAP_BINDDN="cn=admin,dc=planetexpress,dc=com"
ENV LDAP_SECRET=GoodNewsEveryone
ENV LDAP_CA_CERT="/etc/ldap/ssl/fullchain.crt"
ENV LDAP_SSL_KEY="/etc/ldap/ssl/ldap.key"
ENV LDAP_SSL_CERT="/etc/ldap/ssl/ldap.crt"
ENV LDAP_FORCE_STARTTLS="false"

# Install slapd and requirements
RUN apt-get update \
	&& apt-get dist-upgrade -y \
    && DEBIAN_FRONTEND=noninteractive apt-get \
        install -y --no-install-recommends \
            slapd \
            ldap-utils \
            openssl \
            ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir /etc/ldap/ssl /bootstrap

# Run slapd as the non-root user slapd (Debian's openldap account is renamed)
RUN groupmod -n slapd openldap \
    && usermod -l slapd openldap \
    && mkdir -p /run/slapd \
    && chown -R slapd:slapd /etc/ldap/slapd.d /etc/ldap/ssl /var/lib/ldap /run/slapd

# ADD rootfs files
ADD ./rootfs /

VOLUME ["/etc/ldap/slapd.d", "/etc/ldap/ssl", "/var/lib/ldap", "/run/slapd"]

EXPOSE 10389 10636

CMD ["/usr/local/bin/docker-entrypoint.sh"]

# Add a healthcheck script
RUN echo '#!/bin/sh' > /healthcheck.sh && \
    echo 'LDAPTLS_REQCERT=never ldapsearch -H ldap://127.0.0.1:10389 -ZZ -D "${LDAP_BINDDN}" -w "${LDAP_SECRET}" -b "${LDAP_BINDDN#*,}" -s base >/dev/null 2>&1 || exit 1' >> /healthcheck.sh && \
    chmod +x /healthcheck.sh

USER slapd

HEALTHCHECK CMD /healthcheck.sh
