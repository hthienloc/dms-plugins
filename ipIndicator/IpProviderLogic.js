.pragma library

// Provider list for redundancy (all use HTTPS for privacy/security)
const providers = [
    {
        name: "freeipapi.com",
        url: "https://freeipapi.com/api/json",
        parser: function(data) {
            return {
                ip: data.ipAddress || "",
                isp: data.asnOrganization || "",
                countryCode: (data.countryCode || "").toLowerCase(),
                country: data.countryName || "",
                region: data.regionName || "",
                city: data.cityName || ""
            };
        }
    },
    {
        name: "ipinfo.io",
        url: "https://ipinfo.io/json",
        parser: function(data) {
            return {
                ip: data.ip || "",
                isp: data.org || "",
                countryCode: (data.country || "").toLowerCase(),
                country: data.country || "",
                region: data.region || "",
                city: data.city || ""
            };
        }
    },
    {
        name: "ipwho.is",
        url: "https://ipwho.is/",
        parser: function(data) {
            return {
                ip: data.ip || "",
                isp: (data.connection ? (data.connection.isp || data.connection.org) : "") || "",
                countryCode: (data.country_code || "").toLowerCase(),
                country: data.country || "",
                region: data.region || "",
                city: data.city || ""
            };
        }
    }
];

function getFlagEmoji(code) {
    if (!code || code.length !== 2)
        return "";
    const upper = code.toUpperCase();
    const codePoints = [];
    for (let i = 0; i < upper.length; i++)
        codePoints.push(127397 + upper.charCodeAt(i));
    return String.fromCodePoint.apply(null, codePoints);
}

function formatDisplayText(opts) {
    if (opts.displayMode === "icon" || opts.privacyMode)
        return "";
    if (opts.pillShowLocal)
        return opts.localIP || "N/A";
    if (opts.isFetching)
        return "...";
    if (!opts.publicIP)
        return opts.statusMessage;

    const cc = opts.countryCode ? opts.countryCode.toUpperCase() : "";
    const place = opts.cityName || opts.regionName || "";
    switch (opts.displayMode) {
    case "ip":
        return opts.publicIP;
    case "country_ip":
        return (cc ? cc + " " : "") + opts.publicIP;
    case "city":
        return place || cc;
    case "isp":
        return opts.ispName || "N/A";
    case "country_city":
        return cc + (place ? " - " + place : "");
    case "city_ip":
        return (place ? place + " " : "") + opts.publicIP;
    case "country":
    default:
        return cc || opts.publicIP;
    }
}

function formatChangeNotification(info) {
    if (info.privacyMode)
        return "Network connection changed (IP details hidden in Privacy Mode)";

    const lines = [];
    const flag = info.countryCode ? " " + getFlagEmoji(info.countryCode) : "";
    if (info.publicIPv4)
        lines.push("IPv4: " + info.publicIPv4 + flag);
    if (info.publicIPv6)
        lines.push("IPv6: " + info.publicIPv6 + flag);
    if (info.ispName)
        lines.push("ISP: " + info.ispName);

    const locs = [];
    if (info.cityName)
        locs.push(info.cityName);
    if (info.regionName)
        locs.push(info.regionName);
    if (info.countryName)
        locs.push(info.countryName);
    if (locs.length > 0)
        lines.push("Location: " + locs.join(", "));

    return lines.join("\n");
}
