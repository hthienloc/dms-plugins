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
