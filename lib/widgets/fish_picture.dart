import 'package:flutter/material.dart';

import '../models/fish.dart';
import 'common_ui.dart';

/// Photo of a species, or a fish icon when there is no photo.
class FishPicture extends StatelessWidget {
  final String? species;
  final double size;

  const FishPicture({super.key, required this.species, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final icon = Center(
      child: Icon(
        Icons.set_meal_rounded,
        size: size * 0.7,
        color: species == null ? AppColors.muted : AppColors.blue,
      ),
    );
    final name = species;
    return SizedBox(
      width: size,
      height: size,
      child: name == null || name == 'Other'
          ? icon
          : Image.asset(
              FishSpecies.assetFor(name),
              fit: BoxFit.contain,
              errorBuilder: (context, error, stack) => icon,
            ),
    );
  }
}
