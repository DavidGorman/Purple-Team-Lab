Single source of truth for every VM, address and segment in the lab. Update this whenever something changes, and record the change in [changelog.md](changelog.md).

## Segments

| Segment | VMware network   | Subnet         | Gateway                  | Purpose                                                    |
| ------- | ---------------- | -------------- | ------------------------ | ---------------------------------------------------------- |
| WAN     | WAN LAN segment  | 203.0.113.0/24 | None (no upstream)       | Simulated internet, attacker side                          |
| DMZ     | DMZ LAN segment  | 10.10.10.0/24  | 10.10.10.1 (fw01)        | Public-facing services                                     |
| LAN     | LAN LAN segment  | 10.10.20.0/24  | 10.10.20.1 (fw01)        | Internal corporate network                                 |
| MGMT    | MGMT LAN segment | 10.10.30.0/24  | 10.10.30.1 (fw01)        | Administration and monitoring                              |
| VPN     | OpenVPN tunnel   | 10.10.40.0/24  | 10.10.40.1 (fw01)        | Remote access (planned)                                    |
| UPLINK  | VMnet8 (NAT)     | 192.168.1.0/24 | 192.168.1.2 (VMware NAT) | fw01's real internet connection, maintenance only |

WAN, DMZ, LAN and MGMT are VMware LAN segments: no VMware DHCP and no host adapter, so the lab cannot reach the host PC. fw01 is the only route between segments. The only adapters on VMnet8 are fw01's UPLINK and kali's maintenance adapter, both disconnected except for updates. On VMnet8, 192.168.1.1 is the host PC and 192.168.1.2 is VMware's NAT gateway.

## Hosts

| Hostname | Role                    | OS                                         | Segment | IP                                   | RAM       | Status         | Notes                                 |
| -------- | ----------------------- | ------------------------------------------ | ------- | ------------------------------------ | --------- | -------------- | ------------------------------------- |
| fw01     | Firewall / router / VPN | pfSense CE 2.9.0                           | All     | INTERNET 203.0.113.1, UPLINK 192.168.1.10, .1 on each segment | 1 GB      | Configured     | em0 UPLINK (pfSense WAN, VMnet8), em1 LAN, em2 DMZ, em3 MGMT, OPT3 INTERNET (WAN segment) |
| kali     | Attacker                | Kali Linux                                 | WAN     | 203.0.113.50 static (eth2)           | 2 GB      | Configured     | Outside the firewall; no internet unless a NAT adapter is connected for updates |
| web01    | Web server              | Ubuntu Server 24.04 LTS (minimized)        | DMZ     | 10.10.10.10 (static)                 | 2 GB      | OS installed   | Dunder Mifflin web app                |
| dc01     | Domain Controller, DNS  | Windows Server 2025 Standard (Server Core) | LAN     | 10.10.20.10 (static)                 | 2 GB      | Network tested | Managed with PowerShell; internet and DNS via fw01 tested 23 Nov |
| ws01     | Workstation, admin workstation | Windows 11 Enterprise (eval)               | LAN     | 10.10.20.50 (fixed)                  | 2 to 4 GB | Network tested | Joined to dundermifflin.local 23 Nov |
| siem01   | SIEM                    | Ubuntu Server 24.04 LTS (minimized)        | MGMT    | 10.10.30.10 (static)                 | 8 GB      | Wazuh installed | Wazuh 4.14.10 all-in-one (indexer, manager, dashboard) via the installation assistant; 40 GB disk, below the 50 GB Wazuh recommends, fine for 3 agents. Agents: DC01 (003), WS01 (004), web01 (005), all v4.14.10. fw01 logs: pfSense remote syslog (RFC 5424) to rsyslog on 10.10.30.10:514, written to /var/log/pfsense/pfsense.log (fw01 only), read by Wazuh as a localfile |

## Active Directory

| Item          | Value                                          |
| ------------- | ---------------------------------------------- |
| Domain        | dundermifflin.local                            |
| NetBIOS name  | DUNDERMIFFLIN                                  |
| DNS           | dc01, with fw01 forwarding external queries; reverse zone 20.10.10.in-addr.arpa |
| Status        | Promoted 23 Nov 2026 (new forest, dc01)        |
| OU structure  | OU=DunderMifflin: Users (one OU per department), Computers (Workstations, Servers), Groups, Admins, Service Accounts |
| Groups        | One SG- security group per department          |
| Password policy | Default Domain Policy: minimum 15 characters (relaxed length limits on), complexity on, history 24, no expiry, minimum age 1 day |
| Lockout policy  | 5 failed attempts, 15 minute lockout, counter resets after 15 minutes |
| File shares   | On dc01 (C:\Shares): Company (all staff), Sales, Accounting, HR, Management. Modify by SG- group, access-based enumeration on. Fictional sample files. Script: [configs/ad/create-shares.ps1](../configs/ad/create-shares.ps1) |
| Drive maps    | GPO `U - Drive Maps` linked to DunderMifflin/Users: S: Company (all), T: Sales, U: Accounting (SG-Sales/SG-Accounting or SG-Management), R: HR, M: Management, by item-level targeting |
| Build script  | [configs/ad/create-ous-users.ps1](../configs/ad/create-ous-users.ps1) |

## Accounts

Passwords are stored in KeePass only, never in this repository.

| Account | System | Purpose | Deliberately weak |
| ------- | ------ | ------- | ----------------- |
| admin | fw01 | pfSense web UI administrator (default password changed) | No |
| Nick | ws01 | Local account created during install | No |
| Administrator | dundermifflin.local | Built-in domain Administrator (was dc01's local Administrator) | No |
| DSRM | dc01 | Directory Services Restore Mode recovery password | No |
| adm.nick | dundermifflin.local | IT admin account (Domain Admins), used for all admin work | No |
| 15 staff accounts (firstname.lastname) | dundermifflin.local | Dunder Mifflin employees, one per department OU; must change password at first logon | No |
| TBC | web01, siem01 | Sudo admin accounts | No |
| TBC | kali | Attacker account (default kali/kali changed) | No |

## Firewall

Rules are defined in [firewall-rules.md](firewall-rules.md) and justified by [network-security-policy.md](network-security-policy.md). Implementation status:

| Area | Status |
| --- | --- |
| Aliases | Done |
| WAN port forward to web01 | Done, tested from kali (3 Nov 2026) |
| LAN rules, default allow rules disabled | Done, tested 9 Nov 2026 |
| DMZ and MGMT rules | Done, tested 23 Nov 2026 (siem01 updates, web01 agent ports) |
| Remote syslog to siem01 | Done, tested 23 Nov 2026 (blocks alert as Wazuh rule 87701) |
| OpenVPN | Not started |
| Simulated internet and UPLINK | Done, tested 9 Nov 2026 (isolation confirmed with UPLINK disconnected) |

## Evaluation licence clock

| Host | Installed  | Activate by | Expires    | Rearms used |
| ---- | ---------- | ----------- | ---------- | ----------- |
| dc01 | 25/10/2026 | 04/11/2026  | 23/04/2027 | 0 of 5      |
| ws01 | 25/10/2026 | n/a         | 23/01/2027 | TBC         |