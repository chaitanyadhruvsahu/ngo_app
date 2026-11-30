import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ngo_app/core/api/api_exception.dart';
import 'package:ngo_app/core/theme/workspace.dart';
import 'package:ngo_app/features/auth/application/auth_controller.dart';

class JoinFellowScreen extends ConsumerStatefulWidget {
  const JoinFellowScreen({super.key, required this.token});
  final String? token;
  @override
  ConsumerState<JoinFellowScreen> createState() => _JoinState();
}

class _JoinState extends ConsumerState<JoinFellowScreen> {
  final password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false, visible = false, invalid = false;
  String? email, error;

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  Future<void> join() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final address = await ref
          .read(authRepositoryProvider)
          .acceptFellowInvitation(widget.token!, password.text);
      if (mounted) {
        setState(() {
          email = address;
          password.clear();
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          invalid = e.code == 'invalid_invite' || e.code == 'account_exists';
          error = e.statusCode == 400 && !invalid
              ? ux(
                  context,
                  'Choose a less common password with letters and at least 10 characters.',
                  'अक्षरों वाला कम से कम 10 वर्ण लंबा, अनोखा पासवर्ड चुनें।')
              : e.userMessage;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(authControllerProvider).role != null;
    final unavailable = invalid || (widget.token ?? '').isEmpty;
    return Scaffold(
        appBar: AppBar(title: const BrandMark()),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: SurfacePanel(
                      child: Form(
                          key: form,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(ux(context, 'Join Saath', 'साथ से जुड़ें'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall),
                                const SizedBox(height: 12),
                                if (signedIn) ...[
                                  Text(ux(
                                      context,
                                      'Sign out of your current account to use this invitation.',
                                      'इस आमंत्रण का उपयोग करने के लिए अपने मौजूदा खाते से साइन आउट करें।')),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                      onPressed: () => ref
                                          .read(authControllerProvider.notifier)
                                          .logout(),
                                      child: Text(ux(context, 'Sign out',
                                          'साइन आउट करें'))),
                                ] else if (email != null || unavailable) ...[
                                  Text(email != null
                                      ? ux(
                                          context,
                                          'Your account is ready. Sign in with $email.',
                                          'आपका खाता तैयार है। $email से लॉग इन करें।')
                                      : ux(
                                          context,
                                          'This invitation is unavailable. If you already joined, sign in. Otherwise, ask your administrator for a new link.',
                                          'यह आमंत्रण उपलब्ध नहीं है। खाता बन गया है तो लॉग इन करें, अन्यथा व्यवस्थापक से नया लिंक माँगें।')),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                      onPressed: () => context.go('/login'),
                                      child: Text(ux(
                                          context, 'Sign in', 'लॉग इन करें'))),
                                ] else ...[
                                  Text(ux(
                                      context,
                                      'Choose a password for your fellow account.',
                                      'अपने साथी खाते के लिए पासवर्ड चुनें।')),
                                  const SizedBox(height: 16),
                                  TextFormField(
                                      controller: password,
                                      enabled: !busy,
                                      obscureText: !visible,
                                      autofillHints: const [
                                        AutofillHints.newPassword
                                      ],
                                      autocorrect: false,
                                      enableSuggestions: false,
                                      decoration: InputDecoration(
                                          labelText: ux(
                                              context, 'New password', 'नया पासवर्ड'),
                                          suffixIcon: IconButton(
                                              onPressed: () => setState(
                                                  () => visible = !visible),
                                              tooltip: visible
                                                  ? ux(
                                                      context, 'Hide password', 'पासवर्ड छिपाएँ')
                                                  : ux(context, 'Show password',
                                                      'पासवर्ड दिखाएँ'),
                                              icon: Icon(visible
                                                  ? Icons.visibility_off
                                                  : Icons.visibility))),
                                      validator: (s) => (s ?? '').length < 10
                                          ? ux(
                                              context,
                                              'Use at least 10 characters.',
                                              'कम से कम 10 वर्ण इस्तेमाल करें।')
                                          : null,
                                      onFieldSubmitted: (_) => join()),
                                  if (error != null)
                                    Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: Text(error!,
                                            style: TextStyle(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .error))),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                      onPressed: busy ? null : join,
                                      child: Text(busy
                                          ? ux(context, 'Joining…',
                                              'खाता बन रहा है…')
                                          : ux(context, 'Create my account',
                                              'मेरा खाता बनाएँ'))),
                                ],
                              ]))),
                )),
          ],
        ));
  }
}
