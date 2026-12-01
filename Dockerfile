ARG BASE_CONTAINER=adoptopenjdk/openjdk8:latest
FROM $BASE_CONTAINER

LABEL maintainer="Daniel Jeller <djeller@nettek.at>"

USER root

ENV JAVA_TOOL_OPTIONS="-Dfile.encoding=UTF-8"

ARG BACKUP_TRIGGER='0 0 4 * * ?'
ARG CACHE_SIZE=256
ARG COLLECTION_CACHE=256
ARG HTTP_PORT=8181
ARG INIT_MEMORY=256
ARG LUCENE_BUFFER=256
ARG MAIL_DOMAIN
ARG MAIL_FROM_ADDRESS
ARG MAIL_PASSWORD
ARG MAIL_USER
ARG MAX_MEMORY=2048
ARG PASSWORD
ARG PUBLIC_URL
ARG SMTP_AUTH=on
ARG SMTP_PORT=587
ARG SMTP_TLS=on
ARG SMTP_URL

RUN apt-get update && apt-get -yq dist-upgrade &&\
  apt-get install -yq --no-install-recommends \
  ant \
  ca-certificates \
  git \
  lnav \
  msmtp \
  nano \
  sudo \
  unzip \
  vim \
  wget &&\
  rm -rf /var/lib/apt/lists/*

WORKDIR /opt/momca/mom.XRX

COPY . .

RUN test -n "${PUBLIC_URL}" || { echo 'PUBLIC_URL is not set' >&2; exit 1; } &&\
  echo '<?xml version="1.0" encoding="UTF-8"?>' > build.properties.xml &&\
  echo '<XRX>' >> build.properties.xml &&\
  echo '<project-name>mom</project-name>' >> build.properties.xml &&\
  echo '<public-url>'"${PUBLIC_URL}"'</public-url>' >> build.properties.xml &&\
  echo '<password>'"${PASSWORD}"'</password>' >> build.properties.xml &&\
  echo '<deploy>core/**,mom/**</deploy>' >> build.properties.xml &&\
  echo '<exist>' >> build.properties.xml &&\
  echo '<backup-cron-trigger>'"${BACKUP_TRIGGER}"'</backup-cron-trigger>' >> build.properties.xml &&\
  echo '<lucene-buffer>'"${LUCENE_BUFFER}"'</lucene-buffer>' >> build.properties.xml &&\
  echo '<user/>' >> build.properties.xml &&\
  echo '</exist>' >> build.properties.xml &&\
  echo '<jetty>' >> build.properties.xml &&\
  echo '<port>'"${HTTP_PORT}"'</port>' >> build.properties.xml &&\
  echo '</jetty>' >> build.properties.xml &&\
  echo '</XRX>' >> build.properties.xml &&\
  touch jetty.properties &&\
  echo "wrapper.java.initmemory=${INIT_MEMORY}" > wrapper.local.conf &&\
  echo "wrapper.java.maxmemory=${MAX_MEMORY}" >> wrapper.local.conf &&\
  echo "wrapper.java.additional.20=-Dorg.exist.db-connection.cacheSize=${CACHE_SIZE}M" >> wrapper.local.conf &&\
  echo "wrapper.java.additional.21=-Dorg.exist.db-connection.collectionCache=${COLLECTION_CACHE}M" >> wrapper.local.conf

RUN ant install &&\
  ant start &&\
  ant sleep-until-started &&\
  ant initialize-new-database &&\
  ant stop

VOLUME /opt/momca/mom.XRX-data

RUN mkdir -p /opt/momca/mom.XRX-data/export &&\
  mkdir -p /opt/momca/mom.XRX/localhost/webapp/WEB-INF/logs

ENV EXIST_HOME=/opt/momca/mom.XRX/localhost

# msmtp

RUN touch /etc/msmtprc &&\
  echo "defaults" >> /etc/msmtprc &&\
  echo "tls ${SMTP_TLS}" >> /etc/msmtprc &&\
  echo "tls_trust_file /etc/ssl/certs/ca-certificates.crt" >> /etc/msmtprc &&\
  echo "logfile /var/log/msmtp/msmtp.log" >> /etc/msmtprc &&\
  echo "account smtp" >> /etc/msmtprc &&\
  echo "auth ${SMTP_AUTH}" >> /etc/msmtprc &&\
  echo "host ${SMTP_URL}" >> /etc/msmtprc &&\
  echo "port ${SMTP_PORT}" >> /etc/msmtprc &&\
  echo "domain ${MAIL_DOMAIN}" >> /etc/msmtprc &&\
  echo "from ${MAIL_FROM_ADDRESS}" >> /etc/msmtprc &&\
  echo "user ${MAIL_USER}" >> /etc/msmtprc &&\
  echo "password ${MAIL_PASSWORD}" >> /etc/msmtprc &&\
  echo "account default : smtp" >> /etc/msmtprc &&\
  chmod 600 /etc/msmtprc

RUN ln -s /usr/bin/msmtp /usr/sbin/sendmail &&\
  ln -s /usr/bin/msmtp /usr/bin/sendmail &&\
  ln -s /usr/bin/msmtp /usr/lib/sendmail

# Logrotate

RUN mkdir /var/log/msmtp &&\
  touch /var/log/msmtp/msmtp.log &&\
  touch /etc/logrotate.d/msmtp &&\
  echo "/var/log/msmtp/*.log {" >> /etc/logrotate.d/msmtp &&\
  echo "rotate 12" >> /etc/logrotate.d/msmtp &&\
  echo "monthly" >> /etc/logrotate.d/msmtp &&\
  echo "compress" >> /etc/logrotate.d/msmtp &&\
  echo "missingok" >> /etc/logrotate.d/msmtp &&\
  echo "notifempty" >> /etc/logrotate.d/msmtp &&\
  echo "}" >> /etc/logrotate.d/msmtp

# Create entrypoint script

RUN echo '#!/bin/bash' >> /usr/local/bin/docker-entrypoint.sh &&\
  echo 'set -e' >> /usr/local/bin/docker-entrypoint.sh
  

RUN echo 'cd /opt/momca/mom.XRX' >> /usr/local/bin/docker-entrypoint.sh &&\
  echo 'ant start' >> /usr/local/bin/docker-entrypoint.sh &&\
  # echo 'ant sleep-until-started' >> /usr/local/bin/docker-entrypoint.sh &&\
  # echo 'curl -s http://localhost:${HTTP_PORT}/mom/home > /dev/null' >> /usr/local/bin/docker-entrypoint.sh &&\
  # echo 'ant compile-xrx-project' >> /usr/local/bin/docker-entrypoint.sh &&\
  echo 'tail -f ./localhost/webapp/WEB-INF/logs/exist.log -f ./localhost/webapp/WEB-INF/logs/xmlrpc.log -f ./localhost/webapp/WEB-INF/logs/restxq.log -f /var/log/msmtp/msmtp.log' >> /usr/local/bin/docker-entrypoint.sh &&\
  chmod +x /usr/local/bin/docker-entrypoint.sh

EXPOSE ${HTTP_PORT}

HEALTHCHECK --interval=1m --timeout=10s \
  CMD curl -f http://localhost:${HTTP_PORT}/mom/home || exit 1

ENTRYPOINT ["docker-entrypoint.sh"]
