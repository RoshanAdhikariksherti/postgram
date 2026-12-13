# PRODUCTION DEPLOYMENT GUIDE

## 1. Flutter Client Web Build & Hosting
```bash
# Build optimized Web bundle
flutter build web --release

# Deploy to Firebase Hosting
firebase deploy --only hosting
```

## 2. Flutter Android Production Build
```bash
# Build APK
flutter build apk --release

# Build App Bundle for Google Play Store
flutter build appbundle --release
```

## 3. WebRTC Signaling & SFU Server Deployment (Docker)
Build and run the Node.js signaling service container:
```bash
cd server
docker build -t postgram-signaling .
docker run -d -p 3000:3000 --name postgram-signaling-container postgram-signaling
```
