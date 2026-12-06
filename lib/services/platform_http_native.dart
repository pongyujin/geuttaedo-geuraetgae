import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:cupertino_http/cupertino_http.dart';

http.Client createPlatformClient() {
  if (Platform.isIOS || Platform.isMacOS) {
    return CupertinoClient.defaultSessionConfiguration();
  }
  return http.Client();
}
