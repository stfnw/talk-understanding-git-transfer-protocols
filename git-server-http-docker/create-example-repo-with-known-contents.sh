#!/bin/bash

# SPDX-FileCopyrightText: 2026 Stefan Walter <git@stfnw.de>
#
# SPDX-License-Identifier: MIT

# This creates a minimal example repository with fully controlled contents
# (data and metadata), that reproducibly leads to the hash
# 62cb84d4b62cc9db3329a94ffc3a4800640d039f of the last commit.

export GIT_AUTHOR_NAME='Example'
export GIT_AUTHOR_EMAIL='<>'
export GIT_AUTHOR_DATE='1970-01-01T01:00:00+00:00'
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME"
export GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
export GIT_COMMITTER_DATE="$GIT_AUTHOR_DATE"

cd /tmp/

git init test
cd test
echo test > README.md
git add .
git commit -m update

cd /srv/git/
git clone --mirror /tmp/test
