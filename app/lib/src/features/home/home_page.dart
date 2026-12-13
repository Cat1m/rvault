import 'package:flutter/material.dart';

import '../../core/bridge/core_info.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.info});

  final CoreInfo info;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Future<String> _version = widget.info.version();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('rvault')),
      body: Center(
        child: FutureBuilder<String>(
          future: _version,
          builder: (_, snapshot) => switch (snapshot) {
            AsyncSnapshot(:final data?) => Text('core $data'),
            AsyncSnapshot(:final error?) => Text('core unavailable: $error'),
            _ => const CircularProgressIndicator(),
          },
        ),
      ),
    );
  }
}
