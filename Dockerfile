# Multi-stage build: builds Flutter Web + Dart WebSocket server into one runnable container.
FROM ghcr.io/cirruslabs/flutter:stable AS web-builder
WORKDIR /app
COPY pubspec.* ./
RUN flutter pub get
COPY lib ./lib
COPY web ./web
RUN flutter build web --release

FROM dart:stable AS server-builder
WORKDIR /server
COPY server/pubspec.* ./
RUN dart pub get
COPY server/lib ./lib
COPY server/bin ./bin
RUN dart compile exe bin/server.dart -o /server/ludo_server

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=server-builder /server/ludo_server /app/ludo_server
COPY --from=web-builder /app/build/web /app/public

ENV PORT=8080
ENV PUBLIC_DIR=/app/public
EXPOSE 8080

CMD ["/app/ludo_server"]
