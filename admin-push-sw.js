self.addEventListener('push', event => {
 let data; try { data=event.data.json(); } catch { return; }
 const registration=data.kind==='registration';
 const n=Number(data.online_count);
 if (!registration && (data.kind!=='online'||!Number.isSafeInteger(n)||n<1)) return;
 const body=registration?'Muzikos klasėje užsiregistravo naujas vartotojas.':n===1?'Prie Muzikos klasės prisijungęs 1 vartotojas.':`Prie Muzikos klasės prisijungę ${n} vartotojai.`;
 event.waitUntil(self.registration.showNotification(registration?'Naujas vartotojas!':'Vartotojas prisijungė',{body}));
});
self.addEventListener('notificationclick',event=>{event.notification.close();event.waitUntil(clients.openWindow(new URL('admin.html',self.registration.scope).href));});
