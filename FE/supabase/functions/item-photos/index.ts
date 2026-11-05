import { createRemoteJWKSet, jwtVerify, type JWTVerifyGetKey } from 'npm:jose@6.1.3';

const FIREBASE_PROJECT = 'findit-340bc';
const BUCKET = 'findit-item-photos';
const MAX_BYTES = 5 * 1024 * 1024;
const part = /^[A-Za-z0-9_-]{1,128}$/;
const pathPattern = /^[A-Za-z0-9_-]{1,128}\/[A-Za-z0-9_-]{1,128}\/[a-f0-9]{64}\.(jpg|png)$/;
const jwks = createRemoteJWKSet(new URL('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'));
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, content-type', 'Access-Control-Allow-Methods': 'GET, POST, DELETE, OPTIONS', 'Cache-Control': 'no-store' };

class RequestError extends Error {
  constructor(public status: number, message: string) { super(message); }
}
type RecordData = { authorId: string; status: string; imagePath: string | null };
export interface PhotoDependencies {
  verify(token: string): Promise<string>;
  item(id: string, token: string): Promise<RecordData | null>;
  list(prefix: string, limit: number): Promise<string[]>;
  upload(path: string, bytes: Uint8Array, mime: string): Promise<void>;
  sign(path: string): Promise<string>;
  remove(path: string): Promise<void>;
}

// Only allow bounded JPEG/PNG dimensions. Do not accept SVG/HTML or trust the filename.
export function photoExtension(bytes: Uint8Array): 'jpg' | 'png' | null {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const allowed = (w: number, h: number) => w > 0 && h > 0 && w <= 2048 && h <= 2048;
  if (bytes.length >= 33 && [137,80,78,71,13,10,26,10].every((v,i) => bytes[i] === v)
      && bytes[12] === 73 && bytes[13] === 72 && bytes[14] === 68 && bytes[15] === 82) {
    return allowed(view.getUint32(16), view.getUint32(20)) ? 'png' : null;
  }
  if (bytes.length < 4 || bytes[0] !== 255 || bytes[1] !== 216 || bytes.at(-2) !== 255 || bytes.at(-1) !== 217) return null;
  let offset = 2;
  while (offset + 4 <= bytes.length) {
    if (bytes[offset++] !== 255) return null;
    while (bytes[offset] === 255) offset++;
    const marker = bytes[offset++];
    if (marker === 218 || marker === 217) break;
    const length = view.getUint16(offset);
    if (length < 2 || offset + length > bytes.length) return null;
    if ([192,193,194,195,197,198,199,201,202,203,205,206,207].includes(marker)) {
      return length >= 8 && allowed(view.getUint16(offset + 5), view.getUint16(offset + 3)) ? 'jpg' : null;
    }
    offset += length;
  }
  return null;
}

async function boundedBody(request: Request): Promise<Uint8Array> {
  if (Number(request.headers.get('content-length')) > MAX_BYTES) throw new RequestError(413, 'Photo too large');
  if (!request.body) throw new RequestError(400, 'Missing photo');
  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.length;
      if (size > MAX_BYTES) { await reader.cancel(); throw new RequestError(413, 'Photo too large'); }
      chunks.push(value);
    }
  } finally { reader.releaseLock(); }
  const bytes = new Uint8Array(size);
  let offset = 0;
  for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.length; }
  return bytes;
}

export function createPhotoHandler(deps: PhotoDependencies) {
  return async (request: Request): Promise<Response> => {
    const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    try {
      if (!['GET','POST','DELETE'].includes(request.method)) throw new RequestError(405, 'Method not allowed');
      const token = request.headers.get('authorization')?.match(/^Bearer (\S+)$/)?.[1];
      if (!token) throw new RequestError(401, 'Authentication required');
      let uid: string;
      try { uid = await deps.verify(token); } catch { throw new RequestError(401, 'Invalid Firebase session'); }
      if (!part.test(uid)) throw new RequestError(403, 'Invalid user');
      const url = new URL(request.url);
      if (request.method === 'POST') {
        const itemId = url.searchParams.get('itemId') ?? '';
        if (!part.test(itemId)) throw new RequestError(400, 'Invalid item');
        const item = await deps.item(itemId, token);
        if (item && (item.authorId !== uid || item.status !== 'OPEN')) throw new RequestError(403, 'Not an editable own item');
        const bytes = await boundedBody(request);
        const ext = photoExtension(bytes);
        if (!ext) throw new RequestError(415, 'JPEG or PNG required, at most 2048 pixels');
        const mime = ext === 'jpg' ? 'image/jpeg' : 'image/png';
        if (request.headers.get('content-type')?.split(';')[0] !== mime) throw new RequestError(415, 'Mismatched image type');
        const hash = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', new Uint8Array(bytes).buffer)), b => b.toString(16).padStart(2,'0')).join('');
        const name = `${hash}.${ext}`;
        const path = `${uid}/${itemId}/${name}`;
        const photos = await deps.list(`${uid}/${itemId}`, 4);
        if (!photos.includes(name)) {
          if (photos.length >= 3) throw new RequestError(429, 'Remove unused photos first');
          const folders = await deps.list(uid, 101);
          if (!folders.includes(itemId) && folders.length >= 100) throw new RequestError(429, 'Photo quota reached');
          await deps.upload(path, bytes, mime);
        }
        return json({ path });
      }
      const path = url.searchParams.get('path') ?? '';
      if (!pathPattern.test(path)) throw new RequestError(400, 'Invalid path');
      const [owner, itemId] = path.split('/');
      if (request.method === 'DELETE' && owner !== uid) throw new RequestError(403, 'Not your photo');
      const item = await deps.item(itemId, token);
      if (request.method === 'GET') {
        // A signed URL is short lived, and is only issued for the currently published photo.
        if (!item || item.authorId !== owner || item.imagePath !== path) throw new RequestError(404, 'Photo unavailable');
        return json({ url: await deps.sign(path) });
      }
      if (item?.imagePath === path) throw new RequestError(409, 'Photo still in use');
      await deps.remove(path);
      return json({ deleted: true });
    } catch (error) {
      if (error instanceof RequestError) return json({ error: error.message }, error.status);
      // Do not expose tokens, storage secrets, or upstream error bodies.
      return json({ error: 'Photo service unavailable' }, 503);
    }
  };
}

export async function firebaseUid(token: string, keys: JWTVerifyGetKey = jwks): Promise<string> {
  const { payload } = await jwtVerify(token, keys, {
    algorithms: ['RS256'], issuer: `https://securetoken.google.com/${FIREBASE_PROJECT}`, audience: FIREBASE_PROJECT,
  });
  const now = Date.now() / 1000;
  if (payload.email_verified !== true || !payload.sub || typeof payload.exp !== 'number'
      || typeof payload.auth_time !== 'number' || payload.auth_time > now + 30
      || typeof payload.iat !== 'number' || payload.iat > now + 30) throw new Error('Unverified user');
  return payload.sub;
}

function productionDependencies(): PhotoDependencies {
  const base = Deno.env.get('SUPABASE_URL')!;
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const headers = { apikey: key, Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' };
  const encoded = (path: string) => path.split('/').map(encodeURIComponent).join('/');
  async function storage(route: string, init: RequestInit = {}) {
    const response = await fetch(`${base}/storage/v1${route}`, { ...init, headers: { ...headers, ...init.headers }, signal: AbortSignal.timeout(15000) });
    if (!response.ok) throw new Error('Storage request failed');
    return response;
  }
  return {
    verify: firebaseUid,
    async item(id, token) {
      const response = await fetch(`https://firestore.googleapis.com/v1/projects/${FIREBASE_PROJECT}/databases/(default)/documents/items/${encodeURIComponent(id)}`, { headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(15000) });
      if (response.status === 404) return null;
      if (!response.ok) throw new RequestError(response.status === 403 ? 403 : 503, 'Item permission check failed');
      const data = (await response.json()).fields;
      return { authorId: data.authorId?.stringValue, status: data.status?.stringValue, imagePath: data.imagePath?.stringValue ?? null };
    },
    async list(prefix, limit) {
      const response = await storage(`/object/list/${BUCKET}`, { method: 'POST', body: JSON.stringify({ prefix, limit, offset: 0, sortBy: { column: 'name', order: 'asc' } }) });
      return (await response.json()).map((entry: {name: string}) => entry.name);
    },
    async upload(path, bytes, mime) {
      const response = await fetch(`${base}/storage/v1/object/${BUCKET}/${encoded(path)}`, { method: 'POST', headers: { ...headers, 'Content-Type': mime, 'x-upsert': 'false' }, body: new Uint8Array(bytes).buffer, signal: AbortSignal.timeout(20000) });
      // Identical content has an identical immutable name; a concurrent retry is safe.
      if (!response.ok && response.status !== 409) {
        const result = await response.json().catch(() => ({}));
        if (result.statusCode !== '409' && result.error !== 'Duplicate') throw new Error('Upload failed');
      }
    },
    async sign(path) {
      const response = await storage(`/object/sign/${BUCKET}/${encoded(path)}`, { method: 'POST', body: JSON.stringify({ expiresIn: 120 }) });
      const data = await response.json();
      return `${base}/storage/v1${data.signedURL}`;
    },
    async remove(path) {
      await storage(`/object/${BUCKET}`, { method: 'DELETE', body: JSON.stringify({ prefixes: [path] }) });
    },
  };
}

if (Deno.env.get('FINDIT_PHOTO_TEST') !== 'true') Deno.serve(createPhotoHandler(productionDependencies()));
