import '../../core/services/audio_service.dart';
import 'image_number.dart';
import 'package:flutter/material.dart';

class CustomNumberPad extends StatelessWidget {
  const CustomNumberPad({super.key, required this.onKey, this.enabled = true});
  final ValueChanged<String> onKey;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final row in [
        ['1', '2', '3'],
        ['4', '5', '6'],
        ['7', '8', '9'],
        ['Clear', '0', '⌫'],
      ])
        Row(
          children: [
            for (final key in row)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: SizedBox(
                    height: 52,
                    child: FilledButton.tonal(
                      key: ValueKey('number-key-$key'),
                      onPressed: AudioService.tap(
                        enabled ? () => onKey(key) : null,
                      ),
                      child: int.tryParse(key) != null
                          ? ImageNumber(key, height: 38)
                          : Text(key, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}
