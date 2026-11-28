# Speed Limiter for BeamNG.drive

Set a maximum speed for your car and it won't go any faster — even with the pedal floored.

Made for immersion: on a wheel it's hard to keep to the speed limit because you can't feel how fast you're going.
With this mod you can keep the pedal down and the car holds the speed you set. Turn on **AUTO** and the limit follows
the speed limit of the road you're on; turn it off and pick your own speed.

![HUD](docs/hud.png)

## Features

- Small HUD (**Speedlimiter**) with a speed-limit sign, your current speed and the limiter status
- **− / +** change the limit in steps of 5
- **SET** sets the limit to the speed you're driving now and switches the limiter on
- **AUTO** follows the speed limit of the road (from the map's road network — works great with BeamNG.Earth)
- Smooth: eases off before the limit, holds it steadily, slows down calmly when the limit drops
- Gentle downhill braking to stay at the limit — your own braking always wins
- km/h or mph (click the sign)
- Works with every vehicle; not active while reversing
- Optional key bindings in *Options → Controls* (search "Speed Limiter")

## Install

1. Download `speed_limiter.zip` from the [Releases](../../releases) page (don't unzip it).
2. Put it in `%LOCALAPPDATA%\BeamNG\BeamNG.drive\current\mods`.
3. Start the game, open the UI apps menu (**Ctrl+U** by default) and add **Speedlimiter**.

## How it works

| Part | File |
|---|---|
| Game side: settings, HUD state, AUTO road limits | `mod/lua/ge/extensions/robinSpeedLimiter.lua` |
| In the car: throttle limiting (through `electrics.values.throttleOverride`, like the built-in cruise control) and gentle downhill braking | `mod/lua/vehicle/extensions/robinLimiter.lua` |
| HUD app | `mod/ui/modules/apps/RobinSpeedLimiter/` |
| Key bindings | `mod/lua/ge/extensions/core/input/actions/robinSpeedLimiter.json` |

The limiter is a PI controller that looks slightly ahead at where the speed is heading. The throttle closes quickly but
opens slowly, and below 60 km/h all changes are softer so low gears and automatic gearboxes don't jolt.

AUTO reads the speed limit stored on the road under the car (`map.findClosestRoad` / `map.getMap()`), only when the road
runs the same way as the car, and switches after the same limit has been seen for about a second. Maps without speed
limits in their road data keep your last limit.

Settings are saved to `settings/robinSpeedLimiter.json` in your BeamNG user folder.

## Build

The zip is just the contents of the `mod` folder.

- Windows: `powershell -ExecutionPolicy Bypass -File build.ps1`
- Linux/macOS: `./build.sh`

Both create `speed_limiter.zip` in the repository root.
To publish a new version: update `mod/info.json` and `CHANGELOG.md`, then push a tag like `v1.3`
(`git tag v1.3 && git push origin v1.3`). GitHub Actions builds the zip and publishes the release with it.

## License

[MIT](LICENSE)
