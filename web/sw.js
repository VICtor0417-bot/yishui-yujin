// 清理旧版分块 Service Worker：只接管、不拦截任何请求
self.addEventListener('install', function(e){ self.skipWaiting(); });
self.addEventListener('activate', function(e){ e.waitUntil(self.clients.claim()); });
