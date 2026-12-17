/// 사진에서 붙어 읽힌 '1정씩2회5일분'도 처리한다.
/// 횟수와 일수는 단위가 있을 때만 구분한다.
final _dosingPattern = RegExp(
  r'^(?:(?!\d+\s*(?:회(?!분)|일))(\d+(?:\.\d+|/[1-9]\d*)?(?![\d.])'
  r'\s*(?:정|캡슐|캅셀|포|병|개|알|방울|매|회분|스푼|mL|mg|g|L|㎖|㎎)?)\s*(?:씩)?\s*)?'
  r'(?:(\d+)\s*회\s*)?(?:(\d+)\s*일(?:\s*분)?)?$',
  caseSensitive: false,
);

({String? dose, int? times, int? days})? parseDosingInput(String input) {
  final match = _dosingPattern.firstMatch(input.trim());
  if (match == null) return null;
  final dose = match[1]?.trim();
  final times = int.tryParse(match[2] ?? '');
  final days = int.tryParse(match[3] ?? '');
  if ((dose != null && dose.length > 20) ||
      (match[2] != null && (times == null || times <= 0)) ||
      (match[3] != null && (days == null || days <= 0))) {
    return null;
  }
  return (dose: dose, times: times, days: days);
}
