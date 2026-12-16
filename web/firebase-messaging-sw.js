// Firebase Cloud Messaging Service Worker — FleaMarket Riobamba (Web Push)
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: "AIzaSyAlA4zzx1TDlKYcbgK0xR1o6di1SD6pD4Q",
  authDomain: "fleamarket-riobamba.firebaseapp.com",
  projectId: "fleamarket-riobamba",
  storageBucket: "fleamarket-riobamba.firebasestorage.app",
  messagingSenderId: "927864167361",
  appId: "1:927864167361:web:2145d9bc3b209509fbad40",
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const title = payload.notification?.title || payload.data?.title || 'FleaMarket Riobamba';
  const body = payload.notification?.body || payload.data?.body || 'Tienes una nueva actualización.';

  self.registration.showNotification(title, {
    body,
    icon: '/icons/Icon-192.png',
    badge: '/icons/Icon-192.png',
    data: payload.data || {},
  });
});
