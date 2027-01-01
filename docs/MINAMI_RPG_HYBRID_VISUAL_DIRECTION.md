# MINAMI RPG — Hybrid Realistic Visual Direction

Status: approved product direction; implementation staged behind the existing 2.5D world.
Pilot: Kagoshima-Chūō Station (鹿児島中央駅).
Camera target: switchable first-person and third-person.

## Product target

Build a hybrid world that combines real geographic context, user-captured real-world imagery reconstructed as bounded photogrammetry / Gaussian Splatting scenes, interactive 3D collision/navigation proxies, GLB props and rigged player/NPC characters, and the existing MINAMI roleplay, dialogue, microphone, TTS, quests and progress systems.

The visual target is realistic and grounded in the actual place, not a cartoon reskin. Real-world imagery must be captured or licensed and verified; do not substitute generated concept art for a claimed reconstruction of Kagoshima-Chūō.

## Existing implementation discovered

The current roleplay screen already has a third-person camera with zoom, a first-person toggle, a lite-effects toggle, and a custom-painted 2.5D scene with depth/parallax layers, perspective road, ambient actors and NPC animation.

These controls and behaviors are existing product functionality. The hybrid renderer must extend them rather than create a competing camera or gameplay state. First-person/third-person changes only the view; it must not reset player position, scene, quest, dialogue or progress.

## Rendering architecture

### Layer A — geospatial context
- Provider-neutral scene manifest with WGS84 origin, bounds, POIs, route segments and attribution.
- Convert geographic positions to local metric coordinates through the existing coordinate-frame utility.
- Keep game physics and movement in local world coordinates.
- No mandatory paid tile provider. Verify web/mobile support, licensing, attribution and usage limits before selecting one.

### Layer B — captured reality
- Use the user's DJI Osmo Pocket 1 originals, not contact sheets, as reconstruction input.
- Extract sharp, overlapping frames; inspect motion blur, rolling shutter, exposure changes and coverage.
- Reconstruct only a small pilot area first (station approach / plaza edge), then align it to measured control points and map coordinates.
- Store provenance, capture date, coordinate origin, scale, bounds, asset version and license alongside every scene.
- Keep source videos private; publish only derived assets when the user explicitly approves.

### Layer C — interactive game geometry
- Gaussian Splatting is a visual background/surface representation, not a collision mesh.
- Add low-poly collision/navigation proxies for walkable ground, walls, doors and interaction zones.
- Use GLB for modular props and rigged characters; stream by scene/distance and use LODs and compressed textures.
- Keep NPC interaction anchors and quest/dialogue services in the existing gameplay layer.

### Layer D — player and NPC presentation
- Shared player transform and animation state for both camera modes.
- Third-person: shoulder/back follow camera, adjustable zoom, camera collision and smooth damping.
- First-person: eye-height camera, hide the player body where appropriate, preserve interaction prompts and movement.
- Natural locomotion: idle, walk, run, turn, stop, greet and talk; avoid sliding feet and abrupt pose snaps.
- NPCs: idle/breathing, head tracking, greeting, bowing and conversation gestures.

### Layer E — atmosphere
- Physically plausible daylight, soft contact shadows, ambient occlusion where supported, restrained reflections and tone mapping.
- Weather/time-of-day are optional scene parameters, not baked into source capture.
- Ambient audio should be spatially tied to streets, station and interiors.
- Avoid expensive post-processing on mobile by default.

## Quality tiers

| Tier | Target | Behavior |
|---|---|---|
| Lite | low-memory / weak devices | Existing 2.5D scene remains fully playable; reduced particles and effects |
| Balanced | typical phones | Hybrid scene at reduced splat/texture resolution, limited shadows, distance LOD |
| High | capable devices / desktop | Higher-resolution scene assets, improved shadows and draw distance |

Capability detection must be conservative. A failed asset download, unsupported renderer, offline state or denied location permission must return to the existing playable 2.5D scene without losing progress.

## Delivery increments

1. **Safe foundation:** geospatial coordinate bridge and metadata contract; no production scene replacement.
2. **Visual prototype:** load one small captured scene as an optional visual layer; retain 2.5D fallback.
3. **Walkability:** collision/navigation proxies, scene bounds, interaction anchors and camera parity.
4. **Character realism:** rigged player/NPC models and animation state mapping.
5. **World expansion:** additional verified capture zones, streaming, atmosphere and profiling.

Do not introduce a full Unity/Unreal migration until a working Flutter Web + mobile prototype demonstrates a concrete rendering limitation that justifies it. Compare renderer options with an isolated proof of concept first.

## Acceptance gates

- Existing city selection, Kagoshima/Dazaifu/Tenmangu scenes, joystick, keyboard/tap movement, collision, interiors, quests, points, dialogue, microphone, TTS, audio controls, Facebook guidance and saved progress remain functional.
- Both camera modes can be switched repeatedly without changing player/game state.
- Lite mode remains usable when the hybrid renderer or remote assets fail.
- Test Flutter Web and Android builds; separately record actual iPhone Safari and Android Chrome tests.
- Profile frame time, memory, asset transfer size and thermal behavior on real devices.
- A real-world scene is only called reconstructed after the user's source footage has been processed, quality-checked and geographically aligned.
- Do not merge/deploy on documentation or CI status alone; live deployment and device acceptance remain separate gates.

## Capture dependency

The previously generated `MINAMI_RPG_SCAN.zip` contact sheets are useful for coverage triage only. They are not sufficient reconstruction input. The original DJI MP4 selected for the pilot must be uploaded or otherwise made available to the reconstruction pipeline before a real Gaussian Splat / photogrammetry asset can be produced.
