importScripts("https://www.gstatic.com/firebasejs/11.6.0/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/11.6.0/firebase-messaging-compat.js");

firebase.initializeApp({
    apiKey: "AIzaSyD8RBFF3f0GzrY43I7lh2TCMkb1yulnJGg",
    authDomain: "parkspot-mobile.firebaseapp.com",
    projectId: "parkspot-mobile",
    storageBucket: "parkspot-mobile.firebasestorage.app",
    messagingSenderId: "1011751852522",
    appId: "1:1011751852522:web:f10033fac7141f2d99ba93",
    measurementId: "G-D5YJ4P6Z5P"
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
    const title = payload.notification?.title || "ParkSpot";
    const options = {
        body: payload.notification?.body || "Ada pembaruan informasi parkir.",
        icon: "/icons/Icon-192.png",
    };

    self.registration.showNotification(title, options);
});