# Runbook

## Add a system

1. **Give it a name in the router's resolver.** The names only resolve inside, so the override comes first. Without it the system has a name nothing can look up.
2. **Set up the ACME account on the system**, and a DNS challenge that uses the token for its kind of system. On the router that is an account, a challenge type and a certificate. On a hypervisor node or the backup server it is an account, a DNS plugin and the system's domain. A node built from the repo gets all three from its node playbook, which also orders the first certificate ([rebuilt-not-replaced](https://github.com/zacharyrichter/rebuilt-not-replaced)).
3. **Order the certificate.**
4. **If another service reads the certificate files**, add an automation that restarts it and attach it to the certificate. The router's DNS filter is the example: without the restart it keeps the old certificate.
5. **Add the service to the endpoints file** and run [`check-certs.sh`](../files/check-certs.sh) from a host that can reach it. A service that isn't in the file isn't checked.

## Renew now

- **The router:** open the certificate in the certificate client and run issue/renew. Both automations run, so the web interface restarts, your session drops and DNS stops answering for a moment. Log back in.
- **A hypervisor node or the backup server:** open its certificate page and order the certificate from the ACME section.

Then run the check. A service that still shows the old end date didn't load the new certificate.

## Replace a token

Each kind of system has its own token, and every one is replaced the same way. The infrastructure token is the one with the most places to update: the router's challenge type, each node's DNS plugin, the backup server's DNS plugin, and the node playbook's encrypted vault, which holds the plugin settings a rebuilt node is given.

1. Create the new token with the same scope as the old one: zone read and DNS edit, limited to the one zone.
2. Put it in every place the old one is used.
3. Renew one of those systems by hand to confirm the new token works.
4. Delete the old token.

Until step 2 is finished, the systems still on the old token keep working. After step 4, any system left on it fails its next renewal.

## Retire a system

1. Remove its certificate, its DNS plugin or challenge settings and its ACME account.
2. Remove its override from the router's resolver.
3. Remove its line from the endpoints file.
