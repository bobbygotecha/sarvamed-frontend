import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../partner_config.dart';
import '../partner_providers.dart';
import 'pharmacy_data.dart';

/// A pharmacist who signs verifications: their name and registration number.
class StaffMember {
  const StaffMember({required this.name, required this.regNo});
  final String name;
  final String regNo;

  bool get complete => name.trim().isNotEmpty && regNo.trim().isNotEmpty;

  @override
  bool operator ==(Object other) => other is StaffMember && other.name == name && other.regNo == regNo;

  @override
  int get hashCode => Object.hash(name, regNo);
}

/// Who is at the counter: the **store** (the account that signed in, one
/// sign-in per store) and, kept apart from it, the **pharmacist** working
/// now. Today the pharmacist is only remembered on this device and filled
/// into the verification sheet; with several pharmacists per store (the
/// `pharmacyStaff` switch, docs/PARTNER_APP.md) each would sign in to the
/// store as themselves.
class StoreSession {
  const StoreSession({this.storeId, this.storeName = '', this.staff, this.staffEnabled = false});

  /// From `GET /me`; null until it has loaded.
  final int? storeId;
  final String storeName;

  /// The pharmacist on duty, when this device knows one.
  final StaffMember? staff;

  /// [PartnerConfig.pharmacyStaff]: the store settings show who is on duty.
  final bool staffEnabled;

  StoreSession withStaff(StaffMember? s) => StoreSession(storeId: storeId, storeName: storeName, staff: s, staffEnabled: staffEnabled);
}

class StoreSessionController extends Notifier<StoreSession> {
  @override
  StoreSession build() {
    final mobile = ref.watch(authStateProvider).session?.mobile ?? '';
    final me = ref.watch(partnerMeProvider(mobile)).valueOrNull;
    final memory = ref.watch(pharmacistMemoryProvider);
    final staff = StaffMember(name: memory.name, regNo: memory.regNo);
    return StoreSession(
      storeId: me != null && me.isPharmacy ? me.id : null,
      storeName: me != null && me.isPharmacy ? me.name : '',
      staff: staff.name.isEmpty && staff.regNo.isEmpty ? null : staff,
      staffEnabled: ref.watch(partnerConfigProvider).pharmacyStaff,
    );
  }

  /// The pharmacist who just verified, or who took over the counter.
  /// Remembered on this device.
  Future<void> setStaff(StaffMember s) async {
    await ref.read(pharmacistMemoryProvider).save(s.name, s.regNo);
    state = state.withStaff(StaffMember(name: s.name.trim(), regNo: s.regNo.trim()));
  }

  /// The pharmacist left the counter: the next verification asks again.
  Future<void> clearStaff() async {
    await ref.read(pharmacistMemoryProvider).save('', '');
    state = state.withStaff(null);
  }
}

final storeSessionProvider = NotifierProvider<StoreSessionController, StoreSession>(StoreSessionController.new);
