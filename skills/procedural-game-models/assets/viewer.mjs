import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { OBJLoader } from 'three/addons/loaders/OBJLoader.js';
import { STLLoader } from 'three/addons/loaders/STLLoader.js';

const status = document.querySelector('#status');

async function loadModel() {
  const response = await fetch('/artifact');
  if (!response.ok) throw new Error(`Could not read the model (HTTP ${response.status}).`);
  const name = decodeURIComponent(response.headers.get('X-Model-Name'));
  document.querySelector('#name').textContent = name;
  document.title = `${name} · Model viewer`;

  const type = response.headers.get('Content-Type');
  if (type === 'model/obj') return new OBJLoader().parse(await response.text());
  const bytes = await response.arrayBuffer();
  if (type === 'model/stl') {
    const geometry = new STLLoader().parse(bytes);
    const colors = geometry.hasAttribute('color');
    const material = new THREE.MeshStandardMaterial({
      color: colors ? 0xffffff : 0xcbd3da,
      vertexColors: colors,
      opacity: colors ? geometry.alpha : 1,
      transparent: colors && geometry.alpha < 1,
      roughness: 0.68,
    });
    return new THREE.Mesh(geometry, material);
  }
  const manager = new THREE.LoadingManager();
  manager.setURLModifier((url) => {
    if (/^(data|blob):/i.test(url)) return url;
    throw new Error('This viewer needs a glTF with embedded buffers and images.');
  });
  const asset = await new GLTFLoader(manager).parseAsync(bytes, '');
  asset.scene.animations = asset.animations;
  return asset.scene;
}

async function showModel() {
  const model = await loadModel();
  const canvas = document.querySelector('canvas');
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
  renderer.toneMapping = THREE.NeutralToneMapping;
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x20262c);
  const room = new RoomEnvironment();
  const pmrem = new THREE.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(room).texture;
  scene.environmentIntensity = 0.7;
  room.dispose();
  pmrem.dispose();
  const key = new THREE.DirectionalLight(0xfff9ef, 1.7);
  key.position.set(3, 5, 4);
  scene.add(model, key, new THREE.HemisphereLight(0xf3f8ff, 0x8b817a, 1.1));

  const camera = new THREE.PerspectiveCamera(36, 1, 0.01, 100);
  const controls = new OrbitControls(camera, canvas);
  controls.enableDamping = true;
  function resize() {
    renderer.setSize(canvas.clientWidth, canvas.clientHeight, false);
    camera.aspect = canvas.clientWidth / canvas.clientHeight;
    camera.updateProjectionMatrix();
  }
  function frameModel() {
    const bounds = new THREE.Box3().setFromObject(model, true);
    const { center, radius } = bounds.getBoundingSphere(new THREE.Sphere());
    if (!(radius > 0 && Number.isFinite(radius))) throw new Error('The model has no measurable geometry.');
    const vertical = THREE.MathUtils.degToRad(camera.fov / 2);
    const horizontal = Math.atan(Math.tan(vertical) * camera.aspect);
    const distance = 1.08 * radius / Math.sin(Math.min(vertical, horizontal));
    camera.near = radius / 800;
    camera.far = distance + radius * 100;
    camera.position.set(1, 0.68, 1.35).setLength(distance).add(center);
    camera.updateProjectionMatrix();
    controls.target.copy(center);
    controls.minDistance = radius * 0.03;
    controls.maxDistance = camera.far - 2 * radius;
    controls.update();
  }
  const mixer = new THREE.AnimationMixer(model);
  if (model.animations.length > 0) {
    const clips = document.querySelector('#clip');
    const play = document.querySelector('#play');
    model.animations.forEach((clip, index) => {
      clips.add(new Option(clip.name || `Clip ${index + 1}`, String(index)));
    });
    function playClip() {
      mixer.stopAllAction();
      mixer.clipAction(model.animations[clips.selectedIndex]).reset().play();
      mixer.update(0);
    }
    playClip();
    clips.onchange = playClip;
    play.onclick = () => {
      mixer.timeScale = mixer.timeScale === 0 ? 1 : 0;
      play.textContent = mixer.timeScale === 0 ? 'Play' : 'Pause';
    };
    document.querySelector('#animation').hidden = false;
  }
  resize();
  new ResizeObserver(resize).observe(canvas);
  frameModel();
  const frame = document.querySelector('#frame');
  frame.onclick = frameModel;
  frame.disabled = false;
  status.hidden = true;

  const timer = new THREE.Timer();
  timer.connect(document);
  renderer.setAnimationLoop(() => {
    timer.update();
    mixer.update(timer.getDelta());
    controls.update();
    renderer.render(scene, camera);
  });
}

showModel().catch((error) => { status.textContent = error.message; });
