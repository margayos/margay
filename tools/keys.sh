#!/usr/bin/env bash
# The keys that updates are signed with. Every installed MargayOS trusts two of them from the start: the signing key, here in keys/gnupg, and a
# spare whose secret half is never kept on this computer. So a lost or stolen signing key is no dead end.
#   tools/keys.sh new FOLDER               makes both; the spare goes into FOLDER (a USB stick) and nowhere else
#   tools/keys.sh use-spare FILE FOLDER    the signing key is lost or stolen: the spare in FILE takes its place, a new spare goes into FOLDER
#   tools/keys.sh check FILE               does this spare open with the password, and do installed systems trust it?
# Then commit packages/margay-keyring and bring out an update. Old keys are put aside in keys/, never deleted.
# The password is asked for, or read from the file named in MARGAY_PASSWORD_FILE. One password for both keys.
set -euo pipefail
file=${2:-}; [[ -z $file ]] || file=$(realpath "$file"); folder=${3:-$file}; [[ -z ${3:-} ]] || folder=$(realpath "$3")
cd "$(dirname "$0")/.."
keys=${MARGAY_KEYS:-$(dirname "$(realpath "$(git rev-parse --git-common-dir)")")/keys}; P=packages/margay-keyring
ram=$(mktemp -d "${XDG_RUNTIME_DIR:?}/margay.XXXX"); trap 'for h in "$ram"/*/ "$keys/gnupg"; do gpgconf --homedir "$h" --kill all 2>/dev/null || true; done; rm -rf "$ram"' EXIT # in memory, never on the disk
die() { echo "$*" >&2; exit 1; }
export GPG_TTY=${GPG_TTY:-$(tty || true)}; pw=(); [[ ! ${MARGAY_PASSWORD_FILE:-} ]] || { [[ -s $MARGAY_PASSWORD_FILE ]] || die "The password file is empty"; pw=(--batch --pinentry-mode loopback --passphrase-file "$MARGAY_PASSWORD_FILE"); }
g() { local h=$1; shift; mkdir -p -m 700 "$h"; gpg --homedir "$h" -q "${pw[@]}" "$@"; }
id() { gpg --homedir "$1" --with-colons -K 2>/dev/null | awk -F: '/^fpr/ { print $10; exit }'; }
test_() { # HOMEDIR: sign something and look at it the way installed systems do
    echo test > "$ram/t"; g "$1" --yes -u "$(id "$1")" --detach-sign "$ram/t" && gpgv -q --keyring "$PWD/$P/margay.gpg" "$ram/t.sig" "$ram/t" 2>/dev/null
}
spare_and_keyring() { # with the signing key in $ram/new: a new spare into the folder, both public halves into the package, and the signing key to its place
    local old f f1 f2 d n; [[ -d $folder && -w $folder ]] || die "Not a folder I can write to: $folder"
    g "$ram/spare" --quick-gen-key "MargayOS spare key $(date -u +%Y)" ed25519 sign never; f1=$(id "$ram/new") f2=$(id "$ram/spare"); [[ $f1 && $f2 && $f1 != "$f2" ]]
    g "$ram/spare" --armor --export-secret-keys "$f2" > "$folder/margayos-spare-key-$(date -u +%Y-%m-%d).asc"
    cat > "$folder/READ ME - MargayOS spare key.txt" <<T
The file margayos-spare-key-$(date -u +%Y-%m-%d).asc is the spare key for the updates of MargayOS.
It is needed when the key on the usual computer is lost or stolen. It only opens with its password.
Keep it in two safe places, never online. Anyone who has it and the password can send updates to every MargayOS.
How to use it: https://github.com/margayos/margay, docs/building.md, "If the signing key is lost or stolen".
T
    old=$(cut -d: -f1 $P/margay-trusted)
    { gpg --homedir "$ram/new" --export "$f1"; gpg --homedir "$ram/spare" --export "$f2"; } > $P/margay.gpg
    printf '%s:4:\n' "$f1" "$f2" > $P/margay-trusted
    for f in $old; do [[ $f == "$f1" ]] || echo "$f"; done | sort -u - $P/margay-revoked > "$ram/r"; cat "$ram/r" > $P/margay-revoked
    d=$(date -u +%Y%m%d); if grep -qx "pkgver=$d" $P/PKGBUILD; then n=$(($(sed -n 's/^pkgrel=//p' $P/PKGBUILD) + 1)); else n=1; fi # a second time on the same day
    sed -i "s/^pkgver=.*/pkgver=$d/; s/^pkgrel=.*/pkgrel=$n/" $P/PKGBUILD
    test_ "$ram/new" && test_ "$ram/spare" || die "The new keys do not work"
    gpgconf --homedir "$ram/new" --kill all; mkdir -p -m 700 "$keys"; [[ ! -d $keys/gnupg ]] || mv "$keys/gnupg" "$keys/old-$(date -u +%Y%m%d-%H%M%S)"
    rm -f "$ram"/new/S.*; cp -r "$ram/new" "$keys/gnupg"; sync
    echo "Signing key: $f1 (in $keys/gnupg)"; echo "Spare key:   $f2 (only in $folder)"
}
case "${1:-} $#" in
    new\ 2) g "$ram/new" --quick-gen-key "MargayOS updates $(date -u +%Y)" ed25519 sign never; spare_and_keyring ;;
    use-spare\ 3) g "$ram/new" --import "$file"; grep -q "^$(id "$ram/new"):" $P/margay-trusted || die "Installed systems do not know this key"; spare_and_keyring ;;
    check\ 2) g "$ram/new" --import "$file"; grep -q "^$(id "$ram/new"):" $P/margay-trusted && test_ "$ram/new" && echo "This spare works: $(id "$ram/new")" || die "This spare does not work" ;;
    *) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
