# Stage 1: Build Flutter Web using the official Flutter SDK from GitHub
# (Cirrus Labs deprecated ghcr.io/cirruslabs/flutter images in May 2026).
FROM debian:bookworm-slim AS web-builder
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    unzip \
    xz-utils \
    zip \
    libglu1-mesa \
    && rm -rf /var/lib/apt/lists/*

RUN git clone --depth 1 --branch stable https://github.com/flutter/flutter.git /opt/flutter \
    && git config --global --add safe.directory /opt/flutter
ENV PATH="/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:${PATH}"

RUN flutter --version && flutter config --enable-web --no-analytics

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get
COPY lib ./lib
COPY web ./web
RUN flutter build web --release --no-wasm-dry-run

# Stage 2: Compile the authoritative Dart WebSocket + static server
FROM dart:stable AS server-builder
WORKDIR /server
COPY server/pubspec.* ./
RUN dart pub get
COPY server/lib ./lib
COPY server/bin ./bin
RUN dart compile exe bin/server.dart -o /server/ludo_server

# Stage 3: Minimal runtime container
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=server-builder /server/ludo_server /app/ludo_server
COPY --from=web-builder /app/build/web /app/public

ENV PORT=8080
ENV PUBLIC_DIR=/app/public
EXPOSE 8080

CMD ["/app/ludo_server"]
