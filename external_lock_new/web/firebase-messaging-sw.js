importScripts('https://www.gstatic.com/firebasejs/10.7.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.7.1/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyB-dwvA38ZjAXtJRyaw6o78K4Wip8rEbY8',
  authDomain: 'external-lock-sukofi.firebaseapp.com',
  projectId: 'external-lock-sukofi',
  storageBucket: 'external-lock-sukofi.firebasestorage.app',
  messagingSenderId: '833501727311',
  appId: '1:833501727311:web:14a9b049b7e0acb6c2f83a',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const { title, body } = payload.notification ?? {};
  self.registration.showNotification(title ?? 'ExternalLock', {
    body: body ?? '',
    icon: '/icons/Icon-192.png',
  });
});
