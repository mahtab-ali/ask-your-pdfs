# Collection `docs`

| Setting | Value | Why |
|---|---|---|
| `name` | `docs` | The app searches and cites from it |
| `chunkTokens` | `400` (default; 50–2,000) | One readable passage per chunk |
| `chunkOverlap` | `60` (default) | A sentence cut at a boundary still lands whole in one chunk |
| `userIngest` | `true` | Lets a **signed-in user** add documents that only they can find or delete. Off → `403` |

Creating or changing a collection needs the **service key** or a Studio admin; an app user gets `403`.
The MCP can only list collections, so it was created in Studio:
**Settings → AI → Collections → New collection** → name `docs`, leave 400 / 60, tick
**Let signed-in users add documents** → **Create**.

With the service key (server side only, never in the app):

```js
await client.collections.create({ name: 'docs', userIngest: true }); // chunkTokens 400, chunkOverlap 60 by default
```

Check it (MCP, read-only):

```js
await nestcore.embeddings.listCollections({ projectId: '<your Development branch id>' });
// -> [{ name: 'docs', chunkTokens: 400, chunkOverlap: 60, userIngest: true, documents: 0 }]
```
