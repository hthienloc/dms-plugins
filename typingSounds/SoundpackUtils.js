.pragma library

var SCAN_SCRIPT = [
    "import os, json, sys",
    "res = []",
    "for p in sys.argv[1:]:",
    "    if not os.path.exists(p): continue",
    "    for d in os.listdir(p):",
    "        dp = os.path.join(p, d)",
    "        cfg = os.path.join(dp, 'config.json')",
    "        if os.path.exists(cfg):",
    "            try:",
    "                with open(cfg) as f:",
    "                    name = json.load(f).get('name', d)",
    "                    res.append((name, dp))",
    "            except Exception:",
    "                res.append((d, dp))",
    "print(json.dumps(res))"
].join("\n");

function resolvePluginDir(pluginService, pluginId, Paths) {
    if (pluginService && typeof pluginService.getPluginPath === "function") {
        const p = pluginService.getPluginPath(pluginId);
        if (p)
            return p;
    }
    return Paths.strip(Paths.config) + "/plugins/" + pluginId;
}

function scanSoundpacks(Proc, Paths, pluginDir, jobId, callback, owner) {
    const localPath = pluginDir + "/soundpacks";
    const userPath = Paths.expandTilde("~/.config/dms-typing-sounds/soundpacks");
    Proc.runCommand(jobId, ["python3", "-c", SCAN_SCRIPT, userPath, localPath], function(stdout, exitCode) {
        if (exitCode !== 0)
            return;
        let result;
        try {
            const data = JSON.parse(stdout.trim());
            const options = [];
            const labels = [];
            const values = [];
            for (let i = 0; i < data.length; i++) {
                options.push({ label: data[i][0], value: data[i][1] });
                labels.push(data[i][0]);
                values.push(data[i][1]);
            }
            result = { options: options, labels: labels, values: values };
        } catch (e) {
            console.warn("[TypingSounds] Failed to parse pack scanner output:", e);
            return;
        }
        callback(result);
    }, undefined, undefined, owner);
}
