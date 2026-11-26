import { open, stat } from 'node:fs/promises';
import { createServer } from 'node:http';
import { basename, extname, resolve } from 'node:path';
import { pipeline } from 'node:stream/promises';

const usage = 'Usage: node scripts/view.mjs <model.glb|gltf|obj|stl> [--port <0-65535>]';
const modelTypes = new Map([
  ['.glb', 'model/gltf-binary'],
  ['.gltf', 'model/gltf+json'],
  ['.obj', 'model/obj'],
  ['.stl', 'model/stl'],
]);

async function main(args) {
  if (args.length === 1 && args[0] === '--help') {
    console.log(usage);
    return;
  }
  const [input, flag, portText] = args;
  if (args.length !== 1 && (args.length !== 3 || flag !== '--port')) throw new Error(usage);
  const port = Number(portText ?? 0);
  if (portText !== undefined && (!/^\d+$/.test(portText) || port > 65535)) {
    throw new Error('Port must be an integer between 0 and 65535.');
  }
  const model = resolve(input);
  const modelType = modelTypes.get(extname(model).toLowerCase());
  if (!modelType) throw new Error('Choose a GLB, glTF, OBJ or STL model.');
  if (!(await stat(model)).isFile()) throw new Error(`Expected a model file at ${model}`);

  const js = 'text/javascript; charset=utf-8';
  const routes = new Map([
    ['/', [new URL('../assets/viewer.html', import.meta.url), 'text/html; charset=utf-8']],
    ['/viewer.mjs', [new URL('../assets/viewer.mjs', import.meta.url), js]],
    ['/artifact', [model, modelType]],
  ]);
  const threeRoot = new URL('../', import.meta.resolve('three'));
  for (const path of [
    'build/three.module.js',
    'build/three.core.js',
    'examples/jsm/controls/OrbitControls.js',
    'examples/jsm/environments/RoomEnvironment.js',
    'examples/jsm/loaders/GLTFLoader.js',
    'examples/jsm/loaders/OBJLoader.js',
    'examples/jsm/loaders/STLLoader.js',
    'examples/jsm/utils/BufferGeometryUtils.js',
    'examples/jsm/utils/SkeletonUtils.js',
  ]) {
    routes.set(`/three/${path}`, [new URL(path, threeRoot), js]);
  }

  const server = createServer(async (request, response) => {
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      response.writeHead(405, { Allow: 'GET, HEAD' }).end();
      return;
    }
    const route = routes.get(request.url);
    if (!route) {
      response.writeHead(404).end();
      return;
    }
    try {
      const [path, type] = route;
      const file = await open(path);
      response.setHeader('Content-Type', type);
      response.setHeader('Cache-Control', 'no-store');
      if (request.url === '/') {
        response.setHeader('Content-Security-Policy', "default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self' blob: data:; img-src blob: data:; base-uri 'none'; frame-ancestors 'none'");
      }
      if (request.url === '/artifact') response.setHeader('X-Model-Name', encodeURIComponent(basename(model)));
      if (request.method === 'HEAD') {
        await file.close();
        response.end();
        return;
      }
      await pipeline(file.createReadStream(), response);
    } catch (error) {
      if (response.headersSent) response.destroy();
      else response.writeHead(error.code === 'ENOENT' ? 404 : 500).end();
    }
  });
  server.on('error', (error) => {
    console.error(error.message);
    process.exitCode = 1;
  });
  server.listen(port, '127.0.0.1', () => {
    console.log(`http://127.0.0.1:${server.address().port}/`);
  });
}

main(process.argv.slice(2)).catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
