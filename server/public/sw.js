const CACHE_NAME = 'ludo-pwa-v14';
const CORE_ASSETS = [
  './',
  './index.html',
  './flutter.js',
  './flutter_bootstrap.js',
  './main.dart.js',
  './manifest.json',
  './voice.js',
  './favicon.png',
  './icons/Icon-192.png',
  './icons/Icon-512.png',
  './icons/Icon-maskable-192.png',
  './icons/Icon-maskable-512.png',
  './assets/AssetManifest.bin.json',
  './assets/FontManifest.json',
  './assets/fonts/MaterialIcons-Regular.otf',
  './assets/assets/avatars/dusk_duelist.png',
  './assets/assets/avatars/ember_striker.png',
  './assets/assets/avatars/storm_rider.png',
  './assets/assets/boards/dragon_flame.png',
  './assets/assets/boards/flame.png',
  './assets/assets/boards/space.png',
  './assets/assets/tokens/back/brawler_back.png',
  './assets/assets/tokens/back/dragon_back.png',
  './assets/assets/tokens/back/headless_back.png',
  './assets/assets/tokens/back/reaper_back.png',
  './assets/assets/tokens/back/robot_back.png',
  './assets/assets/tokens/back/runner_back.png',
  './assets/assets/tokens/back/starfish_back.png',
  './assets/assets/tokens/brawler.png',
  './assets/assets/tokens/dragon.png',
  './assets/assets/tokens/headless.png',
  './assets/assets/tokens/parts/brawler_arm_r.png',
  './assets/assets/tokens/parts/brawler_leg_l.png',
  './assets/assets/tokens/parts/brawler_leg_r.png',
  './assets/assets/tokens/parts/brawler_torso.png',
  './assets/assets/tokens/parts/dragon_body.png',
  './assets/assets/tokens/parts/dragon_wing_l.png',
  './assets/assets/tokens/parts/dragon_wing_r.png',
  './assets/assets/tokens/parts/headless_body.png',
  './assets/assets/tokens/parts/headless_front_legs.png',
  './assets/assets/tokens/parts/headless_hind_legs.png',
  './assets/assets/tokens/parts/reaper_body.png',
  './assets/assets/tokens/parts/reaper_scythe.png',
  './assets/assets/tokens/parts/robot_arm_l.png',
  './assets/assets/tokens/parts/robot_arm_r.png',
  './assets/assets/tokens/parts/robot_leg_l.png',
  './assets/assets/tokens/parts/robot_leg_r.png',
  './assets/assets/tokens/parts/robot_torso.png',
  './assets/assets/tokens/parts/runner_arm_l.png',
  './assets/assets/tokens/parts/runner_arm_r.png',
  './assets/assets/tokens/parts/runner_leg_l.png',
  './assets/assets/tokens/parts/runner_leg_r.png',
  './assets/assets/tokens/parts/runner_torso.png',
  './assets/assets/tokens/parts/starfish_arm_l.png',
  './assets/assets/tokens/parts/starfish_arm_r.png',
  './assets/assets/tokens/parts/starfish_leg_l.png',
  './assets/assets/tokens/parts/starfish_leg_r.png',
  './assets/assets/tokens/parts/starfish_torso.png',
  './assets/assets/tokens/reaper.png',
  './assets/assets/tokens/robot.png',
  './assets/assets/tokens/runner.png',
  './assets/assets/tokens/starfish.png',
  './assets/assets/tokens/ufo.png',
];

const NETWORK_FIRST = new Set([
  '/',
  '/index.html',
  '/flutter.js',
  '/flutter_bootstrap.js',
  '/main.dart.js',
  '/flutter_service_worker.js',
  '/sw.js',
  '/version.json',
  '/manifest.json',
  '/voice.js',
  '/assets/fonts/MaterialIcons-Regular.otf',
]);

self.addEventListener('install', (event) => {
  self.skipWaiting();
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE_NAME);
    await Promise.all(
      CORE_ASSETS.map(async (asset) => {
        try {
          const response = await fetch(asset, { cache: 'reload' });
          if (response && response.ok) {
            await cache.put(asset, response);
          }
        } catch (_) {
          // Best-effort precache; runtime caching fills gaps.
        }
      })
    );
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(
      keys
        .filter((key) => key.startsWith('ludo-pwa-') && key !== CACHE_NAME)
        .map((key) => caches.delete(key))
    );
    await self.clients.claim();
  })());
});

async function networkFirst(request, fallbackUrl) {
  const cache = await caches.open(CACHE_NAME);
  try {
    const network = await fetch(request);
    if (network && network.ok) {
      cache.put(request, network.clone());
    }
    return network;
  } catch (_) {
    const cached = await caches.match(request, { ignoreSearch: true });
    if (cached) return cached;
    if (fallbackUrl) {
      const fallback = await caches.match(fallbackUrl, { ignoreSearch: true });
      if (fallback) return fallback;
    }
    return Response.error();
  }
}

async function cacheFirst(request) {
  const cached = await caches.match(request);
  if (cached) return cached;
  const network = await fetch(request);
  if (network && network.ok) {
    const cache = await caches.open(CACHE_NAME);
    cache.put(request, network.clone());
  }
  return network;
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;
  if (url.pathname === '/ws' || url.pathname === '/health') return;
  if (url.pathname === '/turn-credentials') {
    event.respondWith(fetch(request, { cache: 'no-store' }));
    return;
  }

  if (request.mode === 'navigate') {
    event.respondWith(networkFirst(request, './index.html'));
    return;
  }

  if (NETWORK_FIRST.has(url.pathname)) {
    event.respondWith(networkFirst(request));
    return;
  }

  event.respondWith(cacheFirst(request));
});
