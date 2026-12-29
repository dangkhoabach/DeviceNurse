# Security policy

## Reporting a vulnerability

Please report security issues privately, not in a public issue:

- **GitHub:** Security tab → **Report a vulnerability** on this repository, or
- **Contact form** on [dangkhoabach.vn](https://dangkhoabach.vn), asking for a private channel.

Include the app version (About DeviceNurse), your macOS version and the steps to reproduce. **Take serial numbers and
names out** of reports and pictures you attach. You will get a reply within a week. Please give a fix the chance to
ship before you disclose the issue publicly.

## Supported versions

Only the latest release gets security fixes. It reaches you through **Check for Updates…**, or download it from
[apps.dangkhoabach.vn/devicenurse](https://apps.dangkhoabach.vn/devicenurse).

## Scope

DeviceNurse runs on Macs that belong to other people, and what it says can decide about money. These are in scope:

- **A verdict that can be forged:** a locked or managed Mac that is shown as good, by the app or by the script. What
  only Apple's servers know is listed in the README and is not a flaw.
- **What leaves the Mac:** anything that is sent anywhere, apart from the updates an installed copy asks for.
- **What stays on the Mac:** a file or a setting that a copy run from a USB disk leaves behind, other than those the
  README names.
- **Private data in a report:** a full serial number, a UUID, the name of a user, a Mac or a network in a report that
  was made without asking for it.
- **The script:** a way to make `devicenurse.sh` run or change something through what it reads.
- **Updates:** installing an update that is not signed with the release key.

Out of scope:

- A Mac that is already compromised: whoever controls macOS controls what macOS tells the app.
- A report that somebody changed afterwards. It is a note, not a certificate.
