import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme/app_colors.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.size, this.url, this.preview});

  final double size;
  final String? url;
  final Uint8List? preview;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url?.trim() ?? '');
    final fallback = Center(
      child: SvgPicture.asset(
        'assets/icons/user.svg',
        width: size * 34 / 72,
        excludeFromSemantics: true,
      ),
    );
    final ImageProvider? photo = preview != null
        ? MemoryImage(preview!)
        : uri != null &&
              uri.host.isNotEmpty &&
              ['https', 'http'].contains(uri.scheme)
        ? NetworkImage(uri.toString())
        : null;
    return SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: ColoredBox(
          color: AppColors.brandSurface,
          child: photo == null
              ? fallback
              : Image(
                  image: photo,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => fallback,
                ),
        ),
      ),
    );
  }
}
