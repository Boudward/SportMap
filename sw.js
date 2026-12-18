/* INVENTAIRE DES SITES – version 1.15.0 – service worker : application installable, fichiers de l'interface servis même avec un réseau faible */
const C="inventaire-sites-v1-15-0",FILES=["index.html","app.js","style.css","config.js","manifest.webmanifest","favicon.png","logo.png","logo.svg","icon-180.png","icon-192.png","icon-512.png","lib/supabase.min.js","lib/leaflet/leaflet.js","lib/leaflet/leaflet.css"];
self.addEventListener("install",e=>{e.waitUntil(caches.open(C).then(c=>Promise.all(FILES.map(f=>c.add(f).catch(()=>{})))).then(()=>self.skipWaiting()))});
self.addEventListener("activate",e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==C).map(x=>caches.delete(x)))).then(()=>self.clients.claim()))});
self.addEventListener("fetch",e=>{const q=e.request,u=new URL(q.url);
 if(q.method!=="GET"||u.origin!==location.origin)return;
 if(!FILES.some(x=>u.pathname.endsWith("/"+x))&&!u.pathname.endsWith("/"))return;
 e.respondWith((async()=>{const c=await caches.open(C);
  try{const r=await Promise.race([fetch(q),new Promise((_,j)=>setTimeout(()=>j(new Error("lent")),4000))]);if(r&&r.ok)c.put(u.pathname,r.clone());return r}
  catch(_){const m=await c.match(u.pathname,{ignoreSearch:true})||await c.match(q,{ignoreSearch:true})||await c.match("index.html");if(m)return m;return Response.error()}})())});
