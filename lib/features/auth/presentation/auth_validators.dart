const invalidEmailMessage = '이메일 형식을 확인해 주세요.';
const invalidPasswordMessage = '영문과 숫자를 섞어 8자 이상 입력해 주세요.';

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
final _passwordPattern = RegExp(r'^(?=.*[A-Za-z])(?=.*\d).{8,64}$');

/// 서버 제한은 100자까지.
bool isValidEmail(String email) =>
    email.length <= 100 && _emailPattern.hasMatch(email);

/// 서버 규칙과 같다. 8~64자, 영문과 숫자를 각각 1개 이상.
bool isValidPassword(String password) => _passwordPattern.hasMatch(password);
