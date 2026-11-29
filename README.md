# renew-and-reload

**Every certificate in my lab comes from Let's Encrypt by DNS challenge, so nothing needs an open port. A renewal isn't finished until the service has loaded the new certificate, so one script checks what each service actually serves.**

The router, each hypervisor node and the backup server each get a publicly trusted certificate for their own name, renew it on their own, and are checked from one place. The names only exist inside the network, so devices open them without a warning and no private certificate authority has to be installed anywhere.

```
 each system ── adds a challenge record through the DNS provider's API ──▶ a zone that holds only
     │                                                                     challenge records
     │            Let's Encrypt reads the record and issues the certificate
     ▼
 router ········ one certificate, used by its web interface and its DNS filter
 each node ····· its own certificate
 backup server · its own certificate

 after every router renewal   restart the web interface, restart the DNS filter
 check-certs.sh               connect to each service, check chain, name and days left
```

## The ideas that matter

1. **The challenge runs over DNS, so no port is open.** Each system proves it controls its name by publishing a one-off record through the DNS provider's API. Let's Encrypt reads the record and issues the certificate. The systems need outbound access to Let's Encrypt and the DNS provider, and nothing connects in.
2. **The zone exists only for challenges.** The DNS provider hosts the domain, and the zone holds challenge records and nothing else: no address records at all. The names resolve only inside, where the router's resolver has an override for each one. Outside, there is no address to find, and the certificates are still publicly trusted.
3. **One token, scoped to that one zone.** Every system uses the same API token. It can edit DNS records in that zone and has no access to any other. I considered a token per system type and delegating challenges to a second domain, and kept the shared token because of what the zone contains.
4. **Every system renews itself.** The router runs a job once a day. The nodes and the backup server run their own daily update job. Nothing renews centrally and no certificate is copied between hosts. Each one acts about a month before its certificate ends.
5. **A renewal isn't done until the service reloads.** The router's DNS filter reads the router's certificate files when it starts and never notices a new one. So the router's certificate has two automations: restart the web interface, restart the DNS filter.
6. **Check what is served, not what is scheduled.** `check-certs.sh` connects to every service and checks that it serves a certificate, that the chain is trusted, that the name matches and that at least two weeks are left. Every renewer here acts a month ahead, so a service under two weeks means one of them has stopped.

## What's here

| Path | What it is |
|---|---|
| [`docs/design.md`](docs/design.md) | The challenge, the zone, the token, how each system renews and why the router restarts its DNS filter |
| [`docs/runbook.md`](docs/runbook.md) | Adding a system, renewing now, replacing the token, retiring a system |
| [`docs/verification.md`](docs/verification.md) | The checks that show every service serves a good certificate |
| [`docs/what-went-wrong.md`](docs/what-went-wrong.md) | Three mistakes I found when I compared what was served with what was configured |
| [`files/check-certs.sh`](files/check-certs.sh) | The check as one script, run from a host that can reach every service |

## Limits

- **The check only knows its list.** A new service has to be added to the endpoints file, or nothing will look at its certificate.
- **A router renewal restarts the DNS filter.** Every zone's DNS goes through it, so name resolution for the whole lab drops for a moment each time. Renewals come about every two months.
- **The check needs a vantage point.** It has to run from somewhere that can reach every service. Here that is my out-of-band management desktop. The jump host can't reach the router or the backup server on those ports, and I didn't open them for a check.
- **The token is shared.** Revoking it stops renewals on every system until the new one is in place. [`docs/runbook.md`](docs/runbook.md) has the order.

## Related

- [same-rules-every-zone](https://github.com/zacharyrichter/same-rules-every-zone): the DNS filter every zone's DNS goes through, which is why restarting it matters.
- [backups-nobody-watches](https://github.com/zacharyrichter/backups-nobody-watches): the backup server, and why the nodes check its certificate by name.
- [no-open-doors](https://github.com/zacharyrichter/no-open-doors): the internet-facing host, which gets its certificate by the same kind of DNS challenge.
- [air-gap-the-keys](https://github.com/zacharyrichter/air-gap-the-keys): the management zone and the jump host inside it.

Everything here is sanitized: the domain is `example.net`, addresses are `10.0.x.x`, and systems are named by role.

MIT licensed. See [`LICENSE`](LICENSE).
