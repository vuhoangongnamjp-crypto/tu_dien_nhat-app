# MINAMI RPG — Hybrid Real-World 3D Architecture

Status: foundation / implementation plan  
First pilot: Kagoshima-Chuo Station (鹿児島中央駅)  
Current runtime: Flutter Web and mobile; existing 2.5D RPG remains the production fallback.

## Product direction

Combine a real-world map and georeferenced scene assets. The map supplies geographic position, street/building footprints and navigation context. Photographs, video-derived photogrammetry and Gaussian Splatting supply the high-detail visual layer. A map is not treated as a photorealistic 3D reconstruction, and a single generated prop is not treated as a reconstructed environment.

## Non-negotiable compatibility rules

- Add the hybrid world as a separate capability; do not replace or delete the existing 2.5D world.
- Preserve city/scene selection, joystick and keyboard movement, first/third-person camera, collision, NPC dialogue, microphone listening, TTS, quests, points, audio controls, lite-effects mode and saved progress.
- Keep the current lightweight scene available on weak devices and when 3D assets, map tiles or network access fail.
- Do not add a mandatory paid map, model-hosting or reconstruction service.
- Do not claim a real location has been reconstructed until the user-provided capture is processed and checked.
- Never commit private API keys, raw private media or credentials.

## Target architecture

1. **Geospatial base** — map tiles/vector data with attribution, geographic coordinates and route/POI metadata. Use a provider adapter so the source can be changed without coupling gameplay to a vendor.
2. **World coordinate bridge** — convert WGS84 latitude/longitude into a local metric east/north coordinate frame around a scene origin. Gameplay physics remains in local world units.
3. **Reality capture layer** — user-owned DJI Osmo Pocket 1 photos/video; extract overlapping frames, stabilize/undistort where needed, then build photogrammetry or Gaussian Splatting output. Record capture path, timestamp, coordinate origin, scale and provenance.
4. **3D asset layer** — GLB props and rigged characters; stream by distance/scene and use LODs, compressed textures and mesh budgets.
5. **Gameplay layer** — existing RoleplayWorld and quest/dialogue services remain authoritative. Add adapters for geospatial POIs and reconstructed-scene interaction; do not fork dialogue or progress logic.
6. **Renderer adapter** — capability-detect WebGL/device limits, load the high-detail layer only when supported, and fall back to the existing 2.5D scene.
7. **Persistence/telemetry** — preserve existing preference keys; new world settings use new namespaced keys and can be discarded without losing existing game progress.

## Pilot delivery sequence

### Phase A — safe foundation (this branch)
- Add tested WGS84-to-local-metric coordinate conversion.
- Document scene capture and asset metadata requirements.
- Keep all production routes and visuals unchanged.

### Phase B — real map overlay
- Add a map provider adapter and a Kagoshima-Chuo pilot scene manifest.
- Show player position, route/POIs and scene bounds; keep the current game viewport and interaction layer.
- Add explicit tile attribution, offline/error fallback and location-permission handling.
- Use a provider only after its web/mobile support, terms, tile limits and attribution requirements are verified.

### Phase C — real capture reconstruction
- Capture overlapping footage and stills at the station approach and one small safe area.
- Extract keyframes; reconstruct a small Gaussian Splatting or photogrammetry scene.
- Align scale/origin to the map using measured control points. Keep raw source footage private unless the user asks to publish it.
- Deliver a bounded pilot asset before expanding to the full station.

### Phase D — interactive 3D
- Integrate the scene as an optional visual layer, then add collision/navigation proxies.
- Add realistic rigged player/NPC animation and interaction anchors.
- Profile mobile memory, frame time, download size and thermal performance; retain a lite mode.

## DJI Osmo Pocket 1 capture checklist

- Record a continuous, slow walk with steady speed and no abrupt pans.
- Keep substantial overlap between adjacent views; turn gradually at corners.
- Capture the same area from more than one direction and include static architectural detail.
- Avoid filming identifiable faces close-up, private interiors, restricted areas or people who have not consented.
- Keep the original files and note the capture route, approximate start/end points and any GPS track available.
- A video alone may not provide reliable metric scale or GPS alignment; use known dimensions/control points and verify the result in the map.

## Acceptance gates

- Existing Kagoshima/Dazaifu/Tenmangu scenes and all existing roleplay/microphone/quest flows still pass regression tests.
- Coordinate conversion round-trips within a documented tolerance and handles longitude wrap and high-latitude scaling.
- Missing map/3D assets, denied location permission and offline mode do not crash or block the existing 2.5D game.
- Web and Android builds pass; real-device checks are recorded separately.
- Do not mark the live website updated until deployment and live access are actually verified.

## Current limitations

This foundation does not yet contain a reconstructed Kagoshima-Chuo mesh or Gaussian Splat. Those require the user's actual capture footage/stills. The map provider and 3D renderer are intentionally not hard-wired in this first change so provider licensing and Flutter Web/mobile compatibility can be evaluated before introducing dependencies.
