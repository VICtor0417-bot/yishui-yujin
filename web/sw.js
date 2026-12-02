const SCOPE = self.registration.scope;
self.addEventListener('install', function(e){ self.skipWaiting(); });
self.addEventListener('activate', function(e){ e.waitUntil(self.clients.claim()); });
self.addEventListener('fetch', function(event){
  const url = new URL(event.request.url);
  if (url.pathname.endsWith('/index.pck')) {
    event.respondWith((async function(){
      const p1 = await fetch(new URL('index.pck.part1', SCOPE));
      const p2 = await fetch(new URL('index.pck.part2', SCOPE));
      if (!p1.ok || !p2.ok) throw new Error('pck parts http ' + p1.status + '/' + p2.status);
      const blob = new Blob([await p1.arrayBuffer(), await p2.arrayBuffer()], {type:'application/octet-stream'});
      return new Response(blob, {status:200, headers:{'Content-Type':'application/octet-stream','Content-Length':String(blob.size)}});
    })());
  }
});
