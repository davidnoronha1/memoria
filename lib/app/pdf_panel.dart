import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:memoria/db/database.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
// import 'package:webview_cef/src/webview_inject_user_script.dart';
import 'package:memoria/ctx.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
// import 'package:webview_cef/webview_cef.dart';

class PDFViewer extends StatefulWidget {
  final Context ctx;

  const PDFViewer({super.key, required this.ctx});

  @override
  PDFViewerState createState() => PDFViewerState(ctx);
}

class PDFViewerState extends State<PDFViewer> {
  final Context ctx;

  PDFViewerState(this.ctx) {
    ctx.pdfViewer = this;
    if (ctx.loadedPDFAssetId != -1) {
      loadPDF(ctx.loadedPDFAssetId);
    }
  }

  Map<String, dynamic>? pdfData;

  void loadPDF(int assetId) async {
    ctx.loadedPDFAssetId = assetId;
    print('Loading PDF with asset ID: $assetId');
    final pdfData = await DatabaseContext.getAsset(assetId);
    print('PDF data loaded: ${pdfData!['FILENAME']}');
    setState(() {
      this.pdfData = pdfData;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Placeholder for PDF rendering logic
    return Column(
      children: [
        Expanded(
          child: pdfData != null ? SfPdfViewer.memory(pdfData!['DATA']) : Text("No PDF loaded"),
        ),
      ],
    );
  }
}
