import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ambulance_ji/core/app_state.dart';
import 'package:ambulance_ji/core/db.dart';
import 'package:ambulance_ji/core/report_data.dart';
import 'package:ambulance_ji/core/store.dart';
import 'package:ambulance_ji/core/util.dart';
import 'package:ambulance_ji/screens/dashboard.dart';
import 'package:ambulance_ji/screens/forms.dart';
import 'package:ambulance_ji/screens/notifications_screen.dart';
import 'package:ambulance_ji/screens/reports_screen.dart';
import 'package:ambulance_ji/ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final ids = <String, String>{};
final samples = <String, Map<String, dynamic>>{
    tVehicle: {"regNo": "Sample reg no", "type": "Basic", "equipment": "Sample equipment", "insuranceExpiry": "2026-12-05", "fitnessExpiry": "2026-12-05", "serviceDue": "2026-12-05", "status": "Available"},
    tCrewm: {"name": "Sample name", "role": "Driver", "mobile": "9000000001", "licenceExpiry": "2026-12-05", "shift": "Day"},
    tCall: {"caller": "Sample caller", "callerMobile": "9000000001", "patient": "Sample patient", "pickup": "Sample pickup", "destination": "Sample destination", "callDate": "2026-11-25", "callTime": "10:00", "type": "Basic", "priority": "Normal", "distanceKm": "2", "dispatchAt": "10:00", "arrivalAt": "10:00", "dropAt": "10:00", "status": "New"},
    tCare: {"vitals": "Sample vitals", "firstAid": "Sample note", "handoverTo": "Sample handover to", "handoverTime": "10:00", "noteDate": "2026-11-25"},
    tCharge: {"chargeDate": "2026-11-25", "distanceKm": "2", "ratePerKm": "100", "waiting": "100", "amount": "100", "paid": "100", "balance": "100", "mode": "Cash"},
};

Future<void> show(WidgetTester t, Widget w, {Size size = const Size(420, 900)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  await t.runAsync(() async {
    await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), builder: (c, child) => SkyBackground(child: child!), home: KeyedSubtree(key: UniqueKey(), child: w)));
    for (var i = 0; i < 3; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 100));
    }
  });
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('ji_test');
    await databaseFactory.setDatabasesPath(dir.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => dir.path);
    final a = AppState.instance;
    a.session = {'mobile': '9000000001', 'name': 'Admin One', 'role': 'admin', 'status': 'approved', 'orgId': 'org1', 'local': true};
    a.org = {'id': 'org1', 'name': 'Grace Org', 'code': 'ABCDEFGH'};
    final u = await Store.save(tUnit, data: {'name': 'Main branch'});
    ids[tUnit] = u.id;
    for (final e in samples.entries) {
      final d = {...e.value};
      if (specs[e.key]!.field('unitId') != null) d['unitId'] = u.id;
      ids[e.key] = (await Store.save(e.key, data: d)).id;
    }
  });

  testWidgets('dashboard on a phone and on a wide window', (t) async {
    await show(t, Scaffold(body: DashboardBody(open: (_) {})));
    expect(find.text('At a Glance'), findsOneWidget);
    await show(t, Scaffold(body: DashboardBody(open: (_) {}, showTools: false)), size: const Size(1280, 800));
    expect(find.text('At a Glance'), findsOneWidget);
  });

  testWidgets('every list, detail and form renders', (t) async {
    for (final spec in specs.values) {
      await show(t, EntityListScreen(spec: spec));
      expect(find.byType(RecordRow), findsWidgets, reason: spec.plural);
      await show(t, EntityDetailScreen(id: ids[spec.type]!, spec: spec));
      expect(find.text(spec.title), findsWidgets, reason: spec.title);
      await show(t, EntityEditScreen(spec: spec, id: ids[spec.type]));
      expect(find.byType(TextFormField), findsWidgets, reason: spec.title);
    }
  });

  testWidgets('alerts and reports', (t) async {
    await show(t, const NotificationsScreen());
    await show(t, const ReportsScreen());
    for (final n in reportNames) {
      final r = await t.runAsync(() => buildReport(n, DateRange(DateTime(2000), DateTime(2100))));
      expect(r!.headers, isNotEmpty, reason: n);
    }
  });
  test('vehicle: before-save rules accept the saved sample record', () async {
    final rec = await Store.get(ids[tVehicle]!);
    final d = await vehicleBefore({...rec!.data}, rec);
    expect(d, isNotNull);
  });
  test('call: before-save rules accept the saved sample record', () async {
    final rec = await Store.get(ids[tCall]!);
    final d = await callBefore({...rec!.data}, rec);
    expect(d, isNotNull);
  });
  test('charge: before-save rules accept the saved sample record', () async {
    final rec = await Store.get(ids[tCharge]!);
    final d = await chargeBefore({...rec!.data}, rec);
    expect(d, isNotNull);
  });
}
