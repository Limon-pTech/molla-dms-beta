import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import '../services/update_service.dart';

/// Call this after UpdateService.checkForUpdate() returns non-null.
/// Shows a blocking dialog the user cannot dismiss if forceUpdate is true.
Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) {
  return showDialog(
    context: context,
    barrierDismissible: !info.forceUpdate,
    builder: (context) => PopScope(
      canPop: !info.forceUpdate,
      child: UpdateDialogContent(info: info),
    ),
  );
}

class UpdateDialogContent extends StatefulWidget {
  final UpdateInfo info;
  const UpdateDialogContent({super.key, required this.info});

  @override
  State<UpdateDialogContent> createState() => _UpdateDialogContentState();
}

class _UpdateDialogContentState extends State<UpdateDialogContent> {
  bool _downloading = false;
  double _progress = 0.0;
  String? _error;

  Future<void> _downloadAndInstall() async {
    setState(() {
      _downloading = true;
      _error = null;
    });

    try {
      final dir = await getTemporaryDirectory();
      final filePath = '${dir.path}/dms-update.apk';
      final file = File(filePath);

      final client = http.Client();
      final request = http.Request('GET', Uri.parse(widget.info.apkUrl));
      final response = await client.send(request);

      if (response.statusCode != 200) {
        throw Exception('Download failed (${response.statusCode})');
      }

      final total = response.contentLength ?? 0;
      int received = 0;
      final sink = file.openWrite();

      await response.stream.listen((chunk) {
        received += chunk.length;
        sink.add(chunk);
        if (total > 0 && mounted) {
          setState(() => _progress = received / total);
        }
      }).asFuture();

      await sink.close();
      client.close();

      if (!mounted) return;
      setState(() => _downloading = false);

      // Hands off to Android's package installer (uses FileProvider
      // under the hood via open_filex).
      await OpenFilex.open(filePath);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = 'Update failed. Please check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.system_update, color: Color(0xFF6366F1)),
          const SizedBox(width: 10),
          const Text('Update Required', style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'A new version (${widget.info.version}) is available.'
            '${widget.info.forceUpdate ? " You must update to continue using the app." : ""}',
          ),
          if (widget.info.releaseNotes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              widget.info.releaseNotes,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
          if (_downloading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _progress > 0 ? _progress : null),
            const SizedBox(height: 6),
            Text(
              _progress > 0 ? '${(_progress * 100).toStringAsFixed(0)}%' : 'Starting download...',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
          ],
        ],
      ),
      actions: [
        if (!widget.info.forceUpdate && !_downloading)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Later'),
          ),
        ElevatedButton(
          onPressed: _downloading ? null : _downloadAndInstall,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6366F1),
            foregroundColor: Colors.white,
          ),
          child: Text(_downloading ? 'Downloading...' : 'Update Now'),
        ),
      ],
    );
  }
}