# wow-ui-sim for tools/preview.ps1 on computers without the simulator and without the game.
# Holds the official release for both clients and the interface files of Blizzard that they need, so that it runs offline.
# The version is set by preview.ps1, which also builds the image when it is missing.
FROM ubuntu:26.04
ARG SIM_VERSION
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git jq libicu78 libudev1 libasound2t64 \
        libvulkan1 mesa-vulkan-drivers fonts-dejavu-core \
    && rm -rf /var/lib/apt/lists/*

RUN set -e; for client in retail forever; do \
        case $client in retail) infix= ;; *) infix=$client- ;; esac; \
        mkdir -p /opt/$client; \
        curl -fsSL -o /tmp/sim.tar.gz "https://github.com/Osso/wow-ui-sim/releases/download/v$SIM_VERSION/wow-ui-sim-v$SIM_VERSION-${infix}linux-x86_64.tar.gz"; \
        tar xzf /tmp/sim.tar.gz -C /opt/$client --strip-components=1; \
        rm /tmp/sim.tar.gz; \
    done

# No game: no CASC storage, no sound, no graphics card. The caches are in HOME.
ENV HOME=/cache WOW_SIM_CASC=0 WOW_SIM_NO_SOUND=1 WOW_SIM_SOFTWARE_RENDER=1

# Forever: the simulator cannot download these files itself. Same steps and checks as in the Dockerfile of wow-ui-sim.
RUN set -e; \
    data="https://raw.githubusercontent.com/Osso/wow-ui-sim/v$SIM_VERSION/data"; \
    curl -fsSL -o /tmp/pin.json "$data/blizzard-ui-builds/wowforever.json"; \
    curl -fsSL -o /tmp/files.txt "$data/blizzard-ui-files/wowforever.txt"; \
    version=$(jq -er .version /tmp/pin.json); revision=$(jq -er .gethe_revision /tmp/pin.json); \
    git init -q /tmp/ui; cd /tmp/ui; \
    git remote add origin https://github.com/Gethe/wow-ui-source.git; \
    git fetch -q --depth=1 origin "$revision"; \
    git sparse-checkout set --cone Interface/AddOns; \
    git checkout -q --detach FETCH_HEAD; \
    test "$(git show HEAD:version.txt | tr -d '\r')" = "$version"; \
    git ls-tree -r --name-only HEAD Interface/AddOns/ | cut -d/ -f3- | LC_ALL=C sort > /tmp/actual.txt; \
    LC_ALL=C sort /tmp/files.txt | cmp - /tmp/actual.txt; \
    target=/cache/.cache/wow-ui-sim/blizzard-ui/wowforever; mkdir -p "$target"; \
    mv Interface/AddOns "$target/AddOns"; \
    printf 'profile=wowforever\nversion=%s\nsource=gethe-image-build\ngethe_revision=%s\nmanifest_sha256=%s\nfallback=none\n' \
        "$version" "$revision" "$(sha256sum /tmp/files.txt | cut -d' ' -f1)" > "$target/AddOns/.wow-ui-sim-blizzard-ui-provenance"; \
    touch "$target/AddOns/.wow-ui-sim-blizzard-ui-complete"; \
    rm -rf /tmp/ui /tmp/pin.json /tmp/files.txt /tmp/actual.txt

# Retail downloads its files at the first start. The runs also fill the bytecode cache; any user may write to it.
RUN set -e; mkdir -p /tmp/none /tmp/wtf; for client in retail forever; do \
        /opt/$client/wow-sim --addons-path /tmp/none --session-wtf-path /tmp/wtf --no-saved-vars --allow-ui-version-mismatch \
            screenshot --png -o /tmp/warmup.png > /tmp/log 2>&1 || { tail -30 /tmp/log; exit 1; }; \
        test -s /tmp/warmup.png; rm /tmp/warmup.png; \
    done; \
    rm -rf /tmp/none /tmp/wtf /tmp/log; chmod -R a+rwX /cache
