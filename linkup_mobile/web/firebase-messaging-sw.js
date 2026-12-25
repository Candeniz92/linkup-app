importScripts("https://www.gstatic.com/firebasejs/10.7.0/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/10.7.0/firebase-messaging-compat.js");

// DİKKAT: lib/firebase_options.dart dosyasını aç, "web:" kısmındaki 
// apiKey, authDomain, projectId vb. bilgileri kopyalayıp buraya yapıştır.
const firebaseConfig = {
  apiKey: "AIzaSyA1cIDfBtZiT5RYjEJsUHhLVBlrsQeT0LA",
  authDomain: "linkup-app-e4c8a.firebaseapp.com",
  projectId: "linkup-app-e4c8a",
  storageBucket: "linkup-app-e4c8a.firebasestorage.app",
  messagingSenderId: "740791729741",
  appId: "1:740791729741:web:d49107f2617dd330e7a604"
};

firebase.initializeApp(firebaseConfig);
const messaging = firebase.messaging();

messaging.onBackgroundMessage(function(payload) {
  const notificationTitle = payload.notification.title;
  const notificationOptions = {
    body: payload.notification.body,
  };
  return self.registration.showNotification(notificationTitle, notificationOptions);
});
