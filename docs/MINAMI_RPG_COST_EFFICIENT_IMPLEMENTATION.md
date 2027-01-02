# MINAMI RPG — cost-efficient gameplay-first implementation

Status: implementation guardrails for the existing RPG branch. This document is additive and does not replace any current game mode or learning flow.

## Locked decisions

1. **No paid character generation during gameplay validation.** Do not spend Creative Claw credits or add paid asset-generation services for this phase.
2. **Keep exactly the existing two player presets:** male and female. Use the current lightweight Flutter-painted character as the temporary 2D sprite/placeholder. Portrait upload remains optional profile decoration; it is not required to enter the game and is not converted into a custom 3D model in this phase.
3. **Keep the existing WorldEngine authoritative** for player position, movement, collision, doors, NPC proximity, and dialogue. The photographic GLB preview must not replace or bypass these systems.
4. **Split presentation by purpose and device capability.**
   - The existing 2D/2.5D scene remains the lightweight gameplay and fallback path.
   - The existing Dazaifu and Kagoshima GLB environments are optional hybrid 3D backdrops.
   - Player and NPC figures stay lightweight sprites/billboards for now. NPC variety should reuse the same painter/base presentation with palette/texture variations rather than one generated model per NPC.
5. **Reuse existing environment assets.** Do not recreate or duplicate Dazaifu/Kagoshima scene models while validating controls and interactions.
6. **Only after gameplay is accepted** consider 1–2 reusable Blender humanoid models and a shared animation set. Any future model must be tested on mobile before being adopted.

## Current implementation reused

- WorldEngine in lib/features/kagoshima_roleplay/roleplay_world.dart already owns eased movement, axis-separated wall sliding, circle-vs-rectangle collision, scene doors, and NPC interaction range.
- MinamiKagoshimaRoleplayScreen already provides the two gender presets, optional photo selection, joystick/keyboard input, quests and dialogue.
- HybridDazaifu3DPreview and HybridKagoshima3DPreview reuse the existing game position and current character painter as a lightweight player overlay.
- assets/models/dazaifu_hybrid.gltf and assets/models/kagoshima_chuo_hybrid.gltf are existing self-contained scene assets. Their geometry buffers and JPEG textures are embedded as data URIs, so they do not require separate sidecar texture/buffer files.

## Asset path rule

- The canonical repository/pubspec asset keys are assets/models/<file>.gltf (one assets/ directory).
- Flutter Web places bundled assets below its own public assets/ directory. Therefore the browser URL is assets/assets/models/<file>.gltf; this is the Flutter bundle mount plus the repository asset folder, **not** a second assets/assets directory in the repository.
- Use MinamiRpgAssetPath.assetKey() and MinamiRpgAssetPath.webBundleUrl() rather than concatenating prefixes manually. The helper strips accidental repeated prefixes before creating the expected Web bundle URL.
- Keep the two source glTF files in assets/models/, and keep pubspec.yaml declaring assets/models/. Do not create assets/assets/models/.

## Gameplay acceptance before custom models

- Select male and female presets without requiring a photo.
- Walk, run/turn, release joystick, use keyboard, and tap-to-move.
- Confirm collision against buildings, shelves, counters and other obstacles; wall sliding must remain stable.
- Enter/exit buildings and approach an NPC to start the existing Japanese dialogue/quest flow.
- Confirm Dazaifu and Kagoshima environment paths load from the canonical asset keys and the Web bundle paths.
- Confirm 2D/2.5D remains available as the lightweight fallback.
- Run CI and regression tests; separately test real iPhone Safari and Android Chrome. A green CI run alone is not live-device acceptance.

## Free asset sources for a later phase

Use only assets whose individual license is verified and recorded before adding them:
- Poly Haven: https://polyhaven.com/
- Kenney: https://kenney.nl/assets
- Quaternius: https://quaternius.com/
- Mixamo animation library: https://www.mixamo.com/

Prefer CC0 assets where available. Keep a small attribution/license manifest for any non-CC0 asset. Reuse one base mesh/material or sprite sheet for multiple NPCs; do not import a separate model for every character.

## Cost guardrail

The current phase should require **0 additional Creative Claw credits**. Preserve the existing account balance. Do not generate paid models, add subscriptions, or incur new paid service costs without a separate explicit approval.
