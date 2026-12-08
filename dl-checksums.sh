#!/usr/bin/env sh
set -e
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT
MIRROR=https://github.com/carvel-dev/kapp/releases/download

fetch() {
    curl -fsSL --proto '=https' --tlsv1.2 -o "$1" "$2"
}

# https://github.com/carvel-dev/kapp/releases/download/v0.66.2/kapp-darwin-amd64
# dl <ver> <checksums file, may not exist> <os> <arch> [dotexe] [optional]
# an "optional" platform is skipped (with a note on stderr) when the release
# does not publish it; every other platform must be present
dl()
{
    ver=$1
    lchecksums=$2
    os=$3
    arch=$4
    dotexe=${5:-}
    optional=${6:-}
    platform="${os}-${arch}"
    file="kapp-${platform}${dotexe}"
    url="${MIRROR}/v${ver}/${file}"
    if [ -e "$lchecksums" ]; then
        # releases from 0.46.0 on publish checksums.txt (some list ./<file>)
        sum=$(awk -v f="$file" '$2 == f || $2 == "*" f || $2 == "./" f {print $1}' "$lchecksums")
    else
        lfile="${DIR}/kapp-${ver}-${platform}${dotexe}"
        if fetch "$lfile" "$url"; then
            sum=$(sha256sum "$lfile" | awk '{print $1}')
            rm -f "$lfile"
        else
            sum=
        fi
    fi
    if [ -z "$sum" ] && [ -n "$optional" ]; then
        echo "skipping ${url}: not published for v${ver}" >&2
        return 0
    fi
    if ! printf '%s' "$sum" | grep -Eq '^[0-9a-f]{64}$'; then
        echo "no valid sha256 for ${url}: '${sum}'" >&2
        exit 1
    fi
    printf "    # %s\n" "$url"
    printf "    %s: sha256:%s\n" "$platform" "$sum"
}

dl_ver ()
{
    ver=$1
    lchecksums="${DIR}/kapp-${ver}-checksums.txt"
    fetch "$lchecksums" "${MIRROR}/v${ver}/checksums.txt" 2>/dev/null || rm -f "$lchecksums"
    printf "  '%s':\n" "$ver"
    dl "$ver" "$lchecksums" darwin amd64
    # darwin-arm64 is published from 0.46.0 on
    dl "$ver" "$lchecksums" darwin arm64 "" optional
    dl "$ver" "$lchecksums" linux amd64
    dl "$ver" "$lchecksums" linux arm64
    dl "$ver" "$lchecksums" windows amd64 .exe
}

for v in "${@:-0.66.3}"; do
    dl_ver "$v"
done
