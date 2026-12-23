import 'package:share_plus/share_plus.dart';

final class Sharer {
  static void share(String text, {String? subject}) {
    SharePlus.instance.share(ShareParams(text: text, subject: subject));
  }
}
