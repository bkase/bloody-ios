# bloody with the canvas and a sample app, for Linux on arm64 (also Docker on a Mac with Apple Silicon).
#
#   docker build -t bloody-ios .
#   docker run --rm --init -p 127.0.0.1:8123:8123 bloody-ios
#   docker run --rm --init -p 127.0.0.1:8123:8123 -v "$PWD/My.app:/My.app:ro" bloody-ios serve --listen 0.0.0.0 /My.app
#
# Then open http://localhost:8123/. Whoever reaches the port controls the app, so publish it to 127.0.0.1 only.

FROM ubuntu:24.04 AS build
RUN test "$(uname -m)" = aarch64 || { echo "bloody only runs on arm64" >&2; exit 1; }
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates clang curl git libc6-dev lld \
    && rm -rf /var/lib/apt/lists/*
ARG BLOOD_VERSION=0.0.22
RUN curl -fsSL https://blood-lang.org/install.sh -o /tmp/install.sh && sh /tmp/install.sh --version "$BLOOD_VERSION"
ENV PATH="/root/.blood/bin:${PATH}"
WORKDIR /src
COPY . .
RUN mkdir -p build \
    && blood pkg fetch \
    && blood build bloody.main -o build/bloody --lto thin </dev/null \
    && sh web/build.sh \
    && cp fonts/*-LICENSE.txt build/web/fonts/

# The same system, as the program needs a C library as new as the one it was linked with.
FROM ubuntu:24.04
RUN useradd --system --create-home --uid 10001 bloody
WORKDIR /opt/bloody-ios
COPY --from=build /src/build/bloody /src/LICENSE /src/NOTICE ./
COPY --from=build /src/build/web ./web
COPY --from=build /src/fixtures/swiftui/Tasks/release/Tasks.app ./Tasks.app
# As in scripts/package-release.sh: bloody finds both next to itself, and the fonts are there only once.
RUN ln -s web/fonts fonts && ln -s /opt/bloody-ios/bloody /usr/local/bin/bloody
USER bloody
WORKDIR /home/bloody
EXPOSE 8123
ENTRYPOINT ["bloody"]
CMD ["serve", "--listen", "0.0.0.0", "/opt/bloody-ios/Tasks.app"]
