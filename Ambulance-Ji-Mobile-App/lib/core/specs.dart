import 'package:flutter/material.dart';

import 'app_state.dart';
import 'db.dart';
import 'perms.dart';
import 'store.dart';
import 'util.dart';
import '../widgets.dart';

// ====================================================================== record types
const tUnit = 'unit'; // branch / department: the scope a person is assigned to
const tVehicle = 'vehicle';
const tCrewm = 'crewm';
const tCall = 'call';
const tCare = 'care';
const tCharge = 'charge';
const tAudit = 'audit';
const tSettings = 'settings';
const entityTypes = {tUnit, tVehicle, tCrewm, tCall, tCare, tCharge, tAudit, tSettings};
/// Types where the newest write simply wins (no conflict dialog).
const lastWriterWinsTypes = {tAudit, tSettings};
/// Types that must reach a new device before the records that refer to them.
const syncFirstTypes = {tUnit, tVehicle, tCrewm};

// ====================================================================== field model
enum FT { text, multiline, number, money, date, time, choice, ref, multiref, flag, phone, email }

class Fld {
  final String key, label;
  final FT t;
  final List<String> opts;
  final String? ref; // record type this field points to
  final bool req;
  final String? hint;
  final String? def;
  const Fld(this.key, this.label, this.t, {this.opts = const [], this.ref, this.req = false, this.hint, this.def});
}

/// A one-tap workflow button on a record (Approve, Resolve, Check out ...): sets fields and saves.
class RecAction {
  final String label;
  final IconData icon;
  final Set<String>? roles; // null = anyone who may edit the record
  final bool Function(Rec) visible;
  final Map<String, dynamic> Function(Rec) apply;
  final String? confirm;
  const RecAction(this.label, this.icon, this.visible, this.apply, {this.roles, this.confirm});
}

/// Records of another type that point to this one (replies of a ticket, movements of an item ...), shown on the detail screen.
class ChildDef {
  final String type, refKey, label;
  const ChildDef(this.type, this.refKey, this.label);
}

typedef SpecBefore = Future<Map<String, dynamic>?> Function(Map<String, dynamic> data, Rec? existing);
typedef SpecAfter = Future<void> Function(Rec rec);

/// 0 = none, 1 = fine (green), 2 = soon (orange), 3 = overdue / expired (light red).
Color? alertTint(int level) => switch (level) { 3 => const Color(0xFFFFDADA), 2 => const Color(0xFFFFE8CC), 1 => const Color(0xFFDDF3E1), _ => null };
Color alertColor(int level) => switch (level) { 3 => const Color(0xFFE5484D), 2 => const Color(0xFFF08A24), _ => const Color(0xFF2EA66B) };

class Spec {
  final String type, title, plural;
  final IconData icon;
  final Color color;
  final List<Fld> fields;
  final String Function(Rec) titleOf;
  final String Function(Rec) subtitleOf;
  final String? statusKey; // field shown as a coloured chip
  final String? numberPrefix; // e.g. 'TKT' -> TKT-2026-001 in field `no`
  final String? dateKey; // used to sort
  final bool descending;
  final int Function(Rec)? alert; // colour coding of a row (see alertTint)
  final List<RecAction> actions;
  final List<ChildDef> children;
  final SpecBefore? beforeSave;
  final SpecAfter? afterSave;
  final int? alertRecent; // the Alerts screen only lists records of the last N days (history types)
  final String? privType; // (not used by the generated apps)
  final List<Fld> privFields;
  const Spec({
    required this.type, required this.title, required this.plural, required this.icon, required this.color, required this.fields,
    required this.titleOf, required this.subtitleOf, this.statusKey, this.numberPrefix, this.dateKey, this.descending = false,
    this.alert, this.actions = const [], this.children = const [], this.beforeSave, this.afterSave, this.alertRecent, this.privType, this.privFields = const [],
  });

  Fld? field(String k) {
    for (final f in [...fields, ...privFields]) {
      if (f.key == k) return f;
    }
    return null;
  }
}

String _s(Rec r, String k) => r.s(k);

/// 1234567.5 -> "12,34,567.50" (Indian digit grouping).
String money(num v) {
  final neg = v < 0;
  final parts = v.abs().toStringAsFixed(2).split('.');
  var i = parts[0];
  if (i.length > 3) {
    final last3 = i.substring(i.length - 3);
    var rest = i.substring(0, i.length - 3);
    final g = <String>[];
    while (rest.length > 2) {
      g.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) g.insert(0, rest);
    i = '${g.join(',')},$last3';
  }
  return '${neg ? '-' : ''}$i.${parts[1]}';
}

/// Colour of a status chip.
Color statusColor(String s) {
  const green = {'Active', 'Approved', 'Completed', 'Resolved', 'Closed', 'Done', 'Present', 'Received', 'Valid', 'Delivered', 'Paid', 'Available', 'Verified', 'Passed', 'Fixed'};
  const orange = {'Pending', 'Planned', 'Requested', 'Submitted', 'New', 'Open', 'In progress', 'In Progress', 'On hold', 'On Hold', 'Assigned', 'Waiting', 'Late', 'Half day', 'Draft', 'Scheduled', 'Due soon', 'Low stock'};
  const red = {'Rejected', 'Cancelled', 'Inactive', 'Absent', 'Overdue', 'Expired', 'Breached', 'Urgent', 'Failed', 'Out of stock', 'Suspended'};
  if (green.contains(s)) return const Color(0xFF2E9E5B);
  if (orange.contains(s)) return const Color(0xFFE08A00);
  if (red.contains(s)) return const Color(0xFFD64545);
  return const Color(0xFF3F7FEA);
}

double num_(Rec r, String k) => double.tryParse(r.s(k)) ?? 0;
String _joinNonEmpty(Iterable<String> a, [String sep = ' · ']) => a.where((x) => x.trim().isNotEmpty).join(sep);
int daysTo(String? date) {
  final d = parseDate(date);
  return d == null ? 99999 : d.difference(today()).inDays;
}
/// Light red when the date has passed, orange when it is within [soon] days, green otherwise (0 when there is no date).
int dateAlert(String? date, [int soon = 10]) {
  if (date == null || date.isEmpty) return 0;
  final n = daysTo(date);
  return n < 0 ? 3 : (n <= soon ? 2 : 1);
}

// ====================================================================== choices
const vehicleType = ['Basic', 'ICU', 'Neonatal', 'Mortuary', 'Air'];
const vehicleStatus = ['Available', 'On trip', 'Maintenance'];
const crewmRole = ['Driver', 'Paramedic', 'Attendant'];
const crewmShift = ['Day', 'Night', 'Rotating'];
const callType = ['Basic', 'ICU', 'Neonatal'];
const callPriority = ['Normal', 'High', 'Critical'];
const callStatus = ['New', 'Dispatched', 'On the way', 'Picked up', 'Completed', 'Cancelled'];
const chargeMode = ['Cash', 'UPI', 'Card', 'Bank transfer', 'Insurance', 'Other'];

final specUnit = Spec(
  type: tUnit, title: 'Branch', plural: 'Branches', icon: Icons.apartment_rounded, color: const Color(0xFF8B6CF0),
  fields: const [
    Fld('name', 'Name', FT.text, req: true),
    Fld('code', 'Code', FT.text),
    Fld('address', 'Address / location', FT.multiline),
    Fld('head', 'Head / in-charge', FT.text),
  ],
  titleOf: (r) => _s(r, 'name'), subtitleOf: (r) => _joinNonEmpty([_s(r, 'code'), _s(r, 'head')]),
);

final specVehicle = Spec(
  type: tVehicle, title: 'Ambulance', plural: 'Ambulances', icon: Icons.people_alt_rounded, color: const Color(0xFF2F6AE0),
  fields: [
    Fld('regNo', 'Reg no', FT.text, req: true),
    Fld('type', 'Type', FT.choice, opts: vehicleType, def: 'Basic'),
    Fld('equipment', 'Equipment', FT.text),
    Fld('insuranceExpiry', 'Insurance expiry', FT.date),
    Fld('fitnessExpiry', 'Fitness expiry', FT.date),
    Fld('serviceDue', 'Service due', FT.date),
    Fld('status', 'Status', FT.choice, opts: vehicleStatus, def: 'Available'),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => _joinNonEmpty([r.s('regNo')]),
  subtitleOf: (r) => _joinNonEmpty([r.s('type'), r.s('equipment'), fmtDate(r.s('insuranceExpiry'))]),
  statusKey: 'status',
  dateKey: 'insuranceExpiry',
  descending: true,
  alert: (r) => vehicleAlert(r),
  beforeSave: vehicleBefore,
);

final specCrewm = Spec(
  type: tCrewm, title: 'Crew member', plural: 'Crew', icon: Icons.receipt_long_rounded, color: const Color(0xFF2EA66B),
  fields: [
    Fld('name', 'Name', FT.text, req: true),
    Fld('role', 'Role', FT.choice, opts: crewmRole, def: 'Driver'),
    Fld('mobile', 'Mobile', FT.phone),
    Fld('licenceExpiry', 'Licence expiry', FT.date),
    Fld('shift', 'Shift', FT.choice, opts: crewmShift, def: 'Day'),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => _joinNonEmpty([r.s('name')]),
  subtitleOf: (r) => _joinNonEmpty([r.s('role'), r.s('mobile'), fmtDate(r.s('licenceExpiry'))]),
  dateKey: 'licenceExpiry',
  descending: true,
  alert: (r) => crewmAlert(r),
);

final specCall = Spec(
  type: tCall, title: 'Emergency call', plural: 'Calls and trips', icon: Icons.inventory_2_rounded, color: const Color(0xFFF08A24),
  fields: [
    Fld('caller', 'Caller', FT.text, req: true),
    Fld('callerMobile', 'Caller mobile', FT.phone),
    Fld('patient', 'Patient', FT.text),
    Fld('pickup', 'Pickup', FT.text, req: true),
    Fld('destination', 'Destination', FT.text),
    Fld('callDate', 'Call date', FT.date, req: true),
    Fld('callTime', 'Call time', FT.time),
    Fld('type', 'Type', FT.choice, opts: callType, def: 'Basic'),
    Fld('priority', 'Priority', FT.choice, opts: callPriority, def: 'Normal'),
    Fld('vehicleId', 'Ambulance', FT.ref, ref: tVehicle),
    Fld('driverId', 'Driver', FT.ref, ref: tCrewm),
    Fld('paramedicId', 'Paramedic', FT.ref, ref: tCrewm),
    Fld('distanceKm', 'Distance km', FT.number),
    Fld('dispatchAt', 'Dispatch at', FT.time),
    Fld('arrivalAt', 'Arrival at', FT.time),
    Fld('dropAt', 'Drop at', FT.time),
    Fld('status', 'Status', FT.choice, opts: callStatus, def: 'New'),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => _joinNonEmpty([r.s('no'), r.s('patient'), r.s('pickup')]),
  subtitleOf: (r) => _joinNonEmpty([r.s('priority'), r.s('type'), r.s('vehicleName'), r.s('status')]),
  statusKey: 'status',
  numberPrefix: 'TRP',
  dateKey: 'callDate',
  descending: true,
  alert: (r) => callAlert(r),
  beforeSave: callBefore,
  actions: [
      RecAction('Dispatch', Icons.send_rounded, (r) => r.s('status') == 'New', (r) => {'status': 'Dispatched'}, roles: {'org_admin', 'manager', 'dispatcher'}, ),
      RecAction('On the way', Icons.local_shipping_rounded, (r) => r.s('status') == 'Dispatched', (r) => {'status': 'On the way'}, roles: {'org_admin', 'manager', 'dispatcher', 'crew'}, ),
      RecAction('Picked up', Icons.accessible_rounded, (r) => r.s('status') == 'On the way', (r) => {'status': 'Picked up'}, roles: {'org_admin', 'manager', 'dispatcher', 'crew'}, ),
      RecAction('Complete', Icons.task_alt, (r) => r.s('status') == 'Picked up' || r.s('status') == 'On the way', (r) => {'status': 'Completed'}, roles: {'org_admin', 'manager', 'dispatcher', 'crew'}, ),
    ],
  children: [ChildDef(tCare, 'callId', 'Patient care record'), ChildDef(tCharge, 'callId', 'Trip charges')],
);

final specCare = Spec(
  type: tCare, title: 'Patient care record', plural: 'Patient care records', icon: Icons.event_note_rounded, color: const Color(0xFF8B6CF0),
  fields: [
    Fld('callId', 'Emergency call', FT.ref, ref: tCall, req: true),
    Fld('vitals', 'Vitals', FT.text),
    Fld('firstAid', 'First aid', FT.multiline),
    Fld('handoverTo', 'Handover to', FT.text),
    Fld('handoverTime', 'Handover time', FT.time),
    Fld('noteDate', 'Note date', FT.date),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => _joinNonEmpty([r.s('callName')]),
  subtitleOf: (r) => _joinNonEmpty([r.s('vitals'), r.s('handoverTo'), r.s('handoverTime')]),
  dateKey: 'noteDate',
  descending: true,
);

final specCharge = Spec(
  type: tCharge, title: 'Trip charge', plural: 'Trip charges', icon: Icons.assignment_rounded, color: const Color(0xFFE5484D),
  fields: [
    Fld('callId', 'Emergency call', FT.ref, ref: tCall, req: true),
    Fld('chargeDate', 'Charge date', FT.date, req: true),
    Fld('distanceKm', 'Distance km', FT.number),
    Fld('ratePerKm', 'Rate per km', FT.money),
    Fld('waiting', 'Waiting', FT.money),
    Fld('amount', 'Amount', FT.money),
    Fld('paid', 'Paid', FT.money),
    Fld('balance', 'Balance', FT.money),
    Fld('mode', 'Mode', FT.choice, opts: chargeMode, def: 'Cash'),
    Fld('unitId', 'Branch', FT.ref, ref: tUnit),
  ],
  titleOf: (r) => _joinNonEmpty([r.s('no'), r.s('callName')]),
  subtitleOf: (r) => _joinNonEmpty([fmtDate(r.s('chargeDate')), r.s('distanceKm'), (r.s('ratePerKm').isEmpty ? '' : money(num_(r, 'ratePerKm')))]),
  numberPrefix: 'RCP',
  dateKey: 'chargeDate',
  descending: true,
  alert: (r) => chargeAlert(r),
  beforeSave: chargeBefore,
);

final Map<String, Spec> specs = {
  tUnit: specUnit,
  tVehicle: specVehicle,
  tCrewm: specCrewm,
  tCall: specCall,
  tCare: specCare,
  tCharge: specCharge,
};

/// Choices a person may pick (approvals can only be given by the right roles; the spreadsheet script refuses them from anyone else).
List<String> domainOptions(Spec spec, Fld f, Map<String, dynamic> v) {
  return f.opts;
}

/// Called when a field changes in a form (dependent choices).
void domainOnChange(Spec spec, String key, Map<String, dynamic> v) {
}

void _say(String m) {
  final c = navKey.currentContext;
  if (c != null) toast(c, m);
}

double _r2(double v) => double.parse(v.toStringAsFixed(2));

double _nv(dynamic v) => double.tryParse('${v ?? ''}') ?? 0;


int vehicleAlert(Rec r) => vehAlert(r);

Future<Map<String, dynamic>?> vehicleBefore(Map<String, dynamic> data, Rec? existing) async {
  final d = data;
  if (existing == null && '${d['regNo'] ?? ''}'.isNotEmpty) {
    if ((await Store.list(tVehicle)).any((x) => x.s('regNo').toLowerCase() == '${d['regNo'] ?? ''}'.toLowerCase())) {
      _say('This reg no already exists.');
      return null;
    }
  }
  return d;
}

int crewmAlert(Rec r) {
  return dateAlert(r.s('licenceExpiry'), 30);
}

int callAlert(Rec r) {
  if ({'Completed', 'Cancelled'}.contains(r.s('status'))) return 1;
  return dateAlert(r.s('callDate'), 0);
}

Future<Map<String, dynamic>?> callBefore(Map<String, dynamic> data, Rec? existing) async {
  final d = data;
  if ('${d['vehicleId'] ?? ''}'.isNotEmpty && '${d['driverId'] ?? ''}'.isEmpty && '${d['status']}' == 'Dispatched') {
    _say('Choose the driver before dispatching.');
    return null;
  }
  return d;
}

int chargeAlert(Rec r) {
  if (num_(r, 'balance') <= 0.5) return 1;
  return dateAlert(r.s('chargeDate'), 0);
}

Map<String, dynamic> _calcCharge(Map<String, dynamic> d) {
  d['amount'] = double.parse((_nv(d['distanceKm'])*_nv(d['ratePerKm'])+_nv(d['waiting'])).toStringAsFixed(2));
  d['balance'] = double.parse((_nv(d['amount'])-_nv(d['paid'])).toStringAsFixed(2));
  return d;
}

Future<Map<String, dynamic>?> chargeBefore(Map<String, dynamic> data, Rec? existing) async {
  final d = data;
  _calcCharge(d);
  return d;
}
int vehAlert(Rec r) {
  var worst = 0;
  for (final k in ['insuranceExpiry', 'fitnessExpiry', 'serviceDue']) {
    final a = dateAlert(r.s(k), 30);
    if (a > worst) worst = a;
  }
  return worst;
}
