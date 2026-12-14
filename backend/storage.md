# Storage: bucket `docs` (private)

Created on the Development branch with the Nestcore MCP:

```js
await nestcore.storage.createBucket({ projectSlug: '<your-project-slug>', bucketName: 'docs', public: false });
// -> { name: 'docs', public: false }
```

Or in Studio: **Storage → New bucket → docs**, leave **Public bucket** unchecked.

Why private: in a private bucket a signed-in user can list and download **only the files they uploaded**
(files uploaded with a user's access token are owned by that user). The anon key alone gets `403`.
Nothing in this bucket has a public URL.

The app uploads to `docs/user-<uid>/<filename>`.
