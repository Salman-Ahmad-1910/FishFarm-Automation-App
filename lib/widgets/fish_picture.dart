import 'package:flutter/material.dart';

import '../models/fish.dart';
import '../services/fish_api_service.dart';
import 'common_ui.dart';

/// Photo of a species, or a fish icon when there is no photo.
class FishPicture extends StatelessWidget {
  final String? species;
  final double size;

  /// The pond, to show its uploaded picture when it has one.
  final FishPond? pond;

  const FishPicture({
    super.key,
    required this.species,
    this.size = 56,
    this.pond,
  });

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
    final p = pond;
    if (p != null && p.photoVersion > 0) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.18),
        child: Image.network(
          FishApiService.photoUrl(p.pondId, p.photoVersion),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) =>
              SizedBox(width: size, height: size, child: icon),
        ),
      );
    }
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
