#!/usr/bin/env bash
set -euo pipefail

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
cp ai_pow_development/code_oss_ide/sources/{install,verify}_extensions.sh "$scratch/"
cd "$scratch"
export PATH="$scratch:$PATH"
printf '#!/bin/bash\nexit 0\n' > sleep
cat > code <<'MOCK'
#!/bin/bash
set -eu
case "$1" in
    --list-extensions)
        echo list >> listings
        cat installed
        # Simulate partial output before a failed enumeration.
        if [[ $(wc -l < listings) == "$fail_listing" ]]; then exit 7; fi
        ;;
    --install-extension)
        [[ $3 == --force ]]
        echo "$2" >> attempts
        if (( $(wc -l < attempts) <= failures )); then exit 8; fi
        if [[ $2 == *'@'* ]]; then echo "$2"; else echo "$2@2"; fi >> installed
        ;;
    *) exit 9 ;;
esac
MOCK
chmod +x code sleep verify_extensions.sh
check() {
    local name=$1 expected=$6 status=0
    export fail_listing=$4 failures=$5
    echo "$2" > extensions.txt
    echo "$3" > installed
    : > listings
    : > attempts
    bash install_extensions.sh > log 2>&1 || status=$?
    if [[ $status != "$7" || $(wc -l < attempts) != "$expected" ]]; then
        echo "$name failed (status $status)" >&2
        cat log attempts >&2
        exit 1
    fi
    echo "PASS $name"
}

# Inputs are name, requested specs, initial inventory, failed listing number,
# failed install count, expected attempt count and expected exit status.
check exact a@1 A@1 0 0 0 0
check different a@1 a@2 0 0 1 0
check missing a@1 '' 0 0 1 0
check latest a a@1 0 0 1 0
check trailing-at a@ a@1 0 0 1 0
check initial a@1 a@1 1 0 1 0
check intermediate $'a@1\nb@1' b@1 2 0 2 0
check retry a@1 '' 0 2 3 0
check exhausted a@1 '' 0 3 3 1
check final a@1 '' 3 0 1 7
