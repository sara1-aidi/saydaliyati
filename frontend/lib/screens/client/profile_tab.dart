import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../l10n/app_strings.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/form_widgets.dart';
import '../../widgets/user_avatar.dart';
import '../profile/address_picker_screen.dart';
import '../profile/change_password_screen.dart';
import '../profile/edit_profile_screen.dart';

/// Profile page (Exercise 7): photo, personal info, delivery address, password.
/// Used as the client's 4th tab and pushed from the pharmacist dashboard.
class ProfileTab extends ConsumerStatefulWidget {
  const ProfileTab({super.key});

  @override
  ConsumerState<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<ProfileTab> {
  final _picker = ImagePicker();
  bool _uploading = false;

  Future<void> _open(Widget page, String doneMessage) async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => page));
    if (saved == true && mounted) showAppSnackBar(context, doneMessage);
  }

  /// Opens the gallery straight away, then uploads the chosen picture.
  Future<void> _changePhoto() async {
    final auth = ref.read(authProvider.notifier);
    try {
      // Resize on the phone: smaller upload, and stays under the 2 MB limit.
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (file == null) return; // cancelled
      setState(() => _uploading = true);
      await auth.uploadAvatar(await file.readAsBytes(), file.name);
      if (mounted) showAppSnackBar(context, context.l10n.photoUpdated);
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, error: true);
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Could not open the picture.', error: true);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removePhoto() async {
    setState(() => _uploading = true);
    try {
      await ref.read(authProvider.notifier).removeAvatar();
      if (mounted) showAppSnackBar(context, context.l10n.photoRemoved);
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _chooseLanguage() async {
    final current = ref.read(localeProvider)?.languageCode;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        Widget option(String? code, String label) => ListTile(
              title: Text(label),
              trailing: current == code
                  ? const Icon(Icons.check_rounded, color: AppColors.primary)
                  : null,
              onTap: () => Navigator.pop(ctx, code ?? 'system'),
            );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(null, context.l10n.systemDefault),
              for (final e in AppStrings.languageNames.entries)
                option(e.key, e.value),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (choice == null) return;
    await ref
        .read(localeProvider.notifier)
        .set(choice == 'system' ? null : Locale(choice));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider);
    if (user == null) return const SizedBox.shrink();
    final t = context.l10n;
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        Center(
          child: Stack(
            children: [
              UserAvatar(user: user, radius: 52),
              if (_uploading)
                const Positioned.fill(
                  child: CircleAvatar(
                    backgroundColor: Color(0x88000000),
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Material(
                  color: AppColors.primary,
                  shape: CircleBorder(
                      side:
                          BorderSide(color: context.colors.surface, width: 3)),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _uploading ? null : _changePhoto,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.photo_camera_rounded,
                          color: Colors.white, size: 18),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(user.name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(user.email,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.colors.muted)),
        if (user.avatarPath != null)
          Center(
            child: TextButton.icon(
              onPressed: _uploading ? null : _removePhoto,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(t.removePhoto),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        const SizedBox(height: 26),
        _SectionTitle(t.sectionAccount),
        _Card(children: [
          _Tile(
            icon: Icons.person_outline_rounded,
            title: t.personalInfo,
            subtitle: user.phone.isEmpty ? t.personalInfoHint : user.phone,
            onTap: () => _open(const EditProfileScreen(), t.profileUpdated),
          ),
          _Tile(
            icon: Icons.location_on_outlined,
            title: t.deliveryAddress,
            subtitle: user.address.isEmpty ? t.addressNotSet : user.address,
            onTap: () => _open(const AddressPickerScreen(), t.addressSaved),
          ),
          _Tile(
            icon: Icons.lock_outline_rounded,
            title: t.changePassword,
            subtitle: t.changePasswordHint,
            onTap: () => _open(const ChangePasswordScreen(), t.passwordChanged),
          ),
        ]),
        const SizedBox(height: 22),
        _SectionTitle(t.sectionPreferences),
        _Card(children: [
          _Tile(
            icon: Icons.translate_rounded,
            title: t.language,
            subtitle: locale == null
                ? t.systemDefault
                : AppStrings.languageNames[locale.languageCode]!,
            onTap: _chooseLanguage,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _TileIcon(context.isDark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined),
                    const SizedBox(width: 16),
                    Text(t.theme,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(
                        value: ThemeMode.system,
                        icon: const Icon(Icons.brightness_auto_outlined),
                        label: Text(t.themeSystem)),
                    ButtonSegment(
                        value: ThemeMode.light,
                        icon: const Icon(Icons.light_mode_outlined),
                        label: Text(t.themeLight)),
                    ButtonSegment(
                        value: ThemeMode.dark,
                        icon: const Icon(Icons.dark_mode_outlined),
                        label: Text(t.themeDark)),
                  ],
                  selected: {themeMode},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) =>
                      ref.read(themeModeProvider.notifier).set(s.first),
                ),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 28),
        Center(
          child: OutlinedButton.icon(
            onPressed: () => ref.read(authProvider.notifier).logout(),
            icon: const Icon(Icons.logout_rounded, size: 19),
            label: Text(t.signOut),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
              minimumSize: const Size(200, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(text,
            style: TextStyle(
                color: context.colors.muted,
                fontWeight: FontWeight.w700,
                fontSize: 13)),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  // Material (not a coloured Container) so the rows' tap ripple is visible.
  Widget build(BuildContext context) => Material(
        color: context.colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: context.colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(height: 1, indent: 64, color: context.colors.border),
              children[i],
            ],
          ],
        ),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: _TileIcon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.colors.muted, fontSize: 12.5)),
        trailing:
            Icon(Icons.chevron_right_rounded, color: context.colors.muted),
      );
}

class _TileIcon extends StatelessWidget {
  const _TileIcon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: context.colors.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppColors.primary, size: 21),
      );
}
