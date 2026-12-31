"""Publishes lan ips sent by devices over nebula as local.<host> records."""
# AI-assisted
# ipv4 only for now

import ipaddress
import json
import os
import re
import socket
import sys
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer

API = "https://api.cloudflare.com/client/v4"
LAN = [ipaddress.ip_network(n) for n in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")]


def parse_token(text):
    # same env file acme uses, so the var name can change
    # regex by AI
    match = re.search(r'^[A-Z_]*TOKEN="?([^"\s]+)"?\s*$', text, re.M)
    if not match:
        raise ValueError("no token found in the credential")
    return match.group(1)


def parse_lan_ip(text, vpn_networks):
    ip = ipaddress.IPv4Address(text.strip())
    # print(ip)
    if not any(ip in net for net in LAN):
        raise ValueError("not a private lan address")
    if any(ip in net for net in vpn_networks):
        raise ValueError("that's a vpn address")
    return str(ip)


def names_for(host, zone):
    return [f"local.{host}.{zone}", f"*.local.{host}.{zone}"]


class Cloudflare:
    def __init__(self, token, zone):
        self.token = token
        self.zone = zone
        self.zone_id = None

    def call(self, method, path, body=None):
        request = urllib.request.Request(
            API + path,
            method=method,
            data=None if body is None else json.dumps(body).encode(),
            headers={"Authorization": f"Bearer {self.token}", "Content-Type": "application/json"},
        )
        with urllib.request.urlopen(request, timeout=10) as response:
            # print(response)
            return json.load(response)["result"]

    def set_a(self, name, ip):
        if self.zone_id is None:
            zones = self.call("GET", "/zones?" + urllib.parse.urlencode({"name": self.zone}))
            self.zone_id = next(z["id"] for z in zones if z["name"] == self.zone)
        records = f"/zones/{self.zone_id}/dns_records"
        found = self.call("GET", records + "?" + urllib.parse.urlencode({"type": "A", "name": name}))
        # never trust the api filter alone, a wrong match would overwrite another record
        found = [r for r in found if r["name"] == name and r["type"] == "A"]
        # print(found)
        # deduplicate manually (something really is wrong)
        if len(found) > 1:
            raise RuntimeError(f"{name} has several A records, clean it up by hand")

        wanted = {"type": "A", "name": name, "content": ip, "ttl": 60, "proxied": False}
        if not found:
            self.call("POST", records, wanted)
        elif any(found[0].get(key) != value for key, value in wanted.items()):
            self.call("PATCH", f"{records}/{found[0]['id']}", wanted)
        else:
            return
        print(f"{name} -> {ip}", flush=True)


def make_handler(config, cloudflare):
    hosts = {ip: host for host, ip in config["devices"].items()}
    vpn_networks = [ipaddress.ip_network(n) for n in config["vpnNetworks"]]

    class Handler(BaseHTTPRequestHandler):
        timeout = 10

        def reply(self, status, text):
            self.send_response(status)
            self.end_headers()
            self.wfile.write((text + "\n").encode())

        def do_PUT(self):
            # the nebula ip is the identity, nothing the client sends can pick the host
            host = hosts.get(self.client_address[0])
            if host is None:
                return self.reply(403, "unknown device")
            try:
                length = int(self.headers.get("Content-Length", ""))
                if not 0 < length <= 32:
                    raise ValueError("send just the ip")
                ip = parse_lan_ip(self.rfile.read(length).decode("ascii"), vpn_networks)
            except ValueError as error:
                return self.reply(400, str(error))
            try:
                for name in names_for(host, config["zone"]):
                    cloudflare.set_a(name, ip)
            except Exception as error:
                print(f"{host}: update failed: {error!r}", file=sys.stderr, flush=True)
                return self.reply(502, "cloudflare update failed")
            self.reply(200, f"{host} {ip}")

        def log_request(self, code="-", size="-"):
            # only log refused and failed requests, there's one per device every few minutes
            if int(code) != 200:
                super().log_request(code, size)

    return Handler


class Server(HTTPServer):
    def server_bind(self):
        # bind the nebula ip before nebula is up
        self.socket.setsockopt(socket.IPPROTO_IP, getattr(socket, "IP_FREEBIND", 15), 1)
        super().server_bind()


def main():
    with open(sys.argv[1]) as file:
        config = json.load(file)
    with open(os.path.join(os.environ["CREDENTIALS_DIRECTORY"], "cloudflare")) as file:
        token = parse_token(file.read())
    handler = make_handler(config, Cloudflare(token, config["zone"]))
    Server((config["listenAddress"], config["port"]), handler).serve_forever()


if __name__ == "__main__":
    main()
