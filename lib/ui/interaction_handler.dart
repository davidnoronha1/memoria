// interaction_handler.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:memoria/ui/interaction_handler_desktop.dart';
import 'package:memoria/ui/interaction_handler_mobile.dart';
import 'package:memoria/ctx.dart';

class InteractionHandler extends StatefulWidget {
  final Widget child;
  final Context ctx;
  final VoidCallback onUpdate;
  final Function(int assetId)? onPdfDropped;

  const InteractionHandler({
    super.key,
    required this.child,
    required this.ctx,
    required this.onUpdate,
    this.onPdfDropped,
  });

  @override
  State<InteractionHandler> createState() {
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      return InteractionHandlerDesktopState();
    }
    else {
      return InteractionHandlerMobileState();
    }
  }
}

