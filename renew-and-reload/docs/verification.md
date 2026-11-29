# Verification

## Every service serves a good certificate

Run from a host that can reach every service. A host whose firewall rules stop it reaching one of them reports that line as `no certificate served`, so the message can mean a blocked path as well as a down service. The endpoints file has one line per service: the address and port to connect to, then the name the certificate must be valid for.

```
# endpoints.txt
10.0.0.1:443     router.example.net
10.0.0.1:4443    router.example.net
10.0.0.2:8443    node-a.example.net
10.0.0.3:8443    node-b.example.net
10.0.0.4:8443    node-c.example.net
10.0.1.2:8443    backup.example.net
10.0.0.6:443     proxy-a.example.net
10.0.2.4:443     proxy-b.example.net
10.0.2.5:443     proxy-c.example.net
10.0.2.6:443     home.example.net
```

```bash
files/check-certs.sh endpoints.txt
```

Expected:

```
PASS  router.example.net           10.0.0.1:443: 86 days left
PASS  router.example.net           10.0.0.1:4443: 86 days left
PASS  node-a.example.net           10.0.0.2:8443: 84 days left
PASS  node-b.example.net           10.0.0.3:8443: 84 days left
PASS  node-c.example.net           10.0.0.4:8443: 61 days left
PASS  backup.example.net           10.0.1.2:8443: 84 days left
PASS  proxy-a.example.net          10.0.0.6:443: 71 days left
PASS  proxy-b.example.net          10.0.2.4:443: 71 days left
PASS  proxy-c.example.net          10.0.2.5:443: 58 days left
PASS  home.example.net             10.0.2.6:443: 66 days left

10 passed, 0 failed
```

The days differ between systems because each renews on its own schedule. The router's two lines are the same certificate, served by two services. They should show the same number. A different number on the second line means the DNS filter is still serving an older one.

A failing line says which of the four checks failed:

| Message | What it means |
|---|---|
| `no certificate served` | Nothing answered on that address and port, or it didn't speak TLS |
| `not trusted for this name` | The chain isn't trusted, or the name doesn't match |
| `N days left, minimum is 14` | The service is serving a certificate that should already have been renewed |

The second argument changes the minimum: `files/check-certs.sh endpoints.txt 30`.

## The router's daily job exists

In the router's cron list there is a job described as renewing certificates, running once a day. If the list shows only other jobs, the certificate client is switched off.

## The router's certificate has both automations

Open the router's certificate in the certificate client. Its automations list shows two entries: one restarts the web interface, one restarts the DNS filter.

## The DNS filter serves the file on disk

On the router, compare the certificate file the DNS filter points at with what it serves:

```bash
openssl x509 -in <the certificate file the DNS filter is configured with> -noout -enddate
echo | openssl s_client -connect <the router's address>:<the DNS filter's port> -servername router.example.net 2>/dev/null | openssl x509 -noout -enddate
```

The two end dates are equal. Connect to the address the filter listens on rather than to its name: the filter may listen on only one of the router's addresses, and connecting by name may not reach it.

## Each node and the backup server has its renewal timer

On a hypervisor node:

```bash
systemctl list-timers | grep -i daily-update
```

The backup server has the same timer under its own name. Each shows a next run within a day and a last run within the past day.
