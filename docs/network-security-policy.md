Nov 3, 2026

## 1. Document control

This policy defines what network traffic is permitted in the Purple Team Lab and why. Firewall rules are derived from it, not the other way round.

| Field             | Value                                              |
| ----------------- | -------------------------------------------------- |
| Version           | 0.6                                                |
| Status            | Draft                                              |
| Enforcement point | pfSense firewall                                   |
| Related documents | [Firewall Rule Set](firewall-rules.md), [Network Register](network-register.md) |

| Version | Date       | Change        |
| ------- | ---------- | ------------- |
| 0.1     | 3 Nov 2026 | Initial draft |
| 0.2     | 3 Nov 2026 | Web server published to WAN; full tunnel VPN; added P-MGT-04, P-VPN-06, P-VPN-07; P-LAN-04 limited to the DC |
| 0.3     | 9 Nov 2026 | WAN redefined as a simulated internet; maintenance uplink added (section 11); E-01 recorded; P-DMZ-04 limited to web01 |
| 0.4     | 23 Nov 2026 | E-01 closed; Wazuh dashboard reachable from the admin workstation (P-LAN-05 added, P-MGT-01 and P-ADM-03 amended, R-02 accepted); ws01 added to SIEM monitoring (P-LAN-03, P-LOG-03 amended) |
| 0.5     | 24 Nov 2026 | VPN removed; admin workstation model (P-LAN-06 added, P-ADM-01 and P-ADM-02 rewritten, R-02 extended, P-WAN-03 removed) |
| 0.6     | 24 Nov 2026 | Staff intranet authenticates to AD: P-DMZ-01 amended, P-DMZ-05 added, RA-01 and R-03 recorded; public DNS published (P-WAN-02 amended, P-WAN-04 added, P-REM-01 amended); intranet LAN only (P-ADM-05 added) |

## 2. Purpose and scope

The purpose of this policy is to segment the lab network so that each zone can only reach what it needs to do its job, and a compromise in one zone does not spread freely to another.

**In scope**

- The pfSense firewall and all of its interfaces
- The LAN, DMZ and MGMT zones and every host in them
- Administrative access paths into the lab
- The simulated internet (WAN) and the firewall's maintenance uplink
- Administrative access to lab infrastructure

**Out of scope**

- Remote access VPN (removed in v0.5; possible future enhancement)
- Host-level hardening of individual machines (covered by separate build documents)
- Deliberate vulnerabilities and attack scenarios, which will be introduced later and recorded as exceptions under section 9
- The physical host machine and the home network the lab runs on

This version describes the baseline network: every system working as intended, with no deliberate weaknesses.

## 3. Network zones

The lab is divided into four zones, each on its own firewall interface. The firewall also has a maintenance uplink to the real internet, which is not a zone (section 11). Trust level sets how much a zone is allowed to reach, not how important its systems are.

| Zone | Purpose | Key systems | Trust level |
| ---- | ------- | ----------- | ----------- |
| LAN | Internal corporate network for staff workstations and identity services | Domain controller (dc01), workstations | Medium |
| DMZ | Hosts services exposed to less trusted networks | Web server (web01) | Low |
| MGMT | Security operations and monitoring; treated as the SOC | SIEM (siem01) | High |
| WAN | Simulated internet, treated as the real internet throughout this policy | Attacker (kali) | Untrusted |

## 4. General principles

These principles apply to every zone and every rule.

1. **Default deny.** Any traffic not explicitly permitted by this policy is blocked.
2. **Least privilege.** Permitted traffic is limited to the specific hosts and services required, never whole zones where a single host will do.
3. **Single enforcement point.** All traffic between zones passes through the pfSense firewall. No host may bridge two zones.
4. **Stateful inspection.** Return traffic for a permitted connection is allowed automatically. Rules are written only for the side that starts the connection.
5. **Direction matters.** Permission for zone A to connect to zone B does not grant zone B permission to connect to zone A.
6. **Traceability.** Every firewall rule must trace back to a statement in this policy or an approved exception.

## 5. Inter-zone traffic policy

Only the traffic below crosses the firewall in normal operation. Rows are the zone that starts the connection; columns are the destination.


| From     | Internet             | LAN            | DMZ            | MGMT            | Firewall  |
| -------- | -------------------- | -------------- | -------------- | --------------- | --------- |
| **LAN**  | Permit               | n/a            | Web; SSH from ws01 | SIEM agent; dashboard from ws01 | DNS, NTP (DC only) |
| **DMZ**  | Updates only         | LDAPS from web01 to dc01 only | n/a | SIEM agent only | DNS, NTP  |
| **MGMT** | Updates only         | Deny           | Deny           | n/a             | DNS, NTP  |
| **WAN**  | n/a                  | Deny           | Web and DNS only | Deny          | Deny      |

Each statement has an ID so firewall rules can reference it.

**LAN**

- **P-LAN-01** LAN hosts may initiate connections to the internet. LAN may not reach other internal zones under this permission.
- **P-LAN-02** LAN hosts may access the web service on web01. This is treated the same as public access: web01 may only respond, never initiate.
- **P-LAN-03** The domain controller and workstations (dc01, ws01) may send agent data to siem01.
- **P-LAN-04** The domain controller may use the firewall for DNS forwarding and time synchronisation. Other LAN hosts use the domain controller for DNS and time.
- **P-LAN-05** The admin workstation (ws01) may reach the SIEM dashboard on siem01 over HTTPS. No other LAN host may.
- **P-LAN-06** The admin workstation (ws01) may reach web01 over SSH for administration. No other LAN host may.

**DMZ**

- **P-DMZ-01** The DMZ shall not initiate connections to the LAN, except where a business function requires it and a recorded risk assessment approves it. Each permitted flow is limited to a single host and service and is listed below.
- **P-DMZ-02** web01 may reach the internet for operating system and package updates only.
- **P-DMZ-03** web01 may send agent data to siem01. No other DMZ host inherits this permission.
- **P-DMZ-04** web01 may use the firewall for DNS forwarding and time synchronisation.
- **P-DMZ-05** web01 may initiate LDAPS (TCP 636) to dc01 so the staff intranet can authenticate staff against Active Directory (RA-01, R-03). No other DMZ to LAN traffic is permitted.

**MGMT**

- **P-MGT-01** MGMT accepts inbound connections only from approved SIEM agents, the firewall's log forwarding, and dashboard access from the admin workstation (P-LAN-05).
- **P-MGT-02** siem01 may reach the internet for updates and detection content only.
- **P-MGT-03** MGMT shall not initiate connections to the LAN or DMZ.
- **P-MGT-04** siem01 may use the firewall for DNS forwarding and time synchronisation.

**WAN**

- **P-WAN-01** No inbound connections from the WAN are permitted except those listed in this section.
- **P-WAN-02** WAN hosts may access the public web service on web01. No other DMZ service or host is published to the WAN, except public DNS (P-WAN-04).
- **P-WAN-04** WAN hosts may query the public DNS service on web01 (TCP/UDP 53) for the dundermifflin.test zone. Recursion and zone transfers are disabled. (P-WAN-03 is retired and not reused.)

## 6. Remote access

There is no remote access into the lab in this version. The VPN was removed in v0.5: a VPN client would need another VM the host cannot run, using the attacker VM as an admin client would blur attacker and admin activity in the logs, and no attack scenario uses it.

- **P-REM-01** No internal service is reachable from the WAN except the public web and DNS services on web01 (P-WAN-02, P-WAN-04).

## 7. Administrative access

Administrative interfaces are only reachable from the places listed here.

- **P-ADM-01** The firewall's web management interface shall be reachable only from the admin workstation (ws01). The default LAN anti-lockout rule is replaced by a rule for ws01 only.
- **P-ADM-02** Administrative services on DMZ hosts (SSH to web01) shall be reachable only from the admin workstation (ws01) (P-LAN-06). LAN hosts are administered from within the LAN.
- **P-ADM-03** siem01 is administered from its console within the MGMT zone, equivalent to physical access inside a security operations centre. The Wazuh dashboard is reachable over HTTPS from the admin workstation (ws01) only (P-LAN-05). There is no other remote path to the SIEM.
- **P-ADM-04** Administrative services shall not be reachable from the WAN under any circumstances.
- **P-ADM-05** The staff intranet on web01 is an administrative service. It is reachable from the LAN only and its name is not published in public DNS.

## 8. Logging and monitoring

All security-relevant events are collected centrally on siem01.

- **P-LOG-01** The firewall shall forward its logs to siem01.
- **P-LOG-02** Denied traffic between zones shall be logged. Permitted traffic should be logged where it supports investigation, without flooding the SIEM.
- **P-LOG-03** All servers (dc01, web01) and workstations (ws01) shall run a SIEM agent reporting to siem01.
- **P-LOG-04** The SIEM is a logging destination only and does not initiate connections to the hosts it monitors.

## 9. Accepted risks and exceptions

Any traffic outside this policy needs a recorded exception before a rule is created.

**Accepted risks**

| ID   | Risk                                                                                       | Reason accepted                | Mitigation                                                     |
| ---- | ------------------------------------------------------------------------------------------ | ------------------------------ | -------------------------------------------------------------- |
| R-01 | web01 can reach siem01 over the agent channel, so a compromised web01 has a path into MGMT | Monitoring the DMZ requires it | Rule limited to web01 only; agent enrolment closed after setup |
| R-02 | ws01 is both a user workstation and the admin workstation, so a compromised ws01 can reach the SIEM dashboard, agent ports and web01 over SSH | No RAM for a separate SOC workstation | HTTPS only, dashboard login required, rule limited to ws01 and logged; web01 SSH key-only with no root login |
| R-03 | web01 stores the svc-portal AD credential and can reach dc01 on LDAPS, so a compromised web01 gives an attacker a valid domain account and a path into the LAN | The intranet needs to authenticate staff against AD (RA-01) | Rule limited to web01 to dc01 on 636 and logged; svc-portal is a plain Domain User, not delegatable; credential readable by admin_svc only; intranet process restricted to dc01 by systemd |

**Risk assessments**

Required by P-DMZ-01 before any DMZ to LAN flow is permitted.

| ID | Flow | Need | Options considered | Decision |
| -- | ---- | ---- | ------------------ | -------- |
| RA-01 | web01 to dc01, LDAPS (TCP 636) | The staff intranet authenticates Dunder Mifflin staff with their AD accounts, limited to SG-Intranet-Staff and SG-Intranet-Admins | Bind as the user (no stored credential) or a service account (svc-portal) | Service account, the common enterprise pattern. LDAPS only (plain LDAP 389 stays blocked), certificate from the domain CA. Residual risk accepted as R-03 |

**Exception process**

1. Describe the traffic needed (source, destination, service) and why.
2. Assign an exception ID (E-01, E-02, ...) and record it in the table below.
3. Create the firewall rule with the exception ID in its description.
4. Review the exception at each policy review and remove it when no longer needed.

| ID  | Traffic | Reason | Date added | Review by |
| --- | ------- | ------ | ---------- | --------- |
| E-01 | LAN subnets to fw01 LAN address, DNS (TCP/UDP 53) | dc01 is not yet a DNS server, so workstations use fw01 directly | 9 Nov 2026 | Closed 23 Nov 2026: dc01 promoted, clients now use dc01 for DNS |
| E-02 | Host PC to siem01 over a VMware host-only adapter (SSH) | Copy and paste while troubleshooting the pfSense log feed. Bypasses fw01 and P-ADM-03 | 23 Nov 2026 | Closed 23 Nov 2026: adapter disconnected |

Deliberate weaknesses introduced for attack scenarios will be recorded here as exceptions, so the hardening phase can show each one being closed.

## 10. Review and change control

The policy is reviewed at the end of each sprint and whenever a zone, host or exception is added.

- **P-CHG-01** Changes to this policy are recorded in the version table in section 1.
- **P-CHG-02** A firewall rule change must reference the policy statement or exception ID it implements.
- **P-CHG-03** Rules that no longer trace to a policy statement or active exception are removed at review.
- **P-CHG-04** The firewall configuration is backed up before and after any rule change.

## 11. Simulated internet and maintenance uplink

The lab has no permanent connection to the real internet. This keeps attack traffic contained and separates the lab from the host PC and home network.

- **P-UPL-01** The WAN zone is a simulated internet. All rules and services treat it as the real internet.
- **P-UPL-02** The firewall's UPLINK interface is the lab's only connection to the real internet. It is disconnected by default and connected only for maintenance (updates and installs). Each connection is recorded in the change log.
- **P-UPL-03** No inbound connections are permitted on UPLINK.
- **P-UPL-04** Attack exercises are run with UPLINK disconnected.
- **P-UPL-05** Hosts on the simulated internet may have a separate maintenance adapter, disconnected except for updates.
