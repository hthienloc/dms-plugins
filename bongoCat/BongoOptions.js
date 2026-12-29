.pragma library

var COLOR_MODES = [
    { value: "classic", label: "Classic B/W" },
    { value: "primary", label: "Theme Primary" },
    { value: "custom", label: "Custom" }
];

var SKINS = [
    { value: "classic", label: "Classic (Vector)" },
    { value: "pixel", label: "Pixel Doodle" }
];

var PIXEL_COLORS = [
    { value: "white", label: "Classic White" },
    { value: "black", label: "Midnight Black" },
    { value: "orange", label: "Ginger Orange" },
    { value: "calico", label: "Calico" },
    { value: "siamese", label: "Siamese" },
    { value: "pink", label: "Sakura Pink" },
    { value: "cyberpunk", label: "Cyberpunk" },
    { value: "zombie", label: "Zombie" }
];

function labels(list, trFn) {
    return list.map(function (item) { return trFn(item.label); });
}

function values(list) {
    return list.map(function (item) { return item.value; });
}

function valueToLabel(list, value, trFn) {
    for (var i = 0; i < list.length; i++) {
        if (list[i].value === value)
            return trFn(list[i].label);
    }
    return trFn(list[0].label);
}

function labelToValue(list, label, trFn) {
    for (var i = 0; i < list.length; i++) {
        if (trFn(list[i].label) === label)
            return list[i].value;
    }
    return list[0].value;
}
