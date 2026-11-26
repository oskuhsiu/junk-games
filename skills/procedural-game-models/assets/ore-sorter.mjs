export default function ({ THREE, random, params }) {
  const width = params.width === undefined ? 1.8 : params.width;
  if (!Number.isFinite(width) || width < 1.4 || width > 2.4) {
    throw new RangeError("width must be a number from 1.4 to 2.4 meters");
  }

  const machine = new THREE.Group();
  machine.name = "OreSorter";
  const half = width / 2;
  const unitBox = new THREE.BoxGeometry();
  const unitDrum = new THREE.CylinderGeometry(1, 1, 1, 12);
  const up = new THREE.Vector3(0, 1, 0);

  function enamel(name, color, metalness = 0.15) {
    const material = new THREE.MeshStandardMaterial({ color, metalness, roughness: 0.65 });
    material.name = name;
    return material;
  }

  const petrol = enamel("DeepPetrol", 0x22565d);
  const teal = enamel("MachineTeal", 0x448a87);
  const orange = enamel("BurntOrange", 0xe18436);
  const ochre = enamel("SafetyOchre", 0xffc250);
  const rubber = enamel("Graphite", 0x25383d, 0);
  const lining = enamel("WearPlate", 0x546774, 0.28);
  const steel = enamel("BareSteel", 0xa9babb, 0.38);
  const red = enamel("StopRed", 0xd95037);
  const minerals = [
    enamel("Malachite", 0x51d4b7, 0.21),
    enamel("Azurite", 0x298eaf, 0.2),
    enamel("CountryRock", 0x657f81, 0.04)
  ];

  function group(parent, name, at) {
    const part = new THREE.Group();
    part.name = name;
    part.position.set(...at);
    parent.add(part);
    return part;
  }

  function mesh(parent, name, geometry, material, at) {
    const part = new THREE.Mesh(geometry, material);
    part.name = name;
    part.position.set(...at);
    parent.add(part);
    return part;
  }

  function block(parent, name, material, size, at) {
    const part = mesh(parent, name, unitBox, material, at);
    part.scale.set(...size);
    return part;
  }

  function brace(parent, name, material, start, end, thickness, depth) {
    const a = new THREE.Vector3(...start);
    const b = new THREE.Vector3(...end);
    const direction = b.clone().sub(a);
    const midpoint = a.addScaledVector(direction, 0.5);
    const part = block(parent, name, material, [thickness, direction.length(), depth], midpoint.toArray());
    part.quaternion.setFromUnitVectors(up, direction.normalize());
  }

  function axle(parent, name, material, radius, length, at) {
    const part = mesh(parent, name, unitDrum, material, at);
    part.scale.set(radius, length, radius);
    part.rotation.z = Math.PI / 2;
  }

  const chassis = group(machine, "Chassis", [0, 0, 0]);
  const legOffset = half - 0.12;
  const hingeY = 1.18;
  const hingeZ = -0.86;
  const springZ = 0.72;
  const springBase = 0.79;
  for (const [side, x] of [["Left", -legOffset], ["Right", legOffset]]) {
    for (const [end, z] of [["Feed", -1.03], ["Discharge", 0.82]]) {
      block(chassis, end + side + "Foot", rubber, [0.23, 0.08, 0.27], [x, 0.04, z]);
      block(chassis, end + side + "Post", petrol, [0.13, 0.65, 0.14], [x, 0.395, z]);
    }
    block(chassis, side + "Rail", teal, [0.16, 0.14, 2.14], [x, 0.72, -0.1]);
    block(chassis, side + "HopperPost", petrol, [0.11, 0.99, 0.12], [x, 1.25, -1.04]);
    brace(chassis, side + "LowerBrace", teal, [x, 0.15, -1.03], [x, 0.67, -0.26], 0.07, 0.08);
    brace(chassis, side + "HingePost", teal, [x, 0.77, -0.69], [x, hingeY, hingeZ], 0.12, 0.14);
  }
  for (const [end, z] of [["Feed", -1.03], ["Discharge", 0.82]]) {
    block(chassis, end + "Crossrail", petrol, [2 * legOffset, 0.14, 0.12], [0, 0.7, z]);
  }
  block(chassis, "SwitchBox", petrol, [0.14, 0.23, 0.27], [half + 0.02, 0.80, -0.29]);
  block(chassis, "SwitchPlate", ochre, [0.016, 0.18, 0.22], [half + 0.097, 0.80, -0.29]);
  axle(chassis, "StopCollar", rubber, 0.058, 0.025, [half + 0.117, 0.80, -0.29]);
  axle(chassis, "StopButton", red, 0.047, 0.032, [half + 0.14, 0.80, -0.29]);

  const chute = group(chassis, "FinesChute", [0, 0.49, 0.19]);
  chute.rotation.z = -0.13;
  block(chute, "FinesBed", lining, [width + 0.19, 0.05, 0.63], [0.23, 0, 0]);
  const hangerBottom = chute.position.y + legOffset * Math.tan(chute.rotation.z) + 0.09 / Math.cos(chute.rotation.z);
  for (const [edge, z] of [["Near", 0.29], ["Far", -0.29]]) {
    block(chute, edge + "ChuteWall", teal, [width + 0.19, 0.13, 0.05], [0.23, 0.04, z]);
    block(chassis, edge + "ChuteHanger", steel, [0.055, 0.72 - hangerBottom, 0.055],
      [legOffset, (0.72 + hangerBottom) / 2, chute.position.z + z]);
  }
  block(chute, "FinesLip", ochre, [0.1, 0.055, 0.63], [half + 0.28, 0.004, 0]);

  const hopper = group(chassis, "FeedHopper", [0, 0, 0]);
  function rim(x, y, back, front) {
    return [[-x, y, back], [-x, y, front], [x, y, front], [x, y, back]];
  }
  function band(name, material, lower, upper) {
    const triangles = [];
    for (let i = 0; i < 4; i++) {
      const j = (i + 1) % 4;
      triangles.push(...lower[i], ...lower[j], ...upper[j], ...lower[i], ...upper[j], ...upper[i]);
    }
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute("position", new THREE.Float32BufferAttribute(triangles, 3));
    geometry.computeVertexNormals();
    mesh(hopper, name, geometry, material, [0, 0, 0]);
  }
  const outlet = rim(half - 0.32, 1.43, -0.99, -0.60);
  const outletInside = rim(half - 0.36, 1.43, -0.95, -0.64);
  const shoulder = rim(half + 0.015, 1.96, -1.38, -0.43);
  const lip = rim(half + 0.015, 2.06, -1.38, -0.43);
  const mouth = rim(half - 0.055, 2.06, -1.31, -0.50);
  band("FlaredShell", orange, outlet, shoulder);
  band("MouthBand", ochre, shoulder, lip);
  band("RolledRim", ochre, lip, mouth);
  band("HopperLiner", lining, mouth, outletInside);
  band("Throat", petrol, outletInside, outlet);
  for (const [side, sign] of [["Left", -1], ["Right", 1]]) {
    brace(hopper, side + "PressRib", ochre,
      [sign * (half - 0.40), 1.46, -0.584], [sign * (half - 0.21), 1.94, -0.424], 0.037, 0.035);
  }
  for (let i = 0; i < 3; i++) {
    const x = (i - 1) * 0.12;
    brace(hopper, "HopperStripe" + (i + 1), rubber,
      [x - 0.041, 1.64, -0.528], [x + 0.041, 1.80, -0.477], 0.052, 0.014);
  }

  const screen = group(machine, "ScreenHinge", [0, hingeY, hingeZ]);
  const restAngle = 0.125;
  screen.rotation.x = restAngle;
  axle(chassis, "HingePin", lining, 0.085, width + 0.23, [0, hingeY, hingeZ]);
  for (const [side, sign] of [["Left", -1], ["Right", 1]]) {
    const x = sign * (half - 0.055);
    block(screen, side + "ScreenWall", orange, [0.11, 0.22, 2.12], [x, 0.05, 0.99]);
    block(screen, side + "WearStrip", ochre, [0.11, 0.035, 2.12], [x, 0.1775, 0.99]);
  }
  for (const [end, z] of [["Feed", 0.28], ["Center", 1.06], ["Discharge", 1.87]]) {
    block(screen, end + "Sill", petrol, [width - 0.12, 0.07, 0.09], [0, -0.036, z]);
  }
  const opening = width - 0.22;
  const barCount = Math.round(opening / 0.14);
  for (let i = 0; i < barCount; i++) {
    const x = ((i + 0.5) / barCount - 0.5) * opening;
    block(screen, "GrizzlyBar" + (i + 1), steel, [0.052, 0.075, 1.47], [x, 0.005, 1.09]);
  }
  block(screen, "FeedApron", lining, [opening, 0.07, 0.53], [0, 0.0075, 0.185]);
  block(screen, "DischargeApron", lining, [opening, 0.07, 0.38], [0, 0.0075, 1.99]);
  block(screen, "NoseGuard", ochre, [width - 0.12, 0.08, 0.07], [0, -0.0125, 2.18]);

  const wheel = group(chassis, "EccentricWheel", [half + 0.125, hingeY, hingeZ]);
  const tire = mesh(wheel, "WheelRim", new THREE.TorusGeometry(0.22, 0.035, 6, 14), petrol, [0, 0, 0]);
  tire.rotation.y = Math.PI / 2;
  for (let i = 0; i < 3; i++) {
    const angle = i * Math.PI / 3;
    block(wheel, "WheelSpoke" + (i + 1), ochre, [0.036, 0.44, 0.041], [0, 0, 0]).rotation.x = angle;
  }
  axle(wheel, "WheelHub", teal, 0.077, 0.085, [0, 0, 0]);
  axle(wheel, "CrankPin", steel, 0.032, 0.055, [0.035, 0.17, 0]);

  const isolators = group(chassis, "FrontIsolators", [0, springBase, springZ]);
  const profile = [
    [0.082, 0], [0.082, 0.10], [0.065, 0.14], [0.085, 0.20], [0.085, 0.31], [0.063, 0.36],
    [0.085, 0.43], [0.085, 0.55], [0.063, 0.61], [0.085, 0.68], [0.085, 0.80], [0.065, 0.85],
    [0.082, 0.90], [0.082, 1]
  ];
  const bellow = new THREE.LatheGeometry(profile.map(([r, y]) => new THREE.Vector2(r, y)), 10);
  bellow.normalizeNormals();
  for (const [side, sign] of [["Left", -1], ["Right", 1]]) {
    mesh(isolators, side + "Damper", bellow, rubber, [sign * (half - 0.082), 0, 0]);
  }

  const stoneGeometry = new THREE.IcosahedronGeometry(1, 0);
  const crystalGeometry = new THREE.ConeGeometry(1, 1, 5);
  const stoneBounds = new THREE.Box3();
  const lanes = [[0, 1, 3], [0, 1, 2, 3], [0, 2, 3], [1, 3], [2]];
  for (const [row, occupied] of lanes.entries()) {
    for (const lane of occupied) {
      const stone = new THREE.Mesh(stoneGeometry, minerals[Math.floor(random() * minerals.length)]);
      stone.name = "Ore" + (row + 1) + "Lane" + (lane + 1);
      const radius = 0.078 + 0.054 * random();
      stone.scale.set(radius * (0.9 + 0.3 * random()), radius * (0.65 + 0.36 * random()), radius * 1.2);
      stone.rotation.set(random() * 1.4, random() * Math.PI, random() * 0.9);
      const x = (lane - 1.5 + (random() - 0.5) * 0.34) * (opening / 4);
      const z = 0.43 + row * 0.34 + (random() - 0.5) * 0.12;
      stone.position.set(x, 0, z);
      stone.position.y = 0.039 - stoneBounds.setFromObject(stone, true).min.y;
      screen.add(stone);
      if (lane === 1 && (row === 1 || row === 3)) {
        for (const tilt of [-1, 1]) {
          const crystal = mesh(screen, stone.name + (tilt < 0 ? "TallCrystal" : "SmallCrystal"),
            crystalGeometry, minerals[tilt < 0 ? 0 : 1], [x + tilt * radius * 0.24, 0.04 + radius * 1.51, z]);
          crystal.scale.set(radius * 0.37, radius * (tilt < 0 ? 1.50 : 1.12), radius * 0.37);
          crystal.rotation.z = -tilt * 0.29;
        }
      }
    }
  }

  const times = [0, 0.2, 0.4, 0.6, 0.8];
  const angles = [restAngle, 0.095, restAngle, 0.155, restAngle];
  const shaft = new THREE.Vector3(1, 0, 0);
  function orientations(radians) {
    return radians.flatMap(angle => new THREE.Quaternion().setFromAxisAngle(shaft, angle).toArray());
  }
  const springHeights = angles.map(angle =>
    hingeY - (springZ - hingeZ) * Math.tan(angle) - 0.06 / Math.cos(angle) - springBase);
  isolators.scale.y = springHeights[0];
  machine.animations = [new THREE.AnimationClip("SiftCycle", 0.8, [
    new THREE.QuaternionKeyframeTrack("ScreenHinge.quaternion", times, orientations(angles)),
    new THREE.QuaternionKeyframeTrack("EccentricWheel.quaternion", times, orientations(times.map(t => t * Math.PI * 2 / 0.8))),
    new THREE.VectorKeyframeTrack("FrontIsolators.scale", times, springHeights.flatMap(h => [1, h, 1]))
  ])];
  return machine;
}
