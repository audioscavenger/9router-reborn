---
name: ecs-craft
description: Enforce data-oriented Entity-Component-System architecture, pure data components, deterministic system ordering, and zero-allocation hot loops.
license: MIT
compatibility: opencode
---

# Entity-Component-System (ECS) Craft Standards

Apply these rules whenever creating, editing, or reviewing entities, components, systems, queries, or world schedulers.

## 1. Data-Oriented Separation
- **Components are pure data:** Store only plain serializable state (numbers, booleans, typed arrays, entity IDs) in components. Never attach methods, callbacks, or DOM/engine handles to components.
- **Systems are stateless behavior:** Put all mutation logic inside systems that iterate over explicit component queries. Never store mutable per-entity state inside system closures.
- **Explicit system ordering:** Register systems in deterministic phases (input -> simulation -> physics -> cleanup -> render) and avoid hidden cross-system side effects.

## 2. Hard Bans
- **No entity references inside components:** Reference other entities by stable numeric/string `EntityId`, never by object pointer, and always handle missing/despawned IDs cleanly.
- **No allocations in tick/update loops:** Never create temporary objects, closures, or `.map()/.filter()` chains inside per-frame system loops; reuse pre-allocated buffers or iterate in place.
- **No magic numbers:** Define tick rates, physics constants, bitmasks, and capacity limits in a central simulation config module.
- **No structural mutation mid-iteration:** Queue entity spawns, despawns, and component additions/removals to flush at the end of the system phase.

## 3. Testing Standards
- Test each system in isolation by constructing a minimal `World`, spawning entities with explicit component fixtures, advancing one deterministic tick (`dt`), and asserting resulting component values via named variables.
