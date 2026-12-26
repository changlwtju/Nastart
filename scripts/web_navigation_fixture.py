#!/usr/bin/env python3
"""Serve two static pages for Nastart's in-app browser acceptance."""

import argparse
from collections import Counter
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from ipaddress import IPv4Address, IPv4Network
from threading import Lock
from time import monotonic


PAGES = {
    "/": ("Fixture first page", "/second", "Next fixture page"),
    "/second": ("Fixture second page", "/", "First fixture page"),
}
LAN_NETWORKS = tuple(map(IPv4Network, ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")))


class NavigationPageHandler(BaseHTTPRequestHandler):
    timeout = 3

    def do_GET(self):
        page = PAGES.get(self.path)
        if page is None:
            self.send_error(404)
            return
        title, destination, link = page
        body = (
            '<!doctype html><meta name="viewport" content="width=device-width">'
            f'<title>{title}</title><h1>{title}</h1><a href="{destination}">{link}</a>'
        ).encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)
        with self.server.count_lock:
            self.server.page_counts[self.path] += 1

    def log_message(self, *_):
        pass


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bind", type=IPv4Address, default=IPv4Address("127.0.0.1"),
                        help="Use this Mac's specific LAN IPv4 for a physical device")
    parser.add_argument("--seconds", type=int, default=420, help="Listener lifetime in seconds")
    args = parser.parse_args()
    if not args.bind.is_loopback and not any(args.bind in network for network in LAN_NETWORKS):
        parser.error("--bind must be a loopback or private LAN IPv4 address")
    if args.seconds <= 0:
        parser.error("--seconds must be positive")
    with ThreadingHTTPServer((str(args.bind), 0), NavigationPageHandler) as server:
        server.page_counts = Counter()
        server.count_lock = Lock()
        deadline = monotonic() + args.seconds
        print(f"http://{args.bind}:{server.server_port}/", flush=True)
        try:
            while (remaining := deadline - monotonic()) > 0:
                server.timeout = min(remaining, 0.25)
                server.handle_request()
        except KeyboardInterrupt:
            pass
        finally:
            with server.count_lock:
                print(f"Pages served: first={server.page_counts['/']} second={server.page_counts['/second']}", flush=True)


if __name__ == "__main__":
    main()
