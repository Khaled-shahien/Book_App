import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/account/session_controller.dart';
import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/navigation/app_pages.dart';
import 'package:book_app/core/settings/settings_controller.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/messages.dart';
import 'package:book_app/core/widgets/page_width.dart';
import 'package:book_app/core/widgets/sheet.dart';
import 'package:book_app/core/widgets/web_page.dart';
import 'package:book_app/features/account/account_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AccountPage extends GetView<SessionController> {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final margin = PageWidth.marginOf(constraints.maxWidth);
      return CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            titleSpacing: margin,
            title: const Text('Account'),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(margin, 4, margin, 32),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Obx(
                    () => switch (controller.account) {
                      final account? => _SignedIn(account: account),
                      null when controller.hasAccounts => const _SignedOut(),
                      null => const _NoAccounts(),
                    },
                  ),
                  const SizedBox(height: 16),
                  const _AppSettings(),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _SignedOut extends StatelessWidget {
  const _SignedOut();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your books are on this phone', style: context.texts.titleLarge),
          const SizedBox(height: 6),
          Text(
            'With an account they are also kept online, and are there on your '
            'next phone.',
            style: context.texts.bodyMedium,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Get.toNamed<void>(Routes.register),
            child: const Text('Create an account'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Get.toNamed<void>(Routes.signIn),
            child: const Text('Sign in'),
          ),
        ],
      ),
    ),
  );
}

class _NoAccounts extends StatelessWidget {
  const _NoAccounts();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your books are on this phone', style: context.texts.titleLarge),
          const SizedBox(height: 6),
          Text(NoAccountService.message, style: context.texts.bodyMedium),
        ],
      ),
    ),
  );
}

class _SignedIn extends GetView<SessionController> {
  const _SignedIn({required this.account});

  final Account account;

  Future<void> _changeName(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final isDone = await showDialog<bool>(
      context: context,
      builder: (_) =>
          NameDialog(service: controller.service, name: account.name),
    );
    if (isDone ?? false) messenger.say('Your name was changed.');
  }

  Future<void> _resetPassword(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await controller.service.sendPasswordReset(account.email);
      messenger.say('A link to choose a new password was sent to you.');
    } on AccountFailure catch (e) {
      messenger.say(e.message);
    }
  }

  Future<void> _signOut(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await controller.service.signOut();
      messenger.say('You are signed out.');
    } on AccountFailure catch (e) {
      messenger.say(e.message);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final isDone = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteAccountDialog(session: controller),
    );
    if (isDone ?? false) messenger.say('Your account was deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final name = account.name.isEmpty ? account.email : account.name;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: context.texts.titleLarge),
                if (account.name.isNotEmpty)
                  Text(account.email, style: context.texts.bodyMedium),
                const SizedBox(height: 10),
                const _SyncLine(),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Change name'),
            onTap: () => _changeName(context),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline_rounded),
            title: const Text('Change password'),
            subtitle: const Text('You get a link by email'),
            onTap: () => _resetPassword(context),
          ),
          ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Sign out'),
            onTap: () => _signOut(context),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_outline_rounded,
              color: context.colors.danger,
            ),
            title: Text(
              'Delete account',
              style: context.texts.titleSmall!.copyWith(
                color: context.colors.danger,
              ),
            ),
            onTap: () => _delete(context),
          ),
        ],
      ),
    );
  }
}

/// Says whether the account has the books of this phone.
class _SyncLine extends GetView<LibraryController> {
  const _SyncLine();

  @override
  Widget build(BuildContext context) => Obx(() {
    final (icon, text) = switch (controller.syncState) {
      SyncState.saved => (
        Icons.cloud_done_outlined,
        'Your books are saved in your account.',
      ),
      SyncState.waiting => (
        Icons.cloud_queue_rounded,
        'Waiting for a connection to save your books online.',
      ),
      SyncState.refused || SyncState.phoneOnly => (
        Icons.cloud_off_rounded,
        'Your books are on this phone only. They could not be saved online.',
      ),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Icon(icon, size: 18, color: context.colors.inkSoft),
        Expanded(child: Text(text, style: context.texts.bodySmall)),
      ],
    );
  });
}

class _AppSettings extends GetView<SettingsController> {
  const _AppSettings();

  static String _nameOf(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Same as the phone',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  void _chooseTheme(BuildContext context) => showAppSheet<void>(
    context,
    Obx(
      () => RadioGroup<ThemeMode>(
        groupValue: controller.themeMode,
        onChanged: (mode) => controller.setThemeMode(mode!),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Appearance', style: context.texts.titleLarge),
            const SizedBox(height: 8),
            for (final mode in ThemeMode.values)
              RadioListTile(
                value: mode,
                title: Text(_nameOf(mode)),
                contentPadding: EdgeInsets.zero,
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Obx(
          () => ListTile(
            leading: const Icon(Icons.contrast_rounded),
            title: const Text('Appearance'),
            subtitle: Text(_nameOf(controller.themeMode)),
            onTap: () => _chooseTheme(context),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.local_library_outlined),
          title: const Text('Where the books come from'),
          subtitle: const Text('Open Library, a free catalog by volunteers'),
          onTap: () => openWebPage(context, Uri.https('openlibrary.org', '/')),
        ),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Licenses'),
          onTap: () =>
              showLicensePage(context: context, applicationName: 'Book App'),
        ),
      ],
    ),
  );
}
