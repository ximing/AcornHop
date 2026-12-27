import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '../../..');
const etsRoot = path.resolve(__dirname, '../entry/src/main/ets');
const require = createRequire(import.meta.url);
const ts = require(path.join(repoRoot, 'node_modules/typescript'));
const { Server } = require(path.join(repoRoot, 'apps/server/node_modules/socket.io'));

function loadEts(relPath) {
  const fullPath = path.resolve(etsRoot, relPath);
  const source = fs.readFileSync(fullPath, 'utf8');
  const transpiled = ts.transpileModule(source, {
    compilerOptions: {
      module: ts.ModuleKind.CommonJS,
      target: ts.ScriptTarget.ES2022,
      esModuleInterop: true,
    },
    fileName: fullPath,
  });
  const mod = { exports: {} };
  const localRequire = (spec) => {
    const target = path.resolve(path.dirname(fullPath), spec.endsWith('.ets') ? spec : `${spec}.ets`);
    return loadEts(path.relative(etsRoot, target));
  };
  new vm.Script(
    `(function(exports, require, module) {\n${transpiled.outputText}\n})`,
    { filename: fullPath }
  ).runInThisContext()(mod.exports, localRequire, mod);
  return mod.exports;
}

const protocol = loadEts('model/SocketProtocol.ets');

test('SocketProtocol interoperates end-to-end with real Socket.IO v4.8 server', async () => {
  const httpServer = http.createServer();
  const io = new Server(httpServer, { transports: ['websocket'] });

  let registeredDevice = null;
  let receivedHeartbeat = false;

  io.use((socket, next) => {
    if (socket.handshake.auth?.token === 'valid-harmony-jwt') {
      return next();
    }
    return next(new Error('invalid token'));
  });

  io.on('connection', (socket) => {
    socket.on('device:register', (data) => {
      registeredDevice = data;
      socket.emit('transfer:new', {
        session: {
          id: 'sess-harmony-1',
          sourceDeviceId: 'web-1',
          items: [{ id: 'it-1', type: 'text', content: 'Hello from server' }],
        },
      });
    });
    socket.on('device:heartbeat', () => {
      receivedHeartbeat = true;
    });
  });

  await new Promise((resolve) => httpServer.listen(0, '127.0.0.1', resolve));
  const address = httpServer.address();
  const baseUrl = `http://127.0.0.1:${address.port}`;
  const wsUrl = protocol.buildSocketIoWebSocketUrl(baseUrl);

  const receivedTransfer = await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('Timed out waiting for Socket.IO handshake')), 5000);
    const ws = new WebSocket(wsUrl);
    ws.addEventListener('error', (err) => {
      clearTimeout(timer);
      reject(err);
    });
    ws.addEventListener('message', (event) => {
      const pkt = protocol.decodeSocketPacket(String(event.data));
      if (pkt.kind === 'eio_open') {
        ws.send(protocol.encodeSocketConnect('valid-harmony-jwt'));
      } else if (pkt.kind === 'eio_ping') {
        ws.send(protocol.encodeEnginePong());
      } else if (pkt.kind === 'sio_connect') {
        ws.send(
          protocol.encodeSocketEvent('device:register', {
            deviceId: 'harmony-test1',
            deviceName: 'Mate 80 Pro Max',
            deviceType: 'harmony',
          })
        );
        ws.send(protocol.encodeSocketEvent('device:heartbeat'));
      } else if (pkt.kind === 'sio_event' && pkt.eventName === 'transfer:new') {
        clearTimeout(timer);
        ws.close();
        resolve(JSON.parse(pkt.payloadJson));
      }
    });
  });

  assert.equal(registeredDevice.deviceId, 'harmony-test1');
  assert.equal(registeredDevice.deviceType, 'harmony');
  assert.equal(receivedHeartbeat, true);
  assert.equal(receivedTransfer.session.id, 'sess-harmony-1');
  assert.equal(receivedTransfer.session.items[0].content, 'Hello from server');

  await new Promise((resolve) => io.close(resolve));
});
