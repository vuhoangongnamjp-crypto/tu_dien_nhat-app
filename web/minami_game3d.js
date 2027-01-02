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
// switch, adaptive quality (drop DPR, then report 'slow' so Flutter can
// fall back to the model-viewer / 2.5D path).
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const SCENES = {
  kagoshima: {
    // World X/Z span the walkable forecourt maps onto (metres).
    x: [-85, 85], z: [-50, 14], camDist: 36, camHeight: 19,
    // AABB colliders in normalized u/v space (station, AMU, AEON blocks).
    colliders: [
      [0.30, 0.02, 0.72, 0.30], [0.78, 0.05, 0.98, 0.42],
      [0.02, 0.08, 0.20, 0.40], [0.44, 0.62, 0.56, 0.74],
    ],
    npcs: [[0.38, 0.55], [0.58, 0.48], [0.68, 0.66]],
  },
  dazaifu: {
    x: [-170, 170], z: [-32, 52], camDist: 42, camHeight: 20,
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
    const scene = new THREE.Scene();
    scene.background = new THREE.Color(0xa9cfe8);
    scene.fog = new THREE.Fog(0xcfe4f2, 160, 420);
    const camera = new THREE.PerspectiveCamera(46, 1, 0.5, 900);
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

    const player = makePerson(0xe8e2d8, 0x33506e);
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
        if (fps < 24 && S.quality === 0) {
          S.quality = 1; renderer.setPixelRatio(1);
        } else if (fps < 17 && S.quality === 1) {
          S.slowTime++;
          if (S.slowTime >= 3) window.MinamiGame3D.state.error = 'slow';
        } else S.slowTime = 0;
      }
      // Character controller: joystick vector -> u/v, deltaTime, easing.
      let ix = S.input.x, iy = S.input.y;
      if (Math.hypot(ix, iy) < 0.08 && S.target) {
        const du = S.target.u - S.pos.u, dv = S.target.v - S.pos.v;
        const dist = Math.hypot(du, dv * 0.6);
        if (dist < 0.012) S.target = null;
        else { ix = du / dist; iy = dv / dist; }
      } else if (Math.hypot(ix, iy) >= 0.08) S.target = null;
      const speedU = 0.085, speedV = 0.16; // cross street in ~12s / lane ~6s
      const blend = Math.min(1, dt * 9);
      S.vel.u += (ix * speedU - S.vel.u) * blend;
      S.vel.v += (iy * speedV - S.vel.v) * blend;
      const moving = Math.hypot(S.vel.u, S.vel.v) > 0.004;
      if (moving) {
        // Axis-separated AABB collision gives wall sliding.
        let next = collide(S.pos.u + S.vel.u * dt, S.pos.v);
        if (next) S.pos.u = next[0];
        next = collide(S.pos.u, S.pos.v + S.vel.v * dt);
        if (next) S.pos.v = next[1];
        S.heading = Math.atan2(S.vel.u * (cfg.x[1] - cfg.x[0]),
                               S.vel.v * (cfg.z[1] - cfg.z[0]));
        S.walkPhase += dt * 10;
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
