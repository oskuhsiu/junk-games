import assert from 'node:assert/strict'
import * as THREE from 'three'

const attributeWidths = {
  position: [3], normal: [3], tangent: [4], color: [3, 4],
  uv: [2], uv1: [2], uv2: [2], uv3: [2],
}
const nodeTypes = new Set([THREE.Mesh, THREE.Group, THREE.Object3D, THREE.Scene])

function checkMesh(mesh, gltf) {
  const name = mesh.name || 'Unnamed mesh'
  const geometry = mesh.geometry
  assert(geometry?.isBufferGeometry, `${name} requires BufferGeometry.`)
  assert(Object.keys(geometry.morphAttributes).length === 0, `${name} has unsupported morph targets.`)
  const position = geometry.getAttribute('position')
  assert(position && Number.isSafeInteger(position.count) && position.count > 0, `${name} requires nonempty positions.`)
  for (const [key, attr] of Object.entries(geometry.attributes)) {
    assert(attributeWidths[key]?.includes(attr.itemSize), `${name} has an unsupported ${key} attribute or component count.`)
    assert(attr.count === position.count, `${name} has mismatched ${key} and position counts.`)
    const normalizedInteger = (key.startsWith('uv') || key === 'color') && attr.normalized &&
      (attr.array instanceof Uint8Array || attr.array instanceof Uint16Array)
    assert(attr.array instanceof Float32Array || normalizedInteger, `${name} needs float32 ${key} data or normalized unsigned UVs/colors.`)
    assert(attr.array.every(Number.isFinite), `${name} has nonfinite ${key} data.`)
  }
  const index = geometry.index
  const count = index ? index.count : position.count
  assert(Number.isSafeInteger(count) && count > 0 && count % 3 === 0, `${name} requires complete, nonempty triangles.`)
  if (index) {
    const unsigned = index.array instanceof Uint8Array || index.array instanceof Uint16Array || index.array instanceof Uint32Array
    assert(unsigned && index.isBufferAttribute && !index.normalized && index.itemSize === 1, `${name} requires unsigned integer indices.`)
    assert(index.array.every(i => i < position.count), `${name} has an out-of-range vertex index.`)
  }
  assert(geometry.drawRange.start === 0 && geometry.drawRange.count >= count, `${name} has a partial draw range.`)
  const materials = Array.isArray(mesh.material) ? mesh.material : [mesh.material]
  if (Array.isArray(mesh.material)) {
    let next = 0
    for (const group of [...geometry.groups].sort((a, b) => a.start - b.start)) {
      assert(group.start === next && group.count > 0 && group.count % 3 === 0, `${name} has incomplete or overlapping material groups.`)
      assert(Number.isInteger(group.materialIndex) && materials[group.materialIndex], `${name} has an invalid group material index.`)
      next += group.count
    }
    assert(next === count, `${name} material groups must cover every triangle once.`)
  }
  for (const material of materials) {
    assert(material?.isMaterial && material.visible && !material.wireframe, `${name} requires visible, filled mesh materials.`)
    if (gltf) {
      assert(material.isMeshBasicMaterial || material.isMeshStandardMaterial, `${name} requires a basic, standard or physical material.`)
      assert(!Object.values(material).some(value => value?.isTexture), `${name} has a texture. Use untextured materials for GLB/glTF.`)
      assert(material.side !== THREE.BackSide, `${name} uses BackSide. Reverse the faces or use DoubleSide.`)
      assert(!geometry.hasAttribute('color') || material.vertexColors, `${name} has vertex colors disabled on its material.`)
    }
  }
  if (materials.some(material => material.flatShading)) {
    assert(materials.every(material => material.flatShading || material.isMeshBasicMaterial), `${name} mixes flat and smooth shading. Split the mesh or bake its normals.`)
    mesh.geometry = index ? geometry.toNonIndexed() : geometry.clone()
    mesh.geometry.computeVertexNormals()
  }
  return count / 3
}

function prepareClips(root, visible, gltf) {
  return root.animations.map((source, i) => {
    assert(source instanceof THREE.AnimationClip && source.tracks.length > 0, 'root.animations requires nonempty Three.js AnimationClips.')
    const clip = source.clone()
    clip.name ||= `clip_${i}`
    if (!gltf) return clip
    assert(clip.blendMode === THREE.NormalAnimationBlendMode, `Additive clip ${clip.name} cannot be stored in glTF.`)
    const channels = new Set()
    for (const track of clip.tracks) {
      const binding = THREE.PropertyBinding.parseTrackName(track.name)
      const target = THREE.PropertyBinding.findNode(root, binding.nodeName)
      const prop = binding.propertyName
      assert(visible.has(target), `Animation target for ${track.name} is missing or hidden.`)
      assert(['position', 'quaternion', 'scale'].includes(prop) && !binding.objectName && binding.propertyIndex === undefined, `Unsupported animation track ${track.name}.`)
      const channel = `${target.id}.${prop}`
      assert(!channels.has(channel), `Clip ${clip.name} targets ${track.name} more than once.`)
      channels.add(channel)
      const width = prop === 'quaternion' ? 4 : 3
      const expectedTrack = prop === 'quaternion' ? THREE.QuaternionKeyframeTrack : THREE.VectorKeyframeTrack
      assert(track instanceof expectedTrack && track.getValueSize() === width && track.values.every(Number.isFinite), `Invalid keyframe values for ${track.name}.`)
      assert(track.times.length > 0 && track.times.every((t, n) => Number.isFinite(t) && t >= 0 && (n === 0 || t > track.times[n - 1])), `Invalid keyframe times for ${track.name}.`)
      assert([THREE.InterpolateLinear, THREE.InterpolateDiscrete].includes(track.getInterpolation()), `Use linear or stepped keys for ${track.name}.`)
      if (prop === 'quaternion') {
        const rotation = new THREE.Quaternion()
        for (let n = 0; n < track.values.length; n += 4) {
          assert(Math.abs(rotation.fromArray(track.values, n).lengthSq() - 1) < 1e-4, `Use unit quaternion keys for ${track.name}.`)
        }
      }
      assert(prop !== 'position' || target.pivot === null || target.pivot.lengthSq() === 0,
        `Animate a named parent Group's position for ${track.name} when the target has an offset pivot.`)
    }
    return clip
  })
}

export function inspectModel(root, gltf) {
  assert(root instanceof THREE.Object3D && root.parent === null, 'Return a detached Three.js Object3D root.')
  if (root.isScene) {
    assert(!root.background && !root.environment && !root.fog && !root.overrideMaterial, 'Use a model scene without render-environment settings.')
    const group = new THREE.Group().copy(root, false)
    group.uuid = root.uuid
    for (const child of [...root.children]) group.add(child)
    root = group
  }
  const meshes = []
  const visible = new Set()
  const bounds = new THREE.Box3()
  const point = new THREE.Vector3()
  let vertices = 0
  let triangles = 0
  root.updateMatrixWorld(true)
  root.traverseVisible(node => {
    const name = node.name || node.type
    assert(nodeTypes.has(node.constructor), `${name} is an unsupported node type: ${node.constructor.name}.`)
    assert(node.matrixAutoUpdate && node.matrixWorldAutoUpdate, `${name} uses a manual matrix. Author position, quaternion and scale instead.`)
    assert(node.matrix.elements.every(Number.isFinite) && node.matrixWorld.elements.every(Number.isFinite), `${name} has a nonfinite transform.`)
    assert(Math.abs(node.quaternion.lengthSq() - 1) < 1e-4, `${name} requires a unit quaternion.`)
    assert(node === root || node.animations.length === 0, `Attach clips on ${name} to root.animations.`)
    visible.add(node)
    if (!node.isMesh) return
    triangles += checkMesh(node, gltf)
    const position = node.geometry.getAttribute('position')
    vertices += position.count
    for (let i = 0; i < position.count; i++) {
      point.fromBufferAttribute(position, i).applyMatrix4(node.matrixWorld)
      bounds.expandByPoint(point)
    }
    meshes.push(node)
  })
  assert(meshes.length > 0, 'Model has no visible triangle meshes.')
  const size = bounds.getSize(new THREE.Vector3()).toArray()
  const min = bounds.min.toArray()
  const max = bounds.max.toArray()
  assert([...min, ...max, ...size].every(n => Number.isFinite(Math.fround(n))), 'Model has nonfinite world-space bounds.')
  const clips = prepareClips(root, visible, gltf)
  const stats = { meshes: meshes.length, vertices, triangles, bounds: { min, max, size } }
  return { root, meshes, clips, stats }
}
