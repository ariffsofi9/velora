import 'package:flutter/widgets.dart';

bool usesSideNavigation(BuildContext context) {
  // Leave enough width for the workspace after placing the navigation rail.
  final size = MediaQuery.sizeOf(context);
  return size.width >= 840 || (size.width >= 720 && size.width > size.height);
}
