import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

Plasma5Support.DataSource {
    engine: "executable"

    readonly property var callbacks: new Map()
    property int sequence: 0

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'";
    }

    function run(operation, args, callback) {
        const script = decodeURIComponent(String(Qt.resolvedUrl("../code/artwork.py")).slice("file://".length));
        const job = Date.now() + "-" + (++sequence) + "-" + Math.random();
        const command = ["python3", "-I", script, operation, job].concat(args).map(shellQuote).join(" ");
        callbacks.set(command, callback);
        connectSource(command);
    }

    function release(file) {
        if (file)
            run("release", [file.token], function() {});
    }

    onNewData: function(sourceName, data) {
        const callback = callbacks.get(sourceName);
        if (!callback)
            return;
        callbacks.delete(sourceName);
        disconnectSource(sourceName);
        let result = null;
        if (data["exit code"] === 0) {
            try {
                result = JSON.parse(data.stdout);
            } catch (error) {
            }
        }
        callback(result);
    }
}
