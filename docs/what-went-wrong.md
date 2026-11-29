# What went wrong

I compared what each service served with what its settings said, and I found three mistakes. Two were in the setup. One was in how I checked it. None of them raised an error.

## The router's renewal job didn't exist

The router's certificate client had auto-renewal ticked, both on its settings page and on the certificate. The certificate was 65 days old and its renewal interval is 60 days, so it was already overdue.

The client's enable switch was off. That switch is what creates the daily renewal job, and the auto-renewal box doesn't. The router's cron list showed one job, for something else, and no renewal job at all. Nothing was failing, because nothing was running.

I found it by reading the certificate's issue date, then the settings page.

**Fix:** I switched the client on. The renewal job appeared in the cron list, and I renewed the certificate by hand to prove the whole chain: the challenge, the issue and the reload. The [check](verification.md#the-routers-daily-job-exists) now includes the cron list.

## The DNS filter kept serving the old certificate

The DNS filter showed its own warning that its certificate was about to expire. After I renewed the certificate by hand, the warning disappeared, and I took that as done.

It wasn't. I compared the end date of the certificate file on disk with the end date the filter was serving. The file was new. The filter was still serving the old certificate, which ended a month sooner. The warning had cleared while the filter was serving the old one, so the warning reflects the file, not what is being served.

The filter reads its certificate files when it starts. The router's certificate had one automation, which restarted the web interface, and nothing restarted the filter.

**Fix:** a second automation, restart the DNS filter, attached to the same certificate. I renewed again and compared the dates. They matched, and [check-certs.sh](../files/check-certs.sh) now has a line for the filter. The [design](design.md#reload) has why the restart is accepted.

## Checking by name tested the wrong address

I first tried to confirm the filter's certificate by connecting to the router's name. The connection was refused.

The filter listens on one of the router's addresses only, and connecting to the name from the router's own shell didn't reach that address. A refused connection looks like a service that is down.

**Fix:** the endpoints file gives the address to connect to and the name to check, as two separate fields. The script connects to the address and presents the name, so it tests the service the way a client on that network would reach it.
