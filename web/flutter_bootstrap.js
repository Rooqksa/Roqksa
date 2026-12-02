
{{flutter_js}}
{{flutter_build_config}}

(() => {
  const buildVersion = {{flutter_service_worker_version}};
  if (buildVersion) {
    for (const build of _flutter.buildConfig.builds) {
      if (build.mainJsPath) {
        // Scope the entrypoint cache to this build rather than the shared filename.
        const entrypoint = new URL(build.mainJsPath, document.baseURI);
        entrypoint.searchParams.set("roqksa-build", buildVersion);
        build.mainJsPath = entrypoint.href;
      }
    }
  }
  _flutter.loader.load({
    serviceWorkerSettings: { serviceWorkerVersion: buildVersion }
  });
})();
