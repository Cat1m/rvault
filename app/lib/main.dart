import 'package:flutter/material.dart';

import 'src/rust/frb_generated.dart';

Future<void> main() async {
  await RustLib.init();
  runApp(const RvaultApp());
}

class RvaultApp extends StatelessWidget {
  const RvaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'rvault',
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      home: const Scaffold(body: Center(child: Text('rvault'))),
    );
  }
}
