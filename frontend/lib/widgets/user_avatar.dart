import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../models/app_user.dart';

/// Profile picture from the server, or the first letter of the name.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.radius = 42});
  final AppUser? user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = user?.avatarUrl;
    final letter = Text(
      user?.initial ?? '?',
      style: TextStyle(
        fontSize: radius * 0.8,
        fontWeight: FontWeight.w800,
        color: AppColors.primary,
      ),
    );

    return CircleAvatar(
      radius: radius,
      backgroundColor: context.colors.primarySoft,
      child: url == null
          ? letter
          : ClipOval(
              child: Image.network(
                url,
                key: ValueKey(
                    url), // new file name = new picture, no stale cache
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => letter,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : SizedBox(
                        width: radius * 0.6,
                        height: radius * 0.6,
                        child: const CircularProgressIndicator(
                            strokeWidth: 2.2, color: AppColors.primary),
                      ),
              ),
            ),
    );
  }
}
