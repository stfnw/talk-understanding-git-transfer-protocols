# SPDX-FileCopyrightText: 2026 Stefan Walter <git@stfnw.de>
#
# SPDX-License-Identifier: MIT

import binascii
import argparse


def main():
    parser = argparse.ArgumentParser(
        prog="show-pktlines",
        description=(
            "Small helper program for preparing the slides. "
            + "Given a hex string of a HTTP request/response from a git operation"
            + "(from Wireshark > Follow HTTP stream > Show as Raw), shows all "
            + "pktlines in that git operation in a visually more readable way.",
        ),
    )

    parser.add_argument("filename", help="Input file with hex string from wireshark")

    args = parser.parse_args()

    with open(args.filename) as f:
        data = f.read()

    data = data.replace(" ", "").replace("\r", "").replace("\n", "")
    data = binascii.unhexlify(data)

    print("[+] Full HTTP message")
    print(data)
    print()

    print("[+] pktlines")

    gitdata = data[data.find(b"\r\n\r\n") + 4 :]

    i = 0
    while i < len(gitdata):
        if gitdata[i : i + 4] == b"0000" or gitdata[i : i + 4] == b"0001":
            print(gitdata[i : i + 4].decode())
            i += 4

        elif gitdata[i : i + 4] == b"PACK":
            pack = gitdata[i:]
            print(pack)
            i += len(pack)

        else:
            pktlen = int(gitdata[i : i + 4], 16)
            pktline = gitdata[i : i + pktlen]
            print(pktline[0:4].decode(), pktline[4:])
            i += pktlen


if __name__ == "__main__":
    main()
