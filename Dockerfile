FROM alpine:3.25 AS netatalk_base

RUN apk add --no-cache db db-utils libgcrypt openssl zlib \
    avahi linux-pam gnu-libiconv libtirpc rpcsvc-proto \
    libintl cups krb5-libs acl shadow bash perl tzdata libldap

FROM netatalk_base AS netatalk_build

RUN apk add --no-cache build-base git flex bison curl xz \
    autoconf automake libtool pkgconfig meson ninja \
    linux-headers file db-dev libgcrypt-dev openssl-dev \
    zlib-dev avahi-dev linux-pam-dev \
    gnu-libiconv-dev rpcsvc-proto-dev libtirpc-dev \
    cups-dev acl-dev krb5-dev openldap-dev

ENV PKG_CONFIG_PATH=/opt/netatalk/lib/pkgconfig
ENV LDFLAGS="-L/opt/netatalk/lib -Wl,-rpath,/opt/netatalk/lib"
ENV CPPFLAGS="-I/opt/netatalk/include -I/usr/include/tirpc"

WORKDIR /usr/src/openslp
RUN git init -q \
    && git fetch --depth 1 https://github.com/openslp-org/openslp.git 1bc8dadd446ffca391422da6e924f1395c7008bc \
    && git checkout --detach FETCH_HEAD \
    && cd openslp && ./autogen.sh \
    && mkdir ../build && cd ../build \
    && ../openslp/configure --enable-slpv2-security --prefix=/opt/netatalk \
    && make -j"$(nproc)" && make install

WORKDIR /usr/src/netatalk-code
RUN curl -fsSL --retry 3 -o netatalk.tar.xz \
        https://github.com/Netatalk/netatalk/releases/download/netatalk-2-4-10/netatalk-2.4.10.tar.xz \
    && echo 'ab83a5e66e4b1c55c962a31811569dc0a994441c24449ce5a3f00497a8e26292  netatalk.tar.xz' | sha256sum -c - \
    && tar -xJf netatalk.tar.xz --strip-components=1

# The 2.x service scripts read afpd.conf and AppleVolumes.default from this prefix.
RUN meson setup build --prefix=/opt/netatalk --buildtype=release \
        -Dwith-pkgconfdir-path=/opt/netatalk/etc/netatalk \
        -Dwith-embedded-ssl=false \
        -Dwith-ddp=true -Dwith-srvloc-path=/opt/netatalk \
        -Dwith-init-style=none -Dwith-shell-check=false \
        -Dwith-cracklib=false -Dwith-tcp-wrappers=false \
    && meson compile -C build && meson install -C build

FROM netatalk_base AS netatalk
# afpd links to the DNS-SD compatibility library. The SLP startup script uses netstat -i.
RUN apk add --no-cache avahi-compat-libdns_sd net-tools
COPY --from=netatalk_build /opt/netatalk /opt/netatalk

COPY ./etc/netatalk /opt/netatalk/etc/netatalk
ENV PATH="/container/scripts:/opt/netatalk/sbin:/opt/netatalk/bin:${PATH}"

RUN touch /var/log/messages \
    && cp /opt/netatalk/etc/pam.d/netatalk /etc/pam.d/netatalk \
    && afpd -V \
    && afppasswd -c

COPY ./scripts /container/scripts
RUN find /container/scripts -type f -exec chmod +x {} \;

CMD [ "/container/scripts/netatalk.sh" ]

HEALTHCHECK --start-period=60s CMD ["/container/scripts/docker-healthcheck.sh"]
ENTRYPOINT ["/container/scripts/entrypoint.sh"]

EXPOSE 201
EXPOSE 201/udp
EXPOSE 202
EXPOSE 202/udp
EXPOSE 204
EXPOSE 204/udp
EXPOSE 206
EXPOSE 206/udp
EXPOSE 427
EXPOSE 427/udp
EXPOSE 548
EXPOSE 548/udp
EXPOSE 1935
EXPOSE 5353/udp
