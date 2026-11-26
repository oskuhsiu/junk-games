import { createHash } from 'node:crypto'
import { mkdir, mkdtemp, rename, rm, writeFile } from 'node:fs/promises'
import { dirname, extname, join, resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
import * as THREE from 'three'
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js'
import { OBJExporter } from 'three/addons/exporters/OBJExporter.js'
import { STLExporter } from 'three/addons/exporters/STLExporter.js'
import { inspectModel } from './inspect-model.mjs'

const usage = `Usage: node scripts/model.mjs <recipe.mjs> <out.glb|gltf|obj|stl> [--seed <string>] [--params '<JSON object>'] [--max-triangles <positive integer>]

The recipe runs as trusted local JavaScript. Its default export receives { THREE, random, params } and returns an Object3D or a promise for one.
GLB and glTF retain the hierarchy, materials and root.animations. OBJ and binary STL export world-space geometry in the authored pose.
Success prints a JSON report with per-instance geometry counts and world-space bounds.`

function parseOptions(args) {
  const [recipe, output, ...flags] = args
  if (!recipe || !output || extname(recipe) !== '.mjs') throw new Error(usage)
  const format = extname(output).slice(1).toLowerCase()
  if (!['glb', 'gltf', 'obj', 'stl'].includes(format)) throw new Error('Choose a .glb, .gltf, .obj or .stl output.')
  const options = { recipe, output, format, seed: '0', params: {}, maxTriangles: Infinity }
  for (let i = 0; i < flags.length; i += 2) {
    const key = flags[i]
    const value = flags[i + 1]
    if (value === undefined) throw new Error(`Missing value for ${key}`)
    switch (key) {
      case '--seed':
        options.seed = value
        break
      case '--params':
        options.params = JSON.parse(value)
        if (options.params === null || typeof options.params !== 'object' || Array.isArray(options.params)) {
          throw new Error('--params requires a JSON object.')
        }
        break
      case '--max-triangles':
        if (!/^[1-9]\d*$/.test(value) || !Number.isSafeInteger(Number(value))) {
          throw new Error('--max-triangles requires a positive integer.')
        }
        options.maxTriangles = Number(value)
        break
      default:
        throw new Error(`Unknown option ${key}`)
    }
  }
  return options
}

function seededRandom(seed) {
  let state = createHash('sha256').update(seed).digest().readUInt32LE()
  return () => {
    state = (Math.imul(1664525, state) + 1013904223) >>> 0
    return state / 4294967296
  }
}

class BlobReader {
  async readAsArrayBuffer(blob) {
    this.result = await blob.arrayBuffer()
    this.onloadend()
  }

  async readAsDataURL(blob) {
    const data = Buffer.from(await blob.arrayBuffer())
    this.result = `data:${blob.type};base64,${data.toString('base64')}`
    this.onloadend()
  }
}

function staticGeometry(meshes) {
  const collection = new THREE.Group()
  for (const mesh of meshes) {
    let geometry = mesh.geometry
    if (mesh.matrixWorld.determinant() < 0) {
      const indices = geometry.index
        ? Array.from(geometry.index.array)
        : Array.from({ length: geometry.attributes.position.count }, (_, i) => i)
      for (let i = 0; i < indices.length; i += 3) {
        const second = indices[i + 1]
        indices[i + 1] = indices[i + 2]
        indices[i + 2] = second
      }
      geometry = geometry.clone()
      geometry.setIndex(indices)
    }
    const part = new THREE.Mesh(geometry, null)
    part.name = mesh.name
    part.matrixWorld.copy(mesh.matrixWorld)
    collection.add(part)
  }
  return collection
}

async function encode(format, model) {
  if (format === 'obj' || format === 'stl') {
    const geometry = staticGeometry(model.meshes)
    if (format === 'obj') return new OBJExporter().parse(geometry)
    const stl = new STLExporter().parse(geometry, { binary: true })
    return Buffer.from(stl.buffer, stl.byteOffset, stl.byteLength)
  }
  globalThis.FileReader ??= BlobReader
  const binary = format === 'glb'
  const result = await new GLTFExporter().parseAsync(model.root, { binary, animations: model.clips })
  return binary ? Buffer.from(result) : JSON.stringify(result, null, 2) + '\n'
}

async function save(output, data) {
  const directory = dirname(resolve(output))
  await mkdir(directory, { recursive: true })
  const staging = await mkdtemp(join(directory, '.model-'))
  try {
    const file = join(staging, 'output')
    await writeFile(file, data)
    await rename(file, output)
  } finally {
    await rm(staging, { recursive: true, force: true })
  }
}

async function main(args) {
  if (args.length === 1 && args[0] === '--help') {
    console.log(usage)
    return
  }
  const { recipe, output, format, params, seed, maxTriangles } = parseOptions(args)
  const { default: build } = await import(pathToFileURL(resolve(recipe)).href)
  if (typeof build !== 'function') throw new Error('The recipe must default-export a function.')
  const root = await build({ THREE, random: seededRandom(seed), params })
  const gltf = format === 'glb' || format === 'gltf'
  const model = inspectModel(root, gltf)
  if (model.stats.triangles > maxTriangles) {
    throw new Error(`Model has ${model.stats.triangles} triangles, exceeding --max-triangles ${maxTriangles}.`)
  }
  const data = await encode(format, model)
  await save(output, data)
  const clipNames = model.clips.map(clip => clip.name)
  const report = { output, format, seed, bytes: Buffer.byteLength(data), ...model.stats, animations: gltf ? clipNames : [] }
  if (!gltf && clipNames.length) report.omittedAnimations = clipNames
  console.log(JSON.stringify(report))
}

main(process.argv.slice(2)).catch(error => {
  console.error(error.message ?? String(error))
  process.exitCode = 1
})
