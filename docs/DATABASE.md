# On-device data layout (nothing is uploaded)

Root: the app's private support directory, `docvault/`

```
accounts.json                       [{uid,name,email,createdAt,salt,hash,rSalt,rHash}]  (salted PBKDF2-SHA256 hashes only)
users/{uid}/index.json              [{id,name,originalName,ext,size,storagePath,uploadedAt,modifiedAt}]
users/{uid}/files/{docId}/{name}    the original file, byte-for-byte
users/{uid}/avatar.jpg              profile picture
```
SharedPreferences: `session_uid` (remember login), `theme`.
Each account only ever reads/writes its own `users/{uid}` folder. Files are private to the app (other apps cannot read them);
uninstalling the app or clearing its data deletes everything.
