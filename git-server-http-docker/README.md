<!--
SPDX-FileCopyrightText: 2026 Stefan Walter <git@stfnw.de>

SPDX-License-Identifier: MIT
-->

Example docker file for setting up a smart HTTPS git server.
(Insecure by design, write access is allowed)

# Build

```sh
podman build -t git-http-server .
```

# Run

```sh
podman run --rm -p 127.0.0.1:8443:443 -d --name git-http-server localhost/git-http-server
```

# Clone from it / push to it

See slides.
