# Ludo Game (Offline + Online Multiplayer)

A cross-platform Flutter Ludo game with offline play vs. bots and real-time **online multiplayer** over WebSockets so friends can play together from any browser, phone, or desktop over the internet.

## Features
- **Offline & Bot Mode**: Play solo against Beginner, Medium, or Hard bots, with configurable rules (Double Dice, Must Capture Before Home, Bonus Roll on Home Entry, Game Speed, and 5 Token Styles).
- **Online Multiplayer Rooms**:
  - **Create Room** to get a 6-character room code and shareable invite link (`?room=CODE`).
  - **Join Room** from a web browser, Android/iOS, or desktop device.
  - **Lobby & Seat Selection**: Claim colors (`Red`, `Green`, `Yellow`, `Blue`), customize token styles, and toggle unoccupied seats between `Bot` or `Off` (for pure 2- or 3-player matches).
  - **Authoritative Server**: Dice rolls, moves, captures, double-dice rules, bots, and turn enforcement run on `server/bin/server.dart`, with automatic reconnection if a player refreshes or briefly drops.

## Running Locally

### 1. Start the multiplayer server
```bash
dart run server/bin/server.dart
```
The server listens on port `8080` (`ws://localhost:8080/ws`, health check at `http://localhost:8080/health`), and automatically serves `build/web` if present.

### 2. Run the Flutter app
In another terminal:
```bash
flutter run -d chrome
```
Or build the web app so the Dart server serves both the website and WebSockets from a single port (`http://localhost:8080`):
```bash
flutter build web --release
dart run server/bin/server.dart
```
Then open `http://localhost:8080` in multiple browser tabs or devices on your network!

## Playing Over the Internet with Friends

### Option A: Deploy to Render, Fly.io, or Railway (Recommended)
This repo includes a [`Dockerfile`](Dockerfile) that compiles the Dart WebSocket server and packages the prebuilt Flutter Web app from `server/public` into a single lightweight container:
1. If you change any Flutter UI under `lib/`, refresh `server/public` before committing:
   ```powershell
   flutter build web --release
   Copy-Item -Path build\web\* -Destination server\public -Recurse -Force
   ```
2. Push this repo to GitHub.
3. Create a new **Web Service** on [Render](https://render.com), [Railway](https://railway.app), or [Fly.io](https://fly.io) using the `Dockerfile`.
4. Open your deployed `https://...` URL, click **Play Online → Create Room**, and send the **Invite** link to your friends. They only need to open the link in Chrome/Safari, type their name, and join!

### Option B: Quick temporary sharing from your PC
Build the web app and start the server (`flutter build web --release && dart run server/bin/server.dart`), then expose port `8080` with a tunnel such as Cloudflare Tunnel (`cloudflared tunnel --url http://localhost:8080`) or ngrok (`ngrok http 8080`) and share the generated `https://` URL.

### Mobile / Desktop pointing at a hosted server
If you build an Android/Windows/macOS app to connect to your deployed server, pass the WebSocket URL at build time or enter it in **Play Online → Server Connection**:
```bash
flutter build apk --dart-define=LUDO_WS_URL=wss://your-app-domain.com/ws
```

## Running Tests
```bash
flutter test
cd server && dart test
```
