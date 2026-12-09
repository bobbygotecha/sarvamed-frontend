import 'package:flutter_contacts/flutter_contacts.dart';

/// A person from the phone's address book, reduced to what a family member
/// form needs.
class PhoneContact {
  const PhoneContact({required this.name, this.mobile, this.birthday});
  final String name;

  /// 10 digits when it is an Indian mobile number, else as stored.
  final String? mobile;
  final DateTime? birthday;
}

/// Asks to read contacts. Returns null when the person says no, so the
/// caller can fall back to typing the details in.
Future<List<PhoneContact>?> readContacts() async {
  final status = await FlutterContacts.permissions.request(PermissionType.read);
  if (status != PermissionStatus.granted && status != PermissionStatus.limited) return null;
  final all = await FlutterContacts.getAll(properties: {ContactProperty.name, ContactProperty.phone, ContactProperty.event});
  final out = <PhoneContact>[];
  for (final c in all) {
    final name = (c.displayName ?? '').trim();
    if (name.isEmpty) continue;
    String? mobile;
    for (final p in c.phones) {
      final d = p.number.replaceAll(RegExp(r'\D'), '');
      final last10 = d.length >= 10 ? d.substring(d.length - 10) : d;
      if (RegExp(r'^[6-9]\d{9}$').hasMatch(last10)) {
        mobile = last10;
        break;
      }
      mobile ??= p.number;
    }
    DateTime? birthday;
    for (final e in c.events) {
      if (e.label.label == EventLabel.birthday && e.year != null) {
        birthday = DateTime(e.year!, e.month, e.day);
        break;
      }
    }
    out.add(PhoneContact(name: name, mobile: mobile, birthday: birthday));
  }
  out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return out;
}

/// Asks for contacts access once, up front. Returns whether it was allowed.
Future<bool> requestContactsAccess() async {
  try {
    final s = await FlutterContacts.permissions.request(PermissionType.read);
    return s == PermissionStatus.granted || s == PermissionStatus.limited;
  } catch (_) {
    return false;
  }
}
