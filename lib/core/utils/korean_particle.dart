/// [word] 뒤에 받침 유무에 맞는 목적격 조사(을/를)를 붙인다.
///
/// 마지막 글자가 한글 음절이 아니면(숫자·영문 등) 판정할 수 없어 '을(를)'을 쓴다.
String withObjectParticle(String word) {
  final trimmed = word.trimRight();
  if (trimmed.isEmpty) return word;
  final last = trimmed.runes.last;
  const hangulStart = 0xAC00;
  const hangulEnd = 0xD7A3;
  if (last < hangulStart || last > hangulEnd) return '$trimmed을(를)';
  final hasFinalConsonant = (last - hangulStart) % 28 != 0;
  return '$trimmed${hasFinalConsonant ? '을' : '를'}';
}
