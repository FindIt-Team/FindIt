import { generateKeyPair, exportJWK, SignJWT, createLocalJWKSet } from 'npm:jose@6.1.3';
import { createPhotoHandler, photoExtension, firebaseUid, type PhotoDependencies } from './index.ts';

function equal(actual: unknown, expected: unknown) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) throw new Error(`Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
}
const png = Uint8Array.from(atob('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a/8sAAAAASUVORK5CYII='), c => c.charCodeAt(0));
const path = `a/one/${'1'.repeat(64)}.png`;
function setup(overrides: Partial<PhotoDependencies> = {}) {
  const uploaded: string[] = [], removed: string[] = [];
  const handler = createPhotoHandler({
    verify: token => token === 'valid-a' ? Promise.resolve('a') : Promise.reject(new Error('bad session')),
    item: () => Promise.resolve({ authorId: 'a', status: 'OPEN', imagePath: path }),
    list: () => Promise.resolve([]),
    upload: p => { uploaded.push(p); return Promise.resolve(); },
    sign: () => Promise.resolve('https://storage.example/signed'),
    remove: p => { removed.push(p); return Promise.resolve(); },
    ...overrides,
  });
  const call = (method: string, query: string, token: string | null = 'valid-a', bytes?: Uint8Array, mime = 'image/png') => handler(new Request(`https://example.com/item-photos?${query}`, {
    method, headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), 'Content-Type': mime }, body: bytes ? new Uint8Array(bytes).buffer : undefined,
  }));
  return { call, uploaded, removed };
}
Deno.test('no authentication / forged or unverified token never reaches storage', async () => {
  const s = setup();
  for (const token of [null, 'forged', 'unverified']) equal((await s.call('POST','itemId=one',token,png)).status,401);
  equal(s.uploaded, []);
});
Deno.test('own open item upload is content-addressed and idempotent', async () => {
  const s = setup();
  const response = await s.call('POST','itemId=one','valid-a',png);
  equal(response.status,200);
  const first = await response.json();
  if (!/^a\/one\/[a-f0-9]{64}\.png$/.test(first.path)) throw new Error('Invalid immutable path');
  const retry = setup({ list: prefix => Promise.resolve(prefix === 'a/one' ? [first.path.split('/')[2]] : ['one']) });
  equal((await retry.call('POST','itemId=one','valid-a',png)).status,200);
  equal(retry.uploaded, []);
});
Deno.test('new post may upload, other owner and completed post may not', async () => {
  equal((await setup({ item: () => Promise.resolve(null) }).call('POST','itemId=new','valid-a',png)).status,200);
  for (const item of [{authorId:'b',status:'OPEN',imagePath:null},{authorId:'a',status:'COMPLETED',imagePath:null}]) {
    const s = setup({ item: () => Promise.resolve(item) });
    equal((await s.call('POST','itemId=one','valid-a',png)).status,403);
    equal(s.uploaded,[]);
  }
});
Deno.test('oversized body / MIME mismatch / SVG / path traversal are rejected', async () => {
  const s = setup();
  const atLimit = new Uint8Array(5242880); atLimit.set(png);
  equal((await s.call('POST','itemId=one','valid-a',atLimit)).status,200);
  const aboveLimit = new Uint8Array(5242881); aboveLimit.set(png);
  equal((await s.call('POST','itemId=one','valid-a',aboveLimit)).status,413);
  equal((await s.call('POST','itemId=one','valid-a',png,'image/jpeg')).status,415);
  equal((await s.call('POST','itemId=one','valid-a',new TextEncoder().encode('<svg/>'))).status,415);
  equal((await s.call('GET','path=../../secret')).status,400);
  equal((await s.call('POST','itemId=../one','valid-a',png)).status,400);
  const huge = png.slice(); new DataView(huge.buffer).setUint32(16,100000);
  equal(photoExtension(huge), null);
});
Deno.test('read signs only the published photo; stale/deleted photo has no URL', async () => {
  const s = setup();
  equal((await s.call('GET',`path=${path}`)).status,200);
  equal((await s.call('GET',`path=${path.replace('1','2')}`)).status,404);
  equal((await setup({item: () => Promise.resolve(null)}).call('GET',`path=${path}`)).status,404);
});
Deno.test('foreign deletion and current-photo deletion denied; unused own photo can be removed', async () => {
  const s = setup();
  equal((await s.call('DELETE',`path=b/one/${'1'.repeat(64)}.png`)).status,403);
  equal((await s.call('DELETE',`path=${path}`)).status,409);
  equal(s.removed,[]);
  const deleted = setup({item: () => Promise.resolve(null)});
  equal((await deleted.call('DELETE',`path=${path}`)).status,200);
  equal(deleted.removed,[path]);
});
Deno.test('quota and upstream failure fail closed', async () => {
  const quota = setup({list: () => Promise.resolve(['1.png','2.png','3.png'])});
  equal((await quota.call('POST','itemId=one','valid-a',png)).status,429);
  const failed = setup({item: () => Promise.reject(new Error('network'))});
  equal((await failed.call('POST','itemId=one','valid-a',png)).status,503);
  equal(failed.uploaded,[]);
});

Deno.test('Firebase verifier requires RS256 signature, exact project/issuer, expiry and verified email', async () => {
  const {publicKey,privateKey} = await generateKeyPair('RS256');
  const jwk = await exportJWK(publicKey);
  const keys = createLocalJWKSet({keys:[{...jwk,kid:'fixture',alg:'RS256'}]});
  const now = Math.floor(Date.now()/1000);
  const claims = {sub:'a',email_verified:true,iss:'https://securetoken.google.com/findit-340bc',aud:'findit-340bc',exp:now+300,iat:now,auth_time:now};
  const token = (overrides: Record<string,unknown> = {}) => new SignJWT({...claims,...overrides}).setProtectedHeader({alg:'RS256',kid:'fixture'}).sign(privateKey);
  equal(await firebaseUid(await token(),keys),'a');
  for (const overrides of [{email_verified:false},{iss:'https://securetoken.google.com/other'},{aud:'other'},{exp:now-100},{exp:undefined},{auth_time:undefined},{iat:now+3600}]) {
    let denied = false;
    try { await firebaseUid(await token(overrides),keys); } catch { denied = true; }
    equal(denied,true);
  }
  const valid = await token();
  let denied = false;
  try { await firebaseUid(valid.slice(0,-12)+'AAAAAAAAAAAA',keys); } catch { denied = true; }
  equal(denied,true);
});
