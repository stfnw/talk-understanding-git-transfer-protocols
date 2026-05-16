#!/usr/bin/bash

# Build presentation slides from markdown source code.
# run e.g. as: while true ; do inotifywait -e close_write *.md ; clear ; ./build-slides-from-markdown.sh ; done

set -eux -o pipefail

podman run --rm -v $PWD:/home/marp/app/ -e LANG=$LANG docker.io/marpteam/marp-cli --pdf -o- talk-understanding-git-transfer-protocols.md > talk-understanding-git-transfer-protocols.pdf
podman run --rm -v $PWD:/home/marp/app/ -e LANG=$LANG docker.io/marpteam/marp-cli       -o- talk-understanding-git-transfer-protocols.md > talk-understanding-git-transfer-protocols.html
