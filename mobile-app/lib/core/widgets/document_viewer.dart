import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import 'package:tamilya/core/i18n/i18n.dart';

/// Shows a downloaded document full screen: pinch-to-zoom for a photo, a paged
/// viewer for a PDF (renders with the platform's own PDF engine).
Future<void> showDocumentViewer(
  BuildContext context,
  Uint8List bytes, {
  required bool isImage,
  String? title,
}) =>
    showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (_) => DocumentViewerDialog(bytes: bytes, isImage: isImage, title: title),
    );

class DocumentViewerDialog extends StatefulWidget {
  const DocumentViewerDialog({super.key, required this.bytes, required this.isImage, this.title});

  final Uint8List bytes;
  final bool isImage;
  final String? title;

  @override
  State<DocumentViewerDialog> createState() => _DocumentViewerDialogState();
}

class _DocumentViewerDialogState extends State<DocumentViewerDialog> {
  PdfControllerPinch? _pdf;

  @override
  void initState() {
    super.initState();
    if (!widget.isImage) _pdf = PdfControllerPinch(document: PdfDocument.openData(widget.bytes));
  }

  @override
  void dispose() {
    _pdf?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pdf = _pdf;
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title ?? tr('Document')),
          leading: IconButton(
            tooltip: tr('Close'),
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            if (pdf != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: PdfPageNumber(
                    controller: pdf,
                    builder: (_, loading, page, count) => Text(
                      loading == PdfLoadingState.success ? '$page / ${count ?? 0}' : '',
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: pdf == null
            ? InteractiveViewer(maxScale: 5, child: Center(child: Image.memory(widget.bytes)))
            : PdfViewPinch(
                controller: pdf,
                onDocumentError: (_) {},
                builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
                  options: const DefaultBuilderOptions(),
                  documentLoaderBuilder: (_) => const Center(child: CircularProgressIndicator()),
                  pageLoaderBuilder: (_) => const Center(child: CircularProgressIndicator()),
                  errorBuilder: (_, _) => Center(child: Text(tr("Couldn't open this PDF."))),
                ),
              ),
      ),
    );
  }
}
