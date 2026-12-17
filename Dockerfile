# Compiles the authoritative Dart WebSocket + static web server and packages
# the prebuilt Flutter Web assets from server/public for fast, reliable deploys.
FROM dart:stable AS server-builder
WORKDIR /server
COPY server/pubspec.* ./
RUN dart pub get
COPY server/lib ./lib
COPY server/bin ./bin
RUN dart compile exe bin/server.dart -o /server/ludo_server

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=server-builder /server/ludo_server /app/ludo_server
COPY server/public /app/public

ENV PORT=8080
ENV PUBLIC_DIR=/app/public
EXPOSE 8080

CMD ["/app/ludo_server"]
