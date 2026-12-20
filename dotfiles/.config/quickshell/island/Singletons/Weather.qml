pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Live weather for Home's clock card, served by Open-Meteo with no API key.
 * Cached coordinates allow an immediate forecast while a fresh IP lookup
 * (ipinfo.io) resolves the city and its coordinates. The forecast runs immediately and then every
 * 20 minutes, exposing the current conditions plus a 5-day daily strip.
 *
 * Everything is async through `Process` + `curl`, mirroring how Sysmon and Devices
 * fetch, so startup never blocks on a slow or absent connection. Every JSON parse
 * is guarded: a partial body or network blip leaves the last good values in place.
 * The last successful forecast is also cached to disk, so the instant the deferred
 * singleton arms on first hover the glance renders instantly from cache and the
 * fresh fetch lands ~1 second later in the background.
 *
 * Conditions render as icons (sun, cloud, rain, snow, fog, lightning, moon for a
 * clear night) keyed off the WMO weather code via `glyphFor`, with `labelFor`
 * giving the short english word.
 */
Singleton {
    id: root

    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/island/weather"

    property int tempNow: 0
    property int codeNow: 0
    property bool isDay: true
    property string city: "" // City paired with the last good forecast.
    property var daily: []
    property bool ready: false

    property real lat: 0
    property real lon: 0
    property string locationCity: ""
    property bool located: false

    /**
     * Set the first time any weather UI is demanded (pill expands / a surface
     * opens). Until then nothing touches the network: the chip renders from the
     * disk cache, and the 20-minute refresh stays silent. This keeps the
     * always-built chip layout-stable and instant from the first frame.
     */
    property bool needed: false

    /**
     * Maps a WMO weather code to its icon name. Clear skies show the moon at night
     * so the glance reads day-versus-night at a glance; every other condition is
     * the same glyph round the clock.
     */
    function glyphFor(code, day) {
        if (code === 0)
            return day ? "sun" : "moon";
        if (code <= 3)
            return "cloud";
        if (code === 45 || code === 48)
            return "cloud-fog";
        if (code >= 95)
            return "cloud-lightning";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86)
            return "cloud-snow";
        if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82))
            return "cloud-rain";
        return "cloud";
    }

    /** Short english word for a WMO weather code, for labels and accessibility. */
    function labelFor(code) {
        if (code === 0)
            return "Clear";
        if (code <= 3)
            return "Cloudy";
        if (code === 45 || code === 48)
            return "Fog";
        if (code >= 95)
            return "Thunder";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86)
            return "Snow";
        if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82))
            return "Rain";
        return "Cloudy";
    }

    /** Persist resolved coordinates so a restart can fetch weather immediately. */
    function writeLoc() {
        locCache.setText(JSON.stringify({ city: root.locationCity, lat: root.lat, lon: root.lon }));
    }

    /**
     * Persists the last good forecast so a fresh session shows conditions instantly
     * instead of a blank chip while the first fetch runs.
     */
    function writeWeather() {
        weatherCache.setText(JSON.stringify({
            city: root.city,
            tempNow: root.tempNow,
            codeNow: root.codeNow,
            isDay: root.isDay,
            daily: root.daily,
            ts: Date.now()
        }));
    }

    function pruneDaily() {
        var today = Qt.formatDate(new Date(), "yyyy-MM-dd");
        var days = root.daily.filter(function(day) {
            return typeof day.date === "string" && day.date >= today;
        });
        if (days.length !== root.daily.length)
            root.daily = days;
    }

    /**
     * Applies the cached forecast synchronously (blockLoading) at instantiation.
     * No network is touched; the in-flight fetch overwrites these within ~1 s.
     */
    function loadWeatherCache() {
        try {
            var c = JSON.parse(weatherCache.text());
            if (c && typeof c.codeNow === "number") {
                root.city = typeof c.city === "string" ? c.city : root.locationCity;
                root.tempNow = c.tempNow || 0;
                root.codeNow = c.codeNow;
                root.isDay = c.isDay !== false;
                root.daily = Array.isArray(c.daily) ? c.daily.map(function(day, index) {
                    if (typeof day.date === "string")
                        return day;
                    var date = new Date(c.ts);
                    if (isNaN(date.getTime()))
                        return day;
                    date.setDate(date.getDate() + index);
                    return Object.assign({}, day, { date: Qt.formatDate(date, "yyyy-MM-dd") });
                }) : [];
                root.pruneDaily();
                root.ready = true;
            }
        } catch (e) {}
    }

    function fetchWeather() {
        if (!root.needed || !located || wxProc.running)
            return;
        wxProc.requestLat = root.lat;
        wxProc.requestLon = root.lon;
        wxProc.running = true;
    }

    /**
     * First weather demand arms the network path (loads fresh data on hover). The
     * cached spot renders at once; a fresh lookup is taken each session
     * too, since a laptop moves between them.
     */
    onNeededChanged: {
        if (!root.needed)
            return;
        if (root.located)
            root.fetchWeather();
        root.locate();
    }

    /**
     * Loads cached coordinates synchronously (blockLoading) but defers location
     * lookup and the forecast fetch until `needed` (first hover / surface open).
     * The cached forecast already made `ready` true, so the arm shows instantly.
     */
    Component.onCompleted: {
        try {
            var c = JSON.parse(locCache.text());
            if (c && typeof c.lat === "number" && typeof c.lon === "number") {
                root.locationCity = c.city || "";
                root.lat = c.lat;
                root.lon = c.lon;
                root.located = true;
            }
        } catch (e) {}
        root.loadWeatherCache();
    }

    FileView {
        id: locCache
        path: root.cacheDir + "/weather-loc.json"
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: weatherCache
        path: root.cacheDir + "/weather-cache.json"
        blockLoading: true
        printErrors: false
    }

    /** Resolve coordinates and the city name from this machine's IP (city-level is all a forecast grid needs). */
    function locate() {
        if (root.needed && !ipProc.running)
            ipProc.running = true;
    }

    /** Re-locate hourly, in case the laptop moved. */
    Timer {
        interval: 3600000
        running: root.needed
        repeat: true
        onTriggered: root.locate()
    }

    Process {
        id: ipProc
        command: ["curl", "-s", "--max-time", "8", "https://ipinfo.io/json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse(this.text);
                    var ll = String(d.loc || "").split(",").map(Number);   // "lat,lon"
                    if (ll.length === 2 && !isNaN(ll[0]) && !isNaN(ll[1])) {
                        root.locationCity = d.city || "";
                        root.lat = ll[0];
                        root.lon = ll[1];
                        root.located = true;
                        root.writeLoc();
                        root.fetchWeather();
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: wxProc
        property real requestLat: 0
        property real requestLon: 0
        command: ["curl", "-s", "--max-time", "10",
            "https://api.open-meteo.com/v1/forecast?latitude=" + requestLat
            + "&longitude=" + requestLon
            + "&current=temperature_2m,weather_code,is_day"
            + "&daily=weather_code,temperature_2m_max&forecast_days=5&timezone=auto"]
        stdout: StdioCollector { id: wxOut }
        onExited: function(code) {
            if (requestLat !== root.lat || requestLon !== root.lon) {
                root.fetchWeather();
                return;
            }
            if (code !== 0)
                return;
            try {
                var d = JSON.parse(wxOut.text);
                var cur = d.current;
                if (!cur)
                    return;
                var days = [];
                var dd = d.daily;
                if (dd && dd.time && dd.weather_code && dd.temperature_2m_max) {
                    var dn = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
                    var m = Math.min(dd.time.length, dd.weather_code.length, dd.temperature_2m_max.length);
                    for (var j = 0; j < m; j++) {
                        days.push({
                            // "T00:00" reads the date as local midnight; a bare "YYYY-MM-DD" is UTC and lands a day early west of it
                            date: dd.time[j],
                            day: dn[new Date(dd.time[j] + "T00:00").getDay()],
                            code: dd.weather_code[j],
                            temp: Math.round(dd.temperature_2m_max[j])
                        });
                    }
                }
                root.city = root.locationCity;
                root.tempNow = Math.round(cur.temperature_2m);
                root.codeNow = cur.weather_code;
                root.isDay = cur.is_day === 1;
                root.daily = days;
                root.ready = true;
                root.writeWeather();
            } catch (e) {}
        }
    }

    Timer {
        interval: 60000
        running: root.daily.length > 0
        repeat: true
        onTriggered: root.pruneDaily()
    }

    Timer {
        interval: 1200000
        running: true
        repeat: true
        onTriggered: root.fetchWeather()
    }
}
