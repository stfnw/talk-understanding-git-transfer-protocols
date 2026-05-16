FROM debian:stable-slim

RUN apt-get update && \
    apt-get install -y git apache2 apache2-utils && \
    apt-get clean

COPY git.conf /etc/apache2/sites-available/000-default.conf

RUN openssl req -nodes -x509 -newkey rsa:4096 -keyout /etc/ssl/private/mycert.key -out /etc/ssl/certs/mycert.crt -sha256 -days 365 -subj '/C=DE/ST=BW/L=Tuebingen/O=Example/OU=/CN=Demo' && \
    a2enmod ssl && \
    a2enmod cgi && \
    mkdir -p /srv/git && \
    chown -R www-data:www-data /srv/git && \
    chmod -R 755 /srv/git

COPY --chown=www-data:www-data --chmod=755 create-example-repo-with-known-contents.sh /tmp/
USER www-data
RUN cd /srv/git && \
    htpasswd -b -c /srv/git/.htpasswd test test && \
    /tmp/create-example-repo-with-known-contents.sh
USER root

EXPOSE 443

CMD ["apachectl", "-D", "FOREGROUND"]
