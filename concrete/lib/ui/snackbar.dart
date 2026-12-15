import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

void showSnackBar(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text),
      //duration: const Duration(seconds: 1),
      action: SnackBarAction(label: 'Ok'.i18n(), onPressed: () {}),
    ),
  );
}
