// charmbian: Firefox on two slow cores, 2 GB of RAM and no usable GPU.
pref("dom.ipc.processCount", 2);
pref("dom.ipc.processCount.webIsolated", 1);
pref("fission.autostart", false);
pref("browser.tabs.unloadOnLowMemory", true);
pref("browser.sessionstore.restore_on_demand", true);
pref("browser.sessionstore.interval", 60000);
pref("gfx.webrender.software", true);
pref("toolkit.cosmeticAnimations.enabled", false);
pref("general.smoothScroll", false);
pref("browser.cache.disk.capacity", 262144);
pref("browser.newtabpage.activity-stream.feeds.topsites", false);
pref("browser.newtabpage.activity-stream.feeds.section.topstories", false);
