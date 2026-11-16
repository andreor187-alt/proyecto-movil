import 'package:flutter/material.dart';

class StarRatingWidget extends StatelessWidget {
  final double rating;
  final double size;
  final Color color;
  final bool isInteractive;
  final Function(double)? onRatingChanged;

  const StarRatingWidget({
    super.key,
    required this.rating,
    this.size = 18,
    this.color = Colors.amber,
    this.isInteractive = false,
    this.onRatingChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final starValue = index + 1;
        IconData icon;
        if (rating >= starValue) {
          icon = Icons.star_rounded;
        } else if (rating >= starValue - 0.5) {
          icon = Icons.star_half_rounded;
        } else {
          icon = Icons.star_border_rounded;
        }

        final starIcon = Icon(icon, color: color, size: size);

        if (isInteractive && onRatingChanged != null) {
          return InkWell(
            onTap: () => onRatingChanged!(starValue.toDouble()),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: starIcon,
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: starIcon,
        );
      }),
    );
  }
}
