# CLOUD FIRESTORE SCHEMA DESIGN

## Collections Overview

### 1. `users` Collection
Doc ID: `uid`
```json
{
  "uid": "string",
  "email": "string",
  "username": "string",
  "displayName": "string",
  "photoUrl": "string?",
  "coverUrl": "string?",
  "bio": "string?",
  "location": "string?",
  "website": "string?",
  "isVerified": "boolean",
  "isPrivate": "boolean",
  "followersCount": "number",
  "followingCount": "number",
  "postsCount": "number",
  "createdAt": "ISO String"
}
```

### 2. `posts` Collection
Doc ID: Auto-generated
```json
{
  "id": "string",
  "authorUid": "string",
  "authorUsername": "string",
  "authorDisplayName": "string",
  "authorPhotoUrl": "string?",
  "authorIsVerified": "boolean",
  "content": "string",
  "mediaUrls": ["string"],
  "videoUrl": "string?",
  "hashtags": ["string"],
  "mentions": ["string"],
  "likesCount": "number",
  "commentsCount": "number",
  "repostsCount": "number",
  "likedByUids": ["string"],
  "createdAt": "ISO String"
}
```

### 3. `conversations/{conversationId}/messages` Collection
Doc ID: Auto-generated
```json
{
  "id": "string",
  "conversationId": "string",
  "senderUid": "string",
  "senderUsername": "string",
  "senderDisplayName": "string",
  "senderPhotoUrl": "string?",
  "content": "string",
  "type": "text | image | video | audio | document | location",
  "mediaUrl": "string?",
  "readByUids": ["string"],
  "createdAt": "ISO String"
}
```

### 4. `stories` Collection
Doc ID: Auto-generated
```json
{
  "id": "string",
  "authorUid": "string",
  "mediaUrl": "string",
  "caption": "string?",
  "viewerUids": ["string"],
  "createdAt": "ISO String",
  "expiresAt": "ISO String"
}
```
