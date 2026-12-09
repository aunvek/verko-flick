# verko. / flick

![verko.](assets/verko.svg)

**by aunvek & GPT-6.2**

Independent Flick edition of verko. Built on the v1.6 interface and configuration system.

## Game

[FPS] Flick — [Roblox](https://www.roblox.com/games/136801880565837/Flick)

## Loader

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/aunvek/verko-flick/main/verko.lua"))()
```

## v1.0 Beta

- Combat: head/body selection, adaptive FOV, smoothing, angle, distance and speed limits.
- Visuals: independent highlight, box, names and health.
- HUD: custom crosshair, FPS and frame time.
- System: local configuration, backup, responsive panel and configurable menu key.

FFA defaults: team filters off, wall check on. Right mouse button activates aim assist when enabled; Insert opens the menu by default.

## Status

Initial port of the generic client code. Flick-specific camera and character compatibility and executor support are not verified. No weapon-specific modifications. Use only in authorized environments; review remote code before execution.

Configurations use a separate `verko_flick_config_<UserId>.json` file. This repository does not change the Nexus Duels edition.
