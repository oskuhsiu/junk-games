import { randomUUID } from 'node:crypto';
import { mkdir, readFile, rename, rm, writeFile } from 'node:fs/promises';
import { basename, dirname, extname, join } from 'node:path';
import { parseArgs } from 'node:util';
import { LoadingManager, Mesh, MeshStandardMaterial } from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { OBJLoader } from 'three/addons/loaders/OBJLoader.js';
import { STLLoader } from 'three/addons/loaders/STLLoader.js';
import { renderSheet, viewDirections } from './preview-raster.mjs';

const help = `Usage: node scripts/preview.mjs <input.glb|gltf|obj|stl> <output.png> [options]

  --views iso,front,side,top   Ordered views (default: all four)
  --size 256                  Pixels per square view, 32–2048 (default: 256)
  -h, --help                  Show this help

Four views form a 2×2 sheet. One to three views form a row at a common scale.
Front looks from +Z, side from +X, top from +Y, and iso from +X/+Y/+Z.
The preview shades triangle faces in the default pose using base and vertex
colors. Image maps, external material libraries and alpha blending are omitted.
glTF geometry buffers must be embedded and use uncompressed mesh data.`;

async function loadScene(input) {
  const extension = extname(input).toLowerCase();
  if (!['.glb', '.gltf', '.obj', '.stl'].includes(extension)) {
    throw new Error('Choose a GLB, glTF, OBJ or STL input file.');
  }
  const data = await readFile(input);
  if (extension === '.obj') return new OBJLoader().parse(data.toString('utf8'));
  const source = extension === '.gltf'
    ? data.toString('utf8')
    : data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength);
  if (extension === '.stl') {
    const geometry = new STLLoader().parse(source);
    return new Mesh(geometry, new MeshStandardMaterial({ vertexColors: geometry.hasAttribute('color') }));
  }
  if (extension === '.glb' && (data.length < 12 || data.toString('ascii', 0, 4) !== 'glTF')) {
    throw new Error('The input does not contain a complete GLB header.');
  }

  const manager = new LoadingManager();
  manager.setURLModifier(url => {
    if (!/^data:/i.test(url)) throw new Error('External glTF resources are unsupported. Embed the geometry buffers.');
    return url;
  });
  globalThis.ProgressEvent ??= class ProgressEvent extends Event {
    constructor(type, details) {
      super(type);
      Object.assign(this, details);
    }
  };
  const loader = new GLTFLoader(manager);
  loader.register(parser => ({
    name: 'PreviewBaseColors',
    loadMaterial(index) {
      const definition = parser.json.materials[index];
      const factor = definition.pbrMetallicRoughness?.baseColorFactor ?? [1, 1, 1, 1];
      const material = new MeshStandardMaterial();
      material.color.fromArray(factor);
      if (definition.alphaMode === 'BLEND') material.opacity = factor[3];
      if (definition.alphaMode === 'MASK' && factor[3] < (definition.alphaCutoff ?? 0.5)) material.opacity = 0;
      return Promise.resolve(material);
    }
  }));
  const { scene } = await loader.parseAsync(source, '');
  if (!scene) throw new Error('The glTF has no default scene.');
  return scene;
}

async function main() {
  const { values, positionals } = parseArgs({
    allowPositionals: true,
    options: {
      views: { type: 'string', default: Object.keys(viewDirections).join(',') },
      size: { type: 'string', default: '256' },
      help: { type: 'boolean', short: 'h' }
    }
  });
  if (values.help) return console.log(help);
  if (positionals.length !== 2) throw new Error(help);
  const [input, output] = positionals;
  if (extname(output).toLowerCase() !== '.png') throw new Error('Choose a .png output path.');
  const views = values.views.split(',').map(name => name.trim());
  if (views.some(name => !Object.hasOwn(viewDirections, name)) || new Set(views).size !== views.length) {
    throw new Error('Choose distinct, comma-separated views from iso, front, side and top.');
  }
  const size = Number(values.size);
  if (!/^\d+$/.test(values.size) || !Number.isInteger(size) || size < 32 || size > 2048) {
    throw new Error('View size must be an integer from 32 through 2048 pixels.');
  }
  const image = renderSheet(await loadScene(input), views, size);
  await mkdir(dirname(output), { recursive: true });
  const pending = join(dirname(output), `.${basename(output)}.${randomUUID()}.tmp`);
  try {
    await writeFile(pending, image, { flag: 'wx' });
    await rename(pending, output);
  } finally {
    await rm(pending, { force: true });
  }
  console.log(`Wrote ${output} (${views.join(', ')} at ${size} px per view).`);
}

main().catch(error => {
  console.error(`preview: ${error.message}`);
  process.exitCode = 1;
});
