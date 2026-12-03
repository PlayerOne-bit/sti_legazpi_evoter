import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';

/// One line of a ballot receipt: who the student chose for a position.
class ReceiptChoice {
  final String position;
  final String candidate;
  final String partyList;
  const ReceiptChoice(this.position, this.candidate, this.partyList);

  Map<String, dynamic> toJson() =>
      {'position': position, 'candidate': candidate, 'partyList': partyList};

  factory ReceiptChoice.fromJson(Map<String, dynamic> j) => ReceiptChoice(
      j['position'] as String,
      j['candidate'] as String,
      j['partyList'] as String);
}

/// The receipt a student gets after voting. It is made and kept on the student's own
/// device only: the server stores ballots without names, so it never knows who chose whom.
class VoteReceipt {
  final int electionId;
  final String club;
  final String schoolYear;
  final String voterName;
  final String studentNum;
  final String gradeLevel;
  final DateTime castAt;
  final List<ReceiptChoice> choices;
  final String? referenceCode;

  const VoteReceipt({
    required this.electionId,
    required this.club,
    required this.schoolYear,
    required this.voterName,
    required this.studentNum,
    required this.gradeLevel,
    required this.castAt,
    required this.choices,
    this.referenceCode,
  });

  static String newReference() {
    final random = Random.secure();
    final raw = List.generate(12, (_) => random.nextInt(16).toRadixString(16))
        .join()
        .toUpperCase();
    return '${raw.substring(0, 4)}-${raw.substring(4, 8)}-${raw.substring(8, 12)}';
  }

  /// A short code made from the receipt's contents, shown as XXXX-XXXX-XXXX.
  String get reference {
    if (referenceCode != null) return referenceCode!;
    final text = [
      electionId,
      studentNum,
      castAt.toUtc().toIso8601String(),
      for (final c in choices) '${c.position}=${c.candidate}',
    ].join('|');
    final hex = sha256.convert(utf8.encode(text)).toString().toUpperCase();
    return '${hex.substring(0, 4)}-${hex.substring(4, 8)}-${hex.substring(8, 12)}';
  }

  Map<String, dynamic> toJson() => {
        'electionId': electionId,
        'club': club,
        'schoolYear': schoolYear,
        'voterName': voterName,
        'studentNum': studentNum,
        'gradeLevel': gradeLevel,
        'castAt': castAt.toUtc().toIso8601String(),
        'choices': [for (final c in choices) c.toJson()],
        'referenceCode': referenceCode,
      };

  factory VoteReceipt.fromJson(Map<String, dynamic> j) => VoteReceipt(
        electionId: j['electionId'] as int,
        club: j['club'] as String,
        schoolYear: j['schoolYear'] as String,
        voterName: j['voterName'] as String,
        studentNum: j['studentNum'] as String,
        gradeLevel: j['gradeLevel'] as String,
        castAt: DateTime.parse(j['castAt'] as String),
        choices: [
          for (final c in j['choices'] as List)
            ReceiptChoice.fromJson(c as Map<String, dynamic>)
        ],
        referenceCode: j['referenceCode'] as String?,
      );

  static String _key(int studentId, int electionId) =>
      'vote_receipt_${studentId}_$electionId';

  Future<void> save(int studentId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(studentId, electionId), jsonEncode(toJson()));
    } catch (_) {
      // The receipt is a convenience; voting already succeeded.
    }
  }

  static Future<VoteReceipt?> load(int studentId, int electionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(studentId, electionId));
      if (raw == null) return null;
      return VoteReceipt.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
