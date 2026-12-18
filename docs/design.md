# Design

## What gets a certificate

| System | Certificate for | Renewed by |
|---|---|---|
| The router | Its own name. The router's web interface and its DNS filter both use it | The router's certificate client, from a job that runs once a day |
| Each hypervisor node | The node's own name | The node's own daily update job |
| The backup server | Its own name | Its own daily update job |
| Each reverse proxy | A wildcard for the internal domain, or the name of the one service behind it | The proxy itself, in the background |
| The home-automation proxy manager | The name it serves | The proxy manager |

Every system has its own ACME account, its own challenge settings and its own certificate. Nothing copies a certificate from one host to another. The only place a certificate is shared is on the router, where the DNS filter reads the files the router's certificate client writes.

## The challenge

A system proves it controls a name by publishing a one-off record in that name's zone. It does that through the DNS provider's API. Let's Encrypt looks the record up and issues the certificate, and the record has no further use.

Because the proof is in DNS, nothing connects in. The systems need outbound access to Let's Encrypt and the DNS provider, and nothing else. A challenge over HTTP would need a port on each system open to the internet.

## The zone

The DNS provider hosts the internal domain, and only to answer challenges. The zone holds no A, AAAA or CNAME records. Besides the challenge records, it holds only records that lock it down:

- **CAA:** `letsencrypt.org; validationmethods=dns-01`, for both ordinary and wildcard names. No other CA may issue for these names, and Let's Encrypt may only do it by DNS challenge, so even someone who could intercept traffic to a system couldn't get a certificate for its name. Every system here already used the DNS challenge; one switched to HTTP or TLS-ALPN would be refused. The DNS provider's own edge certificates are turned off for this zone, since nothing in it is proxied, so the provider doesn't add its CAs to the record.
- **SPF and DMARC:** `v=spf1 -all` and a `reject` policy. Nothing sends mail as this domain, so receiving servers are told to refuse any that claims to.
- **DNSSEC** is on.

The names resolve only inside. The router's resolver has an override for each one, so a lookup from any zone gets an internal address. Outside, a lookup finds nothing. The certificates are still publicly trusted, so devices open these names without a warning and no private certificate authority has to be installed on any of them.

## The tokens

There is one API token for each kind of system:

| Token | Used by |
|---|---|
| Infrastructure | The router, the hypervisor nodes and the backup server |
| Reverse proxies | The reverse proxies |
| Home automation | The home-automation proxy manager |

Each kind of system uses its own token. Revoking one stops renewals for that kind and leaves the others alone.

Every token has the same two permissions on the one zone: read the zone, which the ACME clients need to look it up by name, and edit its DNS records. None has access to any other zone. The infrastructure token is shared by six systems.

A stolen infrastructure token could add records to that zone, which includes passing a challenge for a name in it. It can't touch anything else. I looked at two ways to narrow that:

- **A token per system in that group.** I could revoke one without breaking the others and tell which one leaked. Each token could still do exactly what the shared one can.
- **Delegating each name's challenge to a second domain.** A token would only reach a zone I don't otherwise use. It costs a record per name and every system switched to a different challenge mode.

I kept the shared token. The zone holds nothing anyone depends on, so what the token can reach is small to begin with.

## Renewal

| System | What renews it | When |
|---|---|---|
| The router | A job that asks the certificate client to renew certificates older than the certificate's renewal interval | Once a day, at midnight. The interval is 60 days |
| Each hypervisor node | The node's daily update job | Once a day. It renews when the certificate is close to expiry |
| The backup server | Its daily update job | Once a day. It renews when the certificate is close to expiry |
| The reverse proxies and the proxy manager | Each one itself | In the background |

The router, the nodes and the backup server all act about a month before the certificate ends.

The router's job only exists while the certificate client is switched on. The client's enable switch is what creates the daily job. The auto-renewal box on a certificate doesn't create one.

## Reload

A renewed certificate does nothing until the service that serves it loads it. On the router, two services need that:

| After every renewal | Why |
|---|---|
| Restart the web interface | It serves the router's certificate |
| Restart the DNS filter | It reads the same certificate files when it starts and doesn't notice a new file |

Both are automations attached to the router's certificate, so they run on every issue and every renewal, from the daily job or by hand.

The restart has a cost. Every zone's DNS goes through the DNS filter (see [same-rules-every-zone](https://github.com/zacharyrichter/same-rules-every-zone)), so restarting it interrupts name resolution for the whole lab for a moment. Renewals happen about every two months, so I accept that.

No other holder has a reload step wired up. The check covers them: it measures what each one serves.

## The check

[`files/check-certs.sh`](../files/check-certs.sh) reads a list of services and connects to each one. Each line gives the address and port to connect to, and the name the certificate must be valid for. They are separate because a service may listen on only one of the router's addresses, and connecting by name may not reach it.

A service passes when all four are true:

1. It serves a certificate.
2. The chain is trusted.
3. The name matches.
4. At least two weeks are left.

Two weeks is the margin. Each renewer here acts well before that, so a certificate under two weeks means a renewer has been failing for some time.

The check measures what a client would see. It doesn't read any renewal job's status, so it also catches a job that doesn't exist and a service that hasn't loaded a new certificate.
