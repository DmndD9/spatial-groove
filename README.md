# Spatial Groove

Spatial Groove is a furnished, fully virtual music lounge built in Godot 4.6.2 with OpenXR. The included 22-second, 120 BPM instrumental loop was generated with Sound and trimmed to 44 measured beats.

## Try the room

- **Dance mode** starts with 28 miniature dancers spread across the rug, side tables, benches, shelves, and platforms behind you. Look all the way around.
- **Ambient mode** hides the dancers. The curtains slowly change hue and a soft wave passes across the front and rear wall displays. The room responds to the track's smoothed energy without sharp flashes.
- **Pause** holds the beat and lets the dancers settle. The same track and playback position carry across both modes.

## Play your own music

Select **My music** at the console and choose a local MP3, WAV or Ogg Vorbis file up to 100 MB. Playback starts when the file opens. Dance mode follows detected rhythmic accents. Ambient mode uses the same track and follows its sound level and frequency bands with slow color and light changes.

Press **Demo** to switch back to the bundled instrumental. Your song plays once, and **Replay** starts it again. The audio comes from files you select inside Spatial Groove.

## PICO Emulator

[Download Spatial Groove 0.2 for PICO Emulator](https://github.com/DmndD9/spatial-groove-releases/releases/download/v0.2/Spatial-Groove-0.2.apk) · [Watch the emulator demo](https://www.youtube.com/watch?v=rNEE8oiauA0) · [Devpost entry](https://devpost.com/software/spatial-groove)

Start the official PICO OS 6 Emulator. Install the APK from its app installation interface or with the bundled Android Debug Bridge.

```powershell
adb install -r Spatial-Groove-0.2.apk
adb shell am start -n studio.spatialgroove.room/com.godot.game.GodotAppLauncher
```

Use the right controller to point at the console and press the trigger to select. A toggles play or pause and B switches modes. The emulator's controller input mode maps keyboard or mouse input to these controller buttons. When the emulator forwards keyboard input, L opens the music picker, M changes modes, Space pauses, and R restores the demo track.

## Windows preview

Extract the preview archive and open Spatial Groove.exe. Use WASD to walk, right-drag or the left and right arrow keys to look, Space to pause or resume, and M to switch modes. Press L to open an audio file or drop it onto the window. R restores the demo track. You can also click the console controls. Escape closes the preview.

## Edit or rebuild

Open project.godot in Godot 4.6.2. Press F6 with room.tscn open or F5 to run the project. The source includes the OpenXR Vendors add-on and its licenses. Install matching Godot export templates before exporting.

For Android, configure JDK 17 and an Android SDK with platform 35 and build-tools 35.0.1. In Godot, select **Project → Install Android Build Template**, then export using the **PICO Emulator** preset with debug signing. The PICO loader is supplied by Godot OpenXR Vendors 5.2.1. The Windows Preview preset exports the desktop player.

The bundled track uses its pre-analyzed cue file in audio/GrooveBeats.json. Imported tracks are analyzed locally in real time on the playback audio bus. Dance mode follows rhythmic accents, while Ambient uses smoothed spectral bands and energy.

Built with OpenAI Codex. Demo instrumental made with the Sound plugin.



