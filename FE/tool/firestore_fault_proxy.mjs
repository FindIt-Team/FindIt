import http from 'node:http';
import http2 from 'node:http2';

// Test-only loopback relay. Never log/store credentials, headers, or bodies.
// The only upstream is the normal Firestore endpoint with verified TLS.
if (process.env.FINDIT_FIRESTORE_FAULT_PROXY !== '1') {
  throw new Error('Set FINDIT_FIRESTORE_FAULT_PROXY=1 to run this test helper.');
}
let offline = false;
const sessions = new Set();
const upstreams = new Map();
const proxy = http2.createServer();
proxy.on('session', (session) => {
  sessions.add(session);
  session.on('error', () => {});
  session.on('close', () => {
    sessions.delete(session);
    upstreams.get(session)?.destroy();
    upstreams.delete(session);
  });
});
proxy.on('stream', (stream, headers) => {
  stream.on('error', () => {});
  if (offline) {
    stream.respond({
      ':status': 200, 'content-type': 'application/grpc',
      'grpc-status': '14', 'grpc-message': 'local test outage',
    }, {endStream: true});
    return;
  }
  if (!headers[':path']?.startsWith('/google.firestore.v1.Firestore/')) {
    stream.respond({':status': 403}, {endStream: true});
    return;
  }
  let upstream = upstreams.get(stream.session);
  if (!upstream || upstream.destroyed || upstream.closed) {
    upstream = http2.connect('https://firestore.googleapis.com');
    upstream.on('error', () => {});
    upstreams.set(stream.session, upstream);
  }
  const request = upstream.request({
    ...headers, ':scheme': 'https', ':authority': 'firestore.googleapis.com',
  });
  let trailers = {};
  request.on('trailers', (value) => {
    trailers = value;
    console.log(`[Firestore fault proxy] rpc=${headers[':path'].split('/').pop()} status=${value['grpc-status']}`);
  });
  request.on('response', (responseHeaders, flags) => {
    if (stream.destroyed) return;
    if (flags & http2.constants.NGHTTP2_FLAG_END_STREAM) {
      stream.respond(responseHeaders, {endStream: true});
    } else {
      stream.respond(responseHeaders, {waitForTrailers: true});
      stream.on('wantTrailers', () => {
        if (!stream.destroyed) stream.sendTrailers(trailers);
      });
      request.pipe(stream);
    }
  });
  request.on('error', () => {
    if (!stream.destroyed) stream.close(http2.constants.NGHTTP2_INTERNAL_ERROR);
  });
  stream.on('close', () => request.close());
  stream.pipe(request);
});
const control = http.createServer((request, response) => {
  if (request.method === 'POST' && ['/offline', '/online'].includes(request.url)) {
    const nextOffline = request.url === '/offline';
    if (nextOffline !== offline) {
      offline = nextOffline;
      for (const session of sessions) session.destroy();
      for (const upstream of upstreams.values()) upstream.destroy();
      upstreams.clear();
    }
    console.log(`[Firestore fault proxy] mode=${offline ? 'unavailable' : 'online'}`);
    response.writeHead(200).end();
  } else if (request.method === 'GET' && request.url === '/status') {
    response.writeHead(200, {'content-type': 'application/json'});
    response.end(JSON.stringify({offline}));
  } else response.writeHead(404).end();
});
proxy.listen(28080, '127.0.0.1', () => {
  console.log('[Firestore fault proxy] loopback gRPC ready on 28080');
});
control.listen(28081, '127.0.0.1', () => {
  console.log('[Firestore fault proxy] loopback control ready on 28081');
});
function shutdown() {
  for (const session of sessions) session.destroy();
  for (const upstream of upstreams.values()) upstream.destroy();
  proxy.close();
  control.close();
}
process.once('SIGINT', shutdown);
process.once('SIGTERM', shutdown);
