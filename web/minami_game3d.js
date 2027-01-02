// MINAMI RPG lightweight Three.js gameplay runtime.
//
// model-viewer is a viewer, not a game engine: it cannot move a character
// through the scene. This runtime owns the 3D frame loop (rAF), the
// character controller, AABB collision and the third-person follow
// camera. Flutter keeps UI/login/mic/NPC dialogue and only sends the
// joystick vector in; position is read back throttled for minimap/NPC
// proximity. No setState at 60fps.
//
// Mobile/Facebook-webview budget: DPR capped at 1.25, no shadows, no
// MSAA, no post-processing, one scene loaded at a time, full dispose on
// switch, adaptive quality (drop DPR steps only). Slow FPS never kicks
// the player back to 2D; only a real load/context failure reports error.
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const SCENES = {
  kagoshima: {
    // World X/Z span the walkable forecourt maps onto (metres).
    x: [-85, 85], z: [-50, 14], camDist: 27, camHeight: 14,
    // AABB colliders in normalized u/v space (station, AMU, AEON blocks).
    colliders: [
      [0.30, 0.02, 0.72, 0.30], [0.78, 0.05, 0.98, 0.42],
      [0.02, 0.08, 0.20, 0.40], [0.44, 0.62, 0.56, 0.74],
    ],
    npcs: [[0.38, 0.55], [0.58, 0.48], [0.68, 0.66]],
  },
  dazaifu: {
    x: [-170, 170], z: [-32, 52], camDist: 30, camHeight: 15,
    colliders: [
      [0.04, 0.02, 0.24, 0.34], [0.82, 0.02, 0.99, 0.40],
      [0.60, 0.58, 0.78, 0.86], [0.40, 0.06, 0.50, 0.26],
    ],
    npcs: [[0.30, 0.55], [0.52, 0.50], [0.74, 0.45]],
  },
};

let S = null; // active session

function makePerson(shirt, pants) {
  const g = new THREE.Group();
  const mat = (c) => new THREE.MeshLambertMaterial({ color: c });
  const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.85, 1.7, 3, 8), mat(shirt));
  body.position.y = 2.6; g.add(body);
  const head = new THREE.Mesh(new THREE.SphereGeometry(0.78, 12, 10), mat(0xf2c9a0));
  head.position.y = 4.6; g.add(head);
  const hair = new THREE.Mesh(new THREE.SphereGeometry(0.82, 12, 8, 0, Math.PI * 2, 0, 1.5), mat(0x2b2320));
  hair.position.y = 4.72; g.add(hair);
  const legGeo = new THREE.CapsuleGeometry(0.34, 1.5, 3, 6);
  const legL = new THREE.Mesh(legGeo, mat(pants)); legL.position.set(-0.45, 1.05, 0);
  const legR = new THREE.Mesh(legGeo, mat(pants)); legR.position.set(0.45, 1.05, 0);
  const armGeo = new THREE.CapsuleGeometry(0.28, 1.3, 3, 6);
  const armL = new THREE.Mesh(armGeo, mat(shirt)); armL.position.set(-1.15, 2.9, 0);
  const armR = new THREE.Mesh(armGeo, mat(shirt)); armR.position.set(1.15, 2.9, 0);
  g.add(legL, legR, armL, armR);
  g.userData = { legL, legR, armL, armR, body };
  return g;
}


// --- Realistic-but-light environment dressing -------------------------
// Instanced trees/lamps/benches/vending machines, canvas-texture signs
// with real place names, fake blob shadows, warm film colour. A few
// dozen instanced draws total: no realtime shadow maps, FPS-safe on
// weak phones. Backdrop GLTF already carries Nam's real photos; this
// layer adds street furniture so it reads like the real place.
function signTexture(text, bg, fg) {
  const c = document.createElement('canvas'); c.width = 512; c.height = 128;
  const g = c.getContext('2d');
  g.fillStyle = bg; g.fillRect(0, 0, 512, 128);
  g.fillStyle = fg; g.font = 'bold 54px sans-serif';
  g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(text, 256, 66);
  const t = new THREE.CanvasTexture(c); t.anisotropy = 4; return t;
}
function addSign(scene, text, bg, fg, x, y, z, w) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(w, w / 4),
    new THREE.MeshBasicMaterial({ map: signTexture(text, bg, fg) }));
  m.position.set(x, y, z); scene.add(m); return m;
}
function blobShadow(scene, x, z, r) {
  const m = new THREE.Mesh(new THREE.CircleGeometry(r, 20),
    new THREE.MeshBasicMaterial({ color: 0x1c2a1c, transparent: true, opacity: 0.28 }));
  m.rotation.x = -Math.PI / 2; m.position.set(x, 0.06, z); scene.add(m);
}
function dressEnvironment(scene, city, cfg) {
  const X = (u) => cfg.x[0] + u * (cfg.x[1] - cfg.x[0]);
  const Z = (v) => cfg.z[0] + v * (cfg.z[1] - cfg.z[0]);
  const dummy = new THREE.Object3D();
  // Trees (instanced trunk + canopy), lamps, benches.
  const spots = [];
  for (let i = 0; i < 22; i++) {
    const u = 0.04 + (i / 22) * 0.92;
    spots.push([u, i % 2 ? 0.86 : 0.40]);
  }
  const trunk = new THREE.InstancedMesh(
    new THREE.CylinderGeometry(0.28, 0.4, 3.4, 6),
    new THREE.MeshLambertMaterial({ color: 0x5a4230 }), spots.length);
  const canopy = new THREE.InstancedMesh(
    new THREE.SphereGeometry(2.3, 10, 8),
    new THREE.MeshLambertMaterial({ color: city === 'dazaifu' ? 0xd98aa5 : 0x4d7c4f }),
    spots.length);
  const lampPost = new THREE.InstancedMesh(
    new THREE.CylinderGeometry(0.12, 0.12, 5.4, 6),
    new THREE.MeshLambertMaterial({ color: 0x3a3f44 }), 12);
  const lampHead = new THREE.InstancedMesh(
    new THREE.SphereGeometry(0.45, 8, 6),
    new THREE.MeshBasicMaterial({ color: 0xffe9b0 }), 12);
  const bench = new THREE.InstancedMesh(
    new THREE.BoxGeometry(3.2, 0.5, 1.1),
    new THREE.MeshLambertMaterial({ color: 0x8a6844 }), 10);
  spots.forEach(([u, v], i) => {
    dummy.position.set(X(u), 1.7, Z(v)); dummy.rotation.set(0, 0, 0);
    dummy.updateMatrix(); trunk.setMatrixAt(i, dummy.matrix);
    dummy.position.y = 5.2; dummy.updateMatrix();
    canopy.setMatrixAt(i, dummy.matrix);
    blobShadow(scene, X(u), Z(v), 2.6);
  });
  for (let i = 0; i < 12; i++) {
    const u = 0.06 + (i / 12) * 0.88, v = i % 2 ? 0.78 : 0.48;
    dummy.position.set(X(u), 2.7, Z(v)); dummy.updateMatrix();
    lampPost.setMatrixAt(i, dummy.matrix);
    dummy.position.y = 5.6; dummy.updateMatrix();
    lampHead.setMatrixAt(i, dummy.matrix);
  }
  for (let i = 0; i < 10; i++) {
    dummy.position.set(X(0.08 + i * 0.09), 0.55, Z(i % 2 ? 0.82 : 0.44));
    dummy.rotation.set(0, i % 2 ? Math.PI : 0, 0); dummy.updateMatrix();
    bench.setMatrixAt(i, dummy.matrix);
  }
  scene.add(trunk, canopy, lampPost, lampHead, bench);
  // Vending machines (real-life street detail), few boxes.
  const vendMat = new THREE.MeshLambertMaterial({ color: 0xc23b2e });
  const vendMat2 = new THREE.MeshLambertMaterial({ color: 0x2e6fc2 });
  [[0.24, 0.80], [0.62, 0.80], [0.86, 0.46]].forEach(([u, v], i) => {
    const m = new THREE.Mesh(new THREE.BoxGeometry(1.8, 3.4, 1.1),
      i % 2 ? vendMat2 : vendMat);
    m.position.set(X(u), 1.7, Z(v)); scene.add(m);
    blobShadow(scene, X(u), Z(v), 1.6);
  });
  if (city === 'dazaifu') {
    // Two connected zones: 1) 日本経済大学  2) 太宰府天満宮
    addSign(scene, '日本経済大学', '#123a6d', '#ffffff', X(0.16), 9, Z(0.30), 26);
    addSign(scene, '太宰府天満宮', '#7a1f1f', '#ffe9b0', X(0.86), 10, Z(0.30), 26);
    // Vermilion torii gate mid-route.
    const toriiMat = new THREE.MeshLambertMaterial({ color: 0xc23b2e });
    const tx = X(0.52), tz = Z(0.52);
    [-4.2, 4.2].forEach((dx) => {
      const pillar = new THREE.Mesh(
        new THREE.CylinderGeometry(0.55, 0.65, 11, 10), toriiMat);
      pillar.position.set(tx + dx, 5.5, tz); scene.add(pillar);
      blobShadow(scene, tx + dx, tz, 1.4);
    });
    const top = new THREE.Mesh(new THREE.BoxGeometry(13, 1.1, 1.4), toriiMat);
    top.position.set(tx, 11.4, tz); scene.add(top);
    const mid = new THREE.Mesh(new THREE.BoxGeometry(10.5, 0.8, 1.1), toriiMat);
    mid.position.set(tx, 8.6, tz); scene.add(mid);
    // Red arched bridge (taikobashi) toward the main hall.
    const bridgeMat = new THREE.MeshLambertMaterial({ color: 0xb03024 });
    for (let i = 0; i < 7; i++) {
      const seg = new THREE.Mesh(new THREE.BoxGeometry(3.4, 0.5, 5), bridgeMat);
      const t = i / 6;
      seg.position.set(X(0.64) + i * 3.2, 0.8 + Math.sin(t * Math.PI) * 1.8, Z(0.60));
      seg.rotation.z = Math.cos(t * Math.PI) * 0.42;
      scene.add(seg);
    }
  } else {
    addSign(scene, '鹿児島中央駅', '#1c1c1c', '#ffffff', X(0.50), 12, Z(0.26), 30);
    addSign(scene, 'アミュプラザ', '#f4f0e6', '#7a2e35', X(0.86), 10, Z(0.34), 22);
    addSign(scene, '桜島', '#dceef7', '#33506e', X(0.12), 9, Z(0.34), 16);
  }
}

function disposeSession() {
  if (!S) return;
  cancelAnimationFrame(S.raf);
  S.scene.traverse((o) => {
    o.geometry?.dispose();
    const ms = Array.isArray(o.material) ? o.material : [o.material];
    ms.forEach((m) => { m?.map?.dispose(); m?.dispose(); });
  });
  S.renderer.dispose();
  S.renderer.domElement.remove();
  S = null;
}

window.MinamiGame3D = {
  state: { u: 0.5, v: 0.6, fps: 0, moving: false, ready: false, error: '' },

  mount(city, modelUrl, u, v) {
    if (S && S.key === city + '|' + modelUrl) return; // already running
    disposeSession();
    const el = document.getElementById('minami-game3d-host');
    if (!el) { this.state.error = 'no-host'; return; }
    const cfg = SCENES[city] || SCENES.kagoshima;
    this.state = { u, v, fps: 0, moving: false, ready: false, error: '' };
    el.innerHTML = '';

    const renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: 'low-power' });
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.25));
    renderer.shadowMap.enabled = false;
    renderer.toneMapping = THREE.ACESFilmicToneMapping; // warm film look
    renderer.toneMappingExposure = 1.12;
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.domElement.addEventListener('webglcontextlost', (e) => {
      e.preventDefault(); // allow restore instead of dying to 2D
      window.MinamiGame3D.state.error = 'context-lost';
    });
    renderer.domElement.addEventListener('webglcontextrestored', () => {
      window.MinamiGame3D.state.error = '';
    });
    const scene = new THREE.Scene();
    scene.background = new THREE.Color(0xa9cfe8);
    scene.fog = new THREE.Fog(0xcfe4f2, 160, 420);
    const camera = new THREE.PerspectiveCamera(55, 1, 0.5, 900);
    scene.add(new THREE.HemisphereLight(0xffffff, 0x8aa37a, 1.15));
    const sun = new THREE.DirectionalLight(0xfff2dd, 1.6);
    sun.position.set(60, 120, 40); scene.add(sun);

    // Ground + road drawn immediately, before the GLTF arrives, so the
    // player never stares at an empty blue sky while the model loads
    // (or if it fails on a weak phone/Facebook webview).
    const spanX = cfg.x[1] - cfg.x[0], spanZ = cfg.z[1] - cfg.z[0];
    const ground = new THREE.Mesh(
      new THREE.PlaneGeometry(spanX * 1.6, spanZ * 2.2),
      new THREE.MeshLambertMaterial({ color: 0x9db98a }));
    ground.rotation.x = -Math.PI / 2;
    ground.position.set((cfg.x[0] + cfg.x[1]) / 2, -0.05,
                        (cfg.z[0] + cfg.z[1]) / 2);
    scene.add(ground);
    const road = new THREE.Mesh(
      new THREE.PlaneGeometry(spanX * 1.6, spanZ * 0.42),
      new THREE.MeshLambertMaterial({ color: 0x8d8d94 }));
    road.rotation.x = -Math.PI / 2;
    road.position.set((cfg.x[0] + cfg.x[1]) / 2, 0,
                      cfg.z[0] + spanZ * 0.62);
    scene.add(road);

    // Attach the canvas NOW and place the camera behind the player from
    // the first frame; waiting for the GLTF left a blue loading screen.
    renderer.domElement.style.cssText =
      'position:absolute;inset:0;width:100%;height:100%;touch-action:none';
    el.appendChild(renderer.domElement);
    const startX = cfg.x[0] + u * spanX, startZ = cfg.z[0] + v * spanZ;
    camera.position.set(startX, cfg.camHeight, startZ + cfg.camDist);
    camera.lookAt(startX, 4, startZ - 12);
    this.state.ready = true;

    dressEnvironment(scene, city, cfg);
    const player = makePerson(0xe8e2d8, 0x33506e);
    blobShadow(scene, 0, 0, 1.5);
    scene.add(player);
    for (const [nu, nv] of cfg.npcs) {
      const npc = makePerson(0x1e7a5a, 0x444444);
      npc.position.set(
        cfg.x[0] + nu * (cfg.x[1] - cfg.x[0]), 0,
        cfg.z[0] + nv * (cfg.z[1] - cfg.z[0]));
      scene.add(npc);
    }

    S = {
      key: city + '|' + modelUrl,
      cfg, renderer, scene, camera, player, el,
      input: { x: 0, y: 0 }, target: null,
      pos: { u, v }, vel: { u: 0, v: 0 }, heading: Math.PI,
      walkPhase: 0, raf: 0, last: performance.now(),
      frames: 0, fpsTime: performance.now(), slowTime: 0, quality: 0,
    };

    new GLTFLoader().load(modelUrl, (gltf) => {
      if (!S || S.renderer !== renderer) return;
      scene.add(gltf.scene);
    }, undefined, () => {
      // Model failed: keep playing on the ground/road scene instead of
      // bouncing to a blue/blank screen. Only WebGL failure is fatal.
      if (S && S.renderer === renderer) {
        window.MinamiGame3D.state.modelError = 'model-load';
      }
    });

    const collide = (nu, nv) => {
      nu = Math.min(0.985, Math.max(0.015, nu));
      nv = Math.min(0.96, Math.max(0.06, nv));
      for (const [a, b, c, d] of cfg.colliders) {
        if (nu > a && nu < c && nv > b && nv < d) return null;
      }
      return [nu, nv];
    };

    const tick = (now) => {
      if (!S || S.renderer !== renderer) return;
      S.raf = requestAnimationFrame(tick);
      const dt = Math.min(0.05, (now - S.last) / 1000); S.last = now;
      // FPS + adaptive quality.
      S.frames++;
      if (now - S.fpsTime >= 1000) {
        const fps = S.frames * 1000 / (now - S.fpsTime);
        window.MinamiGame3D.state.fps = Math.round(fps);
        S.frames = 0; S.fpsTime = now;
        // Adaptive quality lowers resolution only; it must never bounce
        // the player back to 2D just because a phone/Facebook webview
        // dips in FPS while loading or walking.
        if (fps < 24 && S.quality === 0) {
          S.quality = 1; renderer.setPixelRatio(1);
        } else if (fps < 15 && S.quality === 1) {
          S.quality = 2; renderer.setPixelRatio(0.85);
        }
      }
      // Character controller: joystick vector -> world direction.
      // Camera sits south looking north, so stick up = away from
      // camera (-v), stick right = +u. Speed is in metres/sec on both
      // axes (equal), direction comes from the stick itself, and the
      // body turns smoothly (shortest angle, capped) instead of being
      // snapped to atan2(velocity) every frame -- that snap, with
      // unequal axis speeds, made the character spin in circles.
      let ix = S.input.x, iy = S.input.y;
      let mag = Math.hypot(ix, iy);
      if (mag < 0.14 && S.target) {
        const du = S.target.u - S.pos.u, dv = S.target.v - S.pos.v;
        const distM = Math.hypot(du * (cfg.x[1] - cfg.x[0]),
                                 dv * (cfg.z[1] - cfg.z[0]));
        if (distM < 1.2) S.target = null;
        else {
          ix = du * (cfg.x[1] - cfg.x[0]) / distM;
          iy = dv * (cfg.z[1] - cfg.z[0]) / distM;
          mag = 0.85;
        }
      } else if (mag >= 0.14) S.target = null;
      const spanX = cfg.x[1] - cfg.x[0], spanZ = cfg.z[1] - cfg.z[0];
      const speedM = 15; // metres/sec at full push, same every direction
      let moving = false;
      if (mag >= 0.14) {
        const m = Math.min(1, mag);
        const dx = ix / mag, dy = iy / mag; // pure direction
        const blend = Math.min(1, dt * 10); // smooth accel, no drift
        S.vel.u += (dx * m * speedM / spanX - S.vel.u) * blend;
        S.vel.v += (dy * m * speedM / spanZ - S.vel.v) * blend;
        moving = true;
        // Turn toward stick direction, shortest way, max ~540deg/s.
        const targetHeading = Math.atan2(dx, dy);
        let diff = targetHeading - S.heading;
        while (diff > Math.PI) diff -= Math.PI * 2;
        while (diff < -Math.PI) diff += Math.PI * 2;
        const maxTurn = 10.2 * dt; // ~585deg/s clamp
        S.heading += Math.max(-maxTurn, Math.min(maxTurn, diff));
        S.walkPhase += dt * (6 + m * 6);
      } else {
        S.vel.u = 0; S.vel.v = 0; // release = stop immediately
      }
      if (moving) {
        // Axis-separated AABB collision gives wall sliding.
        let next = collide(S.pos.u + S.vel.u * dt, S.pos.v);
        if (next) S.pos.u = next[0];
        next = collide(S.pos.u, S.pos.v + S.vel.v * dt);
        if (next) S.pos.v = next[1];
      }
      const px = cfg.x[0] + S.pos.u * (cfg.x[1] - cfg.x[0]);
      const pz = cfg.z[0] + S.pos.v * (cfg.z[1] - cfg.z[0]);
      player.position.set(px, moving ? Math.abs(Math.sin(S.walkPhase)) * 0.35 : 0, pz);
      player.rotation.y = S.heading;
      const swing = moving ? Math.sin(S.walkPhase) * 0.65 : 0;
      player.userData.legL.rotation.x = swing;
      player.userData.legR.rotation.x = -swing;
      player.userData.armL.rotation.x = -swing * 0.8;
      player.userData.armR.rotation.x = swing * 0.8;
      // Third-person follow camera with lerp (behind, south side).
      const w = el.clientWidth || 390, h = el.clientHeight || 520;
      if (renderer.domElement.width !== Math.round(w * renderer.getPixelRatio())) {
        renderer.setSize(w, h, false);
        camera.aspect = w / h; camera.updateProjectionMatrix();
      }
      const camGoal = new THREE.Vector3(px, cfg.camHeight, pz + cfg.camDist);
      camera.position.lerp(camGoal, Math.min(1, dt * 4.5));
      camera.lookAt(px, 4, pz - 12);
      const st = window.MinamiGame3D.state;
      st.u = S.pos.u; st.v = S.pos.v; st.moving = moving;
      renderer.render(scene, camera);
    };
    S.raf = requestAnimationFrame(tick);
  },

  setInput(x, y) { if (S) { S.input.x = x; S.input.y = y; } },
  setTarget(u, v) { if (S) S.target = { u, v }; },
  dispose() { disposeSession(); this.state.ready = false; },
};
