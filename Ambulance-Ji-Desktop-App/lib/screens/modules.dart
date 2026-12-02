import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/perms.dart';
import '../core/store.dart';
import '../core/util.dart';
import '../ui.dart';
import 'forms.dart';
import 'notifications_screen.dart';
import 'reports_screen.dart';
import 'users_screen.dart';
import 'backup_screen.dart';


/// One module of the app (a tile on the phone dashboard, an entry in the Windows sidebar).
class Module {
  final IconData icon;
  final String label;
  final Color color;
  final bool Function() visible;
  final Widget Function() build;
  final bool badge; // pending-approval badge
  const Module(this.icon, this.label, this.color, this.visible, this.build, {this.badge = false});
}

List<Module> allModules() => [
      Module(Icons.people_alt_rounded, 'Ambulances', const Color(0xFF2F6AE0), () => Perms.canRead(tVehicle), () => EntityListScreen(spec: specVehicle)),
      Module(Icons.receipt_long_rounded, 'Crew', const Color(0xFF2EA66B), () => Perms.canRead(tCrewm), () => EntityListScreen(spec: specCrewm)),
      Module(Icons.inventory_2_rounded, 'Calls and trips', const Color(0xFFF08A24), () => Perms.canRead(tCall), () => EntityListScreen(spec: specCall, prefill: {'callDate': dateStr(today())})),
      Module(Icons.event_note_rounded, 'Patient care records', const Color(0xFF8B6CF0), () => Perms.canRead(tCare), () => EntityListScreen(spec: specCare)),
      Module(Icons.assignment_rounded, 'Trip charges', const Color(0xFFE5484D), () => Perms.canRead(tCharge), () => EntityListScreen(spec: specCharge, prefill: {'chargeDate': dateStr(today())})),

      Module(Icons.apartment_rounded, 'Branches', const Color(0xFF8B6CF0), () => Perms.canRead(tUnit), () => EntityListScreen(spec: specUnit)),
      Module(Icons.notifications_active_rounded, 'Alerts', accentViolet, () => true, () => const NotificationsScreen()),
      Module(Icons.insights_rounded, 'Reports', accentSky, () => Perms.reports, () => const ReportsScreen()),
      Module(Icons.manage_accounts_rounded, 'Users', accentViolet, () => AppState.instance.isAdmin, () => const UsersScreen()),
      Module(Icons.how_to_reg_rounded, 'Approvals', accentPink, () => AppState.instance.isAdmin, () => const UsersScreen(), badge: true),
      Module(Icons.backup_rounded, 'Backup', accentGreen, () => true, () => const BackupScreen()),
    ];

List<Module> visibleModules() => [for (final m in allModules()) if (m.visible()) m];

/// "+" shortcuts. Only what this person's roles may add.
List<(IconData, String, Color, Widget Function())> quickAddItems() => [
      if (Perms.canWrite(tVehicle)) (Icons.people_alt_rounded, 'Add ambulance', const Color(0xFF2F6AE0), () => EntityEditScreen(spec: specVehicle)),
      if (Perms.canWrite(tCrewm)) (Icons.receipt_long_rounded, 'Add crew member', const Color(0xFF2EA66B), () => EntityEditScreen(spec: specCrewm)),
      if (Perms.canWrite(tCall)) (Icons.inventory_2_rounded, 'Add emergency call', const Color(0xFFF08A24), () => EntityEditScreen(spec: specCall, prefill: {'callDate': dateStr(today())})),
      if (Perms.canWrite(tCare)) (Icons.event_note_rounded, 'Add patient care record', const Color(0xFF8B6CF0), () => EntityEditScreen(spec: specCare)),
      if (Perms.canWrite(tCharge)) (Icons.assignment_rounded, 'Add trip charge', const Color(0xFFE5484D), () => EntityEditScreen(spec: specCharge, prefill: {'chargeDate': dateStr(today())})),

    ];
