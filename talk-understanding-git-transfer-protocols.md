---
marp: true
paginate: true
title: "Understanding Git transfer protocols"
subtitle: "5. Tübinger Tage der digitalen Freiheit"
author: "Stefan Walter"
date: "2026-05-16"
style: |
    section {
        align-content: start;
    }
    img[alt~="qrcode"] {
        position:        absolute;
        bottom:          15%;
        right:           5%;
        width:           400px;
        image-rendering: pixelated; /* Disable anti-aliasing. */
    }

---

<!-- 20 min presentation slot -->

# Understanding Git transfer protocols

5\. Tübinger Tage der digitalen Freiheit

*2026-05-16 Stefan Walter*

Slides and code: https://github.com/stfnw/talk-understanding-git-transfer-protocols

<!--
SPDX-FileCopyrightText: 2026 Stefan Walter <git@stfnw.de>

SPDX-License-Identifier: CC-BY-SA-4.0
-->

---

# What happens during a `git clone`?

How is data transferred?

<!--
Goal is to answer this question

We will look at it from the following two perspectives:

1. Look at documentation
2. Explore it in practice
-->

---

# Reading documentation

- https://git.kernel.org/pub/scm/git/git.git
    - [Documentation/gitprotocol-v2.adoc](https://git.kernel.org/pub/scm/git/git.git/tree/Documentation/gitprotocol-v2.adoc?h=v2.54.0)
    - [Documentation/gitprotocol-pack.adoc](https://git.kernel.org/pub/scm/git/git.git/tree/Documentation/gitprotocol-pack.adoc?h=v2.54.0)
    - [Documentation/gitprotocol-common.adoc](https://git.kernel.org/pub/scm/git/git.git/tree/Documentation/gitprotocol-common.adoc?h=v2.54.0)
    - [Documentation/gitprotocol-http.adoc](https://git.kernel.org/pub/scm/git/git.git/tree/Documentation/gitprotocol-http.adoc?h=v2.54.0)
- https://git-scm.com/book/ms/v2/Git-on-the-Server-The-Protocols
- https://git-scm.com/book/en/v2/Git-Internals-Transfer-Protocols

<!--
These documents are also available as manual pages with the same name; e.g.

```
man gitprotocol-v2
```
-->

---

## Underlying protocol

- Git Wire Protocol Version 2
- [Documentation/gitprotocol-v2.adoc](https://git.kernel.org/pub/scm/git/git.git/tree/Documentation/gitprotocol-v2.adoc?h=v2.54.0)
- Wrapped in different transport protocols

---

## Transfer protocols

- `ssh://`
- `git://`
- `http://`
- `file://`

<!--
Each adds a bit of wrapping / metadata, but the underlying protocol is the same.
-->

---

## File

- Used when operating locally

Example:

```sh
git clone /tmp/HelloWorld
```

---

## GIT

- Git-native protocol on TCP port 9418
- No authentication
- Cleartext / no encryption
- Usually for read-only access

Example:

```sh
git clone git://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git
```

---

## HTTP/HTTPS

- Supports encryption
- Supports authentication (e.g. via HTTP basic auth with username and password)
- Common with git hosting services

Example:

```sh
git clone https://github.com/octocat/Hello-World
```

---

## HTTP/HTTPS

- "Dumb" protocol: serve git repository read-only as static website:
    - Read-only access
    - Any webserver suffices

- "Smart" protocol: serve git repository with dedicated server:
    - Write-access possible
    - Additional features which need dynamic server-side computation
      (e.g. shallow clones)

<!-- Here: we will look at smart http -->

---

## SSH

- Encryption and authentication via SSH
- Common with git hosting services

Example:

```sh
git clone git@github.com:octocat/Hello-World
```

---

# Exploring the Git Wire Protocol V2 in practice

Here, example based on (smart) HTTPS transfer protocol, because
- it is common
- it is easy to inspect

First example: https://github.com/octocat/Hello-World

---

## Git builtin debug options

```sh
GIT_TRACE2=true GIT_TRACE_PACKET=true \
    git clone https://github.com/octocat/Hello-World
```

---

## Observe transferred data externally

- Decrypt HTTPS traffic

- Git uses libcurl: https://git.kernel.org/pub/scm/git/git.git/tree/INSTALL?h=v2.54.0#n130

    > - "libcurl" library is used for fetching and pushing
    >   repositories over http:// or https://, as well as by
    >   git-imap-send. If you do not need that functionality,
    >   use NO_CURL to build without it.

---

## Observe transferred data externally

- Curl supports writing out TLS Master Secrets needed for decryption in Wireshark
  by setting `SSLKEYLOGFILE`:
  https://everything.curl.dev/usingcurl/tls/sslkeylogfile.html

- Decrypt in Wireshark:
  Edit > Preferences > Protocols > TLS > (Pre)-Master-Secret log filename

---

## Observe transferred data externally

```sh
wireshark -k -i any & disown
SSLKEYLOGFILE=/tmp/sslkeylogfile \
    git clone https://github.com/octocat/Hello-World
```

---

## Run local HTTPs server

- For better introspection
- Easier analysis of writes (pushes)

&#x21D2; See `git-server-http-docker`
Basic authentication with `test:test`

---

## Git clone

```sh
SSLKEYLOGFILE=/tmp/sslkeylogfile GIT_TRACE_PACKET=true \
    git -c http.sslVerify=false \
        clone https://test:test@localhost:8443/git/test.git
```

---

### Clone (1): Client initial request

```
GET /git/test.git/info/refs?service=git-upload-pack HTTP/1.1
...
```

---

### Overview of main commands during git operations

|                      | **client** | **server**     |
| -------------------: | :--------: | :------------: |
|             **push** | send-pack  | receive-pack   |
| **clone/pull/fetch** | fetch-pack | upload-pack    |

<!--
These are also offered as their own commandline programs/helpers:
```
git send-pack
git receive-pack
git fetch-pack
git upload-pack
```

And have there corresponding manual pages:
```
man git-send-pack
man git-receive-pack
man git-fetch-pack
man git-upload-pack
```

E.g. watch invocations on file:// protocol usage
```
sudo execsnoop-bpfcc --time --name '.*git.*'

cd $(mktemp -d)
mkdir a ; cd a ; git init ; cd ..
git clone a b
# /usr/lib/git-core/git-upload-pack /tmp/tmp.E0CbkI8eEx/a/.git
cd b ; touch newfile ; git add . ; git commit -m test
git push
# /usr/lib/git-core/git-receive-pack /tmp/tmp.E0CbkI8eEx/a
```
-->

---

### Packet-Line Framing

- Almost everything is sent as a "packet-line"
- Basic Length-Value scheme:
    - 4-byte ASCII-hexadecimal length of whole pkt-line (including this header),
    - Followed by variable length data

### Example

E.g. client requests command for listing remote references (ls-refs):

```hexdump
00000000  30 30 31 34 63 6f 6d 6d  61 6e 64 3d 6c 73 2d 72  |0014command=ls-r|
00000010  65 66 73 0a                                       |efs.|
```

---

### Special pkt-lines

- `0000` flush-pkt (end of message)
- `0001` delim-pkt (separates sections of a message)
- `0002` response-end-pkt
- `0004` empty pkt-line (SHOULD NOT be used)

---

### Visualizing pkt-lines

- Helper-script `show-pktlines.py` for showing each pkt-line visually on own line

- Input: Wireshark decrypted HTTPS traffic; follow HTTP stream

---

### Clone (2): Server capability advertisement

```
000e b"version 2\n"
0015 b"agent=git/2.47.3\n"
0013 b"ls-refs=unborn\n"
0020 b"fetch=shallow wait-for-done\n"
0012 b"server-option\n"
0017 b"object-format=sha1\n"
0000
```

<!--
- ls-refs unborn: client can request unborn
- fetch shallow: client can request shallow => must inform server of all commits which are shallow
- fetch wait-for-done: when packfile is sent (explicit "done" from client)
- server-option: client can instruct server options
- object-format sha1: sha1 hash
-->

---

### Clone (3): Client command request ls-refs

```
POST /git/test.git/git-upload-pack HTTP/1.1
...

0014 b"command=ls-refs\n"
0014 b"agent=git/2.47.3"
0016 b"object-format=sha1"
0001
0009 b"peel\n"
000c b"symrefs\n"
000b b"unborn\n"
0014 b"ref-prefix HEAD\n"
001b b"ref-prefix refs/heads/\n"
001a b"ref-prefix refs/tags/\n"
0000
```

<!--
- command ls-refs: request reference advertisement
- peel: for annotated tags, show base non-tag object that the tag refers to
- symrefs: for references, show underlying object that is referenced
- unborn: server will send info even when branch doesn't point to anything (e.g. in newly initialized repository)
- ref-prefix: filter for references
-->

---

### Clone (4): Server reference response

```
0052 b"62cb84d4b62cc9db3329a94ffc3a4800640d039f HEAD symref-target:refs/heads/master\n"
003f b"62cb84d4b62cc9db3329a94ffc3a4800640d039f refs/heads/master\n"
0000
```

<!--
- symrefs: show underlying commit
-->

---

### Clone (5): Client command request fetch repository data

```
POST /git/test.git/git-upload-pack HTTP/1.1
...

0011 b"command=fetch"
0014 b"agent=git/2.47.3"
0016 b"object-format=sha1"
0001
000d b"thin-pack"
000d b"ofs-delta"
0032 b"want 62cb84d4b62cc9db3329a94ffc3a4800640d039f\n"
0032 b"want 62cb84d4b62cc9db3329a94ffc3a4800640d039f\n"
0009 b"done\n"
0000
```

<!--
- thin-pack: client supports packfiles with deltas, which reference base objects not contained within the pack (but on the receiving end)
- ofs-delta: client supports modern PACKv2 format with delta by offset instead of oid
- want: object to retrieve; I don't know why the client requests 'want' twice
- done: negotiation is finished, server should now send packfile
-->

---

### Clone (6): Server packfile data response

```
000d b"packfile\n"
0023 b"\x02Enumerating objects: 3, done.\n"
0022 b"\x02Counting objects:  33% (1/3)\r"
0022 b"\x02Counting objects:  66% (2/3)\r"
0046 b"\x02Counting objects: 100% (3/3)\rCounting objects: 100% (3/3), done.\n"
00c5 b"\x01PACK\x00\x00\x00\x02\x00\x00\x00\x03\x93\x07x\x9cu\xc9A\n\x80 \x10"
     b"\x05\xd0\xbd\xa7\x98}\x1bK\xd3\x84h\xd7AF\xe7GAR\xc4\x04\x1d\xbf.\xd0"
     ...
0043 b"\x02Total 3 (delta 0), reused 0 (delta 0), pack-reused 0 (from 0)\n"
0006 b"\x01\xa0"
0000
```

<!--
- fixed header pkt-line `packfile`
- then multiplexed data streams:
    - stream 1: pack data
    - stream 2: progress messages
    - stream 3: error messages
-->

---

## Git push

Example change:

```sh
cd test/
echo 'some changes' >> README.md
git add .

export GIT_AUTHOR_NAME='Example'
export GIT_AUTHOR_EMAIL='<>'
export GIT_AUTHOR_DATE='1970-01-01T01:00:00+00:00'
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME"
export GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
export GIT_COMMITTER_DATE="$GIT_AUTHOR_DATE"

git commit -m update

SSLKEYLOGFILE=/tmp/sslkeylogfile GIT_TRACE_PACKET=true \
    git -c http.sslVerify=false push
```

---

### Push (1): client > server

```
GET /git/test.git/info/refs?service=git-receive-pack HTTP/1.1
...
```

(unauthorized)

---

### Push (2): server > client

```
HTTP/1.1 401 Unauthorized
...
```

---

### Push (3): client > server

```
GET /git/test.git/info/refs?service=git-receive-pack HTTP/1.1
...
Authorization: Basic dGVzdDp0ZXN0
...
```

---

### Push (4): server > client

```
001f b"# service=git-receive-pack\n"
0000
00b3 b"62cb84d4b62cc9db3329a94ffc3a4800640d039f refs/heads/master\x00"
     b"report-status report-status-v2 delete-refs side-band-64k quiet "
     b"atomic ofs-delta object-format=sha1 agent=git/2.47.3\n"
0000
```

---

### Push (5): client > server

```
00ab b"62cb84d4b62cc9db3329a94ffc3a4800640d039f b6d98ea54a92dfe448211ba001427b4047704270 "
     b"refs/heads/master\x00 report-status-v2 side-band-64k object-format=sha1 agent=git/2.47.3"
0000 b"PACK\x00\x00\x00\x02\x00\x00\x00\x03\x93\nx\x9cu\x8bA\x0e\x02!\x0c\x00"
     b"\xef\xbc\x82\xbb\x97\xba\xd4B\x13\xe3\xcd\x87\x14Z\xa2\x89\xb8\x84\xb0"
     ...
```

---

### Push (6): server > client

```
0030 b"\x01000eunpack ok\n0019ok refs/heads/master\n0000"
0000
```

---

# Applying the learned things: Demo

```sh
git clone https://infinite-git.stfnw.de
```

(code additionally also hosted at https://github.com/stfnw/infinite-git)

&nbsp;

&nbsp;

Disclaimer on prior work: https://github.com/imjasonh/infinite-git (unaffiliated)
- Does something very similar
- Was published long before this demo
- I learned of it just this week / wrote this independently.

---

# The end

Slides and code: https://github.com/stfnw/talk-understanding-git-transfer-protocols

Demo: `git clone https://infinite-git.stfnw.de`

Contact: tdf5-git at stfnw.de

Questions? Remarks?

<!--
    printf 'https://github.com/stfnw/talk-understanding-git-transfer-protocols' | qrencode -t png -o - | base64 -w0
-->

![qrcode](data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAHsAAAB7AQMAAABuCW08AAAABlBMVEUAAAD///+l2Z/dAAAAAnRSTlP//8i138cAAAAJcEhZcwAACxIAAAsSAdLdfvwAAAFzSURBVEiJ1dW9ja0wEAXggxyQcRtAog1nbgkaALaBpSVnbsMSDeDMgcXsYbn7oxc8z0oveOsIfRKWmTkeIH8s/GY4gNntB2TzaHSQpIwWD8ES+KwD388oSzYpYFLDaCNcmX4CS+gnP2x6EL5dOifp6+gVYD0m7nFt81mgCryvYctYvrfhr3CgRwtYOe2+6SB5s16N4seVRgdni86iCWDhNx0kMSv4duzaflFCBhs12wJrRAcnhrUdJKPx8qIDBgeOlYgzv08HwrgJE4GO0dNBEu4BtGW2z02rcF2dcFd9f9HB6VgMZqeM7d3bOhwshi9NNq/uPqkCXA/EzrJXz5NWIeVBgknMwvOkCvBxbAuHwYiPnNZhP92Qwv4KLErI6BhVV0YMSQdcB4fH1eF7GNThutnZrG1sgtl0wPmx+MIENfI5cmrg+ynL6nqeVPQgJnleox9BfAReo/hQAuPm2Nt9y3HRwT0LZ+boI6dV+Be/tf8D3gAjjDu6pqSDAwAAAABJRU5ErkJggg==)
