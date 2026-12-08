#!/usr/bin/env bash

set -o xtrace -o nounset -o pipefail -o errexit

export CARGO_PROFILE_RELEASE_STRIP=symbols
export CARGO_PROFILE_RELEASE_LTO=fat
# link against conda-forge's zstd instead of building the vendored C sources
export ZSTD_SYS_USE_PKG_CONFIG=1
export PKG_CONFIG_ALLOW_CROSS=1
export PKG_CONFIG_PATH="${PREFIX}/lib/pkgconfig"

cargo-bundle-licenses \
    --format yaml \
    --output THIRDPARTY.yml

pushd frontend
pnpm install
pnpm-licenses generate-disclaimer --prod --output-file=../THIRDPARTY-frontend.yml
popd

# native extensions currently not available on other platforms
# https://github.com/benfred/py-spy/issues/729, https://github.com/benfred/py-spy/pull/330
if [[ "$target_platform" == linux-64 ]]
then
    export RUSTFLAGS="-C link-arg=-Wl,-rpath-link,${PREFIX}/lib -L${PREFIX}/lib"
    cargo auditable install --no-track --locked --features unwind --root "$PREFIX" --path .
elif [[ "$target_platform" == linux* ]]
then
    export RUSTFLAGS="-C link-arg=-Wl,-rpath-link,${PREFIX}/lib -L${PREFIX}/lib"
    if [[ "$target_platform" == linux-ppc64le ]]
    then
        # rustc links with its bundled rust-lld, which can't handle the ppc64le
        # relocations in ring's GCC-compiled objects; use GNU ld instead
        export RUSTFLAGS="${RUSTFLAGS} -C link-arg=-fuse-ld=bfd"
    fi
    cargo auditable install --no-track --locked --root "$PREFIX" --path .
else
    cargo auditable install --no-track --locked --root "$PREFIX" --path .
fi
