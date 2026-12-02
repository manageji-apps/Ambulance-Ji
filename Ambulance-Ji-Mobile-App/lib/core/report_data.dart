import 'db.dart';
import 'store.dart';
import 'util.dart';

class ReportTable {
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
  final List<String> notes;
  ReportTable(this.title, this.headers, this.rows, {this.notes = const []});
}

class DateRange {
  final DateTime from, to; // inclusive
  const DateRange(this.from, this.to);
  bool has(String? s) {
    final d = parseDate(s);
    return d != null && !d.isBefore(from) && !d.isAfter(to);
  }

  String get label => '${fmtDate(dateStr(from))} to ${fmtDate(dateStr(to))}';
}

String _n(num v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(1);
String d(Rec x, String k) => x.s(k).isEmpty ? '' : fmtDate(x.s(k));

/// The reports of the requirements document. Every figure is calculated from the recorded data, not typed in.
const reportNames = ['Ambulances', 'Ambulances by status', 'Overdue ambulances', 'Crew', 'Overdue crew', 'Calls and trips', 'Calls and trips by status', 'Overdue calls and trips', 'Patient care records', 'Trip charges', 'Trip charges by mode', 'Overdue trip charges'];

Future<ReportTable> buildReport(String name, DateRange r) async {
  switch (name) {
    case 'Ambulances':
      final rows = [for (final x in await Store.sorted(tVehicle)) if (r.has(x.s('insuranceExpiry'))) [x.s('regNo'), x.s('type'), x.s('equipment'), d(x, 'insuranceExpiry'), d(x, 'fitnessExpiry'), d(x, 'serviceDue')]];
      return ReportTable(name, ['Reg no', 'Type', 'Equipment', 'Insurance expiry', 'Fitness expiry', 'Service due'], rows, notes: []);
    case 'Ambulances by status':
      final rs = [for (final x in await Store.list(tVehicle)) if (r.has(x.s('insuranceExpiry'))) x];
      final by = <String, int>{};
      for (final x in rs) {
        final k = x.s('status').isEmpty ? '(none)' : x.s('status');
        by[k] = (by[k] ?? 0) + 1;
      }
      final rows = [for (final e in by.entries) [e.key, '${e.value}']];
      rows.sort((a, b) => a[0].compareTo(b[0]));
      return ReportTable(name, ['Status', 'Count'], rows, notes: [r.label]);
    case 'Overdue ambulances':
      final rows = [for (final x in await Store.sorted(tVehicle)) if (r.has(x.s('insuranceExpiry')) && (vehicleAlert(x) == 3)) [x.s('regNo'), x.s('type'), x.s('equipment'), d(x, 'insuranceExpiry'), d(x, 'fitnessExpiry'), d(x, 'serviceDue')]];
      return ReportTable(name, ['Reg no', 'Type', 'Equipment', 'Insurance expiry', 'Fitness expiry', 'Service due'], rows, notes: ['Records whose date has passed and which are not finished.']);
    case 'Crew':
      final rows = [for (final x in await Store.sorted(tCrewm)) if (r.has(x.s('licenceExpiry'))) [x.s('name'), x.s('role'), x.s('mobile'), d(x, 'licenceExpiry'), x.s('shift')]];
      return ReportTable(name, ['Name', 'Role', 'Mobile', 'Licence expiry', 'Shift'], rows, notes: []);
    case 'Overdue crew':
      final rows = [for (final x in await Store.sorted(tCrewm)) if (r.has(x.s('licenceExpiry')) && (crewmAlert(x) == 3)) [x.s('name'), x.s('role'), x.s('mobile'), d(x, 'licenceExpiry'), x.s('shift')]];
      return ReportTable(name, ['Name', 'Role', 'Mobile', 'Licence expiry', 'Shift'], rows, notes: ['Records whose date has passed and which are not finished.']);
    case 'Calls and trips':
      final rows = [for (final x in await Store.sorted(tCall)) if (r.has(x.s('callDate'))) [x.s('no'), x.s('caller'), x.s('callerMobile'), x.s('patient'), x.s('pickup'), x.s('destination'), d(x, 'callDate')]];
      return ReportTable(name, ['No', 'Caller', 'Caller mobile', 'Patient', 'Pickup', 'Destination', 'Call date'], rows, notes: []);
    case 'Calls and trips by status':
      final rs = [for (final x in await Store.list(tCall)) if (r.has(x.s('callDate'))) x];
      final by = <String, int>{};
      for (final x in rs) {
        final k = x.s('status').isEmpty ? '(none)' : x.s('status');
        by[k] = (by[k] ?? 0) + 1;
      }
      final rows = [for (final e in by.entries) [e.key, '${e.value}']];
      rows.sort((a, b) => a[0].compareTo(b[0]));
      return ReportTable(name, ['Status', 'Count'], rows, notes: [r.label]);
    case 'Overdue calls and trips':
      final rows = [for (final x in await Store.sorted(tCall)) if (r.has(x.s('callDate')) && (callAlert(x) == 3)) [x.s('no'), x.s('caller'), x.s('callerMobile'), x.s('patient'), x.s('pickup'), x.s('destination'), d(x, 'callDate')]];
      return ReportTable(name, ['No', 'Caller', 'Caller mobile', 'Patient', 'Pickup', 'Destination', 'Call date'], rows, notes: ['Records whose date has passed and which are not finished.']);
    case 'Patient care records':
      final rows = [for (final x in await Store.sorted(tCare)) if (r.has(x.s('noteDate'))) [x.s('callName'), x.s('vitals'), x.s('handoverTo'), x.s('handoverTime'), d(x, 'noteDate')]];
      return ReportTable(name, ['Emergency call', 'Vitals', 'Handover to', 'Handover time', 'Note date'], rows, notes: []);
    case 'Trip charges':
      final rows = [for (final x in await Store.sorted(tCharge)) if (r.has(x.s('chargeDate'))) [x.s('no'), x.s('callName'), d(x, 'chargeDate'), x.s('distanceKm'), x.s('ratePerKm'), x.s('waiting'), x.s('amount')]];
      return ReportTable(name, ['No', 'Emergency call', 'Charge date', 'Distance km', 'Rate per km', 'Waiting', 'Amount'], rows, notes: []);
    case 'Trip charges by mode':
      final rs = [for (final x in await Store.list(tCharge)) if (r.has(x.s('chargeDate'))) x];
      final by = <String, List<Rec>>{};
      for (final x in rs) {
        by.putIfAbsent(x.s('mode').isEmpty ? '(none)' : x.s('mode'), () => []).add(x);
      }
      final rows = [for (final e in by.entries) [e.key, '${e.value.length}', _n(e.value.fold<double>(0, (a, x) => a + (double.tryParse(x.s('amount')) ?? 0)))]];
      rows.sort((a, b) => a[0].compareTo(b[0]));
      return ReportTable(name, ['Mode', 'Count', 'Amount'], rows, notes: [r.label]);
    case 'Overdue trip charges':
      final rows = [for (final x in await Store.sorted(tCharge)) if (r.has(x.s('chargeDate')) && (chargeAlert(x) == 3)) [x.s('no'), x.s('callName'), d(x, 'chargeDate'), x.s('distanceKm'), x.s('ratePerKm'), x.s('waiting'), x.s('amount')]];
      return ReportTable(name, ['No', 'Emergency call', 'Charge date', 'Distance km', 'Rate per km', 'Waiting', 'Amount'], rows, notes: ['Records whose date has passed and which are not finished.']);
  }
  return ReportTable(name, ['Report'], const [], notes: ['Unknown report']);
}
