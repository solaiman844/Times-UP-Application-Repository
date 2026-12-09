import 'package:flutter/material.dart';

// Compose multi-digit numbers from the existing digit illustrations.
class ImageNumber extends StatelessWidget {
  const ImageNumber(this.value, {super.key, this.height = 40});
  final String value;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: value.replaceAll('×', ' times '),
    child: ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final character in value.split(''))
                if (character == ' ')
                  SizedBox(width: height * .08)
                else if (RegExp(r'^[0-9]$').hasMatch(character) ||
                    character == '×')
                  Image.asset(
                    character == '×'
                        ? 'assets/images/operation/multiplication.png'
                        : 'assets/images/numbers/$character.png',
                    width: height * .72,
                    height: height,
                    fit: BoxFit.contain,
                    cacheWidth: 128,
                    errorBuilder: (context, error, stackTrace) => Text(
                      character,
                      style: TextStyle(
                        fontSize: height * .8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                else
                  Text(
                    character,
                    style: TextStyle(
                      fontSize: height * .8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
            ],
          ),
        ),
      ),
    ),
  );
}
