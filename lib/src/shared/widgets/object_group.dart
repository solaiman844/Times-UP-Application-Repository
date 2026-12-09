import 'dart:math';
import 'package:flutter/material.dart';
import 'fruit_image.dart';

class ObjectGroup extends StatelessWidget {
  const ObjectGroup({
    super.key,
    required this.rows,
    required this.columns,
    required this.fruitAsset,
  });
  final int rows;
  final int columns;
  final String fruitAsset;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$rows rows of $columns fruits. ${rows * columns} fruits in total.',
    child: LayoutBuilder(
      builder: (context, constraints) {
        final cell = min(30.0, constraints.maxWidth / columns);
        return Column(
          children: [
            for (int row = 0; row < rows; row++)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int col = 0; col < columns; col++)
                    SizedBox(
                      width: cell,
                      height: cell,
                      child: Padding(
                        padding: const EdgeInsets.all(1),
                        child: FruitImage(asset: fruitAsset, size: cell - 2),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    ),
  );
}
