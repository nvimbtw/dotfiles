let port;

function connect() {
    if (port)
        return;

    port = chrome.runtime.connectNative("local.marble.tablet_tabs");
    port.onDisconnect.addListener(() => {
        void chrome.runtime.lastError;
        port = undefined;
    });
    port.onMessage.addListener(async request => {
        try {
            const window = await chrome.windows.getLastFocused({windowTypes: ["normal"]});
            const tabs = await chrome.tabs.query({windowId: window.id});
            if (request.action === "select") {
                if (!tabs.some(tab => tab.id === request.id))
                    throw new Error("Tab is no longer in this window");
                await chrome.tabs.update(request.id, {active: true});
                port?.postMessage({ok: true});
            } else if (request.action === "list") {
                port?.postMessage({tabs: tabs.map(tab => ({
                    id: tab.id, title: tab.title, active: tab.active
                }))});
            }
        } catch {
            port?.postMessage({error: "Browser tab unavailable"});
        }
    });
}

chrome.runtime.onStartup.addListener(connect);
chrome.runtime.onInstalled.addListener(connect);
chrome.windows.onFocusChanged.addListener(id => {
    if (id !== chrome.windows.WINDOW_ID_NONE)
        connect();
});
connect();
