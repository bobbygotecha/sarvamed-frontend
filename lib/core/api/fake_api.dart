import 'api_client.dart';
import '../live_config.dart' show Feature;

typedef Json = Map<String, dynamic>;

String _m(num v) => v.toStringAsFixed(2);

/// An in-memory SarvaMed backend. Every response has the shape of the
/// OpenAPI contract, and the seed data is the data shown in the designs, so
/// what a screen shows and what the API returns agree.
class FakeApi extends ApiClient {
  FakeApi({DateTime Function()? clock}) : _now = clock ?? (() => DateTime(2026, 11, 26, 18, 30)) {
    _seed();
  }

  final DateTime Function() _now;

  /// What `POST /prescriptions/read` answers: done, unclear,
  /// not_prescription, failed, or missing (the route isn't there: 404).
  String readStatus = 'done';

  late Json _me;
  late List<Json> _family;
  late List<Json> _addresses;
  late List<Json> _medicines;
  late List<Json> _cart;
  String? _coupon;
  late List<Json> _orders;
  late List<Json> _notifications;
  late Json _prefs;
  late List<Json> _transactions;
  double _cash = 252;
  double _rewards = 168;
  late List<Json> _doses;
  late List<Json> _doctors;
  late List<Json> _consultations;
  late List<Json> _medications;
  late List<Json> _labTests;
  late List<Json> _labBookings;
  late List<Json> _records;
  late List<Json> _payments;
  int _seq = 100;

  String _iso(DateTime d) => d.toUtc().toIso8601String();
  String _date(DateTime d) => d.toIso8601String().substring(0, 10);

  // --- seed -----------------------------------------------------------------

  void _seed() {
    final now = _now();
    _me = {
      'id': 1,
      'mobile': '+919876543210',
      'email': 'ananya@example.com',
      'personalDetails': {'name': 'Ananya Sharma', 'dateOfBirth': '1994-08-12', 'gender': 'female'},
      'defaultAddressId': 1,
      'preferences': {'language': 'en', 'easyMode': false, 'textScale': 1.0, 'theme': 'system'},
      'status': 'active',
    };
    _family = [
      _member(1, 'Ananya Sharma', 'self', 'female', '1994-08-12', 'A+', ['Penicillin'], [], '#2C5A97'),
      _member(
          2, 'Rajesh Sharma', 'father', 'male', '1964-03-02', 'B+', ['Sulfa drugs'], ['High blood pressure', 'Type 2 diabetes'], '#193A65'),
      _member(3, 'Sunita Sharma', 'mother', 'female', '1966-01-19', 'O+', [], ['Low vitamin D'], '#B4CCCB'),
    ];
    _addresses = [
      _address(1, 'home', 'Ananya Sharma', 'Flat 302, 5th Block, Koramangala', 'Koramangala', 'Bengaluru', '560034', true),
      _address(2, 'work', 'Ananya Sharma', '2nd Floor, Prestige Tech Park, Bellandur', 'Bellandur', 'Bengaluru', '560103', false),
      {
        ..._address(3, 'other', 'Rajesh Sharma', '14, 3rd Cross, Jayanagar 4th Block', 'Jayanagar', 'Bengaluru', '560011', false),
        'mobile': '9845011223'
      },
    ];
    _medicines = [
      _med(1, 'Telmisartan 40 mg', 'Telma 40', 'Telmisartan', 'tablet', '40 mg', 'Strip of 15 tablets', 168, 142, true),
      _med(2, 'Metformin 500 mg', 'Glycomet', 'Metformin', 'tablet', '500 mg', 'Strip of 20 tablets', 38, 38, true, 'USV'),
      _med(3, 'Atorvastatin 10 mg', 'Atorva', 'Atorvastatin', 'tablet', '10 mg', 'Strip of 15 tablets', 96, 96, true, 'Zydus'),
      _med(4, 'Shelcal 500', 'Shelcal 500', 'Calcium + Vitamin D3', 'tablet', '500 mg', 'Strip of 15 tablets', 156, 156, false, 'Torrent'),
      _med(5, 'Pan 40', 'Pan 40', 'Pantoprazole', 'tablet', '40 mg', 'Strip of 15 tablets', 160, 138, true, 'Alkem'),
      _med(6, 'Azithromycin 500 mg', 'Azithral 500', 'Azithromycin', 'tablet', '500 mg', 'Strip of 3 tablets', 96, 80, true, 'Alembic'),
      _med(7, 'Dolo 650', 'Dolo 650', 'Paracetamol', 'tablet', '650 mg', 'Strip of 15 tablets', 34, 30, false, 'Micro Labs'),
      _med(8, 'Cetirizine 10 mg', 'Okacet', 'Cetirizine', 'tablet', '10 mg', 'Strip of 10 tablets', 22, 18, false, 'Cipla'),
      _med(9, 'Telmisartan 80 mg', 'Telma 80', 'Telmisartan', 'tablet', '80 mg', 'Strip of 15 tablets', 236, 236, true),
      _med(10, 'Telmisartan + Amlodipine', 'Telma AM', 'Telmisartan + Amlodipine', 'tablet', '40/5 mg', 'Strip of 15 tablets', 198, 198, true),
      _med(11, 'Crocin 500', 'Crocin', 'Paracetamol', 'tablet', '500 mg', 'Strip of 15 tablets', 28, 28, false, 'GSK'),
    ];
    _cart = [];
    _orders = [
      _order('SM-482913', 'out_for_delivery', 'Rajesh Sharma', [1, 2, 3], now.subtract(const Duration(hours: 5)), 'paid',
          total: 590, eta: now.add(const Duration(hours: 1)), qtys: {1: 2, 2: 3, 3: 2}),
      _order('SM-471120', 'delivered', 'Sunita Sharma', [4], DateTime(2026, 11, 18), 'paid', total: 312),
      _order('SM-465002', 'delivered', 'Ananya Sharma', [6, 5], DateTime(2026, 10, 2), 'paid', total: 186),
      _order('SM-458731', 'delivered', 'Rajesh Sharma', [1, 3, 2], DateTime(2026, 9, 21), 'paid', total: 574),
    ];
    _notifications = [
      _notif(1, 'missed_dose', 'Papa missed a dose', 'Metformin 500 mg was due at 8:00 PM. Call him or send another reminder.', 'doses',
          true, now.subtract(const Duration(minutes: 5))),
      _notif(2, 'order_update', 'Your order is on the way', 'Ravi is 12 minutes away with Papa’s medicines.', 'orders/SM-482913', false,
          now.subtract(const Duration(minutes: 2))),
      _notif(3, 'consultation', 'Prescription verified', 'Priya N. approved 3 medicines. Your cart is ready.', 'cart', false,
          now.subtract(const Duration(hours: 2))),
      _notif(4, 'refill', 'Refill due for Papa', 'Telmisartan 40 mg runs out in 3 days.', 'refill', false,
          now.subtract(const Duration(hours: 9))),
      _notif(5, 'report_ready', 'Lab report saved', 'Papa’s HbA1c report is in Records. 2 values flagged.', 'records', true,
          now.subtract(const Duration(days: 4))),
      _notif(6, 'offer', 'Save on generics', 'Switch Papa’s medicines to generics and save ₹314 a month.', 'pharmacy', true,
          now.subtract(const Duration(days: 6))),
    ];
    _prefs = {
      'doseTimes': {'morning': '09:00', 'afternoon': '14:00', 'night': '21:30'},
      'channels': ['push', 'whatsapp'],
      'orders': true,
      'doseReminders': true,
      'caregiverAlerts': true,
      'consultations': true,
      'labReports': true,
      'offers': false,
      'quietHours': {'enabled': true, 'from': '22:00', 'to': '07:00'},
      'showHealthDetailsOnLockScreen': false,
    };
    _transactions = [
      _tx(1, 'credit', 100, 'adjustment', 'Welcome bonus', 'For joining SarvaMed', DateTime(2026, 10, 1), 100),
      _tx(2, 'credit', 200, 'adjustment', 'Added money', 'GPay · ananya@okhdfc', DateTime(2026, 10, 3), 300),
      _tx(3, 'debit', 128, 'order', 'Paid for order', 'SM-47120', DateTime(2026, 10, 9), 172),
      _tx(4, 'credit', 100, 'referral', 'Referral reward', 'Sneha Iyer’s first order', DateTime(2026, 10, 20), 272),
      _tx(5, 'credit', 120, 'refund', 'Refund', 'Pantocid 40 out of stock', DateTime(2026, 11, 14), 392),
      _tx(6, 'credit', 100, 'referral', 'Referral reward', 'Rahul Mehta’s first order', DateTime(2026, 11, 18), 492),
      _tx(7, 'debit', 120, 'order', 'Paid for order', 'SM-48213', DateTime(2026, 11, 22), 372),
      _tx(8, 'credit', 48, 'cashback', 'Cashback on order', 'SM-48213', DateTime(2026, 11, 22), 420),
    ];
    final today = DateTime(now.year, now.month, now.day);
    DateTime t(int h, [int m = 0]) => today.add(Duration(hours: h, minutes: m));
    _doses = [
      _dose(1, 2, 'Rajesh Sharma', 'Telmisartan 40 mg', '1 tablet', 'after', t(9), 'taken', acted: t(9, 12)),
      _dose(2, 2, 'Rajesh Sharma', 'Metformin 500 mg', '1 tablet', 'after', t(9), 'taken', acted: t(9, 12)),
      _dose(3, 2, 'Rajesh Sharma', 'Metformin 500 mg', '1 tablet', 'after', t(20), 'pending'),
      _dose(4, 2, 'Rajesh Sharma', 'Atorvastatin 10 mg', '1 tablet', 'bedtime', t(21, 30), 'pending'),
      _dose(5, 3, 'Sunita Sharma', 'Thyronorm 50 mcg', '1 tablet', 'empty', t(7), 'taken', acted: t(7, 5)),
      _dose(6, 3, 'Sunita Sharma', 'Shelcal 500', '1 tablet', 'after', t(9), 'taken', acted: t(9, 40)),
      _dose(7, 3, 'Sunita Sharma', 'Uprise D3 60K', '1 capsule', 'any', t(20, 30), 'pending', note: 'once a week'),
      _dose(8, 1, 'Ananya Sharma', 'Vitamin B12', '1 tablet', 'any', t(9), 'taken', acted: t(9, 30)),
    ];
    Json doc(int id, String name, String g, String spec, int exp, double rating, int ratings, num fee, String qual, int nextMin,
            {bool online = false,
            num? mrp,
            String? about,
            String? reg,
            int consults = 2000,
            List<String> langs = const ['English', 'Hindi', 'Kannada']}) =>
        {
          ..._doctor(id, name, g, spec, exp, rating, fee, qual),
          'ratingCount': ratings,
          'isOnline': online,
          'nextSlotAt': _iso(_now().add(Duration(minutes: nextMin))),
          'languages': langs,
          'consultCount': consults,
          if (mrp != null) 'mrp': _m(mrp),
          if (about != null) 'about': about,
          if (reg != null) 'registrationNo': reg,
        };
    _doctors = [
      doc(1, 'Dr. Rohan Verma', 'male', 'General Medicine', 14, 4.9, 2310, 399, 'MBBS, MD (General Medicine)', 4,
          online: true,
          mrp: 499,
          consults: 8200,
          reg: 'KMC 61204',
          about: 'Family physician known for calm, clear explanations and careful follow-ups. '
              'Sees many patients managing BP and diabetes at home.'),
      doc(2, 'Dr. Meera Krishnan', 'female', 'Family Medicine', 11, 4.9, 1840, 449, 'MBBS, DNB (Family Medicine)', 6, online: true),
      doc(3, 'Dr. Sana Baig', 'female', 'Family Medicine', 9, 4.8, 960, 349, 'MBBS, DNB (Family Medicine)', 20,
          langs: const ['English', 'Hindi', 'Urdu']),
      doc(4, 'Dr. Prakash Kulkarni', 'male', 'Internal Medicine', 22, 4.9, 3120, 599, 'MBBS, MD (Internal Medicine)', 120,
          langs: const ['English', 'Kannada', 'Marathi']),
      doc(5, 'Dr. Arjun Menon', 'male', 'General Medicine', 7, 4.7, 540, 299, 'MBBS, MD (General Medicine)', 90,
          langs: const ['English', 'Malayalam', 'Kannada']),
    ];
    final thu = DateTime(now.year, now.month, now.day, 11)
        .add(Duration(days: ((DateTime.thursday - now.weekday) % 7 == 0) ? 7 : (DateTime.thursday - now.weekday) % 7));
    _consultations = [
      {
        'id': 'C-1',
        'status': 'booked',
        'doctor': {
          'id': 90,
          'name': 'Dr. Kavya Rao',
          'photoUrl': null,
          'gender': 'female',
          'specialty': {'id': 90, 'name': 'Physiotherapy'}
        },
        'patient': {'name': 'Sunita Sharma'},
        'mode': 'clinic',
        'startAt': _iso(thu),
        'endAt': _iso(thu.add(const Duration(minutes: 30))),
        'fee': '500.00',
        'paymentStatus': 'paid',
        'symptoms': 'Knee pain',
        'joinOpensAt': _iso(thu),
        'summaryAvailable': false,
        'holdExpiresAt': null,
        'createdAt': _iso(now),
      },
    ];
    _medications = [
      _medication(11, 2, 'Telmisartan 40 mg', ['08:00'], 3),
      _medication(12, 2, 'Metformin 500 mg', ['08:00', '20:00'], 14),
      _medication(13, 2, 'Atorvastatin 10 mg', ['21:30'], 20),
      _medication(14, 3, 'Shelcal 500', ['09:00'], 24),
    ];
    Json lab(int id, String name, String type, int params, num price, num mrp, String prep, String summary,
            {String? tag, List<Object> groups = const []}) =>
        {..._lab(id, name, type, params, price, mrp, prep), 'summary': summary, if (tag != null) 'tag': tag, 'groups': groups};
    Json group(String name, String tone, List<List<String>> tests) => {
          'name': name,
          'tone': tone,
          'tests': [
            for (final t in tests) {'name': t[0], 'about': t[1]}
          ],
        };
    _labTests = [
      lab(10, 'Diabetes care', 'package', 9, 699, 1200, 'Fast for 10 to 12 hours', 'HbA1c · Fasting sugar · Kidney',
          tag: 'Advised for Papa',
          groups: [
            group('Sugar', 'amber', [
              ['HbA1c', 'Average sugar over 3 months'],
              ['Fasting blood sugar', 'After 10 to 12 hours without food'],
              ['Insulin, fasting', 'How well insulin is working'],
            ]),
            group('Kidney', 'teal', [
              ['Kidney function', 'Creatinine, urea, eGFR'],
              ['Urine microalbumin', 'Early kidney check for diabetes'],
            ]),
            group('Heart', 'blue', [
              ['Lipid profile', 'Cholesterol, HDL, LDL, triglycerides'],
              ['hs-CRP', 'Inflammation linked to heart risk'],
            ]),
            group('Other', 'neutral', [
              ['Urine routine', 'Sugar and protein in urine'],
              ['Vitamin B12', 'Often low on long-term Metformin'],
            ]),
          ]),
      lab(11, 'Full body checkup', 'package', 72, 1499, 3400, 'Fast for 10 to 12 hours', 'Heart · Liver · Thyroid · Vitamins',
          tag: 'Most booked',
          groups: [
            group('Heart', 'blue', [
              ['Lipid profile', 'Cholesterol, HDL, LDL, triglycerides']
            ]),
            group('Liver and kidney', 'teal', [
              ['Liver function', 'SGOT, SGPT, bilirubin'],
              ['Kidney function', 'Creatinine, urea, eGFR'],
            ]),
            group('Thyroid and vitamins', 'amber', [
              ['Thyroid profile', 'T3, T4, TSH'],
              ['Vitamin D and B12', 'Common deficiencies'],
            ]),
            group('Blood', 'neutral', [
              ['Complete blood count', 'Haemoglobin, white cells, platelets']
            ]),
          ]),
      lab(12, 'Heart health', 'package', 14, 1199, 2100, 'Fast for 10 to 12 hours', 'Lipids · hs-CRP · ECG at home', groups: [
        group('Heart', 'blue', [
          ['Lipid profile', 'Cholesterol, HDL, LDL, triglycerides'],
          ['hs-CRP', 'Inflammation linked to heart risk'],
          ['ECG at home', 'Recorded during the visit'],
        ]),
      ]),
      lab(13, 'Vitamin profile', 'package', 4, 999, 1800, 'No special preparation', 'Vitamin D · B12 · Iron', groups: [
        group('Vitamins', 'amber', [
          ['Vitamin D (25-OH)', 'Bone and muscle health'],
          ['Vitamin B12', 'Nerves and energy'],
          ['Iron studies', 'Ferritin, iron, TIBC'],
        ]),
      ]),
      lab(1, 'HbA1c', 'test', 1, 399, 560, 'No fasting needed', '3-month sugar average'),
      lab(2, 'Lipid profile', 'test', 8, 499, 700, 'Fast for 10 to 12 hours', 'Cholesterol and triglycerides'),
      lab(3, 'Vitamin D', 'test', 1, 799, 1200, 'No special preparation', '25-OH vitamin D'),
      lab(4, 'Thyroid profile', 'test', 3, 349, 500, 'No special preparation', 'T3, T4, TSH'),
      lab(5, 'CBC', 'test', 24, 299, 400, 'No special preparation', 'Complete blood count'),
    ];
    _labBookings = [];
    Json rec(int id, int member, String type, String title, String date, String source,
            {String? summary, String? labName, bool results = false, int flagged = 0, String? validUntil}) =>
        {
          'id': id,
          'familyMemberId': member,
          'type': type,
          'title': title,
          'recordDate': date,
          'source': source,
          if (labName != null) 'labName': labName,
          if (summary != null) 'summary': summary,
          if (validUntil != null) 'validUntil': validUntil,
          'flaggedCount': flagged,
          'fileCount': 1,
          'hasResults': results,
          'createdAt': _iso(now),
        };
    _records = [
      rec(11, 2, 'prescription', 'Dr. Rohan Verma', '2026-11-26', 'consultation',
          summary: 'Video consult · e-prescription', validUntil: '2027-05-26'),
      rec(12, 2, 'prescription', 'Dr. Meera Rao', '2026-11-18', 'upload',
          summary: 'Hypertension, diabetes review', validUntil: '2027-05-18'),
      rec(4, 2, 'lab_report', 'HbA1c and lipid profile', '2026-11-14', 'lab', labName: 'Thyrocare', results: true, flagged: 2),
      rec(5, 2, 'lab_report', 'HbA1c and lipid profile', '2026-08-14', 'lab', labName: 'Thyrocare', results: true, flagged: 2),
      rec(13, 3, 'prescription', 'Dr. Kavita Iyer', '2026-11-10', 'upload', summary: 'Bone health', validUntil: '2027-05-10'),
      rec(14, 1, 'prescription', 'Dr. Arjun Menon', '2026-10-02', 'consultation', summary: 'Throat infection', validUntil: '2026-10-09'),
      rec(1, 3, 'lab_report', 'Vitamin D and calcium', '2026-09-28', 'lab', labName: 'Dr. Lal PathLabs', results: true),
    ];
    _payments = [];
  }

  Json _member(int id, String name, String rel, String g, String dob, String bg, List<String> al, List<String> co, String color) {
    final age = _now().year - int.parse(dob.substring(0, 4));
    return {
      'id': id,
      'name': name,
      'relation': rel,
      'gender': g,
      'dateOfBirth': dob,
      'bloodGroup': bg,
      'heightCm': 165,
      'weightKg': 62.0,
      'allergies': al,
      'conditions': co,
      'emergencyContacts': [
        {'name': 'Ananya Sharma', 'relation': 'daughter', 'mobile': '+919876543210'}
      ],
      'age': age,
      'isMinor': age < 18,
      'avatarColor': color,
    };
  }

  Json _address(int id, String label, String name, String line, String area, String city, String pin, bool def) => {
        'id': id,
        'label': label,
        'name': name,
        'mobile': '9876543210',
        'addressLine': line,
        'landmark': '',
        'area': area,
        'city': city,
        'state': 'Karnataka',
        'pincode': pin,
        'lat': 12.9352,
        'lng': 77.6245,
        'isDefault': def,
        'serviceable': true,
      };

  Json _med(int id, String name, String brand, String salt, String form, String strength, String pack, num mrp, num price, bool rx,
          [String maker = 'Glenmark']) =>
      {
        'id': id,
        'name': name,
        'brand': brand,
        'manufacturer': maker,
        'saltComposition': salt,
        'form': form,
        'strength': strength,
        'packSize': pack,
        'mrp': _m(mrp),
        'price': _m(price),
        'discountPercent': ((mrp - price) / mrp * 100).round(),
        'rxRequired': rx,
        'inStock': true,
        'imageUrl': 'https://cdn.sarvamed.example/medicines/$id.png',
      };

  Json _order(String id, String status, String patient, List<int> meds, DateTime at, String pay,
      {num? total, DateTime? eta, Map<int, int>? qtys}) {
    final items = <Json>[];
    var sum = 0.0;
    var n = 1;
    for (final mid in meds) {
      final m = _medicines.firstWhere((e) => e['id'] == mid);
      final price = double.parse(m['price'] as String);
      final q = qtys?[mid] ?? 1;
      sum += price * q;
      items.add({
        'id': n++,
        'medicineId': mid,
        'medicineName': m['name'],
        'strength': m['strength'],
        'qty': q,
        'price': m['price'],
        'mrp': m['mrp'],
        'lineTotal': _m(price * q),
        'status': 'available',
        'substituteForItemId': null,
        'rxRequired': m['rxRequired'],
      });
    }
    final t = (total ?? sum).toDouble();
    return {
      'publicId': id,
      'kind': 'cart',
      'status': status,
      'patient': {'name': patient, 'relation': _family.where((e) => e['name'] == patient).firstOrNull?['relation']},
      'deliveryAddress': _addresses.first,
      'items': items,
      'amounts': {
        'subtotal': _m(sum),
        'discount': '0.00',
        'couponDiscount': '0.00',
        'walletUsed': '0.00',
        'deliveryFee': '0.00',
        'total': _m(t)
      },
      'paymentMethod': 'upi',
      'paymentStatus': pay,
      'refund': null,
      'rejection': null,
      'store': {'name': 'SarvaMed Pharmacy, Koramangala'},
      'partner': status == 'out_for_delivery' ? {'name': 'Ravi', 'mobile': '+919000000001'} : null,
      'prescriptionFileCount': 1,
      'itemCount': items.length,
      'total': _m(t),
      'eta': eta == null ? null : _iso(eta),
      'createdAt': _iso(at),
      'updatedAt': _iso(at),
      'timeline': [
        {'status': 'uploaded', 'at': _iso(at), 'by': 'customer', 'note': null},
        {'status': status, 'at': _iso(at.add(const Duration(minutes: 40))), 'by': 'store', 'note': null},
      ],
    };
  }

  Json _notif(int id, String type, String title, String body, String link, bool read, DateTime at) => {
        'id': id,
        'type': type,
        'title': title,
        'body': body,
        'deeplink': link,
        'familyMemberId': null,
        'read': read,
        'createdAt': _iso(at),
      };

  Json _tx(int id, String type, num amt, String reason, String desc, String ref, DateTime at, num after) => {
        'id': id,
        'type': type,
        'amount': _m(amt),
        'reason': reason,
        'referenceId': ref,
        'description': desc,
        'balanceAfter': _m(after),
        'createdAt': _iso(at),
      };

  Json _dose(int id, int fm, String who, String name, String dose, String food, DateTime at, String status,
          {DateTime? acted, String? note}) =>
      {
        'id': id,
        'medicationId': id,
        'familyMemberId': fm,
        'memberName': who,
        'name': name,
        'dose': dose,
        'withFood': food,
        'scheduledAt': _iso(at),
        if (note != null) 'note': note,
        'status': status,
        'actedAt': status == 'taken' ? _iso(acted ?? at) : null,
        'actedBy': status == 'taken' ? 'self' : null,
      };

  Json _medication(int id, int fm, String name, List<String> times, int stock) => {
        'id': id,
        'familyMemberId': fm,
        'name': name,
        'form': 'tablet',
        'dose': '1 tablet',
        'withFood': 'after',
        'times': times,
        'stockRemaining': stock,
        'refillAlertAt': 5,
        'active': true,
        'createdAt': _iso(_now()),
      };

  Json _doctor(int id, String name, String g, String spec, int exp, double rating, num fee, String qual) => {
        'id': id,
        'name': name,
        'photoUrl': null,
        'gender': g,
        'specialty': {'id': id, 'name': spec, 'iconUrl': null, 'doctorCount': 1},
        'qualifications': [qual],
        'experienceYears': exp,
        'languages': ['English', 'Hindi', 'Kannada'],
        'rating': rating,
        'ratingCount': 200 + id * 37,
        'consultFee': _m(fee),
        'nextSlotAt': _iso(_now().add(const Duration(minutes: 20))),
        'registrationNo': 'KMC ${61000 + id}',
        'about': '$spec specialist with $exp years of experience.',
      };

  Json _lab(int id, String name, String type, int params, num price, num mrp, String prep) => {
        'id': id,
        'name': name,
        'type': type,
        'parameterCount': params,
        'parameters': <String>[],
        'preparation': prep,
        'sampleType': 'Blood',
        'reportInHours': 24,
        'price': _m(price),
        'mrp': _m(mrp),
        'homeCollection': true,
      };

  // --- request handling -----------------------------------------------------

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    await Future<void>.delayed(Duration.zero);
    final m = method.toUpperCase();
    final p = path.split('?').first.replaceAll(RegExp(r'/+$'), '');
    final b = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
    final q = query ?? const {};
    final seg = p.split('/').where((e) => e.isNotEmpty).toList();
    final r = _route(m, seg, b, q);
    if (r is _NotFound) throw fakeError(404, 'not_found', 'No such endpoint: $m $path');
    return r;
  }

  final List<Json> _cabinet = [];

  /// The home medicine cabinet: kept in memory, soonest expiry first.
  Object? _cabinetRoute(String m, List<String> s, Json b) {
    _cabinet.sort((x, y) => '${x['expiryDate']}'.compareTo('${y['expiryDate']}'));
    if (s.length == 1) {
      if (m == 'GET') return [..._cabinet];
      if (m == 'POST') {
        final item = <String, dynamic>{
          'id': ++_seq,
          'name': b['name'],
          if (b['familyMemberId'] != null) 'familyMemberId': b['familyMemberId'],
          if (b['medicineId'] != null) 'medicineId': b['medicineId'],
          'expiryDate': b['expiryDate'],
          'createdAt': _iso(_now()),
        };
        _cabinet.add(item);
        return item;
      }
      return const _NotFound();
    }
    final i = _cabinet.indexWhere((e) => '${e['id']}' == s[1]);
    if (i < 0) return const _NotFound();
    if (m == 'DELETE') {
      _cabinet.removeAt(i);
      return null;
    }
    if (m == 'PATCH') _cabinet[i].addAll(b);
    return _cabinet[i];
  }

  Object? _route(String m, List<String> s, Json b, Map<String, Object?> q) {
    String at(int i) => i < s.length ? s[i] : '';
    switch (at(0)) {
      case 'me':
        if (at(1) == 'export') {
          if (m == 'POST') return {'id': 'exp_${++_seq}', 'status': 'processing'};
          return {'id': at(2), 'status': 'ready', 'url': 'sample://export.zip', 'readyAt': _iso(_now())};
        }
        if (m == 'DELETE') return {'deleteAt': _iso(_now().add(const Duration(days: 30)))};
        if (m == 'GET') return _me;
        if (m == 'PATCH') {
          final pd = b['personalDetails'];
          if (pd is Map) (_me['personalDetails'] as Json).addAll(Map<String, dynamic>.from(pd));
          final pr = b['preferences'];
          if (pr is Map) (_me['preferences'] as Json).addAll(Map<String, dynamic>.from(pr));
          return _me;
        }
        return const _NotFound();
      case 'account':
        if (at(1) != 'preferences') return const _NotFound();
        final pr = _me['preferences'] as Json;
        if (m == 'PATCH') pr.addAll(b);
        return {'marketing': true, 'timezone': 'Asia/Kolkata', ...pr};
      case 'family-members':
        return _familyRoute(m, s, b);
      case 'addresses':
        return _addressRoute(m, s, b);
      case 'medicines':
        if (s.length == 1) {
          final text = '${q['q'] ?? ''}'.toLowerCase();
          return {
            'items': _medicines.where((e) => text.isEmpty || '${e['name']} ${e['brand']} ${e['saltComposition']}'.toLowerCase().contains(text)).toList(),
            'nextCursor': null,
          };
        }
        final med = _medicines.where((e) => '${e['id']}' == s[1]);
        if (med.isEmpty) return const _NotFound();
        if (at(2) == 'alternatives') {
          final salt = med.first['saltComposition'];
          return _medicines
              .where((e) => e['saltComposition'] == salt && e['id'] != med.first['id'])
              .map((e) => {
                    'medicine': e,
                    'savingsAmount': '10.00',
                    'savingsPercent': 10,
                  })
              .toList();
        }
        return med.first;
      case 'cart':
        return _cartRoute(m, s, b);
      case 'orders':
        return _orderRoute(m, s, b);
      case 'notifications':
        return _notificationRoute(m, s);
      case 'notification-preferences':
        if (m == 'PATCH') _prefs.addAll(b);
        return _prefs;
      case 'cabinet':
        return _cabinetRoute(m, s, b);
      case 'wallet':
        return _walletRoute(m, s, b);
      case 'referrals':
        if (at(1) == 'apply') return const _NotFound();
        return {
          'code': 'ANANYA100',
          'shareUrl': 'https://sarvamed.example/r/ANANYA100',
          'shareText': 'Join me on SarvaMed. Use ANANYA100, we both get ₹100.',
          'rewardPerReferral': '100.00',
          'rewardForYou': '100.00',
          'rewardForThem': '100.00',
          'referredCount': 2,
          'pendingCount': 1,
          'earned': '200.00',
        };
      case 'doses':
        return _doseRoute(m, s, b, q);
      case 'doctors':
        if (s.length == 1) return {'items': _doctors, 'nextCursor': null};
        final d = _doctors.where((e) => '${e['id']}' == s[1]);
        if (d.isEmpty) return const _NotFound();
        if (at(2) == 'slots') {
          final first = DateTime.parse('${d.first['nextSlotAt']}');
          return List.generate(6, (i) {
            final st = i == 0 ? first : first.add(Duration(minutes: 60 + i * 45));
            return {
              'slotId': 'd${d.first['id']}-$i',
              'startAt': _iso(st),
              'endAt': _iso(st.add(const Duration(minutes: 15))),
              'modes': ['video', 'audio']
            };
          });
        }
        return d.first;
      case 'consultations':
        return _consultRoute(m, s, b);
      case 'lab-tests':
        if (s.length == 1) return {'items': _labTests, 'nextCursor': null};
        final t = _labTests.where((e) => '${e['id']}' == s[1]);
        return t.isEmpty ? const _NotFound() : t.first;
      case 'lab-slots':
        final d = _now().add(const Duration(days: 1));
        const times = [('06:30', '07:30'), ('07:00', '08:00'), ('08:00', '09:00')];
        return [
          for (var day = 0; day < 2; day++)
            for (var i = 0; i < times.length; i++)
              {
                'slotId': 'ls$day$i',
                'date': _date(d.add(Duration(days: day))),
                'startTime': times[i].$1,
                'endTime': times[i].$2,
                'available': true,
              },
        ];
      case 'lab-bookings':
        if (m == 'POST') {
          final ids = List<int>.from(b['testIds'] as List);
          final tests = _labTests.where((e) => ids.contains(e['id'])).toList();
          final people = (b['familyMemberIds'] as List? ?? [1]).length;
          final total = people * tests.fold<double>(0, (a, e) => a + double.parse(e['price'] as String));
          final bk = {
            'id': 'LB-${++_seq}',
            'status': 'booked',
            'tests': tests,
            'patients': _family.where((f) => (b['familyMemberIds'] as List? ?? [1]).contains(f['id'])).toList(),
            'address': _addresses.firstWhere((a) => a['id'] == b['addressId'], orElse: () => _addresses.first),
            'slot': {'slotId': b['slotId'], 'date': b['date'], 'startTime': b['startTime'], 'endTime': b['endTime']},
            'phlebotomist': null,
            'amounts': {
              'subtotal': _m(total),
              'discount': '0.00',
              'couponDiscount': '0.00',
              'walletUsed': '0.00',
              'deliveryFee': '0.00',
              'total': _m(total)
            },
            'paymentMethod': b['paymentMethod'] ?? 'upi',
            'paymentStatus': 'paid',
            'reportRecordIds': <int>[],
            'createdAt': _iso(_now()),
          };
          _labBookings.insert(0, bk);
          return bk;
        }
        return {'items': _labBookings, 'nextCursor': null};
      case 'prescriptions':
        if (at(1) == 'read' && m == 'POST' && readStatus != 'missing') return _rxRead();
        return const _NotFound();
      case 'uploads':
        if (at(1) == 'presign' && m == 'POST') {
          final ext = switch ('${b['contentType']}') { 'application/pdf' => 'pdf', 'image/png' => 'png', _ => 'jpg' };
          return {
            'uploadUrl': 'sample://upload',
            'method': 'PUT',
            'headers': {'Content-Type': b['contentType']},
            'fileKey': '${b['purpose'] ?? 'prescription'}/sample-${++_seq}.$ext',
            'expiresIn': 600,
          };
        }
        return const _NotFound();
      case 'records':
        if (m == 'DELETE' && at(1).isNotEmpty) {
          _records.removeWhere((e) => '${e['id']}' == at(1));
          return const <String, Object?>{};
        }
        if (m == 'POST') {
          final rec = {
            'id': ++_seq,
            'familyMemberId': b['familyMemberId'] ?? 1,
            'type': b['type'] ?? 'other',
            'title': b['title'] ?? 'Record',
            'recordDate': b['recordDate'] ?? _date(_now()),
            'source': 'upload',
            'fileCount': (b['fileKeys'] as List?)?.length ?? 1,
            'hasResults': false,
            'createdAt': _iso(_now()),
          };
          _records.insert(0, rec);
          return rec;
        }
        final fm = q['familyMemberId'];
        return {'items': _records.where((e) => fm == null || '${e['familyMemberId']}' == '$fm').toList(), 'nextCursor': null};
      case 'payments':
        // The test gateway: amounts in paise; verify with no body confirms.
        if (m == 'POST' && s.length == 1) {
          final orderId = '${b['orderId'] ?? b['referenceId'] ?? ''}';
          final o = _orders.where((e) => e['publicId'] == orderId).firstOrNull;
          final rupees = double.tryParse('${o?['total'] ?? '0'}') ?? 0;
          final pay = {
            'paymentId': 'PAY-${++_seq}',
            'type': 'order',
            'orderId': orderId,
            'purpose': b['purpose'] ?? 'order',
            'referenceId': orderId,
            'provider': 'fake',
            'status': 'created',
            'amount': (rupees * 100).round(),
            'amountRupees': _m(rupees),
            'currency': 'INR',
            'method': b['method'],
            'checkout': null,
            'failureReason': null,
            'createdAt': _iso(_now()),
            'expiresAt': _iso(_now().add(const Duration(minutes: 15))),
          };
          _payments.add(pay);
          return pay;
        }
        final pi = _payments.indexWhere((e) => e['paymentId'] == at(1));
        if (s.length == 3 && at(2) == 'verify' && m == 'POST') {
          if (pi < 0) return const _NotFound();
          _payments[pi]['status'] = 'paid';
          final oi = _orders.indexWhere((e) => e['publicId'] == _payments[pi]['orderId']);
          if (oi >= 0) {
            _orders[oi]['paymentStatus'] = 'paid';
            if (_orders[oi]['status'] == 'approved') _orders[oi]['status'] = 'paid';
          }
          return {'paymentId': _payments[pi]['paymentId'], 'status': 'paid'};
        }
        if (s.length == 2 && m == 'GET') return pi < 0 ? const _NotFound() : _payments[pi];
        return {'items': _payments, 'nextCursor': null};
      case '_sim':
        // Test-only: moves an order along, as the store and the rider would.
        if (s.length == 4 && s[1] == 'orders' && s[3] == 'status') {
          final i = _orders.indexWhere((e) => e['publicId'] == s[2]);
          if (i < 0) return const _NotFound();
          _orders[i]['status'] = b['status'];
          _orders[i]['updatedAt'] = _iso(_now());
          return _orders[i];
        }
        return const _NotFound();
      case 'app':
        // Sample data shows everything.
        return {
          'minAppVersion': {'ios': '0.1.0', 'android': '0.1.0'},
          'latestAppVersion': {'ios': '0.1.0', 'android': '0.1.0'},
          'storeUrl': {'ios': 'https://apps.apple.com/in/app/sarvamed/id0000000000', 'android': 'https://play.google.com/store/apps/details?id=com.sarvamed.sarvamed'},
          'consentVersion': '2026-11',
          'maintenance': {'active': false, 'message': null},
          'support': {'phone': '+918000000000', 'whatsapp': '918000000000', 'email': 'care@sarvamed.in', 'hours': '8 am to 10 pm'},
          'languages': ['en', 'hi', 'gu'],
          'features': {for (final f in Feature.all) f: true},
        };
    }
    return const _NotFound();
  }

  Object? _familyRoute(String m, List<String> s, Json b) {
    if (s.length == 1) {
      if (m == 'GET') return _family;
      if (m == 'POST') {
        final id = ++_seq;
        final dob = (b['dateOfBirth'] as String?) ?? '1990-01-01';
        final f = _member(
            id,
            b['name'] as String? ?? 'New member',
            b['relation'] as String? ?? 'other',
            b['gender'] as String? ?? 'other',
            dob,
            b['bloodGroup'] as String? ?? 'unknown',
            List<String>.from(b['allergies'] as List? ?? []),
            List<String>.from(b['conditions'] as List? ?? []),
            '#7A8BA3');
        _family.add(f);
        return f;
      }
      return const _NotFound();
    }
    final i = _family.indexWhere((e) => '${e['id']}' == s[1]);
    if (i < 0) return const _NotFound();
    if (s.length > 2 && s[2] == 'medications' && m == 'GET') {
      return _medications.where((e) => '${e['familyMemberId']}' == s[1]).toList();
    }
    if (s.length == 2) {
      if (m == 'GET') return _family[i];
      if (m == 'PATCH') {
        _family[i].addAll(b);
        return _family[i];
      }
      if (m == 'DELETE') {
        _family.removeAt(i);
        return null;
      }
    }
    if (s.length > 2 && s[2] == 'emergency-card') {
      final f = _family[i];
      if (s.length == 4 && s[3] == 'share') {
        return {'url': 'https://sarvamed.example/e/${f['id']}', 'expiresAt': _iso(_now().add(const Duration(hours: 24)))};
      }
      return {
        'memberName': f['name'],
        'age': f['age'],
        'bloodGroup': f['bloodGroup'],
        'allergies': f['allergies'],
        'conditions': f['conditions'],
        'currentMedications': <Object>[],
        'emergencyContacts': f['emergencyContacts'],
        'abhaNumber': '91-4821-7730-0012',
        'updatedAt': _iso(_now()),
      };
    }
    if (s.length > 2 && s[2] == 'insights') {
      return _insights(f(i)['id'] as int);
    }
    return const _NotFound();
  }

  static Json _rv(String name, num v, String unit, {num? low, num? high, required String flag, required String system}) => {
        'testName': name,
        'value': '$v',
        'numericValue': v,
        'unit': unit,
        'refLow': low,
        'refHigh': high,
        'flag': flag,
        'bodySystem': system,
      };

  static Json _sys(String system, String status, String headline, List<Json> findings) =>
      {'system': system, 'status': status, 'headline': headline, 'findings': findings, 'recordIds': <int>[]};

  /// Per body system results for a member, shaped like the contract's Insights.
  Json _insights(int memberId) {
    final List<Json> systems;
    var trends = <Json>[];
    switch (memberId) {
      case 2: // Papa: the design's Analysis screen
        systems = [
          _sys('heart', 'attention', 'LDL is 132, above 100', [
            _rv('LDL cholesterol', 132, 'mg/dL', high: 100, flag: 'high', system: 'heart'),
            _rv('HDL cholesterol', 48, 'mg/dL', low: 40, flag: 'normal', system: 'heart'),
            _rv('Triglycerides', 142, 'mg/dL', high: 150, flag: 'normal', system: 'heart'),
            _rv('Total cholesterol', 198, 'mg/dL', high: 200, flag: 'normal', system: 'heart'),
          ]),
          _sys('diabetes', 'attention', 'HbA1c is 7.4, above 5.7', [
            _rv('HbA1c', 7.4, '%', high: 5.7, flag: 'high', system: 'diabetes'),
            _rv('Fasting glucose', 138, 'mg/dL', high: 100, flag: 'high', system: 'diabetes'),
          ]),
          _sys('kidney', 'good', 'Kidney function looks normal', [
            _rv('eGFR', 88, 'mL/min', low: 60, flag: 'normal', system: 'kidney'),
            _rv('Creatinine', 0.9, 'mg/dL', low: 0.7, high: 1.3, flag: 'normal', system: 'kidney'),
          ]),
        ];
        trends = _trends({
          'HbA1c': [6.8, 7.0, 6.9, 7.1, 7.4],
          'Fasting glucose': [null, 124, 120, 131, 138],
          'LDL cholesterol': [null, null, 150, 141, 132],
          'HDL cholesterol': [null, null, 44, 45, 48],
          'Triglycerides': [null, null, 171, 158, 142],
          'Total cholesterol': [null, null, 224, 210, 198],
          'eGFR': [null, null, 91, 90, 88],
          'Creatinine': [null, null, 0.9, 0.9, 0.9],
        }, const ['2025-11-12', '2026-02-11', '2026-05-13', '2026-08-14', '2026-11-14']);
        break;
      case 3: // Maa
        systems = [
          _sys('vitamins', 'attention', 'Vitamin D is low', [_rv('Vitamin D', 18, 'ng/mL', low: 30, flag: 'low', system: 'vitamins')]),
          _sys('bones', 'watch', 'Calcium is at the low end',
              [_rv('Calcium', 8.6, 'mg/dL', low: 8.5, high: 10.5, flag: 'normal', system: 'bones')]),
          _sys(
              'thyroid', 'good', 'Thyroid is in range', [_rv('TSH', 2.4, 'mIU/L', low: 0.4, high: 4.0, flag: 'normal', system: 'thyroid')]),
        ];
        trends = _trends({
          'Vitamin D': [14, 15, 18],
          'Calcium': [8.3, 8.4, 8.6],
          'TSH': [3.1, 2.9, 2.4],
        }, const ['2026-01-20', '2026-05-22', '2026-09-28']);
        break;
      default: // Ananya
        systems = [
          _sys('blood', 'good', 'Blood count is normal',
              [_rv('Haemoglobin', 12.6, 'g/dL', low: 12, high: 15.5, flag: 'normal', system: 'blood')]),
          _sys('heart', 'good', 'Cholesterol is in range', [_rv('LDL', 96, 'mg/dL', high: 100, flag: 'normal', system: 'heart')]),
          _sys('liver', 'good', 'Liver enzymes are normal', [_rv('ALT', 24, 'U/L', high: 40, flag: 'normal', system: 'liver')]),
        ];
        trends = _trends({
          'Haemoglobin': [11.8, 12.6],
          'LDL': [104, 96],
          'ALT': [31, 24],
        }, const ['2025-12-04', '2026-10-02']);
    }
    return {
      'familyMemberId': memberId,
      'generatedAt': _iso(_now()),
      'overall': {'status': systems.any((e) => e['status'] != 'good') ? 'watch' : 'good', 'headline': 'Some values need attention.'},
      'bodySystems': systems,
      'trends': trends,
      'disclaimer': 'Not medical advice.',
    };
  }

  /// Past readings per test, one value per report date (null: not tested).
  static List<Json> _trends(Map<String, List<num?>> values, List<String> dates) => [
        for (final e in values.entries)
          {
            'testName': e.key,
            'points': [
              for (var i = 0; i < dates.length; i++)
                if (e.value[i] != null) {'date': dates[i], 'value': e.value[i]}
            ],
          }
      ];

  Map<String, dynamic> f(int i) => _family[i];

  Object? _addressRoute(String m, List<String> s, Json b) {
    if (s.length == 1) {
      if (m == 'GET') {
        final l = [..._addresses]..sort((a, c) => (c['isDefault'] == true ? 1 : 0) - (a['isDefault'] == true ? 1 : 0));
        return l;
      }
      if (m == 'POST') {
        final a = {..._address(++_seq, 'other', '', '', '', '', '', false), ...b};
        if (a['isDefault'] == true) {
          for (final e in _addresses) {
            e['isDefault'] = false;
          }
        }
        _addresses.add(a);
        return a;
      }
    }
    final i = _addresses.indexWhere((e) => '${e['id']}' == (s.length > 1 ? s[1] : ''));
    if (i < 0) return const _NotFound();
    if (s.length == 3 && s[2] == 'default') {
      for (final e in _addresses) {
        e['isDefault'] = false;
      }
      _addresses[i]['isDefault'] = true;
      _me['defaultAddressId'] = _addresses[i]['id'];
      return _addresses[i];
    }
    if (m == 'PATCH') {
      _addresses[i].addAll(b);
      return _addresses[i];
    }
    if (m == 'DELETE') {
      _addresses.removeAt(i);
      if (_addresses.isNotEmpty && !_addresses.any((e) => e['isDefault'] == true)) _addresses.first['isDefault'] = true;
      return null;
    }
    return const _NotFound();
  }

  // --- cart and orders ------------------------------------------------------

  Json _cartJson() {
    var sub = 0.0, mrp = 0.0;
    var rx = false;
    final items = _cart.map((c) {
      final med = _medicines.firstWhere((e) => e['id'] == c['medicineId']);
      final qty = c['qty'] as int;
      final price = double.parse(med['price'] as String);
      final mr = double.parse(med['mrp'] as String);
      sub += price * qty;
      mrp += mr * qty;
      rx = rx || med['rxRequired'] == true;
      return {
        'medicineId': med['id'],
        'name': med['name'],
        'strength': med['strength'],
        'packSize': med['packSize'],
        'qty': qty,
        'price': med['price'],
        'mrp': med['mrp'],
        'lineTotal': _m(price * qty),
        'rxRequired': med['rxRequired'],
        'inStock': true,
      };
    }).toList();
    final disc = _coupon == 'SAVE10' ? (sub * 0.1).floorToDouble() : 0.0;
    final delivery = sub == 0 || sub >= 299 ? 0.0 : 29.0;
    return {
      'items': items,
      'subtotal': _m(sub),
      'mrpTotal': _m(mrp),
      'couponCode': _coupon,
      'couponDiscount': _m(disc),
      'deliveryFee': _m(delivery),
      'walletAvailable': _m(_cash + _rewards),
      'total': _m(sub - disc + delivery),
      'rxRequired': rx,
      'savings': _m(mrp - sub + disc),
    };
  }

  Object? _cartRoute(String m, List<String> s, Json b) {
    if (s.length == 1) {
      if (m == 'GET') return _cartJson();
      if (m == 'DELETE') {
        _cart.clear();
        _coupon = null;
        return null;
      }
    }
    if (s.length == 2 && s[1] == 'coupon') {
      if (m == 'POST') {
        final code = '${b['code']}'.toUpperCase();
        if (code != 'SAVE10') throw fakeError(422, 'invalid_coupon', 'That code is not valid.');
        _coupon = code;
      } else {
        _coupon = null;
      }
      return _cartJson();
    }
    if (s.length == 3 && s[1] == 'items') {
      final id = int.tryParse(s[2]);
      if (!_medicines.any((e) => e['id'] == id)) return const _NotFound();
      _cart.removeWhere((e) => e['medicineId'] == id);
      if (m == 'PUT' && (b['qty'] as int? ?? 0) > 0) _cart.add({'medicineId': id, 'qty': b['qty']});
      return _cartJson();
    }
    return const _NotFound();
  }

  Object? _orderRoute(String m, List<String> s, Json b) {
    if (s.length == 1) {
      if (m == 'GET') return {'items': _orders.map(_summary).toList(), 'nextCursor': null};
      return const _NotFound();
    }
    if (s[1] == 'from-cart' && m == 'POST') {
      if (_cart.isEmpty) throw fakeError(422, 'cart_empty', 'Your cart is empty.');
      final c = _cartJson();
      final id = 'SM-${483000 + (++_seq)}';
      final o = _order(id, 'paid', _family.firstWhere((e) => e['id'] == (b['familyMemberId'] ?? 2))['name'] as String,
          _cart.map((e) => e['medicineId'] as int).toList(), _now(), 'paid',
          total: double.parse(c['total'] as String), qtys: {for (final e in _cart) e['medicineId'] as int: e['qty'] as int});
      if (b['useWallet'] == true) {
        final total = double.parse(c['total'] as String);
        final fromRewards = [_rewards, total * 0.2].reduce((x, y) => x < y ? x : y);
        final fromCash = [_cash, total - fromRewards].reduce((x, y) => x < y ? x : y);
        _rewards -= fromRewards;
        _cash -= fromCash;
        final used = fromRewards + fromCash;
        if (used > 0) {
          (o['amounts'] as Json)['walletUsed'] = _m(used);
          _transactions.add(_tx(++_seq, 'debit', used, 'order', 'Paid for order', id, _now(), _cash + _rewards));
        }
      }
      _orders.insert(0, o);
      _cart.clear();
      _coupon = null;
      return o;
    }
    if (s[1] == 'from-prescription' && m == 'POST') {
      final id = 'SM-${483000 + (++_seq)}';
      final o = _order(id, 'uploaded', 'Ananya Sharma', [1], _now(), 'unpaid');
      o['kind'] = 'prescription_upload';
      _orders.insert(0, o);
      return o;
    }
    final i = _orders.indexWhere((e) => e['publicId'] == s[1]);
    if (i < 0) return const _NotFound();
    if (s.length == 2) return _orders[i];
    switch (s[2]) {
      case 'tracking':
        return {
          'status': _orders[i]['status'],
          'partner': _orders[i]['partner'],
          'location': {'lat': 12.93, 'lng': 77.62},
          'destination': {'lat': 12.9352, 'lng': 77.6245},
          'etaMinutes': 42,
          'eta': _orders[i]['eta'],
        };
      case 'cancel':
        _orders[i]['status'] = 'cancelled';
        return _orders[i];
      case 'rating':
        _orders[i]['rating'] = {'rating': b['rating'], 'tags': b['tags'] ?? const []};
        return _orders[i];
      case 'delivery-code':
        return {'code': '4821', 'validUntil': _iso(_now().add(const Duration(hours: 4)))};
      case 'approve':
        _orders[i]['status'] = 'paid';
        _orders[i]['paymentStatus'] = 'paid';
        return _orders[i];
    }
    return const _NotFound();
  }

  /// A read of the sample prescription (Dr. Meera Rao's, for Papa).
  Json _rxRead() {
    final done = readStatus == 'done';
    Json line(String name, String strength, String dosage, String freq, int qty, int? medId) {
      final med = medId == null ? null : _medicines.firstWhere((e) => e['id'] == medId);
      return {
        'name': name,
        'strength': strength,
        'form': 'tablet',
        'dosage': dosage,
        'frequency': freq,
        'duration': '30 days',
        'quantity': qty,
        'instructions': '',
        'match': med == null
            ? null
            : {'medicineId': med['id'], 'name': med['name'], 'strength': strength, 'price': med['price'], 'mrp': med['mrp'], 'rxRequired': true},
      };
    }

    return {
      'readId': 'read-${++_seq}',
      'status': readStatus,
      'isPrescription': readStatus != 'not_prescription',
      if (done) ...{
        'doctorName': 'Dr. Meera Rao',
        'doctorRegNo': 'KMC 48213',
        'clinic': 'Sunrise Clinic',
        'patientName': 'Rajesh Sharma',
        'patientAge': '62',
        'patientGender': 'male',
        'date': '2026-11-18',
        'diagnosis': 'Hypertension, type 2 diabetes',
        'notes': '',
        'medicines': [
          line('Telmisartan', '40 mg', '1 tab', 'in the morning', 2, 1),
          line('Metformin', '500 mg', '1 tab', 'twice a day', 3, 2),
          line('Atorvastatin', '10 mg', '1 tab', 'at night', 2, 3),
          line('Ecosprin', '75 mg', '1 tab', 'after lunch', 2, null),
        ],
      } else
        'medicines': const [],
    };
  }

  Json _summary(Json o) => {
        'publicId': o['publicId'],
        'kind': o['kind'],
        'status': o['status'],
        'patientName': (o['patient'] as Json)['name'],
        'itemCount': o['itemCount'],
        'total': o['total'],
        'paymentStatus': o['paymentStatus'],
        'eta': o['eta'],
        'createdAt': o['createdAt'],
        'updatedAt': o['updatedAt'],
      };

  // --- notifications, wallet, doses, consultations ---------------------------

  Object? _notificationRoute(String m, List<String> s) {
    if (s.length == 1) return {'items': _notifications, 'nextCursor': null};
    if (s[1] == 'unread-count') return {'unread': _notifications.where((e) => e['read'] != true).length};
    if (s[1] == 'read-all') {
      for (final n in _notifications) {
        n['read'] = true;
      }
      return null;
    }
    final i = _notifications.indexWhere((e) => '${e['id']}' == s[1]);
    if (i < 0) return const _NotFound();
    if (s.length == 3 && s[2] == 'read') _notifications[i]['read'] = true;
    return _notifications[i];
  }

  Object? _walletRoute(String m, List<String> s, Json b) {
    if (s.length == 1) {
      return {
        'balance': _m(_cash + _rewards),
        'currency': 'INR',
        'cash': _m(_cash),
        'rewards': _m(_rewards),
        'expiring': {'amount': '48.00', 'on': '2027-02-22'}
      };
    }
    if (s[1] == 'transactions') return {'items': _transactions.reversed.toList(), 'nextCursor': null};
    if (s[1] == 'topup' && m == 'POST') {
      final amt = double.tryParse('${b['amount']}') ?? 0;
      if (amt < 1) throw fakeError(422, 'invalid_amount', 'Enter an amount.');
      _cash += amt;
      _transactions.add(
          _tx(++_seq, 'credit', amt, 'adjustment', 'Added money', '${b['method'] == 'card' ? 'HDFC' : 'GPay'} · ananya@okhdfc', _now(), _cash + _rewards));
      return {'balance': _m(_cash + _rewards), 'currency': 'INR'};
    }
    return const _NotFound();
  }

  Object? _doseRoute(String m, List<String> s, Json b, Map<String, Object?> q) {
    if (s.length == 1) {
      final fm = q['familyMemberId'];
      return {
        'date': _date(_now()),
        'members': _family.map((e) => {'id': e['id'], 'name': e['name']}).toList(),
        'doses': _doses.where((e) => fm == null || '${e['familyMemberId']}' == '$fm').toList(),
      };
    }
    final i = _doses.indexWhere((e) => '${e['id']}' == s[1]);
    if (i < 0 || s.length < 3) return const _NotFound();
    final d = _doses[i];
    switch (s[2]) {
      case 'taken':
        d['status'] = 'taken';
        d['actedAt'] = _iso(_now());
        d['actedBy'] = 'self';
        break;
      case 'skipped':
        d['status'] = 'skipped';
        d['actedAt'] = _iso(_now());
        break;
      case 'snooze':
        d['status'] = 'snoozed';
        final mins = b['minutes'] as int? ?? 10;
        d['scheduledAt'] = _iso(DateTime.parse(d['scheduledAt'] as String).add(Duration(minutes: mins)));
        break;
      default:
        return const _NotFound();
    }
    return d;
  }

  Object? _consultRoute(String m, List<String> s, Json b) {
    if (s.length == 1) {
      if (m == 'POST') {
        final doc = _doctors.firstWhere((e) => e['id'] == b['doctorId'], orElse: () => _doctors.first);
        final at = b['startAt'] ?? doc['nextSlotAt'];
        final fee = b['mode'] == 'audio' ? _m(double.parse('${doc['consultFee']}') - 50) : doc['consultFee'];
        final c = {
          'id': 'C-${++_seq}',
          'status': 'booked',
          'doctor': doc,
          'patient': {'name': _family.firstWhere((e) => e['id'] == (b['familyMemberId'] ?? 1))['name']},
          'mode': b['mode'] ?? 'video',
          'startAt': at,
          'endAt': at,
          'fee': fee,
          'paymentStatus': 'paid',
          'symptoms': b['symptoms'],
          'joinOpensAt': at,
          'summaryAvailable': false,
          'holdExpiresAt': null,
          'createdAt': _iso(_now()),
        };
        _consultations.insert(0, c);
        return c;
      }
      return {'items': _consultations, 'nextCursor': null};
    }
    final i = _consultations.indexWhere((e) => e['id'] == s[1]);
    if (i < 0) return const _NotFound();
    if (s.length == 2) return _consultations[i];
    if (s[2] == 'cancel') {
      _consultations[i]['status'] = 'cancelled';
      return _consultations[i];
    }
    if (s[2] == 'join') {
      return {'provider': 'fake', 'roomId': s[1], 'token': 'fake-token', 'expiresAt': _iso(_now().add(const Duration(hours: 1)))};
    }
    if (s[2] == 'summary') {
      return {
        'diagnosis': 'High blood pressure, type 2 diabetes (stable)',
        'advice': ['Less salt', 'Walk 30 minutes every evening', 'Check BP every morning for a week'],
        'followUpDate': _date(_now().add(const Duration(days: 7))),
        'ePrescription': {'items': <Object>[]},
        'suggestedLabTestIds': [1, 2],
      };
    }
    return const _NotFound();
  }
}

class _NotFound {
  const _NotFound();
}
