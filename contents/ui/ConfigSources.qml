import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "Posts.js" as Posts

Kirigami.ScrollablePage {
    id: page

    property string cfg_sourceRecords: "[]"
    readonly property var sources: Posts.sourceList(cfg_sourceRecords, true)
    property string currentKey: "danbooru"
    readonly property var currentSource: sources.find(item => item.key === currentKey) || sources[0]
    readonly property var currentRecord: Posts.sourceRecords(cfg_sourceRecords).find(item => item.key === currentKey) || {}
    readonly property bool custom: currentKey.startsWith("custom-")
    property var probeRequest: null
    property string probeMessage: ""
    property var pendingEngines: []
    property string probeKey: ""
    property string probeBase: ""

    function changeRecord(key, values) {
        const records = Posts.sourceRecords(cfg_sourceRecords);
        const index = records.findIndex(item => item.key === key);
        const record = index < 0 ? {key: key} : records[index];
        Object.keys(values).forEach(name => { record[name] = values[name]; });
        if (index < 0)
            records.push(record);
        cfg_sourceRecords = JSON.stringify(records);
    }

    function addSite() {
        const key = "custom-" + Date.now().toString(36);
        changeRecord(key, {name: "Новый сайт", base: "", engine: "danbooru"});
        currentKey = key;
    }

    function removeSite() {
        if (!custom)
            return;
        stopProbe();
        cfg_sourceRecords = JSON.stringify(Posts.sourceRecords(cfg_sourceRecords).filter(item => item.key !== currentKey));
        currentKey = "danbooru";
    }

    function stopProbe() {
        const previous = probeRequest;
        probeRequest = null;
        probeTimeout.stop();
        pendingEngines = [];
        if (previous)
            previous.abort();
    }

    function detectApi() {
        stopProbe();
        probeBase = Posts.normalizeBase(currentRecord.base);
        if (!probeBase)
            return;
        probeKey = currentKey;
        const guess = Posts.guessEngine(probeBase);
        pendingEngines = [guess].concat(Posts.engines.map(item => item.key).filter(key => key !== guess));
        probeMessage = "Проверяю API…";
        tryProbe();
    }

    function tryProbe() {
        if (!pendingEngines.length) {
            probeMessage = "Определить API не удалось. Выбери тип вручную.";
            return;
        }
        const engine = pendingEngines.shift();
        const rating = engine === "moebooru" || engine === "e621" || engine === "philomena" ? "s" : "g";
        const source = {key: probeKey, base: probeBase, engine: engine, login: "", apiKey: ""};
        const url = Posts.apiUrl(source, ["rating:" + Posts.siteRating(source, rating)], 1, 1, rating, false);
        const xhr = new XMLHttpRequest();
        probeRequest = xhr;
        xhr.onreadystatechange = function() {
            if (page.probeRequest !== xhr || xhr.readyState !== XMLHttpRequest.DONE)
                return;
            probeTimeout.stop();
            page.probeRequest = null;
            let response = null;
            try {
                if (xhr.status === 200)
                    response = JSON.parse(xhr.responseText || "[]");
            } catch (error) {
            }
            const list = Posts.postList(response);
            const sample = list && list.length ? list[0] : null;
            const shapeMatches = engine === "philomena" ? !!response && Array.isArray(response.images)
                : engine === "e621" ? !!list && (Array.isArray(response.posts) || !!(sample && (sample.files || sample.file)))
                : engine === "gelbooru" ? list !== null
                : Array.isArray(response) && !(sample && (sample.files || sample.file));
            if (shapeMatches && page.currentKey === page.probeKey
                && Posts.normalizeBase(page.currentRecord.base) === page.probeBase) {
                page.changeRecord(page.probeKey, {engine: engine});
                page.pendingEngines = [];
                page.probeMessage = "API найден: " + Posts.engines.find(item => item.key === engine).name;
            } else {
                page.tryProbe();
            }
        };
        xhr.open("GET", url);
        xhr.setRequestHeader("Accept", "application/json");
        xhr.setRequestHeader("User-Agent", "Plasma-Anime-Window/1.20");
        probeTimeout.restart();
        xhr.send();
    }

    Component.onDestruction: stopProbe()

    Timer {
        id: probeTimeout
        interval: 4500
        onTriggered: {
            const previous = page.probeRequest;
            page.probeRequest = null;
            if (previous)
                previous.abort();
            page.tryProbe();
        }
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            Kirigami.FormData.label: "Источник"
            wheelEnabled: false
            model: page.sources
            textRole: "name"
            valueRole: "key"
            currentIndex: page.sources.findIndex(item => item.key === page.currentKey)
            onActivated: {
                page.stopProbe();
                page.probeMessage = "";
                page.currentKey = currentValue;
            }
        }

        RowLayout {
            QQC2.Button {
                text: "Добавить сайт"
                icon.name: "list-add"
                onClicked: page.addSite()
            }
            QQC2.Button {
                text: "Удалить"
                icon.name: "list-remove"
                enabled: page.custom
                onClicked: page.removeSite()
            }
        }

        QQC2.TextField {
            Kirigami.FormData.label: "Название"
            Layout.fillWidth: true
            visible: page.custom
            text: page.currentRecord.name || ""
            onTextEdited: page.changeRecord(page.currentKey, {name: text})
        }

        QQC2.TextField {
            Kirigami.FormData.label: "Адрес сайта"
            Layout.fillWidth: true
            text: page.custom ? page.currentRecord.base || "" : page.currentSource.base
            readOnly: !page.custom
            placeholderText: "https://example.org"
            onTextEdited: {
                page.stopProbe();
                page.probeMessage = "";
                page.changeRecord(page.currentKey, {base: text, engine: Posts.guessEngine(text)});
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: "Тип API"
            wheelEnabled: false
            model: Posts.engines
            textRole: "name"
            valueRole: "key"
            currentIndex: Posts.engines.findIndex(item => item.key === page.currentSource.engine)
            enabled: page.custom
            onActivated: page.changeRecord(page.currentKey, {engine: currentValue})
        }

        QQC2.Button {
            text: "Определить API"
            enabled: page.custom && !!Posts.normalizeBase(page.currentRecord.base) && !page.probeRequest
            onClicked: page.detectApi()
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: text !== ""
            wrapMode: Text.WordWrap
            text: page.probeMessage
        }

        QQC2.CheckBox {
            text: "Старые рейтинги Safe / Questionable / Explicit"
            visible: page.custom && (page.currentSource.engine === "gelbooru" || page.currentSource.engine === "danbooru")
            checked: !!page.currentRecord.classicRatings
            onToggled: page.changeRecord(page.currentKey, {classicRatings: checked})
        }

        QQC2.TextField {
            Kirigami.FormData.label: page.currentSource.engine === "gelbooru" ? "ID пользователя" : "Логин"
            visible: page.currentSource.engine !== "philomena"
            Layout.fillWidth: true
            text: page.currentRecord.login || ""
            onTextEdited: page.changeRecord(page.currentKey, {login: text})
        }

        QQC2.TextField {
            Kirigami.FormData.label: "API-ключ"
            Layout.fillWidth: true
            echoMode: TextInput.Password
            text: page.currentRecord.apiKey || ""
            onTextEdited: page.changeRecord(page.currentKey, {apiKey: text})
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: !page.currentSource.base.startsWith("https://") && page.currentRecord.apiKey
                ? "API-ключ отправляется только на HTTPS-сайты."
                : "Ключ хранится в локальном файле настроек Plasma без шифрования. После применения выбери источник во вкладке «Иллюстрации»."
        }
    }
}
