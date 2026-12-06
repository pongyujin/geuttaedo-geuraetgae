import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String errorMessage(Object error) {
  if (error is FormatException) return error.message;
  if (error is AuthException) {
    if (error.message.toLowerCase().contains('email not confirmed')) {
      return '이메일 인증 후 로그인해 주세요.';
    }
    if (error.message.toLowerCase().contains('invalid login')) {
      return '이메일 또는 비밀번호를 확인해 주세요.';
    }
    return error.message;
  }
  return '연결 또는 저장에 실패했어요. 인터넷 연결을 확인한 뒤 다시 시도해 주세요.';
}

void showSaveError(BuildContext context, Object error) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(errorMessage(error))));
