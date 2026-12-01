import '../core/otp/base32.dart';
import '../core/otp/otp.dart';

/// Un compte MFA stocké dans le coffre.
class Account {
  Account({
    required this.id,
    required this.issuer,
    required this.label,
    required this.secret,
    this.group = '',
    this.digits = 6,
    this.period = 30,
    this.algorithm = OtpAlgorithm.sha1,
    this.type = OtpType.totp,
    this.counter = 0,
    this.used = 0,
  });

  final String id;
  String issuer;
  String label;
  String secret; // Base32
  String group;
  int digits;
  int period;
  OtpAlgorithm algorithm;
  OtpType type;
  int counter;
  int used; // nombre de copies, pour le tri « plus utilisés »

  String currentCode([DateTime? time]) {
    final key = Base32.decode(secret);
    return type == OtpType.hotp
        ? Otp.hotp(key, counter, digits: digits, algorithm: algorithm)
        : Otp.totp(key,
            time: time, period: period, digits: digits, algorithm: algorithm);
  }

  int secondsRemaining([DateTime? time]) =>
      Otp.secondsRemaining(time: time, period: period);

  Map<String, dynamic> toJson() => {
        'id': id,
        'issuer': issuer,
        'label': label,
        'secret': secret,
        'group': group,
        'digits': digits,
        'period': period,
        'algorithm': algorithm.name,
        'type': type.name,
        'counter': counter,
        'used': used,
      };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as String,
        issuer: j['issuer'] as String,
        label: j['label'] as String? ?? '',
        secret: j['secret'] as String,
        group: j['group'] as String? ?? '',
        digits: j['digits'] as int? ?? 6,
        period: j['period'] as int? ?? 30,
        algorithm: OtpAlgorithm.values.byName(j['algorithm'] as String? ?? 'sha1'),
        type: OtpType.values.byName(j['type'] as String? ?? 'totp'),
        counter: j['counter'] as int? ?? 0,
        used: j['used'] as int? ?? 0,
      );
}
