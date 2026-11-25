import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/account_deletion_service.dart';
import '../../domain/media_entry.dart';
import '../../providers/app_providers.dart';

/// Returns whether the signed-in user may use a social feature. If their
/// email is not verified yet, explains why and returns false.
Future<bool> ensureVerifiedEmail(
  BuildContext context, {
  required String action,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  // Decide only once the sign-in state has loaded; before that the user
  // would wrongly look unverified. Listening keeps the providers active
  // (Riverpod pauses providers nobody listens to) while we wait.
  final subscription = container.listen(emailVerificationProvider, (_, _) {});
  final bool verified;
  try {
    await container
        .read(authStateProvider.future)
        .timeout(const Duration(seconds: 5));
  } catch (_) {
    // Treated as unverified below.
  } finally {
    verified = subscription.read().verified;
    subscription.close();
  }
  if (verified) return true;
  if (!context.mounted) return false;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        'Verify your email to $action. Open the Profile tab to resend the '
        'verification link.',
      ),
    ),
  );
  return false;
}

/// Re-checks the verification status whenever the app comes back to the
/// foreground (the link is usually opened in a mail app or browser).
class EmailVerificationRefresher extends ConsumerStatefulWidget {
  const EmailVerificationRefresher({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<EmailVerificationRefresher> createState() =>
      _EmailVerificationRefresherState();
}

class _EmailVerificationRefresherState
    extends ConsumerState<EmailVerificationRefresher> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _refresh);
  }

  Future<void> _refresh() async {
    if (ref.read(emailVerificationProvider).verified) return;
    try {
      await ref.read(emailVerificationProvider.notifier).refresh();
    } catch (_) {
      // Offline: the status is checked again on the next resume.
    }
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Shown in the Profile tab while the email is not verified.
class EmailVerificationCard extends ConsumerStatefulWidget {
  const EmailVerificationCard({super.key});

  @override
  ConsumerState<EmailVerificationCard> createState() =>
      _EmailVerificationCardState();
}

class _EmailVerificationCardState extends ConsumerState<EmailVerificationCard> {
  Timer? _ticker;
  bool _busy = false;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Repaints once a second while the resend cooldown runs.
  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      final remaining = ref
          .read(emailVerificationProvider.notifier)
          .resendCooldownRemaining;
      setState(() {});
      if (remaining == Duration.zero) timer.cancel();
    });
  }

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await ref.read(emailVerificationProvider.notifier).resend();
      _startTicker();
      _show('Verification email sent. Check your inbox and spam folder.');
    } on FirebaseAuthException catch (error) {
      _show(
        error.code == 'too-many-requests'
            ? 'Too many emails requested. Please try again later.'
            : 'The email could not be sent. Check your internet connection.',
      );
    } on StateError catch (error) {
      _show(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkNow() async {
    setState(() => _busy = true);
    try {
      final verified = await ref
          .read(emailVerificationProvider.notifier)
          .refresh();
      _show(
        verified
            ? 'Email verified. Social features are unlocked.'
            : 'Not verified yet. Open the link in the email, then try again.',
      );
    } catch (_) {
      _show('Could not check right now. Check your internet connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(emailVerificationProvider);
    if (status.verified) return const SizedBox.shrink();
    final email = ref.watch(authStateProvider).asData?.value?.email ?? '';
    final remaining = ref
        .read(emailVerificationProvider.notifier)
        .resendCooldownRemaining;
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.mark_email_unread_outlined, color: colors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Verify your email',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Open the link we sent${email.isEmpty ? '' : ' to $email'}. '
              'Your shelf works as usual; a public profile, following and '
              'public sharing unlock after verification.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: _busy || remaining > Duration.zero
                      ? null
                      : _resend,
                  child: Text(
                    remaining > Duration.zero
                        ? 'Resend in ${remaining.inSeconds + 1}s'
                        : 'Resend email',
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : _checkNow,
                  child: const Text("I've verified"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Delete account" entry in the Profile tab.
class DeleteAccountTile extends ConsumerWidget {
  const DeleteAccountTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(Icons.delete_forever_rounded, color: colors.error),
        title: Text('Delete account', style: TextStyle(color: colors.error)),
        subtitle: const Text('Permanently remove your account and shelf'),
        onTap: () => deleteAccountFlow(context, ref),
      ),
    );
  }
}

/// Confirms, asks for the password, deletes, and reports problems. Can be
/// repeated after a failure: every step resumes where it stopped.
Future<void> deleteAccountFlow(BuildContext context, WidgetRef ref) async {
  final password = await showDialog<String>(
    context: context,
    builder: (_) => const DeleteAccountDialog(),
  );
  if (password == null || !context.mounted) return;

  final navigator = Navigator.of(context, rootNavigator: true);
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 18),
              Expanded(child: Text('Deleting your account…')),
            ],
          ),
        ),
      ),
    ),
  );

  final push = ref.read(pushNotificationServiceProvider);
  final uid = ref.read(authStateProvider).asData?.value?.uid;
  // Collected now: after deletion the shelf is gone.
  final imageUrls = [
    for (final entry
        in ref.read(mediaEntriesProvider).asData?.value ??
            const <MediaEntry>[]) ...[entry.imagePath, entry.imageUrl],
  ];
  try {
    await ref
        .read(accountDeletionServiceProvider)
        .deleteAccount(password: password, beforeCleanup: push.unregister);
  } on AccountDeletionException catch (error) {
    navigator.pop();
    if (!context.mounted) return;
    final retry = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Account not deleted'),
        content: Text(accountDeletionMessage(error)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
    if (retry == true && context.mounted) {
      await deleteAccountFlow(context, ref);
    }
    return;
  }
  // Signed out now: the app shows the sign-in screen. Remove what the
  // deleted account left on this device (reminder, preferences, cached
  // covers); see LocalSessionCleaner for the policy.
  if (uid != null) {
    await ref
        .read(localSessionCleanerProvider)
        .onAccountDeleted(uid, imageUrls);
  }
}

/// A user-facing explanation of [error] (no technical details or data).
String accountDeletionMessage(AccountDeletionException error) {
  if (error.code == 'wrong-password' || error.code == 'invalid-credential') {
    return 'The password is incorrect. Nothing was deleted.';
  }
  if (error.code == 'requires-recent-login' || error.code == 'user-mismatch') {
    return 'For your security, please enter your password again.';
  }
  if (error.code == 'too-many-requests') {
    return 'Too many attempts. Please wait a moment and try again.';
  }
  final offline =
      error.code == 'unavailable' || error.code == 'network-request-failed';
  if (error.step == AccountDeletionStep.reauthenticate) {
    return offline
        ? 'No internet connection. Nothing was deleted.'
        : 'Your password could not be checked. Nothing was deleted.';
  }
  return '${offline ? 'The connection was lost' : 'Something went wrong'} '
      'while deleting your account. Part of your data may already be '
      'removed, but your account still exists. Try again to finish.';
}

/// Explains what will be deleted and asks for the password. Pops the
/// password, or null when cancelled.
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This permanently deletes your account and everything in it: '
              'your shelf, notes and ratings, your public profile and '
              'username, shared entries, and who you follow and who follows '
              'you. This cannot be undone.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Want a copy first? Use "Export a backup" in the Profile tab '
              'before deleting.',
            ),
            const SizedBox(height: 8),
            const Text(
              'On this device the daily reminder, your settings and cached '
              'images are removed. Backups you exported or shared, and cover '
              'photos saved on the device by older versions, are not '
              'deleted: remove them yourself if you no longer need them.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: _obscure,
              autofocus: true,
              autofillHints: const [AutofillHints.password],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Password',
                helperText: 'Enter your password to confirm',
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: _password.text.isEmpty
              ? null
              : () => Navigator.pop(context, _password.text),
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}
