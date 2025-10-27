
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:memoria/db/assetloader.dart';
import 'package:memoria/db/database.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
// import 'package:webview_cef/src/webview_inject_user_script.dart';
import 'package:memoria/ctx.dart';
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

  Uint8List? pdfData;

  void loadPDF(int assetId) async {
    ctx.loadedPDFAssetId = assetId;
    print('Loading PDF with asset ID: $assetId');
    pdfData = await AssetLoader.loadAssetData(assetId);
    print('PDF data loaded');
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
          child: pdfData != null ? SfPdfViewer.memory(pdfData!) : Text("No PDF loaded"),
        ),
      ],
    );
  }
}
