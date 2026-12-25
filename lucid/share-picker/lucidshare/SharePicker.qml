import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.lucidui

// Lucid-styled screen-share picker dialog for xdg-desktop-portal-hyprland.
Scope {
    id: root

    readonly property string outPath: Quickshell.env("LUCID_PICKER_OUT") || ""
    readonly property bool allowToken: Quickshell.env("LUCID_ALLOW_TOKEN") === "1"

    property bool shown: false
    property bool regionPicking: false
    property bool rememberChoice: false
    property string activeTab: "monitors"
    property string selectedType: ""
    property string selectedValue: ""
    property string _pendingOutput: ""

    // Parsed lists from XDPH env vars + live Quickshell/Hyprland metadata
    property var monitorItems: []
    property var windowItems: []
    property var workspaceItems: []

    readonly property var tabOptions: {
        var opts = [
            { key: "monitors", label: "Monitors", icon: "monitor" },
            { key: "windows", label: "Windows", icon: "window" }
        ];
        if (root.workspaceItems.length > 0)
            opts.push({ key: "workspaces", label: "Workspaces", icon: "workspaces" });
        if (root.monitorItems.length > 0)
            opts.push({ key: "region", label: "Region", icon: "screenshot_region" });
        return opts;
    }

    readonly property bool canShare: root.selectedType !== "" && root.selectedValue !== ""

    function parseOutputs() {
        var raw = Quickshell.env("XDPH_OUTPUT_SHARING_LIST") || "";
        var metaByName = {};
        if (raw !== "") {
            var parts = raw.split(";");
            for (var i = 0; i < parts.length; i++) {
                var p = parts[i];
                if (!p)
                    continue;
                var fields = p.split(":");
                if (fields.length >= 6) {
                    var name = fields[0];
                    var h = parseInt(fields[fields.length - 1], 10);
                    var w = parseInt(fields[fields.length - 2], 10);
                    var y = parseInt(fields[fields.length - 3], 10);
                    var x = parseInt(fields[fields.length - 4], 10);
                    var desc = fields.slice(1, fields.length - 4).join(":");
                    metaByName[name] = { name: name, desc: desc, x: x, y: y, w: w, h: h };
                }
            }
        }

        var list = [];
        var seen = {};
        var screens = Quickshell.screens;
        for (var j = 0; j < screens.length; j++) {
            var s = screens[j];
            var m = metaByName[s.name] || null;
            seen[s.name] = true;
            var labelDesc = (m && m.desc) ? m.desc : ([s.manufacturer, s.model].filter(function(v) { return v && v.length > 0; }).join(" "));
            list.push({
                name: s.name,
                desc: labelDesc || s.name,
                x: m ? m.x : s.x,
                y: m ? m.y : s.y,
                w: m ? m.w : s.width,
                h: m ? m.h : s.height,
                screen: s
            });
        }
        // Include any XDPH output not present in Quickshell.screens
        for (var k in metaByName) {
            if (!seen[k]) {
                var mo = metaByName[k];
                list.push({
                    name: mo.name,
                    desc: mo.desc || mo.name,
                    x: mo.x,
                    y: mo.y,
                    w: mo.w,
                    h: mo.h,
                    screen: null
                });
            }
        }
        root.monitorItems = list;
    }

    function parseWindows() {
        var raw = Quickshell.env("XDPH_WINDOW_SHARING_LIST") || "";
        var list = [];
        if (raw !== "") {
            var entries = raw.split("[HA>]");
            for (var i = 0; i < entries.length; i++) {
                var e = entries[i];
                if (!e)
                    continue;
                var hc = e.indexOf("[HC>]");
                var ht = e.indexOf("[HT>]");
                var he = e.indexOf("[HE>]");
                if (hc < 0 || ht < 0 || he < 0)
                    continue;
                var id = e.slice(0, hc);
                var cls = e.slice(hc + 5, ht);
                var title = e.slice(ht + 5, he);
                var addrDec = e.slice(he + 5);
                if (!id)
                    continue;
                list.push({
                    id: id,
                    appClass: cls || "Window",
                    title: title || cls || ("Window " + id),
                    addrDec: addrDec
                });
            }
        }
        root.windowItems = list;
    }

    function parseWorkspaces() {
        var raw = Quickshell.env("XDPH_WORKSPACE_SHARING_LIST_V3") || "";
        var list = [];
        if (raw !== "") {
            var pos = 0;
            while (pos < raw.length) {
                var hn = raw.indexOf("[HN>]", pos);
                if (hn < 0)
                    break;
                var id = raw.slice(pos, hn);
                pos = hn + 5;
                var colon = raw.indexOf(":", pos);
                if (colon < 0)
                    break;
                var nameLen = parseInt(raw.slice(pos, colon), 10);
                if (isNaN(nameLen) || nameLen < 0)
                    break;
                pos = colon + 1;
                var name = raw.slice(pos, pos + nameLen);
                pos += nameLen;

                var hm = raw.indexOf("[HM>]", pos);
                var outputs = [];
                if (hm === pos) {
                    pos = hm + 5;
                    var countColon = raw.indexOf(":", pos);
                    if (countColon >= 0) {
                        var outCount = parseInt(raw.slice(pos, countColon), 10);
                        pos = countColon + 1;
                        for (var c = 0; c < outCount && pos < raw.length; c++) {
                            var oColon = raw.indexOf(":", pos);
                            if (oColon < 0)
                                break;
                            var oLen = parseInt(raw.slice(pos, oColon), 10);
                            if (isNaN(oLen) || oLen < 0)
                                break;
                            pos = oColon + 1;
                            outputs.push(raw.slice(pos, pos + oLen));
                            pos += oLen;
                        }
                    }
                }
                var he = raw.indexOf("[HE>]", pos);
                if (he < 0)
                    break;
                pos = he + 5;

                list.push({
                    id: id,
                    name: name || ("Workspace " + id),
                    outputs: outputs
                });
            }
        }
        root.workspaceItems = list;
    }

    function findToplevel(winItem) {
        if (!winItem || !Hyprland.toplevels)
            return null;
        var vals = Hyprland.toplevels.values;
        if (!vals)
            return null;
        var decNum = parseInt(winItem.addrDec, 10);
        var hexAddr = isNaN(decNum) ? "" : decNum.toString(16).toLowerCase();
        for (var i = 0; i < vals.length; i++) {
            var t = vals[i];
            if (!t)
                continue;
            if (hexAddr !== "" && t.address && t.address.toLowerCase().replace(/^0x/, "") === hexAddr)
                return t;
        }
        // Fallback match by title + class
        for (var j = 0; j < vals.length; j++) {
            var t2 = vals[j];
            if (!t2)
                continue;
            if (t2.title === winItem.title)
                return t2;
        }
        return null;
    }

    function selectItem(type, value) {
        root.selectedType = type;
        root.selectedValue = value;
    }

    function submitSelection(type, value) {
        if (!type || !value)
            return;
        var flags = (root.allowToken && root.rememberChoice) ? "r" : "";
        var line = "[SELECTION]" + flags + "/" + type + ":" + value;
        if (root.outPath !== "") {
            root._pendingOutput = line;
            writer.running = true;
        } else {
            console.log(line);
            Qt.quit();
        }
    }

    function cancel() {
        Qt.quit();
    }

    Process {
        id: writer

        command: ["sh", "-c", "printf '%s\\n' \"$1\" > \"$2\"", "--", root._pendingOutput, root.outPath]
        onExited: Qt.quit()
    }

    Component.onCompleted: {
        parseOutputs();
        parseWindows();
        parseWorkspaces();
        if (root.monitorItems.length > 0) {
            root.selectedType = "screen";
            root.selectedValue = root.monitorItems[0].name;
        } else if (root.windowItems.length > 0) {
            root.activeTab = "windows";
            root.selectedType = "window";
            root.selectedValue = root.windowItems[0].id;
        }
        Qt.callLater(function() {
            root.shown = true;
        });
    }

    // Region drag-to-select overlay across all monitors
    RegionOverlay {
        active: root.regionPicking
        onPicked: (outputName, x, y, w, h) => {
            root.regionPicking = false;
            root.submitSelection("region", outputName + "@" + x + "," + y + "," + w + "," + h);
        }
        onCanceled: {
            root.regionPicking = false;
        }
    }

    // Main modal overlay on the focused screen
    PanelWindow {
        id: pickerWindow

        color: "transparent"
        visible: !root.regionPicking
        exclusiveZone: -1
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.regionPicking ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "lucidshare"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        // Scrim backdrop
        Rectangle {
            anchors.fill: parent
            color: Theme.alpha(Theme.cShadow, 0.52)
            opacity: root.shown ? 1 : 0

            MouseArea {
                anchors.fill: parent
                onClicked: root.cancel()
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durShort
                }
            }
        }

        // Keyboard handler + centered Lucid dialog card
        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.cancel()
            Keys.onReturnPressed: {
                if (root.activeTab === "region")
                    root.regionPicking = true;
                else if (root.canShare)
                    root.submitSelection(root.selectedType, root.selectedValue);
            }
            Keys.onEnterPressed: {
                if (root.activeTab === "region")
                    root.regionPicking = true;
                else if (root.canShare)
                    root.submitSelection(root.selectedType, root.selectedValue);
            }

            Rectangle {
                id: card

                anchors.centerIn: parent
                width: Math.min(parent.width - Theme.dp(64), Theme.dp(740))
                height: Math.min(parent.height - Theme.dp(80), Theme.dp(560))
                radius: Theme.shapeXl
                color: Theme.bg
                border.width: 1
                border.color: Theme.outline
                scale: root.shown ? 1 : 0.94
                opacity: root.shown ? 1 : 0
                clip: true

                // Block clicks from reaching the scrim
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    z: -1
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.durDefaultSpatial
                        easing.type: Easing.Bezier
                        easing.bezierCurve: Theme.curveFastSpatial
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durShort
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // Header
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Theme.dp(76)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.dp(24)
                            anchors.rightMargin: Theme.dp(18)
                            spacing: Theme.dp(14)

                            Rectangle {
                                Layout.preferredWidth: Theme.dp(42)
                                Layout.preferredHeight: Theme.dp(42)
                                radius: Theme.shapeMd
                                color: Theme.primaryContainer

                                Icon {
                                    anchors.centerIn: parent
                                    name: "screen_share"
                                    size: Theme.dp(22)
                                    fill: 1
                                    color: Theme.fgPrimaryContainer
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Theme.dp(2)

                                LText {
                                    text: "Select what to share"
                                    role: "titleLarge"
                                    color: Theme.text
                                }

                                LText {
                                    text: "Choose a monitor, window, workspace, or region to share."
                                    role: "bodySmall"
                                    color: Theme.subtext
                                }
                            }

                            IconButton {
                                icon: "close"
                                variant: "standard"
                                size: "s"
                                onClicked: root.cancel()
                            }
                        }
                    }

                    // M3 Primary Tabs
                    Tabs {
                        id: tabs

                        Layout.fillWidth: true
                        Layout.leftMargin: Theme.dp(16)
                        Layout.rightMargin: Theme.dp(16)
                        inline: true
                        options: root.tabOptions
                        current: root.activeTab
                        onPicked: key => {
                            root.activeTab = key;
                            if (key === "monitors" && root.monitorItems.length > 0 && root.selectedType !== "screen") {
                                root.selectItem("screen", root.monitorItems[0].name);
                            } else if (key === "windows" && root.windowItems.length > 0 && root.selectedType !== "window") {
                                root.selectItem("window", root.windowItems[0].id);
                            } else if (key === "workspaces" && root.workspaceItems.length > 0 && root.selectedType !== "workspace-id") {
                                root.selectItem("workspace-id", root.workspaceItems[0].id);
                            }
                        }
                    }

                    // Tab content area
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: Theme.dp(18)

                        // MONITORS TAB
                        Flickable {
                            visible: root.activeTab === "monitors"
                            anchors.fill: parent
                            contentHeight: monGrid.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            GridLayout {
                                id: monGrid

                                width: parent.width
                                columns: root.monitorItems.length <= 1 ? 1 : 2
                                columnSpacing: Theme.dp(14)
                                rowSpacing: Theme.dp(14)

                                Repeater {
                                    model: root.monitorItems

                                    delegate: Item {
                                        id: monCard

                                        required property var modelData
                                        readonly property bool selected: root.selectedType === "screen" && root.selectedValue === modelData.name

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: Theme.dp(220)

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: Theme.shapeLg
                                            color: monCard.selected ? Theme.secondaryContainer : Theme.surfaceHigh
                                            border.width: monCard.selected ? 2 : 1
                                            border.color: monCard.selected ? Theme.primary : Theme.outline

                                            Behavior on color {
                                                ColorAnimation { duration: Theme.durDefaultEffects }
                                            }
                                            Behavior on border.color {
                                                ColorAnimation { duration: Theme.durDefaultEffects }
                                            }
                                        }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: Theme.dp(10)
                                            spacing: Theme.dp(10)

                                            // Live monitor preview
                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: Theme.shapeMd
                                                color: Theme.bgSunken
                                                clip: true

                                                ScreencopyView {
                                                    anchors.centerIn: parent
                                                    constraintSize.width: parent.width
                                                    constraintSize.height: parent.height
                                                    captureSource: monCard.modelData.screen
                                                    live: pickerWindow.visible && root.activeTab === "monitors"
                                                    visible: hasContent
                                                }

                                                Icon {
                                                    anchors.centerIn: parent
                                                    visible: !monCard.modelData.screen
                                                    name: "monitor"
                                                    size: Theme.dp(36)
                                                    color: Theme.subtext
                                                }

                                                // Monitor name badge
                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.top: parent.top
                                                    anchors.margins: Theme.dp(8)
                                                    height: Theme.dp(24)
                                                    width: monBadgeText.implicitWidth + Theme.dp(14)
                                                    radius: Theme.pill(height)
                                                    color: Theme.alpha(Theme.bg, 0.85)

                                                    LText {
                                                        id: monBadgeText
                                                        anchors.centerIn: parent
                                                        text: monCard.modelData.name
                                                        role: "labelSmall"
                                                        color: Theme.text
                                                    }
                                                }

                                                // Selected check badge
                                                Rectangle {
                                                    visible: monCard.selected
                                                    anchors.right: parent.right
                                                    anchors.top: parent.top
                                                    anchors.margins: Theme.dp(8)
                                                    width: Theme.dp(24)
                                                    height: Theme.dp(24)
                                                    radius: Theme.dp(12)
                                                    color: Theme.primary

                                                    Icon {
                                                        anchors.centerIn: parent
                                                        name: "check"
                                                        size: Theme.dp(16)
                                                        color: Theme.fgPrimary
                                                    }
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.leftMargin: Theme.dp(4)
                                                Layout.rightMargin: Theme.dp(4)
                                                spacing: 1

                                                LText {
                                                    Layout.fillWidth: true
                                                    text: monCard.modelData.desc
                                                    role: "titleSmall"
                                                    color: monCard.selected ? Theme.fgSecondaryContainer : Theme.text
                                                    elide: Text.ElideRight
                                                }

                                                LText {
                                                    Layout.fillWidth: true
                                                    text: monCard.modelData.w + " × " + monCard.modelData.h + "  •  [" + monCard.modelData.x + ", " + monCard.modelData.y + "]"
                                                    role: "labelSmall"
                                                    tabular: true
                                                    color: monCard.selected ? Theme.fgSecondaryContainer : Theme.subtext
                                                    opacity: 0.82
                                                }
                                            }
                                        }

                                        StateLayer {
                                            radius: Theme.shapeLg
                                            tint: Theme.primary
                                            onClicked: root.selectItem("screen", monCard.modelData.name)
                                            onDoubleClicked: root.submitSelection("screen", monCard.modelData.name)
                                        }
                                    }
                                }
                            }
                        }

                        // WINDOWS TAB
                        Item {
                            visible: root.activeTab === "windows"
                            anchors.fill: parent

                            LText {
                                visible: root.windowItems.length === 0
                                anchors.centerIn: parent
                                text: "No shareable windows found."
                                role: "bodyMedium"
                                color: Theme.subtext
                            }

                            Flickable {
                                visible: root.windowItems.length > 0
                                anchors.fill: parent
                                contentHeight: winGrid.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                GridLayout {
                                    id: winGrid

                                    width: parent.width
                                    columns: 2
                                    columnSpacing: Theme.dp(12)
                                    rowSpacing: Theme.dp(12)

                                    Repeater {
                                        model: root.windowItems

                                        delegate: Item {
                                            id: winCard

                                            required property var modelData
                                            readonly property bool selected: root.selectedType === "window" && root.selectedValue === modelData.id
                                            readonly property var toplevel: root.findToplevel(modelData)

                                            Layout.fillWidth: true
                                            Layout.preferredHeight: Theme.dp(178)

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: Theme.shapeLg
                                                color: winCard.selected ? Theme.secondaryContainer : Theme.surfaceHigh
                                                border.width: winCard.selected ? 2 : 1
                                                border.color: winCard.selected ? Theme.primary : Theme.outline

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.durDefaultEffects }
                                                }
                                            }

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: Theme.dp(10)
                                                spacing: Theme.dp(8)

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    radius: Theme.shapeMd
                                                    color: Theme.bgSunken
                                                    clip: true

                                                    ScreencopyView {
                                                        id: winPreview
                                                        anchors.centerIn: parent
                                                        constraintSize.width: parent.width
                                                        constraintSize.height: parent.height
                                                        captureSource: winCard.toplevel ? winCard.toplevel.wayland : null
                                                        live: pickerWindow.visible && root.activeTab === "windows"
                                                        visible: hasContent
                                                    }

                                                    Icon {
                                                        anchors.centerIn: parent
                                                        visible: !winPreview.visible
                                                        name: "window"
                                                        size: Theme.dp(32)
                                                        color: Theme.subtext
                                                        opacity: 0.65
                                                    }

                                                    Rectangle {
                                                        visible: winCard.selected
                                                        anchors.right: parent.right
                                                        anchors.top: parent.top
                                                        anchors.margins: Theme.dp(6)
                                                        width: Theme.dp(22)
                                                        height: Theme.dp(22)
                                                        radius: Theme.dp(11)
                                                        color: Theme.primary

                                                        Icon {
                                                            anchors.centerIn: parent
                                                            name: "check"
                                                            size: Theme.dp(14)
                                                            color: Theme.fgPrimary
                                                        }
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    Layout.leftMargin: Theme.dp(4)
                                                    Layout.rightMargin: Theme.dp(4)
                                                    spacing: 1

                                                    LText {
                                                        Layout.fillWidth: true
                                                        text: winCard.modelData.title
                                                        role: "titleSmall"
                                                        color: winCard.selected ? Theme.fgSecondaryContainer : Theme.text
                                                        elide: Text.ElideRight
                                                    }

                                                    LText {
                                                        Layout.fillWidth: true
                                                        text: winCard.modelData.appClass
                                                        role: "labelSmall"
                                                        color: winCard.selected ? Theme.fgSecondaryContainer : Theme.subtext
                                                        opacity: 0.8
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }

                                            StateLayer {
                                                radius: Theme.shapeLg
                                                tint: Theme.primary
                                                onClicked: root.selectItem("window", winCard.modelData.id)
                                                onDoubleClicked: root.submitSelection("window", winCard.modelData.id)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // WORKSPACES TAB
                        Flickable {
                            visible: root.activeTab === "workspaces"
                            anchors.fill: parent
                            contentHeight: wsCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Column {
                                id: wsCol

                                width: parent.width
                                spacing: Theme.dp(3)

                                Repeater {
                                    model: root.workspaceItems

                                    delegate: Item {
                                        id: wsWrap

                                        required property var modelData
                                        required property int index
                                        readonly property bool selected: root.selectedType === "workspace-id" && root.selectedValue === modelData.id

                                        width: wsCol.width
                                        height: wsItem.implicitHeight

                                        property double lastClickMs: 0

                                        ListItem {
                                            id: wsItem

                                            anchors.fill: parent
                                            headline: "Workspace " + wsWrap.modelData.name
                                            supporting: wsWrap.modelData.outputs.length > 0 ? ("Monitor: " + wsWrap.modelData.outputs.join(", ")) : ("ID " + wsWrap.modelData.id)
                                            icon: "workspaces"
                                            selected: wsWrap.selected
                                            first: wsWrap.index === 0
                                            last: wsWrap.index === root.workspaceItems.length - 1
                                            onClicked: {
                                                var now = Date.now();
                                                if (wsWrap.selected && (now - wsWrap.lastClickMs) < 350) {
                                                    root.submitSelection("workspace-id", wsWrap.modelData.id);
                                                } else {
                                                    wsWrap.lastClickMs = now;
                                                    root.selectItem("workspace-id", wsWrap.modelData.id);
                                                }
                                            }

                                            trailing: Icon {
                                                visible: wsWrap.selected
                                                anchors.centerIn: parent
                                                name: "check"
                                                size: Theme.dp(20)
                                                color: Theme.primary
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // REGION TAB
                        Item {
                            visible: root.activeTab === "region"
                            anchors.fill: parent

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: Math.min(parent.width - Theme.dp(32), Theme.dp(420))
                                spacing: Theme.dp(14)

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: Theme.dp(64)
                                    height: Theme.dp(64)
                                    radius: Theme.shapeLg
                                    color: Theme.secondaryContainer

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "screenshot_region"
                                        size: Theme.dp(32)
                                        color: Theme.fgSecondaryContainer
                                    }
                                }

                                LText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "Select a screen region"
                                    role: "titleMedium"
                                    color: Theme.text
                                }

                                LText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                    text: "The picker will hide while you click and drag across any monitor. Press Esc to return."
                                    role: "bodySmall"
                                    color: Theme.subtext
                                }

                                Button {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.topMargin: Theme.dp(6)
                                    variant: "tonal"
                                    size: "m"
                                    icon: "crop"
                                    text: "Select region"
                                    onClicked: root.regionPicking = true
                                }
                            }
                        }
                    }

                    Divider {
                        Layout.fillWidth: true
                    }

                    // Footer
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Theme.dp(68)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.dp(24)
                            anchors.rightMargin: Theme.dp(24)
                            spacing: Theme.dp(12)

                            RowLayout {
                                visible: root.allowToken
                                spacing: Theme.dp(10)

                                Switch {
                                    checked: root.rememberChoice
                                    onToggled: v => root.rememberChoice = v
                                }

                                LText {
                                    text: "Remember this choice"
                                    role: "bodyMedium"
                                    color: Theme.subtext

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.rememberChoice = !root.rememberChoice
                                    }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Button {
                                variant: "text"
                                size: "s"
                                text: "Cancel"
                                onClicked: root.cancel()
                            }

                            Button {
                                visible: root.activeTab !== "region"
                                variant: "filled"
                                size: "s"
                                icon: "screen_share"
                                text: "Share"
                                disabled: !root.canShare
                                onClicked: root.submitSelection(root.selectedType, root.selectedValue)
                            }
                        }
                    }
                }
            }
        }

        BackgroundEffect.blurRegion: (Theme.blurAmount > 0 && root.shown && !root.regionPicking) ? cardBlurRegion : null

        Region {
            id: cardBlurRegion

            x: Math.ceil(card.x - 0.002)
            y: Math.ceil(card.y - 0.002)
            width: Math.max(0, Math.floor(card.x + card.width + 0.002) - Math.ceil(card.x - 0.002))
            height: Math.max(0, Math.floor(card.y + card.height + 0.002) - Math.ceil(card.y - 0.002))
            radius: Theme.shapeXl
        }
    }
}
