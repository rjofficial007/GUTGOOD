import 'dart:typed_data';

import 'package:go_router/go_router.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/features/chat/presentation/providers/chat_composer_notifier.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Handles image results for screens that launch the scanner outside Chat (e.g. Insights).
///
/// Attaches the captured or gallery-selected food image to [ChatComposerNotifier]
/// and navigates the user directly to the Chat screen.
Future<void> openScannerAndProcessResult(BuildContext context, String mode) async {
  final result = await context.push<Object?>(AppRoutes.scannerPath(mode));
  if (!context.mounted || result is! Map) return;

  final bytes = result['bytes'];
  if (bytes is! Uint8List || bytes.isEmpty) return;

  final type = result['type'] as String? ?? mode;
  final composerNotifier = context.read<ChatComposerNotifier>();
  await composerNotifier.handleImageAttachment(bytes, type: type);

  if (!context.mounted) return;
  context.go(AppRoutes.chat);
}
