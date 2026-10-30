import 'package:dashlink/dashlink.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const SampleApp());
}

class SampleApp extends StatefulWidget {
  const SampleApp({super.key});

  @override
  State<SampleApp> createState() => _SampleAppState();
}

class _SampleAppState extends State<SampleApp> {
  String _status = 'Waiting for a Dynamic Link…';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      // Replace with a Dynamic Link key from Settings → API Keys (Type: Dynamic Link).
      await Dashlink.configure('dlk_sdk_REPLACE_ME');
      await Dashlink.setDynamicLinkHosts(['yourbrand.dshl.in']);
      final pending = await Dashlink.getDynamicLink();
      setState(() {
        if (pending == null) {
          _status = 'No pending Dynamic Link';
          return;
        }
        _status =
            '${pending.isDeferred ? 'Deferred' : 'App open'}\nappUrl=${pending.appUrl}\nclickId=${pending.clickId}';
      });
    } catch (e) {
      setState(() => _status = 'Resolve failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Dashlink Flutter sample')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_status),
        ),
      ),
    );
  }
}
