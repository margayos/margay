#!/usr/bin/env bash
# Bring out an update for installed systems. Runs on MargayOS or Arch as a normal user, without sudo.
#   tools/release.sh build               builds all our packages in a closed box and signs them. Nothing leaves this computer
#   tools/release.sh test                puts them online for the test channel
#   tools/release.sh stable              gives everybody exactly the files that the test channel has now
#   tools/release.sh back test|stable    the newest update is bad: the one before it counts again
#   tools/release.sh status              what is online, and whether there is something newer of the packages we take from others
# First raise pkgrel or pkgver of every package you changed, or nobody gets it. Only what is committed goes in.
# The signing key's password is asked for, or read from the file named in MARGAY_PASSWORD_FILE. MARGAY_YES=1: don't ask before going online.
# MARGAY_TO=OWNER/REPOSITORY: put it there instead, for the last update at an old address after a move.
# GitHub shows a neutral helper as the one who did it, see docs/building.md. MARGAY_OWN_NAME=1: your own account instead.
set -euo pipefail; export LC_ALL=C.UTF-8
cd "$(dirname "$0")/.."
home=$(dirname "$(realpath "$(git rev-parse --git-common-dir)")") # the main checkout has the keys and the output, also for other worktrees
export GNUPGHOME=${MARGAY_KEYS:-$home/keys}/gnupg
out=$(realpath -m "${MARGAY_OUT:-$home/../out}/update"); mkdir -p "$out/sources"
tmp=$(mktemp -d); trap 'gpgconf --kill gpg-agent 2>/dev/null || true; rm -rf "$tmp" "$out"/box.*' EXIT # and forget the password
die() { echo "$*" >&2; exit 1; }
ask() { [[ ${MARGAY_YES:-} ]] || { read -rp "$1 [y/N] " a && [[ $a == [yY]* ]]; } || die "Nothing was changed."; }
address() { awk -v c="$1" '$1 == c { print $2 }' packages/margay-system/root/usr/share/margay/channel; }
repo() { [[ $(address "$1") =~ ^https://github\.com/([^/]+/[^/]+)/releases/latest/download$ ]] && echo "${BASH_REMATCH[1]}" || die "No GitHub address for '$1' in packages/margay-system/root/usr/share/margay/channel"; }
signed() { gpgv -q --keyring "$PWD/packages/margay-keyring/margay.gpg" "$1.sig" "$1" 2>/dev/null; } # by one of the keys installed systems trust
sums() { (cd "$1"; sha256sum -- * | sed 's/ [ *]/ /') | sort; }
online() { gh release view ${2:+"$2"} -R "$1" --json assets --jq '.assets[] | (.digest | ltrimstr("sha256:")) + " " + .name' | sort; }
newest() { gh release view -R "$1" --json tagName --jq .tagName 2>/dev/null || true; }
b64() { openssl base64 -A | tr +/ -_ | tr -d =; }
helper() { # REPOSITORY: from here on `gh` works as the helper (a "GitHub App" of the organisation). It proves with its key who it is, and gets a pass for one hour
    local k=${MARGAY_KEYS:-$home/keys}/github-app a=https://api.github.com now j i; [[ ! ${MARGAY_OWN_NAME:-} ]] || return 0
    [[ -s $k.pem && -s $k.id ]] || die "$k.pem is missing. Without the helper your own GitHub name would be on the update, for good. See docs/building.md"
    now=$(date +%s); j=$(printf '{"alg":"RS256","typ":"JWT"}' | b64).$(printf '{"iat":%d,"exp":%d,"iss":"%s"}' $((now - 60)) $((now + 300)) "$(< "$k.id")" | b64)
    j="Authorization: Bearer $j.$(printf %s "$j" | openssl dgst -sha256 -sign "$k.pem" | b64)"
    i=$(curl -sfL -m 20 -H @- "$a/repos/$1/installation" <<< "$j" | jq -re .id) || die "GitHub does not let the helper into $1. Is it installed there, and does its key still count?"
    GH_TOKEN=$(curl -sfL -m 20 -X POST -H @- "$a/app/installations/$i/access_tokens" <<< "$j" | jq -re .token) || die "GitHub gave the helper no pass. Try again later."
    export GH_TOKEN
}

box() { # FOLDER COMMAND...: sees the programs of this computer and FOLDER, nothing else. So no build can touch your files or keys, and no package tells about this computer
    local dir=$1; shift
    bwrap --unshare-all --die-with-parent --new-session --clearenv --setenv PATH /usr/bin --setenv HOME /tmp --setenv LC_ALL C.UTF-8 --setenv SOURCE_DATE_EPOCH "$when" --setenv SRCDEST /sources \
        --proc /proc --dev /dev --tmpfs /tmp --dir /var/lib/pacman/local --ro-bind /usr /usr --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib /lib64 \
        --ro-bind /dev/null /etc/pacman.conf --ro-bind tools/makepkg.conf /etc/makepkg.conf --bind "$out/sources" /sources --bind "$dir" /build --chdir /build "${net[@]}" "$@"
}
build() {
    local p w f id key when net=() new=$tmp/new todo=() pw=()
    [[ -z $(git status --porcelain packages) ]] || { echo "Not committed, so not in this update:"; git status --short packages; }
    key=$(gpg --with-colons -K 2>/dev/null | awk -F: '/^fpr/ { print $10; exit }') || true
    grep -q "^${key:-none}:" packages/margay-keyring/margay-trusted || die "The key in $GNUPGHOME is not the one in packages/margay-keyring. See tools/keys.sh"
    mkdir "$new"
    for p in $(git ls-tree --name-only HEAD:packages); do
        id="$p $(git rev-parse "HEAD:packages/$p" HEAD:tools/makepkg.conf | paste -sd' ')"; f=$(sed -n "s/^$id //p" "$out/from" 2>/dev/null || true)
        if [[ $f ]] && signed "$out/files/$f"; then cp "$out/files/$f"{,.sig} "$new/"; echo "$id $f" >> "$tmp/from"; continue; fi # as it was
        echo "Building $p"; when=$(git log -1 --format=%ct -- "packages/$p")
        w=$(mktemp -d "$out/box.XXXX"); git archive "HEAD:packages/$p" | tar -x -C "$w"
        if grep -q '^source=' "$w/PKGBUILD"; then # only the download may use the internet
            net=(--share-net --ro-bind-try /etc/ssl /etc/ssl --ro-bind-try /etc/ca-certificates /etc/ca-certificates --ro-bind-try "$(realpath -m /etc/resolv.conf)" /etc/resolv.conf)
            box "$w" makepkg -d --verifysource &> "$tmp/log" || { cat "$tmp/log"; die "The files for $p could not be fetched"; }; net=()
        fi
        box "$w" makepkg -d &> "$tmp/log" || { cat "$tmp/log"; die "$p was not built"; }
        f=$(basename "$w"/*.pkg.tar.zst); mv "$w/$f" "$new/"; rm -rf "$w"; todo+=("$new/$f"); echo "$id $f" >> "$tmp/from"
    done
    if ((${#todo[@]} == 0)) && cmp -s "$tmp/from" "$out/from" && signed "$out/files/margay.db"; then echo "Nothing changed since the last build."; else
        (cd "$new"; repo-add -q margay.db.tar.gz ./*.pkg.tar.zst; for f in db files; do mv -f margay.$f.tar.gz margay.$f; done) # real files: web hosts don't keep links
        [[ ! ${MARGAY_PASSWORD_FILE:-} ]] || pw=(--batch --pinentry-mode loopback --passphrase-file "$MARGAY_PASSWORD_FILE"); export GPG_TTY=${GPG_TTY:-$(tty || true)}
        for f in "${todo[@]}" "$new"/margay.{db,files}; do gpg -q --yes "${pw[@]}" -u "$key" --detach-sign "$f" && signed "$f" || die "Not signed. Nothing was changed."; done
        git rev-parse HEAD > "$out/commit"; rm -rf "$out/files"; mv "$new" "$out/files"; mv "$tmp/from" "$out/from"
    fi
    chmod -R a+rX "$out/files"; ls -sh1 "$out/files"; echo "Ready in $out/files. Nothing was uploaded."
}
publish() { # CHANNEL TAG FOLDER NOTES. $bad: the update that is taken back with it
    local r url f i old; r=${MARGAY_TO:-$(repo "$1")}; url=https://github.com/$r/releases/latest/download; old=$(newest "$r")
    [[ $(gh release view "$2" -R "$r" --json isDraft --jq .isDraft 2>/dev/null) != false ]] || die "$r already has $2. If it was taken back: bring out a repaired one."
    for f in "$3"/*; do [[ $f == *.sig ]] || signed "$f" || die "Wrong signature: ${f##*/}"; done
    [[ $(gh api "repos/$r/immutable-releases" --jq .enabled) == true ]] || die "First switch on immutable releases in the settings of $r: then nobody can change an update after it is out."
    if [[ $old && ! ${bad:-} ]]; then
        [[ $(online "$r" "$old" | grep 'zst$') != "$(sums "$3" | grep 'zst$')" ]] || die "$r already has exactly these packages ($old)."
        f=$(join -j 2 -o 0,1.1,2.1 <(online "$r" "$old" | sort -k2) <(sums "$3" | sort -k2) | awk '/zst / && $2 != $3 { print $1 }')
        [[ -z $f ]] || die "Online with the same version but other content. Raise pkgrel, or nobody gets it: $f"
    fi
    echo "For $r, $2:"; (cd "$3"; ls -sh1 -- *.pkg.tar.zst); ask "Put this online for $([[ $1 == test ]] && echo "the test channel" || echo "everybody")?"
    for i in $(gh api "repos/$r/releases" --jq '.[] | select(.draft) | .id'); do gh api -X DELETE "repos/$r/releases/$i"; done # drafts, left behind by an upload that was cut off
    gh release create "$2" -R "$r" --draft --title "$2" --notes "$4" "$3"/* > /dev/null # as a draft that nobody sees ...
    [[ $(online "$r" "$2") == "$(sums "$3")" ]] || die "The upload is not complete. Nothing was changed; just start again."
    gh release edit "$2" -R "$r" --draft=false --latest > /dev/null # ... and then the whole set in one go
    [[ ! ${bad:-} ]] || gh release edit "$bad" -R "$r" --prerelease --title "$bad (taken back)" > /dev/null || echo "$bad is not marked as taken back. Do it by hand, as a pre-release: https://github.com/$r/releases/edit/$bad"
    echo "It is out. GitHub's address needs about two minutes to lead there. Waiting for that"
    for i in {1..180}; do
        for f in "$3"/{margay.db,*}; do [[ $(curl -sfL -m 60 "$url/${f##*/}" | sha256sum) == "$(sha256sum < "$f")" ]] || { sleep 5; continue 2; }; done
        echo "Online and checked: $url"; return
    done
    die "It is out, but $url does not give the new files. Look at https://github.com/$r/releases"
}
case "${1:-} ${2:-}" in
    build\ ) build ;;
    test\ )
        [[ -e $out/files/margay.db.sig ]] || die "First: tools/release.sh build"; c=$(< "$out/commit"); r=${MARGAY_TO:-$(repo test)}; helper "$r"
        publish test "$(date -u +%Y.%m.%d-%H%M%S)" "$out/files" "Updates for installed MargayOS systems, made from [margayos/margay@${c:0:7}](https://github.com/margayos/margay/tree/$c). \`margay-update\` fetches them; there is nothing to download by hand." ;;
    stable\ )
        r=${MARGAY_TO:-$(repo stable)}; helper "$r"; r=$(repo test); t=$(newest "$r"); [[ $t ]] || die "The test channel is empty."; echo "Fetching $t from the test channel"
        gh release download "$t" -R "$r" -D "$tmp/files"; [[ $(sums "$tmp/files") == "$(online "$r" "$t")" ]] || die "The download is not complete."
        publish stable "$t" "$tmp/files" "$(gh release view "$t" -R "$r" --json body --jq .body)" ;;
    back\ test|back\ stable)
        r=$(repo "$2"); helper "$r"; bad=$(newest "$r"); [[ $bad ]] || die "There is nothing at $r."; packages() { online "$r" "$1" | grep 'zst$' | sha256sum; }
        not=$(for x in "$bad" $(gh release list -R "$r" --json tagName,isPrerelease --jq '.[] | select(.isPrerelease) | .tagName'); do packages "$x"; done) # not the same files under another date, and none that were taken back before
        for good in $(gh release list -R "$r" --exclude-drafts --exclude-pre-releases --json tagName --jq '.[].tagName' | sort -r | awk -v b="$bad" '$0 < b') ""; do [[ $good && $not == *$(packages "$good")* ]] || break; done
        [[ $good ]] || die "There is no update before $bad."; ask "Take back $bad and offer $good again on $r?"
        gh release download "$good" -R "$r" -D "$tmp/files"; [[ $(sums "$tmp/files") == "$(online "$r" "$good")" ]] || die "The download is not complete. Nothing was changed; just start again."
        # as a new one: computers that know the list of the bad one ask only for a newer list
        MARGAY_YES=1 MARGAY_TO=$r publish "$2" "$(date -u +%Y.%m.%d-%H%M%S)" "$tmp/files" "$(gh release view "$good" -R "$r" --json body --jq .body) The same files as $good. $bad was taken back."
        echo "$good counts again. Computers that already have $bad keep it until something newer comes, so bring out a repaired update with a higher version." ;;
    status\ )
        for c in test stable; do r=$(repo $c); t=$(newest "$r"); echo "$c: ${t:-nothing yet} (https://github.com/$r/releases)"; [[ ! $t ]] || online "$r" "$t" | sed -n 's/.* \(.*\)-[a-z0-9_]*\.pkg\.tar\.zst$/    \1/p'; done
        for p in shim-signed:shim-signed-bin bibata-cursor-theme-bin ckbcomp; do
            have=$(. "packages/${p%:*}/PKGBUILD"; echo "$pkgver-$pkgrel"); new=$(curl -sf -m 20 "https://aur.archlinux.org/rpc/v5/info?arg[]=${p#*:}" | sed -nE 's/.*"Version":"([^"]+)".*/\1/p') || true
            [[ ! $new ]] || (($(vercmp "$new" "$have") <= 0)) || echo "There is a newer ${p%:*}: $new, we have $have. Compare with https://aur.archlinux.org/packages/${p#*:}"
        done ;;
    *) sed -n '2,11s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
