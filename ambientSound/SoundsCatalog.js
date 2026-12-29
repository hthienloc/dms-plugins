.pragma library

var BUNDLED_SOUNDS = [
    { name: "rain", icon: "water_drop", mood: "rain" },
    { name: "storm", icon: "thunderstorm", mood: "rain" },
    { name: "wind", icon: "air", mood: "wind" },
    { name: "waves", icon: "waves", mood: "waves" },
    { name: "stream", icon: "water", mood: "waves" },
    { name: "birds", icon: "flutter_dash", mood: "forest" },
    { name: "forest", icon: "forest", mood: "forest" },
    { name: "summer-night", icon: "dark_mode", mood: "night" },
    { name: "fireplace", icon: "local_fire_department", mood: "fire" },
    { name: "coffee-shop", icon: "local_cafe", mood: "cafe" },
    { name: "city", icon: "location_city", mood: "city" },
    { name: "train", icon: "train", mood: "train" },
    { name: "boat", icon: "sailing", mood: "waves" },
    { name: "guitar", icon: "music_note", mood: "music" },
    { name: "warm-piano", icon: "piano", mood: "music" },
    { name: "ambient-music", icon: "library_music", mood: "music" },
    { name: "lofi-beats", icon: "headphones", mood: "music" },
    { name: "fan", icon: "mode_fan", mood: "wind" },
    { name: "airplane", icon: "flight", mood: "wind" },
    { name: "laundry-room", icon: "local_laundry_service", mood: "cafe" },
    { name: "white-noise", icon: "blur_on", mood: "noise" },
    { name: "pink-noise", icon: "blur_linear", mood: "noise" },
    { name: "brown-noise", icon: "blur_circular", mood: "noise" },
    { name: "green-noise", icon: "lens_blur", mood: "noise" }
];

var SLEEP_PRESETS = [
    { label: "15m",  minutes: 15 },
    { label: "30m",  minutes: 30 },
    { label: "45m",  minutes: 45 },
    { label: "1h",   minutes: 60 },
    { label: "1.5h", minutes: 90 },
    { label: "2h",   minutes: 120 }
];

function autoStartKey(soundName) {
    return "autoStart" + soundName.charAt(0).toUpperCase() + soundName.slice(1).replace("-", "");
}

function formatTimer(ms) {
    var totalSec = Math.max(0, Math.floor(ms / 1000));
    var mins = Math.floor(totalSec / 60);
    var secs = totalSec % 60;
    return mins + ":" + (secs < 10 ? "0" : "") + secs;
}

function mapCustomSounds(raw) {
    return (raw || []).map(function(sound) {
        return {
            id: "custom:" + sound.path,
            name: sound.name,
            icon: "audiotrack",
            mood: "music",
            path: sound.path,
            custom: true
        };
    });
}
