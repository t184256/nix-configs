final: prev: {
  pi-web-access = prev.buildNpmPackage {
    pname = "pi-web-access";
    version = "0.48.0";

    src = prev.fetchFromGitHub {
      owner = "nicobailon";
      repo = "pi-web-access";
      rev = "v0.48.0";
      hash = "sha256-kvxwqQzvUEvBU8URxTCe4hGbWiUa41TbsdtdiM6+GqE=";
    };

    # fetcher v1 misses the nested @earendil-works entries in the lockfile
    npmDepsFetcherVersion = 2;
    npmDepsHash = "sha256-6H9htKfObygFn6ZUOz6NwzsSXdSSYCXlkZYSc1Mq4oM=";
    patches = [
      ./seven-queries.patch
      ./ten-results.patch  # depends on seven-queries.patch
      ./searxng-categories.patch
      ./searxng-api-key-from-env.patch
      ./searxng-host-check.patch
    ];
    dontNpmBuild = true;
    passthru.piEntry = "lib/node_modules/pi-web-access";
  };
}
