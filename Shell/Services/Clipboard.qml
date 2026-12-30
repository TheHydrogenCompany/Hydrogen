pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.Settings.User as UserSettings

Singleton {
    id: clipboard

    property bool available: false
    property bool loading: false
    property string error: ""
    property var history: []             // cliphist entries, including binary image MIME types
    property int maxItems: UserSettings.Clipboard.maxItems

    function refresh() {
        if (!available) {
            loading = false
            return
        }
        if (listProcess.running)
            return
        loading = true
        error = ""
        listProcess.running = true
    }

    function copyItem(itemId, mimeType) {
        if (!available || !itemId) return
        const type = mimeType || "text/plain;charset=utf-8"
        Quickshell.execDetached(["sh", "-c", "cliphist decode \"$1\" | wl-copy --type \"$2\"", "sh", String(itemId), type])
    }

    function deleteItem(itemId) {
        if (!available || !itemId || deleteProcess.running) return
        deleteProcess.command = ["sh", "-c", "printf \"%s\\t\\n\" \"$1\" | cliphist delete", "sh", String(itemId)]
        deleteProcess.running = true
    }

    function clearHistory() {
        if (!available || clearProcess.running) return
        clearProcess.running = true
    }

    Process {
        id: checkProcess
        command: ["sh", "-c", "command -v cliphist >/dev/null 2>&1 && command -v wl-copy >/dev/null 2>&1"]
        onExited: (code, status) => {
            clipboard.available = (code === 0)
            if (clipboard.available) {
                clipboard.error = ""
                clipboard.refresh()
            } else {
                clipboard.loading = false
                clipboard.error = "cliphist or wl-copy not installed"
            }
        }
    }

    Process {
        id: listProcess
        command: ["cliphist", "list", "-fields", "id,format,preview"]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n").filter(line => line.trim().length > 0)
                const parsed = []
                const limit = Math.min(lines.length, clipboard.maxItems)

                for (let i = 0; i < limit; i++) {
                    const line = lines[i]
                    const tabIdx = line.indexOf("\t")
                    if (tabIdx !== -1) {
                        const id = line.slice(0, tabIdx)
                        const rest = line.slice(tabIdx + 1)
                        const formatEnd = rest.indexOf("\t")
                        let format = formatEnd < 0 ? "" : rest.slice(0, formatEnd)
                        let preview = formatEnd < 0 ? rest : rest.slice(formatEnd + 1)
                        // Some cliphist versions omit the format field and put the
                        // MIME hint inside their binary preview label instead.
                        if (!format) {
                            const binaryFormat = preview.match(/\[\[ binary data .*?\b(png|jpe?g|gif|webp)\b/i)
                            if (binaryFormat) format = binaryFormat[1]
                        }
                        const extensions = { png: "image/png", jpg: "image/jpeg", jpeg: "image/jpeg", gif: "image/gif", webp: "image/webp" }
                        const mimeType = String(format).startsWith("image/") ? String(format).toLowerCase() : (extensions[String(format).toLowerCase()] || "")
                        const ext = String(format).toLowerCase().replace(/[^a-z0-9]/g, "")
                        const previewPath = mimeType ? "/tmp/qs-cliphist-" + id + "." + ext : ""
                        if (mimeType) preview = "Image · " + mimeType
                        parsed.push({ id: id, preview: preview, raw: line, format: format, mimeType: mimeType, isImage: mimeType.startsWith("image/"), previewPath: previewPath })
                    }
                }

                const images = parsed.filter(item => item.isImage)
                if (images.length) {
                    clipboard.pendingHistory = parsed
                    imagePreviewProcess.command = ["python3", "-c",
                        "import json,subprocess,sys; items=json.loads(sys.argv[1]);\n" +
                        "for x in items:\n" +
                        "  f=open(x['previewPath'],'wb'); subprocess.run(['cliphist','decode',x['id']],stdout=f,stderr=subprocess.DEVNULL); f.close()",
                        JSON.stringify(images)]
                    imagePreviewProcess.running = true
                } else {
                    clipboard.history = parsed
                    clipboard.loading = false
                }
            }
        }

        onExited: (code, status) => {
            if (code !== 0) {
                clipboard.loading = false
                clipboard.error = "cliphist list failed with exit code " + code
            }
        }
    }

    Process {
        id: deleteProcess
        onExited: clipboard.refresh()
    }

    property var pendingHistory: []
    Process {
        id: imagePreviewProcess
        onExited: {
            clipboard.history = clipboard.pendingHistory
            clipboard.loading = false
        }
    }

    Process {
        id: clearProcess
        command: ["cliphist", "wipe"]
        onExited: {
            clipboard.history = []
            clipboard.refresh()
        }
    }

    Component.onCompleted: checkProcess.running = true
}
