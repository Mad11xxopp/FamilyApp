importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyDWszGoVRsyHrNxOBa2hlKD5cyEGM5Xrb8',
  authDomain: 'family-hub-f926d.firebaseapp.com',
  projectId: 'family-hub-f926d',
  storageBucket: 'family-hub-f926d.firebasestorage.app',
  messagingSenderId: '432596197248',
  appId: '1:432596197248:web:73c30a0a003f8bd6bd2b65',
  measurementId: 'G-7MTS6BNC80',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const title =
    payload.notification?.title ||
    payload.data?.title ||
    'Family Hub';
  const options = {
    body: payload.notification?.body || payload.data?.body || '',
    icon: '/icons/Icon-192.png',
    badge: '/icons/Icon-192.png',
    data: payload.data || {},
  };

  self.registration.showNotification(title, options);
});
