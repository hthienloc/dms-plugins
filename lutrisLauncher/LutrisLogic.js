.pragma library

const fetchScript =
    "import sqlite3,json,os;" +
    "db=os.path.expanduser('~/.local/share/lutris/pga.db');" +
    "conn=sqlite3.connect('file:'+db+'?mode=ro',uri=True);" +
    "conn.row_factory=sqlite3.Row;" +
    "rows=conn.execute('SELECT id,name,slug,runner,platform,lastplayed,playtime FROM games WHERE installed=1 ORDER BY name COLLATE NOCASE').fetchall();" +
    "cover=os.path.expanduser('~/.local/share/lutris/coverart/');" +
    "out=[{" +
      "'id':r['id'],'name':r['name'],'slug':r['slug'],'runner':r['runner'],'platform':r['platform']," +
      "'lastplayed':r['lastplayed'] or 0,'playtimeSeconds':float(r['playtime'] or 0)," +
      "'coverPath':cover+r['slug']+'.jpg' if os.path.exists(cover+r['slug']+'.jpg') else ''" +
    "} for r in rows];" +
    "print(json.dumps(out))";

function getFormattedDate(timestamp, dateFormat) {
    if (!timestamp)
        return "Never played";
    const d = new Date(timestamp);

    if (dateFormat === "relative") {
        const diff = Date.now() - timestamp;
        const minutes = Math.floor(diff / 60000);
        const hours = Math.floor(minutes / 60);
        const days = Math.floor(hours / 24);

        if (days > 0)
            return days + "d ago";
        if (hours > 0)
            return hours + "h ago";
        if (minutes > 0)
            return minutes + "m ago";
        return "Just now";
    }

    const y = d.getFullYear();
    const m = (d.getMonth() + 1).toString().padStart(2, "0");
    const day = d.getDate().toString().padStart(2, "0");

    if (dateFormat === "DD / MM / YYYY")
        return day + " / " + m + " / " + y;
    if (dateFormat === "MM / DD / YYYY")
        return m + " / " + day + " / " + y;
    return y + " - " + m + " - " + day;
}

function sortGames(games, sortMode, favorites, playCounts) {
    const favSet = new Set(favorites || []);
    const counts = playCounts || {};
    games.sort((a, b) => {
        const aFav = favSet.has(a.slug) ? 0 : 1;
        const bFav = favSet.has(b.slug) ? 0 : 1;
        if (aFav !== bFav)
            return aFav - bFav;
        if (sortMode === 1) {
            const aTime = (counts[a.slug] && counts[a.slug].lastPlayed) || 0;
            const bTime = (counts[b.slug] && counts[b.slug].lastPlayed) || 0;
            return bTime - aTime;
        }
        if (sortMode === 2) {
            const aCount = (counts[a.slug] && counts[a.slug].count) || 0;
            const bCount = (counts[b.slug] && counts[b.slug].count) || 0;
            return bCount - aCount;
        }
        return (a.name || "").localeCompare(b.name || "");
    });
}
