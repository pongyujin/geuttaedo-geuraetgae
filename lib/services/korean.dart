// 낱말 끝 받침에 맞춰 조사를 붙인다. "힐스z/d로", "로얄캐닌으로", "닭가슴살로"
//
// 한글이 아니면 읽는 소리로 본다: 숫자(1 일, 3 삼), 영어 글자(m 엠, l 엘, d 디).
// 끝의 괄호 · 점 · 띄어쓰기는 건너뛴다.

/// 끝소리. null = 받침 없음, 'ㄹ' = ㄹ 받침, '' = ㄹ 아닌 받침
String? _coda(String word) {
  final s = word.trimRight();
  for (var i = s.length - 1; i >= 0; i--) {
    final c = s.codeUnitAt(i);
    if (c >= 0xAC00 && c <= 0xD7A3) {
      final jong = (c - 0xAC00) % 28;
      return jong == 0 ? null : (jong == 8 ? 'ㄹ' : '');
    }
    final ch = s[i];
    final digit = '0123456789'.indexOf(ch);
    if (digit >= 0) {
      // 영 일 이 삼 사 오 육 칠 팔 구
      const codas = ['', 'ㄹ', null, '', null, null, '', 'ㄹ', 'ㄹ', null];
      return codas[digit];
    }
    final letter = ch.toLowerCase();
    if (RegExp('[a-z]').hasMatch(letter)) {
      if (letter == 'l' || letter == 'r') return 'ㄹ'; // 엘, 알
      if (letter == 'm' || letter == 'n') return ''; // 엠, 엔
      return null; // 에이, 비, 디 …
    }
    // 괄호 · 점 같은 건 건너뛰고 앞 글자를 본다
  }
  return null;
}

/// 받침 있으면 [withCoda], 없으면 [without]. 예: josa(name, '을', '를')
String josa(String word, String withCoda, String without) =>
    '$word${_coda(word) == null ? without : withCoda}';

/// 으로 / 로 (ㄹ 받침은 '로')
String ro(String word) {
  final c = _coda(word);
  return '$word${c == null || c == 'ㄹ' ? '로' : '으로'}';
}
