{{flutter_js}}
{{flutter_build_config}}

(() => {
  const buildVersion = {{flutter_service_worker_version}};
  const loadedBootstrap = document.currentScript?.textContent?.trim();
  if (buildVersion) {
    for (const build of _flutter.buildConfig.builds) {
      if (build.mainJsPath) {
        const entrypoint = new URL(build.mainJsPath, document.baseURI);
        entrypoint.searchParams.set("roqksa-build", buildVersion);
        build.mainJsPath = entrypoint.href;
      }
    }
  }

  _flutter.loader.load(
    buildVersion ? { serviceWorkerSettings: { serviceWorkerVersion: buildVersion } } : {}
  );

  if (!loadedBootstrap) return;
  let lastCheck = 0;
  let updateButton;

  async function checkForUpdate() {
    if (document.hidden || updateButton || Date.now() - lastCheck < 45000) return;
    lastCheck = Date.now();
    const url = new URL("flutter_bootstrap.js", document.baseURI);
    // A release check must go to the network even under an older Flutter worker.
    url.searchParams.set("roqksa-release-check", lastCheck);
    try {
      const response = await fetch(url, { cache: "no-store" });
      if (!response.ok) return;
      const currentBootstrap = (await response.text()).trim();
      if (!currentBootstrap.includes("_flutter.buildConfig") || currentBootstrap === loadedBootstrap) return;
    } catch (_) {
      return;
    }

    updateButton = document.createElement("button");
    updateButton.type = "button";
    updateButton.textContent = "تحديث التطبيق";
    updateButton.style.cssText =
      "position:fixed;z-index:2147483647;inset-inline-start:12px;" +
      "top:calc(env(safe-area-inset-top, 0px) + 12px);padding:10px 14px;" +
      "border:1px solid #dcab78;border-radius:20px;background:#24181e;" +
      "color:#ffebd9;font:600 14px system-ui;cursor:pointer";
    updateButton.addEventListener("click", () => {
      const freshPage = new URL(location.href);
      freshPage.searchParams.set("roqksa-refresh", Date.now());
      location.replace(freshPage.href);
    });
    document.body.append(updateButton);
  }

  document.addEventListener("visibilitychange", checkForUpdate);
  window.addEventListener("pageshow", checkForUpdate);
  window.setInterval(checkForUpdate, 90000);
})();
