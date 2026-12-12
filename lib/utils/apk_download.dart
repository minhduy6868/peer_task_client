import 'package:url_launcher/url_launcher.dart';

/// APK is hosted in GitHub Releases to avoid Pages' asset size limit.
const androidApkUrl =
    'https://github.com/minhduy6868/peer_task_client/releases/latest/download/peertask.apk';

Future<bool> launchAndroidApkDownload() {
  final uri = Uri.parse(androidApkUrl);
  return launchUrl(
    uri,
    mode: LaunchMode.externalApplication,
    webOnlyWindowName: '_blank',
  );
}
