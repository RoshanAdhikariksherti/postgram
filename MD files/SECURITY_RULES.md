# Security Rules Specification

Postgram uses Firebase Authentication and Cloud Firestore for account and app
data. New media uploads go directly to Cloudinary through the shared Flutter
media service. The app does not use the Firebase Storage SDK, and
`firebase.json` does not deploy or start Firebase Storage rules/emulator.

## Firestore Security Rules (`firestore.rules`)

- Validates user authentication (`request.auth != null`).
- Ensures document ownership (`request.auth.uid == resource.data.authorUid` or
  `request.auth.uid == resource.data.senderUid`).
- Protects counters from direct client-side spoofing; trusted Cloud Functions
  and transactions perform supported counter updates.
- Restricts channel publishing to authorized administrators.
- Allows post authors to edit their posts and other users only the permitted
  counter changes.
- Limits conversation messages to conversation participants.
- Limits story mutations to supported viewer and author actions.

`storage.rules` is retained as an unused legacy file. It is not referenced by
the Firebase CLI configuration and is not deployed or emulated.
