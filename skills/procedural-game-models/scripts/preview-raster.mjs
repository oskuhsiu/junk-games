import { Box3, Color, Matrix4, Triangle, Vector3 } from 'three';
import { PNG } from 'pngjs';

export const viewDirections = {
  iso: new Vector3(1, 1, 1).normalize(),
  front: new Vector3(0, 0, 1),
  side: new Vector3(1, 0, 0),
  top: new Vector3(0, 1, 0)
};

const light = new Vector3(-0.45, 0.8, 0.55).normalize();
const glyphs = {
  d: ['110', '101', '101', '101', '110'],
  e: ['111', '100', '110', '100', '111'],
  f: ['111', '100', '110', '100', '100'],
  i: ['111', '010', '010', '010', '111'],
  n: ['101', '111', '111', '101', '101'],
  o: ['111', '101', '101', '101', '111'],
  p: ['110', '101', '110', '100', '100'],
  r: ['110', '101', '110', '101', '101'],
  s: ['111', '100', '111', '001', '111'],
  t: ['111', '010', '010', '010', '010']
};

function collectSurfaces(scene) {
  const vertices = new Set();
  const faces = [];
  scene.updateMatrixWorld(true);
  scene.traverseVisible(mesh => {
    if (!mesh.isMesh) return;
    const { geometry } = mesh;
    const positions = geometry.getAttribute('position');
    if (!positions) return;
    const colors = geometry.getAttribute('color');
    const indices = geometry.getIndex();
    const count = indices ? indices.count : positions.count;
    const materials = Array.isArray(mesh.material) ? mesh.material : [mesh.material];
    const groups = Array.isArray(mesh.material) ? geometry.groups : [{ start: 0, count, materialIndex: 0 }];
    const instances = mesh.isInstancedMesh ? mesh.count : 1;
    for (let instance = 0; instance < instances; instance++) {
      const transform = mesh.matrixWorld.clone();
      const instanceTint = new Color(0xffffff);
      if (mesh.isInstancedMesh) {
        const local = new Matrix4();
        mesh.getMatrixAt(instance, local);
        transform.multiply(local);
        if (mesh.instanceColor) mesh.getColorAt(instance, instanceTint);
      }
      const meshVertices = [];
      function vertexAt(corner) {
        const index = indices ? indices.getX(corner) : corner;
        if (meshVertices[index]) return meshVertices[index];
        const world = mesh.getVertexPosition(index, new Vector3()).applyMatrix4(transform);
        if (!Number.isFinite(world.x) || !Number.isFinite(world.y) || !Number.isFinite(world.z)) {
          throw new Error('The model contains a missing or non-finite vertex.');
        }
        const vertex = { world, screen: new Vector3(), color: colors && new Color().fromBufferAttribute(colors, index) };
        meshVertices[index] = vertex;
        return vertex;
      }
      for (const group of groups) {
        const material = materials[group.materialIndex];
        if (!material.visible || material.opacity === 0) continue;
        const tint = material.color.clone().multiply(instanceTint);
        const vertexColors = material.vertexColors && colors !== undefined;
        const start = Math.max(group.start, geometry.drawRange.start);
        const end = Math.min(count, group.start + group.count, geometry.drawRange.start + geometry.drawRange.count);
        for (let i = start; i + 2 < end; i += 3) {
          const a = vertexAt(i), b = vertexAt(i + 1), c = vertexAt(i + 2);
          const normal = Triangle.getNormal(a.world, b.world, c.world, new Vector3());
          if (normal.lengthSq() === 0) continue;
          vertices.add(a).add(b).add(c);
          faces.push({ a, b, c, normal, tint, vertexColors });
        }
      }
    }
  });
  if (!faces.length) throw new Error('The default scene contains no visible, non-degenerate mesh triangles.');
  return { vertices, faces };
}

function frameView(name, vertices) {
  const direction = viewDirections[name];
  const vertical = name === 'top' ? new Vector3(0, 0, -1) : new Vector3(0, 1, 0);
  const right = new Vector3().crossVectors(vertical, direction).normalize();
  const up = new Vector3().crossVectors(direction, right);
  const bounds = new Box3();
  const point = new Vector3();
  for (const { world } of vertices) {
    bounds.expandByPoint(point.set(world.dot(right), world.dot(up), world.dot(direction)));
  }
  return { name, right, up, direction, center: bounds.getCenter(new Vector3()), span: bounds.getSize(new Vector3()) };
}

function drawTriangle(face, direction, width, pixels, depths) {
  const a = face.a.screen, b = face.b.screen, c = face.c.screen;
  const divisor = (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y);
  if (Math.abs(divisor) < 1e-9) return;
  const minX = Math.max(0, Math.ceil(Math.min(a.x, b.x, c.x) - 0.5));
  const maxX = Math.min(width - 1, Math.floor(Math.max(a.x, b.x, c.x) - 0.5));
  const minY = Math.max(0, Math.ceil(Math.min(a.y, b.y, c.y) - 0.5));
  const maxY = Math.min(width - 1, Math.floor(Math.max(a.y, b.y, c.y) - 0.5));
  const facing = face.normal.dot(direction) < 0 ? -1 : 1;
  const brightness = 0.34 + 0.66 * Math.max(0, facing * face.normal.dot(light));
  const tint = face.tint.clone().multiplyScalar(brightness);
  const flat = tint.getHex();
  const sample = new Color();
  const colorA = face.a.color, colorB = face.b.color, colorC = face.c.color;
  for (let y = minY; y <= maxY; y++) {
    for (let x = minX; x <= maxX; x++) {
      const dx = x + 0.5 - c.x, dy = y + 0.5 - c.y;
      const wa = ((b.y - c.y) * dx + (c.x - b.x) * dy) / divisor;
      const wb = ((c.y - a.y) * dx + (a.x - c.x) * dy) / divisor;
      const wc = 1 - wa - wb;
      if (wa < -1e-9 || wb < -1e-9 || wc < -1e-9) continue;
      const depth = wa * a.z + wb * b.z + wc * c.z;
      const at = y * width + x;
      if (depth <= depths[at]) continue;
      depths[at] = depth;
      if (face.vertexColors) {
        sample.setRGB(
          tint.r * (wa * colorA.r + wb * colorB.r + wc * colorC.r),
          tint.g * (wa * colorA.g + wb * colorB.g + wc * colorC.g),
          tint.b * (wa * colorA.b + wb * colorB.b + wc * colorC.b)
        );
        pixels[at] = sample.getHex();
      } else {
        pixels[at] = flat;
      }
    }
  }
}

function copyTile(image, left, top, size, samples, pixels) {
  const width = size * samples;
  const sampleCount = samples * samples;
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      let r = 0, g = 0, b = 0;
      for (let sy = 0; sy < samples; sy++) {
        for (let sx = 0; sx < samples; sx++) {
          const pixel = pixels[(y * samples + sy) * width + x * samples + sx];
          r += pixel >> 16;
          g += (pixel >> 8) & 255;
          b += pixel & 255;
        }
      }
      const offset = ((top + y) * image.width + left + x) * 4;
      image.data[offset] = Math.round(r / sampleCount);
      image.data[offset + 1] = Math.round(g / sampleCount);
      image.data[offset + 2] = Math.round(b / sampleCount);
      image.data[offset + 3] = 255;
    }
  }
}

function labelView(image, name, left, top, scale) {
  for (const letter of name) {
    const rows = glyphs[letter];
    for (let y = 0; y < rows.length * scale; y++) {
      for (let x = 0; x < 3 * scale; x++) {
        if (rows[Math.floor(y / scale)][Math.floor(x / scale)] !== '1') continue;
        image.data.writeUInt32BE(0xced6dfff, ((top + y) * image.width + left + x) * 4);
      }
    }
    left += 4 * scale;
  }
}

export function renderSheet(scene, names, size) {
  const { vertices, faces } = collectSurfaces(scene);
  const views = names.map(name => frameView(name, vertices));
  const columns = names.length === 4 ? 2 : names.length;
  const image = new PNG({ width: size * columns, height: size * Math.ceil(names.length / columns) });
  const margin = Math.max(2, Math.round(size * 0.065));
  const labelScale = Math.max(1, Math.min(4, Math.floor(size / 128)));
  const footer = 5 * labelScale + Math.ceil(margin / 2);
  const scale = Math.min(
    (size - 2 * margin) / Math.max(...views.map(view => view.span.x)),
    (size - 2 * margin - footer) / Math.max(...views.map(view => view.span.y))
  );
  const samples = size <= 512 ? 2 : 1;
  const width = size * samples;
  const pixels = new Uint32Array(width * width);
  const depths = new Float64Array(width * width);
  for (const [index, view] of views.entries()) {
    pixels.fill(0x35414d);
    depths.fill(-Infinity);
    for (const { world, screen } of vertices) {
      screen.set(
        (size / 2 + (world.dot(view.right) - view.center.x) * scale) * samples,
        ((size - footer) / 2 - (world.dot(view.up) - view.center.y) * scale) * samples,
        world.dot(view.direction) - view.center.z
      );
    }
    for (const face of faces) drawTriangle(face, view.direction, width, pixels, depths);
    const left = index % columns * size, top = Math.floor(index / columns) * size;
    copyTile(image, left, top, size, samples, pixels);
    labelView(image, view.name, left + margin, top + size - margin - 5 * labelScale, labelScale);
  }
  return PNG.sync.write(image, { colorType: 2 });
}
