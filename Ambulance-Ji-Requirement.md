# Ambulance Management System (Ambulance-Ji)

Short name: **Ambulance Ji** - "Ji" stands for *Management System*, so Ambulance-Ji is a Ambulance Management System.
Dispatches ambulances, tracks trips and manages vehicles, crew and billing.
Platform: offline-first Flutter apps (Android mobile, Windows desktop) with a local SQLite database on every device.
Central copy: a Google Sheet reached through a Google Apps Script web app (same architecture as Church-Ji).

## Organization and user setup

- One **organization** per installation. The hierarchy is: **Ambulance-Ji > Organization > Admin > Users**.
- One primary admin per organization. The admin enters the organization name, uploads the logo and manages users.
- Each organization has completely isolated data. Another organization's admin or users must never see this organization's records or users.
- Branches / departments / locations are created by the admin (or by a role allowed to).
- The admin owns the organization's Google Sheet web-app URL and the organization (invite) code.
- Store every record in the local database first, on admin and user devices. Sync when the internet is on.

## Authentication (same as Church-Ji)

1. **Admin, once:** installs the app, chooses **I am the admin**, enters mobile number, name, organization name and the Google Sheet web-app URL (an in-app setup guide has a *Copy script* button). The organization is created and an **invite code** is shown under Users.
2. **Team member:** chooses **I am a user**, enters mobile number, name and the invite code, then taps **Request access**.
3. **Approval:** the admin opens **Users & roles**, approves the device, and (optionally) gives roles. Login is a one-time activity: after approval the app opens straight in.
4. No passwords. Each approved device keeps a secret token; the sheet stores only its hash. Remember the device, refresh the token, never ask for login every time.
5. Admin can:
   - Approve or reject access requests
   - Give one or more roles to a person
   - Disable an account (role ended)
   - Revoke user access / force logout on all devices
   - Recover the organization on a new device with the admin key

## Roles

| Role | Typical access |
|---|---|
| Admin | Whole organization, users, roles, settings, backup, audit log |
| Dispatcher | receive calls, assign vehicles |
| Driver / Paramedic | accept trips, record patient details |
| Fleet Manager | vehicles, maintenance, reports |
| Accountant | billing |

The role matrix is enforced in the app and again in the Google Apps Script backend: a device never receives data its roles may not read.

## Core modules

### Emergency calls and bookings

- caller
- patient
- pickup
- destination
- type (basic, ICU)
- priority
- time

### Dispatch and trips

- ambulance
- crew
- dispatch time
- arrival time
- drop time
- distance
- status

### Vehicles

- registration number
- type
- equipment checklist
- insurance
- fitness
- service due

### Crew and shifts

- driver
- paramedic
- roster
- licence expiry

### Patient care record

- vitals
- first aid given
- handover to hospital

### Billing

- distance-based charge
- waiting charge
- payment
- receipt

## Alerts and colour coding

The alert period is configurable by the administrator (7, 10, 15 or 30 days).

| Status | Rule | Colour |
|---|---|---|
| Expired / overdue | Insurance, fitness, licence or service overdue | Light red |
| Due soon | Within the alert period | Orange |
| Ready | Vehicle and crew available | Green |

Additional features:

- Daily summary notification.
- Push notifications for assignments, approvals and due dates.
- Overdue / expired items report.
- Filter by date.
- Change history of every record.

## Approval workflow

- Optional approval for sensitive actions (discounts, refunds, cancellations, high-value or irreversible entries).
- Request, approve, reject (with reason), send back.
- Full approval history on every record.

## Offline database synchronization

| Component | Description |
|---|---|
| Mobile / Desktop application | Admin and user devices |
| Local Database | SQLite - all records available without internet |
| Sync Engine | Background synchronization when the internet is available |
| Central copy | Google Sheet through the Apps Script web app |

### Synchronization features

1. Save every new record locally first.
2. Automatically sync when the internet becomes available.
3. Show the pending synchronization count.
4. Show the last successful sync date and time.
5. Retry failed synchronization automatically.
6. Support multiple devices per user.
7. Sync changes across all approved organization devices by the organization code.
8. Prevent duplicate records.
9. Handle simultaneous updates from different devices.
10. Provide a manual **Sync Now** option.

**Very important:** implement conflict resolution. If two users edit the same record offline, the application must detect the conflict rather than silently overwrite one person's changes.

Maintain a synchronization queue with unique record IDs (AMB-yyyy-nnnn style numbers for business documents), version numbers, timestamps and deletion markers (soft deletes).

## Backup and restore

| Feature | Description |
|---|---|
| Export all | Export complete organization data |
| Import | Import a previously exported backup |
| Scheduled backup | Automatic backup |
| Manual backup | User can create a backup anytime |
| Restore | Restore from backup |
| Backup history | Date, size and status |
| Backup verification | Check integrity before restoration |

### Rules

- Encrypted backup files.
- Password-protected exports.
- Include only text.
- Export metadata and record relationships.
- Validate imported data before applying it.
- Never overwrite existing records without confirmation.

## Dashboard

Give Admin and Users different dashboards.

- Trips per day
- Response time
- Vehicle availability
- Revenue
- Maintenance due
- Alerts: overdue / expiring items

**Quick actions**

- New call
- Dispatch ambulance
- Close trip
- Vehicle status
- Generate bill
- Maintenance due

## Reports and export

- Trips per day
- Response time
- Vehicle availability
- Revenue
- Maintenance due
- Crew roster
- Date-range filter
- Export to **Excel, PDF and CSV**

## Burger menu

- Profile
- Settings
- Notifications
- Synchronization Status
- Backup / Restore
- Privacy & Security
- Help & Support
- About App
- Logout

## Common features (shared across all Ji apps)

| Priority | Feature | Description |
|---|---|---|
| High | User authentication and role management | As described above |
| High | Audit logs | Track who created, edited or deleted records |
| High | Offline support | Local SQLite database, sync when online |
| High | Notifications and reminders | Daily and push notifications |
| Medium | Dashboard and reporting | Role-based dashboards |
| Medium | Document and file attachments | Links and small files |
| Medium | Approval workflows | Request, approve, reject |
| Medium | Export to Excel / PDF | Reports and backups |
| Medium | Multiple languages | English, Kannada, Tamil, Hindi, etc. |
| Medium | Dark mode | Better user experience |
| Later | Subscription and licensing management | Plan, user limit and expiry per organization |

## Search and filters

**Global search**

- Patient name
- Caller mobile
- Vehicle number

**Filters**

- Status
- Alert colour (overdue / due soon / valid)
- Date range
- Branch / department

## Technology

| Item | Choice |
|---|---|
| Mobile application | Flutter (Android) |
| Desktop application | Flutter (Windows) |
| Local database | SQLite |
| Central database | Google Sheet (Apps Script web app) |
| Authentication | Mobile number + invite code with admin approval (as Church-Ji) |
