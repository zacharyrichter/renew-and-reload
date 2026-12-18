# renew-and-reload

**Every certificate for my internal domain comes from Let's Encrypt by DNS challenge, so nothing needs an open port. A renewal isn't finished until the service has loaded the new certificate, so one script checks what each service actually serves.**

The router, each hypervisor node and the backup server get a certificate for their own name. The reverse proxies hold a wildcard or a certificate of their own, and a proxy manager on the home-automation host requests its own. The names only exist inside the network, so devices open them without a warning and no private certificate authority has to be installed anywhere.

```
 each system ── adds a challenge record through the DNS provider's API ──▶ a zone that holds only
     │                                                                     challenge records
     │            Let's Encrypt reads the record and issues the certificate
     ▼
 router ········ one certificate, used by its web interface and its DNS filter
 each node ····· its own certificate
 backup server · its own certificate
 reverse proxies · a wildcard, or a certificate for their own name
 home-automation proxy manager · its own certificate

 after every router renewal   restart the web interface, restart the DNS filter
 check-certs.sh               connect to each service, check chain, name and days left
```

## The ideas that matter

1. **The challenge runs over DNS, so no port is open.** Each system proves it controls its name by publishing a one-off record through the DNS provider's API. Let's Encrypt reads the record and issues the certificate. The systems need outbound access to Let's Encrypt and the DNS provider, and nothing connects in.
2. **The zone exists only for challenges.** The DNS provider hosts the domain, and the zone holds challenge records plus records that lock it down, and no address records at all. A CAA record allows only Let's Encrypt, and only by DNS challenge, so nobody can get a certificate for these names without controlling the zone. Other records refuse any mail sent in the domain's name. The names resolve only inside, where the router's resolver has an override for each one. Outside, there is no address to find, and the certificates are still publicly trusted.
3. **A token per kind of system.** The router, the nodes and the backup server share one API token. The reverse proxies share another, and the home-automation proxy manager has a third. Each can read the zone and edit DNS records in it, and nothing else. I considered a token per system within that group and delegating challenges to a second domain, and kept the shared token because of what the zone contains.
4. **Every system renews itself.** The router runs a job once a day. The nodes and the backup server run their own daily update job. The proxies renew in the background. Nothing renews centrally and no certificate is copied between hosts. The router, the nodes and the backup server each act about a month before their certificate ends.
5. **A renewal isn't done until the service reloads.** The router's DNS filter reads the router's certificate files when it starts and never notices a new one. So the router's certificate has two automations: restart the web interface, restart the DNS filter.
6. **Check what is served, not what is scheduled.** `check-certs.sh` connects to every service and checks that it serves a certificate, that the chain is trusted, that the name matches and that at least two weeks are left. Each renewer here acts well before that, so a service under two weeks means one of them has stopped.

## What's here

| Path | What it is |
|---|---|
| [`docs/design.md`](docs/design.md) | The challenge, the zone, the tokens, how each system renews and why the router restarts its DNS filter |
| [`docs/runbook.md`](docs/runbook.md) | Adding a system, renewing now, replacing a token, retiring a system |
| [`docs/verification.md`](docs/verification.md) | The checks that show every service serves a good certificate |
| [`docs/what-went-wrong.md`](docs/what-went-wrong.md) | Three mistakes I found when I compared what was served with what was configured |
| [`files/check-certs.sh`](files/check-certs.sh) | The check as one script, run from a host that can reach every service |

## Limits

- **The check only knows its list.** A new service has to be added to the endpoints file, or nothing will look at its certificate.
- **A router renewal restarts the DNS filter.** Every zone's DNS goes through it, so name resolution for the whole lab drops for a moment each time. Renewals come about every two months.
- **The check needs a vantage point.** It has to run from somewhere that can reach every service. Here that is my out-of-band management desktop. The jump host can't reach the router or the backup server on those ports, and I didn't open them for a check.
- **The infrastructure token is shared.** Revoking it stops renewals on the router, the nodes and the backup server until the new one is in place. [`docs/runbook.md`](docs/runbook.md) has the order.

## Related

- [same-rules-every-zone](https://github.com/zacharyrichter/same-rules-every-zone): the DNS filter every zone's DNS goes through, which is why restarting it matters.
- [backups-nobody-watches](https://github.com/zacharyrichter/backups-nobody-watches): the backup server, and why the nodes check its certificate by name.
- [no-open-doors](https://github.com/zacharyrichter/no-open-doors): the internet-facing host, which gets its certificate by the same kind of DNS challenge.
- [air-gap-the-keys](https://github.com/zacharyrichter/air-gap-the-keys): the management zone and the jump host inside it.
- [expire-on-purpose](https://github.com/zacharyrichter/expire-on-purpose): the SSH host certificates, which expire every year and are renewed and checked on a schedule of their own.

Everything here is sanitized: the domain is `example.net`, addresses are `10.0.x.x`, and systems are named by role.

MIT licensed. See [`LICENSE`](LICENSE).
